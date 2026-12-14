[CmdletBinding()]
param(
    [string]$Configuration = 'Release',
    [string]$ArtifactsDir = '',
    [string]$Version = ''
)

$ErrorActionPreference = 'Stop'
$repoRoot = Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')
if (-not $ArtifactsDir) { $ArtifactsDir = Join-Path $repoRoot 'artifacts' }
if (-not $Version) {
    [xml]$props = Get-Content -LiteralPath (Join-Path $repoRoot 'Directory.Build.props')
    $Version = $props.Project.PropertyGroup.Version
}
if (-not $Version) { throw 'Could not determine MSI version.' }

$workRoot = Join-Path ([IO.Path]::GetTempPath()) ('librenms-windows-agent-msi-' + [guid]::NewGuid().ToString('N'))
$payloadDir = Join-Path $workRoot 'payload'
$assetsDir = Join-Path $workRoot 'assets'
$msiOutputDir = Join-Path $workRoot 'msi'
$targetMsi = Join-Path $ArtifactsDir "librenms-windows-agent-$Version.msi"
$targetConfig = Join-Path $ArtifactsDir "librenms-windows-agent-config-$Version-win.json"
$utf8NoBom = [Text.UTF8Encoding]::new($false)

function Get-MsiProperty {
    param([string]$MsiPath, [string]$Name)
    $installer = New-Object -ComObject WindowsInstaller.Installer
    $database = $installer.GetType().InvokeMember('OpenDatabase', 'InvokeMethod', $null, $installer, @($MsiPath, 0))
    $view = $database.GetType().InvokeMember('OpenView', 'InvokeMethod', $null, $database, @("SELECT ``Value`` FROM ``Property`` WHERE ``Property``='$Name'"))
    try {
        $view.GetType().InvokeMember('Execute', 'InvokeMethod', $null, $view, $null) | Out-Null
        $record = $view.GetType().InvokeMember('Fetch', 'InvokeMethod', $null, $view, $null)
        if (-not $record) { return '' }
        return $record.GetType().InvokeMember('StringData', 'GetProperty', $null, $record, 1)
    } finally {
        $view.GetType().InvokeMember('Close', 'InvokeMethod', $null, $view, $null) | Out-Null
    }
}

function Assert-MsiMetadata {
    param([string]$MsiPath, [string]$ExpectedVersion)
    $expectedUpgradeCode = '{7AA78970-198D-4B26-B9FD-FF05F42298B8}'
    $legacyFixedProductCode = '{46FDE2D6-2BDD-4A07-A834-4943C2734D24}'
    if ((Get-MsiProperty $MsiPath 'ProductName') -ne 'LibreNMS Windows Agent') { throw 'Unexpected MSI product name.' }
    if ((Get-MsiProperty $MsiPath 'ProductVersion') -ne $ExpectedVersion) { throw 'Unexpected MSI product version.' }
    if ((Get-MsiProperty $MsiPath 'UpgradeCode') -ne $expectedUpgradeCode) { throw 'Unexpected MSI upgrade code.' }
    $productCode = Get-MsiProperty $MsiPath 'ProductCode'
    if (-not $productCode -or $productCode -eq $legacyFixedProductCode) { throw 'MSI ProductCode was not regenerated.' }
}

function Get-MsiTableValue {
    param([string]$MsiPath, [string]$Query, [int]$Column = 1)
    $installer = New-Object -ComObject WindowsInstaller.Installer
    $database = $installer.GetType().InvokeMember('OpenDatabase', 'InvokeMethod', $null, $installer, @($MsiPath, 0))
    try {
        $view = $database.GetType().InvokeMember('OpenView', 'InvokeMethod', $null, $database, @($Query))
    } catch {
        throw "MSI query failed: $Query. $($_.Exception.Message)"
    }
    try {
        $view.GetType().InvokeMember('Execute', 'InvokeMethod', $null, $view, $null) | Out-Null
        $record = $view.GetType().InvokeMember('Fetch', 'InvokeMethod', $null, $view, $null)
        if (-not $record) { return '' }
        return $record.GetType().InvokeMember('StringData', 'GetProperty', $null, $record, $Column)
    } finally {
        $view.GetType().InvokeMember('Close', 'InvokeMethod', $null, $view, $null) | Out-Null
    }
}

