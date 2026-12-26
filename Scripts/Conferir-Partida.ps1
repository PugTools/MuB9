#requires -Version 5.1
# Conferência sem login, sem varrer a rede e sem copiar dados de jogadores.
[CmdletBinding()]
param([switch]$Registrar)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$raiz=Split-Path -Parent $PSScriptRoot
$server=Join-Path $raiz 'Server season 20.2-3'
function Obter-ProcessoMu([string]$dir,[string]$nome){
 $alvo=Join-Path $server "$dir\$nome.exe"
 $proc=@(Get-Process -Name $nome -ErrorAction SilentlyContinue | Where-Object {$_.Path -eq $alvo})
 if($proc.Count -ne 1){throw "Processo ausente ou duplicado em $dir"}
 return $proc[0]
}
function Ler-LogMu([string]$pasta,[datetime]$inicio){
 $dia=$inicio.Date
 $fim=[datetime]::Today
 while($dia -le $fim){
  $arq=Join-Path $server ($pasta+'\LOG\'+$dia.ToString('yyyy-MM-dd')+'.txt')
  if(Test-Path -LiteralPath $arq){
   $limite=if($dia -eq $inicio.Date){$inicio.ToString('HH:mm:ss')}else{'00:00:00'}
   foreach($linha in (Get-Content -LiteralPath $arq)){
    if($linha.Length -ge 8 -and $linha.Substring(0,8) -ge $limite -and $linha -match '^\d\d:\d\d:\d\d (?:\[OK\] Connected to DataServer|\[Language\]|\[ServerInfo\] Command loaded|MU B9 - Consulta|\[ServerManager\]\[\d+\] ServerInfo |\[gObjSetPosMonster\]|.*?\[ RAKLION \].*BossEgg)'){$linha}
   }
  }
  $dia=$dia.AddDays(1)
 }
}
$join=Obter-ProcessoMu 'JoinServer' 'JoinServer'
$ds=Obter-ProcessoMu 'DataServer' 'DataServer'
$conexoes=@(Get-NetTCPConnection -State Established -ErrorAction Stop | Where-Object {$_.LocalAddress -eq '127.0.0.1' -and $_.RemoteAddress -eq '127.0.0.1'})
function Testar-ConexaoMu([int]$origem,[int]$destino){
 $a=@($conexoes | Where-Object OwningProcess -eq $origem)
 $b=@($conexoes | Where-Object OwningProcess -eq $destino)
 foreach($ini in $a){
  foreach($fim in $b){if($ini.RemotePort -eq $fim.LocalPort -and $ini.LocalPort -eq $fim.RemotePort){return $true}}
 }
 return $false
}
$ajustes=@('1/58','1/95','1/160','1/161','7/132','7/175','7/197','7/228','33/14','56/137','100/195','132/233','1/64','1/156','2/282','4/558','4/562','31/90','37/31','38/20','38/38','125/138','128/241','129/142','131/26','26/13','56/138','36/18','124/83','1/253','7/283','29/19','37/58','138/49','131/5','143/216','24/10','56/139','126/121','128/93','131/11','131/261','132/333','137/263','143/344','125/121','128/236','132/334','136/135','143/297','26/18','29/11','131/46','135/80')
# Os spots unitários entram antes da lista MONSTER. Reassociar erros futuros
# à ordem histórica para não comparar monstros diferentes pelo mesmo número.
function Get-OrdemOrigem([int]$mapa,[int]$ordem,[int]$classe){
 $dir=Join-Path $server 'Data\Monster\MonsterSetBase'
 $valores=@(foreach($f in Get-ChildItem -LiteralPath $dir -Filter ('{0:000} -*.xml' -f $mapa) -File){
    $doc=[xml]::new();$doc.XmlResolver=$null;$doc.Load($f.FullName)
    $agora=0;$antes=0
    foreach($no in $doc.SelectNodes('/MonsterSetBase/*/node()')){
        if($no.NodeType -eq 'Comment' -and $no.Value -match '^ B9 spot unitario \d+ $'){$antes++;continue}
        if($no.Name -ne 'Config'){continue}
        $q=[Math]::Max(1,[int]$no.GetAttribute('Quantity'))
        $marca=$no.NextSibling
        $novo=$marca -and $marca.NodeType -eq 'Comment' -and $marca.Value -match '^ B9 origem (\d+) em '
        if($ordem -ge $agora -and $ordem -lt $agora+$q){
            if([int]$no.Class -eq $classe){
                if($novo){[int]$Matches[1]}else{$antes+$ordem-$agora}
            }
            break
        }
        if(!$novo){$antes+=$q}
        $agora+=$q
    }
 })
 $unicos=@($valores|Sort-Object -Unique)
 if($unicos.Count -eq 1){return $unicos[0]}
 return $null
}
$resumo=foreach($mundo in 'GameServer','GameServerCS'){
 $pr=Obter-ProcessoMu $mundo 'GameServer'
 $ini=$pr.StartTime
 $arq=Join-Path $server "$mundo\DATA\GameServerInfo - Common.dat"
 $porta=@([IO.File]::ReadAllLines($arq)|Where-Object {$_ -match '^ServerPort\s*=\s*(\d+)\s*$'})
 if($porta.Count -ne 1){throw "Conferir porta de $mundo"}
 $port=[int]$porta[0].Split('=')[1]
 $log=@(Ler-LogMu $mundo $ini)
 $js=@(Ler-LogMu 'JoinServer' $ini)
 $erros=@(foreach($linha in $log){
    if($linha -match 'Location Error number:(\d+).*?MonsterClass:(\d+) - Map:(\d+) '){
      $id=[int]$Matches[3];$atual=[int]$Matches[1];$classe=[int]$Matches[2]
      $origem=Get-OrdemOrigem $id $atual $classe
      [pscustomobject]@{mapa=$id;ordem=$origem;ordemAtual=$atual;classe=$classe;reincidente=("$id/$origem" -in $ajustes)}
    }
 })
 $consultas=@(foreach($linha in $log){if($linha -match 'MU B9 - Consulta recebido (/[a-z]+)$'){$Matches[1]}})
 $falhas=@(foreach($linha in $log){if($linha -match 'MU B9 - Consulta falha (/[a-z]+)$'){$Matches[1]}})
 $mudou=@(foreach($c in @('Data\Lang\English.xml','Data\Scripts\LuaScript\B9Consultas.lua','Data\Scripts\LuaScript\Welcome.lua','Data\Scripts\LuaScript\ScriptMain.lua')+@((Import-Csv -LiteralPath "$raiz\Hard\Eventos\implantado.csv" -Encoding UTF8 -Delimiter ';').caminho)){
   if([IO.File]::GetLastWriteTime((Join-Path $server $c)) -gt $ini){$c}
 })
 $sinais=[ordered]@{
    joinRegistrado=[bool]($js -match "ServerInfo .+ \($port\) ")
    joinConectado=Testar-ConexaoMu $pr.Id $join.Id
    dadosRegistrado=[bool]($log -match 'Connected to DataServer successfully')
    dadosConectado=Testar-ConexaoMu $pr.Id $ds.Id
    idioma=[bool]($log -match 'Load English.xml language definition')
    comandos=[bool]($log -match 'Command loaded successfully')
    lua=[bool]($log -match 'MU B9 - Consultas de leitura registradas')
    arquivosAnteriores=($mudou.Count -eq 0)
 }
 [pscustomobject]@{mundo=$mundo;porta=$port;inicio=$ini.ToString('s');sinais=$sinais;pronto=($sinais.Values -notcontains $false);falhasDePosicao=$erros;reincidencias=@($erros|Where-Object reincidente).Count;ajusteRaklion=[bool]($log -match 'unsyncronised eggs auto fix');consultasRecebidas=@($consultas|Sort-Object -Unique);consultasComFalha=@($falhas|Sort-Object -Unique)}
}
$report=[ordered]@{conferencia=(Get-Date -Format s);mundos=$resumo}
if($Registrar){
 $dir=Join-Path $raiz 'docs\evidencias'
 [void][IO.Directory]::CreateDirectory($dir)
 $file=Join-Path $dir ('partida-'+(Get-Date -Format yyyyMMdd-HHmmssfff)+'.json')
 if(Test-Path -LiteralPath $file){throw 'Evidencia existente'}
 [IO.File]::WriteAllText($file,($report|ConvertTo-Json -Depth 7))
 $file
}
foreach($item in $resumo){
 "$($item.mundo) TCP $($item.porta) pronto=$($item.pronto) falhas de posicao=$($item.falhasDePosicao.Count) reincidencias=$($item.reincidencias) consultas vistas=$($item.consultasRecebidas.Count) erros Lua registrados=$($item.consultasComFalha.Count)"
 if(!$item.pronto){$item.sinais|Out-String}
}
if(@($resumo|Where-Object {!$_.pronto -or $_.falhasDePosicao.Count -or $_.consultasComFalha.Count}).Count){throw 'Revise as conexoes, os pontos corrigidos ou o modulo Lua.'}
