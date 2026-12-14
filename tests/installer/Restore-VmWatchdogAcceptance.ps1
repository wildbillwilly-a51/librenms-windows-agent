# Recovery after a lost observer. Missing release proof requires VM power-off
# and a clean baseline, not a service restart or a guessed resume operation.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExpectedComputerName,
    [Parameter(Mandatory=$true)][guid]$ExpectedVmUuid,
    [Parameter(Mandatory=$true)][guid]$RunId,
    [Parameter(Mandatory=$true)][string]$SeedMarkerPath,
    [Parameter(Mandatory=$true)][string]$OutputDirectory
)
$ErrorActionPreference='Stop'
$receiptPath=Join-Path $OutputDirectory 'wmi-pause.json'
if(-not (Test-Path $receiptPath) -or (Get-Item $receiptPath).Length -gt 32768){throw 'No bounded release proof: power off the disposable VM and return to its clean baseline'}
$receipt=Get-Content $receiptPath -Raw|ConvertFrom-Json
if(-not $receipt.safeToRestart -or [guid]$receipt.vmUuid -ne $ExpectedVmUuid -or [guid]$receipt.runId -ne $RunId){throw 'No release proof for this guest/run: power off the disposable VM'}
if([IO.Path]::GetFullPath([string]$receipt.receiptPath) -ine [IO.Path]::GetFullPath($receiptPath)){throw 'Release proof belongs to another output directory'}
. (Join-Path $PSScriptRoot 'VmAcceptanceTask.ps1')
$task=Get-Content (Join-Path $OutputDirectory 'task.json') -Raw|ConvertFrom-Json
if($task.Name -notmatch '^LibreNMSAgentAcceptance-[a-f0-9]{32}$'){throw 'Invalid exact task manifest'}
# Scheduler RPC is read-only and does not use WMI. Refuse another active test
# before attempting the CIM interlock on the strength of an older receipt.
Assert-NoVmAcceptanceTasks -AllowedTaskName $task.Name
# Only now is WMI/CIM safe for the positive identity interlock.
. (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1')
Assert-DisposableVm -ExpectedComputerName $ExpectedComputerName -ExpectedVmUuid $ExpectedVmUuid -RunId $RunId -SeedMarkerPath $SeedMarkerPath
$original=Join-Path $OutputDirectory 'original-agent.json'
$hash=(Get-Content (Join-Path $OutputDirectory 'original-config-sha256.txt') -Raw).Trim()
if($hash -notmatch '^[a-fA-F0-9]{64}$' -or (Get-FileHash $original -Algorithm SHA256).Hash -ine $hash){throw 'Original config checksum mismatch'}
$config=Get-Content $original -Raw|ConvertFrom-Json
if($config.listener.cacheRefreshSeconds -ne 240 -or $config.listener.watchdogSeconds -ne 900){throw 'Protected original config is not default240/900'}
$scheduler=$null;$folder=$null;$registered=$null;$exists=$true
try{
    $scheduler=New-Object -ComObject Schedule.Service
    $scheduler.Connect();$folder=$scheduler.GetFolder('\')
    try{$registered=$folder.GetTask($task.Name)}catch{
        $errorObject=$_.Exception
        while($errorObject.InnerException){$errorObject=$errorObject.InnerException}
        if($errorObject.HResult -ne -2147024894){throw}
        $exists=$false
    }
}finally{foreach($item in @($registered,$folder,$scheduler)){if($null -ne $item){[void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($item)}}}
if($exists){Remove-VmAcceptanceTask $task}
$target=Join-Path $env:ProgramData 'LibreNMS\Windows Agent\agent.json'
[IO.File]::WriteAllBytes($target,[IO.File]::ReadAllBytes($original))
Restart-Service LibreNMSWindowsAgent
if((Get-Service LibreNMSWindowsAgent).Status -ne 'Running'){throw 'Restored agent did not reach Running'}
if((Get-FileHash $target -Algorithm SHA256).Hash -ine $hash){throw 'Original configuration restoration failed'}
Assert-NoVmAcceptanceTasks
[ordered]@{safeToRestart=$true;taskRemoved=$true;defaultsRestored=$true;originalConfigSha256=$hash;scope='Guarded recovery only; does not qualify the interrupted fault'} | ConvertTo-Json | Set-Content (Join-Path $OutputDirectory 'cleanup-state.json')
