// A ficha já foi consultada pelo painel. O planejamento inteiro fica nesta página.
async function planejar(ctx,user) {
  const titulo='Distribuir pontos', topo=playerNav(user,'planejar');
  const personagens=user.personagens||[];
  if(!personagens.length) return page(titulo,html`${topo}${note('Crie um personagem no jogo para planejar seus pontos.')}`);
  const alvo=/^personagem-([1-9][0-9]*)$/.exec(ctx.arg||'')?.[1];
  if(alvo&&!personagens.some(c=>c.ficha===alvo))return page(titulo,html`${topo}${note('Personagem indisponível. Abra o painel novamente.')}`);
  const [r,classes,catalogo]=await Promise.all([get('regras'),get('classes'),ctx.arg&&!alvo?get('itens'):null]);
  const item=catalogo?.itens?.find(i=>i.chave===ctx.arg);
  if(ctx.arg&&!alvo&&!item) return page(titulo,html`${topo}${note('Este código de item não está no catálogo.')}${link('itens','Escolher outro item')}`);
  const base=r.servicos?.atributoBase, ponto=r.servicos?.atributoPonto;
  const limite=65000, maxInt=2147483647, al=user.vip?.al??user.conta.plano;
  const inteiro=(x,teto=maxInt)=>Number.isSafeInteger(x)&&x>=0&&x<=teto;
  const custosAtivos=r.custosAtributosAtivos??(base===10000&&ponto===10);
  if(al===1||!inteiro(al,3)||!r.faixasJogo?.[al]||!inteiro(base)||!inteiro(ponto)||!custosAtivos)
    return page(titulo,html`${topo}${note('O perfil do servidor ou a taxa por atributo está sem confirmação. Atualize o painel antes de montar a distribuição.')}`);
  const chaves=['forca','agilidade','vitalidade','energia','comando'];
  const comandos=['/f','/a','/v','/e','/c'];
  const familia=c=>inteiro(c.classe,239)?classes.find(f=>f.id===Math.floor(c.classe/16)&&f.classeBD===f.id*16):null;
  const opcoes=classes.filter(f=>personagens.some(c=>familia(c)===f)).map(f=>[f.id,classLabel(f.nome)]);
  // Mesmos maiores restos e desempate na ordem dos atributos de Nucleo/Progresso.lua.
  // Com até 2.147.483.647 pontos e peso de até 65.000, os produtos são inteiros exatos.
  function repartir(total,pesos){
    const soma=pesos.reduce((a,b)=>a+b,0);
    const partes=pesos.map(v=>Math.floor(total*v/soma));
    const ordem=pesos.map((v,i)=>({i,resto:(total*v)%soma})).sort((a,b)=>b.resto-a.resto||a.i-b.i);
    const sobra=total-partes.reduce((a,b)=>a+b,0);
    for(let k=0;k<sobra;k++) partes[ordem[k].i]++;
    return partes;
  }
  function montar(c){
    const f=familia(c), area=$('#plEditor');
    if(!f||!inteiro(c.pontos)||!inteiro(c.zen)||!chaves.every(k=>inteiro(c[k],limite))){
      show(area,note('A classe, os pontos, os atributos ou o saldo estão fora dos limites previstos. Consulte a ficha do personagem no jogo.'));
      return;
    }
    const dl=f.id===4;
    const ativos=chaves.slice(0,dl?5:4);
    const ficha=card(c.nome,html`
      ${line('Classe base',link('classes/'+f.id,classLabel(f.nome)))}
      ${line('Pontos livres',n(c.pontos))}${line('Zen na mochila',n(c.zen))}
      ${muted('Dados do último salvamento. Confira /pontos e /zen no jogo antes de distribuir.')}
      ${!dl?muted('Comando é exclusivo da família Dark Lord.'):''}`);
    const taxa=card('Custo por atributo',html`
      ${line('Por comando',n(base)+' Zen')}${line('Por ponto',n(ponto)+' Zen')}
      ${line('Limite final por atributo',n(limite))}
      ${muted('Cada atributo com acréscimo gera um comando. Apenas o Zen da mochila entra na conta.')}`);
    let comparacao='',faltas=null;
    if(item){
      const nivel=inteiro(c.nivel)&&inteiro(c.master)?c.nivel+c.master:null;
      const etapa=item.classes?.[f.codigo];
      const nivelOK=inteiro(item.nivel)&&nivel!=null&&nivel>=item.nivel;
      const alvo=etapa===1?f.nome:f.evolucoes?.find(e=>e.id===etapa)?.nome;
      const compativel=inteiro(etapa)&&etapa>0&&!!alvo;
      const faltam=k=>inteiro(item[k])?Math.max(0,item[k]-c[k]):null;
      const difs=ativos.map(faltam);
      const completo=difs.every(v=>v!=null)&&(!item.comando||dl);
      const total=completo?difs.reduce((a,b)=>a+b,0):null;
      const preco=completo?difs.filter(v=>v>0).length*base+total*ponto:null;
      const dentro=ativos.every(k=>inteiro(item[k],limite));
      if(compativel&&nivelOK&&completo&&dentro&&total>0&&total<=c.pontos&&preco<=c.zen) faltas=difs;
      comparacao=card('Requisitos de '+(item.pt||item.nome),html`
        ${line('Item',link('itens/'+item.chave,item.chave+' · '+item.nome))}
        ${line('Evolução de referência',compativel?classLabel(alvo):'Sem referência para esta família')}
        ${line('Nível salvo / exigido',n(nivel)+' / '+n(item.nivel))}
        ${table(['Atributo','Salvo','Exigido','Falta'],ativos.map(k=>[attributes[k],n(c[k]),n(item[k]),n(faltam(k))]),undefined,'pairs')}
        ${completo?line('Pontos necessários',n(total)):muted('Há requisitos sem informação compatível para esta classe.')}
        ${completo?line('Custo estimado',n(preco)+' Zen'):''}
        ${muted('A comparação usa os atributos salvos e a ficha básica. Confirme a evolução no cliente, os bônus dos equipamentos e a exigência do item melhorado antes de gastar pontos.')}
        ${faltas?html`<button type="button" id="plAplicarMeta">Preencher a simulação com o que falta</button>`:
          note(!compativel?'Confira a classe na ficha do item.':!nivelOK?'Confira o nível exigido pelo item.':
            !completo||!dentro?'Requisitos fora do alcance desta simulação.':!total?'Os atributos salvos já alcançam os valores básicos.':
            total>c.pontos?'Faltam '+n(total-c.pontos)+' pontos livres.':'Faltam '+n(preco-c.zen)+' Zen.')}
        ${link('planejar','Voltar ao planejamento livre')}`);
    }
    if(!c.pontos){
      show(area,html`${comparacao}${grid([ficha,taxa])}${attrTable(c)}${note('Sem pontos livres. Atualize o painel depois de ganhar pontos e salvar o personagem.')}`);
      return;
    }
    const modelos=[
      ['Partes iguais',ativos.map(()=>1)],
      ['Exemplo Hard · 2 / 3 / 1 / 4'+(dl?' / 0':''),[2,3,1,4,0].slice(0,ativos.length)],
      ...ativos.map((k,i)=>['Só '+attributes[k],ativos.map((_,j)=>Number(i===j))])
    ];
    const campo=(id,nome,valor,max)=>html`<label>${nome}
      <input type="text" inputmode="numeric" autocomplete="off" spellcheck="false" id="${id}"
        value="${valor}" maxlength="${String(max).length}" pattern="[0-9]+" required></label>`;
    show(area,html`${comparacao}${grid([ficha,taxa])}
      ${card('Comando de atributos',html`
        <div class="fields"><label>Comando do jogo<input type="text" autocomplete="off" id="plChat" maxlength="32" placeholder="/addstr 100"></label>
        <button type="button" id="plLer" class="outline">Ver prévia</button></div>
        <p role="status" id="plChatMsg"></p>
        ${muted('Use /addstr, /addagi, /addvit, /addene'+(dl?' ou /addcmd':'')+' e a quantidade. A prévia substitui a seleção sem gastar pontos.')}`)}
      ${card('Distribuição',html`
        <div class="fields">
          ${select('plModo','Como dividir',[['pesos','Por pesos'],['exato','Pontos exatos']])}
          <div id="plTotal">${campo('plQtd','Pontos para usar',c.pontos,c.pontos)}</div>
          <div id="plModelo">${select('plPreset','Pesos iniciais',[...modelos.map(([nome],i)=>[i,nome]),['livre','Personalizado']])}</div>
        </div>
        <p class="muted" id="plAjuda"></p>
        <div class="fields">${ativos.map(k=>campo('pl_'+k,attributes[k],1,limite))}</div>
        ${muted('Use números inteiros de 0 a '+n(limite)+'. Deixe zero nos atributos que deseja manter.')}`)}
      <div id="plResultado" aria-live="polite"></div>`);
    const resultado=$('#plResultado');
    const modo=$('#plModo'), modelo=$('#plPreset'), qtd=$('#plQtd');
    const campos=ativos.map(k=>$('#pl_'+k));
    const ler=el=>/^[0-9]+$/.test(el.value)?Number(el.value):NaN;
    const erro=texto=>show(resultado,note(texto));
    function atualizar(){
      const porPesos=modo.value==='pesos', valores=campos.map(ler);
      if(!valores.every(x=>inteiro(x,limite))) return erro('Informe valores inteiros de 0 a '+n(limite)+' em todos os atributos.');
      const soma=valores.reduce((a,b)=>a+b,0);
      if(!soma) return erro('Escolha ao menos um atributo para receber pontos.');
      const total=porPesos?ler(qtd):soma;
      if(!inteiro(total,c.pontos)||!total) return erro('Distribua entre 1 e '+n(c.pontos)+' pontos livres.');
      const partes=porPesos?repartir(total,valores):valores;
      const linhas=ativos.map((k,i)=>{
        const acrescimo=partes[i], atual=c[k];
        return {nome:attributes[k],atual,acrescimo,final:atual+acrescimo,
          taxa:acrescimo?base+ponto*acrescimo:0,cmd:comandos[i]+' '+acrescimo};
      });
      const excesso=linhas.filter(x=>x.final>limite);
      if(excesso.length) return erro(html`Ajuste a distribuição. ${excesso.map(x=>html`<div>${x.nome} só comporta mais ${n(limite-x.atual)} pontos. Você destinou ${n(x.acrescimo)}.</div>`)}`);
      const usados=linhas.filter(x=>x.acrescimo);
      if(usados.some(x=>!inteiro(x.taxa)||!x.taxa)) return erro('Custo fora do intervalo aceito. Consulte a administração.');
      const custo=usados.reduce((a,x)=>a+x.taxa,0);
      const saldo=c.zen-custo;
      const disponivel=Number(user.conta.sessao)===0&&!!c.ficha;
      const copiar=x=>html`<button class="outline" type="button" data-copy="${x.cmd}" aria-label="Copiar ${x.cmd}">Copiar ${x.cmd}</button>`;
      show(resultado,card('Prévia de '+c.nome,html`
        ${line('Pontos usados',n(total))}${line('Pontos restantes',n(c.pontos-total))}
        ${line('Custo de '+n(usados.length)+(usados.length===1?' comando':' comandos'),n(custo)+' Zen')}
        ${saldo<0?note('Faltam '+n(-saldo)+' Zen na mochila. Ajuste o plano antes de copiar.'):line('Saldo previsto na mochila',n(saldo)+' Zen')}
        ${saldo<0?'':html`<div class="row">${disponivel?html`<button type="button" id="plSalvar">Aplicar em ${c.nome}</button>`:html`<span>Saia do jogo e atualize a ficha após dois minutos.</span>`} ${refresh}</div>
        <p role="status" id="plAviso"></p>`}
        ${table(['Atributo','Atual','Acréscimo','Final','Custo em Zen','Chat'],linhas.map(x=>[
          x.nome,n(x.atual),n(x.acrescimo),n(x.final),n(x.taxa),x.acrescimo&&saldo>=0?copiar(x):'—'
        ]),undefined,'pairs')}
        ${saldo>=0?muted('No jogo, escolha '+c.nome+' e cole um comando por vez. Aguarde ao menos um segundo e confira a confirmação antes de enviar o próximo. Se houver falha, confira o saldo e os pontos antes de repetir.'):''}`));
      const salvar=$('#plSalvar');
      if(salvar)salvar.onclick=async()=>{
        const resumo=usados.map(x=>x.nome+' +'+n(x.acrescimo)).join(', ');
        if(salvar.disabled||!confirm('Aplicar em '+c.nome+'?\n'+resumo+'\nCusto de '+n(custo)+' Zen. A distribuição é definitiva.'))return;
        const aviso=$('#plAviso');
        salvar.disabled=true;
        const controls=[...main.querySelectorAll('#plEditor input,#plEditor select,#plEditor button,#plPessoa,#plFamilia')];
        controls.forEach(el=>el.disabled=true);
        aviso.textContent='Salvando a distribuição…';
        try{
          const res=await post('atributos',[c.ficha,c.classe,c.pontos,c.zen,...chaves.map(k=>c[k]),...partes,...(dl?[]:[0])]);
          if(!aviso.isConnected)return;
          show(area,card('Pontos aplicados em '+c.nome,html`<p>${resumo}</p>${line('Pontos livres',n(res.pontos))}${line('Zen restante',n(res.zen))}
            ${link('painel','Conferir personagem','btn')}`));
          $('#plPessoa').disabled=$('#plFamilia').disabled=true;
        }catch(e){
          aviso.textContent=e.message+' Atualize a ficha antes de reenviar.';
          const refreshButton=resultado.querySelector('[data-refresh]');
          if(refreshButton)refreshButton.disabled=false;
        }
      };
    }
    function trocarModelo(){
      if(modelo.value!=='livre') campos.forEach((el,i)=>{el.value=modelos[Number(modelo.value)][1][i];});
      atualizar();
    }
    function trocarModo(){
      const pesos=modo.value==='pesos';
      $('#plTotal').hidden=$('#plModelo').hidden=!pesos;
      $('#plAjuda').textContent=pesos?
        'Os pesos definem proporções. As maiores sobras recebem os pontos de arredondamento e os empates seguem a ordem dos campos.':
        'Informe quantos pontos quer acrescentar em cada atributo. Os pontos que sobrarem ficam livres.';
      if(pesos){modelo.value='0';trocarModelo();}
      else {campos.forEach(el=>{el.value='0';});atualizar();}
    }
    if(faltas) $('#plAplicarMeta').onclick=()=>{
      modo.value='exato';trocarModo();
      campos.forEach((el,i)=>{el.value=faltas[i];});atualizar();
      resultado.scrollIntoView({block:'start'});
    };
    const lerChat=()=>{
      const text=$('#plChat').value.trim().toLowerCase();
      const m=/^\/(addstr|addagi|addvit|addene|addcmd|f|a|v|e|c)\s+([1-9][0-9]{0,4})$/.exec(text);
      const msg=$('#plChatMsg');
      const idx=m?['addstr','addagi','addvit','addene','addcmd','f','a','v','e','c'].indexOf(m[1])%5:-1;
      modo.value='exato';trocarModo();
      if(!m||Number(m[2])>limite||idx>=campos.length){
        msg.textContent=idx===4&&!dl?'Comando é exclusivo do Dark Lord.':'Informe um comando de atributo e de 1 a 65.000 pontos.';
        return;
      }
      campos[idx].value=m[2];atualizar();
      msg.textContent='Confira '+attributes[ativos[idx]]+' e o custo abaixo antes de confirmar.';
      resultado.scrollIntoView({block:'nearest'});
    };
    $('#plLer').onclick=lerChat;
    $('#plChat').onkeydown=e=>{if(e.key==='Enter'){e.preventDefault();lerChat();}};
    modo.onchange=trocarModo;
    modelo.onchange=trocarModelo;
    qtd.oninput=atualizar;
    campos.forEach(el=>{el.oninput=()=>{modelo.value='livre';atualizar();};});
    trocarModo();
  }
  ctx.mount=()=>{
    const filtro=$('#plFamilia');
    function filtrar(){
      const lista=personagens.map((c,i)=>({c,i})).filter(({c})=>!filtro.value||String(familia(c)?.id)===filtro.value);
      show($('#plLista'),select('plPessoa','Personagem',lista.map(({i,c})=>[i,c.nome+' · '+className(classes,c.classe)])));
      const pessoa=$('#plPessoa');
      if(alvo&&!filtro.value)pessoa.value=String(personagens.findIndex(c=>c.ficha===alvo));
      pessoa.onchange=()=>montar(personagens[Number(pessoa.value)]);
      pessoa.onchange();
    }
    filtro.onchange=filtrar;
    filtrar();
  };
  return page(titulo,html`${topo}
    ${card('Conta de '+user.login,html`<div class="fields">
      ${select('plFamilia','Classe base',[['','Todas as classes'],...opcoes])}
      <div id="plLista"></div></div>
      ${muted('Para aplicar pelo site, saia do jogo por dois minutos e encerre loja e ataque offline. Para usar os comandos, entre no personagem escolhido.')}`)}
    <div id="plEditor"></div>
    ${nav({comandos:'Comandos do jogo',progresso:'Meu progresso',classes:'Guia de classes'})}`,
    'Confira a prévia e escolha entre aplicar pelo site ou copiar os comandos para o jogo.');
}
