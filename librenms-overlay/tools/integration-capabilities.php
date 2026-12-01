<?php

$root = $argv[1] ?? '/opt/librenms';
chdir($root);
$init_modules = [];
require $root . '/includes/init.php';
$action = $argv[2] ?? '--inspect';
if ($action === '--migrate-ownership') {
    // Previous overlay versions registered TCP-agent apps as SNMP-discovered.
    // Transfer active standard identities only; never restore or recreate rows.
    $count = \App\Models\Application::where('app_type', 'windows-agent')->where('app_instance', '')
        ->where('discovered', 1)->update(['discovered' => 0]);
    echo 'Windows Agent ownership migrated: ' . $count . "\n";
    exit(0);
}
if (! class_exists(\LibreNMS\Polling\PerDeviceMethodResults::class)) {
    echo "legacy present\n";
    exit(0);
}
$method = new ReflectionMethod(\LibreNMS\Interfaces\Module::class, 'shouldPoll');
if (! method_exists(\LibreNMS\OS::class, 'getMethodResults') || $method->getNumberOfParameters() !== 1
    || ! method_exists(\LibreNMS\Modules\UnixAgent::class, 'parse')) {
    fwrite(STDERR, "Unsupported native polling interface; do not enable this overlay module.\n");
    exit(2);
}
$present = \App\Facades\LibrenmsConfig::has('poller_modules.windows-agent');
if ($action === '--enable') {
    // Custom module names are not core config definitions, so config:set rejects
    // them. Use the native configuration repository; never alter core definitions.
    if (! \App\Facades\LibrenmsConfig::persist('poller_modules.windows-agent', true)) exit(2);
} elseif ($action === '--disable') {
    if (! \App\Facades\LibrenmsConfig::persist('poller_modules.windows-agent', false)) exit(2);
}
echo 'native ' . ($present ? 'present' : 'missing') . "\n";
