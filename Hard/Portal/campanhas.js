// Trecho incorporado ao escopo de hard.js. Todas as rotas são de consulta.
async function campanhas(ctx) {
  const tabs={jogo:'No jogo',semana:'Semana Hard',ano:'Ano',desafios:'Eventos especiais',metas:'Objetivos',passe:'Passe'};
  const view=Object.hasOwn(tabs,ctx.arg)?ctx.arg:'jogo';
  const [c,agenda,rules]=await Promise.all([get('campanhas'),view==='jogo'?optional('agenda'):null,
    ['semana','desafios','ano'].includes(view)?optional('regras'):null]);
  const today=c.horario.slice(0,10);
  const months=['Janeiro','Fevereiro','Março','Abril','Maio','Junho','Julho','Agosto','Setembro','Outubro','Novembro','Dezembro'];
  const weekdays=['Domingo','Segunda','Terça','Quarta','Quinta','Sexta','Sábado'];
  const dateText=iso=>iso.slice(0,10).split('-').reverse().join('/')+(iso.length>10?' às '+iso.slice(11,16):'');
  const weekday=iso=>new Date(iso+'T12:00:00Z').getUTCDay();
  const time=m=>m===1440?'24:00':String(Math.floor(m/60)).padStart(2,'0')+':'+String(m%60).padStart(2,'0');
  const mins=h=>Number(h.slice(0,2))*60+Number(h.slice(3,5));
  const models=c.proposta?.eventos||[];
  const empty=muted('Nenhum resultado. Tente outro filtro.');
  const controls=[],reading=$id=>$('#camp-'+$id).value;
  const add=(id,title,items,value)=>controls.push(select('camp-'+id,title,items,value));
  const all=['','Todos'];
  const query=html`<label>Buscar<input id="camp-search" type="search" maxlength="90" placeholder="Nome ou palavra"></label>`;
  const fmt=(x,one,many)=>n(x)+' '+(x===1?one:many);
  const bands=a=>!a?'—':a[1]==null?'A partir de '+n(a[0]):n(a[0])+' a '+n(a[1]);
  const effectNames={segundaXP:'XP',tercaJoias:'Joias elegíveis',quartaChaos:'Chaos',frenzy:'Chaos',
    quintaComuns:'Itens comuns',domingoXP:'XP',domingoDrop:'Drop elegível',domingoChaos:'Chaos'};
  function effects(e) {
    return (e.valores||[]).map(k=>{
      const v=rules?.calendario?.[k];
      if(!Number.isFinite(v)||!Object.hasOwn(effectNames,k)) return '';
      return effectNames[k]+(['frenzy','quartaChaos','domingoChaos'].includes(k)?' +'+n(v)+' p.p.':' ×'+n(v));
    }).filter(Boolean).join(' · ');
  }
  function info(e) {
    return html`<p>${e.criterio}</p>${e.requisitos?muted(e.requisitos):''}
      ${line('Participantes',bands(e.participantes))}${line('Nível',bands(e.nivel))}${line('Resets',bands(e.resets))}
      ${line('Custo previsto',n(e.custoZen)+' Zen')}
      ${e.mapas?.length?line('Mapas previstos',e.mapas.map(i=>link('atlas/'+i,'Mapa '+n(i)+' '))):''}
      ${muted(e.abuso)}${muted(e.desconexao)}`;
  }
  function sheet(e,title) {
    const when=e.tipo==='manual'?'Sem data aprovada':e.tipo==='anual'?'Mês proposto · Data a confirmar':
      e.tipo==='aleatorio'?fmt(e.sorteios,'sorteio','sorteios')+' por dia':
      (e.tipo==='semanal'?e.dias.map(i=>weekdays[i]).join(', '):'Todos os dias')+' · '+e.horarios.join(' / ');
    return card(title||e.nome,html`${pill(e.ativo?'Simulação':'Modelo desligado')}
      <p>${when}</p>${line('Duração prevista',n(e.duracaoMin)+' min')}
      ${effects(e)?line('Efeito proposto',effects(e)):''}${detail('Objetivo e regras',info(e))}`);
  }
  // A semana mostra as janelas vencedoras do modelo semanal, inclusive retomadas.
  // Não se calcula nem se lê o sorteio privado do mercador.
  function weekRows(dayId) {
    const slots=[];
    for(const e of models) {
      if(!e.ativo||!(e.tipo==='diario'||(e.tipo==='semanal'&&e.dias.includes(dayId))))continue;
      for(const h of e.horarios){
        const start=mins(h);
        slots.push({e,start,end:Math.min(1440,start+e.duracaoMin)});
      }
    }
    const out=[];
    for(const channel of new Set(slots.map(s=>s.e.canal))) {
      const group=slots.filter(s=>s.e.canal===channel);
      const edges=[...new Set(group.flatMap(s=>[s.start,s.end]))].sort((a,b)=>a-b);
      let last=null;
      for(let i=0;i<edges.length-1;i++){
        const from=edges[i],to=edges[i+1];
        const active=group.filter(s=>s.start<=from&&s.end>from)
          .sort((a,b)=>b.e.prioridade-a.e.prioridade||(a.e.id<b.e.id?-1:a.e.id>b.e.id?1:a.start-b.start));
        if(!active.length)continue;
        const win=active[0];
        if(last&&last.to===from&&last.win===win) last.to=to;
        else {last={from,to,win};out.push(last);}
      }
    }
    return out.sort((a,b)=>a.from-b.from);
  }
  let guidance='',draw;
  if(view==='jogo'){
    if(agenda) {
      const start=today<agenda.de?agenda.de:today>agenda.ate?agenda.ate:today;
      const byId=new Map(agenda.eventos.map(e=>[e.id,e]));
      const dates=new Map();
      for(const occ of agenda.ocorrencias) {
        const k=occ.inicio.slice(0,10);
        if(!dates.has(k)) dates.set(k,[]);
        dates.get(k).push(occ);
      }
      guidance=html`${muted('Horários previstos de '+dateText(agenda.de)+' a '+dateText(agenda.ate)+'. Atualização em '+date(agenda.atualizadoEm)+'. Confirme a abertura no jogo.')}
        ${today!==start?note('O dia de hoje está fora da agenda publicada. Selecione uma data disponível.') : ''}`;
      controls.push(html`<label>Dia da programação<input id="camp-dia" type="date" value="${start}" min="${agenda.de}" max="${agenda.ate}"></label>`);
      add('world','Mundo',[all,...unique(agenda.eventos.map(e=>e.servidor)).map(k=>[k,eventServer(k)])],'');
      draw=match=>{
        const k=reading('dia'),world=reading('world');
        if(!k||k<agenda.de||k>agenda.ate)return muted('Escolha uma data dentro do período publicado.');
        const times=new Map();
        for(const o of dates.get(k)||[]) {
          if(world&&o.servidor!==world) continue;
          if(!match(o.nome,eventLabel(o.nome),o.id,byId.get(o.id)?.requisitos))continue;
          if(!times.has(o.id))times.set(o.id,[]);
          times.get(o.id).push(o.inicio.slice(11,16));
        }
        return html`<h2>${weekdays[weekday(k)]} · ${dateText(k)}</h2>
          ${table(['Evento','Mundo','Inícios previstos','Requisitos'],Array.from(times,([id,list])=>{
            const e=byId.get(id);
            return [link('eventos/'+encodeURIComponent(id),eventLabel(e.nome)),eventServer(e.servidor),list.sort().join(' · '),e.requisitos];
          }),'Sem horários para os filtros selecionados.','wrapCells')}`;
      };
    }
  } else if(view==='semana'){
    add('weekday','Dia da semana',[['','Semana completa'],...[1,2,3,4,5,6,0].map(i=>[i,weekdays[i]])],'');
    guidance=muted('A prioridade resolve choques na mesma atividade. Na quarta, Chaos Frenzy substitui o bônus do dia e o anterior retorna às 22h. Os avisos de '+(c.proposta?.avisos||[]).join(', ')+' min pertencem ao simulador.');
    draw=match=>{
      const list=[1,2,3,4,5,6,0].filter(i=>!reading('weekday')||Number(reading('weekday'))===i);
      const groups=[];
      for(const i of list) {
        const rows=weekRows(i).filter(x=>match(weekdays[i],x.win.e.nome,effects(x.win.e),x.win.e.criterio));
        const random=models.filter(e=>e.tipo==='aleatorio'&&e.ativo&&match(e.nome,weekdays[i]));
        if(!rows.length&&!random.length)continue;
        groups.push(card(weekdays[i],html`${rows.map(x=>{
          const e=x.win.e;
          return detail(time(x.from)+' – '+time(x.to)+' · '+e.nome,html`${effects(e)?line('Efeito',effects(e)):''}${info(e)}`);
        })}${random.map(e=>muted(e.nome+' · '+n(e.sorteios)+' janelas aleatórias de '+n(e.duracaoMin)+' min'))}`));
      }
      return groups.length?grid(groups):empty;
    };
  } else if(view==='ano'||view==='desafios'){
    const annual=view==='ano';
    if(annual)add('month','Mês',[all,...months.map((m,i)=>[i+1,m])],'');
    else add('kind','Programação',[all,['recorrente','Recorrente'],['manual','Manual']],'');
    guidance=muted(annual?'Os meses são referências de trabalho. A equipe ainda precisa confirmar datas e regras.':'Veja o objetivo e as regras de participação previstas para cada modalidade.');
    draw=match=>{
      const rows=models.filter(e=>{
        if(annual)return e.tipo==='anual'&&(!reading('month')||e.mes===Number(reading('month')));
        return (e.tipo==='manual'||['kundun','apocalipse','nacoes','royale','tesouro','mercador','frenzy'].includes(e.id))&&
          (!reading('kind')||reading('kind')===(e.tipo==='manual'?'manual':'recorrente'));
      }).filter(e=>match(e.id,e.nome,e.criterio,e.requisitos,effects(e),annual?months[e.mes-1]:''));
      if(annual)rows.sort((a,b)=>a.mes-b.mes);
      return rows.length?grid(rows.map(e=>sheet(e,annual?months[e.mes-1]+' · '+e.nome:e.nome)),annual?'three':''):empty;
    };
  } else if(view==='metas'){
    const cycles={unica:'Uma vez',diaria:'Diária',semanal:'Semanal',mensal:'Mensal'};
    const targets={nivel:'Atingir nível',evolucao:'Evoluir de classe',reset:'Resets',abate:'Abates',boss:'Chefes',pvp:'Vitórias em duelo',guild:'Guerras de guilda',comercio:'Vendas','minuto-ativo':'Minutos ativos',colecao:'Coleções',chaos:'Combinações'};
    add('cycle','Frequência',[all,...Object.entries(cycles)],'');
    guidance=muted('Estas metas são propostas para o Hard. Os links levam às fichas das missões do servidor.');
    draw=match=>{
      const rows=[...(c.metas||[]).map(m=>({ciclo:m.ciclo,titulo:targets[m.evento]||m.evento,meta:n(m.alvo),mapa:m.mapa})),
        ...(c.desafios||[]).map(m=>({ciclo:m.ciclo,titulo:eventLabel(m.nome),meta:'Níveis '+m.min+' a '+m.max,id:m.id}))];
      return table(['Objetivo','Frequência','Alvo ou faixa','Referência'],rows.filter(m=>(!reading('cycle')||reading('cycle')===m.ciclo)&&match(m.titulo,m.id,m.ciclo,m.mapa===6?'Arena':'')).map(m=>[m.titulo,cycles[m.ciclo],m.meta,m.id?link('missoes/'+m.id,'Missão '+m.id):m.mapa!=null?link('atlas/'+m.mapa,'Mapa '+m.mapa):'—']),'Sem objetivos para os filtros.','wrapCells');
    };
  } else {
    add('pass','Edição',[['instalado','Arquivo instalado'],['candidato','Modelo em estudo']],'instalado');
    add('track','Trilha',[all,[0,'MU'],[1,'Gold'],[2,'Premium']],'');
    guidance=note('Consulta dos arquivos de passe. A compra, a entrega e o resgate estão indisponíveis pelo portal.');
    draw=match=>{
      const p=c[reading('pass')];
      if(!p)return unavailable();
      const current=p.janelas.find(j=>j.inicio<=c.horario&&c.horario<=j.fim);
      const state=p.modelo?'Modelo em estudo':!p.habilitado?'Desligado no arquivo':current?'Dentro da janela prevista':'Sem janela vigente';
      const tracks=p.trilhas.filter(t=>!reading('track')||Number(reading('track'))===t.id);
      const rows=p.niveis.map(l=>[l.nivel,n(l.xp),...tracks.map(t=>t.etapas.find(e=>e.nivel===l.nivel)?.referencias.join(' · ')||'—')]);
      return html`<h2>${state}</h2>${muted('Os itens abaixo são referências do arquivo. Abertura e entrega dependem de confirmação no jogo.')}
        ${detail('Datas da edição',table(['Início','Fim'],p.janelas.map(j=>[dateText(j.inicio),dateText(j.fim)])))}
        ${detail('Missões do passe',table(['Tipo','Índice','Requisito','Repetições','XP'],p.missoes.filter(m=>match(m.tipo,m.id,m.alvo)).map(m=>[m.tipo,m.id,n(m.alvo),n(m.repeticoes),n(m.xp)]),'Sem missões para o filtro.','wrapCells'))}
        <h2 class="stacked">Progressão por trilha</h2>
        ${table(['Nível','XP',...tracks.map(t=>['MU','Gold','Premium'][t.id]||'Trilha '+t.id)],rows.filter(row=>match(...row)),'Sem níveis para o filtro.','wrapCells')}`;
    };
  }
  if(['semana','ano','desafios'].includes(view)&&!c.proposta)draw=null;
  ctx.mount=()=>{
    if(!draw)return;
    const box=$('#camp-controls');
    const render=()=>{
      const q=norm(reading('search').trim());
      show($('#camp-result'),draw((...xs)=>norm(xs.join(' ')).includes(q)));
    };
    box.oninput=render;
    box.onchange=render;
    render();
  };
  return page('Calendário e campanhas',html`
    ${nav(Object.fromEntries(Object.entries(tabs).map(([id,title])=>['campanhas/'+id,title])),'campanhas/'+view)}
    <div class="split"><small>Brasília · ${dateText(c.horario)}</small>${refresh}</div>
    ${view!=='jogo'&&view!=='passe'?note('Proposta Hard em estudo. As atividades, os bônus e os prêmios desta seção ainda não estão disponíveis no jogo.') : ''}
    ${guidance}
    ${draw?html`<div id="camp-controls" class="fields">${query}${controls}</div><div id="camp-result"></div>`:unavailable()}
    ${nav({eventos:'Agenda completa',missoes:'Missões do jogo',ranking:'Classificações'})}`);
}

