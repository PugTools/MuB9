#requires -Version 5.1
# Todas as gravações de teste ocorrem sob Laboratorio, em uma nova pasta a cada execução.
[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$base=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$server=Join-Path $base 'Server season 20.2-3'
$model=Join-Path $PSScriptRoot 'Modelo'
if(!('MuB9.Eventos.TesteAgenda' -as [type])){
 Add-Type -Path "$PSScriptRoot\AgendaNativa.cs","$PSScriptRoot\Agendador.cs","$PSScriptRoot\TesteAgenda.cs" -ReferencedAssemblies System.Core,System.Xml,System.Xml.Linq,System.Web.Extensions
}
function Read-EventXml([string]$file) {
 $xml=[xml]::new()
 $xml.XmlResolver=$null
 $xml.Load($file)
 return $xml
}
$lab=Join-Path $PSScriptRoot ('Laboratorio\Execucao-'+[guid]::NewGuid().ToString('N'))
$checks=[MuB9.Eventos.TesteAgenda]::Executar($PSScriptRoot,$lab)
$expected=Import-Csv -LiteralPath "$model\manifesto.csv" -Delimiter ';' -Encoding UTF8
# A grade em uso tem seis agendas já promovidas. O manifesto do modelo
# permanece imutável, para que a comparação histórica continue reproduzível.
$release=Import-Csv -LiteralPath "$PSScriptRoot\implantado.csv" -Delimiter ';' -Encoding UTF8
if($release.Count -ne $expected.Count){throw 'Manifesto de implantação incompleto'}
foreach($item in $expected){
 $ref=@($release | Where-Object caminho -eq $item.caminho)
 if($ref.Count -ne 1 -or $ref[0].origem -ne $item.origem){throw "Origem desconhecida em $($item.caminho)"}
 $hash=$ref[0].ativo
 if($item.caminho -like 'Data\Event\*'){
   $alvo=if($item.caminho -in 'Data\Event\BattlePass\BattlePass.xml','Data\Event\BonusManager.dat'){$item.origem}else{$item.modelo}
   if($hash -ne $alvo){throw "Seleção inesperada $($item.caminho)"}
 }
 if([MuB9.Eventos.Arquivo]::Hash((Join-Path $server $item.caminho)) -ne $hash -or
    [MuB9.Eventos.Arquivo]::Hash((Join-Path $model $item.caminho)) -ne $item.modelo){throw "Perfil divergente em $($item.caminho)"}
}
$grade=([IO.File]::ReadAllText("$PSScriptRoot\agenda.json") | ConvertFrom-Json).eventos
foreach($par in @('BloodCastle',2,0,0),@('DevilSquare',2,0,30),@('ChaosCastle',2,1,0),@('IllusionTemple',4,1,30),@('MossMerchant',6,2,0),@('Invasion-1',4,0,15),@('Invasion-2',4,0,25),@('Invasion-3',6,0,50),@('Invasion-8',12,9,40),@('BossBattle',12,11,10)){
 $evento=@($grade|Where-Object id -eq $par[0])
 $alvo=for($h=$par[2];$h -lt 24;$h+=$par[1]){'{0:00}:{1:00}' -f $h,$par[3]}
 if($evento.Count -ne 1 -or ($alvo -join ',') -ne ($evento[0].horarios -join ',')){throw "Grade divergente $($par[0])"}
}
if((($grade|Where-Object id -eq 'ArcaBattle').horarios -join ',') -ne 'Sex 10:45'){throw 'Arca Battle deve ficar na sexta-feira'}
$results=[ordered]@{ambiente='sandbox';testesAgendador=$checks;gradesConferidas=11;arquivosModelo=$expected.Count}
foreach($mode in 'nativo','modelo'){
 $path=if($mode -eq 'nativo'){$PSScriptRoot}else{$model}
 $stage=if($mode -eq 'nativo'){''}else{$model}
 $a=[IO.File]::ReadAllText("$path\agenda.json")
 $period=[MuB9.Eventos.Arquivo]::Json.DeserializeObject($a)
 $first=[DateTime]::ParseExact($period.de,'yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture)
 $last=[DateTime]::ParseExact($period.ate,'yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture)
 $actual=[MuB9.Eventos.AgendaNativa]::new($server,$stage,$first,$last)
 $file=Join-Path $lab "$mode\agenda.json"
 $count=$actual.Exportar($file)
 if(($a -replace '"atualizadoEm":"[^"]+"','') -cne ([IO.File]::ReadAllText($file) -replace '"atualizadoEm":"[^"]+"','')){throw "Relatório de horários divergente em $mode"}
 if([IO.File]::ReadAllText("$lab\$mode\fontes.json") -cne [IO.File]::ReadAllText("$path\fontes.json")){throw "Atualize as fontes da grade $mode"}
 $results[$mode]=[ordered]@{eventos=$period.eventos.Count;ocorrencias=$count;de=$period.de;ate=$period.ate}
}
foreach($perfil in $model,$server){
$language=[IO.File]::ReadAllText("$perfil\Data\Lang\English.xml")
# O leitor nativo admite tags de cor literais dentro do atributo. Escape só na cópia em memória.
$normalized=[regex]::Replace($language,'Text="[^"]*"',{param($m) $m.Value.Replace('<','&lt;')})
$xml=[xml]::new()
$xml.XmlResolver=$null
$xml.LoadXml($normalized)
foreach($id in 990,991){if($xml.SelectNodes("/Language/Message/Msg[@ID='$id']").Count -ne 1){throw "Aviso $id inválido no perfil"}}
}
$missions=(Read-EventXml "$server\Data\MuQuest\MUQuest.xml").SelectNodes('/MuQuest/QuestInfo')
foreach($node in $missions){if(!$node.SelectSingleNode('MissionInfo') -or !$node.SelectSingleNode('ProgressInfo') -or [int]$node.Day -notin (0..7)){throw "Missão incompleta $($node.Index)"}}
if(@($missions|Group-Object Index|Where-Object Count -gt 1).Count){throw 'Índice de missão repetido'}
$results['muQuest']=[ordered]@{total=$missions.Count;porDia=@(foreach($dia in 0..7){@($missions|Where-Object {[int]$_.Day -eq $dia}).Count})}
$bp=(Read-EventXml "$model\Data\Event\BattlePass\BattlePass.xml").BattlePass
if($bp.Enabled -ne '0' -or $bp.EnableGoldPass -ne '0' -or $bp.EnablePremiumPass -ne '0'){throw 'Passe candidato deve permanecer desligado'}
$start=[datetime]::ParseExact($bp.Schedule.Info[0].StartDate,'yyyy-MM-dd HH:mm',[Globalization.CultureInfo]::InvariantCulture)
if($start.Month -ne 1 -or $start.Day -ne 1 -or $start.TimeOfDay.Ticks -ne 0 -or $bp.Schedule.Info.Count -ne 12){throw 'Início anual inválido'}
foreach($month in 0..11){
 $entry=$bp.Schedule.Info[$month]
 if($entry.StartDate -ne $start.AddMonths($month).ToString('yyyy-MM-dd HH:mm') -or $entry.EndDate -ne $start.AddMonths($month+1).AddMinutes(-1).ToString('yyyy-MM-dd HH:mm')){throw "Mês incompleto em $month"}
}
$xp=0
foreach($level in $bp.Level.Info){if([int]$level.MaxExperience -le $xp){throw 'Experiência de passe inválida'};$xp=[int]$level.MaxExperience}
$rewards=$bp.Reward.Info.ID
if(@($rewards|Sort-Object -Unique).Count -ne $rewards.Count){throw 'Recompensa duplicada'}
$refs=0
foreach($pass in $bp.RewardList.PassInfo){
 if(($pass.Info.Level -join ',') -ne ($bp.Level.Info.Level -join ',')){throw "Trilha incompleta $($pass.ID)"}
 foreach($level in $pass.Info){foreach($attr in $level.Attributes){
  if($attr.Name -like 'Reward*' -and $attr.Value -ne '-1'){
    if($attr.Value -notin $rewards){throw "Recompensa inexistente $($attr.Value)"}
    $refs++
  }
 }}
}
$results['passe']=[ordered]@{ano=$start.Year;niveis=$bp.Level.Info.Count;ultimoXP=$xp;diarias=$bp.DailyMission.Info.Count;especiais=$bp.SelectNodes('SpecialMission/Info').Count;trilhas=$bp.RewardList.PassInfo.Count;recompensas=$rewards.Count;referencias=$refs}
$json=ConvertTo-Json -InputObject $results -Depth 6
[IO.File]::WriteAllText("$lab\resultado.json",$json,[Text.UTF8Encoding]::new($false))
$json
"Registro em $lab"
