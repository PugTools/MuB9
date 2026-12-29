// A interface apresenta os registros do titular. Preços, prazos, propriedade e saldo são validados no SQL.
async function centralB9(ctx,user) {
  const d=await get('central'), parte=ctx.arg||'reset';
  const abas={'central/reset':'Reset','central/premios':'Recompensas','central/banco':'Banco de joias','central/mercado':'Marketplace','central/extrato':'Extrato'};
  const chave='central/'+parte;
  if(!Object.hasOwn(abas,chave))return page('Área indisponível',link('central','Abrir Central'));
  const topo=html`${playerNav(user,'central')}<div class="split b9-tabs">${nav(abas,chave)}${refresh}</div>`;
  const atalhos=nav({resetconta:'Simular reset',metasconta:'Objetivos de GP',joiasconta:'Consultar mochila',mercado:'Lojas do jogo'});
  if(!d.instalado)return page('Central do jogador',html`${topo}${note('A estrutura de transações ainda não está disponível. As consultas do jogo continuam acessíveis.')}${atalhos}`);
  if(d.semFicha)return page('Central do jogador',html`${topo}${note('Crie um personagem e entre no mundo uma vez para habilitar a Central desta conta.')}${atalhos}`);
  const s=d.saldo[0], pronto=d.ativo&&s.livre;
  const nomes={6159:'Chaos',7181:'Bless',7182:'Soul',7184:'Life',7190:'Creation',7199:'Guardian',7210:'Harmony'};
  const titulo=l=>(nomes[l.item]||'Item '+l.item)+' × '+n(l.qtd);
  const custodia=d.banco.reduce((a,l)=>a+l.qtd,0);
  const saldos=html`<div class="b9stats">
    <div>Baú principal<strong>${n(s.zen)} Zen</strong></div><div>Goblin Points<strong>${n(s.gp)} GP</strong></div>
    <div>Em custódia no banco<strong>${n(custodia)} ${custodia===1?'unidade':'unidades'}</strong></div>
    <div>Operações<strong>${!d.ativo?'Só consulta':s.livre?'Conta livre':'Em espera'}</strong></div></div>`;
  const aviso=!d.ativo?note('Operações desativadas pelo operador. Você pode consultar os registros.'):
    html`${!pronto?note('Saia do jogo e encerre lojas e ataques offline. Aguarde dois minutos para movimentar saldos ou itens.'):''}
    ${muted(d.processamento?'Última verificação automática em '+date(d.processamento):'Aguardando a primeira verificação do agendador.')}`;
  const inputNome=html`<label>Personagem de destino<input name="nome" pattern="[A-Za-z0-9_]{1,10}" maxlength="10" required autocomplete="off"></label>`;
  const personagem=html`<label>Personagem<select name="nome" required>${d.personagens.map(c=>html`<option>${c.nome}</option>`)}</select></label>`;
  const valor=(rotulo,min=1)=>html`<label>${rotulo}<input type="number" name="num" required min="${min}" max="2000000000" step="1"></label>`;
  const formulario=(acao,botao,id='',campos='',nome='',num=0,online=false)=>!d.ativo||(!online&&!pronto)?'':
    html`<form class="b9op" data-op="${acao}" data-ref="${id||''}" data-nome="${nome}" data-num="${num}">
    ${campos}${submit(botao)}</form>`;
  const taxas={direta:s.taxaDireta,leilao:s.taxaLeilao};
  let corpo;
  if(parte==='reset'){
    corpo=html`${note('O reset exige 1.700 níveis e validação da classe, equipamento, mapa e árvores. O manual roda uma vez. O automático repete após a saída, até o custo ultrapassar o valor aceito.')}
    ${d.personagens.length?grid(d.personagens.map(c=>{
      const ativo=['manual','auto'].includes(c.modo),subiu=ativo&&c.custo>c.teto;
      const pendencias=[];
      if(c.nivel!==400||c.master!==1300)pendencias.push('Faltam '+n(Math.max(0,400-c.nivel))+' níveis normais e '+n(Math.max(0,1300-(c.master||0)))+' Master.');
      if(!c.arvore)pendencias.push('Progressão avançada pendente.');
      if(!c.custo)pendencias.push('Faixa de custo indisponível.');
      if(ativo&&(subiu||c.anterior!==c.feitos))pendencias.push('Confirme novamente a programação.');
      if(!c.parecer)pendencias.push('Solicite a validação do personagem ao operador ao atingir a meta.');
      if(!pronto)pendencias.push('Aguardando saída do jogo.');
      if(c.zen<c.custo)pendencias.push('Zen insuficiente na mochila.');
      return card(c.nome,html`${pill(subiu?'Confirme a nova faixa':ativo?'Modo '+c.modo:'Sem programação')}
        ${line('Nível total',n((c.nivel||0)+(c.master||0))+' / 1.700')}
        <progress class="b9-progress" aria-label="Níveis para o reset" max="1700" value="${(c.nivel||0)+(c.master||0)}"></progress>
        ${line('Próximo reset',n(c.feitos+1))}${line('Custo',n(c.custo)+' Zen')}
        ${line('Faltam na mochila',n(Math.max(0,c.custo-c.zen))+' Zen')}
        ${ativo?line('Teto por reset',n(c.teto)+' Zen'):''}
        ${line('Pontos de reset acumulados após concluir',n((c.feitos+1)*c.pontosReset))}
        ${muted(pendencias.join(' ')||(ativo?'Na fila de conferência.':'Escolha o modo para entrar na fila.'))}
        ${muted('O agendamento não debita Zen. Mudanças de mapa, itens ou habilidades podem exigir nova validação.')}
        ${c.custo?formulario('programar','Confirmar até '+n(c.custo)+' Zen',c.pedido,
          html`<label>Quando atingir a meta<select name="tipo"><option value="manual">Uma vez</option><option value="auto">Automaticamente</option></select></label>`,c.nome,c.custo,true):''}
        ${ativo?formulario('desativar','Desativar programação',c.pedido,'',c.nome,0,true):''}`);
    })):muted('Crie um personagem para programar o reset.')}`;
  }
  if(parte==='premios'){
    corpo=html`${card('Meus prêmios',table(['Origem','Edição','Valor','Prazo','Situação','Ação'],d.premios.map(p=>[
      p.categoria,p.edicao,n(p.gp)+' GP',date(p.fim),pill(p.estado),p.estado==='pendente'?formulario('resgatar','Resgatar GP',p.id):'—'
    ]),'Sem prêmios registrados.'))}
    ${user.admin?card('Emitir prêmio em GP',html`${muted('Confira o resultado do evento antes de emitir. A edição identifica a mesma premiação para cada participante.')}
      ${formulario('premiar','Emitir prêmio','',html`${inputNome}
      <label>Origem<select name="tipo">${Object.entries({evento:'Evento',boss:'Boss',ranking:'Ranking',missao:'Missão',conquista:'Conquista',indicacao:'Indicação',temporada:'Temporada',compensacao:'Compensação'}).map(([k,v])=>html`<option value="${k}">${v}</option>`)}</select></label>
      <label>Edição ou protocolo<input name="edicao" pattern="[A-Za-z0-9_.\-]{1,48}" maxlength="48" required></label>
      ${valor('Quantidade de GP')}`,'',0,true)}`):''}`;
  }
  if(parte==='banco'){
    const unidades=new Map();
    for(const l of d.banco)unidades.set(l.item,(unidades.get(l.item)||0)+l.qtd);
    const livres=new Set(),avulsas=new Map();
    for(const l of d.banco)if(l.qtd===1){
      const k=l.item+'|'+l.atributos;
      avulsas.set(k,(avulsas.get(k)||0)+1);
    }
    corpo=html`${note('O primeiro depósito exige validação do operador no Gremory pessoal. Após retirar, você pode redepositar por 24 horas se a unidade continuar intacta no Gremory. Para retirar, desfaça o pacote e escolha quem receberá cada unidade.')}
    ${card('Saldo de joias',html`<div class="b9stats">${Object.entries(nomes).map(([k,v])=>html`<div>${v}<strong>${n(unidades.get(+k)||0)}</strong></div>`)}</div>`)}
    ${card('Depósitos disponíveis',table(['Personagem','Unidade','Validação até','Ação'],d.depositos.map(x=>[x.nome,x.atributos,date(x.fim),formulario('depositar','Depositar',x.id,'',x.nome)]),'Nenhuma unidade liberada. A contagem da mochila aparece em Joias.'))}
    ${!d.banco.length?muted('Seu banco está vazio. Depois do primeiro depósito, escolha um lote para transferir, sacar ou anunciar.'):''}
    ${grid(d.banco.map(l=>{
      const k=l.item+'|'+l.atributos,agrupar=nomes[l.item]&&l.qtd===1&&!livres.has(k);
      const tamanhos=[10,20,30].filter(q=>q<=avulsas.get(k));
      if(agrupar)livres.add(k);
      return card(titulo(l),html`<p>${l.atributos}</p>${muted('Lote '+l.id.slice(0,8))}
        ${l.qtd>1?formulario('desfazer','Desfazer pacote',l.id):formulario('sacar','Retirar pelo Gremory',l.id,personagem)}
        ${agrupar&&tamanhos.length?formulario('agrupar','Criar pacote',l.id,html`<label>Joias iguais<select name="num">${tamanhos.map(q=>html`<option>${q}</option>`)}</select></label>`):''}
        ${formulario('transferir','Transferir lote',l.id,inputNome)}
        ${formulario('anunciar','Publicar anúncio',l.id,html`<label>Modalidade<select name="tipo"><option value="direta">Venda direta · ${taxas.direta}%</option><option value="leilao">Leilão · ${taxas.leilao}%</option></select></label>
          ${valor('Preço inicial em Zen',2)}<output aria-live="polite"></output><label>Prazo em horas<input name="horas" type="number" min="1" max="720" value="24" required></label>`)}`);
    }))}`;
  }
  if(parte==='mercado'){
    corpo=html`${note('Anuncie a partir do banco. Vendas usam Zen do baú principal. Um lance reserva o valor e devolve a oferta superada. A liquidação aguarda as contas livres.')}
    <div class="fields"><label>Buscar item ou atributo<input id="b9filtro" type="search"></label>
      <label>Modalidade<select id="b9modo"><option value="">Todas</option><option value="direta">Venda direta</option><option value="leilao">Leilão</option><option value="propria">Minhas ofertas</option></select></label></div>
    ${link('central/banco','Anunciar uma joia do banco','btn')}
    <p role="status" id="b9contagem">${d.ofertas.length?n(d.ofertas.length)+(d.ofertas.length===1?' anúncio':' anúncios'):'Nenhum anúncio ativo. Confira também as lojas do jogo.'}</p>
    ${link('mercado','Consultar lojas do jogo')}
    <div class="grid">${d.ofertas.map(l=>html`<section class="card" data-oferta="${l.modo}" data-propria="${l.minha?'1':'0'}">
      <h2>${titulo(l)}</h2>${pill(l.modo==='direta'?'Venda direta':'Leilão')} ${l.minha?pill('Seu anúncio'):l.lider?pill('Seu lance lidera'):''}
      <p>${l.atributos}</p>${line(l.lance?'Lance atual':'Preço',n(l.lance||l.minimo)+' Zen')}

      ${line('Taxa do vendedor',l.taxa+'%')}

      ${line('Encerra em',date(l.fim))}
      ${l.venceu?muted('Aguardando liquidação'):l.minha?(!l.lance?formulario('cancelar','Cancelar anúncio',l.id,'','',0,true):''):
        l.modo==='direta'&&s.zen<l.minimo?muted('Saldo insuficiente no baú.'):l.modo==='direta'?formulario('comprar','Comprar por '+n(l.minimo)+' Zen',l.id,'','',l.minimo):
        l.lider?muted('Seu lance está na frente.'):l.lance>=2000000000?muted('Lance máximo atingido.'):s.zen<(l.lance?l.lance+1:l.minimo)?muted('Saldo insuficiente no baú.'):formulario('lance','Reservar lance',l.id,valor('Lance em Zen',l.lance?l.lance+1:l.minimo))}</section>`)}</div>
    ${card('Preços negociados',table(['Data','Item','Atributos','Modalidade','Zen'],d.vendas.map(l=>[date(l.dia),titulo(l),l.atributos,l.modo,n(l.preco)]),'Ainda não há vendas concluídas.'))}`;
  }
  if(parte==='extrato')corpo=card('Últimos movimentos',table(['Data','Movimento','Zen','Taxa','GP','Protocolo'],d.extrato.map(r=>[
    date(r.dia),r.descricao,n(r.zen),n(r.taxa),n(r.gp),r.chave.slice(0,12)])));
  ctx.mount=()=>{
    if(parte==='mercado'){
      const busca=$('#b9filtro'),modo=$('#b9modo');
      busca.oninput=modo.onchange=()=>{
        let total=0;
        for(const el of main.querySelectorAll('[data-oferta]')){
          el.hidden=!(norm(el.textContent).includes(norm(busca.value))&&(!modo.value||(modo.value==='propria'?el.dataset.propria==='1':el.dataset.oferta===modo.value)));
          if(!el.hidden)total++;
        }
        $('#b9contagem').textContent=total===0?'Nenhum anúncio com estes filtros.':n(total)+(total===1?' anúncio':' anúncios');
      };
    }
    for(const form of main.querySelectorAll('.b9op')){
      const seq=generation,btn=$('button[type=submit]',form),msg=$('.actionmsg',form);
      if(form.dataset.op==='anunciar'){
        const prever=()=>{
          const preco=form.elements.num.valueAsNumber,pct=taxas[form.elements.tipo.value];
          const taxa=Math.ceil(preco*pct/100);
          $('output',form).textContent=preco>=2&&Number.isInteger(preco)&&Number.isInteger(pct)?
            'Taxa de '+n(taxa)+' Zen. Você recebe '+n(preco-taxa)+' Zen no baú se vender por esse valor.':'';
        };
        form.addEventListener('input',prever);
        form.addEventListener('change',prever);
      }
      let pedido=null,anterior=null;
      form.onsubmit=async ev=>{
        ev.preventDefault();ev.stopPropagation();
        if(btn.disabled)return;
        const campos=new FormData(form),v=k=>String(campos.get(k)||'').trim(),p=form.dataset;
        const args=[p.ref,v('nome')||p.nome,v('num')||p.num,v('tipo'),v('horas')||'0',v('edicao')];
        const alvo=Array.from(form.querySelectorAll('input,select')).map(x=>x.tagName==='SELECT'?x.selectedOptions[0]?.textContent:x.value).join(' · ');
        if(!confirm([btn.textContent,p.nome,alvo,p.ref?'Referência '+p.ref.slice(0,8):''].filter(Boolean).join('\n')))return;
        if(anterior!==JSON.stringify(args)){
          pedido=crypto.randomUUID().replaceAll('-','');anterior=JSON.stringify(args);
        }
        btn.disabled=true;msg.textContent='Conferindo…';
        try{
          const r=await post('central',[p.op,pedido,...args,'confirmo']);
          if(seq===generation){toast(r.mensagem);await navigate();}
        }catch(e){msg.textContent=e.message;btn.disabled=false;}
      };
    }
  };
  return page(abas[chave],html`${topo}${saldos}${aviso}${corpo}${atalhos}`);
}
