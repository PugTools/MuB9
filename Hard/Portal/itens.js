// Catálogo público. Somente as ofertas e referências já publicadas pelo portal.
async function itens(ctx) {
  const [catalogo,classes,atlasPublico]=await Promise.all([get('itens'),get('classes'),optional('atlas')]);
  const {itens:lista,lojas,ruud}=catalogo;
  const secoes={
    'Swords':'Espadas','Axes':'Machados','Maces and Scepters':'Maças e cetros','Spears':'Lanças',
    'Bows and Crossbows':'Arcos e bestas','Staffs and Books':'Cajados e livros','Shields':'Escudos',
    'Helms':'Elmos','Armors':'Armaduras','Pants':'Calças','Gloves':'Luvas','Boots':'Botas',
    'Wings and Misc':'Asas e outros','Pets and Misc':'Mascotes e outros','Jewels and Misc':'Joias e outros',
    'Magic books':'Livros de magia','Muuns':'Muuns',
    'Unk1':'Outros 1','Unk2':'Outros 2','Unk3':'Outros 3','Unk4':'Outros 4'
  };
  const nome=i=>i.pt||translated(itemLabels,i.nome)||'Item '+i.chave;
  const grupo=i=>translated(secoes,i.grupo)||'Seção '+i.secao;
  const vendedor=l=>l.pt||l.nome||'NPC '+l.npc;
  const named=(titulo,origem)=>html`<div><b>${titulo}</b>${origem&&origem!==titulo?html`<small>${origem}</small>`:''}</div>`;
  const duplo=(titulo,origem)=>origem&&origem!==titulo?titulo+' · '+origem:titulo;
  const inteiro=v=>Number.isInteger(v)&&v>=0;
  const indiceEditor=i=>inteiro(i.secao)&&inteiro(i.indice)&&i.indice<512?i.secao*512+i.indice:null;
  const caminhoNpc=l=>'itens/npc-'+l.npc;
  const voltar=link('itens','Todos os itens','btn outline');
  const topo=html`${guideNav('itens')}${catalogo.lojasIndisponiveis?note('Catálogo parcial. Lojas sem dados disponíveis nesta leitura — '+n(catalogo.lojasIndisponiveis)+'.'):''}`;
  const mapas=new Map((atlasPublico?.mapas||[]).map(m=>[m.id,m]));
  const mapaRef=id=>inteiro(id)?link('atlas/'+id,mapas.get(id)?.nome||'Mapa '+id):'—';
  const posicoes=new Map();
  for(const m of mapas.values()) for(const npc of m.npcs||[]) {
    if(!posicoes.has(npc.id)) posicoes.set(npc.id,[]);
    posicoes.get(npc.id).push({mapa:m.id,...npc});
  }
  const locais=l=>{
    const filtro=(p,k)=>!inteiro(l[k])||l[k]===p[k];
    const pontos=(posicoes.get(l.npc)||[]).filter(p=>filtro(p,'mapa')&&filtro(p,'x')&&filtro(p,'y'));
    if(pontos.length) return pontos;
    return inteiro(l.mapa)?[l]:[];
  };
  const localLoja=l=>{
    const refs=locais(l);
    if(!refs.length) return atlasPublico?'Sem posição pública':'Atlas indisponível';
    return refs.map(p=>html`<div>${mapaRef(p.mapa)}${inteiro(p.x)&&inteiro(p.y)?' · X '+p.x+' Y '+p.y:''}</div>`);
  };
  const lojasPorNpc=new Map(), ofertas=new Map(), precos=new Map();
  function incluir(indice,chave,valor){
    if(!indice.has(chave)) indice.set(chave,[]);
    indice.get(chave).push(valor);
  }
  for(const loja of lojas){
    if(inteiro(loja.npc)) incluir(lojasPorNpc,String(loja.npc),loja);
    for(const oferta of loja.ofertas||[]) incluir(ofertas,oferta.chave,{loja,oferta});
  }
  for(const registro of ruud) incluir(precos,registro.chave,registro);
  const linhaNpc=l=>[inteiro(l.npc)?link(caminhoNpc(l),named(vendedor(l),l.nome)):vendedor(l),l.npc,l.id,localLoja(l),n(l.ofertas?.length)];
  const painelNpcs=rows=>table(['Vendedor','NPC','Loja','Localização','Ofertas'],rows.map(linhaNpc),'Sem lojas publicadas.','pairs');
  const arg=ctx.arg||'';
  const npcSelecionado=/^npc-(\d+)$/.exec(arg)?.[1]||'';
  const item=lista.find(i=>i.chave===arg);
  if(arg&&!item&&(!npcSelecionado||!lojasPorNpc.has(npcSelecionado)))
    return page('Consulta indisponível',html`${topo}${note('O item ou vendedor solicitado não aparece neste catálogo.')}${voltar}`);
  if(item){
    const i=item, codigo=indiceEditor(i);
    const temClasse=classes.filter(c=>i.classes?.[c.codigo]>0);
    const estagio=(c,v)=>v===1?classLabel(c.nome):classLabel(c.evolucoes?.find(e=>e.id===v)?.nome||'')||'—';
    const lojasItem=ofertas.get(i.chave)||[];
    const ruudItem=precos.get(i.chave)||[];
    const familiaRuud=sigla=>{
      if(sigla==null) return 'Todas';
      const c=classes.find(x=>x.codigo===sigla);
      return c?link('classes/'+c.id,classLabel(c.nome)):sigla;
    };
    const opcao=v=>v===1?'Sim':v===0?'Não':n(v);
    const requisitos=Object.entries(attributes).map(([k,t])=>line(t,n(i[k])));
    const medidas=inteiro(i.largura)&&inteiro(i.altura)?n(i.largura)+' × '+n(i.altura):'—';
    const mesmoNome=lista.filter(x=>x.nome&&i.nome&&norm(x.nome)===norm(i.nome));
    const monstrosNome=(atlasPublico?.monstros||[]).filter(m=>i.nome&&m.drops?.some(d=>norm(d)===norm(i.nome)));
    const pista=atlasPublico?html`
      ${muted('A busca compara o nome original com a lista pública por monstro. A chance e o mapa de queda dependem das regras do jogo.')}
      ${mesmoNome.length>1?note('Há mais de um item com esse nome. O bestiário não distingue as versões pelo código.'):''}
      ${table(['Monstro','Nível','Mapas onde aparece'],monstrosNome.map(m=>[
        link('monstros/'+m.id,m.nome),n(m.nivel),html`<div class="row">${(m.mapas||[]).map(mapaRef)}</div>`
      ]),'Nenhum monstro com esse nome de item na lista pública.','pairs')}`:unavailable();
    return page(nome(i),html`${topo}
      <div class="head"><p>${i.nome||i.chave} · ${duplo(grupo(i),i.grupo)}</p>${voltar}</div>
      ${grid([
        card('Requisitos básicos',html`${line('Nível exigido',n(i.nivel))}${requisitos}
          ${muted('Valores de base. Confira no cliente os requisitos do item com melhorias e opções extras.')}
          ${link('planejar/'+i.chave,'Comparar com meu personagem','btn outline')}`),
        card('Ficha do item',html`
          ${line('Seção e índice',i.chave)}${codigo!=null?line('ItemIndex no editor',String(codigo)):''}
          ${line('Espaço na mochila',medidas)}${line('Dano mínimo / máximo',n(i.danoMin)+' / '+n(i.danoMax))}
          ${line('Defesa',n(i.defesa))}${line('Durabilidade',n(i.durabilidade))}
          ${i.durabilidadeMagica!=null?line('Durabilidade mágica',n(i.durabilidadeMagica)):''}
          ${muted('O traço indica um campo sem valor informado.')}`)
      ])}
      ${card('Classes com requisito registrado',html`
        ${table(['Classe base','Código no item','Evolução de referência'],temClasse.map(c=>[
          link('classes/'+c.id,classLabel(c.nome)),c.codigo+' '+i.classes[c.codigo],estagio(c,i.classes[c.codigo])
        ]),'Sem classes com código positivo na ficha.','pairs')}
        ${muted('O nome da evolução vem do guia de classes. Confira a permissão final no jogo.')}`)}
      ${card('Lojas de NPCs',html`
        ${table(['NPC','Localização','Aba','Melhoria','Sorte','Habilidade','Opção'],lojasItem.map(({loja:l,oferta:o})=>[
          inteiro(l.npc)?link(caminhoNpc(l),named(vendedor(l),l.nome)):vendedor(l),localLoja(l),n(o.aba),
          inteiro(o.nivel)?'+'+o.nivel:'—',opcao(o.sorte),opcao(o.skill),n(o.opcao)
        ]),'Sem ofertas de NPC para este código.','pairs')}
        ${lojasItem.length?muted('As opções seguem os códigos da loja. Consulte o valor em Zen no jogo.'):''}`)}
      ${card('Loja de Ruud',html`
        ${table(['Classe da oferta','Preço em Ruud','Quantidade configurada'],ruudItem.map(r=>[
          familiaRuud(r.classe),n(r.preco),n(r.quantidade)
        ]),'Sem ofertas de Ruud para este código.','pairs')}
        ${ruudItem.some(r=>r.quantidade===0)?muted('O arquivo registra zero no campo de quantidade em algumas ofertas. Confira a unidade de venda no NPC.'):''}`)}
      ${card('Possíveis drops',pista)}
      ${nav({itens:'Catálogo',monstros:'Bestiário',atlas:'Atlas',chaos:'Chaos Machine'})}`);
  }
  const grupos=new Map(lista.map(i=>[i.secao,duplo(grupo(i),i.grupo)]));
  const nomesNpc=Array.from(lojasPorNpc,([id,rows])=>[id,vendedor(rows[0])+' · '+id]).sort((a,b)=>a[1].localeCompare(b[1],'pt-BR'));
  const porItem=lista.map(i=>{
    const vendedores=Array.from(new Set((ofertas.get(i.chave)||[]).map(o=>o.loja)));
    const valores=precos.get(i.chave)||[];
    const busca=norm([i.chave,i.nome,nome(i),grupo(i),i.grupo,...vendedores.flatMap(l=>[l.nome,l.pt,l.npc])].join(' '));
    return {i,busca,vendedores,valores};
  });
  const onde=({vendedores,valores})=>html`<div class="row">
    ${vendedores.map(l=>inteiro(l.npc)?link(caminhoNpc(l),vendedor(l)):vendedor(l))}
    ${valores.length?pill('Ruud'):''}${!vendedores.length&&!valores.length?'—':''}</div>`;
  ctx.mount=()=>{
    const vendedorAtual=$('#itNpc'), area=$('#itLocal');
    function selecionarLoja(){
      show(area,vendedorAtual.value?painelNpcs(lojasPorNpc.get(vendedorAtual.value)||[]):'');
    }
    selecionarLoja();
    vendedorAtual.oninput=selecionarLoja;
    $('#itLimpar').onclick=()=>{
      if(npcSelecionado){location.hash='itens';return;}
      $('#filters').querySelectorAll('input,select').forEach(el=>{el.value='';});
      vendedorAtual.dispatchEvent(new Event('input',{bubbles:true}));
      $('#query').focus();
    };
    paginate(q=>{
      const secao=$('#itGrupo').value, classe=$('#itClasse').value, fonte=$('#itFonte').value;
      const teto=$('#itNivel').value, loja=vendedorAtual.value;
      const porCodigo=/^\d+[-/]\d+$/.test(q);
      const porNumero=/^\d+$/.test(q);
      return porItem.filter(({i,busca,vendedores,valores})=>{
        if(secao!==''&&String(i.secao)!==secao) return false;
        if(teto!==''&&(i.nivel==null||i.nivel>Number(teto))) return false;
        if(classe&&!(i.classes?.[classe]>0)) return false;
        if(loja&&!vendedores.some(l=>String(l.npc)===loja)) return false;
        if(fonte==='npc'&&!vendedores.length) return false;
        if(fonte==='ruud'&&!valores.some(r=>!classe||r.classe==null||r.classe===classe)) return false;
        if(porCodigo) return i.chave===q.replace('/','-');
        if(porNumero) return indiceEditor(i)===Number(q);
        return !q||busca.includes(q);
      });
    },rows=>table(['Item','Código','Categoria','Nível exigido','Onde comprar'],rows.map(row=>[
      link('itens/'+row.i.chave,named(nome(row.i),row.i.nome)),row.i.chave,grupo(row.i),n(row.i.nivel),onde(row)
    ]),undefined,'pairs'),24);
  };
  return page('Itens e lojas',html`${topo}
    ${detail('Vendedores e coordenadas',painelNpcs(lojas))}
    <div id="itLocal"></div>
    ${muted('Use o nome em português ou inglês, o código da seção e do item ou o ItemIndex do editor. Para localizar um vendedor por número, use a lista de NPCs.')}
    ${listControls('Item, código ou vendedor',[
      select('itGrupo','Categoria',[['','Todas'],...Array.from(grupos).sort((a,b)=>a[0]-b[0])]),
      select('itClasse','Classe com requisito',[['','Todas'],...classes.map(c=>[c.codigo,classLabel(c.nome)])]),
      html`<label>Nível exigido até<input type="number" id="itNivel" min="0" step="1" placeholder="Todos"></label>`,
      select('itFonte','Ofertas',[['','Todas as origens'],['npc','Lojas de NPCs'],['ruud','Loja de Ruud']]),
      select('itNpc','NPC',[['','Todos os vendedores'],...nomesNpc],npcSelecionado),
      html`<button type="button" class="outline" id="itLimpar">Limpar filtros</button>`
    ],'Ex. 5-151 ou 2711')}
    ${muted('Um traço indica informação ausente. Os filtros de classe e nível consideram só os requisitos publicados. A disponibilidade das ofertas pode mudar no jogo.')}`,
    n(lista.length)+' itens do servidor. Abra uma ficha para consultar atributos, espaço na mochila, classes e possíveis drops.');
}
