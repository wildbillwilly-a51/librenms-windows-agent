[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$ExpectedComputerName,
    [Parameter(Mandatory=$true)][guid]$ExpectedVmUuid,
    [Parameter(Mandatory=$true)][guid]$RunId,
    [Parameter(Mandatory=$true)][string]$SeedMarkerPath,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [Parameter(Mandatory=$true)][string]$MsiPath,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedMsiSha256
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Assert-DisposableVm.ps1')
Assert-DisposableVm -ExpectedComputerName $ExpectedComputerName -ExpectedVmUuid $ExpectedVmUuid -RunId $RunId -SeedMarkerPath $SeedMarkerPath
. (Join-Path $PSScriptRoot 'VmAcceptanceTask.ps1')
Assert-NoVmAcceptanceTasks
if(Test-Path -LiteralPath $OutputDirectory){throw 'Preserve previous ownership acceptance evidence'}
$MsiPath=(Resolve-Path -LiteralPath $MsiPath).ProviderPath
if((Get-FileHash $MsiPath -Algorithm SHA256).Hash -ine $ExpectedMsiSha256){throw 'Exact candidate MSI required'}
if((Get-Service LibreNMSWindowsAgent).Status -ne 'Running'){throw 'Require healthy installed agent'}
New-Item -ItemType Directory $OutputDirectory|Out-Null
$OutputDirectory=(Resolve-Path -LiteralPath $OutputDirectory).ProviderPath
$config='C:\ProgramData\LibreNMS\Windows Agent\agent.json'
$configHash=(Get-FileHash $config -Algorithm SHA256).Hash
$scheduler=New-Object -ComObject Schedule.Service;$scheduler.Connect()
$folder=$scheduler.GetFolder('\LibreNMS');$name='Windows Agent Startup Recovery'
$original=$folder.GetTask($name);$originalXml=[string]$original.Xml
$definition=$original.Definition
$expectedAction=Join-Path $env:ProgramFiles 'LibreNMS\Windows Agent\LibreNMS.WindowsAgent.StartupRecovery.exe'
if([string]$definition.RegistrationInfo.Description -notmatch '^LibreNMS Windows Agent bounded startup recovery v[1-9][0-9]*$' -or
    [string]$definition.Principal.UserId -notin @('SYSTEM','S-1-5-18','NT AUTHORITY\SYSTEM') -or
    [int]$definition.Principal.LogonType -ne 5 -or $definition.Actions.Count -ne 1){throw 'Preserve a task outside the product fixture scope'}
$action=$definition.Actions.Item(1)
if([int]$action.Type -ne 0 -or [IO.Path]::GetFullPath([string]$action.Path) -ine $expectedAction -or
    [string]$action.Arguments -cne '--recover' -or -not [string]::IsNullOrEmpty([string]$action.WorkingDirectory)){throw 'Preserve a task outside the product action scope'}
$adminAcl='D:P(A;;FA;;;SY)(A;;FA;;;BA)'
[IO.File]::WriteAllText((Join-Path $OutputDirectory 'original.xml'),$originalXml,[Text.Encoding]::Unicode)
$original.GetSecurityDescriptor(7)|Set-Content (Join-Path $OutputDirectory 'original.sddl')
$report=[ordered]@{result='INCOMPLETE';msiSha256=$ExpectedMsiSha256;cases=@();cleanupErrors=@()}
function Remove-TestTask {
    try{$folder.DeleteTask($name,0)}catch{
        $detail=$_.Exception;while($detail.InnerException){$detail=$detail.InnerException}
        if(($detail.HResult -band 0xffff) -notin @(2,3)){throw}
    }
}
function Restore-OriginalTask {
    Remove-TestTask
    $folder.RegisterTask($name,$originalXml,22,'SYSTEM',$null,5,$adminAcl)|Out-Null
}
function Invoke-Repair([string]$Label,[int]$Expected){
    $log=Join-Path $OutputDirectory ($Label+'.log')
    $p=Start-Process msiexec.exe -ArgumentList @('/i',('"'+$MsiPath+'"'),'REINSTALL=ALL','REINSTALLMODE=vomus','/qn','REBOOT=ReallySuppress','/norestart','/L*V',('"'+$log+'"')) -Wait -PassThru -WindowStyle Hidden
    if($p.ExitCode -ne $Expected){throw ('Unexpected ownership-test MSI result: '+$p.ExitCode)}
    if($Expected -eq 1603 -and -not (Select-String -Path $log -Pattern 'CustomAction InstallStartupRecovery returned actual error code 18')){throw 'Task ownership guard did not cause the expected failure'}
    if($Expected -eq 0 -and (Select-String -Path $log -SimpleMatch 'Return value 3')){throw 'Successful repair contains a failure marker'}
}
try{
    foreach($case in @('other-principal','user-writable')){
        $definition=$scheduler.NewTask(0);$definition.XmlText=$originalXml
        $definition.Settings.Enabled=$false
        $identity='SYSTEM';$acl=$adminAcl
        if($case -eq 'other-principal'){$identity='LOCAL SERVICE';$definition.Principal.UserId=$identity;$definition.Principal.LogonType=5}
        else{$acl='D:P(A;;FA;;;SY)(A;;FA;;;BA)(A;;FW;;;BU)'}
        # Only a benign, disabled copy of the product action is registered.
        # These deliberately conflicting policies exist only in this guarded VM.
        # Recreate this exact task: definition updates may retain the old DACL,
        # while SetSecurityDescriptor can append an ACE and lose protection.
        Remove-TestTask
        $folder.RegisterTaskDefinition($name,$definition,22,$identity,$null,5,$acl)|Out-Null
        $before=$folder.GetTask($name)
        $xml=[string]$before.Xml;$security=[string]$before.GetSecurityDescriptor(7)
        $principal=[string]$before.Definition.Principal.UserId
        $security|Set-Content (Join-Path $OutputDirectory ($case+'-before.sddl'))
        if($case -eq 'other-principal' -and $principal -in @('SYSTEM','S-1-5-18','NT AUTHORITY\SYSTEM')){throw 'Negative principal fixture is still SYSTEM'}
        if($case -eq 'user-writable' -and $security -notmatch ';;;BU\)'){throw 'Negative permission fixture was not installed'}
        [IO.File]::WriteAllText((Join-Path $OutputDirectory ($case+'-before.xml')),$xml,[Text.Encoding]::Unicode)
        Invoke-Repair ($case+'-rejected') 1603
        $after=$folder.GetTask($name)
        if([string]$after.Xml -cne $xml -or [string]$after.GetSecurityDescriptor(7) -cne $security -or [string]$after.Definition.Principal.UserId -cne $principal){throw 'Conflicting task was changed or elevated during failure/rollback'}
        if((Get-FileHash $config -Algorithm SHA256).Hash -ine $configHash -or (Get-Service LibreNMSWindowsAgent).Status -ne 'Running'){throw 'Ownership rejection did not preserve the installed agent'}
        $report.cases+=@{case=$case;msiExit=1603;actualGuardExit=18;exactXmlPreserved=$true;exactSecurityPreserved=$true;principalPreserved=$principal;serviceRunning=$true}
        Restore-OriginalTask
        Invoke-Repair ($case+'-secure-reapply') 0
    }
    $report.result='PASS conflicting task identity/permissions rejected without elevation or modification'
}finally{
    try{Restore-OriginalTask}catch{$report.cleanupErrors+=$_.Exception.Message}
    $report|ConvertTo-Json -Depth 6|Set-Content (Join-Path $OutputDirectory 'result.json')
}
if($report.cleanupErrors.Count){throw ($report.cleanupErrors -join '; ')}
$report|ConvertTo-Json -Depth 6
