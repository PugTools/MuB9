// Esta parte só entra na versão pública. Usa as mesmas funções de escape, sessão e navegação do portal.
const downloadB9={name:'MU-B9-S20.2-3-PTBR-Brasil.zip',bytes:2113721876,
  hash:'2CB41FC99F7AF804057E9C38A1145D48C2A3EEB88A93842443C5805EE2704877'};
const glyphB9=(name)=>{
  const paths={
    gem:'M3 8l4-5h10l4 5-9 13L3 8zm0 0h18M9 8l3-5 3 5-3 13z',
    gift:'M3 8h18v4H3zM5 12v9h14v-9M12 8v13M12 8C2 9 4 0 9 4l3 4c10 1 8-8 3-4z',
    market:'M3 10l2-6h14l2 6q-2 4-6 1-3 3-6 0-4 3-6-1zM5 13v7h14v-7M10 20v-5h4v5',
    reset:'M4 11a8 8 0 1 1 2 7M4 5v6h6M12 8v5l3 2',
    grid:'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
    download:'M12 3v12m-5-5 5 5 5-5M4 16v4h16v-4',
    person:'M3 20a7 7 0 0 1 14 0M10 4a4 4 0 1 0 .01 0M19 7v6m-3-3h6',
    arrow:'M4 12h16m-6-6 6 6-6 6',
    sword:'m4 20 5-5m-4-4 8 8M8 14 18 4l3-1-1 4-10 9',
    map:'M2 5l7-3 6 3 7-3v17l-7 3-6-3-7 3zM9 2v17M15 5v17',
    book:'M12 6Q7 2 2 5v14q5-3 10 1 5-4 10-1V5q-5-3-10 1v14',
    shield:'M12 2 3 6v5q0 7 9 11 9-4 9-11V6zM8 11l3 3 5-5'
  };
  return html`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round" width="20" height="20" aria-hidden="true"><path d="${paths[name]}"/></svg>`;
};
const worldArt=(portrait=false)=>html`<div class="art" aria-hidden="true"><img alt="" src="${portrait?'/arte3.jpg':'/arte2.jpg'}" fetchpriority="high"></div>`;
const quickLink=(to,title,desc)=>link(to,html`<i class="b9-emblem">${glyphB9(({'central/reset':'reset','central/banco':'gem','central/mercado':'market','central/premios':'gift','atlas/6':'map',guia:'book'})[to]||'shield')}</i><span><strong>${title} ${glyphB9('arrow')}</strong><small>${desc}</small></span>`,'b9-tile');
function bindMenuB9(){
const toggleB9=$('#menuB9'),menuB9=$('#mainMenu');
if(!toggleB9||!menuB9)return;
function setMenuB9(open) {
  toggleB9.setAttribute('aria-expanded',String(open));
  toggleB9.setAttribute('aria-label',open?'Fechar menu':'Abrir menu');
  menuB9.classList.toggle('expanded',open);
}
toggleB9.addEventListener('click',()=>{
  const open=toggleB9.getAttribute('aria-expanded')!=='true';
  setMenuB9(open);
  if(open)menuB9.querySelector('a').focus({preventScroll:true});
});
document.addEventListener('click',e=>{
  if(!toggleB9.contains(e.target)&&menuB9.classList.contains('expanded'))setMenuB9(false);
});
document.addEventListener('keydown',e=>{
  if(e.key==='Escape'&&menuB9.classList.contains('expanded')){setMenuB9(false);toggleB9.focus();}
});
document.querySelector('header').addEventListener('focusout',e=>{
  if(e.relatedTarget&&!e.currentTarget.contains(e.relatedTarget))setMenuB9(false);
});
window.addEventListener('hashchange',()=>setMenuB9(false));
window.matchMedia('(max-width: 1080px)').addEventListener('change',()=>setMenuB9(false));
}
bindMenuB9();
document.addEventListener('click',ev=>{
  const toggle=ev.target.closest('[data-b9-pass]');
  if(!toggle)return;
  const input=document.getElementById('loginB9Pass'),show=input.type==='password';
  input.type=show?'text':'password';
  toggle.textContent=show?'Ocultar':'Mostrar';
  toggle.setAttribute('aria-pressed',String(show));
});
function metricsB9(s){
  const data=s.sql?s.dados:null;
  const metric=(num,label)=>html`<div><strong>${num==null?'—':n(num)}</strong><small>${label}</small></div>`;
  return html`<section class="b9-metrics" aria-label="Estatísticas do mundo">
    ${metric(s.jogo?data?.sessoes:null,'Online agora')}${metric(data?.contas,data?.contas===1?'Conta':'Contas')}
    ${metric(data?.personagens,data?.personagens===1?'Personagem':'Personagens')}${metric(data?.guildas,data?.guildas===1?'Guilda':'Guildas')}
    <button type="button" class="link" title="Atualizar dados do mundo" aria-label="Atualizar dados do mundo" data-refresh><svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true"><path d="M19 9a8 8 0 1 0 0 6M20 4v6h-6"/></svg></button>
  </section>`;
}
const localNews=()=>html`<article class="b9-news"><div class="kicker">Guia do jogador</div><h2>Primeiros passos no MU B9</h2>
  <p>Crie uma conta, extraia o cliente e escolha sua classe. O painel mostra seus personagens depois do primeiro salvamento no jogo.</p>
  ${link('downloads','Como começar')} · ${link('classes','Escolher uma classe')} · ${link('suporte','Pedir ajuda')}</article>`;

