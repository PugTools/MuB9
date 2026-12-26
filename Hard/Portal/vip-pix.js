// A conta vem da sessão do servidor. O navegador nunca define o beneficiário.
async function lojaVip(ctx,user){
  const d=await get('vippix'), p=d.pedido;
  const mensagens={
    criando:'Confirmando a criação do Pix. Não gere outro pedido.',
    pendente:'Aguardando o pagamento pelo aplicativo do seu banco.',
    conferindo:'Aguardando o resultado do Mercado Pago. Não pague novamente. A confirmação pode chegar depois do vencimento.',
    aguardando:'Pagamento aprovado. Saia do jogo e encerre sua loja e o ataque offline para receber o VIP.',
    entregue:'VIP liberado. Entre novamente no jogo para carregar o plano.',
    expirado:'O prazo para este Pix acabou. Não use o código antigo.',
    cancelado:'O pedido foi cancelado.',
    revisao:'O pedido requer análise. Informe a referência ao suporte. Não pague novamente.'
  };
  const travado=p&&!['entregue','expirado','cancelado'].includes(p.estado);
  const podeComprar=d.ativo&&!travado;
  const planoAtual=user.vip?.estado==='Vencido'?'Free':user.vip?.nome;
  const escolha=d.planos.filter(v=>v.nome!=='Ouro'||planoAtual!=='Diamante');
  const codigo=p?.estado==='pendente'&&p.copia;
  function imagemPix(valor){
    if(typeof valor!=='string'||valor.length>=900000||!/^[A-Za-z0-9+/]+={0,2}$/.test(valor))return '';
    const tipo=valor.startsWith('iVBORw0KGgo')?'png':valor.startsWith('/9j/')?'jpeg':null;
    return tipo?html`<img width="242" height="242" class="pix-qr" src="data:image/${tipo};base64,${valor}" alt="QR Code para pagar o pedido Pix">`:'';
  }
  const status=p?card(p.plano+' · '+money(p.centavos),html`
    <div role="status" class="pix-state">${mensagens[p.estado]||'Consulte o suporte antes de pagar.'}</div>
    ${muted('Pedido '+p.referencia)}
    ${p.estado==='pendente'?line('Pagar até',date(p.expira)):''}
    ${p.estado==='pendente'&&!codigo?html`<div id="pixPending"></div>`:''}
    ${codigo?imagemPix(p.qr):''}
    ${codigo?html`<label>Pix Copia e Cola<textarea readonly rows="3" id="pixCode">${p.copia}</textarea></label>
      <button type="button" id="pixCopy">Copiar código</button>
      ${muted('Antes de pagar, confira o valor e o recebedor no seu banco.')}`:''}
    <div class="row">${travado?html`<button id="pixCheck">Consultar pedido</button>`:''}
       ${link('painel','Minha conta')} ${link('suporte','Suporte')}</div>
    <p id="pixInfo" role="status"></p>`):'';
  const cards=escolha.map((v,i)=>html`<label class="pix-plan">
      <input type="radio" name="vipPlano" value="${i}" required>
      <span><strong>${v.nome}</strong><small>${d.dias} dias</small></span><b>${money(v.centavos)}</b>
    </label>`);
  const compra=podeComprar?html`<form id="pixForm" autocomplete="off">
    <h2>Escolha o plano</h2>
    <div class="pix-plans">${cards}</div>
    ${muted('Na renovação ou troca para Diamante, o tempo restante é somado aos novos dias. Para baixar de plano, aguarde o vencimento.')}
    ${d.teste?note('Simulação local com dados fictícios. Nenhuma cobrança será enviada.'):html`
      <label>E-mail de quem vai pagar<input type="email" name="email" required maxlength="254" autocomplete="off"></label>
      <label>CPF de quem vai pagar<input type="text" inputmode="numeric" name="cpf" minlength="11" maxlength="14" required autocomplete="off" placeholder="Somente números"></label>
      ${muted('O portal envia o CPF e o e-mail ao Mercado Pago para gerar o Pix. Esses campos não são gravados no histórico do MU.')}`}
    <button type="submit" class="btn">${d.teste?'Simular pedido':'Revisar e gerar Pix'}</button>
    <div role="status" id="pixMsg"></div>
  </form>`:'';
  ctx.mount=()=>{
    const seq=generation, form=$('#pixForm'), info=$('#pixInfo');
    let ocupado=false;
    async function atualizar(){
      if(ocupado||seq!==generation||document.hidden)return;
      ocupado=true;
      if(p.estado==='pendente'&&Date.parse(p.expira)<=Date.now()){
        for(const sel of ['#pixCode','#pixCopy','.pix-qr']){
          const el=$(sel);
          if(el){el.hidden=true;if(sel==='#pixCode')el.value='';}
        }
        info.textContent='Prazo encerrado. Aguardando o resultado do pagamento.';
      }
      try{
        const atual=await request('/api/vippix',['consultar']);
        if(seq!==generation)return;
        if(atual.pedido?.estado!==p.estado||atual.chave!==d.chave)return navigate();
        if(atual.pedido?.copia&&!codigo&&Date.parse(atual.pedido.expira)>Date.now()){
          const alvo=$('#pixPending');
          if(alvo&&!$('#pixCode')){
            const cod=atual.pedido.copia;
            show(alvo,html`${imagemPix(atual.pedido.qr)}
              <label>Pix Copia e Cola<textarea readonly rows="3" id="pixCode">${cod}</textarea></label>
              <button id="pixCopy">Copiar código</button>
              ${muted('Confira o valor e o recebedor no aplicativo do banco.')}`);
            copiar();
          }
        }
        info.textContent=atual.mensagem||'Consulta feita às '+new Date().toLocaleTimeString('pt-BR')+'.';
      }catch(err){info.textContent=err.message;}
      finally{ocupado=false;}
    }
    function copiar(){
      const b=$('#pixCopy');
      if(b)b.onclick=async()=>{
        const c=$('#pixCode');
        try{await navigator.clipboard.writeText(c.value);info.textContent='Código copiado.';}
        catch{c.select();info.textContent='Use Ctrl+C para copiar o código selecionado.';}
      };
    }
    copiar();
    if(form)form.onsubmit=async ev=>{
      ev.preventDefault();
      if(ocupado||seq!==generation)return;
      const campos=new FormData(form), plano=escolha[Number(campos.get('vipPlano'))];
      if(!plano||!form.querySelector(':checked'))return;
      const email=d.teste?'simulacao@example.invalid':String(campos.get('email')).trim();
      const cpf=d.teste?'SIMULACAO':String(campos.get('cpf')).replace(/[.\s-]/g,'');
      const msg=$('#pixMsg'), botao=form.querySelector('button[type="submit"]');
      if(!d.teste&&!/^\d{11}$/.test(cpf)){msg.textContent='Informe os onze dígitos do CPF.';return;}
      if(!confirm((d.teste?'Simular':'Gerar')+' Pix de '+money(plano.centavos)+' para '+plano.nome+' por '+d.dias+' dias na conta '+user.login+'?'))return;
      ocupado=true;botao.disabled=true;msg.textContent='Preparando pedido…';
      try{
        const novo=await request('/api/vippix',['criar',plano.nome,email,cpf,String(plano.centavos),d.chave]);
        form.reset();
        if(seq===generation)await navigate();
      }catch(err){msg.textContent=err.message+' Atualize a página para conferir o pedido.';}
      finally{ocupado=false;botao.disabled=false;}
    };
    if(travado&&p.estado!=='revisao'){
      $('#pixCheck').onclick=atualizar;
      timer=setInterval(atualizar,15000);
      if(!d.teste&&p.estado==='pendente'&&!codigo)atualizar();
    }else if(travado)$('#pixCheck').onclick=()=>navigate();
  };
  return page('VIP por Pix',html`${playerNav(user,'vippix')}
    <div class="split"><b>Conta · ${user.login}</b>${nav({pedidospix:'Minhas compras',planos:'Comparar benefícios'})}</div>
    ${!d.ativo?note('Pix indisponível. As compras estão fechadas neste servidor.'):''}
    ${d.teste?note('Ambiente de teste. Sem movimentação financeira.'):''}
    ${d.mensagem?note(d.mensagem):''}
    <div class="grid pix-grid"><section>${status}${compra}</section>
     ${card('Como funciona',html`<p>Pagamento único, sem renovação automática.</p>
       <p>1. Desconecte a conta do jogo e encerre as lojas e ataques offline. O servidor pode continuar ligado.</p>
       <p>2. Gere o Pix e pague uma vez no app do banco.</p>
       <p>3. Aguarde a confirmação do Mercado Pago. O portal verifica o pedido e libera o VIP na conta indicada.</p>
       ${muted('Não envie senhas, CPF ou comprovantes pelo suporte. Use a referência do pedido.')}`)}
    </div>`);
}

