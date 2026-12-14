[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Executable,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedServiceSha256,
    [Parameter(Mandatory=$true)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedCoreSha256
)
$ErrorActionPreference='Stop'
$Executable=(Resolve-Path -LiteralPath $Executable).Path
if((Get-FileHash $Executable -Algorithm SHA256).Hash -ine $ExpectedServiceSha256 -or
   (Get-FileHash (Join-Path (Split-Path $Executable) 'LibreNMS.WindowsAgent.Core.dll') -Algorithm SHA256).Hash -ine $ExpectedCoreSha256){throw 'Command-line runtime differs from the pinned package'}
if(Test-Path -LiteralPath $OutputDirectory){throw 'Use a new output directory'}
New-Item -ItemType Directory -Path $OutputDirectory|Out-Null
$OutputDirectory=(Resolve-Path -LiteralPath $OutputDirectory).Path
$configPath=Join-Path $OutputDirectory 'cli.json'
$invalidPath=Join-Path $OutputDirectory 'invalid.json'
$bundle=Join-Path $OutputDirectory 'support.zip'
$reservation=New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback,0)
$reservation.Start();$port=$reservation.LocalEndpoint.Port;$reservation.Stop()
[ordered]@{listener=@{address='127.0.0.1';port=$port;allowedClients=@('127.0.0.1')};collectors=@{enabled=@('agent')};logging=@{path=(Join-Path $OutputDirectory 'agent.log')}}|ConvertTo-Json -Depth 4|Set-Content $configPath -Encoding UTF8
[IO.File]::WriteAllText($invalidPath,'{ intentionally invalid acceptance JSON')
$results=New-Object Collections.Generic.List[object]
function Invoke-AgentCli {
    param([string]$Name,[string[]]$Options,[int]$ExpectedExit,[string]$ExpectedText,[switch]$Listener)
    $info=New-Object Diagnostics.ProcessStartInfo
    $info.FileName=$Executable;$info.UseShellExecute=$false;$info.CreateNoWindow=$true
    $info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true;$info.RedirectStandardInput=$true
    # Test paths/options contain no quote characters; quote every Windows argv element.
    if(@($Options|Where-Object {$_ -match '"'}).Count){throw 'Unexpected quote in test argument'}
    $info.Arguments=(@($Options|ForEach-Object {'"'+$_+'"'}) -join ' ')
    $process=New-Object Diagnostics.Process;$process.StartInfo=$info
    $started=[DateTime]::UtcNow;$childStarted=$false
    try{
        if(-not $process.Start()){throw 'Child process did not start'}
        $childStarted=$true
        $process.StandardInput.Close()
        $stdout=$process.StandardOutput.ReadToEndAsync();$stderr=$process.StandardError.ReadToEndAsync()
        if($Listener){
            $deadline=[DateTime]::UtcNow.AddSeconds(30);$payload=''
            do{
                if($process.HasExited){throw 'Console mode exited before serving a response'}
                $client=New-Object Net.Sockets.TcpClient
                try{
                    if($client.ConnectAsync('127.0.0.1',$port).Wait(300)){
                        $client.ReceiveTimeout=3000
                        $reader=New-Object IO.StreamReader($client.GetStream());$payload=$reader.ReadToEnd()
                        if($payload -match '<<<windows_agent>>>'){break}
                    }
                }catch{}finally{$client.Close()}
                Start-Sleep -Milliseconds 200
            }while([DateTime]::UtcNow -lt $deadline)
            if($payload -notmatch '<<<windows_agent>>>'){throw 'Console mode did not serve metadata'}
            $owners=@(Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction Stop|Where-Object {$_.LocalAddress -eq '127.0.0.1' -and $_.OwningProcess -eq $process.Id})
            if($owners.Count -ne 1){throw 'Response listener does not belong to the test child'}
            $process.Kill();if(-not $process.WaitForExit(10000)){throw 'Test console child did not exit'}
        }elseif(-not $process.WaitForExit(30000)){throw 'Command-line child exceeded its deadline'}
        $out=$stdout.GetAwaiter().GetResult();$err=$stderr.GetAwaiter().GetResult()
        [IO.File]::WriteAllText((Join-Path $OutputDirectory ($Name+'.stdout')),$out)
        [IO.File]::WriteAllText((Join-Path $OutputDirectory ($Name+'.stderr')),$err)
        if(-not $Listener -and $process.ExitCode -ne $ExpectedExit){throw ('Unexpected exit for '+$Name+': '+$process.ExitCode)}
        if($Listener -and $out -notmatch ('127\.0\.0\.1:'+ $port+'\. Press Ctrl\+C')){throw 'Console stdout did not identify the requested listener'}
        if($Name -eq 'invalid' -and (($out+$err) -notmatch 'JavaScriptObjectDeserializer|Invalid object passed in' -or ($out+$err) -match 'Unknown argument|Configuration OK')){throw 'Invalid-config case did not reach the JSON serializer'}
        if(($out+"`n"+$err) -notmatch $ExpectedText){throw ('Missing expected response for '+$Name)}
        $results.Add([pscustomobject]@{name=$Name;exitCode=$process.ExitCode;elapsedMs=([DateTime]::UtcNow-$started).TotalMilliseconds;listenerResponse=[bool]$Listener})
        'PASS command line '+$Name
    }finally{
        if($childStarted -and -not $process.HasExited){$process.Kill();$process.WaitForExit(10000)|Out-Null}
        $process.Dispose()
    }
}
Invoke-AgentCli help @('--help') 0 'Use a specific agent.json'
Invoke-AgentCli unknown @('--unknown-acceptance-option') 1 'Unknown argument'
Invoke-AgentCli validate @('--config',$configPath,'--validate-config') 0 'Configuration OK'
Invoke-AgentCli invalid @('--config',$invalidPath,'--validate-config') 1 'System.ArgumentException'
Invoke-AgentCli once @('--config',$configPath,'--once') 0 '<<<windows_agent>>>'
Invoke-AgentCli bundle @('--config',$configPath,'--support-bundle',$bundle) 0 'Support bundle written'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip=[IO.Compression.ZipFile]::OpenRead($bundle)
try{foreach($name in @('summary.txt','agent.json','sample-output.txt')){if(-not @($zip.Entries|Where-Object FullName -eq $name).Count){throw 'Support bundle entry missing'}}}finally{$zip.Dispose()}
Invoke-AgentCli credential-refusal @('--config',$configPath,'--store-horizon-credential') 1 'requires an interactive console'
Invoke-AgentCli console @('--config',$configPath,'--console') 0 'Press Ctrl\+C' -Listener
$interactiveDefault='NOT RUN: requires an interactive Windows session'
if([Environment]::UserInteractive){
    Invoke-AgentCli interactive-default @('--config',$configPath) 0 'Press Ctrl\+C' -Listener
    $interactiveDefault='PASS: interactive session with no action flag serves foreground listener'
}
[ordered]@{result='PASS command-line modes';serviceSha256=$ExpectedServiceSha256;coreSha256=$ExpectedCoreSha256;scriptSha256=(Get-FileHash $PSCommandPath -Algorithm SHA256).Hash;interactiveDefault=$interactiveDefault;cases=@($results.ToArray())}|ConvertTo-Json -Depth 5|Set-Content (Join-Path $OutputDirectory 'result.json')
