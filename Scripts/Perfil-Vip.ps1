#requires -Version 5.1
# Prévia sem gravação. Aplicação só com os mundos parados e sem contas na faixa trocada.
[CmdletBinding()]
param([switch]$Aplicar,[switch]$SemBackup,[switch]$AdiarTestes,[switch]$ValidarPrevia)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$server=Join-Path $root 'Server season 20.2-3'
$hard=Join-Path $root 'Hard'
$rel='Hard\Vip\perfil.json'
$file=Join-Path $root $rel
$cfg=[IO.File]::ReadAllText("$hard\regras.json")|ConvertFrom-Json
$last=if(Test-Path -LiteralPath $file){[IO.File]::ReadAllText($file)|ConvertFrom-Json}
if($last -and !($last.PSObject.Properties.Name -contains 'faixas')){$last=$null}
# A faixa AL1 fica reservada, com os limites Free e sem concessão.
$nomes=@('Free','Reservada','Ouro','Diamante')
if($nomes.Count -ne 4 -or $cfg.pagamentos -or $cfg.diasVip -ne 30){throw 'Rever politica comercial'}
$faixas=foreach($n in $nomes){
 $fontePlano=if($n -eq 'Reservada'){'Free'}else{$n}
 $x=@($cfg.vip |Where-Object nome -eq $fontePlano)
 if($x.Count -ne 1 -or $x[0].xp -notin 10,20,40,80,320 -or $x[0].farm -notin 4,8,12,16,24 -or $x[0].baus -notin 1,2,4,6,10){throw "Valor fora da politica $n"}
 $planoCopia=$x[0].PSObject.Copy()
 $planoCopia.nome=$n
 $planoCopia
}
$latin=[Text.Encoding]::GetEncoding(28591)
$utf=[Text.UTF8Encoding]::new($false,$true)
$sha=[Security.Cryptography.SHA256]::Create()
function Hash-VipBytes([byte[]]$bytes){[BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','')}
$plan=[Collections.Generic.List[object]]::new()
function Propor-Vip([string]$caminho,[byte[]]$conteudo){
 $dest=Join-Path $root $caminho
 $h=if([IO.File]::Exists($dest)){(Get-FileHash -LiteralPath $dest).Hash}else{''}
 $depois=Hash-VipBytes $conteudo
 if($h -ne $depois){$plan.Add([pscustomobject]@{rel=$caminho;arquivo=$dest;antes=$h;depois=$depois;novo=$conteudo})}
}
function Mudar-Vip([string]$s,[string]$k,[int]$antes,[int]$novo){
 $rx=[regex]::new('(?m)^'+[regex]::Escape($k)+'[ \t]*=[ \t]*(?<n>\d+)[ \t]*(?:;[^\r\n]*)?\r?$')
 $hits=$rx.Matches($s)
 if($hits.Count -ne 1){throw "Campo ausente ou repetido $k"}
 $n=$hits[0].Groups['n']
 if([int]$n.Value -ne $antes){throw "Alteracao externa em $k"}
 return $s.Remove($n.Index,$n.Length).Insert($n.Index,[string]$novo)
}
$registros=@()
$rotulos=@()
foreach($i in 0..3){
 $pl=$faixas[$i]
 $rotulos+='    ['+$i+'] = {"'+$pl.nome+'",'+$pl.baus+','+$pl.farm+'},'
 $zen=[int][math]::Round(50*$pl.zen)
 $gp=[int]($pl.gp/$cfg.vip[0].gp)
 if($zen -lt 50 -or $zen -gt 75 -or $gp -lt 1 -or $gp -gt 6 -or $pl.chaos -notin 0,2,4,6,10){throw 'Benefícios fora dos limites'}
 $registros+=[ordered]@{al=$i;nome=$pl.nome;xp=$pl.xp;baus=$pl.baus;farm=$pl.farm;zenIndice=$zen;gpIntervaloValor=$gp;chaos=$pl.chaos}
}
$lua=[IO.File]::ReadAllText("$hard\Vip\Consultas.base.lua")
$arquivoRodadas="$hard\Eventos\desafios.json"
$rodadas=[IO.File]::ReadAllText($arquivoRodadas)|ConvertFrom-Json
if($rodadas.versao -ne 1 -or $rodadas.fuso -ne 'America/Sao_Paulo' -or $rodadas.ativo -isnot [bool] -or
 $rodadas.minuto -isnot [int] -or $rodadas.duracaoMin -isnot [int] -or $rodadas.minuto -lt 0 -or $rodadas.duracaoMin -lt 1 -or
 ($rodadas.minuto+$rodadas.duracaoMin) -gt 60 -or ($rodadas.ordem -join ',') -cne 'quiz,calculo,palavra'){throw 'Agenda de desafios invalida'}
function Get-CodigoMundoB9([string]$nomeMundo){
 $dadosMundo=[IO.File]::ReadAllText("$server\$nomeMundo\DATA\GameServerInfo - Common.dat")
 $codigos=[regex]::Matches($dadosMundo,'(?m)^[ \t]*ServerCode[ \t]*=[ \t]*(\d+)[ \t]*\r?$')
 if($codigos.Count -ne 1){throw 'Codigo de mundo ausente ou repetido'}
 return [int]$codigos[0].Groups[1].Value
}
$codigoNormal=Get-CodigoMundoB9 'GameServer'
if($codigoNormal -eq (Get-CodigoMundoB9 'GameServerCS')){throw 'Codigos de mundo duplicados'}
$modulo=[IO.File]::ReadAllText("$hard\Eventos\Desafios.lua")
$modulo=$modulo.Replace('@DIGEST@',(Get-FileHash -LiteralPath $arquivoRodadas).Hash).Replace('@GS@',[string]$codigoNormal).Replace('@MINUTO@',[string]$rodadas.minuto).Replace('@DURACAO@',[string]$rodadas.duracaoMin).Replace('@ATIVO@',$rodadas.ativo.ToString().ToLowerInvariant())
if(!$lua.Contains('-- @MODULO_DESAFIOS@') -or $modulo -match '@[A-Z]+@'){throw 'Modelo de desafios incompleto'}
if($cfg.servicos.pkNivel -isnot [int] -or $cfg.servicos.pkNivel -lt 1 -or ($cfg.servicos.pkNivel*3L) -gt 2147483647){throw 'Taxa de PK invalida'}
$acoes=[IO.File]::ReadAllText("$hard\Vip\Acoes.lua").Replace('@PRECO_PK@',[string]$cfg.servicos.pkNivel)
if(!$lua.Contains('-- @MODULO_ACOES@')){throw 'Revisar modulo de acoes'}
$lua=$lua.Replace('-- @MODULO_ACOES@',$acoes)
$lua=$lua.Replace('-- @MODULO_DESAFIOS@',$modulo)
$metas=[IO.File]::ReadAllText("$hard\Eventos\metas.json")|ConvertFrom-Json
$arena=@($metas.metas|Where-Object id -eq 'arena')
if($arena.Count -ne 1 -or $arena[0].evento -ne 'abate' -or $arena[0].mapa -isnot [int] -or $arena[0].mapa -ne 6 -or $arena[0].alvo -isnot [int] -or $arena[0].alvo -lt 1){throw 'Rever a meta de abates da Arena'}
$lua=$lua.Replace('local mapaArena, metaArena = nil, nil',("local mapaArena, metaArena = $($arena[0].mapa), $($arena[0].alvo)"))
$modeloReset='local meta, pontosPorReset, custos = nil, nil, {}'
if(!$lua.Contains($modeloReset) -or $cfg.reset.nivel -ne 1700 -or $cfg.reset.faixas.Count -ne 16 -or $cfg.reset.pontos -isnot [int] -or $cfg.reset.pontos -lt 1 -or $cfg.reset.pontos -gt 2147483647){throw 'Revisar a política de reset Hard'}
$baseReset=@("local meta = $($cfg.reset.nivel)","local pontosPorReset = $($cfg.reset.pontos)",'local custos = {')
$proxima=1
foreach($f in $cfg.reset.faixas){
 $fim=if($null -eq $f.ate){2147483647}else{$f.ate}
 if($fim -isnot [int] -or $f.de -isnot [int] -or $f.zen -isnot [int] -or $f.de -ne $proxima -or $fim -lt $f.de -or $f.zen -lt 1 -or $f.zen -gt 2147483647){throw 'Faixa de preço inválida'}
 $baseReset+="    {$($f.de), $fim, $($f.zen)},"
 $proxima=1L+$fim
}
if($proxima -ne 2147483648L){throw 'Última faixa de reset incompleta'}
$lua=$lua.Replace($modeloReset,(($baseReset+'}') -join [char]10))
$lua=$lua.Replace('local faixas = {}',('local faixas = {'+[char]10+($rotulos -join [char]10)+[char]10+'}'))
# Usa apenas destinos públicos e grupos já publicados no Atlas da mesma Season.
# Restringir o texto antes de produzir literais Lua e avisos do cliente.
function ConvertTo-ChatLabel([string]$nome){
 $v=$nome.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}',''
 return ($v -replace '[^a-zA-Z0-9 ._-]','').Trim()
}
function New-ChatTrainingTable {
 $atlas=[IO.File]::ReadAllText("$hard\Economia\atlas.json")|ConvertFrom-Json
 $bichos=@{}
 foreach($mob in $atlas.monstros){$bichos[[int]$mob.id]=[int]$mob.nivel}
 $bloco=[Collections.Generic.List[string]]::new()
 $bloco.Add('local treinos = {')
 foreach($mapa in $atlas.mapas){
  if(!$mapa.spots -or !$mapa.destinos){continue}
  $destino=$mapa.destinos|Where-Object {$_.al -eq 0 -and !$_.nivelMax -and !$_.resetMin -and !$_.resetMax -and $_.nome -cmatch '^[A-Za-z0-9 ._-]{1,36}$'}|Sort-Object nivel,zen,id|Select-Object -First 1
  if(!$destino -or [int]$destino.zen -lt 0 -or [int]$destino.nivel -lt 0){continue}
  $grupos=[Collections.Generic.List[string]]::new()
  foreach($spot in $mapa.spots){
   $x=[int]$spot.x;$y=[int]$spot.y;$mobId=[int]$spot.id
   if(!$bichos.ContainsKey($mobId) -or $x -lt 0 -or $x -gt 255 -or $y -lt 0 -or $y -gt 255){continue}
   $nome=ConvertTo-ChatLabel ([string]$spot.nome)
   if(!$nome){continue}
   $nome=$nome.Substring(0,[math]::Min(32,$nome.Length))
   $grupos.Add(('        {{"{0}",{1},{2},{3}}},' -f $nome,$bichos[$mobId],$x,$y))
  }
  if(!$grupos.Count){continue}
  $bloco.Add(('    {{"{0}",{1},{2},{{' -f $destino.nome,[int]$destino.nivel,[int]$destino.zen))
  $bloco.AddRange($grupos)
  $bloco.Add('    }},')
 }
 $bloco.Add('}')
 if($bloco.Count -le 2){throw 'Atlas sem destinos publicos de treino'}
 return ($bloco -join [Environment]::NewLine)
}
$lua=$lua.Replace('local treinos = {}',(New-ChatTrainingTable))
# Os avisos seguem os horários dos arquivos efetivos. Nenhum bônus do laboratório é acionado.
function Add-B9ChatCalendar([string]$textoLua){
 $pasta=Join-Path $hard 'Eventos'
 $fontes=[IO.File]::ReadAllText("$pasta\fontes.json")|ConvertFrom-Json
 foreach($fonte in $fontes.PSObject.Properties){
  if($fonte.Name -notmatch '^(Data/Event/|GameServer(CS)?/DATA/)' -or $fonte.Name.Contains('..')){throw 'Fonte de evento fora do projeto'}
  if((Get-FileHash -LiteralPath (Join-Path $server $fonte.Name)).Hash -ne $fonte.Value){throw 'Sincronize a agenda nativa antes de gerar o chat.'}
 }
 $agenda=[IO.File]::ReadAllText("$pasta\agenda.json")|ConvertFrom-Json
 if($agenda.fuso -ne 'America/Sao_Paulo'){throw 'Fuso da agenda divergente'}
 $avisar=@(([IO.File]::ReadAllText("$pasta\calendario.json")|ConvertFrom-Json).avisos|Sort-Object -Unique)
 $grade=[ordered]@{bc='BloodCastle';ds='DevilSquare';cc='ChaosCastle';it='IllusionTemple';red='Invasion-1';golden='Invasion-2';wizard='Invasion-3';medusa='Invasion-8';moss='MossMerchant';luta='BossBattle';crywolf='Crywolf';arca='ArcaBattle'}
 $dias=@('Dom','Seg','Ter','Qua','Qui','Sex','Sab')
 $horas=[Collections.Generic.List[string]]::new()
 $avisos=@{}
 foreach($tag in $grade.Keys){
  $id=$grade[$tag]
  $eventos=@($agenda.eventos|Where-Object id -eq $id)
  if(!$eventos.Count -and $tag -in 'moss','luta','crywolf','arca'){continue}
  if($eventos.Count -ne 1){throw "Horários ausentes ou duplicados para $id"}
  $evt=$eventos[0]
  $nome=ConvertTo-ChatLabel ($evt.nome -replace '^Invas.+? · ','')
  if(!$nome -or $nome.Length -gt 32){throw 'Nome de evento inválido'}
  $agendado=@()
  if($tag -in 'bc','ds','cc','it'){
   $dat=[IO.File]::ReadAllText((Join-Path $server $evt.fonte))
   if($dat -notmatch '(?m)^\s*(\d+)[ \t]+(\d+)[ \t]+\d+[ \t]+\d+[ \t]*\r?$'){throw 'Configuração de avisos nativos ausente'}
   $agendado=@([int]$Matches[1],[int]$Matches[2])
  }elseif($tag -eq 'luta'){
   $xmlEvento=[xml]::new()
   $xmlEvento.XmlResolver=$null
   $xmlEvento.Load((Join-Path $server $evt.fonte))
   $agendado=@([int]$xmlEvento.DocumentElement.GetAttribute('WarningTime'),[int]$xmlEvento.DocumentElement.GetAttribute('NotifyTime'))
  }
  foreach($instante in $evt.horarios){
   $h=ConvertTo-ChatLabel ($instante -replace ':','_')
   if($h -notmatch '^(?:(Dom|Seg|Ter|Qua|Qui|Sex|Sab) )?([01]\d|2[0-3])_([0-5]\d)$'){throw "Rever calendário $id"}
   $semana=[string]$Matches[1]
   $min=[int]$Matches[2]*60+[int]$Matches[3]
   $alvos=if($semana){[Array]::IndexOf($dias,$semana)}else{0..6}
   if($semana -and $tag -notin 'crywolf','arca'){throw "Dia da semana inesperado em $id"}
   foreach($diasemana in $alvos){
    foreach($aviso in $avisar){
     if($aviso -isnot [int] -or $aviso -lt 1 -or $aviso -gt 60){throw 'Antecedência de aviso inválida'}
     if($aviso -in $agendado){continue}
     $k=([int]$diasemana*1440+$min-$aviso+10080)%10080
     if(!$avisos.ContainsKey($k)){$avisos[$k]=@()}
     $avisos[$k]+="$nome em $aviso min"
    }
   }
  }
  if($tag -notin 'moss','luta','crywolf','arca'){
   $horas.Add(('    {0} = "{1}|{2}",' -f $tag,$nome,($evt.horarios -join ' ')))
  }
 }
 $linhas=foreach($k in ($avisos.Keys|Sort-Object)){
  $resumo=($avisos[$k]|Select-Object -Unique) -join ' / '
  if($resumo.Length -gt 80){$resumo='Mais de um evento em breve. Confira a agenda no Portal MU.'}
  '    ['+$k+'] = "Agenda: '+$resumo+'",'
 }
 $nl=[Environment]::NewLine
 $textoLua=$textoLua.Replace('local horarios = {}',('local horarios = {'+$nl+($horas -join $nl)+$nl+'}'))
 return $textoLua.Replace('local avisosAgenda = {}',('local avisosAgenda = {'+$nl+($linhas -join $nl)+$nl+'}'))
}
$lua=Add-B9ChatCalendar $lua
if($cfg.servicos.atributoBase -isnot [int] -or $cfg.servicos.atributoPonto -isnot [int] -or $cfg.servicos.atributoBase -lt 1 -or $cfg.servicos.atributoPonto -lt 0 -or (65000L*$cfg.servicos.atributoPonto+$cfg.servicos.atributoBase) -gt 2147483647){throw 'Taxa de distribuicao invalida'}
$baseMix=@(60,60,50,50,40,40)
$lua=$lua.Replace('local custoBase, custoPonto = nil, nil',("local custoBase, custoPonto = $($cfg.servicos.atributoBase), $($cfg.servicos.atributoPonto)"))
$lua=$lua.Replace('local valoresGP = {}',('local valoresGP = {[0]='+($registros.gpIntervaloValor -join ',')+'}'))
foreach($i in 0..3){
 $v=$registros[$i]
 $campos=@($v.xp,$v.xp,5,5,40,$v.zenIndice)+@($baseMix|ForEach-Object {$_+$v.chaos})
 $lua=[regex]::Replace($lua,'(?m)^    \['+$i+'\] = \{[\d,]+\},',('    ['+$i+'] = {'+($campos -join ',')+'},'))
}
$origLua="$server\Data\Scripts\LuaScript\B9Consultas.lua"
if((Get-FileHash -LiteralPath $origLua).Hash -ne (Get-FileHash -LiteralPath "$hard\Nucleo\Consultas\B9Consultas.lua").Hash){throw 'Copias Lua diferentes'}
$baseHash=if($last){$last.lua}else{'A20E60324B8501D02D9E6A08114705B106E294A918AEC6CA7069CA3C258F85EB'}
if((Get-FileHash -LiteralPath $origLua).Hash -ne $baseHash){throw 'Consultas foram alteradas, preserve as novas consultas no modelo de VIP'}
$hashes=[ordered]@{}
foreach($mundo in 'GameServer','GameServerCS'){
 foreach($tipo in 'Common','Command','Custom','ChaosMix'){
  $path="$mundo\DATA\GameServerInfo - $tipo.dat"
  $texto=$latin.GetString([IO.File]::ReadAllBytes("$server\$path"))
  $anteriorHard=($last -and ($last.PSObject.Properties.Name -contains 'edicaoHard') -and $last.edicaoHard -eq 1)
  if($tipo -eq 'Command'){
   # Evita a limpeza gratuita pelo emulador quando o manipulador Lua nao estiver disponivel.
   $usavaLua=($last -and ($last.PSObject.Properties.Name -contains 'limpezaLua') -and $last.limpezaLua -eq 1)
   $texto=Mudar-Vip $texto 'CommandPKClearSwitch' ([int](!$usavaLua)) 0
   foreach($prefix in 'Reset','MasterReset','EnhanceReset'){
    $texto=Mudar-Vip $texto ("Command"+$prefix+"Switch") ([int](!$anteriorHard)) 0
   }
  }
  foreach($i in 0..3){
   $antes=if($last){$last.valores[$i]}else{[pscustomobject]@{xp=10;baus=1;farm=$(if($i){1}else{4})}}
   $pl=$faixas[$i]
   if($tipo -eq 'Common'){
    $master=if(!$last -and $i){20}else{$antes.xp}
    $texto=Mudar-Vip $texto "AddExperienceRate_AL$i" $antes.xp $pl.xp
    $texto=Mudar-Vip $texto "AddMasterExperienceRate_AL$i" $master $pl.xp
    $oldZen=if($anteriorHard){$antes.zenIndice}else{50}
    $oldGp=if($anteriorHard){$antes.gpIntervaloValor}else{1}
    $texto=Mudar-Vip $texto "MoneyAmountDropRate_AL$i" $oldZen $registros[$i].zenIndice
    $texto=Mudar-Vip $texto "CashShopGoblinPointValue_AL$i" $oldGp $registros[$i].gpIntervaloValor
   }elseif($tipo -eq 'ChaosMix'){
    $oldMix=if($anteriorHard){$antes.chaos}else{0}
    foreach($n in 1..6){$texto=Mudar-Vip $texto ("PlusItemLevelMixRate"+$n+"_AL$i") ($baseMix[$n-1]+$oldMix) ($baseMix[$n-1]+$pl.chaos)}
   }elseif($tipo -eq 'Command'){
    foreach($campo in 'ResetAutoEnable','ResetEnable','MasterResetEnable','EnhanceResetEnable'){
     $texto=Mudar-Vip $texto ("Command"+$campo+"_AL$i") ([int](!$anteriorHard)) 0
    }
    $texto=Mudar-Vip $texto "CommandWareNumber_AL$i" $antes.baus $pl.baus
   }else{
    $texto=Mudar-Vip $texto "CustomAttackOfflineMaxUsingTime_AL$i" ($antes.farm*60) ($pl.farm*60)
   }
  }
  $bytes=$latin.GetBytes($texto)
  $hashes[$path]=Hash-VipBytes $bytes
  Propor-Vip "Server season 20.2-3\$path" $bytes
 }
}
$xml='Data\Lang\English.xml'
$txt=$latin.GetString([IO.File]::ReadAllBytes("$server\$xml"))
foreach($i in 1..3){
 $anterior=if($last){$last.faixas[$i]}else{[string]$i}
 $before='<Msg ID="'+(248+$i)+'" Text="Conta VIP '+$anterior+' (%s)" />'
 if([regex]::Matches($txt,[regex]::Escape($before)).Count -ne 1){throw "Aviso VIP inesperado $i"}
 $txt=$txt.Replace($before,('<Msg ID="'+(248+$i)+'" Text="Conta VIP '+$nomes[$i]+' (%s)" />'))
}
$aliases=@('/f','/a','/v','/e','/c','/gp','/ranking','/treino','/joias','/banco','/bau','/mercado','/recompensa','/participar','/autostat','/autoreset')
$inicio=$txt.IndexOf('<Command>')
$fim=$txt.IndexOf('</Command>',$inicio)
$parte=$txt.Substring($inicio,$fim-$inicio)
if($parte -notmatch '<Msg ID="8" Text="/pkclear"\s*/>'){throw 'Revisar id de /pkclear'}
$novos=@()
foreach($n in 0..($aliases.Count-1)){
 $nome=$aliases[$n]
 $el='<Msg ID="'+(84+$n)+'" Text="'+$nome+'" />'
 if($parte.Contains($el)){continue}
 if($parte.Contains('ID="'+(84+$n)+'"') -or $parte.Contains('Text="'+$nome+'"')){throw 'Colisão de alias de chat'}
 $novos+='        '+$el
}
if($novos.Count){$txt=$txt.Insert($txt.LastIndexOf([char]10,$fim)+1,(($novos -join [Environment]::NewLine)+[Environment]::NewLine))}
$hashes[$xml]=Hash-VipBytes $latin.GetBytes($txt)
Propor-Vip "Server season 20.2-3\$xml" $latin.GetBytes($txt)
$lista='Hard\Eventos\implantado.csv'
$manifesto=Import-Csv -LiteralPath "$root\$lista" -Encoding UTF8 -Delimiter ';'
$linha=@($manifesto|Where-Object caminho -eq $xml)
if($linha.Count -ne 1 -or $linha[0].ativo -ne (Get-FileHash -LiteralPath "$server\$xml").Hash){throw 'Idioma mudou fora do manifesto'}
$linha[0].ativo=$hashes[$xml]
$csv=($manifesto|ConvertTo-Csv -NoTypeInformation -Delimiter ';') -join [Environment]::NewLine
Propor-Vip $lista ([byte[]]([Text.Encoding]::UTF8.GetPreamble()+$utf.GetBytes($csv+[Environment]::NewLine)))
$bytes=$utf.GetBytes($lua)
Propor-Vip 'Hard\Nucleo\Consultas\B9Consultas.lua' $bytes
Propor-Vip 'Server season 20.2-3\Data\Scripts\LuaScript\B9Consultas.lua' $bytes
$hashes['Data\Scripts\LuaScript\B9Consultas.lua']=Hash-VipBytes $bytes
$perfil=[ordered]@{edicaoHard=1;limpezaLua=1;faixas=$nomes;reserva=1;disponiveis=@('Free','Ouro','Diamante');valores=$registros;lua=(Hash-VipBytes $bytes);arquivos=$hashes}
$registros|ForEach-Object{[pscustomobject]$_}|Format-Table
'Free AL0, Ouro AL2 e Diamante AL3. AL1 reservada.'
$json=($perfil |ConvertTo-Json -Depth 5)+[Environment]::NewLine
Propor-Vip $rel $utf.GetBytes($json)
if($ValidarPrevia){
 if($Aplicar){throw 'A prévia de Lua é isolada da aplicação'}
 & "$hard\Nucleo\Testar-Consultas.ps1" -PreviaLua $lua
 $plan|ForEach-Object {$_.rel}
}
if(!$plan.Count){'Perfil ja confere';return}
if(!$Aplicar){"Previa de $($plan.Count) arquivos, sem gravar";return}
function Confirmar-ParadoVip {
 if(Get-Process -Name GameServer,GameServerCS,'Server Manager - StartUp','server-manager','Server Manager Modern' -ErrorAction SilentlyContinue){throw 'Feche os mundos e o gerenciador normalmente'}
}
Confirmar-ParadoVip
$dirJoias=Join-Path $hard 'Dados\Joias'
$dirRodadas=Join-Path $hard 'Dados\Desafios'
foreach($dir in @("$hard\Dados",$dirJoias,$dirRodadas)){
 if((Test-Path -LiteralPath $dir) -and ((Get-Item -LiteralPath $dir).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Revise a pasta de joias'}
}
[void][IO.Directory]::CreateDirectory($dirJoias)
[void][IO.Directory]::CreateDirectory($dirRodadas)
if($SemBackup -and @($plan|Where-Object {!$_.antes}).Count){throw 'Modo sem backup requer arquivos já instalados'}
if(!$SemBackup){
$dest=Join-Path $root ('Backup\Hard\PerfilVip-'+(Get-Date -Format yyyyMMdd-HHmmssfff))
foreach($p in $plan){
 $b=Join-Path $dest $p.rel
 [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($b))
 if($p.antes){
  [IO.File]::Copy($p.arquivo,$b,$false)
  if((Get-FileHash -LiteralPath $b).Hash -ne $p.antes){throw 'Erro no backup'}
 }
 [IO.File]::WriteAllBytes($b+'.novo',$p.novo)
 if((Get-FileHash -LiteralPath ($b+'.novo')).Hash -ne $p.depois){throw 'Erro ao preparar arquivos'}
}
$plan|Select-Object rel,antes,depois|Export-Csv -LiteralPath "$dest\arquivos.csv" -Encoding UTF8 -NoTypeInformation
}
$aplicados=@()
$con=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=MuOnline;Integrated Security=SSPI;Connect Timeout=5;Pooling=False;Application Name=Perfil local VIP')
try{
 $con.Open()
 $tr=$con.BeginTransaction([Data.IsolationLevel]::Serializable)
 $cmd=$con.CreateCommand()
 $cmd.Transaction=$tr
 $cmd.CommandTimeout=5
 $cmd.CommandText="SELECT DISTINCT AccountLevel FROM dbo.MEMB_INFO WITH (HOLDLOCK) WHERE AccountLevel<>0"
 $r=$cmd.ExecuteReader()
 try{
  while($r.Read()){
   $al=$r.GetInt32(0)
   if(!$last -or $al -lt 1 -or $al -gt 3 -or $al -eq 1 -or $last.faixas[$al] -ne $nomes[$al]){throw 'Faixa ocupada ou desconhecida. Nenhuma conta pode ser remapeada.'}
  }
 }finally{$r.Close()}
 $cmd.CommandText="SELECT COUNT(*) FROM dbo.MEMB_STAT WITH (HOLDLOCK) WHERE ConnectStat<>0 OR ConnectStat IS NULL"
 if([int]$cmd.ExecuteScalar()){throw 'Existem sessoes abertas ou incertas'}
 foreach($p in $plan){
  Confirmar-ParadoVip
  if(($p.antes -and (Get-FileHash -LiteralPath $p.arquivo).Hash -ne $p.antes) -or (!$p.antes -and [IO.File]::Exists($p.arquivo))){throw 'Arquivo alterado durante a preparacao'}
  if($SemBackup){[IO.File]::WriteAllBytes($p.arquivo,$p.novo)}
  else{[IO.File]::Copy((Join-Path $dest ($p.rel+'.novo')),$p.arquivo,[bool]$p.antes)}
  $aplicados+=$p
  if((Get-FileHash -LiteralPath $p.arquivo).Hash -ne $p.depois){throw 'Falha na verificacao de escrita'}
 }
 $tr.Commit()
 if(!$AdiarTestes){
 & powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "$hard\Nucleo\Testar-Consultas.ps1" -Instalado
 if($LASTEXITCODE -ne 0){throw 'As consultas precisam de revisao'}
 }
}catch{
 if($SemBackup){throw}
 foreach($p in $aplicados){
  if((Get-FileHash -LiteralPath $p.arquivo).Hash -eq $p.depois){
   if($p.antes){[IO.File]::Copy((Join-Path $dest $p.rel),$p.arquivo,$true)}
   elseif($p.rel -eq $rel){[IO.File]::Copy($p.arquivo,"$dest\perfil-incompleto.json",$false);[IO.File]::WriteAllText($p.arquivo,'{}',$utf)}
  }
 }
 throw
}finally{$con.Dispose()}
if($SemBackup){"Aplicados $($aplicados.Count) arquivos"}else{"Backup e hashes em $dest"}
