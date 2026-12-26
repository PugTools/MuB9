async function joiasConta(ctx,user) {
  const {personagens}=await get('joiasconta');
  const nomes=['Chaos','Bless','Soul','Life','Creation','Guardian','Harmony'];
  const render=()=>personagens.length?grid(personagens.map(c=>{
    const m=c.mochila;
    if(!m || !(Date.parse(m.validade)>Date.now()) || m.itens?.length!==nomes.length ||
        !m.itens.every(v=>Number.isSafeInteger(v)&&v>=0))
      return card(c.nome,muted('Sem contagem recente. Use /joias painel com este personagem e clique em Atualizar.'));
    return card(c.nome,html`${muted('Leitura de '+date(m.instante)+' · disponível até '+date(m.validade))}
      ${nomes.map((nome,i)=>line(nome,n(m.itens[i])))}
      ${line('Total de joias avulsas',n(m.itens.reduce((s,v)=>s+v,0)))}`);
  })):muted('Nenhum personagem disponível nesta conta.');
  ctx.mount=()=>{
    const caixa=$('#bolsaJoias');
    show(caixa,render());
    const prazos=personagens.filter(c=>c.mochila).map(c=>Date.parse(c.mochila.validade)).filter(v=>v>Date.now());
    if(!prazos.length)return;
    timer=setInterval(()=>{
      const agora=Date.now();
      if(prazos.some(t=>t<=agora)){
        show(caixa,render());
        for(let i=prazos.length-1;i>=0;i--)if(prazos[i]<=agora)prazos.splice(i,1);
        if(!prazos.length)clearInterval(timer);
      }
    },1000);
  };
  return page('Joias da mochila',html`${playerNav(user,'joiasconta')}
    <div class="split"><p>No jogo, digite <b>/joias painel</b>. Depois, atualize aqui.</p>${refresh}</div>
    ${note('A consulta mostra a última contagem por dez minutos. As joias continuam na mochila. Pacotes, baú e Gremory ficam de fora.')}
    <div id="bolsaJoias">${render()}</div>
    ${muted('Use /joias para consultar só no jogo. Com painel, a última contagem fica em arquivo local até ser substituída.')}
    ${link('central/banco','Acessar banco de joias')}
    ${link('carteira','Ver baús e lojas')} · ${link('progresso','Consultar o Gremory Case')}`);
}
