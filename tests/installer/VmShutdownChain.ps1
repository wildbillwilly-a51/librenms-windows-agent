# Pure clean-shutdown evidence checks, shared by native boot acceptance and
# synthetic negative fixtures. Record IDs identify events; timestamps order them.
function ConvertTo-VmShutdownUtc {
    param([Parameter(Mandatory=$true)]$Value)
    if($Value -is [DateTimeOffset]){return $Value.UtcDateTime}
    if($Value -is [DateTime]){return $Value.ToUniversalTime()}
    return [DateTimeOffset]::Parse([string]$Value,[Globalization.CultureInfo]::InvariantCulture).UtcDateTime
}

function ConvertTo-VmShutdownEvent {
    param([Parameter(Mandatory=$true)]$Record)
    $xml=[xml]$Record.ToXml()
    $data=@{}
    foreach($node in @($xml.Event.EventData.Data)){
        if($null -ne $node -and $node.Name){
            if($data.ContainsKey([string]$node.Name)){throw 'Duplicate native shutdown event field'}
            $data[[string]$node.Name]=[string]$node.InnerText
        }
    }
    [pscustomobject]@{Id=[int]$Record.Id;Provider=[string]$Record.ProviderName;RecordId=[long]$Record.RecordId;Utc=$Record.TimeCreated.ToUniversalTime();Data=$data}
}

function Get-VmShutdownChainProof {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)][object[]]$Events,
        [Parameter(Mandatory=$true)][long]$BaselineRecordId,
        [Parameter(Mandatory=$true)]$RequestUtc,
        [Parameter(Mandatory=$true)]$PreviousBootUtc,
        [Parameter(Mandatory=$true)]$CurrentBootUtc
    )
    $request=ConvertTo-VmShutdownUtc $RequestUtc
    $previous=ConvertTo-VmShutdownUtc $PreviousBootUtc
    $boot=ConvertTo-VmShutdownUtc $CurrentBootUtc
    $window=@($Events|Where-Object {[long]$_.RecordId -gt $BaselineRecordId})
    $eventlog=@($window|Where-Object {$_.Id -eq 6005 -and $_.Provider -eq 'EventLog'})
    if($eventlog.Count -ne 1){throw 'Exactly one current Event Log startup is required'}
    $eventlogUtc=ConvertTo-VmShutdownUtc $eventlog[0].Utc
    if(-not ($previous -lt $request -and $request -lt $boot -and $boot -le $eventlogUtc)){throw 'Shutdown receipt and boot times are not ordered'}
    if(@($window|Where-Object {$_.Id -in @(41,6008)}).Count){throw 'Unexpected shutdown evidence is present'}
    foreach($change in @($window|Where-Object {$_.Id -eq 1 -and $_.Provider -eq 'Microsoft-Windows-Kernel-General'})){
        $old=ConvertTo-VmShutdownUtc $change.Data.OldTime
        $new=ConvertTo-VmShutdownUtc $change.Data.NewTime
        $changed=ConvertTo-VmShutdownUtc $change.Utc
        $low=if($old -lt $new){$old}else{$new}
        $high=if($old -gt $new){$old}else{$new}
        if(($changed -ge $request -and $changed -le $eventlogUtc) -or ($low -le $eventlogUtc -and $high -ge $request)){throw 'Clock changed during the shutdown/boot evidence chain'}
    }
    $requests=@($window|Where-Object {$_.Id -eq 1074 -and $_.Provider -eq 'User32'})
    if($requests.Count -ne 1 -or [string]$requests[0].Data.param1 -notmatch '(?i)(?:^|[\\/])shutdown\.exe(?:\s|$)' -or [string]$requests[0].Data.param5 -ine 'shutdown'){throw 'Exactly one native shutdown.exe shutdown request is required'}
    $requested=ConvertTo-VmShutdownUtc $requests[0].Utc
    if($requested -le $request -or $requested -ge $boot){throw 'Native shutdown request is not bound to the receipt'}
    $stops=@($window|Where-Object {$_.Id -eq 13 -and $_.Provider -eq 'Microsoft-Windows-Kernel-General'})
    $starts=@($window|Where-Object {$_.Id -eq 12 -and $_.Provider -eq 'Microsoft-Windows-Kernel-General'})
    $verdicts=@($window|Where-Object {$_.Id -eq 20 -and $_.Provider -eq 'Microsoft-Windows-Kernel-Boot'})
    if($stops.Count -ne 1 -or $starts.Count -ne 1 -or $verdicts.Count -ne 1){throw 'Exactly one kernel shutdown, startup and previous-shutdown verdict are required'}
    $stop=ConvertTo-VmShutdownUtc $stops[0].Data.StopTime
    $stopEvent=ConvertTo-VmShutdownUtc $stops[0].Utc
    $start=ConvertTo-VmShutdownUtc $starts[0].Data.StartTime
    $startEvent=ConvertTo-VmShutdownUtc $starts[0].Utc
    $verdictUtc=ConvertTo-VmShutdownUtc $verdicts[0].Utc
    if([Math]::Abs(($start-$boot).TotalSeconds) -gt 3 -or $startEvent -lt $start -or $startEvent -gt $eventlogUtc){throw 'Kernel startup does not match the current OS boot'}
    if(-not ($requested -lt $stop -and $stop -lt $start) -or [Math]::Abs(($stopEvent-$stop).TotalSeconds) -gt 3){throw 'Kernel shutdown does not follow the request and precede the new boot'}
    if($verdictUtc -lt $start -or $verdictUtc -gt $eventlogUtc -or [string]$verdicts[0].Data.LastShutdownGood -ine 'true' -or [string]$verdicts[0].Data.LastBootGood -ine 'true'){throw 'Current kernel verdict does not confirm a good prior shutdown and boot'}
    [pscustomobject]@{
        method='kernel-shutdown-chain-v1'
        requestRecordId=$requests[0].RecordId
        kernelStopRecordId=$stops[0].RecordId
        kernelStartRecordId=$starts[0].RecordId
        kernelVerdictRecordId=$verdicts[0].RecordId
        eventlogStartupRecordId=$eventlog[0].RecordId
        requestedUtc=$requested.ToString('o')
        stoppedUtc=$stop.ToString('o')
        bootUtc=$boot.ToString('o')
        # The native boot ID is diagnostic; no registry/counter semantics assumed.
        nativeLastBootId=$verdicts[0].Data.LastBootId
        eventlogShutdownRecords=@($window|Where-Object {$_.Id -eq 6006 -and $_.Provider -eq 'EventLog'}|ForEach-Object {$_.RecordId})
        kernelPowerShutdownRecords=@($window|Where-Object {$_.Id -eq 109 -and $_.Provider -eq 'Microsoft-Windows-Kernel-Power'}|ForEach-Object {$_.RecordId})
    }
}
