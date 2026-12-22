// Regras públicas e alternativas nativas. Nenhuma inscrição ou concessão sai desta tela.
async function atividades(ctx) {
  const [c,a,r,s]=await Promise.all([get('campanhas'),optional('agenda'),optional('regras'),optional('status')]);
  const rodadas={'manual-6':0,'manual-7':1,'manual-8':2};
  const emJogo=e=>s?.desafios&&Object.hasOwn(rodadas,e.id);
  const navigation=nav({atividades:'Atividades',eventos:'Agenda do jogo',medalhas:'Minhas medalhas','campanhas/semana':'Semana Hard','campanhas/metas':'Objetivos'},'atividades');
  if(!Array.isArray(c?.proposta?.eventos))return page('Atividades',html`${navigation}${unavailable()}${refresh}`);
  const groups={pve:'Monstros e chefes',pvp:'Disputas entre jogadores',times:'Equipes e guildas',busca:'Exploração e corrida',desafios:'Perguntas e desafios',bonus:'Bônus e comércio',premios:'Prêmios e sorteios'};
  // Cada referência indica um jogo de temática próxima, sem herdar suas recompensas ou requisitos.
  // O texto orienta o desenho da atividade. O resultado oficial continua a depender do GameServer.
  const specs={
    kundun:['pve','Comparar o dano de cada conta sobre o mesmo chefe entre o anúncio e a morte. O golpe final sozinho não decide o ranking.','BossBattle','A batalha pode sortear outros chefes.'],
    apocalipse:['pve','Somar a contribuição em grupos de dificuldades diferentes nos mapas da invasão. Cada monstro derrotado conta uma única vez.','Invasion-2'],
    royale:['pvp','Separar os inscritos por faixa de resets e equilibrar os equipamentos na arena. Uma eliminação encerra a participação.','ChaosCastle'],
    tesouro:['busca','Seguir as pistas automáticas. O servidor deve validar o alcance e aceitar uma única abertura do baú antes do fim da rodada.'],
    nacoes:['times','Separar as facções Gens. Registrar os objetivos da equipe e a contribuição individual. Excluir confrontos combinados.'],
    mercador:['bonus','Acompanhar as aparições anunciadas. Cada compra exige estoque, cota da conta e saldo suficientes. A taxa de entrada não inclui a mercadoria.','MossMerchant','O Mercador Moss tem sua própria agenda e preços.'],
    frenzy:['bonus','Consultar o limite da receita. O bônus temporário substitui o de quarta e termina junto com a janela.'],
    'manual-6':['desafios','Considerar a primeira resposta correta recebida pelo servidor após a pergunta. Ignorar respostas repetidas.'],
    'manual-7':['desafios','Resolver a expressão da rodada. Comparar o resultado exato e usar a ordem de chegada das respostas válidas.'],
    'manual-8':['desafios','Reconstruir a palavra sorteada usando todas as letras. A resposta deve corresponder à palavra da rodada.'],
    'manual-9':['busca','Localizar o alvo dentro da área indicada. Conferir posição e proximidade pelo servidor antes de registrar o encontro.'],
    'manual-10':['busca','Passar pelos pontos de controle em ordem. Contar o tempo entre a largada e a chegada sem aceitar atalhos por teleporte.'],
    'manual-11':['pvp','Disputar duelos eliminatórios entre personagens de faixa comparável. Cada confronto encerrado decide uma única vaga na fase seguinte.'],
    'manual-12':['premios','Verificar presença na área e na janela autorizadas. Cada entrega precisa de um registro único para a conta.'],
    'manual-13':['pve','Enfrentar as ondas na ordem da invasão. Encerrar cada onda após confirmar a derrota dos invasores cadastrados.','Invasion-0'],
    'manual-14':['pve','Contar chefes derrotados dentro do prazo. Excluir mortes de monstros comuns e registros repetidos do mesmo chefe.','BossBattle'],
    'manual-15':['pve','Comparar as ondas concluídas com o personagem vivo. Somente ondas encerradas pela instância entram no resultado.','DevilSquare'],
    'manual-16':['pvp','Manter os participantes em grupos de resets comparáveis. Validar quem permanece vivo na arena ao fim da disputa.','ChaosCastle'],
    'manual-17':['times','Somar capturas validadas na base da equipe. Impedir que dois jogadores carreguem a mesma bandeira.','IllusionTemple'],
    'manual-18':['pve','Avançar ao concluir os objetivos do andar. Considerar o último andar concluído, sem somar tentativas.'],
    'manual-19':['pvp','Comparar resultados oficiais dentro de cada faixa de resets. A tabela de pontos por ação aguarda definição.'],
    'manual-20':['pvp','Montar chaves separadas por classe. Considerar apenas vitórias em confrontos da mesma chave.'],
    'manual-21':['times','Fixar a lista de membros de cada guilda no início. Somar os resultados dos confrontos válidos por guilda.','ArcaBattle'],
    'manual-22':['pve','Somar apenas XP elegível ganho durante a maratona. Descartar XP anterior e ajustes administrativos.'],
    'manual-23':['pve','Contar mortes confirmadas dos alvos da campanha. Excluir abates fora da janela e registros duplicados.','DevilSquare'],
    'manual-24':['bonus','Aplicar o bônus somente na janela aprovada e à atividade elegível. O modelo manual está separado da Hora do Bônus configurada no jogo.','Bonus-0'],
    'manual-25':['busca','Encontrar o GM indicado na área da rodada. Confirmar a aproximação pelo servidor, sem aceitar capturas de tela como resultado.'],
    'manual-26':['premios','Usar a posição na modalidade e no período publicados. Encerrar a classificação antes de definir os premiados.'],
    'manual-27':['times','Somar a contribuição dos integrantes para a meta da guilda. Evitar que a mesma ação conte em duas equipes.','ArcaBattle'],
    'manual-28':['premios','Encerrar a lista de inscritos antes do sorteio e registrar o resultado da rodada. A inscrição é gratuita, sem apostas ou compra de chances.'],
    'manual-29':['pvp','Formar chaves por faixa de resets. Avançar apenas quem vencer o confronto oficial da rodada.']
  };
  const sources=new Map((a?.eventos||[]).map(e=>[e.id,e]));
  const future=new Map();
  const now=Date.now();
  for(const slot of a?.ocorrencias||[]){
    const when=Date.parse(slot.inicio);
    if(when>now && (!future.has(slot.id)||future.get(slot.id)>when))future.set(slot.id,when);
  }
  const entries=c.proposta.eventos.filter(e=>Object.hasOwn(specs,e.id)).map(e=>{
    const [group,rule,similar,caution]=specs[e.id],native=sources.get(similar);
    const text=norm([e.id,e.nome,groups[group],rule,e.recompensas,e.criterio,e.requisitos,native?.nome,native?eventLabel(native.nome):''].join(' '));
    return {e,group,rule,native,caution,text};
  });
  const range=b=>b?.[0]==null?'A definir':b[1]==null?'A partir de '+n(b[0])+' · teto a definir':n(b[0])+' a '+n(b[1]);
  const period=e=>e.tipo==='manual'||!e.ativo?'Sem data aprovada':e.tipo==='aleatorio'?n(e.sorteios)+' aparições aleatórias por dia':
    (e.tipo==='semanal'?e.dias.map(i=>['Domingo','Segunda','Terça','Quarta','Quinta','Sexta','Sábado'][i]).join(', '):'Todos os dias')+' · '+e.horarios.join(' / ');
  const when=e=>e.id==='kundun'||e.id==='tesouro'?
    html`${period(e)} · ${link('campanhas/semana','Ver conflitos no fim de semana')}`:period(e);
  const next=e=>future.has(e.id)?date(new Date(future.get(e.id)).toISOString()):'Sem próxima ocorrência na grade publicada';
  function counterpart(row) {
    const e=row.native;
    if(!e)return muted(a?'Sem atividade nativa relacionada no guia.':'Agenda do jogo indisponível.');
    return html`${pill('Na agenda do jogo')}<h3>${link('eventos/'+encodeURIComponent(e.id),eventLabel(e.nome))}</h3>
      ${line('Próximo início previsto',next(e))}${line('Mundo',eventServer(e.servidor))}
      <p>${e.requisitos}</p>${row.caution?muted(row.caution):''}
      ${muted('O evento relacionado tem regras próprias. Confirme a abertura e os prêmios dentro do jogo.')}`;
  }
  function rulesFor(row) {
    const e=row.e;
    const effect=e.id==='frenzy'?r?.calendario?.frenzy:null;
    return html`<p>${row.rule}</p>${line('Critério',e.criterio)}
      ${line('Recompensa prevista',e.recompensas||'A definir')}
      ${Number.isFinite(effect)?line('Chaos nas receitas elegíveis','+'+n(effect)+' pontos percentuais'):''}
      ${line('Desconexão',e.desconexao)}${line('Limite',e.abuso)}
      ${e.mapas?.length?line('Mapas',e.mapas.map(id=>link('atlas/'+id,'Mapa '+n(id)+' '))):''}`;
  }
  function gates(e) {
    return html`${line('Programação do modelo',when(e))}${line('Duração',n(e.duracaoMin)+' min')}
      ${line('Entrada',n(e.custoZen)+' Zen')}${line('Participantes',range(e.participantes))}
      ${line('Nível',range(e.nivel))}${line('Resets',range(e.resets))}
      ${muted(e.requisitos)}`;
  }
  const status=note('Veja a programação de Brasília. As propostas desligadas ainda não aceitam inscrições.');
  if(ctx.arg){
    const row=entries.find(x=>x.e.id===ctx.arg);
    if(row&&emJogo(row.e))return page(row.e.nome,html`${navigation}${card('Mundo normal',guiaDesafio(s))}${link('medalhas','Ver minhas medalhas')}`);
    if(!row)return page('Atividade indisponível',navigation);
    return page(row.e.nome,html`${navigation}${status}
      ${grid([card('Regras propostas',rulesFor(row)),card('Participação prevista',gates(row.e))])}
      ${row.native?card('Alternativa no jogo',counterpart(row)):''}
      ${link('atividades','Voltar às atividades','btn')}`,groups[row.group]);
  }
  const controls=[
    select('at-group','Modalidade',[['','Todas'],...Object.entries(groups)]),
    select('at-program','Programação',[['','Todas'],['jogo','Desafios no jogo'],['manual','Manual'],['recorrente','Recorrente'],['nativa','Com alternativa no jogo']]),
    select('at-players','Participantes mínimos',[['','Todos'],['solo','Aceita um participante'],['grupo','Exige grupo ou adversário']])
  ];
  const summary=row=>emJogo(row.e)?card(link('atividades/'+row.e.id,row.e.nome),html`${pill('Programado no mundo normal')}<p>${desafioTexto}</p>${link('eventos/desafio-'+rodadas[row.e.id],'Ver horários')}`):card(link('atividades/'+encodeURIComponent(row.e.id),row.e.nome),html`
    ${pill(groups[row.group])} ${pill('Proposta desligada')}
    <p>${row.e.criterio}</p>
    ${line('Duração prevista',n(row.e.duracaoMin)+' min')}
    ${detail('Regras e recompensa',rulesFor(row))}
    ${detail('Custo, nível e participantes',gates(row.e))}
    ${row.native?detail('Na agenda do jogo · '+eventLabel(row.native.nome),counterpart(row)):''}`);
  ctx.mount=()=>paginate(q=>{
    const group=$('#at-group').value,mode=$('#at-program').value,players=$('#at-players').value;
    return entries.filter(x=>(!group||group===x.group)&&(!mode||(mode==='nativa'?!!x.native:
      mode==='jogo'?emJogo(x.e):mode==='manual'?x.e.tipo==='manual'&&!emJogo(x.e):emJogo(x.e)||x.e.tipo!=='manual'&&x.e.ativo))&&
      (!players||(players==='solo'?x.e.participantes?.[0]===1:x.e.participantes?.[0]>1))&&x.text.includes(q));
  },rows=>grid(rows.map(summary)),8);
  return page('Atividades',html`${navigation}${status}
    ${!a?note('Agenda nativa indisponível no momento.'):''}
    ${listControls('Buscar por nome ou objetivo',controls,'Kundun, guilda, dano…')}`,
    'Veja como cada disputa é decidida e o que acontece se a conexão cair.');
}
