[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$InstallerScript,
    [Parameter(Mandatory = $true)][string]$BaseUrl,
    [Parameter(Mandatory = $true)][string]$Version,
    [Parameter(Mandatory = $true)][string]$TestRoot,
    [string]$PreviousMsiPath = '',
    [string]$PreviousBaseUrl = '',
    [string]$PreviousAllowedClients = '',
    [Parameter(Mandatory = $true)][string]$ExpectedComputerName,
    [Parameter(Mandatory = $true)][guid]$ExpectedVmUuid,
    [Parameter(Mandatory = $true)][guid]$RunId,
    [Parameter(Mandatory = $true)][string]$SeedMarkerPath,
    [string]$AllowedClients = '',
    [string]$CorruptPackageBaseUrl = ''
)

$ErrorActionPreference = 'Stop'
$serviceName = 'LibreNMSWindowsAgent'
$dataDirectory = [IO.Path]::GetFullPath((Join-Path $env:ProgramData 'LibreNMS\Windows Agent'))
$installDirectory = [IO.Path]::GetFullPath((Join-Path $env:ProgramFiles 'LibreNMS\Windows Agent'))
$workDirectory = Join-Path $TestRoot 'installer-work'
$script:uninstallCount = 0
$script:previousInstallCount = 0

function Assert-Administrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'This acceptance test requires an elevated PowerShell session.'
    }
}

function Get-AgentProductCode {
    $roots = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'
    )
    foreach ($root in $roots) {
        if (-not (Test-Path -LiteralPath $root)) {
            continue
        }
        foreach ($key in Get-ChildItem -LiteralPath $root) {
            $item = Get-ItemProperty -LiteralPath $key.PSPath
            if ($item.DisplayName -eq 'LibreNMS Windows Agent') {
                return $key.PSChildName
            }
        }
    }
    return ''
}

function Invoke-AgentInstaller {
    param([string]$InstallVersion = $Version, [string]$InstallBaseUrl = $BaseUrl, [string]$InstallAllowedClients = $AllowedClients, [ValidateSet(0,1)][int]$InstallStartService = 1)
    & $resolvedInstaller `
        -Version $InstallVersion `
        -BaseUrl $InstallBaseUrl `
        -WorkDir $workDirectory `
        -AllowedClients $InstallAllowedClients `
        -StartService $InstallStartService `
        -Silent
}

