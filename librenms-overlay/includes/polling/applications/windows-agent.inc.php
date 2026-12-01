<?php

require_once dirname(__DIR__, 2) . '/windows-agent/compatibility.inc.php';
// Legacy UnixAgent already handled this poll. Never consult its unkeyed cache.
if (! class_exists(\LibreNMS\Polling\PerDeviceMethodResults::class)) {
    if (! \WindowsAgentOverlay\Compatibility::legacyHandled((int) $device['device_id'])) {
        \WindowsAgentOverlay\Compatibility::poll($device, []);
    }
    return;
}
// Installation chooses the owner, including explicit CLI and per-OS overrides.
// A config-only check cannot tell whether native -m forces the module to run.
if (class_exists(\LibreNMS\Modules\WindowsAgent::class)) return;
// Existing apps can still consume native data before the additive file is present.
\WindowsAgentOverlay\Compatibility::poll($device, is_array($agent_data ?? null) ? $agent_data : []);