function inicioB9(ctx){
  const seq=generation;
  ctx.mount=()=>{
    const display=(sel,markup)=>{const el=seq===generation&&$(sel); if(el)show(el,markup);};
    const status=optional('status');
    status.then(s=>{
      display('#worldB9',s?metricsB9(s):note(html`Não foi possível consultar o servidor. ${refresh}`));
      display('#stateB9',html`<span class="${s?.jogo?'ok':s?'bad':'muted'}"><i class="dot"></i>${s?.jogo?'Servidor online':s?'Servidor offline':'Status indisponível'}</span>`);
    });
    Promise.all([optional('ranking/nivel'),optional('classes')]).then(([rank,classes])=>{
      display('#leadersB9', Array.isArray(rank)&&rank.length?rank.slice(0,5).map((r,i)=>html`<div class="line">
        <span class="b9-rank">${String(i+1).padStart(2,'0')}</span><div><b>${r.nome}</b><small>${className(classes,r.classe)}</small></div>
        <span>Nv. ${n(r.valor)}</span></div>`):rank?muted('O primeiro lugar está em disputa.'):unavailable());
    });
    optional('publicacoes').then(posts=>{
      const news=posts?.filter(p=>!['Wiki','Perguntas frequentes'].includes(p.Tipo)).slice(0,3);
      display('#newsB9',news?.length?grid(news.map(showPost),'three'):localNews());
    });
    Promise.all([optional('agenda'),status]).then(([raw,s])=>{
      if(seq!==generation || !$('#upcoming'))return;
      if(!raw){display('#upcoming',unavailable());return;}
      clock(agendaDesafios(agendaCastelo(raw,s),s),4,s);
    });
  };
  return html`<section class="hero b9-hero">${worldArt()}<div class="wrap">
      <div class="b9-overline"><span class="eyebrow">Season 20.2-3</span><span id="stateB9" role="status">Consultando servidor…</span></div>
      <h1>MU <i>B9</i></h1><p>Servidor Hard em português. Encare a Arena e dispute o topo do ranking.</p>
      <div class="row"><a class="btn" href="#downloads">${glyphB9('download')}Baixar cliente</a>
        <a class="btn outline" href="/cadastro">${glyphB9('person')}Criar conta</a></div>
      <div class="b9-caption">Windows · Português do Brasil · 2,11 GB</div>
      <div class="b9-caption">Já joga? <a href="#downloads">Atualize a tela de carregamento com o tema Eclipse</a> · 524 KB</div>
    </div></section><div class="wrap">
    <div id="worldB9" class="b9-world">${muted('Carregando os dados do mundo…')}</div>
    <div class="head b9-head"><h2>Atalhos do jogador</h2>${link('painel','Meu painel','btn outline')}</div>
    <div class="b9-tiles">${quickLink('central/reset','Reset','Programar e acompanhar a fila')}
      ${quickLink('central/banco','Banco de joias','Depositar, retirar ou transferir')}
      ${quickLink('central/mercado','Marketplace','Comprar, vender e dar lances')}
      ${quickLink('central/premios','Recompensas','Resgatar GP')}
      ${quickLink('atlas/6','Mapa da Arena','Spots e níveis dos monstros')}
      ${quickLink('guia','Guia do jogo','Classes, itens e comandos')}</div>
    <div class="grid home">
      <section class="card"><div class="head"><h2>Próximos eventos</h2>${link('eventos','Ver agenda')}</div>
        <small>Horários de Brasília</small><div id="upcoming">${muted('Consultando a programação…')}</div></section>
      <section class="card"><div class="head"><h2>Líderes por nível</h2>${link('ranking','Ver ranking')}</div>
        <div id="leadersB9">${muted('Buscando a classificação…')}</div></section></div>
    <div class="head b9-head"><h2>Mural da comunidade</h2>${link('noticias','Ver notícias')}</div><div id="newsB9">${localNews()}</div>
    ${nav({taxas:'Taxas do servidor',reset:'Regras de reset',classes:'Classes',itens:'Itens e lojas',comandos:'Comandos',calculadoras:'Calculadoras'})}
    </div>`;
}
function baixarB9(){
  return page('Baixar cliente',html`<div class="b9-package"><div class="b9-file"><div class="kicker">Windows · Português do Brasil</div>
    <h2>MU B9 <span>Season 20.2-3</span></h2><p>Cliente completo com o tema Eclipse · 2,11 GB</p>
    <a class="btn" href="/baixar/cliente?v=eclipse" download="${downloadB9.name}">${glyphB9('download')}Baixar cliente completo</a>
    <p class="b9-caption">${downloadB9.name}</p>
    <h3>Já tem o jogo?</h3>
    <a class="btn" href="data:application/zip;base64,B9_ECLIPSE_BASE64" download="MU-B9-Eclipse-S20.2-3.zip">${glyphB9('download')}Baixar patch Eclipse</a>
    <p class="b9-caption">524 KB · Nova tela de carregamento. Feche o jogo, extraia o ZIP e copie a pasta <b>Data</b> para a pasta do <b>main.exe</b>. Confirme a substituição dos seis arquivos e abra o jogo.</p>
    <a class="btn" href="data:application/zip;base64,B9_IDIOMA_BASE64" download="Patch-Idioma-B9-S20.2-3.zip">Baixar patch PT-BR</a>
    <p class="b9-caption">449 KB · Tradução parcial, independente do tema.</p></div><div class="b9-install"><h2>Como jogar</h2>
    <ol><li><a href="/cadastro">Crie uma conta</a> ou use seu login do MU B9.</li>
    <li>Baixe o arquivo e extraia todo o conteúdo em uma pasta nova. Mantenha o <b>mu.devs</b> do pacote.</li>
    <li>Para a tradução, extraia o patch PT-BR com o jogo fechado. Copie a pasta <b>Data</b> dele para a pasta do <b>main.exe</b>. Mescle as pastas e substitua os arquivos solicitados.</li>
    <li>Em <b>2 - Resolution Changer.exe</b>, selecione <b>Portuguese</b> e clique em <b>Change</b>. Alguns textos continuam em inglês.</li>
    <li>Abra <b>1 - StartGame.exe</b> e entre no jogo. Pressione <b>TAB</b> para localizar os grupos de monstros por nível.</li>
    <li>Crie o personagem no jogo. Acompanhe sua evolução no ${link('painel','painel')}.</li></ol></div></div>
    <section class="b9-install"><h2>Vídeo e desempenho</h2>
    <p>Extraia o painel opcional ao lado de <b>main.exe</b>. Abra <b>3 - Video MU B9.exe</b> e use <b>Ctrl + Shift + F9</b> para alternar durante o jogo em janela. Em tela cheia, use Alt + Tab.</p>
    <p>Salve a resolução e reinicie o jogo. Para reduzir a carga, teste 1280 × 720. Para mais nitidez, teste 1920 × 1080. A preferência de GPU é opcional. O painel mostra FPS quando disponíveis e não remove limites internos.</p>
    <a class="btn" download="Video-MU-B9.zip" href="data:application/zip;base64,B9_VIDEO_BASE64">Baixar painel de vídeo</a>
    <p>Aplicativo Windows sem assinatura digital, com código-fonte incluído. SHA-256 do ZIP</p><code class="b9-hash">B9_VIDEO_HASH</code></section>
    ${detail('Como conferir o arquivo?',html`<p>Na pasta do download, abra o PowerShell e execute o comando abaixo. Compare o resultado com o SHA-256 publicado.</p>
      <code class="b9-hash">Get-FileHash -Algorithm SHA256 -LiteralPath '.\\${downloadB9.name}'</code><code class="b9-hash">${downloadB9.hash}</code>
      <button class="outline" data-copy="${downloadB9.hash}">Copiar SHA-256</button><p>O arquivo completo tem ${n(downloadB9.bytes)} bytes.</p>`)}
    ${detail('O jogo fechou ao selecionar o servidor',html`<p>Confira o ${link('inicio','status do mundo')} e abra apenas uma cópia do cliente. Se a lista apareceu e o jogo fechou depois do clique, informe ao ${link('suporte','suporte')} o horário da queda e o nome do servidor. Evite tentativas em sequência. Nunca envie sua senha ou seu código pessoal.</p>`)}
    ${nav({classes:'Guia de classes',ranking:'Ranking',regras:'Regras do jogo'})}`);
}
function entrarB9(target){
  return html`<div class="wrap page"><div class="b9-access">
    <div class="b9-aside">${worldArt(true)}<div><div class="kicker">Season 20.2-3</div><h2>MU B9</h2><p>Acompanhe seus personagens, programe resets e consulte suas recompensas.</p></div></div>
    <section class="card login"><div class="kicker">Área do jogador</div><h1>${target==='suporte'?'Entrar no suporte':'Entrar na conta'}</h1>
    <form method="post" data-action="entrar" data-next="${target}">
    <label>Login do jogo<input name="usuario" required autocomplete="username" minlength="4" maxlength="10" pattern="[a-zA-Z0-9]{4,10}" placeholder="Seu login" autocapitalize="none" spellcheck="false"></label>
    <label for="loginB9Pass">Senha</label><div class="b9-pass"><input id="loginB9Pass" name="senha" type="password" required autocomplete="current-password" minlength="6" maxlength="10" pattern="[a-zA-Z0-9]{6,10}" placeholder="Sua senha"><button type="button" class="outline" data-b9-pass aria-controls="loginB9Pass" aria-pressed="false">Mostrar</button></div>
    <p class="b9-warning">Use uma senha exclusiva para o MU B9. O emulador a armazena em texto simples.</p>
    ${submit('Entrar')}</form><p>Ainda não tem conta? <a href="/cadastro">Criar uma conta</a></p>
    <p>${link('downloads','Baixar cliente')} · ${link('regras','Ajuda')}</p></section></div></div>`;
}
function playerNavB9(user,selected){
  const groups=[
    ['Personagens',{progresso:'Progresso',resetconta:'Meu reset',planejar:'Distribuir pontos',comandos:'Comandos'}],
    ['Recompensas',{metasconta:'Objetivos de GP',medalhas:'Medalhas',joiasconta:'Joias',extratozen:'Extrato de Zen',carteira:'Baús e lojas'}],
    ['Conta',{indicacoes:'Indicações',seguranca:'Segurança',senha:'Alterar senha',pedidospix:'Pedidos Pix',suporte:'Suporte'}]
  ];
  const current=selected==='central'?(location.hash.slice(1)==='central'?'central/reset':location.hash.slice(1)):selected;
  const shortcuts=[['painel','Painel','shield'],['planejar','Pontos','sword'],['central/reset','Reset','reset'],['central/banco','Joias','gem'],['central/mercado','Mercado','market'],['central/premios','Prêmios','gift']];
  const extra=groups.some(([,items])=>Object.hasOwn(items,current))&&!shortcuts.some(([key])=>key===current);
  return html`<section class="b9-account"><div class="split"><b>${glyphB9('shield')} ${user.login}</b>
    <div class="row">${refresh}<button type="button" data-logout class="outline">Sair</button></div></div>
    <div class="b9-dock" role="navigation" aria-label="Atalhos do jogador">${shortcuts.map(([key,label,icon])=>html`<a href="#${key}" aria-current="${key===current?'page':'false'}">${glyphB9(icon)}${label}</a>`)}</div>
    <details class="b9-more" ${extra?html`open`:''}><summary>${glyphB9('grid')} Todas as opções da conta</summary>
    ${groups.map(([title,items])=>html`<div class="b9-menu"><small>${title}</small>${nav(items,selected)}</div>`)}</details></section>`;
}
async function planosB9(){
  const [rules,t]=await Promise.all([get('regras'),get('taxas')]);
  const plans=rules.vip.map(v=>({v,rate:t.game.find(row=>row.al===rules.faixasJogo.indexOf(v.nome))})).filter(p=>p.rate);
  return page('Planos VIP',html`<div class="grid three b9-tiers">
    ${plans.map(({v,rate})=>card(v.nome,html`<p class="result">${v.centavos?money(v.centavos):'Grátis'}</p>
      <p>${v.centavos?'Valor previsto para '+n(rules.diasVip)+' dias':'Plano inicial de toda conta'}</p>
      ${line('XP normal',n(rate.xp))}${line('XP de mestre',n(rate.master))}
      ${line('Baús',n(rate.armazens))}${line('Índice de Zen',n(rate.zen))}
      ${line('Índice de drop',n(rate.itemDrop))}`))}</div>
    ${note('As compras por Pix estão desativadas. Consulte seu plano e o vencimento no painel.')}
    <p>XP, Zen e drop mostram os parâmetros do servidor. O ganho efetivo depende do personagem e do mapa.</p>
    ${nav({painel:'Meu plano',taxas:'Taxas completas',simulador:'Simular benefícios',pedidospix:'Meus pedidos',suporte:'Suporte'})}`,
    'Dados do mundo normal. O plano vale para todos os personagens da conta.');
}
const newsOriginal=routes.noticias;
routes.noticias=async ctx=>{
  const posts=await optional('publicacoes');
  if(posts?.some(p=>!['Wiki','Perguntas frequentes'].includes(p.Tipo)))return newsOriginal(ctx);
  return page('Mural da comunidade',html`${localNews()}${nav({eventos:'Próximos eventos',ranking:'Classificação',guia:'Guias'})}`);
};
Object.assign(routes,{inicio:inicioB9,downloads:baixarB9,simulador:plans,planos:planosB9,vippix:planosB9});

