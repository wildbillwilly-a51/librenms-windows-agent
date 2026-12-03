[CmdletBinding()]
param([string]$PayloadDirectory = '')
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$tokens = $null
$errors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'scripts/build-msi.ps1'), [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw 'MSI builder did not parse.' }
$function = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Assert-PublicCompiledPayload' }, $true)
if (-not $function) { throw 'Missing compiled-payload guard.' }
Invoke-Expression $function.Extent.Text
$work = Join-Path ([IO.Path]::GetTempPath()) ('agent-payload-guard-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
$probe = Join-Path $work 'probe.dll'
try {
    $privatePath = 'C:\agent-build\project'
    $pathText = $privatePath + '\Class.pdb'
    $cases = @(
        @{ name='ASCII'; bytes=[Text.Encoding]::ASCII.GetBytes($pathText); reject=$true },
        @{ name='even UTF16'; bytes=[Text.Encoding]::Unicode.GetBytes($pathText); reject=$true },
        @{ name='odd UTF16'; bytes=([byte[]]@(127) + [Text.Encoding]::Unicode.GetBytes($pathText)); reject=$true },
        @{ name='mapped path'; bytes=[Text.Encoding]::ASCII.GetBytes('/_/src/Class.cs'); reject=$false },
        @{ name='empty'; bytes=[byte[]]@(); reject=$false }
    )
    foreach ($case in $cases) {
        [IO.File]::WriteAllBytes($probe, $case.bytes)
        $rejected = $false
        try { Assert-PublicCompiledPayload -Binaries (Get-Item -LiteralPath $probe) -PrivateBuildPaths @($privatePath) }
        catch { $rejected = $true }
        if ($rejected -ne $case.reject) { throw "Compiled-payload guard failed: $($case.name)." }
    }
    if ($PayloadDirectory) {
        $binaries = @(Get-ChildItem -LiteralPath $PayloadDirectory -File | Where-Object { $_.Extension -in @('.exe','.dll') })
        if ($binaries.Count -ne 2) { throw 'Expected the actual MSI service/core payload.' }
        Assert-PublicCompiledPayload -Binaries $binaries -PrivateBuildPaths @($repoRoot,[Environment]::GetFolderPath('UserProfile'))
        Write-Output 'Actual extracted MSI binaries passed the compiled-payload guard.'
    }
} finally {
    if (Test-Path -LiteralPath $probe) { Remove-Item -LiteralPath $probe -Force }
    Remove-Item -LiteralPath $work
}
Write-Output '5 compiled-payload privacy checks passed, including both UTF-16 offsets.'
