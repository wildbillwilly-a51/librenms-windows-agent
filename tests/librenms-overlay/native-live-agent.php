<?php

// Real TCP agent smoke test. Run only against a disposable LibreNMS database;
// unlike native-integration.php, this never substitutes synthetic TCP responses.
if (getenv('WINDOWS_AGENT_ISOLATED_TEST') !== '1') {
    fwrite(STDERR, "Requires WINDOWS_AGENT_ISOLATED_TEST=1\n"); exit(2);
}
$complete = false;
register_shutdown_function(static function () use (&$complete): void {
    if (! $complete) { fwrite(STDERR, "Live-agent integration did not complete\n"); exit(1); }
});
[$script, $root, $host, $phase, $receiptPath] = $argv;
require_once __DIR__ . '/native-output-check.php';
$legacySnmpPort = isset($argv[5]) ? (int) $argv[5] : 0;
if ($legacySnmpPort < 0 || $legacySnmpPort > 65535) throw new InvalidArgumentException('Invalid isolated SNMP companion port');
if (! preg_match('/^[a-z0-9-]+\.example\.test$/', $host) || ! in_array($phase, ['first', 'refresh', 'repeat', 'unavailable'], true)) {
    throw new InvalidArgumentException('Use a synthetic .example.test alias and first/refresh/repeat/unavailable phase');
}
chdir($root); $init_modules = []; require 'includes/init.php';
use App\Models\Application;
use App\Models\Device;
use Illuminate\Support\Facades\Artisan;

$check = static function (bool $ok, string $name): void {
    if (! $ok) throw new RuntimeException($name);
    echo "PASS $name\n";
};
$native = class_exists(\LibreNMS\Polling\PerDeviceMethodResults::class);
if ($phase === 'first') {
    $check(! Device::where('hostname', $host)->exists(), 'real endpoint starts with no device or application');
    Artisan::call($legacySnmpPort && ! $native
        ? 'device:add -f -c public -r ' . $legacySnmpPort . ' ' . $host
        : 'device:add -P -o windows ' . $host);
}
$device = Device::where('hostname', $host)->firstOrFail();
if ($legacySnmpPort && ! $native) {
    // Legacy applications polling requires working SNMP. Its companion may be
    // synthetic; the Windows TCP endpoint and all application data remain real.
    $device->os = 'windows'; $device->snmp_disable = false;
    $device->snmpver = 'v2c'; $device->community = 'public';
    $device->port = $legacySnmpPort; $device->save();
}
if ($phase === 'first') {
    $device->setAttrib('poll_unix-agent', 1);
    $device->setAttrib('poll_applications', 1);
    $device->setAttrib('override_Unixagent_port', 6556);
    if ($native) \App\Models\DevicePollingMethod::updateOrCreate(
        ['device_id' => $device->device_id, 'method_type' => 'unix-agent'],
        ['enabled' => true, 'affects_availability' => false, 'settings' => ['port' => 6556, 'timeout' => 15]]
    );
    $check(! Application::where('device_id', $device->device_id)->exists(), 'no manually registered application before native poll');
}
$command = [PHP_BINARY, 'lnms', 'device:poll', (string) $device->device_id, '-m',
    $native ? 'unix-agent,applications,windows-agent' : 'unix-agent,applications', '-vv'];
