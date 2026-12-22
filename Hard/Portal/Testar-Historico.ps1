#requires -Version 5.1
$ErrorActionPreference='Stop'
Add-Type -Path "$PSScriptRoot\HistoricoZen.cs" -ReferencedAssemblies 'System','System.Core','System.Web.Extensions'
$agora=[DateTimeOffset]::Parse('2027-03-02T15:00:00Z')
function Criar-Amostra([string]$data,[long]$a,[long]$b=5,[long]$c=0){
 [ordered]@{utc=$data;personagens=$a;baus=$b;extras=$c;total=($a+$b+$c);contas=3;descartar='campo fora da lista'}|ConvertTo-Json -Compress
}
[string[]]$lines=@(
 Criar-Amostra '2027-01-26T20:00:00Z' 10
 Criar-Amostra '2027-01-27T03:00:00Z' 20
 Criar-Amostra '2027-02-01T02:59:00Z' 25
 Criar-Amostra '2027-01-31T14:00:00Z' 3
 Criar-Amostra '2027-02-01T03:00:00Z' 30
 Criar-Amostra '2027-03-02T12:00:00Z' 9100000000000000
 Criar-Amostra '2027-03-02T12:01:00Z' -1
 Criar-Amostra '2027-03-02T15:00:01Z' 50
 '{"utc":"2027-03-02T14:00:00Z","total":"9","contas":"2","baus":1,"extras":1,"personagens":1}'
 'invalido'
 '{}'
)
$rows=[HistoricoZen]::Resumir($lines,$agora)
if($rows.Count -ne 4 -or ($rows|Where-Object {$_.ContainsKey('descartar') -or $_.Count -ne 6})){throw 'Filtro ou privacidade'}
if(($rows|ForEach-Object {$_['total']}) -join ',' -ne '25,30,35,9100000000000005'){throw 'Total ou ordem'}
if([HistoricoZen]::Resumir([string[]]@(),$agora).Count -ne 0){throw 'Ausencia de dados'}
$live=[HistoricoZen]::Ler((Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Monitoramento\Economia'))
"Historico verificado. Casos $($lines.Count), resumos validos $($rows.Count), dias locais encontrados $($live.Count)."
