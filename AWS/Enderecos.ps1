#requires -Version 5.1
$ErrorActionPreference='Stop'
function Set-B9Endereco {
    param([Parameter(Mandatory)][string]$Pasta,[Parameter(Mandatory)][string]$Ipv4)
    if($Ipv4 -notmatch '^\d+\.\d+\.\d+\.\d+$' -or [ipaddress]::Parse($Ipv4).ToString() -ne $Ipv4 -or $Ipv4 -match '^(0|127|10|192\.168|169\.254|172\.(1[6-9]|2\d|3[01])|100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7]))\.'){throw 'IPv4 publico invalido'}
    $base=(Get-Item -LiteralPath $Pasta -Force).FullName
    if(!(Test-Path -LiteralPath (Join-Path $base 'B9-DESTINO-AWS.txt') -PathType Leaf)){throw 'Use somente o pacote de destino AWS'}
    $root=Join-Path $base 'Server season 20.2-3'
    $enc=[Text.Encoding]::GetEncoding(28591)
    $out=@{}
    $rules=@(
        @('ConnectServer\ServerList.dat','(?m)^[ \t]*19\s+0\s+"GameServerCS"\s+"(?<ip>[\d.]+)"\s+55919\s+"HIDE"'),
        @('ConnectServer\ServerList.dat','(?m)^[ \t]*20\s+0\s+"GameServer"\s+"(?<ip>[\d.]+)"\s+55901\s+"SHOW"'),
        @('Data\MapServerInfo.dat','(?m)^[ \t]*19\s+0\s+0\s+S(?<ip>[\d.]+)\s+55919\b'),
        @('Data\MapServerInfo.dat','(?m)^[ \t]*20\s+0\s+1\s+S(?<ip>[\d.]+)\s+55901\b'),
        @('EXDataServer\EXDataServer.ini','(?m)^[ \t]*ChatServerAddress\s*=\s*(?<ip>[\d.]+)\s*$')
    )
    foreach($rule in $rules){
        $f=Join-Path $root $rule[0]
        if(!$out.ContainsKey($f)){$out[$f]=[IO.File]::ReadAllText($f,$enc)}
        $m=[regex]::Matches($out[$f],$rule[1])
        if($m.Count -ne 1){throw "Entrada nao encontrada ou repetida em $f"}
        $ip=$m[0].Groups['ip']
        if($ip.Value -notin @('192.168.0.6',$Ipv4)){throw 'Endereco de origem inesperado'}
        $out[$f]=$out[$f].Remove($ip.Index,$ip.Length).Insert($ip.Index,$Ipv4)
    }
    # Perfil validado em 27/12 na AWS. Limitar ao pacote do mundo normal do B9.
    # Manter o controle do ConnectServer e do CS e os dois limites do GameServer.
    if($Ipv4 -eq '3.136.153.127'){
        $cfg=Join-Path $root 'GameServer\DATA\GameServerInfo - Common.dat'
        $raw=$enc.GetString([IO.File]::ReadAllBytes($cfg))
        foreach($key in 'ServerCode = 20','ServerPort = 55901','MaxPacketPerSecond = 2500','MaxIpConnection = 20'){
            if([regex]::Matches($raw,'(?m)^'+[regex]::Escape($key)+'[ \t]*\r?$').Count -ne 1){throw "Revise a configuracao de $key"}
        }
        $entry=[regex]::Matches($raw,'(?m)^UseControlIP = ([01])[ \t]*\r?$')
        if($entry.Count -ne 1){throw 'Verificar UseControlIP do mundo normal'}
        $index=$entry[0].Groups[1].Index
        $out[$cfg]=$raw.Remove($index,1).Insert($index,'0')
    }
    foreach($file in $out.Keys){[IO.File]::WriteAllText($file,$out[$file],$enc)}
}