$process = new \Symfony\Component\Process\Process($command);
$process->setTimeout(120)->mustRun();
$output = $process->getOutput();
$errorOutput = $process->getErrorOutput();
file_put_contents($receiptPath . '.' . $phase . '.poll.log', $output);
file_put_contents($receiptPath . '.' . $phase . '.poll.stderr.log', $errorOutput);
$check(! windows_agent_native_output_has_error($output) && ! windows_agent_native_output_has_error($errorOutput), 'native CLI poll completed');
$applications = Application::where('device_id', $device->device_id)->where('app_type', 'windows-agent')->get();
$check($applications->count() === 1, 'one automatically registered real-agent application');
$app = $applications->first();
$agentHost = (string) ($app->data['agent']['host'] ?? '');
$expectedAgentHost = trim((string) getenv('WINDOWS_AGENT_EXPECTED_HOST'));
if ($expectedAgentHost !== '') {
    $check($agentHost !== '' && strcasecmp($agentHost, $expectedAgentHost) === 0,
        'stored payload belongs to the intended Windows endpoint');
}
$metrics = $app->metrics()->pluck('value', 'metric')->map(fn ($n) => (float) $n)->all();
if ($phase === 'unavailable') {
    $check(($metrics['agent_data_valid'] ?? -2) === 0.0 && ($metrics['agent_up'] ?? -2) === -1.0
        && ($app->data['agent_poll_health']['state'] ?? '') === 'unknown', 'unreachable real agent is explicitly unknown without deleting its application');
} else {
    $check(count($metrics) > 25 && ($metrics['agent_data_valid'] ?? 0) === 1.0 && ($metrics['agent_up'] ?? 0) === 1.0,
    'real complete fresh payload stored as valid and reachable');
    $check(($metrics['agent_collectors_run'] ?? 0) > 0 && ($metrics['agent_collectors_failed'] ?? -1) === 0.0
    && ($metrics['agent_collectors_timed_out'] ?? -1) === 0.0, 'real snapshot reports successful collection without failures or timeouts');
    $check(($app->data['agent_poll_health']['state'] ?? '') === 'current', 'native storage explicitly reports current health');
    $check(substr_count($output, 'Windows Agent telemetry: current') === 1, 'real payload parsed once per native poll');
}
$rrds = glob(\App\Facades\LibrenmsConfig::get('rrd_dir') . '/' . $host . '/app-windows-agent-*.rrd');
sort($rrds);
$check(count($rrds) > 0, 'real-agent RRDs created');
$current = ['device_id' => $device->device_id, 'app_id' => $app->app_id, 'agent_host' => $agentHost, 'metrics' => $metrics,
    'metric_ids' => $app->metrics()->pluck('id', 'metric')->all(), 'rrds' => $rrds, 'health' => $app->data['agent_poll_health']];
if ($phase === 'first') {
    file_put_contents($receiptPath, json_encode($current, JSON_PRETTY_PRINT | JSON_THROW_ON_ERROR));
} else {
    $previous = json_decode(file_get_contents($receiptPath), true, 512, JSON_THROW_ON_ERROR);
    $check($app->app_id === $previous['app_id'] && ! array_diff_assoc($previous['metric_ids'], $current['metric_ids']) && ! array_diff($previous['rrds'], $rrds),
        'repeat poll preserves application metric and RRD identities');
    if ($phase === 'refresh') {
        // JSON can decode a stored whole-number float as an integer. Compare
        // both sides numerically so type differences cannot invent a refresh.
        $changed = array_keys(array_filter($metrics, static fn ($value, $key) => isset($previous['metrics'][$key]) && $value !== (float) $previous['metrics'][$key], ARRAY_FILTER_USE_BOTH));
        $measurements = array_values(array_filter($changed, static fn ($name) => ! preg_match('/(expires|observed|valid|up$|state|utc|timestamp)/', $name)));
        $check(count($measurements) > 0 && strtotime($current['health']['observed_utc'] ?? '') > strtotime($previous['health']['observed_utc'] ?? ''),
            'actual measurements and source observation time both advanced');
        $current['changed_measurements'] = $measurements;
    }
    file_put_contents($receiptPath . '.' . $phase . '.json', json_encode($current, JSON_PRETTY_PRINT | JSON_THROW_ON_ERROR));
}
echo json_encode(['live_agent' => true, 'phase' => $phase, 'app_id' => $app->app_id, 'metrics' => count($metrics)], JSON_THROW_ON_ERROR) . "\n";
$complete = true;
