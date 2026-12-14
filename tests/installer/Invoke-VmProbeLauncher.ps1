[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExpectedComputerName,
    [Parameter(Mandatory=$true)][guid]$ExpectedVmUuid,
    [Parameter(Mandatory=$true)][guid]$RunId,
    [Parameter(Mandatory=$true)][string]$SeedMarkerPath,
    [Parameter(Mandatory=$true)][string]$OutputDirectory
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1')
. (Join-Path $PSScriptRoot 'VmAcceptanceTask.ps1')
Assert-NoVmAcceptanceTasks
Assert-DisposableVm -ExpectedComputerName $ExpectedComputerName -ExpectedVmUuid $ExpectedVmUuid -RunId $RunId -SeedMarkerPath $SeedMarkerPath
if((Split-Path $OutputDirectory -Leaf) -notmatch '^independent-task-probe-[a-f0-9]{32}$' -or (Test-Path $OutputDirectory)){throw 'Use a new unique probe directory'}
$receipt=Join-Path $OutputDirectory 'probe.json'
$arguments=@('-ExpectedComputerName',$ExpectedComputerName,'-ExpectedVmUuid',$ExpectedVmUuid.ToString(),'-RunId',$RunId.ToString(),'-SeedMarkerPath',$SeedMarkerPath,'-ReceiptPath',$receipt)
$task=New-VmAcceptanceTask -ScriptPath (Join-Path $PSScriptRoot 'Invoke-VmIndependentProbe.ps1') -ArgumentList $arguments -OutputDirectory $OutputDirectory
[ordered]@{taskName=$task.Name;launchPid=$PID;launchStartedUtc=(Get-Process -Id $PID).StartTime.ToUniversalTime().ToString('o');taskHelperSha256=(Get-FileHash (Join-Path $PSScriptRoot 'VmAcceptanceTask.ps1') -Algorithm SHA256).Hash} | ConvertTo-Json | Set-Content (Join-Path $OutputDirectory 'launch.json')
Start-VmAcceptanceTask $task
# The controller must terminate this live WinRS shell before normal return.
Start-Sleep -Seconds 300
throw 'Controller did not terminate the live launch shell'
