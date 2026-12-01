<?php

// Run as the LibreNMS user in a disposable, explicitly marked synthetic lab.
if (getenv('WINDOWS_AGENT_ISOLATED_TEST') !== '1') {
    fwrite(STDERR, "Requires WINDOWS_AGENT_ISOLATED_TEST=1\n"); exit(2);
}
$native_test_complete = false;
// LibreNMS may handle an uncaught exception without a nonzero PHP exit status.
register_shutdown_function(static function () use (&$native_test_complete): void {
    if (! $native_test_complete) { fwrite(STDERR, "Native integration did not complete\n"); exit(1); }
});
$root = $argv[1] ?? '/opt/librenms';
$host = $argv[2] ?? 'agent-a.example.test';
$secondHost = $argv[3] ?? 'agent-b.example.test';
$snmpId = (int) ($argv[4] ?? 0);
chdir($root);
$init_modules = [];
require 'includes/init.php';
use App\Models\Application;
use App\Models\Device;
use Illuminate\Support\Facades\Artisan;

$checks = [];
$check = static function (bool $ok, string $name) use (&$checks): void {
    if (! $ok) throw new RuntimeException($name);
    $checks[] = $name;
    echo "PASS $name\n";
};
$native = class_exists(\LibreNMS\Polling\PerDeviceMethodResults::class);
$modules = $native ? 'unix-agent,applications,windows-agent' : 'unix-agent,applications';
$poll = static function (int $id, bool $full = false) use ($modules): string {
    // Use the real native CLI in its normal process lifetime on both versions.
    $arguments = [PHP_BINARY, 'lnms', 'device:poll', (string) $id];
    if (! $full) array_push($arguments, '-m', $modules);
    $arguments[] = '-vv';
    $process = new \Symfony\Component\Process\Process($arguments);
    $process->setTimeout(120)->mustRun();
    $output = $process->getOutput();
    file_put_contents(sys_get_temp_dir() . '/windows-agent-native-last-poll-' . getmypid() . '.log', $output);
    if (str_contains($output, 'Error polling') || str_contains($output, 'Exception:')) {
        $position = strpos($output, 'Exception:');
        throw new RuntimeException(substr($output, $position === false ? 0 : max(0, $position - 300), 5000));
    }
    return $output;
};
$appFor = static fn (int $id) => Application::where('device_id', $id)->where('app_type', 'windows-agent')->first();
$metrics = static fn ($app) => $app->metrics()->pluck('value', 'metric')->map(fn ($n) => (float) $n)->all();
$sections = json_decode(file_get_contents(__DIR__ . '/sql-server-performance-counters.json'), true, 512, JSON_THROW_ON_ERROR)['agent_data'];
$contract = json_decode(file_get_contents(__DIR__ . '/agent-metadata-contract.json'), true, 512, JSON_THROW_ON_ERROR);
$sections['windows_agent'] = $contract['metadata_header'];
$now = gmdate('Y-m-d\TH:i:s') . '.1234567+00:00';
foreach ($sections as &$body) $body = preg_replace('/\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,7})?(?:Z|[+-]\d{2}:\d{2})/', $now, $body);
unset($body);
$warming = preg_replace('/utc=\S+/', 'utc=' . $now, $contract['cache_warming_payload']);
$other = $sections;
$other['windows_agent_performance'] = preg_replace('/collect_duration_ms=\d+/', 'collect_duration_ms=777', $other['windows_agent_performance']);
$publish = static function (array|string $first, array|string $second) use ($host, $snmpId): void {
    $targets = [$host];
    if ($snmpId) $targets[] = Device::findOrFail($snmpId)->hostname;
    foreach (array_unique($targets) as $target) {
        $response = file_get_contents('http://' . $target . ':6559/', false, stream_context_create(['http' => [
            'method' => 'POST', 'header' => 'Content-Type: application/json', 'timeout' => 10,
            'content' => json_encode(['6556' => $first, '6557' => $second], JSON_THROW_ON_ERROR),
        ]]));
        if (! (json_decode($response, true)['windows_agent_isolated_fixture'] ?? false)) throw new RuntimeException('Wrong fixture endpoint');
    }
};
$configure = static function ($device, int $port) use ($native): void {
    $device->setAttrib('poll_unix-agent', 1);
    $device->setAttrib('poll_applications', 1);
    $device->setAttrib('override_Unixagent_port', $port);
    if ($native) \App\Models\DevicePollingMethod::updateOrCreate(
        ['device_id' => $device->device_id, 'method_type' => 'unix-agent'],
        ['enabled' => true, 'affects_availability' => false, 'settings' => ['port' => $port, 'timeout' => 10]]
    );
};
$publish($sections, $other);
$devices = [];
foreach ([[$host, 6556], [$secondHost, 6557]] as [$name, $port]) {
    $check(! Device::where('hostname', $name)->exists(), 'fresh synthetic device ' . $port);
    Artisan::call('device:add -P -o windows ' . $name);
    $device = Device::where('hostname', $name)->firstOrFail();
    $configure($device, $port);
    $check(! $appFor($device->device_id), 'no pre-created application ' . $port);
    if ($port === 6556) {
        $publish($warming, $other); $poll($device->device_id);
        $check(! $appFor($device->device_id), 'actual cache-warming response does not register an empty application');
        $publish($sections, $other);
    }
    $output = $poll($device->device_id, $port === 6556);
    $app = $appFor($device->device_id);
    $check($app !== null && count($metrics($app)) >= 261, 'native first-poll registration and storage ' . $port);
    $check(substr_count($output, 'Windows Agent telemetry: current') === 1, 'one adapter run ' . $port);
    $devices[] = $device;
}
[$first, $second] = $devices;
$a = $appFor($first->device_id); $b = $appFor($second->device_id);
$check($metrics($b)['agent_collect_duration_ms'] === 777.0 && $metrics($a)['agent_collect_duration_ms'] !== 777.0, 'device isolation');
$id = $a->app_id;
$expiry = $metrics($a)['agent_data_expires'];
$rrds = glob(\App\Facades\LibrenmsConfig::get('rrd_dir') . '/' . $first->hostname . '/app-windows-agent-*.rrd');
$poll($first->device_id);
$check($appFor($first->device_id)->app_id === $id && $metrics($appFor($first->device_id))['agent_data_expires'] === $expiry, 'repeat preserves app and absolute expiry');
$changed = $sections;
$changed['windows_agent_performance'] = preg_replace('/collect_duration_ms=\d+/', 'collect_duration_ms=888', $changed['windows_agent_performance']);
$publish($changed, $other); $poll($first->device_id);
$check($metrics($appFor($first->device_id))['agent_collect_duration_ms'] === 888.0, 'changed native measurement stored');
$check(count($rrds) > 0 && $rrds === glob(\App\Facades\LibrenmsConfig::get('rrd_dir') . '/' . $first->hostname . '/app-windows-agent-*.rrd'), 'RRD identities unchanged');
$validMetricId = $appFor($first->device_id)->metrics()->where('metric', 'agent_data_valid')->firstOrFail()->getKey();
$publish($warming, $other); $poll($first->device_id);
$a = $appFor($first->device_id);
$check(($a->data['agent_poll_health']['reason'] ?? '') === 'cache_warming' && $metrics($a)['agent_up'] === 1.0,
    'actual warming response is reachable with unknown telemetry');
