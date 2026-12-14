[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ExtractedPayloadDirectory,
    [Parameter(Mandatory = $true)][string]$TestExecutable,
    [Parameter(Mandatory = $true)][string]$StagingDirectory,
    [Parameter(Mandatory = $true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedCoreSha256,
    [Parameter(Mandatory = $true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedServiceSha256,
    [switch]$ExternalClients,
    [switch]$StageOnly,
    [string]$ExpectedComputerName = '',
    [guid]$ExpectedVmUuid = [guid]::Empty,
    [guid]$RunId = [guid]::Empty,
    [string]$SeedMarkerPath = ''
)
$ErrorActionPreference = 'Stop'
if (-not $StageOnly -and -not $ExternalClients) { throw 'Use external TCP clients in an isolated lab; Windows loopback buffering cannot prove backpressure.' }
if (-not $StageOnly) {
    . (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1')
    Assert-DisposableVm -ExpectedComputerName $ExpectedComputerName -ExpectedVmUuid $ExpectedVmUuid -RunId $RunId -SeedMarkerPath $SeedMarkerPath
}
$source = (Resolve-Path -LiteralPath $ExtractedPayloadDirectory).Path
$test = (Resolve-Path -LiteralPath $TestExecutable).Path
if (Test-Path -LiteralPath $StagingDirectory) { throw 'Staging directory must not already exist.' }
$core = @(Get-ChildItem -LiteralPath $source -Recurse -File -Filter LibreNMS.WindowsAgent.Core.dll)
$service = @(Get-ChildItem -LiteralPath $source -Recurse -File -Filter LibreNMS.WindowsAgent.Service.exe)
if ($core.Count -ne 1 -or $service.Count -ne 1) { throw 'Expected one MSI-extracted runtime payload.' }
if ((Get-FileHash $core[0].FullName -Algorithm SHA256).Hash -ine $ExpectedCoreSha256 -or
    (Get-FileHash $service[0].FullName -Algorithm SHA256).Hash -ine $ExpectedServiceSha256) { throw 'Extracted payload checksum mismatch.' }
New-Item -ItemType Directory -Path $StagingDirectory | Out-Null
Copy-Item -LiteralPath $test -Destination $StagingDirectory
Get-ChildItem -LiteralPath $service[0].DirectoryName -File | Copy-Item -Destination $StagingDirectory
$stagedTest = Join-Path $StagingDirectory ([IO.Path]::GetFileName($test))
if ($StageOnly) { Write-Output $stagedTest; return }
& $stagedTest --package-reliability $ExpectedCoreSha256 $ExpectedServiceSha256
if ($LASTEXITCODE -ne 0) { throw "Exact-package native tests failed: $LASTEXITCODE" }
