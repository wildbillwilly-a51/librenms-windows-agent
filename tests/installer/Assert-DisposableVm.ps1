# Positive identity guard for destructive installer/fault tests. This is a lab
# interlock, not an authorization mechanism. Invoke before any cleanup finally.
function Assert-DisposableVm {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$ExpectedComputerName,
        [Parameter(Mandatory = $true)][guid]$ExpectedVmUuid,
        [Parameter(Mandatory = $true)][guid]$RunId,
        [Parameter(Mandatory = $true)][string]$SeedMarkerPath
    )
    if ($env:COMPUTERNAME -ine $ExpectedComputerName) { throw 'Disposable VM computer name mismatch.' }
    $system = Get-CimInstance Win32_ComputerSystem -OperationTimeoutSec 15
    if ($system.PartOfDomain) { throw 'Disposable VM must not be domain joined.' }
    $uuid = [string](Get-CimInstance Win32_ComputerSystemProduct -OperationTimeoutSec 15).UUID
    if ($uuid -ine $ExpectedVmUuid.ToString()) { throw 'Disposable VM UUID mismatch.' }
    $fullMarker = (Resolve-Path -LiteralPath $SeedMarkerPath).Path
    $drive = [IO.Path]::GetPathRoot($fullMarker).TrimEnd('\')
    if ($drive -notmatch '^[A-Za-z]:$') { throw 'Disposable VM marker must use a local CD drive letter.' }
    # Query only the seed drive; enumerating unrelated optical media can stall.
    $disks = @(Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$drive'" -OperationTimeoutSec 15)
    if ($disks.Count -ne 1 -or $disks[0].DeviceID -ine $drive -or $disks[0].DriveType -ne 5) { throw 'Disposable VM marker must be on read-only seed CD media.' }
    $marker = Get-Content -LiteralPath $fullMarker -Raw | ConvertFrom-Json
    if ([string]$marker.runId -ine $RunId.ToString() -or
        [string]$marker.vmUuid -ine $ExpectedVmUuid.ToString() -or
        [string]$marker.computerName -ine $ExpectedComputerName) {
        throw 'Disposable VM seed marker mismatch.'
    }
}
