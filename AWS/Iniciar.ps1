#requires -Version 5.1
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
if($PSScriptRoot -ine 'C:\MuB9' -or (Get-CimInstance Win32_OperatingSystem).ProductType -ne 3 -or (Get-Content 'C:\ProgramData\MuB9-Deploy\origem.txt' -Raw).Trim() -ne 'MU-B9-WIN2022-OHIO'){throw 'Somente na AWS'}
& "$PSScriptRoot\Scripts\Configurar-ODBC.ps1"
$manager=Get-Content -LiteralPath "$PSScriptRoot\Scripts\processes.json" -Raw -Encoding UTF8|ConvertFrom-Json
$ports=@(55960,55981,55970,44405,55980,55901,55919)
if($manager.Count -ne 7){throw 'Lista incorreta'}
& "$PSScriptRoot\Jogo.ps1"
for($i=0;$i -lt 7;$i++){
    $exe=$manager[$i].path
    $port=$ports[$i]
    $folder=Split-Path $exe -Parent
    $existing=@(Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($exe)) -ErrorAction SilentlyContinue|Where-Object Path -eq $exe)
    if($existing.Count -gt 1){throw "Processo duplicado em $folder"}
    if($existing.Count -eq 1){$app=$existing[0]}else{
        if(Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue){throw "Porta $port em uso por outro programa"}
        $app=Start-Process -FilePath $exe -WorkingDirectory $folder -PassThru -WindowStyle Minimized
        Start-Sleep -Milliseconds $manager[$i].delayMs
    }
    $deadline=[DateTime]::UtcNow.AddSeconds(160)
    do{
        if($app.HasExited){throw "Processo encerrado em $folder"}
        $socket=Get-NetTCPConnection -State Listen -OwningProcess $app.Id -LocalPort $port -ErrorAction SilentlyContinue
        if($socket){break}
        Start-Sleep -Milliseconds 850
    }while([DateTime]::UtcNow -lt $deadline)
    if(!$socket){throw "Sem escuta TCP $port. Confira a janela e os logs do aplicativo."}
    Write-Host "$($manager[$i].name) TCP $port confirmado"
}
& "$PSScriptRoot\Scripts\Portal-Hard.ps1" -SemNavegador
Write-Host 'Servicos iniciados. Desconecte a sessao sem fazer logoff.'
