// Dados da sessão atual. Usar somente os valores de leitura retornados pelo servidor.
async function carteiraConta(ctx,user) {
  const [d,config]=await Promise.all([get('carteira'),optional('regras')]);
  const navConta=playerNav(user,'carteira');
  if(d.indisponivel) return page('Baús e lojas',html`${navConta}${unavailable()}`);
  const a=user.conta, serv=config?.servicos;
  const faltando=Object.entries({baus:'baús',lojas:'lojas',precos:'preços',produtos:'Cash Shop',itens:'registro de itens'}).filter(([k])=>!Array.isArray(d[k]));
  for(const [k] of faltando)d[k]=[];
  const vazio=(k,texto)=>faltando.some(([x])=>x===k)?'Fonte indisponível nesta instalação.':texto;
  const taxas=serv && [serv.mercadoPct,serv.leilaoPct].every(x=>Number.isFinite(x)&&x>=0&&x<=100);
  const nomes=unique(user.personagens.map(x=>x.nome));
  const porPersonagem=nome=>row=>!nome||row.personagem===nome;
  const records=(nome,q)=>{
    const itens=d.itens.filter(porPersonagem(nome)).filter(i=>norm(i.item).includes(q));
    const lojas=d.lojas.filter(porPersonagem(nome)), precos=d.precos.filter(porPersonagem(nome));
    return html`${card('Lojas pessoais',table(['Personagem','Loja','Estado salvo','Tipo de venda'],
      lojas.map(x=>[x.personagem,x.loja,n(x.estado),n(x.tipo)]),vazio('lojas','Nenhuma loja salva para esta seleção.'),'pairs'))}
      ${card('Preços por posição',html`${muted('Até 200 registros. O tipo da loja define a moeda do valor. Os códigos são os gravados pelo servidor.')}
        ${table(['Personagem','Posição','Valor','Bless','Soul','Chaos'],precos.map(x=>[x.personagem,n(x.posicao),n(x.valor),n(x.bless),n(x.soul),n(x.chaos)]),vazio('precos','Sem preços salvos.'),'pairs')}`)}
      ${card('Registro de itens',html`${muted('As últimas 50 entradas do registro da conta podem incluir itens que já saíram da mochila. Horários do banco do jogo.')}
        ${table(['Personagem','Item','Nível','Registro'],itens.map(x=>[x.personagem,x.item,n(x.nivel),x.dataRegistro]),vazio('itens','Nenhum item encontrado nesta seleção.'),'pairs')}`)}`;
  };
  ctx.mount=()=>{
    const nome=$('#verPersonagem'), q=$('#verItem');
    const atualizar=()=>show($('#registrosConta'),records(nome.value,norm(q.value.trim())));
    nome.onchange=atualizar;q.oninput=atualizar;
    if(taxas) calculate('vendaConta',({vendaZen,tarifa})=>{
      const taxa=vendaZen*tarifa/100;
      return n(taxa)+' Zen de taxa · '+n(vendaZen-taxa)+' Zen líquidos';
    });
  };
  return page('Baús e lojas',html`${navConta}
    ${grid([
      card('Moedas da conta',html`${line('Goblin Points',n(a.gp))}${line('WCoinC',n(a.wcoinC))}${line('WCoinP',n(a.wcoinP))}${link('planos','Consultar benefícios')}`),
      card('Zen guardado',html`${table(['Baú','Zen'],d.baus.map(b=>[b.numero==null?b.tipo:b.tipo+' '+b.numero,n(b.zen)]),vazio('baus','Nenhum baú salvo.'),'pairs')}
        ${muted('Depósitos e saques continuam no jogo.')}`),
      card('Personagens',table(['Nome','Zen','Ruud'],user.personagens.map(c=>[c.nome,n(c.zen),n(c.ruud)]),'Crie um personagem no cliente.','pairs'))
    ])}
    ${detail('Produtos registrados na loja da conta',html`${muted('Até 50 registros do inventário da Cash Shop. O histórico completo de pagamentos depende de um comprovante de compra.')}
      ${table(['Produto','Tipo','Pacote','Valor'],d.produtos.map(x=>[n(x.produto),n(x.tipo),n(x.pacote),n(x.valor)]),vazio('produtos','Nenhum produto registrado.'),'pairs')}`)}
    ${link('mercado/minhas','Divulgar preço no mercado','btn')}
    ${note('As lojas mostram o último estado salvo. A venda, a retirada de itens e o resgate acontecem no jogo.')}
    <div class="fields">${select('verPersonagem','Filtrar lojas, preços e itens',[['','Todos os personagens'],...nomes])}
      <label>Buscar no registro de itens<input id="verItem" type="search" maxlength="80" placeholder="Nome do item"></label></div>
    <div id="registrosConta">${records('','')}</div>
    ${taxas?calcBox('vendaConta','Simular uma venda em Zen',[
      number('vendaZen','Preço anunciado',1000000,1,2000000000),
      select('tarifa','Taxa prevista',[[serv.mercadoPct,'Mercado · '+n(serv.mercadoPct)+'%'],[serv.leilaoPct,'Leilão · '+n(serv.leilaoPct)+'%']])
    ],'Estimativa sem arredondamento. A compra de itens anunciados no mural acontece no jogo.') : ''}
    ${muted('Consulta de lojas e baús em '+date(d.instante))}`,
    'A conta pode continuar jogando durante a consulta. O valor exibido muda quando o servidor salva o progresso.');
}

