// A maior marca é individual. Não somar dois personagens para cumprir um objetivo.
async function metasConta(ctx,user) {
  const dados=await get('metasconta');
  const descricoes={nivel:'Nível normal',resets:'Resets',abates:'Abates registrados',arena:'Abates de hoje na Arena'};
  const contagem=v=>/^\d+$/.test(String(v))?BigInt(v):null;
  const painel=dados.metas.map(({campo,alvo})=>{
    const valores=dados.personagens.map(c=>({nome:c.nome,valor:contagem(c[campo])})).filter(x=>x.valor!==null);
    const melhor=valores.reduce((a,b)=>a&&a.valor>=b.valor?a:b,null);
    if(!melhor)return card(descricoes[campo],muted('Sem registro válido para esta meta.'));
    const objetivo=BigInt(alvo),atingida=melhor.valor>=objetivo;
    const atual=atingida?alvo:Number(melhor.valor);
    return card(descricoes[campo],html`<div class="split"><b>${melhor.nome}</b><span>${n(melhor.valor)} de ${n(alvo)}</span></div>
      <progress value="${atual}" max="${alvo}" aria-label="${descricoes[campo]}"></progress>
      ${muted(atingida?'Meta atingida no registro do jogo.':'Faltam '+n(objetivo-melhor.valor)+'.')}`);
  });
  return page('Objetivos de GP',html`${playerNav(user,'metasconta')}${link('central/premios','Abrir recompensas','btn')}
    <div class="split"><span>Dia do servidor · ${dados.dia?.split('-').reverse().join('/')||'indisponível'}</span>${refresh}</div>
    ${note('Cada meta usa a melhor marca de um personagem da conta. As metas estão em avaliação e ainda não rendem GP.')}
    ${dados.personagens.length?html`${grid(painel)}<h2>Por personagem</h2>
      ${table(['Personagem','Nível normal','Resets','Abates','Arena hoje'],dados.personagens.map(c=>[c.nome,n(c.nivel),n(c.resets),n(c.abates),n(c.arena)]))}
      ${muted('Os números refletem o último salvamento do jogo. A Arena usa o dia do servidor. Um traço indica ausência de registro.')}`:muted('Nenhum personagem elegível para a apuração.')}
    ${link('progresso','Ver histórico de caça')}`);
}
