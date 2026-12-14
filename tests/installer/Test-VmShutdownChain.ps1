$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'VmShutdownChain.ps1')
function New-Chain {
    # Kernel events can be recorded after 6005 while describing the prior shutdown.
    @(
        [pscustomobject]@{Id=1074;Provider='User32';RecordId=101;Utc='2000-01-01T00:00:11Z';Data=@{param1='C:\Windows\system32\shutdown.exe (HOST)';param5='shutdown'}}
        [pscustomobject]@{Id=6005;Provider='EventLog';RecordId=102;Utc='2000-01-01T00:01:10Z';Data=@{}}
        [pscustomobject]@{Id=13;Provider='Microsoft-Windows-Kernel-General';RecordId=105;Utc='2000-01-01T00:00:20Z';Data=@{StopTime='2000-01-01T00:00:20Z'}}
        [pscustomobject]@{Id=12;Provider='Microsoft-Windows-Kernel-General';RecordId=106;Utc='2000-01-01T00:01:01Z';Data=@{StartTime='2000-01-01T00:01:00Z'}}
        [pscustomobject]@{Id=20;Provider='Microsoft-Windows-Kernel-Boot';RecordId=107;Utc='2000-01-01T00:01:01Z';Data=@{LastShutdownGood='true';LastBootGood='true';LastBootId='2'}}
    )
}
function Invoke-Chain([object[]]$Rows){
    Get-VmShutdownChainProof -Events $Rows -BaselineRecordId 100 -RequestUtc '2000-01-01T00:00:10Z' -PreviousBootUtc '1999-12-31T23:00:00Z' -CurrentBootUtc '2000-01-01T00:01:00Z'
}
$assertions=0
function Assert-Rejected([object[]]$Rows){
    $failed=$false
    try{$null=Invoke-Chain $Rows}catch{$failed=$true}
    if(-not $failed){throw 'Invalid shutdown chain was accepted'}
    $script:assertions++
}
$proof=Invoke-Chain (New-Chain)
if($proof.method -ne 'kernel-shutdown-chain-v1' -or $proof.kernelStopRecordId -le $proof.eventlogStartupRecordId){throw 'Valid reordered kernel chain was rejected'}
$assertions++
$rows=New-Chain;$rows+= [pscustomobject]@{Id=6006;Provider='EventLog';RecordId=103;Utc='2000-01-01T00:00:15Z';Data=@{}};$null=Invoke-Chain $rows;$assertions++
foreach($stop in @('2000-01-01T00:00:05Z','2000-01-01T00:01:05Z')){$rows=New-Chain;$rows[2].Data.StopTime=$stop;Assert-Rejected $rows}
$rows=New-Chain;$rows+= $rows[2];Assert-Rejected $rows
$rows=@(New-Chain|Where-Object Id -ne 13);Assert-Rejected $rows
foreach($field in @('LastShutdownGood','LastBootGood')){$rows=New-Chain;$rows[4].Data[$field]='false';Assert-Rejected $rows}
$rows=New-Chain;$rows[3].Data.StartTime='2000-01-01T00:01:05Z';Assert-Rejected $rows
$rows=New-Chain;$rows+= $rows[3];Assert-Rejected $rows
$rows=New-Chain;$rows+= $rows[1];Assert-Rejected $rows
foreach($dirty in @(41,6008)){$rows=New-Chain;$rows+=[pscustomobject]@{Id=$dirty;Provider='EventLog';RecordId=104;Utc='2000-01-01T00:01:02Z';Data=@{}};Assert-Rejected $rows}
$rows=New-Chain;$rows+=[pscustomobject]@{Id=1;Provider='Microsoft-Windows-Kernel-General';RecordId=104;Utc='2000-01-01T00:00:30Z';Data=@{OldTime='2000-01-01T00:00:29Z';NewTime='2000-01-01T00:00:30Z'}};Assert-Rejected $rows
$rows=@(New-Chain|Where-Object Id -ne 1074);Assert-Rejected $rows
$rows=New-Chain;$rows[0].Data.param5='restart';Assert-Rejected $rows
$rows=New-Chain;$rows[0].Data.param1='C:\Windows\system32\other.exe (HOST)';Assert-Rejected $rows
$rows=New-Chain;$rows[2].RecordId=99;Assert-Rejected $rows
$rows=New-Chain;$rows[4].Utc='2000-01-01T00:00:50Z';Assert-Rejected $rows
Write-Output "$assertions shutdown-chain assertions passed; pure synthetic events, no VM/service changes."
