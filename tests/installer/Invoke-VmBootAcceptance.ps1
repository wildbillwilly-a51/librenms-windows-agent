[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExpectedComputerName,
    [Parameter(Mandatory=$true)][guid]$ExpectedVmUuid,
    [Parameter(Mandatory=$true)][guid]$RunId,
    [Parameter(Mandatory=$true)][string]$SeedMarkerPath,
    [Parameter(Mandatory=$true)][string]$ShutdownReceiptPath,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedServiceSha256,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedCoreSha256,
    [Parameter(Mandatory=$true)][version]$ExpectedVersion,
    [ValidateRange(1,55)][int]$MaximumStartupSeconds=55
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1')
. (Join-Path $PSScriptRoot 'VmAcceptanceTask.ps1')
. (Join-Path $PSScriptRoot 'AgentLogContinuity.ps1')
. (Join-Path $PSScriptRoot 'VmShutdownChain.ps1')
Assert-NoVmAcceptanceTasks
Assert-DisposableVm -ExpectedComputerName $ExpectedComputerName -ExpectedVmUuid $ExpectedVmUuid -RunId $RunId -SeedMarkerPath $SeedMarkerPath
if((Test-Path -LiteralPath $OutputDirectory) -and @(Get-ChildItem -LiteralPath $OutputDirectory -Force).Count){throw 'Use a new empty boot output directory'}
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
$result=[ordered]@{result='FAIL';scriptSha256=(Get-FileHash $PSCommandPath -Algorithm SHA256).Hash;identityGuardSha256=(Get-FileHash (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1') -Algorithm SHA256).Hash;taskInterlockSha256=(Get-FileHash (Join-Path $PSScriptRoot 'VmAcceptanceTask.ps1') -Algorithm SHA256).Hash;logObserverSha256=(Get-FileHash (Join-Path $PSScriptRoot 'AgentLogContinuity.ps1') -Algorithm SHA256).Hash;observerStartedService=$false;observedUtc=[DateTime]::UtcNow.ToString('o')}
$result.shutdownChainVerifierSha256=(Get-FileHash (Join-Path $PSScriptRoot 'VmShutdownChain.ps1') -Algorithm SHA256).Hash
try{
    $before=Get-Content -LiteralPath $ShutdownReceiptPath -Raw | ConvertFrom-Json
    $result.shutdownReceiptSha256=(Get-FileHash -LiteralPath $ShutdownReceiptPath -Algorithm SHA256).Hash
    if([guid]$before.runId -ne $RunId -or [guid]$before.vmUuid -ne $ExpectedVmUuid -or [long]$before.systemEventRecordId -le 0){throw 'Shutdown receipt is not bound to this VM, run and event-log baseline'}
    $boot=(Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToUniversalTime()
    if($boot -le [DateTimeOffset]::Parse($before.lastBootUtc).UtcDateTime){throw 'A new guest boot was not established'}
    $result.bootUtc=$boot.ToString('o')
    $configPath=Join-Path $env:ProgramData 'LibreNMS\Windows Agent\agent.json'
    if((Get-FileHash $configPath -Algorithm SHA256).Hash -ine $before.configSha256){throw 'Configuration changed across boot'}
    $result.configSha256=$before.configSha256
    $config=Get-Content $configPath -Raw | ConvertFrom-Json
    if($config.listener.cacheRefreshSeconds -ne 240 -or $config.listener.watchdogSeconds -ne 900){throw 'Default timings changed'}
    $installed=Join-Path $env:ProgramFiles 'LibreNMS\Windows Agent'
    foreach($entry in @(@('LibreNMS.WindowsAgent.Core.dll',$ExpectedCoreSha256),@('LibreNMS.WindowsAgent.Service.exe',$ExpectedServiceSha256))){
        if((Get-FileHash (Join-Path $installed $entry[0]) -Algorithm SHA256).Hash -ine $entry[1]){throw 'Runtime differs from the exact package'}
    }
    $recordId=[long]$before.systemEventRecordId
    $events=@(Get-WinEvent -LogName System -FilterXPath "*[System[(EventRecordID > $recordId) and (EventID=1 or EventID=12 or EventID=13 or EventID=20 or EventID=41 or EventID=109 or EventID=1074 or EventID=6005 or EventID=6006 or EventID=6008 or EventID=7000 or EventID=7009 or EventID=7011 or EventID=7022 or EventID=7023 or EventID=7024 or EventID=7031 or EventID=7034 or EventID=7036)]]" -ErrorAction Stop)
    $starts=@($events | Where-Object Id -eq 6005)
    if($starts.Count -ne 1){throw 'Exactly one Event Log startup since the controlled shutdown is required'}
    $result.eventLogStartupRecordId=$starts[0].RecordId
    $result.shutdownChain=Get-VmShutdownChainProof -Events @($events|ForEach-Object {ConvertTo-VmShutdownEvent $_}) -BaselineRecordId $recordId -RequestUtc $before.utc -PreviousBootUtc $before.lastBootUtc -CurrentBootUtc $boot
    $result.eventLogStartupUtc=($starts | Sort-Object TimeCreated | Select-Object -First 1).TimeCreated.ToUniversalTime().ToString('o')
    if(@($events | Where-Object {$_.Id -ge 7000 -and [string]::IsNullOrWhiteSpace($_.Message)}).Count){throw 'SCM event could not be rendered; startup evidence is incomplete'}
    $agentEvents=@($events | Where-Object {$_.TimeCreated.ToUniversalTime() -ge $boot -and $_.Message -match 'LibreNMS'})
    $result.agentEvents=@($agentEvents | ForEach-Object {[pscustomobject]@{id=$_.Id;utc=$_.TimeCreated.ToUniversalTime().ToString('o');message=$_.Message}})
    if(@($agentEvents | Where-Object Id -in @(7000,7009,7011,7022,7023,7024,7031,7034)).Count){throw 'Agent failure during automatic startup'}
    if(@($agentEvents | Where-Object {$_.Id -eq 7036 -and $_.Message -match 'entered the stopped state'}).Count){throw 'Agent stopped during the current boot'}
    $svc=Get-CimInstance Win32_Service -Filter "Name='LibreNMSWindowsAgent'"
    if($svc.State -ne 'Running' -or $svc.StartMode -ne 'Auto'){throw 'Agent did not start automatically'}
    $process=[Diagnostics.Process]::GetProcessById([int]$svc.ProcessId)
    $processStart=$process.StartTime.ToUniversalTime()
    if($processStart -lt $boot){throw 'Agent process predates the new boot'}
    $result.processId=$process.Id;$result.processStartUtc=$processStart.ToString('o')
    $logPath=[Environment]::ExpandEnvironmentVariables($config.logging.path)
    $complete=@([Text.Encoding]::UTF8.GetString((Read-AgentSharedLogBytes $logPath)) -split '\r?\n' | Where-Object {$_ -match '^\d{4}-' -and [DateTimeOffset]::Parse($_.Split(' ')[0]).UtcDateTime -ge $boot -and $_ -match 'Service startup complete:'})
    if($complete.Count -ne 1){throw 'Exactly one current-boot startup completion is required'}
    $line=$complete[0]
    if($line -notmatch 'process_started_utc=(\S+) onstart_entered_utc=(\S+) config_loaded_utc=(\S+) listener_ready_utc=(\S+)\.$'){throw 'Startup phase fields missing'}
    $loggedProcess=[DateTimeOffset]::Parse($Matches[1]).UtcDateTime
    $entered=[DateTimeOffset]::Parse($Matches[2]).UtcDateTime
    $loaded=[DateTimeOffset]::Parse($Matches[3]).UtcDateTime
    $ready=[DateTimeOffset]::Parse($Matches[4]).UtcDateTime
    $completed=[DateTimeOffset]::Parse($line.Split(' ')[0]).UtcDateTime
    $changes=@($events | Where-Object {$_.Id -eq 1 -and $_.ProviderName -eq 'Microsoft-Windows-Kernel-General'})
    $result.clockChanges=@($changes | ForEach-Object {
        $xml=[xml]$_.ToXml()
        $oldValue=@($xml.Event.EventData.Data | Where-Object Name -eq OldTime)
        $newValue=@($xml.Event.EventData.Data | Where-Object Name -eq NewTime)
        if($oldValue.Count -ne 1 -or $newValue.Count -ne 1){throw 'Cannot locate a clock change relative to startup; boot is uncountable'}
        $oldTime=[DateTimeOffset]::Parse($oldValue[0].InnerText).UtcDateTime
        $newTime=[DateTimeOffset]::Parse($newValue[0].InnerText).UtcDateTime
        $low=if($oldTime -lt $newTime){$oldTime}else{$newTime}
        $high=if($oldTime -gt $newTime){$oldTime}else{$newTime}
        $eventTime=$_.TimeCreated.ToUniversalTime()
        $overlaps=($low -le $completed -and $high -ge $processStart) -or ($eventTime -ge $processStart -and $eventTime -le $completed)
        [pscustomobject]@{utc=$eventTime.ToString('o');oldUtc=$oldTime.ToString('o');newUtc=$newTime.ToString('o');stepSeconds=($newTime-$oldTime).TotalSeconds;overlapsStartup=$overlaps}
    })
    if(@($result.clockChanges | Where-Object overlapsStartup).Count){throw 'Clock changed during startup; wall-clock budget evidence is uncountable'}
    if($loggedProcess.Ticks -ne $processStart.Ticks -or $entered -lt $processStart -or $loaded -lt $entered -or $ready -lt $loaded -or $completed -lt $ready){throw 'Startup phases are stale or out of order'}
    $elapsed=($completed-$entered).TotalSeconds
    $result.startup=[ordered]@{processStartedUtc=$loggedProcess.ToString('o');onstartEnteredUtc=$entered.ToString('o');configLoadedUtc=$loaded.ToString('o');listenerReadyUtc=$ready.ToString('o');completedUtc=$completed.ToString('o');processToOnStartSeconds=($entered-$loggedProcess).TotalSeconds;onStartToConfigSeconds=($loaded-$entered).TotalSeconds;configToListenerSeconds=($ready-$loaded).TotalSeconds;onStartToCompletionSeconds=$elapsed;requestedBudgetMarginSeconds=60-$elapsed;maximumStartupSeconds=$MaximumStartupSeconds}
    if($elapsed -gt $MaximumStartupSeconds){throw 'Startup did not retain the required margin within its 60-second request'}
    foreach($profile in @('Domain','Private')){
        $rules=@(Get-NetFirewallRule -DisplayName "LibreNMS Windows Agent TCP 6556 ($profile)")
        if($rules.Count -ne 1 -or [string]$rules[0].Enabled -ne 'True'){throw 'Managed firewall identity changed'}
        $actual=(@(($rules[0] | Get-NetFirewallAddressFilter).RemoteAddress) | Sort-Object) -join ','
        $expected=(@($config.listener.allowedClients) | Sort-Object) -join ','
        if(-not $expected){$expected='Any'}
        if($actual -ne $expected -or ($rules[0] | Get-NetFirewallApplicationFilter).Program -ine (Join-Path $installed 'LibreNMS.WindowsAgent.Service.exe')){throw 'Managed firewall source or executable changed'}
    }
    $deadline=[DateTime]::UtcNow.AddSeconds(180);$healthy=$false
    do{
        $client=New-Object Net.Sockets.TcpClient
        try{
            if($client.ConnectAsync('127.0.0.1',6556).Wait(3000)){
                $client.ReceiveTimeout=5000;$reader=New-Object IO.StreamReader($client.GetStream());$text=$reader.ReadToEnd()
                if($text -match '(?m)^name=windows-agent-\S+ version=(\S+) .*?\butc=(\S+)'){
                    $version=$Matches[1];$source=[DateTimeOffset]::Parse($Matches[2]);$age=([DateTimeOffset]::UtcNow-$source).TotalSeconds
                    if($version -eq $ExpectedVersion.ToString() -and $source.UtcDateTime -gt $boot -and $age -ge -5 -and $age -le 480 -and $text -match '\bpayload_bytes=(\d+)'){
                        $bytes=[int]$Matches[1]
                        $healthy=$bytes -eq [Text.Encoding]::UTF8.GetByteCount($text) -and $text -match '\bcollectors_failed=0\b' -and $text -match '\bcollectors_timed_out=0\b'
                        if($healthy){$result.sourceUtc=$source.ToString('o');$result.sourceAgeSeconds=$age;$result.payloadBytes=$bytes;break}
                    }
                }
            }
        }catch{$healthy=$false}finally{$client.Close()}
        Start-Sleep -Seconds 3
    }while([DateTime]::UtcNow -lt $deadline)
    if(-not $healthy){throw 'No complete fresh healthy post-boot observation'}
    $current=Get-CimInstance Win32_Service -Filter "Name='LibreNMSWindowsAgent'"
    if($current.State -ne 'Running' -or [int]$current.ProcessId -ne $process.Id){throw 'Agent restarted during boot observation'}
    $result.result='PASS automatic startup, budget margin and fresh complete telemetry'
}catch{$result.error=$_.Exception.Message;throw}finally{
    $result | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $OutputDirectory 'result.json')
}
$result | ConvertTo-Json -Depth 6
