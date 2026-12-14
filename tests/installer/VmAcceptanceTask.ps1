# Task Scheduler RPC keeps a bounded guest helper independent of WinRM.
# Mutations require Assert-DisposableVm; the read-only task inventory may precede
# its CIM queries. Task names are unique and cleanup is exact.
function New-VmAcceptanceTask {
    param([string]$ScriptPath,[string[]]$ArgumentList,[string]$OutputDirectory)
    if(-not (Test-Path -LiteralPath $ScriptPath -PathType Leaf)){throw 'Missing VM helper script'}
    $taskName='LibreNMSAgentAcceptance-'+[guid]::NewGuid().ToString('N')
    if($ArgumentList.Count % 2){throw 'Helper arguments must be named value pairs'}
    $entries=@()
    for($index=0;$index -lt $ArgumentList.Count;$index+=2){
        $key=$ArgumentList[$index]
        if($key -notmatch '^-[A-Za-z][A-Za-z0-9]*$'){throw 'Invalid helper parameter name'}
        $entries+="'"+$key.Substring(1)+"'='"+$ArgumentList[$index+1].Replace("'","''")+"'"
    }
    New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
    $stdout=(Join-Path $OutputDirectory 'helper.stdout').Replace("'","''")
    $stderr=(Join-Path $OutputDirectory 'helper.stderr').Replace("'","''")
    $errorPath=(Join-Path $OutputDirectory 'helper-error.txt').Replace("'","''")
    $wrapper='$ErrorActionPreference=''Stop''; $parameters=@{'+($entries -join ';')+'}; try { & '''+$ScriptPath.Replace("'","''")+''' @parameters 1> '''+$stdout+''' 2> '''+$stderr+'''; exit 0 } catch { [IO.File]::WriteAllText('''+$errorPath+''',($_ | Out-String)); exit 1 }'
    $encoded=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($wrapper))
    if($encoded.Length -gt 7000){throw 'Use shorter disposable helper paths/arguments'}
    $quoted='-NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand '+$encoded
    $command=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $xml=@'
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
 <Principals><Principal id="Helper"><UserId>S-1-5-18</UserId><RunLevel>HighestAvailable</RunLevel></Principal></Principals>
 <Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries><StopIfGoingOnBatteries>false</StopIfGoingOnBatteries><AllowHardTerminate>false</AllowHardTerminate><AllowStartOnDemand>true</AllowStartOnDemand><Enabled>true</Enabled><Hidden>true</Hidden><ExecutionTimeLimit>PT15M</ExecutionTimeLimit></Settings>
 <Actions Context="Helper"><Exec><Command>COMMAND</Command><Arguments>ARGUMENTS</Arguments></Exec></Actions>
</Task>
'@
    $xml=$xml.Replace('COMMAND',[Security.SecurityElement]::Escape($command)).Replace('ARGUMENTS',[Security.SecurityElement]::Escape($quoted))
    New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
    $xmlPath=Join-Path $OutputDirectory ($taskName+'.xml')
    [IO.File]::WriteAllText($xmlPath,$xml,[Text.Encoding]::Unicode)
    $created=$false
    try{
        $output=& schtasks.exe /Create /TN $taskName /XML $xmlPath /RU SYSTEM 2>&1
        if($LASTEXITCODE -ne 0){throw "Task creation failed: $output"}
        $created=$true
        $registered=@(& schtasks.exe /Query /TN $taskName /XML 2>&1) -join [Environment]::NewLine
        if($LASTEXITCODE -ne 0){throw 'Could not verify registered helper task'}
        [xml]$definition=$registered
        if($definition.SelectNodes('//*[local-name()="Triggers"]/*').Count -ne 0){throw 'Helper must have no scheduled triggers'}
        if($definition.SelectSingleNode('//*[local-name()="UserId"]').InnerText -notin @('S-1-5-18','SYSTEM')){throw 'Expected only the disposable guest SYSTEM account'}
        if($definition.SelectSingleNode('//*[local-name()="ExecutionTimeLimit"]').InnerText -ne 'PT15M'){throw 'Unexpected task lifetime'}
        if($definition.SelectSingleNode('//*[local-name()="AllowHardTerminate"]').InnerText -ne 'false'){throw 'Helper must retain its own bounded cleanup'}
        [IO.File]::WriteAllText((Join-Path $OutputDirectory ($taskName+'.registered.xml')),$registered,[Text.Encoding]::Unicode)
        return [pscustomobject]@{Name=$taskName;XmlPath=$xmlPath}
    }catch{
        if($created){& schtasks.exe /Delete /TN $taskName /F | Out-Null}
        throw
    }
}
function Start-VmAcceptanceTask {
    param([object]$Task)
    if($Task.Name -notmatch '^LibreNMSAgentAcceptance-[a-f0-9]{32}$'){throw 'Invalid owned task name'}
    $output=& schtasks.exe /Run /TN $Task.Name 2>&1
    if($LASTEXITCODE -ne 0){throw "Task start failed: $output"}
}
function Remove-VmAcceptanceTask {
    param([object]$Task)
    if($Task.Name -notmatch '^LibreNMSAgentAcceptance-[a-f0-9]{32}$'){throw 'Invalid owned task name'}
    $output=& schtasks.exe /Delete /TN $Task.Name /F 2>&1
    if($LASTEXITCODE -ne 0){throw "Exact helper task cleanup failed: $output"}
}
function Assert-NoVmAcceptanceTasks {
    param([string]$AllowedTaskName='')
    if($AllowedTaskName -and $AllowedTaskName -notmatch '^LibreNMSAgentAcceptance-[a-f0-9]{32}$'){throw 'Invalid exact recovery task name'}
    # Read-only Scheduler RPC can precede the CIM interlock, so an unfinished
    # WMI fault is refused before a CIM query could block on paused providers.
    $scheduler=$null;$folder=$null;$tasks=$null;$names=@()
    try{
        $scheduler=New-Object -ComObject Schedule.Service
        $scheduler.Connect();$folder=$scheduler.GetFolder('\');$tasks=$folder.GetTasks(1)
        for($index=1;$index -le $tasks.Count;$index++){
            $item=$tasks.Item($index)
            try{if($item.Name -like 'LibreNMSAgentAcceptance-*' -and $item.Name -ne $AllowedTaskName){$names+=[string]$item.Name}}
            finally{[void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($item)}
        }
    }finally{
        foreach($item in @($tasks,$folder,$scheduler)){if($null -ne $item){[void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($item)}}
    }
    if($names.Count){throw ('Unfinished disposable acceptance tasks: '+($names -join ', ')+'. Use their exact manifests for guarded recovery before another test.')}
}
