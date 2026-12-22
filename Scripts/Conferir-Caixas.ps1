#requires -Version 5.1
# Gera uma conferência separada. Nunca publica regras no emulador.
[CmdletBinding()]
param([switch]$Preparar)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$data=Join-Path $root 'Server season 20.2-3\Data'
$itens=[xml][IO.File]::ReadAllText("$data\Item\Item.xml")
$evento=[xml][IO.File]::ReadAllText("$data\Event\BossBattleEvent.xml")
$premios=@($evento.SelectNodes('//RewardInfo/Info/@*')|Where-Object Name -like 'MissionRewardIndex*'|ForEach-Object {[int]$_.Value})
$catalogo=@{}
foreach($n in $itens.SelectNodes('//Section/Item')){
 $key=[int]$n.ParentNode.Index*512+[int]$n.Index
 $catalogo[$key]=$n
}
$arquivo="$data\EventItemBagManager.txt"
$encoding=[Text.Encoding]::GetEncoding(28591)
$mgr=$encoding.GetString([IO.File]::ReadAllBytes($arquivo))
$linhas=@()
$resumos=@()
$base=Join-Path $root ('Ajustes\Caixas\Revisao-'+(Get-Date -Format yyyyMMdd-HHmmssfff))
if($Preparar){
 if(Test-Path -LiteralPath $base){throw 'Revise o destino'}
 [void][IO.Directory]::CreateDirectory("$base\EventItemBag")
}
$associacoes=[ordered]@{
 '434'='Jewel of Harmony Box'
 '435'='Spider Artifact Box'
 '436'='Spider Artifact Type 6,7 Box'
 '437'='Artifact Upgrade Stone Box'
 '438'='Group Boss Battle Bonus Box'
}
foreach($id in $associacoes.Keys){
 $entry=@($catalogo.GetEnumerator()|Where-Object {$_.Value.GetAttribute('Name') -ceq $associacoes[$id]})
 if($entry.Count -ne 1 -or $entry[0].Value.GetAttribute('KindA') -ne '72'){throw "Verificar tipo de caixa $id"}
 $idx=$entry[0].Key
 if($id -in '434','438' -and $idx -notin $premios){throw "Recompensa de evento mudou para $id"}
 if($mgr -match "(?m)^[ \t]*(?:$id\s+|\d+\s+$idx\s+)"){throw "Indice ou item ja mapeado $id"}
 $xmls=@(Get-ChildItem -LiteralPath "$data\EventItemBag" -Recurse -File -Filter "$id -*.xml")
 if($xmls.Count -ne 1){throw "Arquivo da caixa $id nao identificado"}
 $file=$xmls[0]
 $raw=$encoding.GetString([IO.File]::ReadAllBytes($file.FullName))
 $dup=[regex]::Matches($raw,'IK="1" IK="1"').Count
 $novo=$raw.Replace('IK="1" IK="1"','IK="1"')
 $doc=[xml]::new()
 $doc.XmlResolver=$null
 $doc.LoadXml($novo)
 $conteudo=@($doc.SelectNodes('//ItemEx')|ForEach-Object {
    $ref=[int]$_.Index
    if(!$catalogo.ContainsKey($ref) -or $ref -eq $idx){throw "Recompensa desconhecida na caixa $id"}
    $catalogo[$ref].GetAttribute('Name')
 })
 if(!$conteudo.Count){throw "Caixa vazia $id"}
 $linhas+=('{0,-10}{1,-12}*           *              *              //{2}' -f $id,$idx,$associacoes[$id])
 $resumos+=[pscustomobject]@{indice=$id;item=$idx;nome=$associacoes[$id];bossBattle=($idx -in $premios);atributosDuplicados=$dup;itens=($conteudo -join ', ');original=(Get-FileHash -LiteralPath $file.FullName).Hash}
 if($Preparar){[IO.File]::WriteAllBytes("$base\EventItemBag\$($file.Name)",$encoding.GetBytes($novo))}
}
$ancora=[regex]::Matches($mgr,'(?m)^443[ \t]+10360[ \t]+')
if($ancora.Count -ne 1){throw 'Origem diferente'}
$nl=if($mgr.Contains([Environment]::NewLine)){[Environment]::NewLine}else{[string][char]10}
$add=($linhas -join $nl)+$nl
$proposta=$mgr.Insert($ancora[0].Index,$add)
if($proposta.Replace($add,'') -cne $mgr){throw 'Indice inconsistente'}
if($Preparar){
 [IO.File]::WriteAllBytes("$base\EventItemBagManager.txt",$encoding.GetBytes($proposta))
 $resumos|Export-Csv -LiteralPath "$base\associacoes.csv" -Encoding UTF8 -NoTypeInformation -Delimiter ';'
 [IO.File]::WriteAllText("$base\LEIA-ME.txt","Proposta isolada. Nao aplicar sem validar a abertura e o consumo do item, os premios e as 15 classes. A caixa 434 nao lista Jewel of Harmony. As caixas 437 e 438 listam a mesma pedra. A revisao remove apenas duplicatas IK identicas e nao supoe permissao para a classe ausente.")
 "Proposta em $base"
}
$resumos | Format-Table indice,item,nome,bossBattle,atributosDuplicados