function Assert-AgentOperational {
    param([string]$ExpectedInstalledVersion, [switch]$SkipManagedPolicy, [string]$ExpectedClients = $AllowedClients)

    $service = Get-Service -Name $serviceName -ErrorAction Stop
    if ($service.Status -ne 'Running') {
        throw "$serviceName is $($service.Status), expected Running."
    }
    $serviceRecord = Get-CimInstance Win32_Service -Filter "Name='$serviceName'"
    if ($serviceRecord.PathName -notmatch [regex]::Escape($installDirectory)) {
        throw "Unexpected service path: $($serviceRecord.PathName)"
    }
    $executable = Join-Path $installDirectory 'LibreNMS.WindowsAgent.Service.exe'
    if ((Get-Item -LiteralPath $executable).VersionInfo.FileVersion -ne "$ExpectedInstalledVersion.0") {
        throw "The installed executable does not report version $ExpectedInstalledVersion.0."
    }
    $config = Get-Content -LiteralPath (Join-Path $dataDirectory 'agent.json') -Raw | ConvertFrom-Json
    if ([string]$config.listener.address -ne '0.0.0.0' -or [int]$config.listener.port -ne 6556) {
        throw 'The installed listener configuration is not 0.0.0.0:6556.'
    }
    if (-not $SkipManagedPolicy -and $ExpectedClients -and (@($config.listener.allowedClients) -join ',') -ne $ExpectedClients) {
        throw 'The explicit client restriction did not survive installation/repair.'
    }
    foreach ($profile in $(if (-not $SkipManagedPolicy) { @('Domain','Private') })) {
        $rule=Get-NetFirewallRule -DisplayName "LibreNMS Windows Agent TCP 6556 ($profile)" -ErrorAction Stop
        if (@($rule).Count -ne 1 -or [string]$rule.Enabled -ne 'True') { throw 'Expected one enabled managed firewall rule per profile.' }
        if ($ExpectedClients) {
            $remote=(@(($rule | Get-NetFirewallAddressFilter).RemoteAddress) | Sort-Object) -join ','
            if ($remote -ne (($ExpectedClients -split ',' | Sort-Object) -join ',')) { throw 'The managed firewall restriction differs from the requested client list.' }
        }
    }
    $deadline=[DateTime]::UtcNow.AddSeconds(90)
    do {
        $client=New-Object Net.Sockets.TcpClient
        try {
            if (-not $client.ConnectAsync('127.0.0.1',6556).Wait(5000)) { throw 'Listener connect timed out.' }
            $client.ReceiveTimeout=15000
            $reader=New-Object IO.StreamReader($client.GetStream())
            $response=$reader.ReadToEnd()
            if ($response -match ('\bversion='+[regex]::Escape($ExpectedInstalledVersion)+'\.0\s') -and $response -match '\bpayload_bytes=(\d+)') {
                $expectedBytes=[int]$Matches[1]
                if ([Text.Encoding]::UTF8.GetByteCount($response) -ne $expectedBytes) { throw 'Installed agent response was truncated.' }
                return
            }
        } finally { $client.Close() }
        Start-Sleep -Seconds 2
    } while ([DateTime]::UtcNow -lt $deadline)
    throw 'No complete, non-warming snapshot with the expected agent version.'
}

function Uninstall-Agent {
    $productCode = Get-AgentProductCode
    if (-not $productCode) {
        return
    }
    $script:uninstallCount++
    $uninstallLog = Join-Path $TestRoot "uninstall-$($script:uninstallCount).log"
    $arguments = @('/x', $productCode, '/qn', 'REBOOT=ReallySuppress', '/norestart', '/L*V', "`"$uninstallLog`"")
    $process = Start-Process -FilePath msiexec.exe -ArgumentList $arguments -Wait -PassThru -WindowStyle Hidden
    if ($process.ExitCode -notin @(0, 1605, 3010)) {
        throw "Acceptance cleanup uninstall failed with exit code $($process.ExitCode). Log: $uninstallLog"
    }
}

function Install-PreviousAgent {
    param([string]$MsiPath)

    $resolvedMsi = (Resolve-Path -LiteralPath $MsiPath).Path
    $script:previousInstallCount++
    $logPath = Join-Path $TestRoot "previous-version-install-$($script:previousInstallCount).log"
    $arguments = @('/i', "`"$resolvedMsi`"", '/qn', 'REBOOT=ReallySuppress', '/norestart', '/L*V', "`"$logPath`"")
    $process = Start-Process -FilePath msiexec.exe -ArgumentList $arguments -Wait -PassThru -WindowStyle Hidden
    if ($process.ExitCode -notin @(0, 3010)) {
        throw "Previous-version MSI installation failed with exit code $($process.ExitCode). Log: $logPath"
    }
}

