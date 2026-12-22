#requires -Version 5.1
# Compila o ensaio na pasta isolada e reabre o mesmo diário em três processos independentes.
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$session=[guid]::NewGuid().ToString('N')
$dir=Join-Path $PSScriptRoot ("Laboratorio\Objetivos-reinicio-"+$session)
if(Test-Path -LiteralPath $dir){throw 'Diretório de ensaio já existe'}
[void][IO.Directory]::CreateDirectory($dir)
$fontes=@(foreach($f in 'Missoes.cs','Metas.cs','DiarioMissoes.cs','TesteDiario.cs'){Join-Path $PSScriptRoot $f})
$exe=Join-Path $dir 'TesteDiario.exe'
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $compiler /nologo /target:exe /warn:4 /warnaserror+ /checked+ /reference:System.Security.dll /reference:System.Web.Extensions.dll /reference:System.Xml.dll "/out:$exe" @fontes
if($LASTEXITCODE -ne 0){throw 'Compilação do ensaio falhou.'}
$etapas=@(foreach($fase in 'inicio','retomada','conferencia'){
 $result=& $exe $PSScriptRoot $session $fase
 if($LASTEXITCODE -ne 0 -or $result -notmatch "^$fase (\d+) (\d+) (\d+) (\d+)$"){throw "Falha na etapa $fase"}
 [pscustomobject]@{fase=$fase;processo=[int]$Matches[1];testes=[int]$Matches[2];registros=[int]$Matches[3];pendentes=[int]$Matches[4]}
})
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$fontes+=@($PSCommandPath,"$PSScriptRoot\metas.json","$root\Server season 20.2-3\Data\Move\MapAttribute.xml","$root\Server season 20.2-3\Data\MuQuest\MUQuest.xml")
Get-FileHash -LiteralPath $fontes -Algorithm SHA256 | Select-Object @{Name='Fonte';Expression={[IO.Path]::GetFileName($_.Path)}},Hash | Export-Csv -LiteralPath "$dir\fontes.csv" -Encoding UTF8 -NoTypeInformation
$r=[ordered]@{ambiente='homologacao';sessao=$session;etapas=$etapas;testes=($etapas|Measure-Object testes -Sum).Sum;sql=$false;jogo=$false;premioReal=$false}
$texto=ConvertTo-Json -InputObject $r -Depth 6
[IO.File]::WriteAllText("$dir\resultado.json",$texto,[Text.UTF8Encoding]::new($false))
$texto
