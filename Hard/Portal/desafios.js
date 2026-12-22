const modalidadesB9=['Quiz do MU','Cálculo rápido','Palavra embaralhada'];
const desafioTexto='No mundo normal, use /participar desafio para ver a pergunta. Digite /participar resposta seguido da resposta. Uma tentativa por conta. A primeira resposta correta vale uma medalha no painel.';
function agendaDesafios(base,status) {
  const grade=status?.desafios;
  if(!base||!grade||!Number.isInteger(grade.minuto)||grade.minuto<0||!(grade.duracaoMin>0)||
      grade.minuto+grade.duracaoMin>60||base.eventos.some(e=>e.id==='desafio-0'))return base;
  const tipos=modalidadesB9.map((nome,i)=>({nome,id:'desafio-'+i,servidor:'GS',duracaoMin:grade.duracaoMin,requisitos:desafioTexto}));
  const ocorrencias=[];
  const final=Date.parse(base.ate+'T23:59:59-03:00');
  for(let t=Date.parse(base.de+'T00:00:00-03:00')+grade.minuto*60000,h=0;t<=final&&h<24*366;t+=3600000,h++){
    const {id,nome,servidor}=tipos[h%3];
    ocorrencias.push({id,nome,servidor,inicio:new Date(t).toISOString(),fim:new Date(t+grade.duracaoMin*60000).toISOString()});
  }
  // A agenda nativa já chega em ordem cronológica.
  const todas=[];
  let j=0;
  for(const nativo of base.ocorrencias){
    const t=Date.parse(nativo.inicio);
    while(j<ocorrencias.length&&Date.parse(ocorrencias[j].inicio)<t)todas.push(ocorrencias[j++]);
    todas.push(nativo);
  }
  return {...base,ocorrencias:todas.concat(ocorrencias.slice(j)),eventos:base.eventos.concat(tipos)};
}
function guiaDesafio(s) {
  const grade=s?.desafios;
  if(!grade)return muted('Desafios sem programação instalada.');
  const minuto=String(grade.minuto).padStart(2,'0');
  const hh=v=>String(v).padStart(2,'0')+':'+minuto;
  return html`<p>${desafioTexto}</p>
    ${muted('Começa no minuto '+minuto+' de cada hora e dura até '+n(grade.duracaoMin)+' minutos. Sem custo, sem requisito de reset e sem prêmio em moeda. Horário de Brasília.')}
    ${modalidadesB9.map((nome,i)=>line(nome,Array.from({length:8},(_,j)=>hh(i+3*j)).join(' · ')))}
    ${s.jogo?'':note('Mundo normal sem confirmação de acesso.')}`;
}
async function medalhasConta(ctx,user) {
  const [dados,status]=await Promise.all([get('medalhas'),optional('status')]);
  const total=dados.historico.filter(v=>v.resultado==='vitoria').length;
  return page('Desafios e medalhas',html`${playerNav(user,'medalhas')}
    <div class="split"><b>${n(total)} medalha${total===1?'':'s'} nas últimas 168 rodadas</b>${refresh}</div>
    ${link('ranking/desafios/semana','Ver o ranking semanal de medalhas')}
    ${card('Como participar',guiaDesafio(status))}
    ${dados.parcial?note('Há registros indisponíveis. Atualize para conferir o histórico novamente.'):''}
    <h2>Minhas respostas</h2>
    ${table(['Data','Hora da rodada','Desafio','Resultado'],dados.historico.map(v=>[
       v.dia,String(v.hora).padStart(2,'0')+'h',modalidadesB9[v.hora%3],v.resultado==='vitoria'?pill('Medalha'):'Tentativa'
    ]),'Nenhuma resposta registrada para os personagens desta conta nos últimos sete dias.')}
    ${link('eventos','Ver agenda completa')}`);
}
