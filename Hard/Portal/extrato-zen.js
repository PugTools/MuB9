// Todos os filtros operam sobre a resposta privada já recebida.
async function extratoZen(ctx,user) {
  const titulo='Extrato de Zen', topo=playerNav(user,'extratozen');
  const d=await get('extratozen');
  if(d.teste)return page(titulo,html`${topo}${note('O portal de homologação não consulta saldos ou recibos do jogo.')}`);
  const avisos={
    ausente:'O registro de recibos do operador de Zen ainda não foi instalado. Os saldos abaixo continuam disponíveis para consulta.',
    indisponivel:'Não foi possível ler o registro de recibos. Os saldos são consultados separadamente.',
    vinculo:'O vínculo da conta com o armazenamento do jogo está ausente ou ambíguo. O histórico fica indisponível até a conferência.'
  };
  const ativo=d.estado==='disponivel'&&Array.isArray(d.movimentos);
  const zen=x=>Number.isSafeInteger(x)&&x>=0?n(x)+' Zen':'Indisponível';
  const nomes=d.personagens.map(p=>p.personagem);
  function detalhar(nome,tipo){
    const salvos=nome?d.personagens.filter(p=>p.personagem===nome):d.personagens;
    const saldo=card('Saldos salvos',html`
      ${line('Baú principal da conta',zen(d.bau))}
      ${salvos.length?salvos.map(p=>line('Mochila de '+p.personagem,zen(p.mochila))):muted('Sem personagem vinculado à conta.')}
      ${muted('O baú principal é compartilhado pelos personagens. O valor em jogo pode mudar até o próximo salvamento.')}
      ${link('carteira','Consultar baús extras e lojas')}`);
    if(!ativo)return saldo;
    const linhas=d.movimentos.filter(m=>(!nome||m.personagem===nome)&&(!tipo||String(m.sentido)===tipo));
    const soma=k=>linhas.filter(m=>m.sentido===k).reduce((s,m)=>s+m.quantidade,0);
    const deposito=soma(1),saque=soma(2);
    const resumo=card('Movimentos selecionados',html`
      ${line('Recibos',n(linhas.length))}
      ${line('Depósitos no baú',zen(deposito))}
      ${line('Saques do baú',zen(saque))}
      ${line('Variação do baú nesta seleção',n(deposito-saque)+' Zen')}
      ${muted('As somas consideram apenas os recibos visíveis pelo filtro.')}`);
    const troca=(antes,depois)=>html`${n(antes)} → ${n(depois)}`;
    return html`${grid([saldo,resumo])}
      ${card('Recibos do operador local',html`
        ${muted('Até 100 movimentos mais recentes dos personagens atuais. Os valores em Zen mostram o saldo antes e depois de cada operação. Horários de Brasília.')}
        ${table(['Data','Personagem','Operação','Zen','Mochila','Baú principal'],
          linhas.map(m=>[date(m.instante),m.personagem,m.sentido===1?'Depósito':'Saque',n(m.quantidade),
            troca(m.mochilaAntes,m.mochilaDepois),troca(m.bauAntes,m.bauDepois)]),
          'Nenhum recibo do operador para esta seleção.','pairs')}`)}`;
  }
  ctx.mount=()=>{
    const nome=$('#zenPersonagem'),tipo=$('#zenTipo');
    const atualizar=()=>show($('#zenDados'),detalhar(nome.value,tipo?.value||''));
    nome.onchange=atualizar;
    if(tipo)tipo.onchange=atualizar;
  };
  return page(titulo,html`${topo}
    ${muted('Saldos consultados em '+date(d.instante)+'. Os recibos abrangem as transferências feitas pelo operador de manutenção. As movimentações dentro do jogo não entram nesse histórico.')}
    ${ativo?'':note(avisos[d.estado]||avisos.indisponivel)}
    <div class="fields">
      ${select('zenPersonagem','Personagem',[['','Todos os personagens'],...nomes])}
      ${ativo?select('zenTipo','Movimento',[['','Todos os movimentos'],['1','Depósitos'],['2','Saques']]):''}
    </div>
    <div id="zenDados" aria-live="polite">${detalhar('','')}</div>`);
}
