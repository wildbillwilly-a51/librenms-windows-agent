<?php

namespace LibreNMS\Modules;

use App\Models\Device;
use LibreNMS\Enum\PollingMethodType;
use LibreNMS\Interfaces\Data\DataStorageInterface;
use LibreNMS\Interfaces\Module;
use LibreNMS\OS;

// Additive module: install only when the native per-device method API exists.
final class WindowsAgent implements Module
{
    public function dependencies(): array { return []; }
    public function pollingMethods(Device $device): array { return [PollingMethodType::UnixAgent]; }
    public function shouldDiscover(OS $os): bool { return false; }
    public function discover(OS $os): void {}
    public function shouldPoll(OS $os): bool
    {
        // Probe failure must still mark old telemetry unknown.
        return $os->getDevice()->polling()->isEnabled(PollingMethodType::UnixAgent);
    }
    public function poll(OS $os, DataStorageInterface $datastore): void
    {
        // update_application still uses the native legacy database helpers.
        require_once base_path('includes/dbFacile.php');
        require_once base_path('includes/rewrites.php');
        require_once base_path('includes/windows-agent/compatibility.inc.php');
        $result = $os->getMethodResults()->result(PollingMethodType::UnixAgent);
        \WindowsAgentOverlay\Compatibility::poll($os->getDeviceArray(), UnixAgent::parse((string) $result?->stat('output')), $result ?? $os);
    }
    public function dataExists(Device $device): bool { return $device->applications()->where('app_type', 'windows-agent')->exists(); }
    public function cleanup(Device $device): int { return 0; }
    public function dump(Device $device, string $type): ?array { return null; }
}