$publish($changed, $other); $poll($first->device_id);
$validMetric = $appFor($first->device_id)->metrics()->where('metric', 'agent_data_valid')->firstOrFail();
$check($validMetric->getKey() === $validMetricId && (float) $validMetric->value_prev === 0.0, 'validity metric identity and previous value survive recovery');
$skewed = $sections; $skewed['windows_agent'] = preg_replace('/utc=\S+/', 'utc=' . gmdate('Y-m-d\TH:i:s', time() + 300) . '.1234567+00:00', $skewed['windows_agent']);
$publish($skewed, $other); $poll($first->device_id);
$a = $appFor($first->device_id);
$check(($a->data['agent_poll_health']['reason'] ?? '') === 'clock_skew' && $metrics($a)['agent_up'] === 1.0, 'source clock skew cannot masquerade as a transport failure');
$publish($changed, $other); $poll($first->device_id);
$a = $appFor($first->device_id);
$central = json_decode(file_get_contents(__DIR__ . '/horizon-central-precedence.json'), true)['existing_application_data'];
$data = array_replace($a->data, $central); $data['integration_sentinel'] = ['retained' => true]; $a->data = $data; $a->save();
$poll($first->device_id);
$a = $appFor($first->device_id);
$check(($a->data['horizon_central_meta']['source'] ?? '') === 'central'
    && $a->data['horizon_pools'] === $central['horizon_pools'] && isset($a->data['sql_server_instances']), 'central Horizon and SQL survive valid poll');
