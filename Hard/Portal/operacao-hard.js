// Escopo privado de hard.js. O servidor também autentica a consulta.
async function operacaoHard(ctx,user) {
  if(!user?.admin)return page('Acesso restrito',note('Entre com sua autorização administrativa.'));
  const d=await get('operacao');
  const topo=html`${playerNav(user,'operacao')}${nav({'admin/resumo':'Visão geral','admin/economia':'Histórico de Zen','operacao':'Operação','admin/auditoria':'Auditoria'},'operacao')}`;
  if(d.teste)return page('Operação',html`${topo}${note('Homologação. A leitura do servidor e dos bancos está desativada nesta página.')}`);
  const faixas={'-3':'Sem vínculo válido','-2':'Login repetido','-1':'Saldo para revisar',0:'Sem Zen',1:'1 a 999.999',2:'1 milhão a menos de 10 milhões',3:'10 a menos de 100 milhões',4:'100 a menos de 500 milhões',5:'500 milhões ou mais'};
  const canais={TRADE:'Trocas',CHAOS_MIX:'Combinações',CASH_SHOP:'Loja',COMMAND:'Comandos',HACK:'Segurança'};
  const mostraDia=v=>String(v).split('-').reverse().join('/');
  const porta=(valor,ativa)=>valor==null?'—':valor+(ativa==null?' · sem leitura':ativa?' · em escuta':' · sem escuta');
  const a=d.atividade?.[0];
  const saldo=d.patrimonio?.filter(r=>r.faixa>=0);
  const soma=(arr,key)=>arr?.reduce((acc,r)=>acc+BigInt(r[key]),0n);
  const movimento=d.castelo?.map(r=>[mostraDia(r.dia),n(r.lancamentos),n(r.entrada),n(r.saida),n(r.liquido)]);
  const diario=d.caca?.map(r=>[mostraDia(r.dia),n(r.registros),n(r.abates),n(r.experiencia),n(r.segundos)]);
  return page('Operação e economia',html`${topo}
    ${muted('Leitura iniciada em '+date(d.utc)+' · Brasília. Atualizar reutiliza os dados por até 15 segundos. O traço indica ausência de leitura.')}
    ${d.avisos.length?note(html`<strong>Conferir na operação</strong><ul>${d.avisos.map(x=>html`<li>${x}</li>`)}</ul>`):''}
    <h2>Serviços e ocupação</h2>
    ${table(['Serviço','Instâncias','TCP','UDP do Connect','Desde','Memória em MiB'],d.servicos.map(r=>[
      r.nome,n(r.instancias),porta(r.porta,r.tcpAtivo),porta(r.udp,r.udpAtivo),date(r.desde),n(r.memoria)
    ]),undefined,'pairs')}
    ${muted('Cada executável é identificado pela sua pasta. A escuta indica a porta local no Windows. A titularidade do processo e o acesso externo dependem de verificação separada.')}
    ${table(['Mundo','Fila agora','Jogadores','Ataques offline','Lojas offline','Monstros','Vagas de monstros'],d.servicos.filter(r=>r.mundo).map(r=>[
      r.nome,n(r.fila),n(r.jogadores),n(r.ataques),n(r.lojas),r.limite==null?'—':n(r.criaturas)+' / '+n(r.limite),r.limite==null?'—':n(r.limite-r.criaturas)
    ]),undefined,'pairs')}
    ${muted('Contadores das janelas dos mundos. Os jogadores podem incluir atividades offline. Confira os três contadores antes de programar uma parada.')}
    <h2 class="stacked">Fila do mundo normal</h2>
    ${d.filaMundo?.length?html`
      ${muted('Até 60 intervalos dos últimos 15 minutos. O pico é a maior fila observada na janela do servidor. A coluna Cliente registra em quantas amostras o jogo estava aberto neste PC.')}
      ${table(['Fim do intervalo','Pico','Horário do pico','Média','Com fila','Cliente'],d.filaMundo.map(r=>[
        date(r.fim),n(r.pico),new Date(r.picoEm).toLocaleTimeString('pt-BR',{timeZone:zone}),n(r.media),
        n(r.comFila)+' / '+n(r.amostras),n(r.cliente)+' / '+n(r.amostras)]))}
      ${muted('Compare o horário da falha de magia com o pico de fila. O contador sozinho não mede latência, quadros por segundo ou dano.')}`:
      muted('Sem amostras recentes. Abra Monitorar MU.cmd e mantenha a janela aberta durante a partida.')}
    <h2 class="stacked">Recibos de Zen</h2>
    ${muted('Últimos 30 dias em UTC. Depósitos e saques pelo operador apenas transferem Zen entre mochila e baú. A movimentação nativa do jogo fica fora deste extrato.')}
    ${d.bancoZen?table(['Dia UTC','Movimentos','Depósitos','Saques'],d.bancoZen.map(r=>[mostraDia(r.dia),n(r.movimentos),n(r.depositos),n(r.saques)]),'Nenhuma movimentação do operador no período.'):unavailable()}
    <h2 class="stacked">Estoque salvo</h2>
    ${grid([
      card('Patrimônio em Zen',saldo?html`${line('Contas conciliadas',n(soma(saldo,'grupos')))}${line('Zen nessas contas',n(soma(saldo,'zen')))}
        ${muted('Mochilas, baú principal e extras. Grupos sem vínculo único ou com dados inválidos ficam fora desta soma.')}${link('admin/economia','Ver evolução semanal e mensal')}`:unavailable()),
      card('Outras moedas',a?html`${line('Goblin Points',n(a.gp))}${line('WCoin C',n(a.wcoinC))}${line('WCoin P',n(a.wcoinP))}${line('Ruud dos personagens',n(a.ruud))}
        ${muted('Saldos da loja em '+n(a.registrosLoja)+' registros e Ruud salvo nas mochilas. Cada moeda tem unidade própria.')}`:unavailable())
    ])}
    ${d.patrimonio?table(['Faixa em Zen','Grupos por login','Zen gravado'],d.patrimonio.map(r=>[faixas[r.faixa]||'Revisar',n(r.grupos),n(r.zen)]),undefined,'pairs'):unavailable()}
    <h2 class="stacked">Mercado e progressão</h2>
    ${a?grid([
      card('Preços salvos',html`${line('Registros de loja pessoal',n(a.lojas))}${line('Posições com preço',n(a.precos))}${line('Soma do campo Value',n(a.valor))}
        ${line('Somas JoB / JoS / JoC',[n(a.joB),n(a.joS),n(a.joC)].join(' / '))}
        ${muted('Valores pedidos em registros da loja pessoal. A validade dos anúncios, as vendas concluídas e a quantidade de joias em estoque permanecem indeterminadas.')}`),
      card('Contadores salvos',html`${line('Registros de evento',n(a.registrosEvento))}${line('Entradas contabilizadas',n(a.entradas))}${line('Resets dos personagens',n(a.resets))}
        ${muted('Os contadores podem ser reiniciados. Não há data ou preço individual aqui para calcular o gasto diário.')}`)
    ]):unavailable()}
    <h2 class="stacked">Tesouraria do castelo</h2>
    ${muted('Últimos 30 dias do SQL, incluindo hoje. Entradas e saídas seguem o sinal de cada lançamento no cofre do castelo. Transferências apenas mudam a posse.')}
    ${movimento?table(['Dia','Lançamentos','Entradas em Zen','Saídas em Zen','Variação líquida'],movimento,'Nenhum lançamento no período.','pairs'):unavailable()}
    ${note('A variação dos saldos pode incluir correções e transferências. As fontes atuais não separam criação e destruição de Zen, taxas, preços de venda e consumo por serviço.')}
    <h2 class="stacked">Caça registrada</h2>
    ${muted('Últimos 30 dias do SQL. Os registros de caça por mapa podem ser atualizados ou apagados pelo jogo. A duração soma os segundos registrados de todos os personagens.')}
    ${diario?table(['Dia','Registros','Abates','Experiência','Segundos de caça'],diario,'Nenhum registro de caça no período.','pairs'):unavailable()}
    <h2 class="stacked">Sinais dos registros de hoje</h2>
    ${table(['Mundo','Canal','Linhas lidas'],d.registros.map(r=>[r.mundo,canais[r.area],r.parcial?'Pelo menos '+n(r.linhas):n(r.linhas)]),undefined,'pairs')}
    ${muted('Data do Windows em '+mostraDia(d.registros[0].dia)+'. Cada leitura considera até 2 MiB finais. Um evento pode gerar várias linhas. O canal de segurança exige revisão humana.')}
    ${nav({eventos:'Agenda',taxas:'Taxas ativas',ranking:'Rankings',chaos:'Chaos Machine',comandos:'Comandos'})}`);
}
