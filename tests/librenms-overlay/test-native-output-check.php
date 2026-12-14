<?php

require_once __DIR__ . '/native-output-check.php';
$faults = [
    "\x1b[1;31mException: RuntimeException native CLI poll completed\x1b[0m",
    'RuntimeException: synthetic isolated failure',
    'ErrorException: synthetic isolated failure',
    'Illuminate\\Database\\QueryException: synthetic isolated failure',
    'Error: synthetic isolated failure',
    'Error polling synthetic.example.test',
    'progress without newline: Error polling synthetic.example.test',
    'PHP Fatal error: synthetic isolated failure',
    'PHP Warning: synthetic isolated failure',
    'Warning: synthetic isolated failure',
    'Fatal error: synthetic isolated failure',
    'Parse error: synthetic isolated failure',
];
foreach ($faults as $fault) {
    if (! windows_agent_native_output_has_error($fault)) throw new RuntimeException('Missed CLI fault: ' . $fault);
}
$telemetry = [
    'log=Application provider=LibreNMSWindowsAgent message_excerpt="Service cannot be started. System.ArgumentException: intentionally invalid acceptance JSON"',
    'SQL[update applications data={"event":"RuntimeException: historical failure"}]',
    'PASS native CLI poll completed',
];
foreach ($telemetry as $line) {
    if (windows_agent_native_output_has_error($line)) throw new RuntimeException('Historical telemetry was mistaken for a CLI fault');
}
echo "PASS 15 native output classifications\n";
