[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$tokens = $null
$parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'install-agent.ps1'), [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count) { throw 'Installer did not parse.' }
foreach ($name in @('ConvertTo-AllowedClientList', 'Set-AgentConfiguration', 'Set-AgentFirewall')) {
    $function = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }, $true)
    if (-not $function) { throw "Missing installer function $name" }
    Invoke-Expression $function.Extent.Text
}

# Replace only OS boundary calls. These checks change no firewall or service.
$script:RemainingRules = @()
$script:QueryFails = $false
$script:QueryCalls = 0
$script:FailOnQuery = 0
$script:DeleteExit = 0
$script:AddExit = 0
$script:NetshCalls = @()
function Get-AgentFirewallRuleNames {
    param([string[]]$Names)
    $script:QueryCalls++
    if ($script:QueryFails -or $script:QueryCalls -eq $script:FailOnQuery) { throw 'Synthetic firewall query failure.' }
    $script:RemainingRules
}
function netsh.exe {
    param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Arguments)
    $script:NetshCalls += ,$Arguments
    $global:LASTEXITCODE = if ($Arguments[2] -eq 'add') { $script:AddExit } else { $script:DeleteExit }
}
$script:Assertions = 0
function Assert-True([bool]$Value, [string]$Reason) { $script:Assertions++; if (-not $Value) { throw $Reason } }

$AllowedClients = ''
$requestedAllowedClients = ConvertTo-AllowedClientList $AllowedClients
$ListenAddress = '0.0.0.0'
$ListenPort = 6556
$EnableFactoryTalkNativeCounters = 1
$PreserveConfig = 1
$ConfigPath = ''
$AddFirewallRule = 1
$script:EffectiveAllowedClients = @('192.0.2.10', '2001:db8::/64')

Assert-True (Set-AgentFirewall -AgentExe 'C:\Agent\agent.exe') 'Verified rule removal and creation should succeed.'
$adds = @($script:NetshCalls | Where-Object { $_[2] -eq 'add' })
Assert-True ($adds.Count -eq 2 -and ($adds[0] -contains 'remoteip=192.0.2.10,2001:db8::/64')) 'Firewall must use the preserved allowlist.'
$script:DeleteExit = 1
$script:RemainingRules = @('LibreNMS Windows Agent TCP 6556')
Assert-True (-not (Set-AgentFirewall -AgentExe 'C:\Agent\agent.exe')) 'Exit 1 must not hide an unscoped legacy rule.'
$script:RemainingRules = @()
Assert-True (Set-AgentFirewall -AgentExe 'C:\Agent\agent.exe') 'Exit 1 with verified absence is an idempotent reapply.'
$script:QueryFails = $true
$script:NetshCalls = @()
Assert-True (-not (Set-AgentFirewall -AgentExe 'C:\Agent\agent.exe')) 'An unverified removal cannot report success.'
Assert-True ($script:NetshCalls.Count -eq 0) 'An unavailable verification API must preserve existing rules.'
$script:QueryFails = $false
$script:QueryCalls = 0
$script:FailOnQuery = 2
Assert-True (-not (Set-AgentFirewall -AgentExe 'C:\Agent\agent.exe')) 'A post-delete query failure cannot report success.'
Assert-True (@($script:NetshCalls | Where-Object { $_[2] -eq 'add' }).Count -eq 2) 'Scoped replacements must still be attempted after post-delete query failure.'
$script:FailOnQuery = 0
$script:AddExit = 1
Assert-True (-not (Set-AgentFirewall -AgentExe 'C:\Agent\agent.exe')) 'Failed scoped creation cannot report success.'
$AddFirewallRule = 0
$script:NetshCalls = @()
Assert-True (Set-AgentFirewall -AgentExe 'C:\Agent\agent.exe') 'Explicit firewall opt-out should verify cleanup.'
Assert-True (@($script:NetshCalls | Where-Object { $_[2] -eq 'add' }).Count -eq 0) 'Opt-out must not add rules.'

$work = Join-Path ([IO.Path]::GetTempPath()) ('agent-hardening-test-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    $target = Join-Path $work 'agent.json'
    $template = Join-Path $repoRoot 'samples/agent.json'
    $config = Get-Content -LiteralPath $template -Raw | ConvertFrom-Json
    $config.listener.allowedClients = @('192.0.2.10')
    $config | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath $target
    Set-AgentConfiguration -TemplatePath $template -TargetPath $target
    Assert-True ($script:EffectiveAllowedClients.Count -eq 1 -and $script:EffectiveAllowedClients[0] -eq '192.0.2.10') 'An upgrade must preserve the existing allowlist.'
    $AllowedClients = '*'
    $requestedAllowedClients = ConvertTo-AllowedClientList $AllowedClients
    Set-AgentConfiguration -TemplatePath $template -TargetPath $target
    Assert-True ($script:EffectiveAllowedClients.Count -eq 0) 'Only explicit wildcard may clear the allowlist.'
    $rejected = $false
    try { ConvertTo-AllowedClientList '192.0.2.10,*' | Out-Null } catch { $rejected = $true }
    Assert-True $rejected 'Mixed wildcard and addresses must be rejected.'
} finally {
    $resolved = [IO.Path]::GetFullPath($work)
    $temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
    if ($resolved.StartsWith($temp, [StringComparison]::OrdinalIgnoreCase)) { Remove-Item -LiteralPath $resolved -Recurse -Force }
}
Write-Output "$script:Assertions installer hardening assertions passed; OS calls mocked, no firewall or service changes."