function Assert-MsiInstallBehavior {
    param([string]$MsiPath)
    $sequence = Get-MsiTableValue $MsiPath "SELECT ``Sequence`` FROM ``InstallExecuteSequence`` WHERE ``Action``='RemoveExistingProducts'"
    $initializeSequence = Get-MsiTableValue $MsiPath "SELECT ``Sequence`` FROM ``InstallExecuteSequence`` WHERE ``Action``='InstallInitialize'"
    if (-not $sequence -or -not $initializeSequence -or [int]$sequence -le [int]$initializeSequence) {
        throw 'RemoveExistingProducts must run after InstallInitialize so failed upgrades can roll back safely.'
    }
    $upgradeAttributes = Get-MsiTableValue $MsiPath "SELECT ``Attributes`` FROM ``Upgrade`` WHERE ``ActionProperty``='WIX_UPGRADE_DETECTED'"
    if (-not $upgradeAttributes -or (([int]$upgradeAttributes -band 512) -eq 0)) {
        throw 'The repaired package must allow an existing package with the same three-field version to upgrade.'
    }
    $customActionTable = Get-MsiTableValue $MsiPath "SELECT ``Name`` FROM ``_Tables`` WHERE ``Name``='CustomAction'"
    if ($customActionTable) {
        $configureAction = Get-MsiTableValue $MsiPath "SELECT ``Action`` FROM ``CustomAction`` WHERE ``Action``='ConfigureAgent'"
        if ($configureAction) { throw 'The MSI must not use the legacy PowerShell ConfigureAgent custom action.' }
    }
    $configureScript = Get-MsiTableValue $MsiPath "SELECT ``File`` FROM ``File`` WHERE ``File``='ConfigureAgentScript'"
    if ($configureScript) { throw 'The MSI must not package the legacy PowerShell configuration script.' }
    $startServiceEvents = Get-MsiTableValue $MsiPath "SELECT ``Event`` FROM ``ServiceControl`` WHERE ``ServiceControl``='StartServiceOnInstall'"
    if (-not $startServiceEvents -or (([int]$startServiceEvents -band 1) -eq 0)) {
        throw 'Windows Installer is not configured to start the agent service.'
    }
    $serviceControlEvents = Get-MsiTableValue $MsiPath "SELECT ``Event`` FROM ``ServiceControl`` WHERE ``ServiceControl``='ServiceControl'"
    if (-not $serviceControlEvents -or (([int]$serviceControlEvents -band 1) -ne 0)) {
        throw 'The unconditional service-control row must not start the agent.'
    }
    $startServiceDefault = Get-MsiTableValue $MsiPath "SELECT ``Value`` FROM ``Property`` WHERE ``Property``='START_AGENT_SERVICE'"
    if ($startServiceDefault -ne '1') { throw 'Direct MSI installs must start the service by default.' }
    $startServiceCondition = Get-MsiTableValue $MsiPath "SELECT ``Condition`` FROM ``Component`` WHERE ``Component``='StartServiceControl'"
    if ($startServiceCondition -ne 'START_AGENT_SERVICE = 1') {
        throw 'The service-start component is not controlled by START_AGENT_SERVICE.'
    }
    $netFrameworkCondition = Get-MsiTableValue $MsiPath "SELECT ``Condition`` FROM ``LaunchCondition`` WHERE ``Description``='LibreNMS Windows Agent requires Microsoft .NET Framework 4.6.2 or later.'"
    if ($netFrameworkCondition -ne 'Installed OR WIX_IS_NETFRAMEWORK_462_OR_LATER_INSTALLED') {
        throw 'The MSI does not enforce the .NET Framework 4.6.2 prerequisite.'
    }
    $configAttributes = Get-MsiTableValue $MsiPath "SELECT ``Attributes`` FROM ``Component`` WHERE ``Component``='AgentConfig'"
    if (-not $configAttributes -or (([int]$configAttributes -band 16) -eq 0) -or (([int]$configAttributes -band 128) -eq 0)) {
        throw 'The MSI-owned default config must be permanent and never overwrite an existing config.'
    }
    $configFile = Get-MsiTableValue $MsiPath "SELECT ``FileName`` FROM ``File`` WHERE ``File``='AgentConfigFile'"
    if ($configFile -notmatch 'agent\.json$') { throw 'The MSI does not contain the default agent.json file.' }
    # install-agent.ps1 owns the firewall rule so it can be scoped to allowed pollers;
    # an MSI-owned rule would be unscoped and would come back on every repair.
    $firewallTable = Get-MsiTableValue $MsiPath "SELECT ``Name`` FROM ``_Tables`` WHERE ``Name``='Wix5FirewallException'"
    if ($firewallTable) {
        throw 'The MSI must not create firewall rules; install-agent.ps1 owns the scoped rule.'
    }
    # WiX util ServiceConfig (the native MSI failure-actions table is unreliable).
    # Columns: 4-6 first/second/third action, 7 reset days, 8 restart delay seconds.
    $serviceConfigQuery = "SELECT * FROM ``Wix4ServiceConfig`` WHERE ``ServiceName``='LibreNMSWindowsAgent'"
    $failureActions = @(4, 5, 6 | ForEach-Object { Get-MsiTableValue $MsiPath $serviceConfigQuery $_ }) -join ','
    $failureReset = Get-MsiTableValue $MsiPath $serviceConfigQuery 7
    $failureDelay = Get-MsiTableValue $MsiPath $serviceConfigQuery 8
    if ($failureActions -ne 'restart,restart,restart' -or $failureReset -ne '1' -or $failureDelay -ne '60') {
        throw "The MSI must configure service restart on failure (found actions '$failureActions', reset days '$failureReset', delay '$failureDelay')."
    }
    $recoveryFile = Get-MsiTableValue $MsiPath "SELECT ``File`` FROM ``File`` WHERE ``File``='StartupRecoveryExe'"
    if ($recoveryFile -ne 'StartupRecoveryExe') { throw 'MSI startup recovery helper is missing.' }
    $startSequence = [int](Get-MsiTableValue $MsiPath "SELECT ``Sequence`` FROM ``InstallExecuteSequence`` WHERE ``Action``='StartServices'")
    $stopSequence = [int](Get-MsiTableValue $MsiPath "SELECT ``Sequence`` FROM ``InstallExecuteSequence`` WHERE ``Action``='StopServices'")
    $createSequence = [int](Get-MsiTableValue $MsiPath "SELECT ``Sequence`` FROM ``InstallExecuteSequence`` WHERE ``Action``='InstallStartupRecovery'")
    $removeSequence = [int](Get-MsiTableValue $MsiPath "SELECT ``Sequence`` FROM ``InstallExecuteSequence`` WHERE ``Action``='RemoveStartupRecovery'")
    if ($createSequence -le $startSequence -or $removeSequence -ge $stopSequence) { throw 'Unsafe recovery task lifecycle ordering.' }
    foreach ($suffix in @('Install', 'Remove')) {
        $rollback = [int](Get-MsiTableValue $MsiPath "SELECT ``Sequence`` FROM ``InstallExecuteSequence`` WHERE ``Action``='RollbackRecovery$suffix'")
        $forward = if ($suffix -eq 'Install') { $createSequence } else { $removeSequence }
        if ($rollback -ge $forward -or $rollback -le 0) { throw 'Recovery task rollback must precede its forward action.' }
    }
    foreach ($entry in @(@('InstallStartupRecovery',3074),@('RemoveStartupRecovery',3074),@('RollbackRecoveryInstall',3330),@('RollbackRecoveryRemove',3330),@('CommitStartupRecovery',3586))) {
        $type = Get-MsiTableValue $MsiPath "SELECT ``Type`` FROM ``CustomAction`` WHERE ``Action``='$($entry[0])'"
        if ([int]$type -ne $entry[1]) { throw 'Recovery actions must be checked embedded executables with deferred System execution and transactional rollback/commit.' }
    }
}