async function indicacoes(ctx,user) {
  const d=await get('indicacoes'), menu=playerNav(user,'indicacoes');
  if(d.indisponivel) return page('Indicações',html`${menu}${note('A indicação só está disponível para contas comuns ativas neste portal.')}`);
  const tempo=d.conta?.segundos==null?'Sem registro':n(Math.floor(Number(d.conta.segundos)/60))+' min';
  const convite=d.codigo?html`<p><code>${d.codigo}</code></p>
      <button type="button" data-copy="${d.codigo}">Copiar código</button>`:
    html`<form method="post" data-action="gerarcodigo">${submit('Gerar meu código')}</form>`;
  const vinculo=d.vinculo?html`${line('Indicação registrada',date(d.vinculo))}
      ${d.marco?html`${line('Aumento no maior contador de resets',n(Math.max(0,Number(d.conta?.resets??0)-d.marco.resets)))}
        ${line('Caça com abates após o dia do convite',n(Math.floor(d.marco.segundos/60))+' min')}
        ${muted('A contagem usa os dias após '+d.marco.desde.split('-').reverse().join('/')+' no relógio do servidor. O primeiro dia é excluído para não somar caça anterior ao vínculo.')}`:
        muted('Vínculo registrado sem marco inicial. O histórico anterior não será tratado como progresso novo.')}`:
    html`<form method="post" data-action="vincular">
      <label>Código de quem convidou você<input name="convite" minlength="16" maxlength="16" pattern="[a-fA-F0-9]{16}" required
        title="16 caracteres, usando os números de 0 a 9 e as letras de A a F" autocomplete="off" spellcheck="false"></label>
      ${muted('Cada conta pode aceitar um único convite. O vínculo é permanente neste portal.')}
      ${submit('Aceitar convite')}</form>`;
  return page('Indicações',html`${menu}
    ${grid([card('Convidar amigos',html`${convite}${line('Convites aceitos',n(d.aceitos)+' / '+n(d.limite))}
        ${muted('Envie apenas o código. A pessoa convidada precisa acessar sua própria conta neste mesmo portal local.')}`),
      card('Quem convidou você',vinculo),
      card('Progresso da sua conta',html`${line('Maior contador de resets',n(d.conta?.resets))}
        ${line('Caça registrada',tempo)}${line('Meta prevista',n(d.horas)+' h de atividade e '+n(d.resets)+' reset(s)')}
        ${link('progresso','Acompanhar meu progresso')}`)])}
    ${note('A indicação registra o vínculo. A premiação segue desligada até o servidor conseguir confirmar atividade real e garantir pagamento único. O tempo de caça é só uma referência.')}`,
    'O código de convite é pessoal e não dá acesso à conta ou ao jogo.');
}