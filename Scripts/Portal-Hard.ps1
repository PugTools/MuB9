#requires -Version 5.1
param([switch]$SemNavegador)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$base=Join-Path $root 'PortalLocal'
$exe=Join-Path $base 'PortalHard.exe'
function Get-LocalHardAddress {
 $file=Join-Path $base 'instancia-hard.txt'
 if(!(Test-Path -LiteralPath $file)){return}
 if([IO.File]::ReadAllText($file) -notmatch '^(\d+) (\d+)$'){return}
 $idPortal=[int]$Matches[1];$porta=[int]$Matches[2]
 $pr=Get-Process -Id $idPortal -ErrorAction SilentlyContinue
 if(!$pr -or $pr.Path -ne $exe){return}
 $listeners=@(Get-NetTCPConnection -OwningProcess $idPortal -State Listen -ErrorAction SilentlyContinue)
 if($listeners.Count -ne 1 -or $listeners[0].LocalAddress -ne '127.0.0.1' -or $listeners[0].LocalPort -ne $porta){return}
 "http://127.0.0.1:$porta/"
}
# Uma atualizacao diaria do calendario no primeiro acesso. Nenhum servico agendado.
try {
 & (Join-Path $root 'Hard\Eventos\Exportar-Agenda.ps1') -SeNecessario | Out-Null
} catch {
 Write-Warning 'A agenda nao foi atualizada. Confira as datas exibidas no portal.'
}
$url=Get-LocalHardAddress
if(!$url){
 if(!(Test-Path -LiteralPath $exe)){throw 'Compile o portal com Scripts\Montar-Portal.ps1'}
 $pr=Start-Process -FilePath $exe -WorkingDirectory $base -WindowStyle Hidden -PassThru
 $limit=[datetime]::UtcNow.AddSeconds(15)
 do{Start-Sleep -Milliseconds 350;$url=Get-LocalHardAddress}until($url -or $pr.HasExited -or [datetime]::UtcNow -gt $limit)
}
if(!$url){throw 'Portal local indisponivel'}
Write-Output $url
if(!$SemNavegador){Start-Process -FilePath $url}