function Remove-TestResidue {
    & netsh.exe advfirewall firewall delete rule 'name=LibreNMS Windows Agent TCP 6556 (Domain)' | Out-Null
    & netsh.exe advfirewall firewall delete rule 'name=LibreNMS Windows Agent TCP 6556 (Private)' | Out-Null

    $expectedDataDirectory = [IO.Path]::GetFullPath((Join-Path $env:ProgramData 'LibreNMS\Windows Agent'))
    if ($dataDirectory -eq $expectedDataDirectory -and (Test-Path -LiteralPath $dataDirectory)) {
        Remove-Item -LiteralPath $dataDirectory -Recurse -Force
    }
    $expectedInstallDirectory = [IO.Path]::GetFullPath((Join-Path $env:ProgramFiles 'LibreNMS\Windows Agent'))
    if ($installDirectory -eq $expectedInstallDirectory -and (Test-Path -LiteralPath $installDirectory)) {
        Remove-Item -LiteralPath $installDirectory -Recurse -Force
    }
    Remove-Item -LiteralPath 'HKLM:\SOFTWARE\LibreNMS\Windows Agent' -Recurse -Force -ErrorAction SilentlyContinue
    $managedNames=@('LibreNMS Windows Agent TCP 6556 (Domain)','LibreNMS Windows Agent TCP 6556 (Private)')
    $remaining=@(Get-NetFirewallRule -ErrorAction Stop | Where-Object { $managedNames -contains $_.DisplayName })
    if ($remaining.Count -or (Test-Path $dataDirectory) -or (Test-Path $installDirectory) -or
        (Test-Path 'HKLM:\SOFTWARE\LibreNMS\Windows Agent')) { throw 'Explicit disposable-lab residue cleanup was incomplete.' }
}

