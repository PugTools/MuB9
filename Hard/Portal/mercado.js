// O navegador só escolhe uma referência do catálogo. Os preços vêm da loja no banco.
async function mercado(ctx) {
  const minhas=ctx.arg==='minhas';
  const historico=/^historico(?:\/(\d{1,3}-\d{1,5}))?$/.exec(ctx.arg);
  const topo=html`${guideNav('mercado')}<div class="split">${nav({mercado:'Mural de preços','mercado/historico':'Histórico','mercado/minhas':'Meus anúncios','central/mercado':'Marketplace e leilões',itens:'Catálogo',carteira:'Baús e lojas'},minhas?'mercado/minhas':historico?'mercado/historico':'mercado')}${refresh}</div>`;
  const titulo=minhas?'Meus anúncios':historico?'Histórico de preços':'Lojas pessoais';
  if(ctx.arg&&!minhas&&!historico) return page('Página não encontrada',link('mercado','Ver o mural'));
  let d;
  try{d=await get(minhas?'ofertas':'mercado');}
  catch(e){
    if(minhas&&e.status===401){ctx.session='Entrar';return login('mercado');}
    throw e;
  }
  if(d.expirada){ctx.session='Entrar';return login('mercado');}
  if(d.indisponivel) return page(titulo,html`${topo}${note('O mural está indisponível neste ambiente.')}`);
  const base=await optional('itens');
  const itensPublicos=base?.itens||[];
  const catalogo=new Map(itensPublicos.map(i=>[i.chave,i]));
  const nomeItem=i=>i.pt||translated(itemLabels,i.nome)||i.chave;
  const itemDeclarado=chave=>{
    const i=catalogo.get(chave);
    return link('itens/'+chave,html`<div><b>${i?nomeItem(i):chave}</b>
      <small>${i&&i.nome!==nomeItem(i)?i.nome+' · ':''}${chave}</small></div>`);
  };
  const joias=p=>[[p.bless,'Bless'],[p.soul,'Soul'],[p.chaos,'Chaos']]
    .filter(([v])=>v>0).map(([v,nome])=>n(v)+' '+nome).join(' · ')||'—';
  const precoTexto=p=>['Valor '+n(p.valor),'tipo '+n(p.tipo),joias(p)].join(' · ');
  const resumo=p=>p.personagem+' · posição '+n(p.posicao)+' · '+precoTexto(p);
  const aviso=note(html`<b>Confirme o item e a moeda no jogo.</b> O vendedor indica qual item corresponde à posição. O portal lê o preço salvo, sem verificar os atributos do item ou se a loja continua aberta. Compra, pagamento e entrega acontecem na loja pessoal do jogo.`);
  const info=muted('O tipo de venda e o estado são códigos do servidor. O campo Valor não identifica a moeda por si só. Os números das joias são os valores salvos por tipo.');
  const tabela=linhas=>table(['Item informado','Vendedor','Posição','Estado','Tipo','Valor','Joias','Fim do anúncio',...(minhas?['Ação']:[])],
    linhas.map(({preco:p,item,expira,id})=>[html`${itemDeclarado(item)}${link('mercado/historico/'+item,'Ver histórico')}`,p.personagem,n(p.posicao),n(p.estado),n(p.tipo),n(p.valor),joias(p),date(expira),
      ...(minhas?[html`<button type="button" class="outline" data-retirar="${id}" aria-label="Retirar anúncio de ${p.personagem}, posição ${p.posicao}">Retirar</button>`]:[])
    ]),minhas?'Você não tem anúncios publicados.':'Sem anúncios nesta seleção.','pairs');
  if(historico){
    const politica=muted('Últimos '+n(d.diasHistorico)+' dias do calendário de São Paulo, até '+n(d.maxHistorico)+' preços distintos. Mesmo dia, código, tipo e valores contam uma vez.');
    const avisoHistorico=note(html`<b>Preços pedidos pelos vendedores.</b> Entram aqui apenas os anúncios autorizados para o histórico. A lista não comprova vendas, disponibilidade, atributos ou quantidade negociada.`);
    if(!d.historico)return page(titulo,html`${topo}${note('Histórico indisponível. Os anúncios atuais continuam no mural.')}${politica}`);
    const lista=d.historico.map(p=>{
      const i=catalogo.get(p.item);
      return {...p,busca:norm([p.item,i?.nome,i?nomeItem(i):''].join(' '))};
    });
    if(!lista.length)return page(titulo,html`${topo}${avisoHistorico}
      ${card('Ainda sem histórico',html`${muted('Ao publicar no mural, o vendedor pode autorizar o registro dos preços sem identificação do jogador.')}
        ${link('mercado','Ver anúncios atuais')}`)}${politica}`);
    const tipos=unique(lista.map(o=>o.tipo));
    const combinacao=p=>[p.bless,p.soul,p.chaos].join('/');
    const combinacoes=Array.from(new Map(lista.map(p=>[combinacao(p),joias(p)==='—'?'Sem joias':joias(p)])));
    const datas=lista.map(x=>x.dia).sort();
    const campoDia=(id,t)=>html`<label>${t}<input id="${id}" type="date" min="${datas[0]}" max="${datas[datas.length-1]}"></label>`;
    const filtro=listControls('Item ou código',[
      select('historicoTipo','Tipo de venda',[['','Todos os tipos'],...tipos.map(t=>[t,'Código '+t])]),
      select('historicoJoia','Joias',[['','Todas as combinações'],...combinacoes]),
      select('historicoOrigem','Identificação',[['','Todas'],['registro','Nome no registro'],['declarado','Só declarado']]),
      campoDia('historicoDe','De'),campoDia('historicoAte','Até')
    ]);
    ctx.mount=()=>{
      if(historico[1])$('#query').value=historico[1];
      const faixa=$('#historicoFaixa');
      paginate(q=>{
        const tipo=$('#historicoTipo').value,joia=$('#historicoJoia').value,origem=$('#historicoOrigem').value;
        const de=$('#historicoDe').value,ate=$('#historicoAte').value;
        const registros=lista.filter(p=>(!q||(/^\d+-\d+$/.test(q)?p.item===q:p.busca.includes(q)))
          &&(!tipo||String(p.tipo)===tipo)&&(!de||p.dia>=de)&&(!ate||p.dia<=ate)
          &&(!joia||combinacao(p)===joia)
          &&(!origem||(origem==='registro')===p.registro));
        const base=registros[0];
        const comparaveis=base&&registros.every(p=>['item','tipo','bless','soul','chaos'].every(k=>p[k]===base[k]));
        if(de&&ate&&de>ate)show(faixa,note('A data inicial deve vir antes ou no mesmo dia da data final.'));
        else if(comparaveis){
          const valores=registros.map(p=>p.valor);
          show(faixa,card('Faixa de valores anunciados',html`${line('Menor valor',n(Math.min(...valores)))}
            ${line('Maior valor',n(Math.max(...valores)))}${line('Dias com registro',n(unique(registros.map(p=>p.dia)).length))}
            ${muted('Mesmo código de item e mesmo tipo de venda, com a mesma quantidade de cada joia. Os atributos dos itens podem variar.')}`));
        }else show(faixa,registros.length?muted('Para ver o menor e o maior valor, filtre até restar um só código, tipo de venda e combinação de joias.'):'');
        return registros;
      },rows=>table(['Dia','Item informado','Identificação','Tipo','Valor','Joias'],rows.map(p=>[
        p.dia.split('-').reverse().join('/'),itemDeclarado(p.item),p.registro?'Nome no registro':'Só declarado',n(p.tipo),n(p.valor),joias(p)
      ]),'Sem preços nesta seleção.','pairs'),15);
    };
    return page(titulo,html`${topo}${avisoHistorico}${politica}
      ${muted('“Nome no registro” indica que o nome do catálogo também apareceu no registro de item para aquele serial e vendedor. “Só declarado” indica o código escolhido pelo vendedor. Confira o item dentro do jogo.')}
      <div id="historicoFaixa" aria-live="polite"></div>${filtro}${info}`);
  }
  if(!minhas){
    if(d.leitura===false)return page(titulo,html`${topo}${note('A loja está sem reconferência. Atualize para consultar preços atuais.')}${link('mercado/historico','Consultar histórico')}`);
    const registros=d.ofertas.map(o=>{
      const i=catalogo.get(o.item);
      return {...o,busca:norm([o.item,o.preco.personagem,i?.nome,i?nomeItem(i):''].join(' '))};
    });
    const tipos=unique(registros.map(o=>o.preco.tipo));
    if(registros.length)ctx.mount=()=>{
      // Uma aba antiga nunca fica apresentando um preço indefinidamente como recente.
      const inicio=Date.now();
      const prazo=Math.min(60000,...registros.map(o=>Math.max(0,Date.parse(o.expira)-Date.parse(d.instante))));
      const resultado=$('#muralAtual');
      paginate(q=>{
        const tipo=$('#muralTipo').value, moeda=$('#muralJoia').value, teto=$('#muralMax').value;
        return registros.filter(({preco:p,busca})=>busca.includes(q)&&(!tipo||String(p.tipo)===tipo)
          &&(!moeda||p[moeda]>0)&&(teto===''||p.valor<=Number(teto)));
      },tabela,15);
      timer=setInterval(()=>{
        if(Date.now()-inicio<prazo) return;
        clearInterval(timer);
        show(resultado,html`${note('Atualize para conferir os anúncios e preços atuais.')}${refresh}`);
      },1000);
    };
    return page(titulo,html`${topo}${aviso}
      <div class="head"><p>Consulta de ${date(d.instante)}</p>${link('mercado/minhas','Divulgar um preço','btn')}</div>
      <div id="muralAtual">${registros.length?listControls('Item, código ou personagem',[
        select('muralTipo','Tipo de venda',[['','Todos os tipos'],...tipos.map(t=>[t,'Código '+t])]),
        select('muralJoia','Valores em joias',[['','Todos'],['bless','Bless'],['soul','Soul'],['chaos','Chaos']]),
        html`<label>Valor máximo<input id="muralMax" type="number" min="0" step="1" placeholder="Sem limite"></label>`
      ]):card('Mural sem anúncios',muted('Somente preços divulgados pelos próprios vendedores aparecem aqui. As lojas no jogo podem ter outras ofertas.'))}</div>
      ${info}`,'Consulte preços que os vendedores autorizaram divulgar neste portal por até '+n(d.minutos)+' minutos.');
  }
  ctx.session='Meu painel';
  const disponiveis=d.disponiveis, pode=d.leitura&&disponiveis.length&&itensPublicos.length&&d.publicados.length<d.limite;
  const linhas=itensPublicos.map(i=>({i,busca:norm([i.chave,nomeItem(i),i.nome].join(' '))}));
  const selecionar=pode?html`
    ${select('muralPos','Posição e preço salvos',disponiveis.map(({id,preco})=>[id,resumo(preco)]))}
    <div id="muralPreco"></div>
    <label>Buscar no catálogo<input type="search" id="muralBusca" maxlength="90" autocomplete="off" placeholder="Ex. 5-151 ou Cajado"></label>
    <div id="muralEscolha"></div>
    <p id="muralConferir"></p>
    <label class="row"><span><input type="checkbox" id="muralGuardar" autocomplete="off"></span>Também autorizo guardar no histórico o dia, código de item, indicação de registro, tipo e preços sem identificar o jogador.</label>
    ${muted('O histórico exibe os últimos '+n(d.diasHistorico)+' dias. Retirar o anúncio ou sair do portal preserva esse registro. Registros vencidos saem do arquivo na próxima gravação.')}
    <button type="button" id="muralPublicar" disabled>Autorizar divulgação</button>
    ${muted('Seleção disponível até '+date(d.validoAte)+'. Atualize a lista se o preço mudar ou a seleção vencer.')}`:
    muted(!d.leitura?'Sem acesso aos preços agora. Você ainda pode retirar anúncios.':
      d.publicados.length>=d.limite?'Limite de anúncios atingido. Retire um anúncio antes de publicar outro.':
      !itensPublicos.length?'Aguarde o catálogo ficar disponível.':
      'Nenhuma posição disponível para divulgar. Abra uma loja no jogo, defina o preço e aguarde o salvamento. Posições sem identificação segura ficam de fora.');
  ctx.mount=()=>{
    const msg=$('#muralMensagem'), gerenciar=$('#muralGerenciar');
    let enviando=false;
    async function acao(campos,texto){
      if(enviando||!confirm(texto))return;
      enviando=true;
      const seq=generation;
      msg.textContent='Aguarde…';
      try{
        const resposta=await post('oferta',campos);
        if(seq!==generation)return;
        toast(campos[0]==='revogar'?'Anúncio retirado.':campos[4]==='historico'?
          (resposta.historico?'Anúncio publicado e preço registrado.':'Anúncio publicado. O histórico não pôde ser salvo.'):'Preço divulgado só no mural.');
        await navigate();
      }catch(e){
        msg.textContent=e.message;toast(e.message);
        if(campos[0]==='publicar')$('#muralPublicar',gerenciar).disabled=true;
      }finally{enviando=false;}
    }
    gerenciar.onclick=ev=>{
      const btn=ev.target.closest('button[data-retirar]');
      if(!btn)return;
      const atual=d.publicados.find(o=>o.id===btn.dataset.retirar);
      if(atual)acao(['revogar',atual.id],'Retirar do mural o anúncio de '+atual.preco.personagem+' na posição '+atual.preco.posicao+'? Sua loja no jogo continuará como está.');
    };
    if(!pode)return;
    const input=$('#muralBusca'), botao=$('#muralPublicar'), escolha=$('#muralEscolha'), pos=$('#muralPos');
    const atual=()=>disponiveis.find(o=>o.id===pos.value);
    const item=()=>catalogo.get($('#muralItem')?.value);
    function mostrarPreco(){
      const oferta=atual();
      show($('#muralPreco'),oferta?html`${line('Vendedor',oferta.preco.personagem)}${line('Posição',n(oferta.preco.posicao))}
        ${line('Estado salvo',n(oferta.preco.estado))}${line('Preço salvo',precoTexto(oferta.preco))}`:'');
      botao.disabled=!item()||!oferta;
    }
    function mostrarItem(){
      $('#muralGuardar').checked=false;
      const i=item();
      show($('#muralConferir'),i?html`Item que você declara · ${nomeItem(i)} (${i.chave})`:'');
      botao.disabled=!i||!atual();
    }
    function buscar(){
      const q=norm(input.value.trim());
      const opcoes=q?linhas.filter(({busca,i})=>/^\d+-\d+$/.test(q)?i.chave===q:busca.includes(q)):[];
      show(escolha,!q?muted('Digite um nome ou código para localizar o item.'):opcoes.length?html`
        ${select('muralItem','Item que você está oferecendo',[['','Escolha um item'],...opcoes.slice(0,40).map(({i})=>[i.chave,nomeItem(i)+' · '+i.chave])])}
        ${opcoes.length>40?muted('Mostrando 40 resultados. Refine a busca ou informe o código completo.'):''}`:muted('Nenhum item encontrado.'));
      mostrarItem();
    }
    input.oninput=buscar;
    escolha.onchange=mostrarItem;
    pos.onchange=()=>{input.value='';buscar();mostrarPreco();};
    botao.onclick=()=>{
      const i=item(),o=atual();
      if(!i||!o)return;
      const guardar=$('#muralGuardar').checked;
      acao(['publicar',o.id,i.chave,'autorizo',...(guardar?['historico']:[])],
        'Confirmo que minha loja oferece '+nomeItem(i)+' ('+i.chave+'). Autorizo exibir neste portal por até '+d.minutos+' minutos o personagem, a posição, os códigos de estado e tipo e os preços salvos.\n\n'+resumo(o.preco)+
        (guardar?'\n\nTambém autorizo o histórico de preços sem identificação do jogador, mesmo após retirar o anúncio.':'\n\nSem registro no histórico.'));
    };
    buscar();mostrarPreco();
  };
  return page(titulo,html`${topo}${aviso}
    <div id="muralGerenciar">
      ${card('Divulgações autorizadas',html`${!d.leitura?note('Sem reconferência agora. A lista abaixo mostra apenas as suas autorizações.'):''}${tabela(d.publicados)}
        ${muted('Limite de '+n(d.limite)+' anúncios por conta neste portal. A divulgação expira em até '+n(d.minutos)+' minutos, mesmo se você sair da conta. Fechar o portal encerra todas as divulgações.')}`)}
      ${card('Divulgar uma posição',html`${selecionar}<div id="muralMensagem" class="actionmsg" role="alert"></div>`)}
    </div>${info}${link('carteira','Consultar preços salvos na conta')}`,'Os anúncios são opcionais. Retirá-los do mural não altera a loja no jogo.');
}
