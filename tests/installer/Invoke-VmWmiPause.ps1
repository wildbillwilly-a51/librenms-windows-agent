# Disposable-VM scheduler helper. No WMI/CIM calls after providers are suspended.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExpectedComputerName,
    [Parameter(Mandatory=$true)][guid]$ExpectedVmUuid,
    [Parameter(Mandatory=$true)][guid]$RunId,
    [Parameter(Mandatory=$true)][string]$SeedMarkerPath,
    [Parameter(Mandatory=$true)][int]$AgentProcessId,
    [Parameter(Mandatory=$true)][datetime]$AgentStartedUtc,
    [Parameter(Mandatory=$true)][string]$LogPath,
    [Parameter(Mandatory=$true)][int]$BaselineLogLines,
    [Parameter(Mandatory=$true)][datetime]$LatestSuspendUtc,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ObserverSha256,
    [Parameter(Mandatory=$true)][string]$ReceiptPath
)
$ErrorActionPreference='Stop'
$helperSha256=(Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash
if((Get-FileHash (Join-Path $PSScriptRoot 'Invoke-VmWatchdogAcceptance.ps1') -Algorithm SHA256).Hash -ine $ObserverSha256){throw 'Observer script changed before helper startup'}
. (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1')
Assert-DisposableVm -ExpectedComputerName $ExpectedComputerName -ExpectedVmUuid $ExpectedVmUuid -RunId $RunId -SeedMarkerPath $SeedMarkerPath
if([Security.Principal.WindowsIdentity]::GetCurrent().User.Value -ne 'S-1-5-18'){throw 'Pause helper requires the disposable guest scheduler SYSTEM identity'}
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class VmWmiPauseNative {
 [DllImport("ntdll.dll")] public static extern int NtSuspendProcess(IntPtr handle);
 [DllImport("ntdll.dll")] public static extern int NtResumeProcess(IntPtr handle);
}
'@
$agent=[Diagnostics.Process]::GetProcessById($AgentProcessId)
if($agent.ProcessName -ine 'LibreNMS.WindowsAgent.Service' -or $agent.StartTime.ToUniversalTime() -ne $AgentStartedUtc.ToUniversalTime()){throw 'Original agent process identity changed before the fault'}
$providers=@([Diagnostics.Process]::GetProcessesByName('WmiPrvSE'))
if($providers.Count -eq 0){throw 'No provider is available; fault is inconclusive'}
[Diagnostics.Process]::EnterDebugMode()
foreach($provider in $providers){$null=$provider.Handle}
$null=$agent.Handle
$receipt=[ordered]@{state='arming';helperPid=$PID;startedUtc=[DateTime]::UtcNow.ToString('o');oldAgentPid=$AgentProcessId;oldAgentStartedUtc=$AgentStartedUtc.ToUniversalTime().ToString('o');providerPids=@($providers | ForEach-Object Id);attempted=@();suspended=@();resumed=@();releasedExited=@();releaseErrors=@();cleanupErrors=@();newProviderPids=@();agentExitObserved=$false;agentExitCode=$null;armingCapSeconds=150;hardCapSeconds=300}
$receipt.vmUuid=$ExpectedVmUuid.ToString();$receipt.runId=$RunId.ToString();$receipt.computerName=$ExpectedComputerName
$receipt.helperSha256=$helperSha256;$receipt.observerSha256=$ObserverSha256
$receipt.receiptPath=[IO.Path]::GetFullPath($ReceiptPath)
$receipt | ConvertTo-Json -Depth 6 | Set-Content ($ReceiptPath+'.started')
try{
    # Arm at a new completed publication, rather than guessing its age from the
    # payload's earlier collection-start timestamp. Only file reads occur here.
    $armDeadline=[DateTime]::UtcNow.AddSeconds(150)
    $armingBaseline=@(Get-Content -LiteralPath $LogPath).Count
    if($armingBaseline -lt $BaselineLogLines){throw 'Log rotated before arming; fault is inconclusive'}
    $receipt.armingBaselineLogLines=$armingBaseline
    do{
        # Get-Content strings carry provider metadata on PS5.1. Serialize only
        # plain .NET text, not the attached drive/provider object graph.
        $anchor=@([IO.File]::ReadAllLines($LogPath) | Select-Object -Skip $armingBaseline | Where-Object {$_ -match 'Refreshed collector cache'} | Select-Object -Last 1)
        if($anchor.Count){break}
        Start-Sleep -Milliseconds 250
    }while([DateTime]::UtcNow -lt $armDeadline)
    if(-not $anchor.Count){throw 'No new healthy cache publication before arming cap'}
    $receipt.cacheAnchor=$anchor[0]
    $receipt.newProviderPids=@([Diagnostics.Process]::GetProcessesByName('WmiPrvSE') | Where-Object {$receipt.providerPids -notcontains $_.Id} | ForEach-Object Id)
    if($receipt.newProviderPids.Count){throw 'Provider set changed before suspension; fault is inconclusive'}
    if($agent.HasExited){throw 'Original agent exited before any suspension'}
    if([DateTime]::UtcNow -gt $LatestSuspendUtc.ToUniversalTime()){throw 'Late helper startup; refuse suspension near the scheduler lifetime'}
    $receipt.suspendedUtc=[DateTime]::UtcNow.ToString('o')
    foreach($provider in $providers){
        # A failing native call may still suspend some threads. Resume every
        # attempted provider, including one whose suspend status is nonzero.
        $receipt.attempted+=$provider.Id
        $status=[VmWmiPauseNative]::NtSuspendProcess($provider.Handle)
        if($status -ne 0){throw "Provider $($provider.Id) suspend status $status"}
        $receipt.suspended+=$provider.Id
    }
    $receipt.agentExitObserved=$agent.WaitForExit(300000)
    if($receipt.agentExitObserved){$receipt.agentExitCode=$agent.ExitCode}
}catch{$receipt.faultError=$_.Exception.Message}
finally{
    foreach($provider in $providers){
        try{
            if($receipt.attempted -contains $provider.Id){
                if($provider.HasExited){$receipt.releasedExited+=$provider.Id}
                else{
                    $status=[VmWmiPauseNative]::NtResumeProcess($provider.Handle)
                    if($status -eq 0){$receipt.resumed+=$provider.Id}
                    else{$receipt.releaseErrors+="Provider $($provider.Id) resume status $status"}
                }
            }
        }catch{$receipt.releaseErrors+=$_.Exception.Message}
        finally{try{$provider.Dispose()}catch{$receipt.cleanupErrors+=$_.Exception.Message}}
    }
    $receipt.newProviderPids=@([Diagnostics.Process]::GetProcessesByName('WmiPrvSE') | Where-Object {$receipt.providerPids -notcontains $_.Id} | ForEach-Object Id)
    try{[Diagnostics.Process]::LeaveDebugMode()}catch{$receipt.cleanupErrors+=$_.Exception.Message}
    try{$agent.Dispose()}catch{$receipt.cleanupErrors+=$_.Exception.Message}
    $receipt.finishedUtc=[DateTime]::UtcNow.ToString('o')
    $receipt.safeToRestart=($receipt.releaseErrors.Count -eq 0 -and ($receipt.resumed.Count+$receipt.releasedExited.Count) -eq $receipt.attempted.Count)
    $receipt.state='completed'
    $receipt.cleanupSucceeded=($receipt.cleanupErrors.Count -eq 0)
    $temporary=$ReceiptPath+'.tmp'
    $json=$receipt | ConvertTo-Json -Depth 4
    if([Text.Encoding]::UTF8.GetByteCount($json) -gt 32768){throw 'Native receipt exceeds the bounded scalar schema'}
    [IO.File]::WriteAllText($temporary,$json,[Text.UTF8Encoding]::new($false))
    Move-Item -LiteralPath $temporary -Destination $ReceiptPath -Force
}
if(-not $receipt.safeToRestart){throw 'Resume proof incomplete: power off only this disposable VM'}
if(-not $receipt.cleanupSucceeded -or -not $receipt.agentExitObserved -or $receipt.newProviderPids.Count -gt 0 -or $receipt.faultError){throw 'Fault was inconclusive; see terminal receipt'}
