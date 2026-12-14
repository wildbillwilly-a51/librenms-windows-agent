[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$tokens=$null;$errors=$null
$path=Join-Path $PSScriptRoot '../../install-agent.ps1'
$ast=[Management.Automation.Language.Parser]::ParseFile($path,[ref]$tokens,[ref]$errors)
if($errors.Count){throw 'Installer did not parse'}
$function=$ast.Find({param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Start-AgentWithSavedConfiguration'},$true)
if(-not $function){throw 'Missing configuration activation helper'}
Invoke-Expression $function.Extent.Text
$serviceName='synthetic-agent'
$commit=[DateTime]::UtcNow.AddMinutes(-1)
$script:state='Running';$script:started=$commit.AddSeconds(-10)
$script:restarts=0;$script:starts=0;$script:failRead=$false
function Get-Service { param($Name,$ErrorAction) [pscustomobject]@{Status=$script:state} }
function Get-CimInstance { param($ClassName,$Filter,$ErrorAction) [pscustomobject]@{State=$script:state;ProcessId=42} }
function Get-Process {
 param($Id,$ErrorAction)
 if($script:failRead){$script:failRead=$false;throw 'Synthetic process exit while reading'}
 [pscustomobject]@{StartTime=$script:started}
}
function Restart-Service { param($Name,[switch]$Force,$ErrorAction) $script:restarts++;$script:started=$commit.AddSeconds(1);$script:state='Running' }
function Start-Service { param($Name,$ErrorAction) $script:starts++;$script:started=$commit.AddSeconds(1);$script:state='Running' }
Start-AgentWithSavedConfiguration $commit
if($script:restarts -ne 1 -or $script:starts -ne 0){throw 'An old running process must restart after the write'}
$script:restarts=0;$script:starts=0;$script:started=$commit.AddSeconds(1)
Start-AgentWithSavedConfiguration $commit
if($script:restarts -or $script:starts){throw 'A process already started after the write needs no extra restart'}
$script:state='Stopped'
Start-AgentWithSavedConfiguration $commit
if($script:starts -ne 1 -or $script:restarts){throw 'A stopped service must start'}
$script:starts=0;$script:failRead=$true
Start-AgentWithSavedConfiguration $commit
if($script:restarts -ne 1 -or $script:starts){throw 'An unreadable old process must not skip configuration activation'}
$script:restarts=0;$script:started=$commit.AddSeconds(10)
Start-AgentWithSavedConfiguration -ConfigurationCommittedUtc $commit -PreviousProcessId 42 -PreviousProcessStartedUtc $script:started
if($script:restarts -ne 1){throw 'A known old process must not pass after a backwards wall-clock step'}
'PASS five configuration activation cases; service and process calls mocked'
