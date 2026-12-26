#requires -Version 5.1
param([switch]$SemBackup)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$base=Join-Path $root 'PortalLocal'
$lab=Join-Path $root 'Hard\laboratorio-dados'
if(Get-Process -Name PortalTeste -ErrorAction SilentlyContinue){throw 'Homologacao em uso.'}
& "$PSScriptRoot\Montar-Portal.ps1" -Teste -SemBackup:$SemBackup
$exe=Join-Path $base 'PortalTeste.exe'
$proc=Start-Process -FilePath $exe -WorkingDirectory $base -WindowStyle Hidden -PassThru
$flag=Join-Path $base 'instancia-teste.txt'
for($i=0;$i -lt 100;$i++){
 if(Test-Path -LiteralPath $flag){
  $inst=[IO.File]::ReadAllText($flag).Trim().Split(' ')
  if([int]$inst[0] -eq $proc.Id){break}
 }
 Start-Sleep -Milliseconds 100
}
if($i -ge 100 -or $proc.HasExited){throw 'PortalTeste indisponivel.'}
$origin="http://127.0.0.1:$($inst[1])"
$session=New-Object Microsoft.PowerShell.Commands.WebRequestSession
$head=@{Origin=$origin}
$script:total=0
function Testar-Resposta([string]$route,[int]$code=200,[string]$body=''){
 $argsHttp=@{UseBasicParsing=$true;Uri=$origin+$route;Headers=$head;TimeoutSec=20;WebSession=$session;MaximumRedirection=0}
 if($body){$argsHttp.Method='POST'; $argsHttp.Body=[Text.Encoding]::UTF8.GetBytes($body); $argsHttp.ContentType='text/plain'}
 $answer=''
 try{$r=Invoke-WebRequest @argsHttp;$status=[int]$r.StatusCode;$answer=$r.Content}
 catch{if(!$_.Exception.Response){throw};$status=[int]$_.Exception.Response.StatusCode}
 if($code -ne $status){throw "$route esperado $code observado $status"}
 $script:total++
 return $answer
}
$main=Testar-Resposta '/'
if($main -notmatch 'name="portal" content="([a-f0-9]{32})"'){throw 'Falta chave da pagina'}
$nonce=$Matches[1]
try{
 [void](Testar-Resposta '/api/entrar' 403 'sem-token')
 $head['X-Portal']=$nonce
 $head.Origin='http://localhost'
 [void](Testar-Resposta '/api/entrar' 403 'origem-invalida')
 $head.Origin=$origin
 foreach($route in '/cadastro','/portal.css','/portal.js','/hard.css','/hard.js','/api/status','/api/downloads','/api/agenda','/api/taxas','/api/atlas','/api/chaos','/api/regras','/api/classes','/api/comandos','/api/publicacoes'){
  if(!(Testar-Resposta $route)){throw "Sem dados em $route"}
 }
 $bundle=Testar-Resposta '/hard.js'
 foreach($pagina in 'mercado','senhaConta','resetConta','metasConta','joiasConta','medalhasConta','extratoZen'){
  if(!$bundle.Contains("async function $pagina(")){throw "Módulo ausente no portal $pagina"}
 }
 $mural=Testar-Resposta '/api/mercado'|ConvertFrom-Json
 if(!$mural.historicoIsolado -or @($mural.historico).Count){throw 'Historico do mercado'}
 if(!$mural.indisponivel){throw 'Mercado ligado no laboratório'}
 foreach($privada in 'resetconta','senha','ofertas','metasconta','joiasconta','medalhas','extratozen','vippix','pedidospix','gestaopix','central'){
  [void](Testar-Resposta ('/api/'+$privada) 401)
 }
 foreach($privada in 'senha','oferta'){
  [void](Testar-Resposta ('/api/'+$privada) 401 'isolado')
 }
 $regras=Testar-Resposta '/api/regras'|ConvertFrom-Json
 if($regras.pagamentos -or ($regras.vip.nome -join '/') -ne 'Free/Ouro/Diamante' -or ($regras.lojaGP.nome -join '/') -match 'Platina|Bronze|Prata' -or ($regras.faixasJogo -join '/') -ne 'Free/Reservada/Ouro/Diamante'){throw 'Vitrine VIP inconsistente'}
 [void](Testar-Resposta '/api/vip' 404)
 foreach($classe in 'nivel','resets','xp','pk','gens','duelo','castelo','blood','devil','chaos','illusion','guild'){
  [void](Testar-Resposta "/api/ranking/$classe")
 }
 [void](Testar-Resposta '/api/ranking/privado' 404)
 foreach($rota in 'nivel/geral/DW','pve/dia','xpcaca/semana/AL','bombas/mes','labirinto/geral','desafios','desafios/dia','desafios/semana/DW','desafios/mes'){
  [void](Testar-Resposta ("/api/ranking/"+$rota))
 }
 foreach($rota in 'nivel/dia','pve/mes/XX','guild/geral/AL','desafios/ano','desafios/dia/XX'){
  [void](Testar-Resposta ("/api/ranking/"+$rota) 404)
 }
 [void](Testar-Resposta '/api/painel' 401)
 [void](Testar-Resposta '/api/admin' 401)
 [void](Testar-Resposta '/api/vippix' 401 'consultar')
 $usuario='t'+[guid]::NewGuid().ToString('N').Substring(0,8)
 $senha=[guid]::NewGuid().ToString('N').Substring(0,10)
 $criar="$usuario`n$senha`n$senha`n$(Get-Random -Minimum 1000000 -Maximum 9999999)"
 $login="$usuario`n$senha`n"
 [void](Testar-Resposta '/cadastro' 400 'campos-invalidos')
 [void](Testar-Resposta '/cadastro' 200 $criar)
 [void](Testar-Resposta '/cadastro' 429 $criar)
 Start-Sleep -Milliseconds 2100
 [void](Testar-Resposta '/cadastro' 409 $criar)
 [void](Testar-Resposta '/api/entrar' 401 "$usuario`n$usuario`n")
 [void](Testar-Resposta '/api/entrar' 200 $login)
 $painel=Testar-Resposta '/api/painel'|ConvertFrom-Json
 if($painel.vip.nome -ne 'Free' -or $painel.vip.aviso -or $painel.vip.validade -or $painel.conta.PSObject.Properties.Name -contains 'codigo' -or $painel.historicoVip.Count){throw 'Dados da conta Free'}
 if($painel.login -ne $usuario -or $painel.admin){throw 'Conta da sessao'}
 [void](Testar-Resposta '/api/admin' 403)
 [void](Testar-Resposta '/api/gestaopix' 403)
 $central=Testar-Resposta '/api/central'|ConvertFrom-Json
 if($central.ativo -or !$central.teste){throw 'Central deve ficar isolada.'}
 $refCentral=[guid]::NewGuid().ToString('N')
 [void](Testar-Resposta '/api/central' 403 (@('premiar',$refCentral,'','LabB',10,'boss',0,'teste','confirmo') -join [char]10))
 [void](Testar-Resposta '/api/central' 400 (@('executar',$refCentral,'','LabB',10,'auto',0,'','confirmo') -join [char]10))
 [void](Testar-Resposta '/api/central' 409 (@('programar',$refCentral,'','LabB',1000000,'auto',0,'','confirmo') -join [char]10))
 if(@((Testar-Resposta '/api/pedidospix'|ConvertFrom-Json).pedidos).Count){throw 'Histórico inicial não está vazio'}
 $pix=Testar-Resposta '/api/vippix'|ConvertFrom-Json
 if(!$pix.teste -or !$pix.ativo -or $pix.dias -ne 30 -or $pix.pedido -or $pix.chave -ne 'inicio'){throw 'Simulador Pix indisponível'}
 $gerar=@('criar','Ouro','simulacao@example.invalid','SIMULACAO','5990','inicio') -join [char]10
 [void](Testar-Resposta '/api/vippix' 400 ($gerar.Replace('5990','1')))
 $p=Testar-Resposta '/api/vippix' 200 $gerar|ConvertFrom-Json
 if($p.pedido.estado -ne 'pendente'){throw 'Pedido simulado inválido'}
 [void](Testar-Resposta '/api/vippix' 409 $gerar)
 foreach($etapa in 1,2){
   $p=Testar-Resposta '/api/vippix' 200 'consultar'|ConvertFrom-Json
   if($p.pedido.estado -ne 'entregue' -or $p.pedido.centavos -ne 5990){throw 'Entrega não confirmada'}
 }
 [void](Testar-Resposta '/api/vippix' 409 $gerar)
 $subir=@('criar','Diamante','simulacao@example.invalid','SIMULACAO','14990',$p.chave) -join [char]10
 [void](Testar-Resposta '/api/vippix' 200 $subir)
 $p=Testar-Resposta '/api/vippix' 200 'consultar'|ConvertFrom-Json
 if($p.pedido.estado -ne 'entregue' -or $p.pedido.plano -ne 'Diamante'){throw 'Upgrade inválido'}
 [void](Testar-Resposta '/api/vippix' 409 ($gerar.Replace('inicio',$p.chave)))
 $jsonPix=Testar-Resposta '/api/pedidospix'
 $hp=$jsonPix|ConvertFrom-Json
 if($hp.entregues -ne 2 -or $hp.valorEntregue -ne 20980 -or $hp.pedidos.Count -ne 2 -or $hp.erros -or !$hp.teste -or $jsonPix -match 'simulacao@|"(token|copia|cpf|qr|usuario|pagamento|recebedor|titular)"'){throw 'Extrato Pix incorreto ou com dado privado'}
 $troca=Testar-Resposta '/api/senha'|ConvertFrom-Json
 $reset=Testar-Resposta '/api/resetconta'|ConvertFrom-Json
 $metas=Testar-Resposta '/api/metasconta'|ConvertFrom-Json
 $joias=Testar-Resposta '/api/joiasconta'|ConvertFrom-Json
 $medalhas=Testar-Resposta '/api/medalhas'|ConvertFrom-Json
 $extrato=Testar-Resposta '/api/extratozen'|ConvertFrom-Json
 if(!$medalhas.teste -or @($medalhas.historico).Count -or !$extrato.teste -or $extrato.estado -ne 'homologacao'){throw 'Extrato ou medalhas fora do laboratorio'}
 if(!$metas.teste -or $metas.credito -or $metas.metas.Count -ne 4 -or $metas.personagens.Count -or !$joias.teste -or $joias.personagens.Count){throw 'Dados privados inesperados no laboratório'}
 $loja=Testar-Resposta '/api/ofertas'|ConvertFrom-Json
 if($troca.disponivel -or $troca.login -ne $usuario -or !$reset.teste -or $reset.execucao -or !$loja.indisponivel){throw 'Perfil de homologação divergente'}
 foreach($privada in 'senha','oferta'){
  [void](Testar-Resposta ('/api/'+$privada) 403 'isolado')
 }
 $post="novo`nTeste $usuario`nTexto restrito ao laboratorio.`nWiki`nsim"
 [void](Testar-Resposta '/api/publicar' 403 $post)
 $ticket="Suporte`nValidacao`nConferencia local $usuario"
 [void](Testar-Resposta '/api/chamado' 200 $ticket)
 [void](Testar-Resposta '/api/chamado' 409 $ticket)
 $item=(Testar-Resposta '/api/painel'|ConvertFrom-Json).chamados[0]
 if(!$item.Id){throw 'Chamado nao persistido'}
 [void](Testar-Resposta '/api/sair' 200 'sair')
 [void](Testar-Resposta '/api/painel' 401)
 Add-Type -AssemblyName System.Security
 $code=[guid]::NewGuid().ToString('N')
 $hasher=[Security.Cryptography.SHA256]::Create()
 $hash=[BitConverter]::ToString($hasher.ComputeHash([Text.Encoding]::ASCII.GetBytes($code)))
 $hasher.Dispose()
 $permit=[Text.Encoding]::UTF8.GetBytes("$usuario|$([datetime]::UtcNow.AddMinutes(2).Ticks)|$hash")
 $token=[Security.Cryptography.ProtectedData]::Protect($permit,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
 $file=Join-Path $lab 'autorizacao.bin'
 if(Test-Path -LiteralPath $file){[IO.File]::Move($file,(Join-Path $lab ('expirado-'+[guid]::NewGuid().ToString('N')+'.bin')))}
 [IO.File]::WriteAllBytes($file,$token)
 [void](Testar-Resposta '/api/entrar' 200 ($login+$code))
 [void](Testar-Resposta '/api/admin')
 $gestao=Testar-Resposta '/api/gestaopix'|ConvertFrom-Json
 if($gestao.entregues -ne 2 -or $gestao.valorEntregue -ne 20980 -or $gestao.pendentes -ne 0 -or $gestao.pedidos.Count -ne 2){throw 'Totais da gestão Pix'}
 [void](Testar-Resposta '/api/publicar' 200 $post)
 [void](Testar-Resposta '/api/resposta' 200 "$($item.Id)`nEncerrado`nTeste confirmado.")
 $admin=Testar-Resposta '/api/admin' | ConvertFrom-Json
 if(($admin.faixasVip -join '/') -ne ($regras.faixasJogo -join '/') -or @($admin.vigencias|Where-Object {$_.PSObject.Properties.Name -contains 'login' -or $_.avisos -gt $_.contas}).Count){throw 'Painel de vigencias'}
 if($admin.PSObject.Properties.Name -notcontains 'saldos' -or $null -eq $admin.saldos -or $admin.saldos.Count -gt 35){throw 'Historico de Zen ausente ou muito longo'}
 $ultimaData=''
 $zona=[TimeZoneInfo]::FindSystemTimeZoneById('E. South America Standard Time')
 foreach($saldo in $admin.saldos){
   if(($saldo.PSObject.Properties.Name|Sort-Object) -join ',' -ne 'baus,contas,extras,personagens,total,utc'){throw 'Campos nao permitidos no historico'}
   foreach($campo in 'baus','contas','extras','personagens','total'){
     if($saldo.$campo -isnot [string] -or $saldo.$campo -notmatch '^[0-9]+$'){throw 'Valor fora do formato sem perda de precisao'}
   }
   if(([decimal]$saldo.personagens+[decimal]$saldo.baus+[decimal]$saldo.extras) -ne [decimal]$saldo.total){throw 'Total de Zen divergente'}
   $dataLocal=[TimeZoneInfo]::ConvertTime([DateTimeOffset]::Parse($saldo.utc),$zona).ToString('yyyyMMdd')
   if($dataLocal -le $ultimaData){throw 'Ordem ou duplicacao do historico de Zen'}
   $ultimaData=$dataLocal
 }
 "$($admin.saldos.Count) dia(s) no historico de Zen. Totais e campos permitidos verificados."
 if($admin.historico.Count -lt 2 -or $admin.historico[0].Id -ne $item.Id -or $admin.historico[1].Operador -ne $usuario){throw 'Historico administrativo'}
 if((Testar-Resposta '/api/publicacoes') -notmatch $usuario){throw 'Publicacao'}
 [void](Testar-Resposta '/api/sair' 200 'sair')
 [void](Testar-Resposta '/api/entrar' 403 ($login+$code))
 [void](Testar-Resposta '/api/admin' 401)
 $outra='u'+[guid]::NewGuid().ToString('N').Substring(0,8)
 $outraSenha=[guid]::NewGuid().ToString('N').Substring(0,10)
 Start-Sleep -Milliseconds 2100
 [void](Testar-Resposta '/cadastro' 200 (@($outra,$outraSenha,$outraSenha,$(Get-Random -Minimum 1000000 -Maximum 9999999)) -join [char]10))
 [void](Testar-Resposta '/api/entrar' 200 (@($outra,$outraSenha,'') -join [char]10))
 $alheio=Testar-Resposta '/api/pedidospix'|ConvertFrom-Json
 if($alheio.pedidos.Count -ne 0 -or $alheio.valorEntregue -ne 0 -or $alheio.entregues -ne 0){throw 'Falha de isolamento do histórico Pix'}
 [void](Testar-Resposta '/api/gestaopix' 403)
 [void](Testar-Resposta '/api/sair' 200 'sair')
 "$script:total respostas HTTP validadas. Contas apenas em memoria. Ranking e totais por SELECT."
} finally {
 $head.Origin=$origin
 $head['X-Portal']=$nonce
 if(!$proc.HasExited){[void](Testar-Resposta '/encerrar' 200 'encerrar');[void]$proc.WaitForExit(5000)}
}
