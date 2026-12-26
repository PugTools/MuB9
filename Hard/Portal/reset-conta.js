// Apenas leitura. Pesos e resultados ficam na memória desta página.
async function resetConta(ctx,user) {
  const titulo='Meu próximo reset', topo=playerNav(user,'resetconta');
  const dados=await get('resetconta');
  if(dados.teste)return page(titulo,html`${topo}${note('A homologação não consulta personagens do jogo.')}`);
  if(!dados.personagens.length)return page(titulo,html`${topo}${muted('Nenhum personagem disponível para consulta nesta conta.')}`);
  const [regras,classes]=await Promise.all([get('regras'),get('classes')]);
  const r=regras.reset,limite=65000,inteiro=(v,max=2147483647)=>Number.isSafeInteger(v)&&v>=0&&v<=max;
  const chaves=Object.keys(attributes);
  // Mesmo contrato numérico de Gerar-Perfil.ps1. A última faixa é aberta.
  let anterior=0;
  const valida=r?.nivel===1700&&inteiro(r.pontos)&&r.pontos>0&&Array.isArray(r.faixas)&&
    r.faixas.every(f=>{
      if(!f||!inteiro(f.de)||f.de!==anterior+1||!inteiro(f.zen)||!f.zen||
        (f.ate!==null&&(!inteiro(f.ate,2147483646)||f.ate<f.de)))return false;
      anterior=f.ate??2147483647;
      return true;
    })&&anterior===2147483647;
  if(!valida)return page(titulo,html`${topo}${note('A tabela de reset está incompleta. A previsão está suspensa.')}`);

  function conferencias(c) {
    const arvore=(salva,pontos)=>salva?'Registro com '+n(pontos)+' pontos':'Sem registro';
    return grid([
      card('Árvores e frutos',html`
        ${line('Master',arvore(c.registroMaster,c.pontosMaster))}
        ${line('Avançada',arvore(c.registroAvancado,c.pontosAvancados))}
        ${line('Frutos adicionados / retirados',n(c.frutosAdicionados)+' / '+n(c.frutosRetirados))}
        ${muted('Os pontos das árvores não contam como níveis. Preservar habilidades e evolução ao voltar ao nível 1 ainda exige validação no jogo.')}`),
      card('Conferências do personagem',html`
        ${line('Mapa salvo',inteiro(c.mapa)?link('atlas/'+c.mapa,'Mapa '+n(c.mapa)):'Sem registro')}
        ${line('Inventário',c.inventario?'Dados salvos':'Sem dados')}
        ${line('Loja pessoal',c.registroLoja==null?'Vínculo indisponível':c.registroLoja?'Estado '+n(c.estadoLoja):'Sem registro')}
        ${line('Restauração offline',c.registroOffline?'Há registro':'Sem registro')}
        ${muted('A consulta não lê equipamentos individuais. Os registros de loja e atividade offline não garantem que estejam ativos. Verifique o mapa e os requisitos dos itens antes de planejar a volta ao nível 1.')}
        ${link('itens','Conferir itens e requisitos')}`)
    ]);
  }

  // Maiores restos com desempate na ordem de Progresso.lua. Os produtos
  // entre os pesos e a capacidade máxima das classes cabem em inteiros JS.
  function pesos(c,f,ativos,total) {
    const linha=$('#resetDistribuicao');
    function atualizar(){
      const campos=ativos.map(k=>$('#resetPeso_'+k));
      const valores=campos.map(campo=>campo.valueAsNumber);
      if(campos.some(campo=>!campo.validity.valid)||!valores.every(v=>inteiro(v,limite))){
        show(linha,muted('Use pesos inteiros entre 0 e '+n(limite)+'.'));return;
      }
      const soma=valores.reduce((a,b)=>a+b,0);
      if(!soma){show(linha,muted('Informe pelo menos um peso maior que zero.'));return;}
      const partes=valores.map(v=>Math.floor(total*v/soma));
      const ordem=valores.map((v,i)=>({i,resto:total*v%soma})).sort((a,b)=>b.resto-a.resto||a.i-b.i);
      const sobra=total-partes.reduce((a,b)=>a+b,0);
      for(let i=0;i<sobra;i++)partes[ordem[i].i]++;
      const excesso=ativos.filter((k,i)=>f[k]+partes[i]>limite);
      show(linha,html`${excesso.length?note('Esta distribuição ultrapassa '+n(limite)+' em '+excesso.map(k=>attributes[k]).join(', ')+'. Ajuste os pesos.') : ''}
        ${table(['Atributo','Atual','Base','Distribuição','Projeção'],ativos.map((k,i)=>[
          attributes[k],n(c[k]),n(f[k]),'+'+n(partes[i]),n(f[k]+partes[i])]),undefined,'pairs')}`);
    }
    $('#resetPesos').oninput=atualizar;
    atualizar();
  }

  function montar(c) {
    const area=$('#resetConsulta');
    const classe=inteiro(c.classe,239)?classes.find(x=>x.id===Math.floor(c.classe/16)&&x.classeBD===x.id*16):null;
    const ficha=card(c.nome,html`
      ${line('Família',classe?link('classes/'+classe.id,classLabel(classe.nome)):'Não identificada')}
      ${line('Resets já feitos',n(c.resets))}
      ${line('Nível normal',n(c.nivel))}
      ${line('Nível Master salvo',c.registroMaster?n(c.master):'Sem registro')}
      ${line('Zen na mochila',n(c.zen))}
      ${line('Pontos livres atuais',n(c.pontos))}`);
    const saldo=typeof c.zen==='string'&&/^\d{1,10}$/.test(c.zen)?Number(c.zen):c.zen;
    const projecao=inteiro(c.nivel,400)&&c.nivel>0&&inteiro(c.master,1300)&&(!c.master||c.nivel===400)&&
      inteiro(saldo,4294967295)&&inteiro(c.resets,2147483646)?progressHard(c,r):null;
    if(!projecao){
      show(area,html`${ficha}${note('Os níveis, o contador ou o saldo estão fora do intervalo previsto. Confira os valores no jogo.')}${conferencias(c)}`);
      return;
    }
    const q=projecao;
    const pendencias=[];
    if(q.levels)pendencias.push('Faltam '+n(q.levels)+' níveis.');
    if(q.missing)pendencias.push('Faltam '+n(q.missing)+' Zen na mochila.');
    if(dados.sessao!==0)pendencias.push('Confira se o personagem saiu do jogo.');
    if(c.registroOffline)pendencias.push('Há restauração de atividade offline.');
    if(c.registroLoja==null||c.registroLoja&&c.estadoLoja!==0)pendencias.push('Verifique o estado da loja pessoal.');
    if(!c.registroMaster||!c.registroAvancado)pendencias.push('Falta confirmar uma ou mais árvores de habilidades.');
    if(!classe||!c.inventario)pendencias.push('Classe ou inventário sem leitura completa.');
    const preparo=card('O que falta para o reset',html`
      ${pendencias.length?html`<ul>${pendencias.map(x=>html`<li>${x}</li>`)}</ul>`:muted('A prévia não encontrou impedimentos nos campos consultados.')}
      ${muted('O reset continua em homologação. A compatibilidade dos itens equipados, das habilidades e dos pontos permanentes ainda depende do jogo.')}`);
    const custos=r.faixas.filter(f=>f.ate===null||f.ate>=q.next).map(f=>{
      const ini=Math.max(q.next,f.de), fim=f.ate;
      return [fim===null?n(ini)+'+':n(ini)+' a '+n(fim),n(f.zen),fim===null?'Faixa aberta':n(BigInt(fim-ini+1)*BigInt(f.zen))];
    });
    const previsao=detail('Planejar os próximos gastos em Zen',html`
      ${muted('A conta começa no próximo reset. O valor do intervalo não desconta o que você já tem na mochila.')}
      ${table(['Resets restantes','Zen por reset','Zen no intervalo'],custos)}`);
    const meta=card('Reset '+n(q.next),html`
      ${line('Nível estimado',n(q.level)+' de '+n(r.nivel))}
      <progress aria-label="Nível estimado" max="${r.nivel}" value="${q.level}"></progress>
      ${line('Níveis que faltam',n(q.levels))}
      ${line('Custo nesta faixa',n(q.cost)+' Zen')}
      ${line(q.missing?'Falta na mochila':'Sobraria na mochila',n(q.missing||saldo-q.cost)+' Zen')}
      ${line('Pontos por reset',n(r.pontos))}
      ${line('Acumulado de resets',q.points===null?'Excede o limite':n(q.points)+' pontos')}
      ${muted('O cálculo usa o Zen da mochila e soma o nível normal ao Master salvo. A ausência do registro Master conta como zero na estimativa.')}`);
    let simulador,ativos=null;
    if(!classe||!inteiro(c.pontos)||!chaves.every(k=>inteiro(classe[k],limite)&&inteiro(c[k],limite))){
      simulador=note('Classe, atributos ou pontos fora do intervalo previsto. Distribuição indisponível.');
    }else{
      const campos=chaves.filter(k=>k!=='comando'||classe.id===4);
      const capacidade=campos.reduce((a,k)=>a+limite-classe[k],0);
      if(q.points===null||q.points>capacidade){
        simulador=note('Os pontos projetados excedem a capacidade da classe de '+n(capacidade)+' pontos. Este reset exige revisão do limite.');
      }else{
        ativos=campos;
        simulador=card('Distribuir os '+n(q.points)+' pontos projetados',html`
          ${muted('Informe a proporção para cada atributo. Pesos iguais dividem os pontos por igual. O cálculo parte da base da classe no nível 1 e deixa de fora possíveis pontos permanentes.')}
          <div class="fields" id="resetPesos">${ativos.map(k=>number('resetPeso_'+k,attributes[k],1,0,limite))}</div>
          <div id="resetDistribuicao" aria-live="polite"></div>
          ${line('Capacidade a partir da base',n(capacidade)+' pontos')}
          ${muted('Cada atributo vai até '+n(limite)+'. Comando vale apenas para a família Dark Lord. Nenhum peso é enviado ao servidor.')}`);
      }
    }
    show(area,html`${grid([ficha,meta])}${preparo}${previsao}${simulador}${conferencias(c)}`);
    if(ativos)pesos(c,classe,ativos,q.points);
  }
  ctx.mount=()=>{
    const seletor=$('#resetPersonagem');
    seletor.onchange=()=>montar(dados.personagens[seletor.selectedIndex]);
    seletor.onchange();
  };
  const estado=dados.sessao===1?'Conta conectada ao jogo. Os valores podem mudar antes do próximo salvamento.':
    dados.sessao===0?'Conta desconectada do jogo.':'Estado da sessão de jogo indisponível.';
  return page(titulo,html`${topo}
    ${note('Esta prévia não movimenta pontos ou Zen.')}
    ${muted('Consulta de '+horaVip(dados.consulta)+' pelo relógio do servidor. '+estado)}
    <div class="fields">${select('resetPersonagem','Personagem',dados.personagens.map((c,i)=>[i,c.nome]),0)}</div>
    <div id="resetConsulta"></div>
    ${link('central/reset','Programar reset','btn')}
    ${nav({reset:'Ver tabela e metas',planejar:'Planejar atributos atuais',carteira:'Consultar baús e lojas'})}`);
}
