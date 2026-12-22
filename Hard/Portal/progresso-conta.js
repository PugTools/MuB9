// Página privada. A troca de personagem e seção usa apenas a resposta da sessão.
async function progressoConta(ctx,user) {
  const dados=await get('progresso');
  const cabecalho=html`${playerNav(user,'progresso')}`;
  if(dados.teste) return page('Meu progresso',html`${cabecalho}
    ${note('Na homologação, esta página fica sem histórico de personagens. Nenhum dado de jogo foi consultado.')}`);
  const [familias,missoes,campanha]=await Promise.all([optional('classes'),optional('missoes'),optional('campanhas')]);
  const jogadores=dados.personagens;
  const catalogo=new Map((missoes||[]).map(q=>[q.id,q]));
  const indisponivel=()=>muted('Esta fonte de dados está indisponível.');
  const tabela=(cols,rows,msg='Nenhum registro salvo para este personagem.')=>table(cols,rows,msg,'pairs');
  const lista=(chave,c)=>dados[chave]?.filter(r=>r.nome===c.nome);
  const area=(chave,c,titulo,cols,format)=> {
    const rows=lista(chave,c);
    return card(titulo,rows?tabela(cols,rows.map(format)):indisponivel());
  };
  const gremory=nome=>{
    if(!dados.gremory) return indisponivel();
    const grupos=dados.gremory.filter(r=>r.nome===nome);
    return tabela(['Item','Origem','Depósito','Registros'],grupos.map(r=>[
      n(r.item),n(r.origem),n(r.deposito),n(r.registros)]),'Nenhum registro neste depósito.');
  };
  const compartilhado=card('Gremory da conta',gremory(null));
  const avisoGremory=muted('Item, origem e depósito usam os códigos do jogo. Confira no Gremory Case os prazos e a disponibilidade para retirada.');
  const topo=html`${cabecalho}<div class="head"><p>Consulta de ${horaVip(dados.consulta)} pelo relógio do servidor</p>${refresh}</div>`;
  if(!jogadores.length) return page('Meu progresso',html`${topo}${muted('Nenhum personagem disponível nesta conta.')}${compartilhado}${avisoGremory}`);
  function marca(titulo,valor,alvo) {
    if(valor==null||!/^\d+$/.test(String(valor))) return line(titulo,'Sem registro');
    const cheio=BigInt(valor)>=BigInt(alvo);
    return html`<div class="line"><div><b>${titulo}</b><small>${n(valor)} de ${n(alvo)}${cheio?' · Meta atingida':''}</small>
      <progress aria-label="${titulo}" value="${cheio?alvo:Number(valor)}" max="${alvo}"></progress></div></div>`;
  }
  function resumo(c) {
    const total=Number.isInteger(c.nivel)&&Number.isInteger(c.mestre)?c.nivel+c.mestre:null;
    const cacador=lista('caca',c)?.[0];
    const familia=familias?.find(f=>f.classeBD===Math.floor(c.classe/16)*16);
    return html`${grid([
      card('Nível e resets',html`
        ${line('Família',className(familias,c.classe))}
        ${line('Nível normal',n(c.nivel))}${line('Nível Master',n(c.mestre))}
        ${line('Resets',n(c.resets))}${line('Resets Master',n(c.resetsMestre))}
        ${line('Resets avançados',n(c.resetsAvancados))}
        ${muted('O jogo mantém os contadores de reset. Não há datas individuais disponíveis.')}
        ${link('reset','Consultar regras de reset')}`),
      card('Marcos pessoais',html`
        ${marca('Nível 400',total,400)}${marca('Nível máximo',total,1700)}
        ${marca('Primeiro reset',c.resets,1)}${marca('Cem monstros abatidos',cacador?.abates,100)}
        ${muted('Os marcos refletem os dados salvos. Resets ou exclusão de registros de caça podem mudar o progresso. Não geram prêmios.')}
        ${familia&&total>0&&total<=1700?link('missoes/'+familia.codigo+'-'+total,'Ver missões para este nível'):link('missoes','Buscar missões')}`)
    ])}`;
  }
  function tituloMissao(r) {
    const q=catalogo.get(r.missao);
    if(!q || (r.capitulo!=null&&q.capitulo!==r.capitulo))return 'Missão '+n(r.missao);
    const nome=q.nome.replace(/^Hunt /i,'Cace ').replace(/^Clear /i,'Conclua ').replace(/ 1 time!/i,' uma vez!').replace(/^Collect /i,'Colete ');
    return link('missoes/'+q.id,q.id+' · '+nome);
  }
  function tarefas(c) {
    const rows=lista('missoes',c);
    return html`${card('Missões salvas',html`
      ${muted('O estado e o objetivo mostram os códigos salvos. Clique no nome para ver requisitos e recompensas previstas.')}
      ${!rows?indisponivel():rows.length?listControls('Buscar missão',[],'Nome, capítulo ou número'):muted('Nenhuma missão registrada.')}
      ${link('missoes','Abrir catálogo')}`)}
      ${area('alvos',c,'Abates registrados em tarefas',['Tarefa','Monstro','Abates'],r=>[
         n(r.tarefa),link('monstros/'+r.monstro,'Monstro '+n(r.monstro)),n(r.abates)])}`;
  }
  function ciclos(c) {
    const linhas=lista('ciclos',c);
    if(!linhas)return indisponivel();
    const periodos={diaria:'diaAtual',semanal:'semanaAtual',mensal:'mesAtual'};
    const titulos={diaria:'Hoje',semanal:'Semana',mensal:'Mês'};
    const total=(f,base=linhas)=>base.reduce((s,r)=>s+BigInt(r[f]||'0'),0n);
    const mapa=m=>m==null?'Todos os mapas':link('atlas/'+m,m===6?'Arena':'Mapa '+n(m));
    const metas=campanha?.metas?.filter(m=>m.evento==='abate'&&Object.hasOwn(periodos,m.ciclo)&&Number.isSafeInteger(m.alvo)&&m.alvo>0);
    const somas=Object.entries(periodos).map(([k,campo])=>line(titulos[k],n(total(campo))));
    return html`${grid([card('Abates por período',html`${somas}${muted('A semana começa na segunda-feira. O mês começa no dia 1 do calendário do servidor.')}`),
      card('Objetivos de caça',metas?.length?metas.map(m=>{
        const registros=m.mapa==null?linhas:linhas.filter(r=>r.mapa===m.mapa);
        return html`<div>${mapa(m.mapa)}${marca(titulos[m.ciclo],total(periodos[m.ciclo],registros),m.alvo)}</div>`;
      }):muted('Nenhum objetivo de caça configurado para este período.'))])}
      ${card('Caça recente por mapa',tabela(['Local','Hoje','Semana','Mês'],linhas.filter(x=>
        BigInt(x.semanaAtual)>0n||BigInt(x.mesAtual)>0n).map(r=>[mapa(r.mapa),n(r.diaAtual),n(r.semanaAtual),n(r.mesAtual)]),
        'Ainda não há abates salvos para os períodos atuais.'))}
      ${note('A contagem usa os abates salvos pelo jogo, inclusive os privados. O progresso acompanha as metas previstas sem emitir prêmios.')}
      ${link('campanhas','Ver as metas e os eventos previstos')}`;
  }
  function caca(c) {
    const total=lista('caca',c)?.[0];
    return html`${card('Resumo da caça',total?html`${line('Monstros abatidos',n(total.abates))}${line('Experiência de caça',n(total.xp))}
        ${line('Dias registrados',n(total.dias))}${line('Mapas registrados',n(total.mapas))}`:
        dados.caca?muted('Nenhum registro de caça para este personagem.'):indisponivel())}
      ${muted('O resumo inclui sua caça privada. O ranking considera apenas registros com permissão pública.')}
      ${area('dias',c,'Últimos 30 dias com registros',['Data','Mapas','Abates','XP'],r=>[r.dia,n(r.mapas),n(r.abates),n(r.xp)])}
      ${area('mapas',c,'Caça por mapa',['Mapa','Abates','XP'],r=>[
        link('atlas/'+r.mapa,r.mapa===6?'Arena':'Mapa '+n(r.mapa)),n(r.abates),n(r.xp)])}`;
  }
  function temporada(c) {
    return html`${note('Histórico salvo pelo jogo. A presença de uma temporada nesta lista não confirma que esteja ativa ou com recompensas liberadas.')}
      ${area('passe',c,'Passes registrados',['Temporada','Início','Nível','XP','Bilhetes'],r=>[
        n(r.temporada),horaVip(r.inicio),n(r.nivel),n(r.xp),n(r.bilhetes)])}
      ${area('diarias',c,'Últimos 50 registros de missões do passe',['Temporada','Início','Missão','Estado','Contador','Repetições'],r=>[
        n(r.temporada),horaVip(r.inicio),n(r.missao),n(r.estado),n(r.contador),n(r.repeticoes)])}
      ${muted('Os códigos e contadores correspondem ao registro da missão. O portal não libera trilhas ou resgates.')}`;
  }
  function competicao(c) {
    const guilda=lista('guildas',c)?.[0], placar=lista('competicoes',c)?.[0];
    const disputar=(titulo,campo)=>line(titulo,n(placar[campo]));
    return html`${grid([
      card('Guilda atual',guilda?html`${line('Guilda',guilda.guilda)}${line('Vínculo',guilda.lider?'Líder':'Membro')}
        ${line('Membros',n(guilda.membros))}${line('Pontuação',n(guilda.pontos))}${link('ranking/guild','Ver classificação')}`:
        dados.guildas?muted('Nenhuma guilda registrada.'):indisponivel()),
      card('Placares do personagem',placar?html`${disputar('Duelos vencidos','duelos')}${disputar('Abates no cerco','cerco')}
        ${disputar('Contribuição Gens','gens')}${disputar(eventLabel('Blood Castle'),'blood')}${disputar(eventLabel('Devil Square'),'devil')}
        ${disputar(eventLabel('Chaos Castle'),'chaos')}${disputar(eventLabel('Illusion Temple'),'illusion')}
        ${muted('Os placares mostram valores acumulados, sem data de participação. O traço indica ausência de valor.')}`:indisponivel())
    ])}
    ${area('arca',c,'Arca Battle da guilda atual',['Data da vitória','Guilda','Grupo do obelisco'],r=>[horaVip(r.dataVitoria),r.guilda,n(r.grupo)])}
    ${muted('Os resultados de Arca Battle pertencem à guilda e podem anteceder a entrada do personagem.')}
    ${area('eventos',c,'Últimos 30 resultados com data',['Data','Evento','Resultado'],r=>[horaVip(r.momento),
        r.tipo==='bombas'?'Bomb Hunt':'Labirinto',r.tipo==='bombas'?n(r.valor)+' pontos':'Dimensão '+n(r.valor)])}`;
  }
  const secoes=[
    ['visao','Marcos e resets',resumo],['missoes','Missões',tarefas],['caca','Caça',caca],['ciclos','Metas de caça',ciclos],
    ['eventos','Guilda e eventos',competicao],['passe','Passe de temporada',temporada],
    ['gremory','Gremory Case',c=>html`${avisoGremory}${card('Gremory de '+c.nome,gremory(c.nome))}${compartilhado}`]
  ];
  ctx.mount=()=>{
    const seletor=$('#progressoPersonagem'), secao=$('#progressoSecao'), alvo=$('#progressoDados');
    function trocar(){
      const c=jogadores[seletor.selectedIndex], tela=secoes[secao.selectedIndex];
      if(!c||!tela)return;
      show(alvo,tela[2](c));
      if(tela[0]==='missoes' && $('#filters',alvo)){
        const rows=lista('missoes',c);
        paginate(q=>rows.filter(r=>norm([r.capitulo,r.missao,catalogo.get(r.missao)?.nome].join(' ')).includes(q)),
          list=>tabela(['Missão','Capítulo','Estado','Objetivo','Ciclos'],list.map(r=>[
            tituloMissao(r),n(r.capitulo),n(r.estado),n(r.objetivo),n(r.ciclos)])),12);
      }
    }
    seletor.onchange=secao.onchange=trocar;
    trocar();
  };
  return page('Meu progresso',html`${topo}<div class="fields">
    ${select('progressoPersonagem','Personagem',jogadores.map((c,i)=>[i,c.nome]),0)}
    ${select('progressoSecao','Consultar',secoes.map(([id,titulo])=>[id,titulo]),'visao')}
    </div><div id="progressoDados" aria-live="polite"></div>`,
    'Os dados refletem o último salvamento do jogo. Atualize depois de salvar ou reconectar.');
}
