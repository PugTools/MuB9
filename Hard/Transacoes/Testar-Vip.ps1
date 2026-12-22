#requires -Version 5.1
# Processos independentes e dados sinteticos, sem SQL, HTTP ou compras.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$id=[Guid]::NewGuid().ToString('N')
$destino=Join-Path $PSScriptRoot "Execucoes\$id"
[void][IO.Directory]::CreateDirectory($destino)
$exe=Join-Path $destino 'TesteVip.exe'
$csc=Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$fontes=@(foreach($n in 'Modelo.cs','Motor.cs','Vip.cs','Bens.cs','Recompensas.cs','Guildas.cs','TesteVip.cs'){Join-Path $PSScriptRoot $n})
$inventario=$fontes+@("$PSScriptRoot\limites.json","$PSScriptRoot\..\regras.json",$PSCommandPath)
Get-FileHash -LiteralPath $inventario -Algorithm SHA256 |
 Select-Object @{Name='Nome';Expression={[IO.Path]::GetFileName($_.Path)}},Hash |
 Export-Csv -LiteralPath "$destino\fontes.csv" -Encoding UTF8 -NoTypeInformation
"Pasta de evidencias $destino"
& $csc /nologo /target:exe /warn:4 /warnaserror+ /checked+ /reference:System.Web.Extensions.dll /reference:System.Security.dll "/out:$exe" @fontes
if($LASTEXITCODE){throw 'Compilacao VIP'}
function Iniciar-FaseVip([string]$fase){
 # No Windows PowerShell 5.1 o identificador precisa ficar aberto ate WaitForExit.
 $pr=Start-Process -FilePath $exe -WorkingDirectory $PSScriptRoot -ArgumentList $fase,$id -WindowStyle Hidden -PassThru -RedirectStandardError "$destino\$fase.erro.txt"
 [void]$pr.Handle
 return $pr
}
function Confirmar-FaseVip([string]$fase,[Diagnostics.Process]$processo){
 if(!$processo.WaitForExit(45000)){throw "Tempo excedido em $fase"}
 $processo.WaitForExit()
 if($processo.ExitCode -ne 0){throw "Falha em $fase. $([IO.File]::ReadAllText("$destino\$fase.erro.txt"))"}
 $r=[IO.File]::ReadAllText("$destino\$fase.json")|ConvertFrom-Json
 if($r.fase -ne $fase -or $r.processo -ne $processo.Id -or $r.testes -ne $r.verificacoes.Count -or $r.testes -lt 1){throw "Relatorio inconsistente em $fase"}
 $processo.Dispose()
 $r
}
$fases=@(
 foreach($n in 'inicio','falhas'){Confirmar-FaseVip $n (Iniciar-FaseVip $n)}
 $tarefas=[ordered]@{}
 foreach($n in 'corrida-1','corrida-2','corrida-3'){$tarefas[$n]=Iniciar-FaseVip $n}
 foreach($n in $tarefas.Keys){Confirmar-FaseVip $n $tarefas[$n]}
 foreach($n in 'retomar','aviso','expirar','regressao'){Confirmar-FaseVip $n (Iniciar-FaseVip $n)}
)
$total=($fases|Measure-Object testes -Sum).Sum
if($fases.Count -ne 9 -or $total -lt 40){throw 'Fases incompletas'}
$saida=[ordered]@{ambiente='homologacao';sessao=$id;utc=[datetime]::UtcNow.ToString('o');testes=$total;fases=$fases;sql=$false;pagamentos=$false;personagensReais=$false}
[IO.File]::WriteAllText("$destino\resultado.json",($saida|ConvertTo-Json -Depth 7),[Text.UTF8Encoding]::new($false))
"Aprovado. $total verificacoes em $($fases.Count) processos, incluindo tres simultaneos."