// O histórico não recebe documento, e-mail, dados de autenticação ou códigos de pagamento.
function listaPix(ctx, dados, admin) {
  const estados={criando:'Em criação',pendente:'A pagar',conferindo:'Confirmação bancária',
    aguardando:'Aguardando saída do jogo',entregue:'VIP entregue',cancelado:'Cancelado',expirado:'Expirado',revisao:'Em análise'};
  const linhas=dados.pedidos;
  if(linhas.length)ctx.mount=()=>paginate(q=>linhas.filter(r=>
    (!$('#pixEstado').value||r.estado===$('#pixEstado').value)&&
    norm([r.plano,r.referencia,estados[r.estado]].join(' ')).includes(q)),
    itens=>table(['Data em Brasília','Plano','Valor','Situação','Referência'],itens.map(r=>[
      date(r.criado),r.plano+' · '+n(r.dias)+' dias',money(r.centavos),
      html`<span class="pix-badge pix-${r.estado}">${estados[r.estado]||'Conferir'}</span>`,
      html`<code class="pix-ref">${r.referencia}</code>`])),12);
  return html`<div class="split"><h2>${admin?'Pedidos de todas as contas':'Minhas compras VIP'}</h2>
    ${admin?pill(dados.ativo===null?'Verificar configuração':dados.ativo?'Vendas habilitadas':'Vendas desativadas'):link('vippix','Voltar ao Pix','btn')}</div>
    ${dados.teste?note('Simulação local, sem movimentação financeira.'):''}
    ${dados.erros?note('Leitura incompleta. Confira os registros protegidos com o responsável pelo servidor.'):''}
    <div class="pix-resumo">
      <div><small>Pedidos entregues</small><strong>${n(dados.entregues)}</strong></div>
      <div><small>Valor dos entregues</small><strong>${money(dados.valorEntregue)}</strong></div>
      <div><small>Em andamento</small><strong>${n(dados.pendentes)}</strong></div>
      <div><small>Em análise</small><strong>${n(dados.revisoes)}</strong></div>
    </div>
    ${muted('Consulta em '+date(dados.data)+' · '+(dados.mais?'Recorte dos '+dados.limite+' registros mais recentes.':'Registros locais disponíveis.')+' Os valores são brutos, sem ajuste de taxas e devoluções posteriores.')}
    ${admin?detail('Como conferir um pedido',muted('Busque a referência informada no chamado. Confira o valor e a situação no Mercado Pago antes de qualquer intervenção. Não repita a concessão de uma compra em análise.')):muted('Se precisar de ajuda, informe a referência em Meus chamados. Não envie CPF, senha ou código de pagamento.')}
    ${linhas.length?listControls('Buscar pedido',[select('pixEstado','Situação',[['','Todas'],...Object.entries(estados)])],'Referência ou plano'):
      note('Ainda não há pedidos para exibir.')}`;
}
