$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1')
$directory=Join-Path ([IO.Path]::GetTempPath()) ('agent-vm-guard-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $directory | Out-Null
$path=Join-Path $directory 'marker.json'
$vm=[guid]::NewGuid()
$run=[guid]::NewGuid()
$originalName=$env:COMPUTERNAME
$env:COMPUTERNAME='agent-lab-test'
$script:domain=$false
$script:actualUuid=$vm.ToString()
$script:driveType=5
$script:actualDiskId=[IO.Path]::GetPathRoot($path).TrimEnd('\')
$script:missingDisk=$false
$script:diskQueryFailure=$false
function Get-CimInstance {
    param([string]$ClassName,[string]$Filter,[int]$OperationTimeoutSec)
    if($OperationTimeoutSec -ne 15){throw 'Guard queries must retain a bounded CIM operation timeout'}
    switch ($ClassName) {
        'Win32_ComputerSystem' { [pscustomobject]@{PartOfDomain=$script:domain} }
        'Win32_ComputerSystemProduct' { [pscustomobject]@{UUID=$script:actualUuid} }
        'Win32_LogicalDisk' {
            if($Filter -cne ("DeviceID='"+[IO.Path]::GetPathRoot($path).TrimEnd('\')+"'")){throw 'Guard must query only its exact seed drive'}
            if($script:diskQueryFailure){throw 'Synthetic CIM operation timeout'}
            if(-not $script:missingDisk){[pscustomobject]@{DeviceID=$script:actualDiskId;DriveType=$script:driveType}}
        }
        default { throw 'Unexpected guard query' }
    }
}
function Invoke-Guard {
    Assert-DisposableVm -ExpectedComputerName 'agent-lab-test' -ExpectedVmUuid $vm -RunId $run -SeedMarkerPath $path
}
function Assert-Rejected {
    $rejected=$false
    try { Invoke-Guard } catch { $rejected=$true }
    if (-not $rejected) { throw 'Unsafe VM identity was accepted.' }
}
try {
    @{runId=$run.ToString();vmUuid=$vm.ToString();computerName='agent-lab-test'} | ConvertTo-Json | Set-Content $path
    Invoke-Guard
    $env:COMPUTERNAME='other-machine'; Assert-Rejected; $env:COMPUTERNAME='agent-lab-test'
    $script:domain=$true; Assert-Rejected; $script:domain=$false
    $script:actualUuid=[guid]::NewGuid().ToString(); Assert-Rejected; $script:actualUuid=$vm.ToString()
    $script:driveType=3; Assert-Rejected; $script:driveType=5
    $script:missingDisk=$true; Assert-Rejected; $script:missingDisk=$false
    $script:actualDiskId='Z:'; if($script:actualDiskId -ieq [IO.Path]::GetPathRoot($path).TrimEnd('\')){$script:actualDiskId='Y:'}; Assert-Rejected; $script:actualDiskId=[IO.Path]::GetPathRoot($path).TrimEnd('\')
    $script:diskQueryFailure=$true; Assert-Rejected; $script:diskQueryFailure=$false
    @{runId=[guid]::NewGuid().ToString();vmUuid=$vm.ToString();computerName='agent-lab-test'} | ConvertTo-Json | Set-Content $path
    Assert-Rejected
    Write-Output '9 disposable VM guard assertions passed; identity queries mocked, no service/firewall/fault changes.'
} finally {
    $env:COMPUTERNAME=$originalName
    # Only this explicitly created test directory is removed.
    $resolved=[IO.Path]::GetFullPath($directory)
    if ($resolved.StartsWith([IO.Path]::GetFullPath([IO.Path]::GetTempPath()),[StringComparison]::OrdinalIgnoreCase)) { Remove-Item -LiteralPath $resolved -Recurse -Force }
}
