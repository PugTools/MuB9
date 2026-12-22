#requires -Version 5.1
[CmdletBinding()]
param([switch]$Aplicar,[switch]$BloquearResetsGratuitos)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$raiz=Split-Path -Parent $PSScriptRoot
$server=Join-Path $raiz 'Server season 20.2-3'
$cfg=[IO.File]::ReadAllText("$raiz\Hard\regras.json")|ConvertFrom-Json
$free=$cfg.vip[0]
if($free.nome -ne 'Free' -or $free.xp -ne 10 -or $free.farm -ne 4 -or $cfg.servicos.farm -ne 500000){throw 'Rever valores da politica antes de aplicar.'}
# Somente chaves ja presentes nos dois mundos. Mantem bytes e terminadores.
$latin=[Text.Encoding]::GetEncoding(28591)
$campos=[ordered]@{
 Common=[ordered]@{AddExperienceRate_AL0=@(10,$free.xp);AddMasterExperienceRate_AL0=@(20,$free.xp)}
 Custom=[ordered]@{CustomAttackOfflineMaxUsingTime_AL0=@(60,($free.farm*60))}
 Command=[ordered]@{CommandMoneySwitch=@(1,0);CommandChangeSwitch=@(1,0)}
}
foreach($al in 0..3){$campos.Custom["CustomAttackOfflineRequireMoney_AL$al"]=@(0,$cfg.servicos.farm)}
if($BloquearResetsGratuitos){
 foreach($nome in 'Reset','MasterReset','EnhanceReset'){$campos.Command["Command"+$nome+"Switch"]=@(1,0)}
}
$plano=@()
$mudancas=@()
$backup=Join-Path $raiz ('Backup\Hard\Configuracao-'+(Get-Date -Format yyyyMMdd-HHmmssfff))
foreach($mundo in 'GameServer','GameServerCS'){
 foreach($tipo in $campos.Keys){
  $rel="$mundo\DATA\GameServerInfo - $tipo.dat"
  $arq=Join-Path $server $rel
  $hash=(Get-FileHash -LiteralPath $arq).Hash
  $orig=$latin.GetString([IO.File]::ReadAllBytes($arq))
  $conteudo=$orig
  foreach($nome in $campos[$tipo].Keys){
   $valores=$campos[$tipo][$nome]
   $rx=[regex]::new('(?m)^'+[regex]::Escape($nome)+'[ \t]*=[ \t]*(?<n>[0-9]+)[ \t]*(?:;[^\r\n]*)?\r?$')
   $itens=$rx.Matches($conteudo)
   if($itens.Count -ne 1){throw "Chave ausente ou duplicada em $mundo $tipo $nome"}
   $n=$itens[0].Groups['n']
   if([int]$n.Value -eq [int]$valores[1]){continue}
   if([int]$n.Value -ne [int]$valores[0]){throw "Valor mudou em $mundo $nome"}
   $conteudo=$conteudo.Remove($n.Index,$n.Length).Insert($n.Index,[string]$valores[1])
   if($rx.Match($conteudo).Groups['n'].Value -ne [string]$valores[1]){throw "Falha na verificacao $nome"}
   $mudancas+=[pscustomobject]@{Mundo=$mundo;Campo=$nome;Antes=$n.Value;Depois=$valores[1]}
  }
  if($orig -cne $conteudo){$plano+=@{arquivo=$arq;rel=$rel;hash=$hash;novo=$conteudo}}
 }
}
if(!$plano.Count){'Configuracao ja confere.';return}
$mudancas|Format-Table -AutoSize
if(!$Aplicar){'Simulacao somente leitura';return}
function Confirmar-Parado {
 if(Get-Process -Name 'GameServer','GameServerCS','Server Manager - StartUp','server-manager','Server Manager Modern' -ErrorAction SilentlyContinue){throw 'Feche os mundos e o gerenciador normalmente antes de aplicar.'}
}
Confirmar-Parado
foreach($f in $plano){
 $orig=Join-Path $backup $f.rel
 [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($orig))
 [IO.File]::Copy($f.arquivo,$orig,$false)
 if((Get-FileHash -LiteralPath $orig).Hash -ne $f.hash){throw 'A origem mudou.'}
 $alvo=$orig+'.novo'
 [IO.File]::WriteAllBytes($alvo,$latin.GetBytes($f.novo))
 $f.novoHash=(Get-FileHash -LiteralPath $alvo).Hash
 if($latin.GetString([IO.File]::ReadAllBytes($alvo)) -cne $f.novo){throw 'Revisar a codificacao.'}
}
$mudancas|Export-Csv -LiteralPath "$backup\alteracoes.csv" -Encoding UTF8 -NoTypeInformation
$gravados=@()
try{
 foreach($f in $plano){
  Confirmar-Parado
  $orig=Join-Path $backup $f.rel
  if((Get-FileHash -LiteralPath $f.arquivo).Hash -ne $f.hash){throw 'Alteracao concorrente'}
  [IO.File]::Copy($orig+'.novo',$f.arquivo,$true)
  $gravados+=$f
  if((Get-FileHash -LiteralPath $f.arquivo).Hash -ne $f.novoHash){throw 'Gravacao divergente'}
 }
}catch{
 foreach($f in $gravados){
  if((Get-FileHash -LiteralPath $f.arquivo).Hash -eq $f.novoHash){[IO.File]::Copy((Join-Path $backup $f.rel),$f.arquivo,$true)}
 }
 throw
}
"Backup conferido em $backup"
