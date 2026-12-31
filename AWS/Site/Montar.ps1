#requires -Version 5.1
param(
    [string]$Destino="$env:LOCALAPPDATA\MuB9\AWS\Site20261227\PublicarB9",
    [string]$Cliente="$env:LOCALAPPDATA\MuB9\AWS\Cliente-3.136.153.127\MU B9"
)
$ErrorActionPreference='Stop'
$root=(Resolve-Path "$PSScriptRoot\..\..").Path
$hard=Join-Path $root 'Hard\Portal'
$base=Join-Path $root 'PortalLocal'
$www=Join-Path $Destino 'www'
[void][IO.Directory]::CreateDirectory($www)
function Write-StaticB9($file,$body){
    [IO.File]::WriteAllText((Join-Path $www $file),$body,[Text.UTF8Encoding]::new($false))
}
function Remove-BlockB9([string]$body,[string]$first,[string]$after){
    $i=$body.IndexOf($first,[StringComparison]::Ordinal)
    if($i -lt 0){throw "Falta $first"}
    $j=$body.IndexOf($after,$i,[StringComparison]::Ordinal)
    if($j -lt 0){throw "Falta $after"}
    $body.Remove($i,$j-$i)
}
$front=[IO.File]::ReadAllText("$PSScriptRoot\inicio.html")
Write-StaticB9 index.html $front
$js=[IO.File]::ReadAllText("$hard\hard.js")
$js=Remove-BlockB9 $js 'function postEditor(' 'async function privatePage('
$js=Remove-BlockB9 $js "  if(ctx.route==='admin'" '  const [classes,settings,config]='
$js=Remove-BlockB9 $js 'async function home(ctx)' 'const submit ='
$js=Remove-BlockB9 $js 'function login(target)' 'const attributes='
$js=Remove-BlockB9 $js 'async function downloads()' 'async function publications(ctx)'
$js=$js.Replace('inicio:home,','inicio:inicioB9,').Replace('itens,downloads,noticias:','itens,downloads:baixarB9,noticias:').Replace('return login(ctx.route)','return entrarB9(ctx.route)')
$js=Remove-BlockB9 $js '$(''#close'').onclick' 'function begin() {'
$js=Remove-BlockB9 $js '  if(location.hostname' "  optional('status')"
$js=Remove-BlockB9 $js "    if(action==='entrar' && args[2]" 'await navigate();'
$js=$js.Replace("value('codigo')","''").Replace('admin:privatePage,','').Replace('operacao:privatePage,','')
$js=$js -replace ',\.\.\.\(user\.admin\?.*?\:\{\}\)',''
$js=$js -replace '(?m)^\s*(?:if\(path===''/encerrar''|if\(action===''publicar''|if\(action===''resposta''|resposta:\[id|publicar:\[id).*$',''
$js=$js.Replace('Servidor local','Servidor').Replace('servidor local','servidor MU B9').Replace('Ambiente local','Cliente para Windows').Replace('concessão local','concessão').Replace('Histórico de concessões locais','Histórico de VIP')
$js=$js.Replace("link('vippix','Comprar ou renovar por Pix','btn')","link('central','Abrir Central Hard','btn')").Replace("link('vippix','Comprar VIP por Pix','btn')","link('planos','Consultar planos ativos','btn')")
$js=$js.Replace('Para comprar, acesse VIP por Pix.','Consulte os valores do servidor em Planos VIP. As compras estão fechadas.')
$js=$js.Replace('Banco de joias, extrato de compras, indicações e mercado ainda não estão integrados.','Use a Central Hard para consultar as operações disponíveis de joias e mercado.').Replace('Quais dados ainda não aparecem aqui?','Como consultar o baú e as joias?')
$js=$js.Replace("  optional('status').then(s=>{","  if(location.hash && location.hash!=='#inicio') optional('status').then(s=>{")
$modules='campanhas','progresso-conta','carteira','seguranca-conta','atividades','planejar','itens','mercado','senha-conta','reset-conta','metas-conta','joias-conta','desafios','extrato-zen','vip-pix','central'
$extra=foreach($m in $modules){[IO.File]::ReadAllText("$hard\$m.js")}
$js=$js.Replace('/* MODULOS_DO_PORTAL */',($extra -join [Environment]::NewLine))
$js=$js.Replace('playerNav(','playerNavB9(').Replace('return login(','return entrarB9(').Replace('Recibos do operador local','Recibos de Zen').Replace('em manutenção local','durante a manutenção do servidor').Replace('Voltar ao Pix','Ver planos').Replace('portal local','portal MU B9')
$js=$js.Replace('function begin() {',[IO.File]::ReadAllText("$PSScriptRoot\jogador.js")+[Environment]::NewLine+'function begin() {')
if($js -match '127\.0\.0\.1|/encerrar|Autorizar painel|Portal MU\.cmd|MODULOS_DO_PORTAL|function admin\(' -or !$js.Contains('MU-B9-S20.2-3-PTBR-Brasil.zip')){throw 'Revisar build da area de jogadores'}
$idioma=Join-Path $root 'Distribuicao\Patch-Idioma-B9-S20.2-3.zip'
if(!(Test-Path -LiteralPath $idioma)){throw 'Gere o patch de idioma antes de montar o site.'}
$js=$js.Replace('B9_IDIOMA_BASE64',[Convert]::ToBase64String([IO.File]::ReadAllBytes($idioma)))
$eclipse=Join-Path $root 'Distribuicao\Eclipse-B9\Patch\MU-B9-Eclipse-S20.2-3.zip'
if((Get-FileHash -LiteralPath $eclipse).Hash -ne 'DDF405481572C1B2C3F583C3852962C8BDF572D4125FFB99BC868DCBB3B8A0BD'){throw 'Verifique o patch Eclipse do cliente.'}
$js=$js.Replace('B9_ECLIPSE_BASE64',[Convert]::ToBase64String([IO.File]::ReadAllBytes($eclipse)))
$video=Join-Path $root 'Distribuicao\Video-MU-B9.zip'
$js=$js.Replace('B9_VIDEO_BASE64',[Convert]::ToBase64String([IO.File]::ReadAllBytes($video))).Replace('B9_VIDEO_HASH',(Get-FileHash $video).Hash)
Write-StaticB9 hard.js $js
$atlas=[Convert]::ToBase64String([IO.File]::ReadAllBytes("$PSScriptRoot\arte\atalhos.jpg"))
$css=[IO.File]::ReadAllText("$PSScriptRoot\jogador.css").Replace('ATLAS_B9_JPEG',$atlas)
Write-StaticB9 hard.css ([IO.File]::ReadAllText("$hard\hard.css")+[Environment]::NewLine+$css)
Copy-Item -LiteralPath "$Cliente\favicon.ico" -Destination $www
Copy-Item -LiteralPath "$PSScriptRoot\arte\coroa.jpg" -Destination "$www\arte2.jpg"
Copy-Item -LiteralPath "$PSScriptRoot\arte\maga.jpg" -Destination "$www\arte3.jpg"
$html=[IO.File]::ReadAllText("$base\index.html").Replace('{{NONCE}}','b9-jogador').Replace('MU Online · Portal local','MU B9 · Criar conta').Replace('MU <i>Online','MU <i>B9').Replace('127.0.0.1','<a href="/">MU B9</a>')
$html=$html.Replace('Seu acesso ao MU neste computador.','Uma conta para o portal e o jogo.').Replace('no banco local','no banco de dados')
$html=$html -replace '<li>Abra <strong>Jogar.*</li>','<li><a href="/#downloads">Baixe o cliente</a>, extraia o ZIP e abra <strong>1 - StartGame.exe</strong>.</li>'
$html=$html.Replace('o servidor <strong>MuDevs</strong>','o servidor do jogo')
$html=$html -replace '<div class="bottom">.*</div>','<div class="bottom"><a href="/#painel">Entrar no painel</a><a href="/#downloads">Baixar cliente</a></div>'
$html=$html.Replace('id="login" minlength','id="login" autocapitalize="none" minlength').Replace('<button class="link" id="how">Já tenho conta. Como entrar?</button>','<p class="b9-signin"><a href="/#painel">Já tenho conta. Entrar no painel</a></p><button class="link" id="how">Como entrar no jogo?</button>')
$html=$html.Replace('<button id="back"','<a class="primary b9-ready" href="/#painel">Entrar no painel</a><button id="back"')
$html=$html.Replace('id="code" type="password"','id="code" type="password" aria-describedby="codehint"').Replace('<p class="hint">Use uma senha exclusiva.','<p class="hint" id="codehint">Escolha e guarde os sete dígitos do seu código pessoal. Use uma senha exclusiva.').Replace(' Guarde seu código pessoal.','')
$html=$html.Replace('<form method="post" autocomplete="off">','<noscript>Ative o JavaScript para criar a conta.</noscript><form method="post" autocomplete="off">')
$html=$html.Replace('<img src="/arte2.jpg" alt=""><img src="/arte3.jpg" alt="">','<img src="/arte3.jpg" alt="" width="1024" height="1536" fetchpriority="high">').Replace('PORTAL DO JOGADOR','ÁREA DO JOGADOR').Replace('<a href="/">MU B9</a>','<a href="/">← Início</a>').Replace('Escolha e guarde os sete dígitos do seu código pessoal. Use uma senha exclusiva. Este emulador salva a senha em texto simples no banco de dados.','Guarde seu código de 7 dígitos. Use uma senha exclusiva para o jogo. O emulador a salva em texto simples.')
Write-StaticB9 cadastro.html $html
$reg=[IO.File]::ReadAllText("$base\portal.js")
$reg=$reg.Substring(0,$reg.IndexOf("el('close').onclick"))+'state();'
$reg=$reg.Replace('/estado','/api/status').Replace('s.banco','s.sql').Replace('servidor local','MU B9').Replace('sua conta local','sua conta').Replace('Confira o SQL Server.','Tente novamente em alguns minutos.').Replace('6500','30000')
$reg=$reg -replace "(?m)^    if\(first && s\.conta.*$",''
$reg=$reg -replace "(?m)^    el\('client'\).textContent.*$","    el('client').textContent = s.jogo ? 'Servidor disponível.' : 'Aguarde o servidor entrar online.';"
$reg=$reg.Replace('const status=await res.text();',"const status=res.status===429?'limite':await res.text();").Replace("({duplicado:","({limite:'Aguarde alguns minutos antes de tentar novamente.',duplicado:")
$reg=$reg.Replace('Reabra o portal e tente novamente.','Confira sua conexão e tente novamente.').Replace('Aguarde alguns minutos antes de tentar novamente.','Aguarde alguns minutos antes de tentar novamente. Se você já criou a conta, entre no painel.')
$reg=$reg.Replace("el('guide').hidden = false;","el('guide').hidden = false; el('title').setAttribute('tabindex','-1');el('title').focus();")
Write-StaticB9 portal.js $reg
Write-StaticB9 portal.css ([IO.File]::ReadAllText("$base\portal.css")+[Environment]::NewLine+[IO.File]::ReadAllText("$PSScriptRoot\cadastro.css"))
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /optimize+ /target:exe /platform:x64 /codepage:65001 /r:System.ServiceProcess.dll "/out:$Destino\Jogadores.exe" "$PSScriptRoot\Jogadores.cs"
if($LASTEXITCODE){throw 'Falha na compilacao'}
Copy-Item -LiteralPath "$PSScriptRoot\Caddyfile","$PSScriptRoot\Instalar.ps1" -Destination $Destino
Get-ChildItem -LiteralPath $Destino -Recurse -File | Select-Object Name,Length

