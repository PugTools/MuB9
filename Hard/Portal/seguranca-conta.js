// Fragmento de hard.js. O relógio local não renova a sessão por conta própria.
async function segurancaConta(ctx,user) {
  const d=await get('seguranca');
  if(d.expirada || d.login!==user.login) {
    return page('Sessão alterada',html`${note('A conta mudou ou a sessão expirou. Atualize para continuar.')}${refresh}`);
  }
  const atual=d.sessoes.find(x=>x.atual);
  if(!atual) return page('Sessão indisponível',refresh);
  const outras=d.sessoes.filter(x=>!x.atual);
  const vip=user.vip;
  const chamados=user.chamados||[];
  const respondidos=chamados.filter(t=>t.Estado==='Respondido');
  const abertos=chamados.filter(t=>t.Estado==='Aberto');
  const recente=respondidos.slice().sort((a,b)=>Date.parse(b.Atualizado)-Date.parse(a.Atualizado))[0];
  const avisos=[];
  if(outras.length) avisos.push(note(html`Há <b>${n(outras.length)}</b> ${outras.length===1?'outro acesso ativo':'outros acessos ativos'} no portal. Confira a lista abaixo.`));
  if(outras.some(x=>x.administrativa)) avisos.push(note('Outra sessão desta conta possui acesso administrativo. Se você não a reconhece, encerre os outros acessos e avise o operador local.'));
  if(vip?.aviso) avisos.push(note(html`Seu plano ${planLabel(vip.nome)||'VIP'} vence em ${horaVip(vip.validade)}. ${link('planos','Ver benefícios')}`));
  if(vip?.estado==='Vencido') avisos.push(note(html`A validade do VIP terminou em ${horaVip(vip.validade)}. ${link('painel','Ver o plano atual')}`));
  if(recente) avisos.push(note(html`O suporte respondeu a <b>${recente.Titulo}</b> em ${date(recente.Atualizado)}. ${link('suporte','Ler resposta')}`));
  const iniciou=Date.now();
  ctx.mount=()=>{
    const acao=$('#revogar-outras',main);
    const contador=$('#tempo-sessao',main);
    const mensagem=$('#resultado-revogacao',main);
    const tempo=Date.parse(atual.expira)-Date.parse(d.instante);
    const atualizarRelogio=()=>{
      const restante=Math.max(0,Math.ceil((tempo-Math.max(0,Date.now()-iniciou))/1000));
      const min=Math.floor(restante/60);
      contador.textContent=restante?min+' min '+String(restante%60).padStart(2,'0')+' s':'Atualize a página para consultar o acesso.';
      if(!restante) {
        clearInterval(timer);
        if(acao) acao.disabled=true;
      }
    };
    timer=setInterval(atualizarRelogio,1000);
    atualizarRelogio();
    if(!acao) return;
    acao.addEventListener('click',async()=>{
      if(acao.disabled || !confirm('Encerrar todos os outros acessos de '+user.login+' a este portal? Isso inclui outros acessos administrativos da sua conta. A partida continua aberta.')) return;
      acao.disabled=true;
      mensagem.textContent='Conferindo a sessão…';
      try {
        // Outra aba pode ter trocado o cookie desde a abertura desta página.
        const nova=await get('seguranca');
        if(!acao.isConnected) return;
        if(nova.expirada || nova.login!==d.login || nova.sessoes.find(x=>x.atual)?.inicio!==atual.inicio) {
          mensagem.textContent='A sessão mudou. Atualize a página antes de continuar.';
          return;
        }
        const resultado=await post('revogar',['outras']);
        if(!acao.isConnected) return;
        toast(resultado.encerradas===0?'Os outros acessos já haviam terminado.':resultado.encerradas===1?
          'Um acesso ao portal foi encerrado.':n(resultado.encerradas)+' acessos ao portal foram encerrados.');
        await navigate();
      } catch(e) {
        if(acao.isConnected) mensagem.textContent=e.message+' Atualize para conferir os acessos.';
      }
    });
  };
  const lista=table(['Sessão','Perfil','Início','Última atividade','Expiração prevista'],d.sessoes.map(x=>[
    x.atual?pill('Esta sessão'):'Outro acesso',x.administrativa?'Administração':'Jogador',date(x.inicio),date(x.ultima),date(x.expira)
  ]),undefined,'pairs');
  return page('Segurança e avisos',html`
    ${playerNav(user,'seguranca')}
    ${avisos}
    ${grid([
      card('Seu acesso ao portal',html`
        <div class="kicker">Tempo restante sem nova atividade</div>
        <div id="tempo-sessao" class="result" role="timer" aria-live="off"></div>
        ${line('Perfil',atual.administrativa?'Administração':'Jogador')}
        ${line('Expiração prevista',date(atual.expira))}
        ${line('Limite desta sessão',date(atual.limite))}
        ${muted('Ao consultar uma página da conta, a expiração pode mudar até o limite da sessão. A contagem usa os dados da última consulta.')}`),
      card('Minha conta',html`
        ${line('Conexão salva no jogo',Number(user.conta.sessao)===1?'Conectada':'Desconectada')}
        ${line('Plano',vip?.nome?planLabel(vip.nome):'—')}
        ${vip?.validade?line('Validade registrada',horaVip(vip.validade)):''}
        ${line('Chamados em aberto',n(abertos.length))}
        ${line('Chamados respondidos',n(respondidos.length))}
        ${muted('O resumo usa até 50 chamados recentes. O estado do jogo pode demorar a atualizar.')}
        ${link('suporte','Abrir o suporte')}`)
    ])}
    ${card('Sessões desta conta',html`
      ${lista}
      ${muted('Abas do mesmo navegador podem compartilhar uma sessão. A lista inclui apenas este portal local. Encerrar um acesso preserva a partida no jogo e as abas que compartilham esta sessão.')}
      ${outras.length?html`<button type="button" class="outline" id="revogar-outras">Encerrar outras sessões do portal</button>
        <div id="resultado-revogacao" class="actionmsg" role="status"></div>`:muted('Este é o único acesso ativo da conta no portal.')}`)}
    ${detail('Se você não reconhece um acesso',html`<p>Encerre as outras sessões e avise o operador pelo ${link('suporte','suporte')}. Informe o horário da ocorrência. Guarde a senha e os códigos de acesso para você.</p><p>Use o botão Sair ao terminar. Em manutenção, você pode ${link('senha','alterar sua senha')}.</p>`)}
  `,user.login+' · Posição em '+date(d.instante)+' · Horário de Brasília');
}
