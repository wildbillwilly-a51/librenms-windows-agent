[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExpectedComputerName,
    [Parameter(Mandatory=$true)][guid]$ExpectedVmUuid,
    [Parameter(Mandatory=$true)][guid]$RunId,
    [Parameter(Mandatory=$true)][string]$SeedMarkerPath,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedHelperSha256,
    [Parameter(Mandatory=$true)][ValidateSet('recover','manual','disabled','bad-json','budget')][string]$Case
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'VmAcceptanceTask.ps1')
Assert-NoVmAcceptanceTasks
. (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1')
Assert-DisposableVm -ExpectedComputerName $ExpectedComputerName -ExpectedVmUuid $ExpectedVmUuid -RunId $RunId -SeedMarkerPath $SeedMarkerPath
if(Test-Path -LiteralPath $OutputDirectory){throw 'Preserve previous recovery test evidence'}
New-Item -ItemType Directory $OutputDirectory|Out-Null
$helper='C:\Program Files\LibreNMS\Windows Agent\LibreNMS.WindowsAgent.StartupRecovery.exe'
if((Get-FileHash $helper -Algorithm SHA256).Hash -ine $ExpectedHelperSha256){throw 'Installed recovery helper differs from the exact package'}
$serviceKey='HKLM:\SYSTEM\CurrentControlSet\Services\LibreNMSWindowsAgent'
$stateKey=Join-Path $serviceKey 'StartupRecovery'
$originalPath=[string](Get-ItemProperty $serviceKey).ImagePath
$originalStart=[int](Get-ItemProperty $serviceKey).Start
if($originalStart -ne 2 -or (Get-Service LibreNMSWindowsAgent).Status -ne 'Running'){throw 'Require healthy Auto service before fault injection'}
$config='C:\ProgramData\LibreNMS\Windows Agent\agent.json'
$configBytes=[IO.File]::ReadAllBytes($config)
$configHash=(Get-FileHash $config -Algorithm SHA256).Hash
$scheduler=New-Object -ComObject Schedule.Service;$scheduler.Connect()
$task=$scheduler.GetFolder('\LibreNMS').GetTask('Windows Agent Startup Recovery')
$task.Xml|Set-Content (Join-Path $OutputDirectory 'task-before.xml')
$historyName='Microsoft-Windows-TaskScheduler/Operational'
$history=New-Object System.Diagnostics.Eventing.Reader.EventLogConfiguration($historyName)
$historyWasEnabled=$history.IsEnabled
$attemptsBefore=0
if(Test-Path $stateKey){$attemptsBefore=[int](Get-ItemProperty $stateKey).Attempts}
function Read-State {
    $s=Get-CimInstance Win32_Service -Filter "Name='LibreNMSWindowsAgent'" -OperationTimeoutSec 15
    [ordered]@{state=[string]$s.State;pid=[int]$s.ProcessId;exitCode=[long]$s.ExitCode;mode=[string]$s.StartMode}
}
function Read-Attempts {if(Test-Path $stateKey){[int](Get-ItemProperty $stateKey).Attempts}else{0}}
function Test-TaskActionCode($Event,[int]$Code) {
    $node=([xml]$Event.ToXml()).Event.EventData.Data.Where({$_.Name -eq 'ResultCode'})
    if(@($node).Count -ne 1){return $false}
    $raw=[uint64]::Parse([string]$node.InnerText)
    # Native ActionCompleted can report HRESULT_FROM_WIN32(exitCode).
    # LastTaskResult can instead describe an ignored concurrent repetition.
    return $raw -eq [uint64]$Code -or ($Code -ne 0 -and $raw -eq (2147942400L+$Code))
}
$fixture=Join-Path $OutputDirectory 'NoDispatcher.exe'
$fixtureLog=Join-Path $OutputDirectory 'fixture-starts.txt'
$source=@'
using System;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
public static class RecoveryAcceptanceFixture {
 public static void Main(string[] args) {
  File.AppendAllText(args[0],DateTime.UtcNow.ToString("o")+" "+System.Diagnostics.Process.GetCurrentProcess().Id+Environment.NewLine);
  Thread.Sleep(300000);
 }
 public static void SetPath(string path) {
  var scm=OpenSCManager(null,null,1); if(scm==IntPtr.Zero)throw new Win32Exception();
  try {var service=OpenService(scm,"LibreNMSWindowsAgent",2);if(service==IntPtr.Zero)throw new Win32Exception();
   try {if(!ChangeServiceConfig(service,-1,-1,-1,path,null,IntPtr.Zero,null,null,null,null))throw new Win32Exception();}
   finally {CloseServiceHandle(service);}}
  finally {CloseServiceHandle(scm);}
 }
 [DllImport("advapi32.dll",CharSet=CharSet.Unicode,SetLastError=true)]static extern IntPtr OpenSCManager(string m,string d,int a);
 [DllImport("advapi32.dll",CharSet=CharSet.Unicode,SetLastError=true)]static extern IntPtr OpenService(IntPtr m,string n,int a);
 [DllImport("advapi32.dll",CharSet=CharSet.Unicode,SetLastError=true)]static extern bool ChangeServiceConfig(IntPtr s,int t,int a,int e,string p,string g,IntPtr tag,string deps,string u,string pw,string display);
 [DllImport("advapi32.dll")]static extern bool CloseServiceHandle(IntPtr h);
}
'@
Add-Type -TypeDefinition $source -OutputAssembly $fixture -OutputType ConsoleApplication
[void][Reflection.Assembly]::LoadFrom($fixture)
$start=Get-Date
$fixtureProcess=$null
$result=[ordered]@{case=$Case;result='INCOMPLETE';helperSha256=$ExpectedHelperSha256;attemptsBefore=$attemptsBefore;startedUtc=$start.ToUniversalTime().ToString('o');cleanupErrors=@()}
try {
    if(-not $historyWasEnabled){$history.IsEnabled=$true;$history.SaveChanges()}
    Stop-Service LibreNMSWindowsAgent
    (Get-Service LibreNMSWindowsAgent).WaitForStatus('Stopped',[TimeSpan]::FromSeconds(30))
    if($Case -eq 'bad-json'){
        [IO.File]::WriteAllText($config,'{ intentionally invalid acceptance JSON')
        & sc.exe start LibreNMSWindowsAgent > (Join-Path $OutputDirectory 'start.txt')
        $result.startExit=$LASTEXITCODE
        Start-Sleep -Seconds 75
        $result.afterTimeout=Read-State
        if($result.afterTimeout.state -ne 'Stopped' -or $result.afterTimeout.exitCode -ne 1064){throw 'Expected clean 1064 startup failure'}
        if((Read-Attempts) -ne $attemptsBefore){throw 'Recovery retried a clean configuration failure'}
    }else{
        if($attemptsBefore -ge 3){throw 'This boot has exhausted its real retry budget; reboot before this test'}
        [RecoveryAcceptanceFixture]::SetPath(('"'+$fixture+'" "'+$fixtureLog+'"'))
        # Keep a native process handle before the SCM timeout. SCM may reap a
        # never-connected process; absence after recovery is not a failed retry.
        $sc=Start-Process (Join-Path $env:SystemRoot 'System32\sc.exe') -ArgumentList @('start','LibreNMSWindowsAgent') -RedirectStandardOutput (Join-Path $OutputDirectory 'start.txt') -RedirectStandardError (Join-Path $OutputDirectory 'start.stderr') -PassThru -WindowStyle Hidden
        $null=$sc.Handle
        $deadline=[DateTime]::UtcNow.AddSeconds(25)
        do{
            if(Test-Path $fixtureLog){break};if($sc.HasExited){break};Start-Sleep -Milliseconds 200
        }while([DateTime]::UtcNow -lt $deadline)
        if(Test-Path $fixtureLog){
            $fixturePid=[int](([string](Get-Content $fixtureLog -TotalCount 1) -split ' ')[-1])
            $fixtureProcess=[Diagnostics.Process]::GetProcessById($fixturePid)
            $null=$fixtureProcess.Handle
            $result.fixturePid=$fixturePid
        }
        $deadline=[DateTime]::UtcNow.AddSeconds(75)
        while(-not $sc.HasExited -and [DateTime]::UtcNow -lt $deadline){Start-Sleep -Milliseconds 200}
        if(-not $sc.HasExited){throw 'SCM start command exceeded its bounded observation window'}
        $sc.WaitForExit()
        $result.startExit=$sc.ExitCode;$sc.Dispose()
        if($null -eq $fixtureProcess){throw 'Fixture process lifetime was not captured before timeout'}
        $result.fixtureExitedAtTimeout=$fixtureProcess.HasExited
        if($fixtureProcess.HasExited){$result.fixtureExitCode=$fixtureProcess.ExitCode;$result.fixtureExitUtc=$fixtureProcess.ExitTime.ToUniversalTime().ToString('o')}
        $result.afterTimeout=Read-State
        if($result.startExit -ne 1053 -or $result.afterTimeout.state -ne 'Stopped'){throw 'No genuine pre-dispatch timeout was reproduced'}
        if($Case -ne 'budget'){[RecoveryAcceptanceFixture]::SetPath($originalPath)}
        if($Case -eq 'manual'){Set-Service LibreNMSWindowsAgent -StartupType Manual}
        if($Case -eq 'disabled'){Set-Service LibreNMSWindowsAgent -StartupType Disabled}
        if($Case -in @('manual','disabled')){
            Start-Sleep -Seconds 90
            if((Get-Service LibreNMSWindowsAgent).Status -ne 'Stopped' -or (Read-Attempts) -ne $attemptsBefore){throw 'Recovery overrode the administrative start mode'}
            # LastTaskResult can describe a new repetition that is still
            # running. Require a completed native guard action in this case.
            $deadline=[DateTime]::UtcNow.AddSeconds(90);$guardRan=$false
            do{
                $completed=@(Get-WinEvent -LogName $historyName -FilterXPath "*[System[EventID=201] and EventData[Data[@Name='TaskName']='\LibreNMS\Windows Agent Startup Recovery']]" -MaxEvents 100 -ErrorAction SilentlyContinue|Where-Object {$_.TimeCreated -ge $start})
                $guardRan=@($completed|Where-Object {Test-TaskActionCode $_ 12}).Count -gt 0
                if(-not $guardRan){Start-Sleep -Seconds 3}
            }while(-not $guardRan -and [DateTime]::UtcNow -lt $deadline)
            if(-not $guardRan){throw 'Negative control did not exercise the real task and start-mode guard'}
            if((Get-Service LibreNMSWindowsAgent).Status -ne 'Stopped' -or (Read-Attempts) -ne $attemptsBefore){throw 'Service changed while observing the guard action'}
        }elseif($Case -eq 'recover'){
            $deadline=[DateTime]::UtcNow.AddSeconds(140)
            do{
                if((Get-Service LibreNMSWindowsAgent).Status -eq 'Running'){break}
                Start-Sleep -Seconds 3
            }while([DateTime]::UtcNow -lt $deadline)
            if((Get-Service LibreNMSWindowsAgent).Status -ne 'Running' -or (Read-Attempts) -ne ($attemptsBefore+1)){throw 'The real event-triggered task did not recover exactly once'}
            $task=$scheduler.GetFolder('\LibreNMS').GetTask('Windows Agent Startup Recovery')
            $result.recoveryTaskRunUtc=$task.LastRunTime.ToUniversalTime().ToString('o')
            $result.fixtureExitedAtRecovery=$fixtureProcess.HasExited
            if($fixtureProcess.HasExited){
                $result.fixtureExitCode=$fixtureProcess.ExitCode;$result.fixtureExitUtc=$fixtureProcess.ExitTime.ToUniversalTime().ToString('o')
            }else{
                $oldProcess=Get-CimInstance Win32_Process -Filter "ProcessId=$fixturePid" -OperationTimeoutSec 15
                $observedPath=if($oldProcess -and $oldProcess.ExecutablePath){[IO.Path]::GetFullPath([string]$oldProcess.ExecutablePath)}else{''}
                $result.lingeringObservation=[ordered]@{pid=$fixturePid;observedPath=$observedPath;expectedPath=[IO.Path]::GetFullPath($fixture);observedUtc=[DateTime]::UtcNow.ToString('o')}
                if($null -eq $oldProcess -or $observedPath -ine [IO.Path]::GetFullPath($fixture)){throw 'A surviving fixture could not be identified safely'}
                $result.lingeringFixturePid=$fixturePid
            }
            $deadline=[DateTime]::UtcNow.AddSeconds(120);$healthy=$false
            do{
                $client=New-Object Net.Sockets.TcpClient
                try{
                    $client.Connect('127.0.0.1',6556);$stream=$client.GetStream();$stream.ReadTimeout=10000
                    $reader=New-Object IO.StreamReader($stream);$payload=$reader.ReadToEnd()
                }finally{$client.Dispose()}
                $metadata=[regex]::Match($payload,'<<<windows_agent>>>\s*([^\r\n]+)').Groups[1].Value
                $sourceUtc=[DateTimeOffset]::Parse([regex]::Match($metadata,'\butc=(\S+)').Groups[1].Value)
                $versionPattern='\bversion='+[regex]::Escape((Get-Item $helper).VersionInfo.FileVersion)+'(?:\s|$)'
                $healthy=$metadata -match $versionPattern -and $payload -match '\bcollectors_run=23\b' -and $payload -match '\bcollectors_failed=0\b' -and $payload -match '\bcollectors_timed_out=0\b' -and $sourceUtc.UtcDateTime -ge $start.ToUniversalTime()
                if($healthy){
                    if($payload -notmatch '\bpayload_bytes=(\d+)'){throw 'Complete payload length is missing'}
                    if([Text.Encoding]::UTF8.GetByteCount($payload) -ne [int]$Matches[1]){throw 'Recovered response is truncated'}
                }
                if(-not $healthy){Start-Sleep -Seconds 3}
            }while(-not $healthy -and [DateTime]::UtcNow -lt $deadline)
            if(-not $healthy){throw 'Recovery did not produce fresh healthy telemetry'}
            $result.recoveredSourceUtc=$sourceUtc.ToString('o');$result.payloadBytes=[Text.Encoding]::UTF8.GetByteCount($payload)
            $complete=@(Get-Content 'C:\ProgramData\LibreNMS\Windows Agent\agent.log'|Where-Object {$_ -match 'Service startup complete:' -and [DateTimeOffset]::Parse(($_ -split ' ')[0]).UtcDateTime -ge $start.ToUniversalTime()})
            if($complete.Count -ne 1){throw 'Expected exactly one recovery startup completion'}
            $result.startupComplete=[string]$complete[0]
        }else{
            $deadline=[DateTime]::UtcNow.AddSeconds(460)
            $exhausted=$false
            do{
                Start-Sleep -Seconds 5
                $task=$scheduler.GetFolder('\LibreNMS').GetTask('Windows Agent Startup Recovery')
                $completed=@(Get-WinEvent -LogName $historyName -FilterXPath "*[System[EventID=201] and EventData[Data[@Name='TaskName']='\LibreNMS\Windows Agent Startup Recovery']]" -MaxEvents 100 -ErrorAction SilentlyContinue|Where-Object {$_.TimeCreated -ge $start})
                $exhausted=@($completed|Where-Object {Test-TaskActionCode $_ 15}).Count -gt 0
                if((Read-Attempts) -eq 3 -and $exhausted){break}
            }while([DateTime]::UtcNow -lt $deadline)
            if((Read-Attempts) -ne 3 -or -not $exhausted){throw 'Persistent failure did not reach the bounded three-attempt no-op'}
            $lines=@(Get-Content $fixtureLog)
            if($lines.Count -ne (4-$attemptsBefore)){throw 'Unexpected number of never-connected processes'}
            Start-Sleep -Seconds 75
            if(@(Get-Content $fixtureLog).Count -ne $lines.Count){throw 'Unbounded retries continued after the limit'}
            $result.fixtureStarts=$lines
        }
    }
    $result.attemptsAfter=Read-Attempts
    $result.stateBeforeCleanup=Read-State
    $task=$scheduler.GetFolder('\LibreNMS').GetTask('Windows Agent Startup Recovery')
    $result.lastTaskResult=[int]$task.LastTaskResult
    $result.taskAcl=[string]$task.GetSecurityDescriptor(4)
    $taskHistory=@(Get-WinEvent -LogName $historyName -FilterXPath "*[EventData[Data[@Name='TaskName']='\LibreNMS\Windows Agent Startup Recovery']]" -MaxEvents 200 -ErrorAction SilentlyContinue|Where-Object {$_.TimeCreated -ge $start})
    if($taskHistory.Count -ge 200){throw 'Task history capture may be truncated'}
    if($Case -ne 'bad-json' -and $taskHistory.Count -eq 0){throw 'Native recovery task history is missing'}
    @($taskHistory|ForEach-Object {$_.ToXml()})|Set-Content (Join-Path $OutputDirectory 'task-history.xml.txt')
    $result.taskHistory=@($taskHistory|ForEach-Object {[ordered]@{id=$_.Id;recordId=$_.RecordId;utc=$_.TimeCreated.ToUniversalTime().ToString('o')}})
    if($Case -eq 'recover'){
        $success=@($taskHistory|Where-Object {$_.Id -eq 201 -and (Test-TaskActionCode $_ 0)})
        if($success.Count -ne 1){throw 'Exactly one successful native task action is required'}
        $timeout=Get-WinEvent -LogName System -FilterXPath "*[System[Provider[@Name='Service Control Manager'] and EventID=7000] and EventData[(Data[@Name='param1']='LibreNMSWindowsAgent' or Data[@Name='param1']='LibreNMS Windows Agent') and Data[@Name='param2']='%%1053']]" -MaxEvents 1
        $delay=([DateTime]::Parse($result.recoveryTaskRunUtc).ToUniversalTime()-$timeout.TimeCreated.ToUniversalTime()).TotalSeconds
        if($timeout.TimeCreated -lt $start -or $delay -lt 55 -or $delay -gt 120){throw 'Task run was not tied to the injected timeout and declared delay'}
        $result.timeoutToTaskSeconds=$delay
    }
    $result.recoveryObservedBeforeCleanup=$Case -eq 'recover'
    $result.result='PASS bounded startup recovery control'
}finally{
    # Restoration is never counted as recovery success.
    try{
        [RecoveryAcceptanceFixture]::SetPath($originalPath)
        Set-Service LibreNMSWindowsAgent -StartupType Automatic
        [IO.File]::WriteAllBytes($config,$configBytes)
        if((Get-FileHash $config -Algorithm SHA256).Hash -ine $configHash){throw 'Configuration restoration failed'}
        foreach($process in @(Get-CimInstance Win32_Process -Filter "Name='NoDispatcher.exe'" -OperationTimeoutSec 15|Where-Object {$_.ExecutablePath -and [IO.Path]::GetFullPath([string]$_.ExecutablePath) -ieq [IO.Path]::GetFullPath($fixture) -and $_.CreationDate -ge $start})){
            Stop-Process -Id $process.ProcessId -Force
        }
        if((Get-Service LibreNMSWindowsAgent).Status -eq 'Stopped'){Start-Service LibreNMSWindowsAgent}
    }catch{$result.cleanupErrors+=$_.Exception.Message}
    if($fixtureProcess){$fixtureProcess.Dispose()}
    try{if(-not $historyWasEnabled){$history.IsEnabled=$false;$history.SaveChanges()};$history.Dispose()}catch{$result.cleanupErrors+=$_.Exception.Message}
    $events=@(Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Service Control Manager';StartTime=$start} -ErrorAction SilentlyContinue|Where-Object {$_.ToXml() -match 'LibreNMSWindowsAgent|LibreNMS Windows Agent'})
    @($events|ForEach-Object {$_.ToXml()})|Set-Content (Join-Path $OutputDirectory 'native-events.xml.txt')
    $result|ConvertTo-Json -Depth 6|Set-Content (Join-Path $OutputDirectory 'result.json')
}
if($result.cleanupErrors.Count){throw ($result.cleanupErrors -join '; ')}
$result|ConvertTo-Json -Depth 6
