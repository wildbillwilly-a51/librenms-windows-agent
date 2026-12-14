[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExpectedComputerName,
    [Parameter(Mandatory=$true)][guid]$ExpectedVmUuid,
    [Parameter(Mandatory=$true)][guid]$RunId,
    [Parameter(Mandatory=$true)][string]$SeedMarkerPath,
    [Parameter(Mandatory=$true)][string]$ReceiptPath
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1')
Assert-DisposableVm -ExpectedComputerName $ExpectedComputerName -ExpectedVmUuid $ExpectedVmUuid -RunId $RunId -SeedMarkerPath $SeedMarkerPath
if([Security.Principal.WindowsIdentity]::GetCurrent().User.Value -ne 'S-1-5-18'){throw 'Probe must be launched by the guest scheduler as SYSTEM'}
$receipt=[ordered]@{startedUtc=[DateTime]::UtcNow.ToString('o');processId=$PID;state='started';delaySeconds=60}
$receipt | ConvertTo-Json | Set-Content ($ReceiptPath+'.started')
Start-Sleep -Seconds 60
$receipt.state='completed'
$receipt.finishedUtc=[DateTime]::UtcNow.ToString('o')
$receipt | ConvertTo-Json | Set-Content $ReceiptPath
