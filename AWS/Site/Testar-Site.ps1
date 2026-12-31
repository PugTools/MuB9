#requires -Version 5.1
# Somente leitura. Nao enviar senhas, nao criar jogadores e nao solicitar o ZIP inteiro.
param([string]$Manifest)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Net.Http
$baseUrl='https://3.136.153.127'
$handler=[Net.Http.HttpClientHandler]::new()
$handler.AllowAutoRedirect=$false
$handler.UseCookies=$false
$http=[Net.Http.HttpClient]::new($handler)
$http.Timeout=[TimeSpan]::FromSeconds(18)
function Read-SiteB9([string]$url,[int]$code,[string]$content=''){
    $resp=$http.GetAsync($url,[Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
    try{
        if([int]$resp.StatusCode -ne $code){throw "HTTP $([int]$resp.StatusCode) em $url"}
        if($code -eq 308 -and $resp.Headers.Location.AbsoluteUri -cne "$baseUrl/"){throw 'Redirecionamento incorreto'}
        $body=$resp.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        if(!$body.Contains($content)){throw "Conteudo inesperado em $url"}
        Write-Host "$code $url"
        return $body
    }finally{$resp.Dispose()}
}
try{
    if($Manifest){
        $expected=Get-Content -Raw -LiteralPath $Manifest | ConvertFrom-Json
        $sha=[Security.Cryptography.SHA256]::Create()
        try{
            foreach($file in 'index.html','cadastro.html','arte2.jpg','arte3.jpg','hard.css','portal.css','portal.js','hard.js'){
                $path=switch($file){'index.html'{'/'} 'cadastro.html'{'/cadastro'} default{"/$file"}}
                $data=$http.GetByteArrayAsync($baseUrl+$path).GetAwaiter().GetResult()
                $hash=[BitConverter]::ToString($sha.ComputeHash($data)).Replace('-','')
                if($hash -cne $expected.$file){throw "Arquivo divergente $file"}
                Write-Host "SHA-256 OK $file"
            }
        }finally{$sha.Dispose()}
    }
    $null=Read-SiteB9 'http://3.136.153.127/' 308
    $null=Read-SiteB9 "$baseUrl/" 200 'MU B9'
    $null=Read-SiteB9 "$baseUrl/cadastro" 200 'Criar conta'
    $null=Read-SiteB9 "$baseUrl/portal.js" 200 "send('/cadastro'"
    $app=Read-SiteB9 "$baseUrl/hard.js" 200 'MU-B9-S20.2-3-PTBR-Brasil.zip'
    if(!$app.Contains('2CB41FC99F7AF804057E9C38A1145D48C2A3EEB88A93842443C5805EE2704877')){throw 'Versao incorreta do cliente no site'}
    $patch=[regex]::Match($app,'href="data:application/zip;base64,([A-Za-z0-9+/=]+)" download="MU-B9-Eclipse-S20\.2-3\.zip"')
    if(!$patch.Success){throw 'Falta o download do patch Eclipse'}
    $sha=[Security.Cryptography.SHA256]::Create()
    try{
        $hash=[BitConverter]::ToString($sha.ComputeHash([Convert]::FromBase64String($patch.Groups[1].Value))).Replace('-','')
        if($hash -ne 'DDF405481572C1B2C3F583C3852962C8BDF572D4125FFB99BC868DCBB3B8A0BD'){throw 'Patch Eclipse divergente'}
        Write-Host 'SHA-256 OK patch Eclipse'
    }finally{$sha.Dispose()}
    if($app.Contains('/encerrar') -or $app.Contains('127.0.0.1')){throw 'Interface local incorreta'}
    foreach($fn in 'inicioB9','baixarB9','entrarB9','playerNavB9','planosB9'){
        if(!$app.Contains("function $fn(")){throw "Falta o modulo $fn"}
    }
    $s=Read-SiteB9 "$baseUrl/api/status" 200 | ConvertFrom-Json
    if(!$s.sql -or !$s.jogo -or !$s.mundoCS -or $s.teste){throw 'Verifique PortalHard, SQL e os mundos na AWS'}
    $null=Read-SiteB9 "$baseUrl/api/ranking/nivel" 200
    $null=Read-SiteB9 "$baseUrl/api/painel" 401
    $null=Read-SiteB9 "$baseUrl/api/central" 401
    foreach($key in 'api/admin','api/operacao','api/gestaopix','encerrar','gateway.txt'){
        $null=Read-SiteB9 "$baseUrl/$key" 404
    }
    $http.DefaultRequestHeaders.Range=[Net.Http.Headers.RangeHeaderValue]::new(0,3)
    $zip=$http.GetAsync("$baseUrl/baixar/cliente",[Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
    try{
        if([int]$zip.StatusCode -ne 206 -or $zip.Content.Headers.ContentLength -ne 4 -or $zip.Content.Headers.ContentRange.Length -ne 2113721876){throw 'Download parcial incorreto'}
        if([BitConverter]::ToString($zip.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()) -ne '50-4B-03-04'){throw 'ZIP invalido'}
        '206 Cliente ZIP, tamanho e cabecalho OK'
    }finally{$zip.Dispose()}
}finally{$http.Dispose()}