function Assert-PublicCompiledPayload {
    param([IO.FileInfo[]]$Binaries, [string[]]$PrivateBuildPaths)
    foreach ($binary in $Binaries) {
        $bytes = [IO.File]::ReadAllBytes($binary.FullName)
        $texts = @([Text.Encoding]::ASCII.GetString($bytes), [Text.Encoding]::Unicode.GetString($bytes))
        # .NET user-string heap entries are not aligned. Cover both UTF-16 offsets.
        if ($bytes.Length -gt 1) { $texts += [Text.Encoding]::Unicode.GetString($bytes, 1, $bytes.Length - 1) }
        foreach ($text in $texts) {
            foreach ($privatePath in $PrivateBuildPaths) {
                if ($text.IndexOf($privatePath, [StringComparison]::OrdinalIgnoreCase) -ge 0 -or
                    $text.IndexOf($privatePath.Replace('\', '/'), [StringComparison]::OrdinalIgnoreCase) -ge 0) {
                    throw "Compiled payload contains a private build path: $($binary.Name)."
                }
            }
        }
    }
}

New-Item -ItemType Directory -Force -Path $workRoot, $payloadDir, $assetsDir, $msiOutputDir, $ArtifactsDir | Out-Null
try {
    $serviceProject = Join-Path $repoRoot 'src\LibreNMS.WindowsAgent.Service\LibreNMS.WindowsAgent.Service.csproj'
    # Rebuild: incremental compiler inputs do not reliably account for changed
    # symbol options after native tests built the same target with developer PDBs.
    & dotnet build $serviceProject -c $Configuration --no-incremental -p:DebugType=None -p:DebugSymbols=false "-p:PathMap=$repoRoot=/_/"
    if ($LASTEXITCODE -ne 0) { throw 'Windows agent build failed.' }

    $buildOutput = Join-Path $repoRoot "src\LibreNMS.WindowsAgent.Service\bin\$Configuration\net462"
    foreach ($name in @('LibreNMS.WindowsAgent.Service.exe', 'LibreNMS.WindowsAgent.Service.exe.config', 'LibreNMS.WindowsAgent.Core.dll')) {
        Copy-Item -LiteralPath (Join-Path $buildOutput $name) -Destination $payloadDir -Force
    }
    & dotnet build (Join-Path $repoRoot 'src\LibreNMS.WindowsAgent.StartupRecovery\LibreNMS.WindowsAgent.StartupRecovery.csproj') -c $Configuration --no-incremental -p:DebugType=None -p:DebugSymbols=false "-p:PathMap=$repoRoot=/_/"
    if ($LASTEXITCODE -ne 0) { throw 'Startup recovery helper build failed.' }
    Copy-Item -LiteralPath (Join-Path $repoRoot "src\LibreNMS.WindowsAgent.StartupRecovery\bin\$Configuration\net462\LibreNMS.WindowsAgent.StartupRecovery.exe") -Destination $payloadDir

    # Check the actual compiled payload, not only source/config or compressed MSI
    # bytes. Developer builds can embed a local PDB path even without a .pdb file.
    $privateBuildPaths = @([string]$repoRoot, [Environment]::GetFolderPath('UserProfile')) | Where-Object { $_ }
    $binaries = @(Get-ChildItem -LiteralPath $payloadDir -File | Where-Object { $_.Extension -in @('.exe', '.dll') })
    Assert-PublicCompiledPayload -Binaries $binaries -PrivateBuildPaths $privateBuildPaths

    $config = Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'samples\agent.json') | ConvertFrom-Json
    $config.listener.allowedClients = @()
    $config.logging.path = '%ProgramData%\LibreNMS\Windows Agent\agent.log'
    $config.collectors.factoryTalk.nativeCountersMode = 'local'
    [IO.File]::WriteAllText((Join-Path $assetsDir 'agent.template.json'), ($config | ConvertTo-Json -Depth 30), $utf8NoBom)

    $legacyLabel = ('a' + '51')
    $privateDomainLabel = ('ama' + 'son')
    $privateProjectLabel = ('home' + 'lab')
    $legacyPattern = '(?i)\b' + [regex]::Escape($legacyLabel) + '\b|' +
        [regex]::Escape($privateDomainLabel) + '|10\.9\.|' + [regex]::Escape($privateProjectLabel)
    $legacy = Get-ChildItem -LiteralPath $payloadDir, $assetsDir -Recurse -File |
        Where-Object { $_.Extension -in @('.config', '.json', '.ps1', '.txt', '.xml') } |
        Select-String -Pattern $legacyPattern
    if ($legacy) {
        $paths = $legacy | ForEach-Object Path | Sort-Object -Unique
        throw "MSI staging contains private or legacy identifiers:`n$($paths -join "`n")"
    }

    $validationConfig = Join-Path $workRoot 'agent.validation.json'
    $config.listener.address = '127.0.0.1'
    $config.logging.path = '%TEMP%\librenms-windows-agent-build.log'
    [IO.File]::WriteAllText($validationConfig, ($config | ConvertTo-Json -Depth 30), $utf8NoBom)
    $onceOutput = & (Join-Path $payloadDir 'LibreNMS.WindowsAgent.Service.exe') --once --config $validationConfig
    if ($LASTEXITCODE -ne 0) { throw 'Windows agent --once validation failed.' }
    $onceText = $onceOutput -join "`n"
    if ($onceText -notmatch '<<<windows_agent>>>' -or $onceText -notmatch '<<<windows_agent_performance>>>') {
        throw 'Windows agent did not emit required generic sections.'
    }
    if ($onceText -notmatch 'collectors_run=23') { throw 'Windows agent did not run all default collectors.' }

    $wixProject = Join-Path $repoRoot 'installer\wix\LibreNMS.WindowsAgent.wixproj'
    & dotnet build $wixProject -c $Configuration -p:ProductVersion=$Version -p:PayloadDir="$payloadDir" -p:AssetsDir="$assetsDir" -p:OutputPath="$msiOutputDir\"
    if ($LASTEXITCODE -ne 0) { throw 'WiX MSI build failed.' }
    $builtMsi = Get-ChildItem -LiteralPath $msiOutputDir -Filter "librenms-windows-agent-$Version.msi" -Recurse -File | Select-Object -First 1
    if (-not $builtMsi) { throw 'Built MSI was not found.' }
    Assert-MsiMetadata -MsiPath $builtMsi.FullName -ExpectedVersion $Version
    Assert-MsiInstallBehavior -MsiPath $builtMsi.FullName
    Copy-Item -LiteralPath $builtMsi.FullName -Destination $targetMsi -Force
    Copy-Item -LiteralPath (Join-Path $assetsDir 'agent.template.json') -Destination $targetConfig -Force
    Write-Output $targetConfig
    Write-Output $targetMsi
} finally {
    $resolvedWorkRoot = [IO.Path]::GetFullPath($workRoot)
    $resolvedTempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
    if (-not $resolvedWorkRoot.StartsWith($resolvedTempRoot, [StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFileName($resolvedWorkRoot) -notlike 'librenms-windows-agent-msi-*') {
        throw 'Refusing to clean an MSI build directory outside the generated temporary path.'
    }
    Remove-Item -LiteralPath $resolvedWorkRoot -Recurse -Force -ErrorAction SilentlyContinue
}