$beforeMetrics = count($metrics($a));
$bad = $sections; $bad['windows_agent'] = 'broken';
$publish($bad, $other); $poll($first->device_id);
$a = $appFor($first->device_id);
$check(($a->data['agent_poll_health']['state'] ?? '') === 'malformed' && count($metrics($a)) >= $beforeMetrics && $a->data['integration_sentinel']['retained'], 'malformed preserves inventory and metrics');
$check($metrics($a)['sql_q_expires'] === 0.0 && $metrics($a)['sql_q_state'] === -2.0, 'invalid telemetry immediately withdraws SQL qualification');
$stale = $sections; $stale['windows_agent'] = preg_replace('/utc=\S+/', 'utc=2000-01-01T00:00:00Z', $stale['windows_agent']);
$publish($stale, $other); $poll($first->device_id);
$check(($appFor($first->device_id)->data['agent_poll_health']['state'] ?? '') === 'stale', 'stale observation explicitly unqualified');
if ($native) {
    $publish($changed, $other);
    \App\Facades\LibrenmsConfig::persist('poller_modules.windows-agent', false);
    $output = $poll($first->device_id);
    $check(substr_count($output, 'Windows Agent telemetry: current') === 1, 'explicit CLI override has one parser owner despite disabled global setting');
    \App\Facades\LibrenmsConfig::persist('poller_modules.windows-agent', true);
    $publish([], $other); $poll($first->device_id);
    $check(($appFor($first->device_id)->data['agent_poll_health']['state'] ?? '') === 'unknown', 'empty native payload is authoritative');
}
$publish($sections, $other); $poll($first->device_id);
$a = $appFor($first->device_id); $a->delete(); $poll($first->device_id);
$check(! $appFor($first->device_id) && Application::withTrashed()->where('device_id', $first->device_id)->where('app_type', 'windows-agent')->count() === 1, 'soft deletion respected without new RRD identity');
$a->restore(); $poll($first->device_id);
$check($appFor($first->device_id)->app_id === $id, 'explicit restore retains history');
if ($native) {
    $publish($changed, $other);
    foreach ([$first, $second] as $device) {
        $job = new \App\Jobs\PollDevice((int) $device->device_id, \LibreNMS\Util\ModuleList::fromUserOverrides(explode(',', $modules)));
        $job->handle();
    }
    $check($metrics($appFor($first->device_id))['agent_collect_duration_ms'] === 888.0
        && $metrics($appFor($second->device_id))['agent_collect_duration_ms'] === 777.0, 'two native device jobs in one process');
    \Illuminate\Support\Facades\Cache::driver('array')->put('agent_data', $changed);
    $publish([], $other);
    (new \App\Jobs\PollDevice((int) $first->device_id, \LibreNMS\Util\ModuleList::fromUserOverrides(explode(',', $modules))))->handle();
    $check(($appFor($first->device_id)->data['agent_poll_health']['state'] ?? '') === 'unknown', 'warm legacy cache cannot replace empty native data');
    $publish($sections, $other);
}
if ($snmpId) {
    // The synthetic Linux SNMP endpoint represents a Windows device. A forced
    // native add intentionally skips OS discovery, so configure that fixture OS.
    $snmp = Device::findOrFail($snmpId); $snmp->os = 'windows'; $snmp->save(); $configure($snmp, 6556);
    $output = $poll($snmpId);
    $s = $appFor($snmpId);
    $check($s !== null && substr_count($output, 'Windows Agent telemetry: current') === 1, 'SNMP and agent parser runs once');
    Artisan::call('device:discover ' . $snmpId . ' -m applications');
    $check($appFor($snmpId)?->app_id === $s->app_id, 'SNMP discovery preserves agent-owned registration');
    $s->discovered = 1; $s->save();
    Artisan::call('device:discover ' . $snmpId . ' -m applications');
    $check(! $appFor($snmpId), 'native cleanup removes an SNMP-owned application');
    $poll($snmpId);
    $check(! $appFor($snmpId) && Application::withTrashed()->whereKey($s->app_id)->exists(), 'discovery deletion does not trigger duplicate re-registration');
}
echo json_encode(['native' => $native, 'passed' => count($checks), 'checks' => $checks], JSON_THROW_ON_ERROR) . "\n";
$native_test_complete = true;
