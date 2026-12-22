#requires -Version 5.1
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$transacoes=Join-Path $root 'Hard\Transacoes'
$fontes=@(foreach($f in 'Missoes.cs','Metas.cs','TesteMetas.cs'){Join-Path $PSScriptRoot $f})
$fontes+=@(foreach($f in 'Modelo.cs','Motor.cs','Bens.cs','Guildas.cs','Vip.cs','Recompensas.cs'){Join-Path $transacoes $f})
if('MuB9.Eventos.Missoes' -as [type]){throw 'Inicie uma sessão limpa do Windows PowerShell.'}
Add-Type -Path $fontes -ReferencedAssemblies System,System.Core,System.Xml,System.Web.Extensions
$x=[xml]::new()
$x.XmlResolver=$null
$x.Load("$root\Server season 20.2-3\Data\MuQuest\MUQuest.xml")
$m=[MuB9.Eventos.Missoes]::new($x)
$t=[datetime]::new(2026,12,20,23,59,0)
$script:n=0
function Assert-MissionState([bool]$Ok,[string]$Check){if(!$Ok){throw $Check};$script:n++}
Assert-MissionState (!$m.Concluir('teste','id',45,49,$t)) 'Nível abaixo'
Assert-MissionState (!$m.Concluir('teste','id',45,400,$t)) 'Nível acima'
Assert-MissionState (!$m.Concluir('teste','id',0,100,$t)) 'Objetivo inválido'
Assert-MissionState (!$m.Concluir('teste','id',45,100,$t.ToUniversalTime())) 'Fuso inesperado'
Assert-MissionState ($m.Pendentes().Length -eq 0) 'Entrega indevida'
foreach($id in 45,68,22){
 Assert-MissionState ($m.Concluir('teste',"e$id",$id,50,$t)) "Início $id"
 Assert-MissionState (!$m.Concluir('teste',"e$id",$id,50,$t)) "Recibo repetido $id"
 Assert-MissionState ($m.Concluir('teste',"outro$id",$id,399,$t)) "Limite superior $id"
}
Assert-MissionState ($m.Pendentes().Length -eq 7) '3 missões e 4 conquistas'
Assert-MissionState (@($m.Pendentes()|Where-Object Origem -eq 'conquista').Count -eq 4) 'Conquistas únicas'
foreach($p in $m.Pendentes()){
 Assert-MissionState ($m.Confirmar($p)) 'Confirmação'
 Assert-MissionState (!$m.Confirmar($p)) 'Confirmação repetida'
}
Assert-MissionState ($m.Pendentes().Length -eq 0) 'Fila vazia'
$segunda=$t.AddMinutes(1)
foreach($id in 45,68,22){
 Assert-MissionState (!$m.Concluir('teste',"e$id",$id,100,$segunda)) "Reenvio $id"
 Assert-MissionState ($m.Concluir('teste',"novo$id",$id,100,$segunda)) "Nova semana $id"
}
Assert-MissionState ($m.Pendentes().Length -eq 2) 'Virada de dia e semana'
Assert-MissionState (!$m.Concluir('teste','velho',45,100,$t)) 'Relógio regressivo'
Assert-MissionState ($m.Concluir('teste','jan',22,100,[DateTime]::new(2027,1,1))) 'Virada de ano'
Assert-MissionState ($m.Pendentes().Length -eq 3) 'Nova mensal'
Assert-MissionState ($m.Concluir('outra','jan',22,100,[DateTime]::new(2027,1,1))) 'Outra conta'
Assert-MissionState ($m.Pendentes().Length -eq 5) 'Separação por conta'
$terrain=[xml]::new()
$terrain.XmlResolver=$null
$terrain.Load("$root\Server season 20.2-3\Data\Move\MapAttribute.xml")
$session=[guid]::NewGuid()
$json=[IO.File]::ReadAllText("$PSScriptRoot\metas.json")
$r=[MuB9.Eventos.TesteMetas]::Executar($x,$terrain,$json,$transacoes,$session)
$dir=Join-Path $PSScriptRoot ('Laboratorio\Objetivos-'+$session.ToString('N'))
[void][IO.Directory]::CreateDirectory($dir)
$fontes+=@($PSCommandPath,"$PSScriptRoot\metas.json","$root\Server season 20.2-3\Data\Move\MapAttribute.xml","$root\Server season 20.2-3\Data\MuQuest\MUQuest.xml","$transacoes\limites.json","$root\Hard\regras.json")
Get-FileHash -LiteralPath $fontes -Algorithm SHA256 | Select-Object @{Name='Fonte';Expression={[IO.Path]::GetFileName($_.Path)}},Hash | Export-Csv -LiteralPath "$dir\fontes.csv" -Encoding UTF8 -NoTypeInformation
$result=[ordered]@{Ambiente='sandbox';TestesIniciais=$script:n;TestesMetas=$r[0];Testes=$script:n+$r[0];Missoes=$r[1];Conquistas=$r[2];ResgatesSimulados=$r[3];Pagamento=$false;Sessao=$session.ToString('N')}
[IO.File]::WriteAllText("$dir\resultado.json",($result|ConvertTo-Json),[Text.UTF8Encoding]::new($false))
[pscustomobject]$result
