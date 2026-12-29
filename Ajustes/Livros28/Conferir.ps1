#requires -Version 5.1
# Verificacao de leitura, sem abrir o jogo ou o SQL. A pasta de referencia
# pode estar original ou ja ter recebido a correcao.
param([string]$Referencia=(Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'Server season 20.2-3'))
$ErrorActionPreference='Stop'
$original='600C4993644B881BD97A99A167E165B920015FE3DF3217DBDAFAEF258BB908E0'
$final='AF62EC2034CD8C4B245899824340A4CAA31E081A0F139EDB3E55FA889C3C4AC4'
$enc=[Text.Encoding]::GetEncoding(28591)
foreach($mundo in 'GameServer','GameServerCS'){
    $nome="$mundo\DATA\GameServerInfo - Skill.dat"
    $origem=Join-Path $Referencia $nome
    $copia=Join-Path $PSScriptRoot $nome
    if((Get-FileHash -LiteralPath $origem).Hash -notin @($original,$final)){throw "Revisar versao de $origem"}
    if((Get-FileHash -LiteralPath $copia).Hash -ne $final){throw "Copia inesperada em $copia"}
    $antes=$enc.GetString([IO.File]::ReadAllBytes($origem))
    $depois=$enc.GetString([IO.File]::ReadAllBytes($copia))
    if([regex]::Matches($depois,'(?m)^DisableSkillVerification=0\r?$').Count -ne 1 -or
       $antes.Replace('DisableSkillVerification=1','DisableSkillVerification=0') -cne $depois){
        throw "Revisar mudancas em $nome"
    }
    Write-Output "$mundo OK"
}
$data=Join-Path $Referencia 'Data'
[xml]$itens=[IO.File]::ReadAllText("$data\Item\Item.xml")
[xml]$magias=[IO.File]::ReadAllText("$data\Skill\Skill.xml")
[xml]$inicial=[IO.File]::ReadAllText("$data\Character\CharacterSkillInit.xml")
foreach($idx in 0..15){
    $item=$itens.SelectSingleNode("/ItemList/Section[@Index='15']/Item[@Index='$idx']")
    $magia=$magias.SelectSingleNode("/SkillList/Skill[@Index='$($idx+1)']")
    if(!$item -or !$magia -or !$item.RequireEnergy -or !$item.Level -or
       $item.RequireEnergy -ne $magia.RequireEnergy -or $item.Level -ne $magia.RequireLevel){
        throw "Revisar requisitos do pergaminho 15,$idx"
    }
}
Write-Output 'Niveis e energia dos pergaminhos 15,0 a 15,15 conferidos com as habilidades 1 a 16.'
$fire=$magias.SelectSingleNode("/SkillList/Skill[@Index='4']")
$dw=$inicial.SelectSingleNode("/CharacterSkillInit/Class[@ID='0']")
if($fire.Name -ne 'Fire Ball' -or $fire.RequireEnergy -ne '40' -or $fire.RequireLevel -ne '5' -or
   $fire.DW -ne '1' -or !$dw -or $dw.SelectSingleNode("Skill[@Index='4']")){
    throw 'Revisar caso de teste para Dark Wizard'
}
Write-Output 'Fire Ball conferido para Dark Wizard. O consumo do livro exige teste no jogo.'
