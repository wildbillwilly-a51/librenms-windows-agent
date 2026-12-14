[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExpectedComputerName,
    [Parameter(Mandatory=$true)][guid]$ExpectedVmUuid,
    [Parameter(Mandatory=$true)][guid]$RunId,
    [Parameter(Mandatory=$true)][string]$SeedMarkerPath,
    [Parameter(Mandatory=$true)][string]$IndependentProbeReceiptPath,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedServiceSha256,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedCoreSha256
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1')
. (Join-Path $PSScriptRoot 'VmAcceptanceTask.ps1')
Assert-NoVmAcceptanceTasks
Assert-DisposableVm -ExpectedComputerName $ExpectedComputerName -ExpectedVmUuid $ExpectedVmUuid -RunId $RunId -SeedMarkerPath $SeedMarkerPath
$observerSha256=(Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash
$pauseHelperSha256=(Get-FileHash (Join-Path $PSScriptRoot 'Invoke-VmWmiPause.ps1') -Algorithm SHA256).Hash
$probe=Get-Content -LiteralPath $IndependentProbeReceiptPath -Raw | ConvertFrom-Json
if($probe.result -ne 'PASS scheduler helper survived actual launch-shell termination' -or -not $probe.exactTaskRemoved -or [guid]$probe.vmUuid -ne $ExpectedVmUuid -or [guid]$probe.runId -ne $RunId -or $probe.observationAfterShellTermination.launchStillAlive -or -not $probe.observationAfterShellTermination.helperAlive -or $probe.observationAfterShellTermination.completionAlreadyExists){throw 'A completed actual-disconnect probe for this exact disposable guest is required'}
if($probe.taskHelperSha256 -ine (Get-FileHash (Join-Path $PSScriptRoot 'VmAcceptanceTask.ps1') -Algorithm SHA256).Hash){throw 'Task helper changed since the disconnect proof'}
$installed=Join-Path $env:ProgramFiles 'LibreNMS\Windows Agent'
foreach($item in @(@('LibreNMS.WindowsAgent.Service.exe',$ExpectedServiceSha256),@('LibreNMS.WindowsAgent.Core.dll',$ExpectedCoreSha256))){if((Get-FileHash (Join-Path $installed $item[0]) -Algorithm SHA256).Hash -ine $item[1]){throw 'Installed runtime differs from exact package'}}
$configPath=Join-Path $env:ProgramData 'LibreNMS\Windows Agent\agent.json'
$originalBytes=[IO.File]::ReadAllBytes($configPath)
$originalHash=(Get-FileHash $configPath -Algorithm SHA256).Hash
$config=Get-Content $configPath -Raw | ConvertFrom-Json
if($config.listener.cacheRefreshSeconds -ne 240 -or $config.listener.watchdogSeconds -ne 900){throw 'Start with default240/900 timings'}
if((Test-Path $OutputDirectory) -and @(Get-ChildItem $OutputDirectory -Force).Count){throw 'Use a new empty output directory'}
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
[IO.File]::WriteAllBytes((Join-Path $OutputDirectory 'original-agent.json'),$originalBytes)
[IO.File]::WriteAllText((Join-Path $OutputDirectory 'original-config-sha256.txt'),$originalHash)
$task=$null;$taskLaunchedUtc=$null;$oldAgent=$null;$safeToRestart=$true;$taskRemoved=$false;$samples=@();$result=$null
$pauseReceipt=Join-Path $OutputDirectory 'wmi-pause.json'
function Read-AgentSnapshot {
    $client=New-Object Net.Sockets.TcpClient
    try{
        if(-not $client.ConnectAsync('127.0.0.1',6556).Wait(3000)){return $null}
        $client.ReceiveTimeout=5000;$reader=New-Object IO.StreamReader($client.GetStream());$text=$reader.ReadToEnd()
        if($text -notmatch '(?m)^name=windows-agent-\S+ version=(?!cache_warming)\S+ .*?\butc=(\S+)'){return $null}
        $utc=$Matches[1]
        if($text -notmatch '\bpayload_bytes=(\d+)'){return $null};$bytes=[int]$Matches[1]
        if($bytes -ne [Text.Encoding]::UTF8.GetByteCount($text) -or $text -notmatch '\bcollectors_failed=0\b' -or $text -notmatch '\bcollectors_timed_out=0\b'){return $null}
        return [pscustomobject]@{sourceUtc=$utc;payloadBytes=$bytes}
    }catch{return $null}finally{$client.Close()}
}
function Read-PauseReceipt {
    if(Test-Path -LiteralPath $pauseReceipt){
        if((Get-Item -LiteralPath $pauseReceipt).Length -gt 32768){throw 'Oversized native helper receipt; do not deserialize provider object graphs'}
        $value=Get-Content -LiteralPath $pauseReceipt -Raw | ConvertFrom-Json
        if([guid]$value.vmUuid -ne $ExpectedVmUuid -or [guid]$value.runId -ne $RunId){throw 'Native receipt belongs to another disposable VM/run'}
        if($value.helperSha256 -ine $pauseHelperSha256 -or $value.observerSha256 -ine $observerSha256){throw 'Native receipt belongs to another helper/observer revision'}
        if([IO.Path]::GetFullPath([string]$value.receiptPath) -ine [IO.Path]::GetFullPath($pauseReceipt)){throw 'Native receipt belongs to another fault output directory'}
        return $value
    }
    return $null
}
function Assert-HelperTaskCompleted {
    param([object]$Task)
    $scheduler=$null;$folder=$null;$registered=$null
    try{
        $scheduler=New-Object -ComObject Schedule.Service
        $scheduler.Connect();$folder=$scheduler.GetFolder('\');$registered=$folder.GetTask($Task.Name)
        $deadline=[DateTime]::UtcNow.AddSeconds(30)
        do{
            if([int]$registered.State -eq 3){
                if([int64]$registered.LastTaskResult -ne 0){throw "Independent helper task failed: $($registered.LastTaskResult)"}
                return
            }
            Start-Sleep -Milliseconds 250
        }while([DateTime]::UtcNow -lt $deadline)
        throw 'Independent helper did not complete cleanly after its terminal receipt'
    }finally{foreach($item in @($registered,$folder,$scheduler)){if($null -ne $item){[void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($item)}}}
}
try{
    $config.listener.cacheRefreshSeconds=5;$config.listener.watchdogSeconds=180
    [IO.File]::WriteAllText($configPath,($config | ConvertTo-Json -Depth 40),[Text.UTF8Encoding]::new($false))
    Copy-Item $configPath (Join-Path $OutputDirectory 'lab-timing-config.json')
    Restart-Service LibreNMSWindowsAgent
    $deadline=[DateTime]::UtcNow.AddSeconds(240)
    do{$before=Read-AgentSnapshot;if($before){break};Start-Sleep -Seconds 2}while([DateTime]::UtcNow -lt $deadline)
    if(-not $before){throw 'No complete healthy snapshot before injection'}
    $svc=Get-CimInstance Win32_Service -Filter "Name='LibreNMSWindowsAgent'"
    $oldAgent=[Diagnostics.Process]::GetProcessById([int]$svc.ProcessId);$null=$oldAgent.Handle
    $oldPid=$oldAgent.Id;$oldStart=$oldAgent.StartTime.ToUniversalTime()
    $logPath=[Environment]::ExpandEnvironmentVariables($config.logging.path)
    $baselineLines=@(Get-Content -LiteralPath $logPath).Count
    $started=Get-Date
    $latestSuspendUtc=[DateTime]::UtcNow.AddSeconds(240)
    $arguments=@('-ExpectedComputerName',$ExpectedComputerName,'-ExpectedVmUuid',$ExpectedVmUuid.ToString(),'-RunId',$RunId.ToString(),'-SeedMarkerPath',$SeedMarkerPath,'-AgentProcessId',[string]$oldPid,'-AgentStartedUtc',$oldStart.ToString('o'),'-LogPath',$logPath,'-BaselineLogLines',[string]$baselineLines,'-LatestSuspendUtc',$latestSuspendUtc.ToString('o'),'-ObserverSha256',$observerSha256,'-ReceiptPath',$pauseReceipt)
    $task=New-VmAcceptanceTask -ScriptPath (Join-Path $PSScriptRoot 'Invoke-VmWmiPause.ps1') -ArgumentList $arguments -OutputDirectory $OutputDirectory
    $task | ConvertTo-Json | Set-Content (Join-Path $OutputDirectory 'task.json')
    $taskLaunchedUtc=[DateTime]::UtcNow;$safeToRestart=$false
    Start-VmAcceptanceTask $task
    # Existing observer uses only files/TCP/process handles until release proof.
    $deadline=$taskLaunchedUtc.AddSeconds(600)
    do{
        $snapshot=Read-AgentSnapshot
        $samples+=[pscustomobject]@{observedUtc=[DateTime]::UtcNow.ToString('o');snapshotUtc=$(if($snapshot){$snapshot.sourceUtc}else{''});oldAgentExited=$oldAgent.HasExited}
        $pause=Read-PauseReceipt
        if($pause){break}
        if((Test-Path (Join-Path $OutputDirectory 'helper-error.txt')) -and -not (Test-Path ($pauseReceipt+'.started'))){$safeToRestart=$true;throw 'Helper failed before suspension; fault is inconclusive'}
        Start-Sleep -Seconds 2
    }while([DateTime]::UtcNow -lt $deadline)
    $samples | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $OutputDirectory 'stall-samples.json')
    if(-not $pause){throw 'Helper exceeded the observer deadline; bounded cleanup will check release proof'}
    if(-not $pause.safeToRestart){throw 'Native provider release failed; power off this disposable VM'}
    $safeToRestart=$true
    if(-not $pause.cleanupSucceeded -or -not $pause.agentExitObserved -or $pause.newProviderPids.Count -or $pause.faultError -or -not $pause.suspended.Count){throw 'No conclusive, cleanly completed original-provider WMI fault'}
    Assert-HelperTaskCompleted $task
    $maxStall=0
    foreach($group in ($samples | Where-Object {$_.snapshotUtc -and [DateTime]::Parse($_.observedUtc).ToUniversalTime() -ge [DateTime]::Parse($pause.suspendedUtc).ToUniversalTime()} | Group-Object snapshotUtc)){
        $ordered=@($group.Group | Sort-Object observedUtc)
        if($ordered.Count -gt 1){$maxStall=[Math]::Max($maxStall,([DateTime]$ordered[-1].observedUtc-[DateTime]$ordered[0].observedUtc).TotalSeconds)}
    }
    if($maxStall -lt 150){throw 'Unchanged snapshot interval shorter than150s; fault inconclusive'}
    $reasons=@(Get-Content -LiteralPath $logPath | Select-Object -Skip $baselineLines | Where-Object {$_ -match 'Watchdog: no collector snapshot completed.*collector running: (os|uptime|cpu|memory|disks|performance_depth|active_directory|sql_server|factorytalk|horizon|windows_update)\b'})
    if(-not $reasons.Count){throw 'Expected snapshot watchdog reason naming a WMI-dependent collector is missing'}
    $reasons | Set-Content (Join-Path $OutputDirectory 'watchdog-reasons.txt')
    $deadline=[DateTime]::UtcNow.AddSeconds(240)
    do{
        $newAgent=@([Diagnostics.Process]::GetProcessesByName('LibreNMS.WindowsAgent.Service') | Where-Object Id -ne $oldPid)
        $after=Read-AgentSnapshot
        if($newAgent.Count -eq 1 -and $after -and [DateTimeOffset]::Parse($after.sourceUtc) -gt [DateTimeOffset]::Parse($pause.finishedUtc)){break}
        Start-Sleep -Seconds 2
    }while([DateTime]::UtcNow -lt $deadline)
    if($newAgent.Count -ne 1 -or -not $after -or [DateTimeOffset]::Parse($after.sourceUtc) -le [DateTimeOffset]::Parse($pause.finishedUtc)){throw 'No automatic new process and healthy post-resume snapshot'}
    $events=@(Get-WinEvent -FilterHashtable @{LogName='System';Id=7031;StartTime=$started} | Where-Object Message -match 'LibreNMS Windows Agent')
    if(-not $events.Count){throw 'SCM7031 recovery event missing'}
    $events | Select-Object TimeCreated,Id,Message | ConvertTo-Json | Set-Content (Join-Path $OutputDirectory 'scm-events.json')
    $exitKind='Exit(1)'
    if($pause.agentExitCode -ne 1){
        $failFast=@(Get-WinEvent -FilterHashtable @{LogName='Application';StartTime=$started} -ErrorAction SilentlyContinue | Where-Object Message -match 'LibreNMS Windows Agent watchdog:')
        if(-not $failFast.Count){throw 'Non-Exit(1) termination lacks explicit FailFast evidence'}
        $exitKind='FailFast backstop'
        $failFast | Select-Object TimeCreated,Id,ProviderName,Message | ConvertTo-Json | Set-Content (Join-Path $OutputDirectory 'failfast-events.json')
    }
    $result=[ordered]@{result='PASS';scope='Accelerated5/180 WMI mechanism, not default-cadence qualification';oldPid=$oldPid;newPid=$newAgent[0].Id;exitCode=$pause.agentExitCode;exitKind=$exitKind;before=$before;after=$after;unchangedSnapshotSeconds=$maxStall}
}finally{
    if($taskLaunchedUtc -and -not $safeToRestart){
        $deadline=$taskLaunchedUtc.AddSeconds(720)
        do{$release=Read-PauseReceipt;if($release -and $release.safeToRestart){$safeToRestart=$true;break};Start-Sleep -Seconds 3}while([DateTime]::UtcNow -lt $deadline)
    }
    if(-not $safeToRestart){
        [ordered]@{safeToRestart=$false;task=$task;action='Power off only the disposable VM before further work'} | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $OutputDirectory 'cleanup-state.json')
        throw 'Resume proof missing: power off this disposable VM; do not restart services or delete the resumer task'
    }
    if($task){Remove-VmAcceptanceTask $task;$taskRemoved=$true}
    [IO.File]::WriteAllBytes($configPath,$originalBytes)
    Restart-Service LibreNMSWindowsAgent
    if((Get-FileHash $configPath -Algorithm SHA256).Hash -ne $originalHash){throw 'Original configuration bytes were not restored'}
    [ordered]@{safeToRestart=$true;taskRemoved=$taskRemoved;originalConfigSha256=$originalHash;defaultsRestored=$true} | ConvertTo-Json | Set-Content (Join-Path $OutputDirectory 'cleanup-state.json')
    if($oldAgent){$oldAgent.Dispose()}
}
if($result){$result.taskRemoved=$taskRemoved;$result.configSha256Restored=$originalHash;$result.helperSha256=$pauseHelperSha256;$result.observerSha256=$observerSha256;$result | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $OutputDirectory 'result.json');$result | ConvertTo-Json -Depth 5}