Assert-Administrator
. (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1')
Assert-DisposableVm -ExpectedComputerName $ExpectedComputerName -ExpectedVmUuid $ExpectedVmUuid -RunId $RunId -SeedMarkerPath $SeedMarkerPath
if ($PreviousMsiPath -and -not $PreviousBaseUrl) { throw 'Legacy rollback requires a retained previous package root with its matching checksum manifest.' }
$resolvedInstaller = (Resolve-Path -LiteralPath $InstallerScript).Path
New-Item -ItemType Directory -Force -Path $TestRoot, $workDirectory | Out-Null

if (Get-Service -Name $serviceName -ErrorAction SilentlyContinue) {
    throw "Refusing acceptance test because $serviceName already exists."
}
if (Get-AgentProductCode) {
    throw 'Refusing acceptance test because a LibreNMS Windows Agent MSI is already registered.'
}
if (Test-Path -LiteralPath $dataDirectory) {
    throw "Refusing acceptance test because the data directory already exists: $dataDirectory"
}
if (Test-Path -LiteralPath $installDirectory) {
    throw "Refusing acceptance test because the install directory already exists: $installDirectory"
}

try {
    if ($CorruptPackageBaseUrl) {
        Write-Output 'Acceptance: checksum mismatch rejects package before MSI registration'
        $rejected=$false
        try {
            & $resolvedInstaller -Version $Version -BaseUrl $CorruptPackageBaseUrl -WorkDir (Join-Path $TestRoot 'corrupt-work') -Silent
        } catch {
            if ($_.Exception.Message -match '(checksum|SHA256|hash).*mismatch|does not match') { $rejected=$true } else { throw }
        }
        if (-not $rejected -or (Get-AgentProductCode) -or (Get-Service $serviceName -ErrorAction SilentlyContinue)) { throw 'Checksum rejection did not leave package/service absent.' }
    }
    if ($PreviousMsiPath) {
        Write-Output 'Acceptance: previous-version installation'
        Install-PreviousAgent -MsiPath $PreviousMsiPath
        $previousVersion = (Get-Item -LiteralPath (Join-Path $installDirectory 'LibreNMS.WindowsAgent.Service.exe')).VersionInfo.FileVersion
        $previousThreeFieldVersion = $previousVersion -replace '\.0$', ''
        Assert-AgentOperational -ExpectedInstalledVersion $previousThreeFieldVersion -SkipManagedPolicy

        $preservedConfigPath = Join-Path $dataDirectory 'agent.json'
        $preservedConfig = Get-Content -LiteralPath $preservedConfigPath -Raw | ConvertFrom-Json
        $preservedConfig.listener.cacheRefreshSeconds = 137
        [IO.File]::WriteAllText(
            $preservedConfigPath,
            ($preservedConfig | ConvertTo-Json -Depth 30) + [Environment]::NewLine,
            [Text.UTF8Encoding]::new($false))

        Write-Output 'Acceptance: version-boundary upgrade with configuration preservation'
        Invoke-AgentInstaller
        Assert-AgentOperational -ExpectedInstalledVersion $Version
        $upgradedConfig = Get-Content -LiteralPath $preservedConfigPath -Raw | ConvertFrom-Json
        if ([int]$upgradedConfig.listener.cacheRefreshSeconds -ne 137) {
            throw 'The version-boundary upgrade did not preserve the existing configuration.'
        }

        Write-Output 'Acceptance: separate legacy rollback by uninstall and previous-version reinstall'
        Uninstall-Agent
        # Older MSIs rewrite their firewall exceptions. The current bootstrap
        # reinstalls the older package, preserves config and reapplies scope.
        $rollbackClients=if($PreviousAllowedClients){$PreviousAllowedClients}else{$AllowedClients}
        Invoke-AgentInstaller -InstallVersion $previousThreeFieldVersion -InstallBaseUrl $PreviousBaseUrl -InstallAllowedClients $rollbackClients
        Assert-AgentOperational -ExpectedInstalledVersion $previousThreeFieldVersion -ExpectedClients $rollbackClients
        $rollbackConfig=Get-Content -LiteralPath $preservedConfigPath -Raw | ConvertFrom-Json
        if ([int]$rollbackConfig.listener.cacheRefreshSeconds -ne 137) { throw 'Legacy rollback lost retained configuration.' }
        Write-Output 'Acceptance: return from legacy rollback to final package'
        Invoke-AgentInstaller
        Assert-AgentOperational -ExpectedInstalledVersion $Version

        Uninstall-Agent
        Remove-TestResidue
        if (Get-Service -Name $serviceName -ErrorAction SilentlyContinue) {
            throw 'The service remained after upgrade-scenario cleanup.'
        }
    }

    Write-Output 'Acceptance: fresh one-command installation'
    Invoke-AgentInstaller
    Assert-AgentOperational -ExpectedInstalledVersion $Version

    Write-Output 'Acceptance: healthy same-version reapply activates saved configuration'
    $beforeRepairHash=(Get-FileHash (Join-Path $dataDirectory 'agent.json') -Algorithm SHA256).Hash
    Invoke-AgentInstaller
    Assert-AgentOperational -ExpectedInstalledVersion $Version
    if ((Get-FileHash (Join-Path $dataDirectory 'agent.json') -Algorithm SHA256).Hash -ne $beforeRepairHash) { throw 'Same-version reapply changed configuration bytes.' }
    $record=Get-CimInstance Win32_Service -Filter "Name='$serviceName'"
    if((Get-Process -Id ([int]$record.ProcessId)).StartTime.ToUniversalTime() -le (Get-Item (Join-Path $dataDirectory 'agent.json')).LastWriteTimeUtc){throw 'Running process predates the saved configuration'}

    Write-Output 'Acceptance: StartService=0 stops an installed running agent'
    Invoke-AgentInstaller -InstallStartService 0
    if((Get-Service $serviceName).Status -ne 'Stopped'){throw 'StartService=0 did not leave the service stopped'}
    Invoke-AgentInstaller
    Assert-AgentOperational -ExpectedInstalledVersion $Version

    # Reapply is configuration maintenance, not Windows Installer file repair.
    # Exercise the documented retained-config uninstall/reinstall repair path.
    foreach($case in @('missing-core','modified-core','modified-exe-config')){
        Write-Output "Acceptance: retained-config uninstall/reinstall repair: $case"
        $name=if($case -eq 'modified-exe-config'){'LibreNMS.WindowsAgent.Service.exe.config'}else{'LibreNMS.WindowsAgent.Core.dll'}
        $file=Join-Path $installDirectory $name
        $backup=Join-Path $TestRoot ($case+'.known-good')
        $expected=(Get-FileHash $file -Algorithm SHA256).Hash
        $configHash=(Get-FileHash (Join-Path $dataDirectory 'agent.json') -Algorithm SHA256).Hash
        Stop-Service $serviceName -Force
        if((Get-Service $serviceName).Status -ne 'Stopped'){throw 'Agent must be stopped before a managed-file fault'}
        Copy-Item $file $backup -Force
        try{
            if($case -eq 'missing-core'){Remove-Item -LiteralPath $file -Force}
            elseif($case -eq 'modified-core'){
                $versionBefore=(Get-Item $file).VersionInfo.FileVersion
                $stream=[IO.File]::Open($file,[IO.FileMode]::Append,[IO.FileAccess]::Write)
                try{$stream.WriteByte(0)}finally{$stream.Dispose()}
                if((Get-Item $file).VersionInfo.FileVersion -ne $versionBefore){throw 'Modified-file case must keep the same PE version'}
            }else{[IO.File]::AppendAllText($file,'<!-- disposable acceptance modification -->')}
            if((Test-Path $file) -and (Get-FileHash $file -Algorithm SHA256).Hash -eq $expected){throw 'Managed file was not actually changed'}
            Uninstall-Agent
            Invoke-AgentInstaller -InstallStartService 0
            if((Get-Service $serviceName).Status -ne 'Stopped'){throw 'Fresh reinstall with StartService=0 unexpectedly started the service'}
            if((Get-FileHash $file -Algorithm SHA256).Hash -ne $expected){throw 'Uninstall/reinstall did not restore the known-good managed bytes'}
            if((Get-FileHash (Join-Path $dataDirectory 'agent.json') -Algorithm SHA256).Hash -ne $configHash){throw 'File repair lost retained user configuration'}
        }finally{
            # Do not deliberately load the modified file, even after a failed test.
            if((Get-Service $serviceName -ErrorAction SilentlyContinue).Status -eq 'Running'){Stop-Service $serviceName -Force}
            if((Test-Path $installDirectory) -and (Test-Path $backup)){
                if(-not (Test-Path $file) -or (Get-FileHash $file -Algorithm SHA256).Hash -ne $expected){Copy-Item $backup $file -Force}
            }
        }
        Invoke-AgentInstaller
        Assert-AgentOperational -ExpectedInstalledVersion $Version
    }

    Write-Output 'Acceptance: clean uninstall'
    Uninstall-Agent
    if (Get-Service -Name $serviceName -ErrorAction SilentlyContinue) {
        throw 'The service remained after uninstall.'
    }
    if (Get-AgentProductCode) {
        throw 'The MSI registration remained after uninstall.'
    }
    if (-not (Test-Path (Join-Path $dataDirectory 'agent.json'))) { throw 'Expected retained configuration after MSI uninstall.' }
    Write-Output 'Acceptance: MSI uninstall retained configuration/firewall residue; explicit lab cleanup removes it in finally'

    Write-Output 'Acceptance: occupied-port preflight'
    $listener = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 6556)
    $listener.Start()
    try {
        $blocked = $false
        try {
            Invoke-AgentInstaller
        } catch {
            if ($_.Exception.Message -match 'TCP port 6556 is already in use') {
                $blocked = $true
            } else {
                throw
            }
        }
        if (-not $blocked) {
            throw 'The installer did not block an occupied listener port.'
        }
        if (Get-AgentProductCode) {
            throw 'The occupied-port preflight changed MSI registration.'
        }
    } finally {
        $listener.Stop()
    }

    Write-Output 'Acceptance: reinstall after a preflight refusal'
    Invoke-AgentInstaller
    Assert-AgentOperational -ExpectedInstalledVersion $Version

    Write-Output "Elevated installer acceptance passed for $Version."
} finally {
    Uninstall-Agent
    Remove-TestResidue
    if (Get-Service -Name $serviceName -ErrorAction SilentlyContinue) {
        throw 'Acceptance cleanup left the service installed.'
    }
    if (Get-AgentProductCode) {
        throw 'Acceptance cleanup left MSI registration installed.'
    }
}
