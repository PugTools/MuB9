#requires -Version 5.1
[CmdletBinding()]
param([Parameter(Mandatory=$true)][ValidatePattern('\A[0-9a-fA-F]{64}\z')][string]$Sha256)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Net.Http
$base=Join-Path (Split-Path -Parent $PSScriptRoot) 'PortalLocal'
$exe=Join-Path $base 'PortalTeste.exe'
$flag=Join-Path $base 'instancia-teste.txt'
$rotas=@('/hard.css','/hard.js','/api/comandos')
$mime=@{'/hard.css'='text/css';'/hard.js'='text/javascript';'/api/comandos'='application/json'}
$referencia=@{}
$medidas=[Collections.Generic.List[object]]::new()
$processo=$null
$cliente=$null
$origem=$null
$nonce=$null
$porta=0
$encerrado=$false

function Confirmar-PortalTeste {
 if(!$processo -or $processo.HasExited){throw 'O PortalTeste iniciado aqui terminou.'}
 $processo.Refresh()
 $imagem=$processo.MainModule.FileName
 if($imagem -ine $exe -or $processo.ProcessName -ine 'PortalTeste' -or
    (Get-FileHash -LiteralPath $imagem -Algorithm SHA256).Hash -ine $Sha256){
  throw 'Caminho ou hash divergente no processo de teste.'
 }
 # Nunca aceitar escuta em 0.0.0.0, IPv6, outro processo ou porta de outro servidor.
 $escutas=@(Get-NetTCPConnection -State Listen -ErrorAction Stop | Where-Object {$_.OwningProcess -eq $processo.Id})
 if($escutas.Count -ne 1 -or $escutas[0].LocalAddress -cne '127.0.0.1' -or
   [int]$escutas[0].LocalPort -ne $porta -or $processo.HasExited){
  throw 'Não foi possível confirmar o único listener local da instância isolada.'
 }
}
function Ler-ChaveLocal {
 $r=$cliente.GetAsync('/').GetAwaiter().GetResult()
 try {
  $texto=$r.Content.ReadAsStringAsync().GetAwaiter().GetResult()
  if([int]$r.StatusCode -ne 200 -or $r.RequestMessage.RequestUri.AbsoluteUri -cne ($origem+'/') -or
    !($texto -cmatch 'name="portal" content="([a-f0-9]{32})"')){throw 'Resposta de inicialização inválida.'}
  return $Matches[1]
 }finally{$r.Dispose()}
}
function Medir-RodadaPortal([int]$Rodada) {
 Confirmar-PortalTeste
 $pendentes=[Collections.Generic.List[object]]::new()
 # O limite independe de entrada externa. A próxima rodada só começa após a anterior.
 for($j=0;$j -lt 4;$j++){
  if($processo.HasExited){throw 'O PortalTeste saiu antes da medição.'}
  $rota=$rotas[($Rodada*4+$j)%3]
  $relogio=[Diagnostics.Stopwatch]::StartNew()
  $tarefa=$cliente.GetAsync($rota)
  $pendentes.Add([pscustomobject]@{Rota=$rota;Tempo=$relogio;Tarefa=$tarefa})
 }
 # Marcar a conclusão de cada resposta antes de validar o conteúdo da rodada.
 $prontas=[Collections.Generic.List[object]]::new()
 while($pendentes.Count -gt 0) {
  $tarefas=[Threading.Tasks.Task[]]$pendentes.Tarefa
  $indice=[Threading.Tasks.Task]::WaitAny($tarefas)
  $entrada=$pendentes[$indice]
  $entrada.Tempo.Stop()
  $prontas.Add($entrada)
  $pendentes.RemoveAt($indice)
 }
 foreach($entrada in $prontas) {
  $rota=$entrada.Rota
  $status=0
  $falha=$null
  $r=$null
  $tamanho=0
  try {
   $r=$entrada.Tarefa.GetAwaiter().GetResult()
   $status=[int]$r.StatusCode
   $bytes=$r.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
   $tamanho=$bytes.Length
   if($r.RequestMessage.RequestUri.AbsoluteUri -cne ($origem+$rota)){$falha='endereco'}
   elseif($status -ne 200){$falha='http'}
   elseif($r.Content.Headers.ContentType.MediaType -cne $mime[$rota]){$falha='tipo'}
   elseif(!$tamanho -or $tamanho -ne $r.Content.Headers.ContentLength){$falha='tamanho'}
   else {
    $sha=[Security.Cryptography.SHA256]::Create()
    try{$resumo=[BitConverter]::ToString($sha.ComputeHash($bytes))}finally{$sha.Dispose()}
    if(!$referencia.ContainsKey($rota)){$referencia[$rota]=$resumo}
    elseif($referencia[$rota] -cne $resumo){$falha='conteudo_alterado'}
   }
  }catch{$falha=$_.Exception.GetBaseException().GetType().Name}
  finally{if($r){$r.Dispose()}}
  $medidas.Add([pscustomobject]@{rodada=$Rodada+1;rota=$rota;ms=$entrada.Tempo.Elapsed.TotalMilliseconds;
      http=$status;bytes=$tamanho;erro=$falha})
 }
}
function Resumir-RodadaPortal([object[]]$Linhas,[string]$Nome) {
 $tempos=@($Linhas|Where-Object {!$_.erro}|ForEach-Object {$_.ms}|Sort-Object)
 $q=$tempos.Count
 [pscustomobject]@{rota=$Nome;leituras=$Linhas.Count;sucessos=$q;erros=($Linhas.Count - $q);
  p50ms=$(if($q){[Math]::Round($tempos[([int][Math]::Ceiling(0.50*$q) - 1)],2)});
  p95ms=$(if($q){[Math]::Round($tempos[([int][Math]::Ceiling(0.95*$q) - 1)],2)});
  maximoMs=$(if($q){[Math]::Round($tempos[($q - 1)],2)})
 }
}
if(Get-Process -Name PortalTeste -ErrorAction SilentlyContinue){throw 'O PortalTeste já está em uso. Nenhuma carga foi enviada.'}
foreach($alvo in @($base,$exe,$flag)){
 if((Test-Path -LiteralPath $alvo) -and ([IO.File]::GetAttributes($alvo) -band [IO.FileAttributes]::ReparsePoint)){
  throw 'O caminho do laboratório está redirecionado.'
 }
}
# Impedir trocas entre a verificação de hash e a saída da instância.
$arquivo=[IO.File]::Open($exe,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
try{
 if((Get-FileHash -InputStream $arquivo -Algorithm SHA256).Hash -ine $Sha256){throw 'SHA-256 diferente da compilação indicada.'}
 $asm=[Reflection.Assembly]::ReflectionOnlyLoad([IO.File]::ReadAllBytes($exe))
 if($asm.GetName().Name -cne 'PortalTeste' -or !$asm.GetType('TestePortal')){
  throw 'Falta a identidade do executável de homologação.'
 }
 $handler=[Net.Http.HttpClientHandler]::new()
 $handler.UseProxy=$false
 $handler.AllowAutoRedirect=$false
 $handler.UseCookies=$false
 $handler.UseDefaultCredentials=$false
 $cliente=[Net.Http.HttpClient]::new($handler,$true)
 $cliente.Timeout=[TimeSpan]::FromSeconds(5)
 $cliente.MaxResponseContentBufferSize=4194304
 $cliente.DefaultRequestHeaders.ExpectContinue=$false
 $cliente.DefaultRequestHeaders.ConnectionClose=$true
 $processo=Start-Process -FilePath $exe -WorkingDirectory $base -WindowStyle Hidden -PassThru
 try{
  for($i=0;$i -lt 100 -and !$processo.HasExited;$i++){
   if([IO.File]::Exists($flag)){
    try{$inst=[IO.File]::ReadAllText($flag).Trim()}catch [IO.IOException]{$inst=''}
    if($inst -cmatch '\A([0-9]{1,10}) ([0-9]{1,5})\z' -and [long]$Matches[1] -eq $processo.Id){
     $porta=[int]$Matches[2]
     break
    }
   }
   Start-Sleep -Milliseconds 100
  }
  if($porta -lt 1 -or $porta -gt 65535){throw 'A instância isolada não informou uma porta válida.'}
  Confirmar-PortalTeste
  $origem='http://127.0.0.1:'+$porta
  $cliente.BaseAddress=[uri]$origem
  $cliente.DefaultRequestHeaders.Add('Origin',$origem)
  # Apenas o ServicePoint desse endereço, sem alterar limites globais.
  $ponto=[Net.ServicePointManager]::FindServicePoint($cliente.BaseAddress,$null)
  $ponto.ConnectionLimit=4
  $nonce=Ler-ChaveLocal
  for($i=0;$i -lt 6;$i++){
   if($i){Start-Sleep -Milliseconds 150}
   Medir-RodadaPortal $i
   if(@($medidas|Where-Object {$_.erro}).Count -ge 4){break}
  }
 }finally{
  # Se a sinalização falhar depois da abertura do socket, permita somente
  # o fechamento normal do processo comprovadamente iniciado pelo roteiro.
  if(!$processo.HasExited -and !$origem){
   $soTeste=@(Get-NetTCPConnection -State Listen -ErrorAction Stop|Where-Object {$_.OwningProcess -eq $processo.Id})
   if($soTeste.Count -eq 1 -and $soTeste[0].LocalAddress -ceq '127.0.0.1'){
    $porta=[int]$soTeste[0].LocalPort
    Confirmar-PortalTeste
    $origem='http://127.0.0.1:'+$porta
    $cliente.BaseAddress=[uri]$origem
    $cliente.DefaultRequestHeaders.Add('Origin',$origem)
   }
  }
  if(!$processo.HasExited -and $origem){
   Confirmar-PortalTeste
   if(!$nonce){$nonce=Ler-ChaveLocal}
   $cliente.DefaultRequestHeaders.Add('X-Portal',$nonce)
   $corpo=[Net.Http.StringContent]::new('encerrar')
   $saida=$null
   try{
    $saida=$cliente.PostAsync('/encerrar',$corpo).GetAwaiter().GetResult()
    if([int]$saida.StatusCode -ne 200 -or !$processo.WaitForExit(5000) -or $processo.ExitCode -ne 0){
     throw 'O PortalTeste não confirmou encerramento normal.'
    }
    $encerrado=$true
   }finally{if($saida){$saida.Dispose()};$corpo.Dispose()}
  }
  if(!$encerrado -and !$processo.HasExited){Write-Warning 'Sem confirmação de identidade. Nenhum processo foi forçado a fechar.'}
 }
}finally{
 if($cliente){$cliente.Dispose()}
 if($processo){$processo.Dispose()}
 $arquivo.Dispose()
}
$geral=Resumir-RodadaPortal ($medidas.ToArray()) 'total'
$detalhes=foreach($rota in $rotas){
 Resumir-RodadaPortal @($medidas|Where-Object {$_.rota -ceq $rota}) $rota
}
[pscustomobject]@{
 ambiente='PortalTeste';sha256=$Sha256;limiteSimultaneo=4;encerramentoNormal=$encerrado;
 total=$geral;porRota=@($detalhes);falhas=@($medidas|Where-Object {$_.erro})
}|ConvertTo-Json -Depth 5
if(!$encerrado -or $geral.erros -or $geral.leituras -ne 24){throw 'A rodada isolada terminou com falhas.'}
