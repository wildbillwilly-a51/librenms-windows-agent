[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExpectedComputerName,
    [Parameter(Mandatory=$true)][guid]$ExpectedVmUuid,
    [Parameter(Mandatory=$true)][guid]$RunId,
    [Parameter(Mandatory=$true)][string]$SeedMarkerPath,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedCoreSha256,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedServiceSha256,
    [Parameter(Mandatory=$true)][ValidateSet('occupied-port','bad-json','missing-config')][string]$Case,
    [switch]$ObserveExitCode
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'VmAcceptanceTask.ps1')
Assert-NoVmAcceptanceTasks
. (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1')
Assert-DisposableVm -ExpectedComputerName $ExpectedComputerName -ExpectedVmUuid $ExpectedVmUuid -RunId $RunId -SeedMarkerPath $SeedMarkerPath
if($ObserveExitCode -and $Case -ne 'occupied-port'){throw 'Observation mode is only for the retained-package port-failure baseline'}
$installed=Join-Path $env:ProgramFiles 'LibreNMS\Windows Agent'
foreach($entry in @(@('LibreNMS.WindowsAgent.Core.dll',$ExpectedCoreSha256),@('LibreNMS.WindowsAgent.Service.exe',$ExpectedServiceSha256))){
    if((Get-FileHash (Join-Path $installed $entry[0]) -Algorithm SHA256).Hash -ine $entry[1]){throw 'Installed runtime differs from the pinned package'}
}
$configPath=Join-Path $env:ProgramData 'LibreNMS\Windows Agent\agent.json'
$original=[IO.File]::ReadAllBytes($configPath)
$originalHash=(Get-FileHash $configPath -Algorithm SHA256).Hash
$originalAcl=Get-Acl -LiteralPath $configPath
$originalSddl=$originalAcl.Sddl
$config=Get-Content $configPath -Raw|ConvertFrom-Json
if($config.listener.address -ne '0.0.0.0' -or $config.listener.port -ne 6556 -or $config.listener.cacheRefreshSeconds -ne 240 -or $config.listener.watchdogSeconds -ne 900){throw 'Use the default listener/timings for this fixture'}
$record=Get-CimInstance Win32_Service -Filter "Name='LibreNMSWindowsAgent'"
if($record.State -ne 'Running' -or $record.StartMode -ne 'Auto' -or $record.PathName -notmatch [regex]::Escape($configPath)){throw 'Expected the running installed automatic service and protected config path'}
$failureFlag=Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\LibreNMSWindowsAgent' -ErrorAction Stop
if($failureFlag -and $failureFlag.FailureActionsOnNonCrashFailures){throw 'Preserve the configured failure policy; fixture requires no recovery loop for normal start failures'}
if((Test-Path $OutputDirectory) -and @(Get-ChildItem $OutputDirectory -Force).Count){throw 'Use a new empty evidence directory'}
New-Item -ItemType Directory -Force $OutputDirectory|Out-Null
[IO.File]::WriteAllBytes((Join-Path $OutputDirectory 'original-agent.json'),$original)
function Get-ManagedFirewallSnapshot {
    $rows=@()
    foreach($profile in @('Domain','Private')){
        $rules=@(Get-NetFirewallRule -DisplayName "LibreNMS Windows Agent TCP 6556 ($profile)" -ErrorAction Stop)
        if($rules.Count -ne 1){throw 'Expected one managed rule per profile'}
        $rule=$rules[0]
        $rows+=[pscustomobject]@{name=[string]$rule.DisplayName;enabled=[string]$rule.Enabled;profile=[string]$rule.Profile;action=[string]$rule.Action;remote=(@(($rule|Get-NetFirewallAddressFilter).RemoteAddress)|Sort-Object)-join ','}
    }
    return ($rows|ConvertTo-Json -Compress)
}
$firewallBefore=Get-ManagedFirewallSnapshot
$listener=$null;$result=$null
try{
    Stop-Service LibreNMSWindowsAgent -Force
    (Get-Service LibreNMSWindowsAgent).WaitForStatus('Stopped',[TimeSpan]::FromSeconds(30))
    if(@(Get-Process LibreNMS.WindowsAgent.Service -ErrorAction SilentlyContinue).Count){throw 'Original agent process did not exit before the startup fault'}
    if($Case -eq 'occupied-port'){
        $listener=New-Object Net.Sockets.TcpListener([Net.IPAddress]::Any,6556)
        $listener.Server.ExclusiveAddressUse=$true;$listener.Start()
    }elseif($Case -eq 'bad-json'){
        [IO.File]::WriteAllText($configPath,'{ intentionally invalid acceptance JSON',[Text.UTF8Encoding]::new($false))
    }else{
        Remove-Item -LiteralPath $configPath -Force
    }
    $started=Get-Date;$startError=''
    try{Start-Service LibreNMSWindowsAgent -ErrorAction Stop}catch{$startError=$_.Exception.Message}
    Start-Sleep -Seconds 3
    if($Case -ne 'missing-config' -and -not $ObserveExitCode){
        # Observe beyond the MSI's 60-second recovery delay before restoration.
        $deadline=$started.ToUniversalTime().AddSeconds(65)
        do{
            $pending=Get-CimInstance Win32_Service -Filter "Name='LibreNMSWindowsAgent'"
            if($pending.State -ne 'Stopped' -or [int]$pending.ProcessId -ne 0){throw 'Startup failure did not remain stopped through the recovery window'}
            if([DateTime]::UtcNow -lt $deadline){Start-Sleep -Seconds 5}
        }while([DateTime]::UtcNow -lt $deadline)
    }
    $state=Get-CimInstance Win32_Service -Filter "Name='LibreNMSWindowsAgent'"
    $applicationErrors=@()
    $application=@(Get-WinEvent -FilterHashtable @{LogName='Application';StartTime=$started} -ErrorAction SilentlyContinue -ErrorVariable applicationErrors|Where-Object {$_.ProviderName -match 'LibreNMS' -or $_.Message -match 'LibreNMS.WindowsAgent'}|ForEach-Object {[pscustomobject]@{id=$_.Id;level=[int]$_.Level;provider=[string]$_.ProviderName;utc=$_.TimeCreated.ToUniversalTime().ToString('o');message=[string]$_.Message}})
    if(@($applicationErrors|Where-Object FullyQualifiedErrorId -notmatch '^NoMatchingEventsFound').Count){throw 'Could not inspect the Application event log'}
    $systemErrors=@()
    $system=@(Get-WinEvent -FilterHashtable @{LogName='System';StartTime=$started} -ErrorAction SilentlyContinue -ErrorVariable systemErrors|Where-Object {$_.ProviderName -eq 'Service Control Manager' -and $_.Message -match 'LibreNMS'}|ForEach-Object {[pscustomobject]@{id=$_.Id;utc=$_.TimeCreated.ToUniversalTime().ToString('o');message=[string]$_.Message}})
    if(@($systemErrors|Where-Object FullyQualifiedErrorId -notmatch '^NoMatchingEventsFound').Count){throw 'Could not inspect the System event log'}
    $listeners=@(Get-NetTCPConnection -State Listen -LocalPort 6556 -ErrorAction SilentlyContinue)
    $result=[ordered]@{observedSeconds=([DateTime]::UtcNow-$started.ToUniversalTime()).TotalSeconds;result='OBSERVED, no acceptance claim';case=$Case;scriptSha256=(Get-FileHash $PSCommandPath -Algorithm SHA256).Hash;state=[string]$state.State;exitCode=[long]$state.ExitCode;serviceSpecificExitCode=[long]$state.ServiceSpecificExitCode;pid=[int]$state.ProcessId;startError=$startError;listenerOwners=@($listeners|ForEach-Object {[int]$_.OwningProcess});application=$application;system=$system;coreSha256=$ExpectedCoreSha256;serviceSha256=$ExpectedServiceSha256}
    $result|ConvertTo-Json -Depth 5|Set-Content (Join-Path $OutputDirectory 'observation.json')
    if($Case -eq 'missing-config'){
        if($state.State -ne 'Running' -or $startError){throw 'Missing config must retain the documented default-config startup behavior'}
        if(-not @($listeners|Where-Object OwningProcess -eq ([int]$state.ProcessId)).Count){throw 'Default-config service did not bind its listener'}
    }else{
        if($state.State -ne 'Stopped' -or [int]$state.ProcessId -ne 0 -or -not $startError){throw 'The intentional startup fault did not fail closed'}
        if($Case -eq 'occupied-port'){
            if(@($listeners|Where-Object OwningProcess -ne $PID).Count){throw 'An unexpected process owns the fault listener'}
        }elseif($listeners.Count){throw 'Bad configuration must not open a listener'}
        if(-not $ObserveExitCode){
            if([long]$state.ExitCode -ne 1064 -or [long]$state.ServiceSpecificExitCode -ne 0){throw 'Expected clean ServiceBase STOPPED status with ERROR_EXCEPTION_IN_SERVICE (1064)'}
            $marker=if($Case -eq 'occupied-port'){'System.Net.Sockets.SocketException'}else{'System.ArgumentException'}
            $autoLog=@($application|Where-Object {$_.provider -eq 'LibreNMSWindowsAgent' -and $_.id -eq 0 -and $_.level -eq 2 -and $_.message -match 'Service cannot be started' -and $_.message.Contains($marker)})
            if($autoLog.Count -ne 1){throw 'Expected exactly one case-specific ServiceBase Application error'}
            if($Case -eq 'bad-json' -and $autoLog[0].message -notmatch 'JavaScriptObjectDeserializer|JavaScriptSerializer'){throw 'Bad JSON failure did not originate in the serializer'}
            if(@($application|Where-Object {($_.provider -eq '.NET Runtime' -and $_.id -eq 1026) -or ($_.provider -eq 'Application Error' -and $_.id -eq 1000)}).Count){throw 'Unexpected agent process crash event'}
            if(@($system|Where-Object {$_.id -in @(7031,7034) -or ($_.id -eq 7036 -and $_.message -match 'running state')}).Count){throw 'Unexpected crash or recovery startup'}
        }
    }
    if(-not $ObserveExitCode){$result.result='PASS startup failure/default behavior'}
}finally{
    if((Get-Service LibreNMSWindowsAgent).Status -ne 'Stopped'){Stop-Service LibreNMSWindowsAgent -Force}
    (Get-Service LibreNMSWindowsAgent).WaitForStatus('Stopped',[TimeSpan]::FromSeconds(30))
    if($listener){$listener.Stop()}
    [IO.File]::WriteAllBytes($configPath,$original)
    if((Get-Acl -LiteralPath $configPath).Sddl -cne $originalSddl){Set-Acl -LiteralPath $configPath -AclObject $originalAcl}
    if((Get-Acl -LiteralPath $configPath).Sddl -cne $originalSddl){throw 'Config security descriptor restoration failed'}
    Start-Service LibreNMSWindowsAgent
    if((Get-Service LibreNMSWindowsAgent).Status -ne 'Running' -or (Get-FileHash $configPath -Algorithm SHA256).Hash -ine $originalHash){throw 'Protected service/config restoration failed'}
    if((Get-ManagedFirewallSnapshot) -cne $firewallBefore){throw 'Startup test changed managed firewall policy'}
    [ordered]@{configSha256=$originalHash;restored=$true;serviceRunning=$true;firewallUnchanged=$true;configSecurityDescriptorUnchanged=$true}|ConvertTo-Json|Set-Content (Join-Path $OutputDirectory 'cleanup.json')
}
if($result){$result|ConvertTo-Json -Depth 5|Set-Content (Join-Path $OutputDirectory 'result.json');$result|ConvertTo-Json -Depth 5}
