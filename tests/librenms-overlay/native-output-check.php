<?php

// Verbose native polls echo agent event excerpts and SQL data. An exception
// mentioned inside that telemetry is not a CLI exception report.
function windows_agent_native_output_has_error(string $output): bool
{
    $plain = preg_replace('/\x1b\[[0-?]*[ -\/]*[@-~]/', '', $output);
    return preg_match('/^\s*(?:[\w\\\\]*(?:Exception|Error)\b:|(?:PHP )?(?:Fatal error|Parse error|Warning):)|Error polling\b/m', $plain) === 1;
}
