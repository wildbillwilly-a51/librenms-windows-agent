# Fail closed if rotation or rewriting makes an observation window ambiguous.
function Read-AgentSharedLogBytes {
    param([Parameter(Mandatory=$true)][string]$Path)
    $stream=[IO.FileStream]::new($Path,[IO.FileMode]::Open,[IO.FileAccess]::Read,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
    try{
        $length=$stream.Length
        if($length -gt 16MB){throw 'Unexpectedly large acceptance log'}
        $bytes=New-Object byte[] ([int]$length)
        $offset=0
        while($offset -lt $bytes.Length){
            $read=$stream.Read($bytes,$offset,$bytes.Length-$offset)
            if($read -eq 0){throw 'Acceptance log changed while being read'}
            $offset+=$read
        }
        return ,$bytes
    }finally{$stream.Dispose()}
}

function Get-AgentSharedLogHash {
    param([Parameter(Mandatory=$true)][string]$Path)
    $sha=[Security.Cryptography.SHA256]::Create()
    try{[Convert]::ToBase64String($sha.ComputeHash((Read-AgentSharedLogBytes $Path)))}finally{$sha.Dispose()}
}

function New-AgentLogObservation {
    param([Parameter(Mandatory=$true)][string]$Path)
    $bytes=Read-AgentSharedLogBytes $Path
    if($bytes.Length -gt 16MB){throw 'Unexpectedly large acceptance log'}
    $sha=[Security.Cryptography.SHA256]::Create()
    try{$prefix=[Convert]::ToBase64String($sha.ComputeHash($bytes))}finally{$sha.Dispose()}
    $offset=$bytes.Length
    if($offset -and $bytes[$offset-1] -ne 10){
        while($offset -and $bytes[$offset-1] -ne 10){$offset--}
    }
    $rotated=$Path+'.1'
    $previous=if(Test-Path -LiteralPath $rotated){Get-AgentSharedLogHash $rotated}else{''}
    [pscustomobject]@{Path=$Path;PrefixLength=$bytes.Length;PrefixHash=$prefix;Offset=$offset;LastLength=$bytes.Length;RotatedHash=$previous}
}

function Read-AgentLogObservation {
    param([Parameter(Mandatory=$true)][object]$Observation)
    $bytes=Read-AgentSharedLogBytes $Observation.Path
    if($bytes.Length -gt 16MB -or $bytes.Length -lt $Observation.LastLength){throw 'Acceptance log was truncated or rotated'}
    $sha=[Security.Cryptography.SHA256]::Create()
    try{$prefix=[Convert]::ToBase64String($sha.ComputeHash($bytes,0,$Observation.PrefixLength))}finally{$sha.Dispose()}
    if($prefix -ne $Observation.PrefixHash){throw 'Acceptance log baseline was rewritten or rotated'}
    $rotated=$Observation.Path+'.1'
    $previous=if(Test-Path -LiteralPath $rotated){Get-AgentSharedLogHash $rotated}else{''}
    if($previous -ne $Observation.RotatedHash){throw 'Acceptance log rotated during observation'}
    $Observation.LastLength=$bytes.Length
    [Text.Encoding]::UTF8.GetString($bytes,$Observation.Offset,$bytes.Length-$Observation.Offset)
}
