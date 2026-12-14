$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'AgentLogContinuity.ps1')
$root=Join-Path ([IO.Path]::GetTempPath()) ('agent-log-check-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root | Out-Null
$path=Join-Path $root 'agent.log'
function Expect-Rejected([object]$Observation){
    $rejected=$false
    try{$null=Read-AgentLogObservation $Observation}catch{$rejected=$true}
    if(-not $rejected){throw 'Ambiguous log history was accepted'}
}
try{
    [IO.File]::WriteAllText($path,"baseline`n")
    $o=New-AgentLogObservation $path
    [IO.File]::AppendAllText($path,"new ERROR evidence`n")
    if((Read-AgentLogObservation $o) -notmatch 'new ERROR evidence'){throw 'Appended errors lost'}
    [IO.File]::WriteAllText($path,"x`n");Expect-Rejected $o
    [IO.File]::WriteAllText($path,"baseline`n");$o=New-AgentLogObservation $path
    [IO.File]::WriteAllText($path,"modified baseline that outgrew the old log`n");Expect-Rejected $o
    [IO.File]::WriteAllText($path,"baseline`n");$o=New-AgentLogObservation $path
    [IO.File]::WriteAllText(($path+'.1'),"rotation`n");Expect-Rejected $o
    $o=New-AgentLogObservation $path
    [IO.File]::WriteAllText(($path+'.1'),"different rotation`n");Expect-Rejected $o
    [IO.File]::WriteAllText($path,'partial ERROR');$o=New-AgentLogObservation $path
    [IO.File]::AppendAllText($path," completed`n")
    if((Read-AgentLogObservation $o) -notmatch 'partial ERROR completed'){throw 'Partial baseline line lost'}
    $o=New-AgentLogObservation $path
    $writer=[IO.FileStream]::new($path,[IO.FileMode]::Append,[IO.FileAccess]::Write,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
    try{
        $bytes=[Text.Encoding]::UTF8.GetBytes("while writer is open`n")
        $writer.Write($bytes,0,$bytes.Length);$writer.Flush()
        if((Read-AgentLogObservation $o) -notmatch 'while writer is open'){throw 'Shared writer observation failed'}
    }finally{$writer.Dispose()}
    'PASS seven log continuity checks including an active shared writer'
}finally{
    # The generated fixture contains only these two known files.
    foreach($name in @('agent.log','agent.log.1')){if(Test-Path -LiteralPath (Join-Path $root $name)){Remove-Item -LiteralPath (Join-Path $root $name)}}
    Remove-Item -LiteralPath $root
}
