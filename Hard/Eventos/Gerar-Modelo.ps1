#requires -Version 5.1
# Produz somente um perfil de laboratório. Não altera o diretório da instalação.
[CmdletBinding()]
param([ValidateRange(2026,2037)][int]$AnoPasse=2027)
$ErrorActionPreference='Stop'
$orig=Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Server season 20.2-3'
$dest=Join-Path $PSScriptRoot 'Modelo'
if(Test-Path -LiteralPath $dest){throw 'Já existe um perfil Modelo. Preserve a versão atual antes de gerar outro.'}
$rules=[IO.File]::ReadAllText((Join-Path (Split-Path -Parent $PSScriptRoot) 'regras.json'))|ConvertFrom-Json
$changes=[Collections.Generic.List[object]]::new()
$stage=Join-Path $PSScriptRoot ('Modelo-em-validacao-'+[guid]::NewGuid().ToString('N'))
function Write-Candidate([string]$relative,[string]$text){
    $inputFile=Join-Path $orig $relative
    $outputFile=Join-Path $stage $relative
    $raw=[IO.File]::ReadAllBytes($inputFile)
    $utf=[Text.UTF8Encoding]::new(($raw[0] -eq 239 -and $raw[1] -eq 187 -and $raw[2] -eq 191),$true)
    $before=[IO.File]::ReadAllText($inputFile,$utf)
    if($before -ceq $text){throw "Arquivo não modificado $relative"}
    if($before.Contains([char]13)){$text=$text.Replace(([string][char]13+[char]10),[string][char]10).Replace([string][char]10,([string][char]13+[char]10))}
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($outputFile))
    [IO.File]::WriteAllText($outputFile,$text,$utf)
    $changes.Add([pscustomobject]@{caminho=$relative;origem=(Get-FileHash -LiteralPath $inputFile).Hash;modelo=(Get-FileHash -LiteralPath $outputFile).Hash})
}
function Set-DatSection([string]$content,[int]$n,[string[]]$lines){
    $regex=[regex]::new("(?ms)(^$n[ \t]*\r?\n//[^\n]*\n).*?(^end[ \t]*\r?$)")
    if($regex.Matches($content).Count -ne 1 -or !$lines.Count){throw "Seção inválida $n"}
    return $regex.Replace($content, ('${1}'+($lines -join [Environment]::NewLine)+[Environment]::NewLine+'${2}'))
}
function Get-InputXml([string]$path){
   $x=[xml]::new()
   $x.PreserveWhitespace=$true
   $x.XmlResolver=$null
   $x.Load((Join-Path $orig $path))
   return $x
}
function Set-Schedule([xml]$xml,[System.Xml.XmlElement]$schedule,[string[]]$times){
   $base=$schedule.SelectSingleNode('./Info')
   if(!$base){throw 'Formato de calendário desconhecido'}
   foreach($node in @($schedule.SelectNodes('./Info'))){[void]$schedule.RemoveChild($node)}
   foreach($time in $times){
      $entry=$base.CloneNode($true)
      $hm=$time.Split(':')
      $entry.SetAttribute('Hour',[string][int]$hm[0])
      $entry.SetAttribute('Minute',[string][int]$hm[1])
      [void]$schedule.AppendChild($entry)
      [void]$schedule.AppendChild($xml.CreateWhitespace([Environment]::NewLine))
   }
}
# Sangue, demônios e caos partem com 30 minutos de intervalo.
foreach($n in 'BloodCastle','DevilSquare','ChaosCastle'){
   $rel="Data\Event\$n.dat"
   $source=[IO.File]::ReadAllText((Join-Path $orig $rel))
   $start=if($n -eq 'ChaosCastle'){1}else{0}
   $minute=if($n -eq 'DevilSquare'){30}else{0}
   $schedule=for($h=$start;$h -lt 24;$h+=2){"* * * * $h $minute 0"}
   Write-Candidate $rel (Set-DatSection $source 1 $schedule)
}
$rel='Data\Event\InvasionManager.xml'
$x=Get-InputXml $rel
$times=@{
   '0'=@('00:05','04:05','08:05','12:05','16:05','20:05')
   '1'=@('00:15','04:15','08:15','12:15','16:15','20:15')
   '3'=@('00:50','06:50','12:50','18:50')
   '8'=@('09:40','21:40')
}
foreach($key in $times.Keys){Set-Schedule $x ($x.SelectSingleNode("//InvasionInfo[@ID='$key']/Schedule")) $times[$key]}
Write-Candidate $rel $x.OuterXml
$rel='Data\Event\BossBattleEvent.xml'
$x=Get-InputXml $rel
Set-Schedule $x $x.SelectSingleNode('/BossBattleEvent/Schedule') @('11:10','23:10')
Write-Candidate $rel $x.OuterXml
$rel='Data\Event\ArcaBattle.xml'
$x=Get-InputXml $rel
$days=$x.SelectSingleNode('/ArcaBattleEvent/ActiveDay')
foreach($d in $days.Attributes){$d.Value=if($d.Name -eq 'Fri'){'1'}else{'0'}}
Write-Candidate $rel $x.OuterXml
$rel='Data\Event\BonusManager.dat'
$txt=[IO.File]::ReadAllText((Join-Path $orig $rel))
# DoW 1=domingo e 2=segunda é hipótese a validar na build. Porcentagens incrementais apenas.
$txt=Set-DatSection $txt 0 @('0 * * * 2 0 0 0','1 * * * 1 0 0 0')
$txt=Set-DatSection $txt 1 @('0 990 991 86400','1 990 991 86400')
$bonus=foreach($idx in 0,1){
    $multiplier=if($idx -eq 0){$rules.calendario.segundaXP}else{$rules.calendario.domingoXP}
    $v=([decimal]$multiplier-1)*100
    if($v -lt 0 -or $v -gt 1000 -or [int]$v -ne $v){throw 'Bônus percentual incompatível'}
    $v=[int]$v
    foreach($type in 0,1){"$idx $type $v $v $v $v * * * * * *"}
}
$txt=Set-DatSection $txt 2 $bonus
Write-Candidate $rel $txt
$rel='Data\Lang\English.xml'
$txt=[IO.File]::ReadAllText((Join-Path $orig $rel))
if($txt -match 'ID="99[01]"' -or ([regex]::Matches($txt,'</Message>')).Count -ne 1){throw 'Verifique mensagens nativas 990/991'}
$tags=@(
   '  <Msg ID="990" Text="[Evento] Começou o bônus de experiência." />'
   '  <Msg ID="991" Text="[Evento] O bônus de experiência terminou." />'
   '  </Message>'
)
Write-Candidate $rel ($txt.Replace('</Message>', ($tags -join [Environment]::NewLine)))
$rel='Data\Event\BattlePass\BattlePass.xml'
$x=Get-InputXml $rel
$x.DocumentElement.SetAttribute('Enabled','0')
$x.DocumentElement.SetAttribute('EnableGoldPass','0')
$x.DocumentElement.SetAttribute('EnablePremiumPass','0')
$rows=@($x.SelectNodes('/BattlePass/Schedule/Info'))
if($rows.Count -ne 12){throw 'Passe precisa de 12 entradas'}
foreach($m in 1..12){
    $row=$rows[$m-1]
    $start=[datetime]::new($AnoPasse,$m,1)
    $row.SetAttribute('ID',[string](($AnoPasse-2026)*12+$m+12))
    $row.SetAttribute('StartDate',$start.ToString('yyyy-MM-dd HH:mm'))
    $row.SetAttribute('EndDate',$start.AddMonths(1).AddMinutes(-1).ToString('yyyy-MM-dd HH:mm'))
}
Write-Candidate $rel $x.OuterXml
foreach($entry in $changes){
   if((Get-FileHash -LiteralPath (Join-Path $orig $entry.caminho)).Hash -ne $entry.origem){throw 'Origem alterada durante a geração'}
}
$changes|Export-Csv -LiteralPath "$stage\manifesto.csv" -Encoding UTF8 -NoTypeInformation -Delimiter ';'
if(![IO.Path]::GetFullPath($stage).StartsWith(($PSScriptRoot.TrimEnd('\')+'\Modelo-em-validacao-'),[StringComparison]::OrdinalIgnoreCase)){throw 'Pasta inesperada'}
if([IO.Path]::GetFullPath($dest) -ne ($PSScriptRoot.TrimEnd('\')+'\Modelo')){throw 'Destino inesperado'}
[IO.Directory]::Move($stage,$dest)
"Perfil isolado gerado em $dest, $($changes.Count) arquivos e nenhuma implantação."
