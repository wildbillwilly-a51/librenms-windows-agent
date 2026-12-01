<?php

namespace WindowsAgentOverlay;

use App\Models\Application;
use App\Models\ApplicationMetric;
use App\Models\Device;
use Illuminate\Support\Facades\DB;
use LibreNMS\RRD\RrdDefinition;

require_once __DIR__ . '/telemetry-health.inc.php';

final class Compatibility
{
    private static ?\WeakMap $runs = null;
    private static ?\WeakMap $legacyRuns = null;

    public static function legacyHandled(int $deviceId): bool
    {
        $primary = \DeviceCache::getPrimary();
        return self::$legacyRuns !== null && isset((self::$legacyRuns[$primary] ?? [])[$deviceId]);
    }

    public static function poll(array $device, array $sections, ?object $token = null): void
    {
        $id = (int) $device['device_id'];
        if (! class_exists(\LibreNMS\Polling\PerDeviceMethodResults::class)) {
            self::$legacyRuns ??= new \WeakMap();
            $primary = \DeviceCache::getPrimary();
            $handled = self::$legacyRuns[$primary] ?? [];
            $handled[$id] = true;
            self::$legacyRuns[$primary] = $handled;
        }
        if ($token !== null) {
            self::$runs ??= new \WeakMap();
            $seen = self::$runs[$token] ?? [];
            if (isset($seen[$id])) return;
            $seen[$id] = true;
            self::$runs[$token] = $seen;
        }
        $app = Application::withTrashed()->where('device_id', $id)->where('app_type', 'windows-agent')->where('app_instance', '')
            ->orderByRaw('deleted_at IS NOT NULL')->orderBy('app_id')->first();
        if ($app?->trashed()) {
            echo "Windows Agent: application is disabled; restore the existing application to retain its RRD identity\n";
            return;
        }
        $previous = is_array($app?->data) ? ($app->data['agent_poll_health'] ?? []) : [];
        $health = TelemetryHealth::evaluate($sections, is_array($previous) ? $previous : []);
        if (! $app && ! $health['valid']) return;
        if (! $app) {
            // Serialize registration across pollers; applications has no unique identity constraint.
            $app = DB::transaction(static function () use ($id) {
                Device::whereKey($id)->lockForUpdate()->firstOrFail();
                return Application::withTrashed()->firstOrCreate(
                    ['device_id' => $id, 'app_type' => 'windows-agent', 'app_instance' => ''],
                    ['app_status' => '', 'discovered' => 0]
                );
            });
            if ($app->trashed()) return;
            echo "Found new application 'windows-agent'\n";
        }
        if ($health['valid']) {
            // The legacy parser overwrites locals including $os. Isolate its scope.
            (static function (array $device, array $agent_data, Application $windows_agent_app, array $windows_agent_health): void {
                include __DIR__ . '/parser.inc.php';
            })($device, $sections, $app, $health);
        } else {
            self::saveHealth((int) $app->app_id, $health);
        }
        $fields = TelemetryHealth::metrics($health);
        app('Datastore')->put($device, 'app', [
            'name' => 'windows-agent-telemetry', 'app_id' => $app->app_id,
            'rrd_name' => ['app', 'windows-agent-telemetry', $app->app_id],
            'rrd_def' => RrdDefinition::make()->addDataset('valid', 'GAUGE', 0, 1)
                ->addDataset('state', 'GAUGE', 0, 3)->addDataset('observed', 'GAUGE', 0)->addDataset('expires', 'GAUGE', 0),
        ], ['valid' => $fields['agent_data_valid'], 'state' => $fields['agent_data_state'],
            'observed' => $fields['agent_data_observed'], 'expires' => $fields['agent_data_expires']]);
        echo 'Windows Agent telemetry: ' . $health['state'] . "\n";
    }

    private static function saveHealth(int $appId, array $health): void
    {
        DB::transaction(static function () use ($appId, $health): void {
            $app = Application::whereKey($appId)->lockForUpdate()->first();
            if (! $app) return;
            $data = is_array($app->data) ? $app->data : [];
            $data['agent_poll_health'] = $health;
            $app->data = $data;
            if (! $health['valid']) $app->app_status = 'Windows Agent telemetry ' . $health['state'] . '; inventory is last observed';
            $app->save();
            // A partial update_application would delete all omitted SQL/Horizon metrics.
            $fields = TelemetryHealth::metrics($health);
            if (! $health['valid']) {
                // Reachability is distinct from source-clock/collector validity.
                $fields['agent_up'] = $health['responding'] ? 1 : -1;
                foreach ($app->metrics()->pluck('metric') as $name) {
                    if (str_starts_with($name, 'sql_q_state')) $fields[$name] = -2;
                    if (str_starts_with($name, 'sql_q_expires')) $fields[$name] = 0;
                    if (str_starts_with($name, 'sql_q_readable:') || str_starts_with($name, 'sql_q_jobs_valid:')) $fields[$name] = 0;
                    if (preg_match('/^sql_q_(blocked|grants|ple|pressure|jobs):/', $name)) $fields[$name] = -1;
                }
                $fields['sql_q_counters'] = 0;
            }
            foreach ($fields as $name => $value) {
                $metric = ApplicationMetric::where('app_id', $appId)->where('metric', $name)->first() ?? new ApplicationMetric();
                $metric->app_id = $appId;
                $metric->metric = $name;
                if ($metric->exists && (float) $metric->value !== (float) $value) $metric->value_prev = $metric->value;
                $metric->value = $value;
                $metric->save();
            }
        });
    }
}
