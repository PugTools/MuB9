#requires -Version 5.1
param([string]$Cenarios=(Join-Path $PSScriptRoot 'cenarios.json'))
$ErrorActionPreference='Stop'
$hard=Split-Path -Parent $PSScriptRoot
$data=Join-Path (Split-Path -Parent $hard) 'Server season 20.2-3\Data'
function Ler-Modelo([string]$file){[IO.File]::ReadAllText($file)|ConvertFrom-Json}
$cfg=Ler-Modelo $Cenarios
$tiers=Ler-Modelo "$hard\regras.json"
$atlas=Ler-Modelo "$PSScriptRoot\atlas.json"
$taxas=Ler-Modelo "$PSScriptRoot\taxas.json"
$receitas=Ler-Modelo "$PSScriptRoot\chaos.json"
if($cfg.ambiente -ne 'somente-simulacao' -or $cfg.sorteios -lt 1000 -or $cfg.sorteios -gt 1000000){throw 'Cenario invalido'}
if($tiers.vip.Count -ne 6 -or $cfg.categorias.Count -ne 12 -or $taxas.game.Count -ne 4){throw 'Conferir versao'}
$zen=foreach($e in $cfg.estagios){
 $m=@($atlas.mapas|Where-Object id -eq $e.mapa)
 $f=@($tiers.reset.faixas|Where-Object {$_.de -le $e.reset -and ($null -eq $_.ate -or $_.ate -ge $e.reset)})
 if($m.Count -ne 1 -or $f.Count -ne 1 -or $e.abatesHora -le 0 -or $e.zenPorAbate -le 0){throw 'Mapa ou reset inexistente'}
 foreach($v in $tiers.vip){
  if($v.zen -gt 1.5 -or $v.zen -lt 1){throw 'Zen fora do limite'}
  $bruto=[math]::Floor([double]$e.abatesHora*$e.zenPorAbate*$v.zen)
  $livre=$bruto-$m[0].zen
  [pscustomobject]@{mapa=$m[0].nome;minimo=$m[0].nivel;plano=$v.nome;zenBaseHipotetico=$e.zenPorAbate;abates=$e.abatesHora;bruto=$bruto;viagem=$m[0].zen;saldo=$livre;proximoReset=$e.reset;custo=$f[0].zen;horasSemOutrosCustos=[math]::Ceiling(($f[0].zen+$m[0].zen)/$bruto)}
 }
}
$arquivo=Join-Path $data 'Item\MonsterDropManager\000 - Lorencia.xml'
$doc=[xml]([IO.File]::ReadAllText($arquivo) -replace '<\?xml[^>]+>','')
$pool=@($doc.SelectNodes('//MonsterDrop')|Where-Object {[int]$_.MonsterClass -eq 3 -and [long]$_.DropRate -gt 0})
$sample=@($pool|Where-Object Index -eq '7168')
if($sample.Count -ne 1){throw 'Revisar amostra de Lorencia'}
$share=[double]$sample[0].DropRate / ($pool|Measure-Object -Property DropRate -Sum).Sum
function Calcular-Frequencia($regra,$vip,[double]$evento,[int]$mapa,[int]$mob,[int]$nivel,[int]$feitos){
 if(!$regra.ativo -or $null -eq $regra.base -or $null -eq $regra.probabilidadeMaxima -or $mapa -notin $regra.mapas -or $mob -notin $regra.monstros -or $nivel -lt $regra.nivelMin -or ($regra.eventoObrigatorio -and $evento -le 1) -or ($null -ne $regra.limiteHora -and $feitos -ge $regra.limiteHora)){return}
 if($regra.base -eq 'pesoRelativo'){
  if($mapa -ne 0 -or $mob -ne 3 -or $regra.nome -ne 'comuns'){throw 'Amostra incompativel'}
  $base=$share
 }else{$base=[double]$regra.base}
 if($base -lt 0 -or $base -gt 1 -or $regra.probabilidadeMaxima -lt 0 -or $regra.probabilidadeMaxima -gt 1 -or $regra.eventoMax -lt 1 -or $regra.frequenciaVipMax -lt 1){throw 'Regra invalida'}
 $freq=[math]::Min([double]$regra.frequenciaVipMax,([double]$vip.drop/$tiers.vip[0].drop))*[math]::Min([double]$regra.eventoMax,$evento)
 [pscustomobject]@{chance=[math]::Min($base,[double]$regra.probabilidadeMaxima);frequencia=$freq}
}
$regra=$cfg.categorias|Where-Object nome -eq 'comuns'
$rng=[Random]::new([int]$cfg.semente)
$drop=foreach($v in $tiers.vip){
 foreach($evento in 1,$tiers.calendario.quintaComuns){
  $p=Calcular-Frequencia $regra $v $evento 0 3 1 0
  if(!$p){throw 'Amostra de drop desativada'}
  $n=[int][math]::Floor($cfg.sorteios*$p.frequencia)
  $count=0
  for($i=0;$i -lt $n;$i++){if($rng.NextDouble() -lt $p.chance){$count++}}
  if([math]::Abs($count-$n*$p.chance) -gt 6*[math]::Sqrt($n*$p.chance*(1-$p.chance))+1){throw 'Amostra fora de seis desvios'}
  [pscustomobject]@{plano=$v.nome;evento=$evento;porSorteio=$p.chance;sorteios=$n;obtidos=$count;esperado=[math]::Round($p.chance*$n,2)}
 }
}
if(Calcular-Frequencia $regra $v 1 6 3 1 0){throw 'Falta filtro de mapa'}
if(Calcular-Frequencia $regra $v 1 0 4 1 0){throw 'Falta filtro de monstro'}
foreach($r in $cfg.categorias|Where-Object {!$_.ativo}){if(Calcular-Frequencia $r $v 2 0 3 1 0){throw 'Categoria fechada liberada'}}
function Calcular-Mistura($base,$bonus,$evento,$teto){
 if($null -eq $base -or $null -eq $teto){return}
 if($base -lt 0 -or $base -gt 100 -or $teto -lt 0 -or $teto -gt 100 -or $bonus -lt 0 -or $evento -lt 0){throw 'Dados de mistura invalidos'}
 return [math]::Min([double]$teto,([double]$base+$bonus+$evento))
}
$ref=$receitas|Where-Object id -eq 'GS.PlusItemLevelMixRate1'
$sim=Calcular-Mistura $ref.base $tiers.vip[-1].chaos $tiers.calendario.quartaChaos 100
if($sim -ne 85 -or (Calcular-Mistura 60 10 15 70) -ne 70 -or $null -ne (Calcular-Mistura 60 10 15 $null)){throw 'Contrato da receita'}
$habilitadas=@($receitas|Where-Object {$null -ne $_.base -and $null -ne $_.limite}).Count
$saida=Join-Path $PSScriptRoot ('Execucoes\'+(Get-Date -Format yyyyMMdd-HHmmssfff))
[void][IO.Directory]::CreateDirectory($saida)
$zen|Export-Csv -LiteralPath "$saida\zen.csv" -NoTypeInformation -Encoding UTF8
$drop|Export-Csv -LiteralPath "$saida\drop.csv" -NoTypeInformation -Encoding UTF8
$info=[ordered]@{modo='Simulacao sem gravacao no jogo';estagios=$zen.Count;cenarios=$drop.Count;opcoes=$pool.Count;amostra=$sample[0].Name;receitas=$receitas.Count;comTaxaETeto=$habilitadas;exemploComTetoHipotetico100=$sim;exemploComTetoHipotetico70=70;gerado=[datetime]::UtcNow.ToString('o')}
$info|ConvertTo-Json|Set-Content -LiteralPath "$saida\resumo.json" -Encoding UTF8
Get-FileHash -LiteralPath $PSCommandPath,$Cenarios,$arquivo,"$hard\regras.json","$PSScriptRoot\chaos.json","$PSScriptRoot\taxas.json","$PSScriptRoot\atlas.json"|Select-Object @{N='Arquivo';E={Split-Path -Leaf $_.Path}},Hash|Export-Csv -LiteralPath "$saida\fontes.csv" -NoTypeInformation -Encoding UTF8
$saida
$info|ConvertTo-Json