[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExpectedComputerName,
    [Parameter(Mandatory=$true)][guid]$ExpectedVmUuid,
    [Parameter(Mandatory=$true)][guid]$RunId,
    [Parameter(Mandatory=$true)][string]$SeedMarkerPath,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedServiceSha256,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedCoreSha256,
    [ValidateRange(960,3600)][int]$DurationSeconds=960
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1')
. (Join-Path $PSScriptRoot 'VmAcceptanceTask.ps1')
. (Join-Path $PSScriptRoot 'AgentLogContinuity.ps1')
Assert-NoVmAcceptanceTasks
Assert-DisposableVm -ExpectedComputerName $ExpectedComputerName -ExpectedVmUuid $ExpectedVmUuid -RunId $RunId -SeedMarkerPath $SeedMarkerPath
$scriptSha256=(Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash
$logObserverSha256=(Get-FileHash -LiteralPath (Join-Path $PSScriptRoot 'AgentLogContinuity.ps1') -Algorithm SHA256).Hash
$installed=Join-Path $env:ProgramFiles 'LibreNMS\Windows Agent'
$configPath=Join-Path $env:ProgramData 'LibreNMS\Windows Agent\agent.json'
$config=Get-Content $configPath -Raw | ConvertFrom-Json
if ($config.listener.cacheRefreshSeconds -ne 240 -or $config.listener.watchdogSeconds -ne 900) { throw 'Soak requires the production defaults (240/900).' }
foreach ($item in @(@('LibreNMS.WindowsAgent.Service.exe',$ExpectedServiceSha256),@('LibreNMS.WindowsAgent.Core.dll',$ExpectedCoreSha256))) {
    if ((Get-FileHash (Join-Path $installed $item[0]) -Algorithm SHA256).Hash -ine $item[1]) { throw 'Installed runtime differs from the pinned package.' }
}
if ((Test-Path -LiteralPath $OutputDirectory) -and @(Get-ChildItem -LiteralPath $OutputDirectory -Force).Count) { throw 'Use a new empty output directory for each soak.' }
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$configHash=(Get-FileHash $configPath -Algorithm SHA256).Hash
$service=Get-CimInstance Win32_Service -Filter "Name='LibreNMSWindowsAgent'"
if ($service.State -ne 'Running' -or $service.StartMode -ne 'Auto') { throw 'Expected a running automatic service.' }
$agent=[Diagnostics.Process]::GetProcessById([int]$service.ProcessId)
$initialPid=$agent.Id
$initialStart=$agent.StartTime.ToUniversalTime().ToString('o')
$started=Get-Date
$logPath=[Environment]::ExpandEnvironmentVariables($config.logging.path)
$logObservation=New-AgentLogObservation $logPath
$samples=@()
$deadline=[DateTime]::UtcNow.AddSeconds($DurationSeconds)
try {
    do {
        if((Read-AgentLogObservation $logObservation) -match '\b(ERROR|FATAL)\b|Watchdog:'){throw 'New agent error during default soak'}
        $agent.Refresh()
        if ($agent.HasExited) { throw 'Agent exited during the default-cadence soak.' }
        $client=New-Object Net.Sockets.TcpClient
        try {
            if (-not $client.ConnectAsync('127.0.0.1',6556).Wait(5000)) { throw 'Agent connection timed out.' }
            $client.ReceiveTimeout=15000
            $reader=New-Object IO.StreamReader($client.GetStream())
            $payload=$reader.ReadToEnd()
        } finally { $client.Close() }
        if ($payload -notmatch '(?m)^name=windows-agent-\S+ version=(?!cache_warming)\S+ .*?\butc=(\S+)') { throw 'No complete non-warming snapshot.' }
        $sourceUtc=$Matches[1]
        $age=([DateTimeOffset]::UtcNow-[DateTimeOffset]::Parse($sourceUtc)).TotalSeconds
        # The source timestamp is captured before collection, and the refresh
        # delay follows collection. Permit one additional refresh interval for
        # a complete native collector pass while remaining below the watchdog.
        if ($age -lt -5 -or $age -gt 480) { throw 'Snapshot freshness exceeded the default refresh allowance.' }
        if ($payload -notmatch '\bpayload_bytes=(\d+)' -or [Text.Encoding]::UTF8.GetByteCount($payload) -ne [int]$Matches[1]) { throw 'Payload length mismatch.' }
        if ($payload -notmatch '\bcollectors_failed=0\b' -or $payload -notmatch '\bcollectors_timed_out=0\b') { throw 'Collector failures/timeouts during default soak.' }
        if ($agent.PrivateMemorySize64 -gt 512MB -or $agent.HandleCount -gt 1024) { throw 'Agent exceeded the lab resource bounds.' }
        $samples+=[pscustomobject]@{observedUtc=[DateTime]::UtcNow.ToString('o');snapshotUtc=$sourceUtc;ageSeconds=$age;pid=$initialPid;privateBytes=$agent.PrivateMemorySize64;handles=$agent.HandleCount;cpuMilliseconds=$agent.TotalProcessorTime.TotalMilliseconds}
        $samples | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $OutputDirectory 'samples.json')
        if ([DateTime]::UtcNow -lt $deadline) { Start-Sleep -Seconds 30 }
    } while ([DateTime]::UtcNow -lt $deadline)
    $fresh=@($samples.snapshotUtc | Select-Object -Unique)
    if ($fresh.Count -lt 3 -or ([DateTimeOffset]::Parse($fresh[-1])-[DateTimeOffset]::Parse($fresh[0])).TotalSeconds -lt 480) { throw 'Insufficient advancing default-cadence snapshots.' }
    $current=Get-CimInstance Win32_Service -Filter "Name='LibreNMSWindowsAgent'"
    if ($current.State -ne 'Running' -or [int]$current.ProcessId -ne $initialPid -or $agent.StartTime.ToUniversalTime().ToString('o') -ne $initialStart) { throw 'Service restarted during default soak.' }
    $eventErrors=@()
    $events=@(Get-WinEvent -FilterHashtable @{LogName='System';StartTime=$started} -ErrorAction SilentlyContinue -ErrorVariable eventErrors | Where-Object { $_.Id -eq 7031 -and $_.Message -match 'LibreNMS Windows Agent' })
    if (@($eventErrors | Where-Object FullyQualifiedErrorId -notmatch '^NoMatchingEventsFound').Count) { throw 'Could not read the service event log.' }
    $newErrors=@((Read-AgentLogObservation $logObservation) -split '\r?\n' | Where-Object { $_ -match '\b(ERROR|FATAL)\b|Watchdog:' })
    if ($events.Count -or $newErrors.Count) { throw 'New service failure/watchdog/error evidence during default soak.' }
    if ((Get-FileHash $configPath -Algorithm SHA256).Hash -ne $configHash) { throw 'Configuration changed during soak.' }
    [pscustomobject]@{result='PASS';scriptSha256=$scriptSha256;logObserverSha256=$logObserverSha256;startedUtc=$started.ToUniversalTime().ToString('o');finishedUtc=[DateTime]::UtcNow.ToString('o');durationSeconds=$DurationSeconds;processId=$initialPid;processStartUtc=$initialStart;distinctSnapshots=$fresh.Count;configSha256=$configHash;samples=$samples.Count} | ConvertTo-Json | Set-Content (Join-Path $OutputDirectory 'result.json')
} finally { $agent.Dispose() }
