<?php

require_once dirname(__DIR__, 2) . '/windows-agent/compatibility.inc.php';
\WindowsAgentOverlay\Compatibility::poll($device, $agent_data ?? []);
