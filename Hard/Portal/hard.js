/* MU B9 · portal local. Nenhum dado da conta é persistido pelo JavaScript. */
(() => {
'use strict';
const $ = (sel, root = document) => root.querySelector(sel);
const main = $('#main'), nonce = $('meta[name="portal"]').content;
const zone = 'America/Sao_Paulo';
const dateFmt = new Intl.DateTimeFormat('pt-BR', {timeZone:zone, dateStyle:'short', timeStyle:'short'});
const dayFmt = new Intl.DateTimeFormat('sv-SE', {timeZone:zone, year:'numeric',month:'2-digit',day:'2-digit'});
const date = v => v && Number.isFinite(Date.parse(v)) ? dateFmt.format(new Date(v)) : '—';
const day = v => dayFmt.format(new Date(v));
const n = v => v == null || v === '' ? '—' : /^-?\d+$/.test(v) ? BigInt(v).toLocaleString('pt-BR') :
  Number.isFinite(Number(v)) ? Number(v).toLocaleString('pt-BR',{maximumFractionDigits:5}) : '—';
const yes = flag => flag == null ? '—' : flag ? 'Sim' : 'Não';
const money = v => (v / 100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'});
const norm = v => String(v ?? '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'');
const label = v => String(v ?? '').replace(/[\u0000-\u001f\u007f-\u009f]+/g,' ').trim();
const unique = rows => Array.from(new Set(rows)).sort((a,b) => String(a).localeCompare(String(b),'pt-BR'));

// Somente as partes literais dos modelos podem introduzir marcação.
class Markup { constructor(value){ this.value=value; } }
function encode(v) {
  if(v instanceof Markup) return v.value;
  if(Array.isArray(v)) return v.map(encode).join('');
  return String(v ?? '—').replace(/[&<>"']/g,c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'})[c]);
}
function html(parts, ...args) {
  return new Markup(parts.reduce((s,p,i) => s + (i ? encode(args[i-1]) : '') + p,''));
}
function show(el, content) { el.innerHTML = encode(content); }
const link = (target, title, css='') => html`<a class="${css}" href="#${target}">${title}</a>`;
const note = body => html`<div class="notice">${body}</div>`;
const muted = body => html`<p class="muted">${body}</p>`;
const pill = text => html`<span class="pill">${text}</span>`;
const line = (key,val) => html`<div class="line split"><span>${key}</span><b>${val}</b></div>`;
const card = (title,body,css='') => html`<section class="card ${css}"><h2>${title}</h2>${body}</section>`;
const grid = (body, css='') => html`<div class="grid ${css}">${body}</div>`;
const detail = (title,body) => html`<details><summary>${title}</summary>${body}</details>`;
const feature = (target,title,description) => link(target,html`<h3>${title}</h3><p>${description}</p>`,'card feature');
const nav = (items, chosen='') => html`<div class="nav2">${Object.entries(items).map(([k,v])=>link(k,v,k===chosen?'active':''))}</div>`;
const options = (pairs,chosen='') => pairs.map(p => {
  const [key,title]=Array.isArray(p)?p:[p,p];
  return html`<option value="${key}" ${String(key)===String(chosen)?html`selected`:''}>${title}</option>`;
});
const select = (id,title,pairs,chosen) => html`<label>${title}<select id="${id}" name="${id}">${options(pairs,chosen)}</select></label>`;
const number = (id,title,value=0,min=0,max=1000000000,step=1) =>
  html`<label>${title}<input type="number" id="${id}" name="${id}" value="${value}" min="${min}" max="${max}" step="${step}" required></label>`;
const page = (title,body,intro='',category='MU B9 · Season 20.2-3') =>
  html`<div class="wrap page"><div class="eyebrow">${category}</div><h1>${title}</h1>${intro?html`<p>${intro}</p>`:''}${body}</div>`;
function table(headers,rows,empty='Nenhum registro disponível.',layout='') {
  if(!rows.length) return muted(empty);
  return html`<div class="table ${layout}" tabindex="0" role="region" aria-label="${headers.join(', ')}"><table>
    <thead><tr>${headers.map(h=>html`<th scope="col">${h}</th>`)}</tr></thead>
    <tbody>${rows.map(row=>html`<tr>${row.map((c,index)=>html`<td data-label="${layout?headers[index]:''}">${c}</td>`)}</tr>`)}</tbody></table></div>`;
}

let timer, messageTimer, generation=0;
function toast(msg) {
  clearTimeout(messageTimer);
  const box=$('#toast'); box.textContent=msg; box.hidden=false;
  messageTimer=setTimeout(()=>{box.hidden=true;},5000);
}
async function request(path,fields) {
  const init={cache:'no-store',credentials:'same-origin',mode:'same-origin',redirect:'error'};
  if(fields) Object.assign(init,{method:'POST',headers:{'Content-Type':'text/plain;charset=UTF-8','X-Portal':nonce},body:fields.join('\n')});
  let reply;
  try { reply=await fetch(path,init); }
  catch { throw new Error('O portal local não respondeu. Confira se está aberto e atualize a página.'); }
  if(path==='/encerrar' && reply.ok) return;
  let body;
  try { body=await reply.json(); } catch { throw new Error('Atualize a página para reconectar ao portal local.'); }
  if(!reply.ok) throw Object.assign(new Error(body.erro || 'Consulta indisponível.'),{status:reply.status});
  return body;
}
// Apenas o catálogo público, compartilhado pelas páginas do Atlas por até um minuto.
let guiaDeItens, validadeItens=0;
function get(key) {
  if(key!=='itens') return request('/api/'+key);
  if(!guiaDeItens || Date.now()>=validadeItens){
    validadeItens=Date.now()+60000;
    guiaDeItens=request('/api/itens').catch(e=>{guiaDeItens=null;throw e;});
  }
  return guiaDeItens;
}
const post = (key,fields) => request('/api/'+key,fields);
const optional = key => get(key).catch(()=>null);
const planLabel=name=>name==='Free'?'Gratuito':name==='Skin exclusiva'?'Visual exclusivo':name;
const sandbox = note(html`<b>Simulação Hard</b> · As propostas abaixo servem para testes. O jogo segue os arquivos em uso. Não há cobrança ou alteração de saldo.`);
const guides = {guia:'Wiki',campanhas:'Calendário',atividades:'Atividades',classes:'Classes',itens:'Itens e lojas',mercado:'Mercado',missoes:'Missões',comandos:'Comandos',taxas:'Taxas configuradas',reset:'Reset',chaos:'Chaos Machine',calculadoras:'Calculadoras',regras:'Regras'};
const guideNav = chosen => nav(guides,chosen);
const refresh = html`<button type="button" class="outline" data-refresh>Atualizar</button>`;
const unavailable = () => muted('Consulta indisponível no momento.');
// Traduções de leitura do portal. Os nomes originais continuam pesquisáveis.
// Os exemplos de equipamento seguem o glossário local de Ajustes/PT-BR.
const classLabels={
  "Dark Wizard": "Mago Sombrio",
  "Soul Master": "Mestre das Almas",
  "Grand Master": "Grão-Mestre",
  "Soul Wizard": "Mago das Almas",
  "Darkness Wizard": "Mago das Trevas",
  "Dark Knight": "Cavaleiro Sombrio",
  "Blade Knight": "Cavaleiro da Lâmina",
  "Blade Master": "Mestre da Lâmina",
  "Dragon Knight": "Cavaleiro do Dragão",
  "Ignition Knight": "Cavaleiro das Chamas",
  "Fairy Elf": "Elfa das Fadas",
  "Muse Elf": "Elfa Musa",
  "High Elf": "Alta Elfa",
  "Noble Elf": "Elfa Nobre",
  "Royal Elf": "Elfa Real",
  "Magic Gladiator": "Gladiador Mágico",
  "Duel Master": "Mestre dos Duelos",
  "Magic Knight": "Cavaleiro Mágico",
  "Duple Knight": "Cavaleiro Duplo",
  "Dark Lord": "Lorde Sombrio",
  "Lord Emperor": "Lorde Imperador",
  "Empire Lord": "Lorde do Império",
  "Force Empire": "Força Imperial",
  "Summoner": "Invocadora",
  "Bloody Summoner": "Invocadora Sangrenta",
  "Dimension Master": "Mestra Dimensional",
  "Dimension Summoner": "Invocadora Dimensional",
  "Endless Summoner": "Invocadora Eterna",
  "Rage Fighter": "Lutador Furioso",
  "Fist Master": "Mestre dos Punhos",
  "Fist Blazer": "Punhos Flamejantes",
  "Bloody Fighter": "Lutador Sangrento",
  "Grow Lancer": "Lanceira",
  "Mirage Lancer": "Lanceira da Miragem",
  "Shining Lancer": "Lanceira Radiante",
  "Arcane Lancer": "Lanceira Arcana",
  "Rune Wizard": "Maga Rúnica",
  "Rune Spell Master": "Mestra dos Feitiços Rúnicos",
  "Rune Grand Master": "Grã-Mestra das Runas",
  "Infinity Rune Wizard": "Maga das Runas Infinitas",
  "Slayer": "Exterminadora",
  "Royal Slayer": "Exterminadora Real",
  "Master Slayer": "Mestra Exterminadora",
  "Slaughterer": "Ceifadora",
  "Rogue Slayer": "Exterminadora Renegada",
  "Gun Crusher": "Pistoleiro",
  "Gun Breaker": "Destruidor de Armas",
  "Master Gun Breaker": "Mestre Destruidor de Armas",
  "High Gun Crusher": "Pistoleiro de Elite",
  "Magnus Guncrasher": "Grande Pistoleiro",
  "White Wizard (Kundun)": "Mago Branco (Kundun)",
  "Light Master": "Mestre da Luz",
  "Shine Wizard": "Mago do Brilho",
  "Luminous Wizard": "Mago Luminoso",
  "Glory Wizard": "Mago da Glória",
  "Mage (Lemuria)": "Maga (Lemúria)",
  "Wo Mage": "Maga Wo",
  "Arch Mage": "Arquimaga",
  "Mystic Mage": "Maga Mística",
  "Battle Mage": "Maga de Batalha",
  "Illusion Knight": "Cavaleiro da Ilusão",
  "Mirage Knight": "Cavaleiro da Miragem",
  "Illusion Master": "Mestre da Ilusão",
  "Mystic Knight": "Cavaleiro Místico",
  "Phantom Pain Knight": "Cavaleiro da Dor Fantasma",
  "Alchemist": "Alquimista",
  "Alchemic Magician": "Mago Alquímico",
  "Alchemic Master": "Mestre Alquímico",
  "Alchemic Force": "Força Alquímica",
  "Creator": "Criador"
};
const skillLabels={
  "Poison": "Veneno",
  "Meteorite": "Meteorito",
  "Lightning": "Relâmpago",
  "Fire Ball": "Bola de Fogo",
  "Flame": "Chama",
  "Teleport": "Teletransporte",
  "Ice": "Gelo",
  "Twister": "Tornado",
  "Evil Spirit": "Espírito Maligno",
  "Hell Fire": "Fogo Infernal",
  "Defense": "Defesa",
  "Falling Slash": "Corte Descendente",
  "Lunge": "Estocada",
  "Uppercut": "Gancho",
  "Cyclone": "Ciclone",
  "Slash": "Corte",
  "Twisting Slash": "Corte Giratório",
  "Crescent Moon Slash": "Corte da Lua Crescente",
  "Greater Life": "Aumento de Vida",
  "Fire Breath": "Sopro de Fogo",
  "Triple Shot": "Tiro Triplo",
  "Heal": "Cura",
  "Greater Defense": "Aumento de Defesa",
  "Greater Damage": "Aumento de Dano",
  "Summon Goblin": "Invocar Goblin",
  "Summon Stone Golem": "Invocar Golem de Pedra",
  "Summon Assassin": "Invocar Assassino",
  "Summon Elite Yeti": "Invocar Yeti de Elite",
  "Summon Dark Knight": "Invocar Cavaleiro Sombrio",
  "Summon Bali": "Invocar Bali",
  "Power Wave": "Onda de Poder",
  "Force": "Força",
  "Fire Burst": "Explosão de Fogo",
  "Earthquake": "Terremoto",
  "Summon Party": "Invocar Grupo",
  "Greater Critical Damage": "Aumento de Dano Crítico",
  "Lance (Mana Glaive)": "Lança de Mana",
  "Stern": "Atordoar",
  "Remove Stern": "Remover Atordoamento",
  "Greater Mana": "Aumento de Mana",
  "Invisibility": "Invisibilidade",
  "Remove Invisibility": "Remover Invisibilidade",
  "Plasma Storm": "Tempestade de Plasma",
  "Order of Protection": "Ordem de Proteção",
  "Order of Restraint": "Ordem de Restrição",
  "Order of Tracking": "Ordem de Rastreamento",
  "Order of Weaken": "Ordem de Enfraquecimento",
  "Large Ring Blower": "Golpe Circular Amplo",
  "Upper Beast": "Fera Ascendente",
  "Chain Driver": "Golpe em Cadeia",
  "Dark Side": "Lado Sombrio",
  "Spin Step": "Passo Giratório",
  "Circle Shield": "Escudo Circular",
  "Obsidian": "Obsidiana",
  "Blast": "Explosão",
  "Inferno": "Inferno",
  "Blessing of Experience": "Bênção de Experiência",
  "Archangel Will": "Vontade do Arcanjo",
  "Ice break": "Quebra de Gelo",
  "Death Fire": "Fogo Mortal",
  "Death Ice": "Gelo Mortal",
  "Fixed Fire": "Fogo Fixo",
  "Aqua Beam": "Raio de Água"
};
const itemLabels={
  "Small Axe": "Machado Pequeno",
  "Mace": "Maça",
  "Light Spear": "Lança Leve",
  "Lapid Lance": "Lança Lapid",
  "Short Bow": "Arco Curto",
  "Entro Magic Gun": "Pistola Entro Magic",
  "Skull Staff": "Cajado da Caveira",
  "[Bound] Blue Moon Orb": "[Vinc.] Orbe Blue Moon",
  "Red Eye Wand": "Varinha Red Eye",
  "Small Shield": "Escudo Pequeno",
  "Bronze Helm": "Elmo de Bronze",
  "Pad Helm": "Elmo de Pano",
  "Leather Helm": "Elmo de Couro",
  "Vine Helm": "Elmo de Cipó",
  "Violent Wind Helm": "Elmo Violent Wind",
  "Robust Helm": "Elmo Robust",
  "Rune Pad Helm": "Elmo Rune Pad",
  "Slayer Red Wing Helm": "Elmo Slayer Red Wing",
  "Leather Gun Crusher Helm": "Elmo Leather Gun Crusher",
  "Glimmer Helm": "Elmo Glimmer",
  "Mage Pad Helm": "Elmo Mage Pad",
  "Illusion Knight Scale Helm": "Elmo Illusion Knight Scale",
  "Alchemist Spirit Helm": "Elmo Alchemist Spirit",
  "Bronze Armor": "Armadura de Bronze",
  "Pad Armor": "Armadura de Pano",
  "Leather Armor": "Armadura de Couro",
  "Vine Armor": "Armadura de Cipó",
  "Violent Wind Armor": "Armadura Violent Wind",
  "Robust Armor": "Armadura Robust",
  "Rune Pad Armor": "Armadura Rune Pad",
  "Slayer Red Wing Armor": "Armadura Slayer Red Wing",
  "Leather Gun Crusher Armor": "Armadura Leather Gun Crusher",
  "Glimmer Armor": "Armadura Glimmer",
  "Mage Pad Armor": "Armadura Mage Pad",
  "Illusion Knight Scale Armor": "Armadura Illusion Knight Scale",
  "Alchemist Spirit Armor": "Armadura Alchemist Spirit",
  "Bronze Pants": "Calças de Bronze",
  "Pad Pants": "Calças de Pano",
  "Leather Pants": "Calças de Couro",
  "Vine Pants": "Calças de Cipó",
  "Violent Wind Pants": "Calças Violent Wind",
  "Robust Pants": "Calças Robust",
  "Rune Pad Pants": "Calças Rune Pad",
  "Slayer Red Wing Pants": "Calças Slayer Red Wing",
  "Leather Gun Crusher Pants": "Calças Leather Gun Crusher",
  "Glimmer Pants": "Calças Glimmer",
  "Mage Pad Pants": "Calças Mage Pad",
  "Illusion Knight Scale Pants": "Calças Illusion Knight Scale",
  "Alchemist Spirit Pants": "Calças Alchemist Spirit",
  "Bronze Gloves": "Luvas de Bronze",
  "Pad Gloves": "Luvas de Pano",
  "Vine Gloves": "Luvas de Cipó",
  "Violent Wind Gloves": "Luvas Violent Wind",
  "[Lucky] Scale Gloves": "[Lucky] Luvas de Escamas",
  "Robust Gloves": "Luvas Robust",
  "Rune Pad Gloves": "Luvas Rune Pad",
  "Slayer Red Wing Gloves": "Luvas Slayer Red Wing",
  "Leather Gun Crusher Gloves": "Luvas Leather Gun Crusher",
  "Glimmer Gloves": "Luvas Glimmer",
  "Mage Pad Gloves": "Luvas Mage Pad",
  "Illusion Knight Scale Gloves": "Luvas Illusion Knight Scale",
  "Alchemist Spirit Gloves": "Luvas Alchemist Spirit",
  "Bronze Boots": "Botas de Bronze",
  "Pad Boots": "Botas de Pano",
  "Leather Boots": "Botas de Couro",
  "Vine Boots": "Botas de Cipó",
  "Violent Wind Boots": "Botas Violent Wind",
  "Robust Boots": "Botas Robust",
  "Rune Pad Boots": "Botas Rune Pad",
  "Slayer Red Wing Boots": "Botas Slayer Red Wing",
  "Leather Gun Crusher Boots": "Botas Leather Gun Crusher",
  "Glimmer Boots": "Botas Glimmer",
  "Mage Pad Boots": "Botas Mage Pad",
  "Illusion Knight Scale Boots": "Botas Illusion Knight Scale",
  "Alchemist Spirit Boots": "Botas Alchemist Spirit",
  "Wings of Elf": "Asas de Elfa",
  "Wings of Heaven": "Asas do Céu",
  "Wings of Satan": "Asas de Satã",
  "Jewel of Chaos": "Joia Chaos",
  "Crystal Morning Star": "Maça Estrela de Cristal",
  "Gem of Secret": "Gema do Segredo",
  "Pandora Pick [Two-Handed]": "Picareta de Pandora [Duas mãos]",
  "Kris": "Adaga Kris"
};
const eventLabels={
  "Castle Siege": "Cerco ao Castelo",
  "Blood Castle": "Castelo Sangrento",
  "Devil Square": "Praça do Diabo",
  "Chaos Castle": "Castelo do Caos",
  "Illusion Temple": "Templo da Ilusão",
  "Castle Deep": "Profundezas do Castelo",
  "Happy Hour": "Hora do Bônus",
  "Boss Battle": "Batalha de Chefes",
  "Arca Battle": "Batalha de Arca",
  "Tormented Square Battle": "Batalha da Praça Atormentada",
  "Invasão · Underworld": "Invasão do Submundo",
  "Invasão · Red Dragon": "Invasão do Dragão Vermelho",
  "Invasão · Golden": "Invasão dos Dourados",
  "Invasão · White Wizard": "Invasão do Mago Branco",
  "Invasão · New Year": "Invasão de Ano Novo",
  "Invasão · Easter": "Invasão de Páscoa",
  "Invasão · Summer": "Invasão de Verão",
  "Invasão · Christmas": "Invasão de Natal",
  "Invasão · Medusa": "Invasão da Medusa",
  "Invasão · Summon": "Invasão de Invocação",
  "Invasão · Egg": "Invasão dos Ovos"
};
const commandLabels={
  "/joias": "Contar joias na mochila", "/banco": "Consultar saldos", "/bau": "Consultar o baú",
  "/mercado": "Consultar lojas pessoais", "/recompensa": "Acompanhar o treino na Arena",
  "/participar": "Consultar a entrada em eventos", "/autoreset": "Ver condições de reset automático",
  "/autostat": "Distribuir pontos por peso",
  "/addstr": "Aumentar Força",
  "/addagi": "Aumentar Agilidade",
  "/addvit": "Aumentar Vitalidade",
  "/addene": "Aumentar Energia",
  "/addcmd": "Aumentar Comando",
  "/f": "Aumentar Força", "/a": "Aumentar Agilidade", "/v": "Aumentar Vitalidade",
  "/e": "Aumentar Energia", "/c": "Aumentar Comando",
  "/treino": "Encontrar treino na Arena", "/gp": "Consultar Goblin Points", "/ranking": "Ver classificações",
  "/reset": "Fazer reset",
  "/readd": "Redistribuir pontos",
  "/pkclear": "Limpar penalidade de PK",
  "/move": "Ir para outro mapa",
  "/post": "Enviar mensagem global",
  "/Buy": "Anunciar compra",
  "/Sell": "Anunciar venda",
  "/offstore": "Deixar a loja aberta",
  "/offattack": "Treinar desconectado",
  "/ware": "Trocar de baú",
  "/pack": "Agrupar joias",
  "/unpack": "Separar joias",
  "/status": "Consultar o personagem",
  "/zen": "Conferir saldo de Zen",
  "/pontos": "Ver pontos disponíveis",
  "/resetinfo": "Simular o próximo reset",
  "/vip": "Ver categoria da conta",
  "/ajuda": "Consultar ajuda"
};
const translated=(dictionary,name)=>Object.hasOwn(dictionary,name)?dictionary[name]:name;
const classLabel=name=>translated(classLabels,name);
const eventLabel=name=>translated(eventLabels,name);
const commandLabel=name=>translated(commandLabels,name);
const className=(classes,id)=>{
  const base=classes?.find(c=>Number(c.classeBD)===Math.floor(Number(id)/16)*16);
  return base?classLabel(base.nome):'Classe '+id;
};

function listControls(title,filters=[],hint='Digite para buscar') {
  return html`<div id="filters" class="fields"><label>${title}<input type="search" id="query" placeholder="${hint}" maxlength="150"></label>${filters}</div>
    <div id="results"></div><div class="split" id="pages"></div>`;
}
function paginate(filter, render, size=15) {
  const filters=$('#filters'), results=$('#results'), buttons=$('#pages');
  let current=0;
  function draw() {
    const rows=filter(norm($('#query').value.trim()));
    const last=Math.max(0,Math.ceil(rows.length/size)-1);
    current=Math.min(current,last);
    show(results,html`<small role="status">${n(rows.length)} ${rows.length===1?'resultado':'resultados'}</small>${rows.length ?
      render(rows.slice(current*size,(current+1)*size),current*size) : muted('Nenhum resultado para estes filtros.')}`);
    show(buttons,last ? html`<button class="outline" data-step="-1" ${current? '':html`disabled`}>Anterior</button>
      <span>${current+1} de ${last+1}</span><button class="outline" data-step="1" ${current<last?'':html`disabled`}>Próxima</button>` : '');
  }
  filters.oninput=()=>{current=0;draw();};
  buttons.onclick=e=>{if(e.target.dataset.step){current+=Number(e.target.dataset.step);draw();results.scrollIntoView({block:'start'});}};
  draw();
}
function filterList(rows,keys,render,size) {
  paginate(q=>rows.filter(x=>!q || keys.some(k=>norm(x[k]).includes(q))),render,size);
}
function agendaCastelo(a,s) {
  const data=s?.castelo,id='castle-siege';
  if(!a||!data||!(Date.parse(data.inicio)<Date.parse(data.fim))||
     a.eventos.some(e=>e.id===id||e.nome==='Castle Siege'))return a;
  const e={id,nome:'Castle Siege',servidor:'GSCS',inicio:data.inicio,fim:data.fim};
  const meta={id,nome:e.nome,servidor:e.servidor,duracaoMin:(Date.parse(e.fim)-Date.parse(e.inicio))/60000,
    requisitos:'Confira a inscrição da guilda e a abertura no jogo. Horário do ciclo atual do castelo.'};
  const itens=[...a.ocorrencias];
  const indice=itens.findIndex(x=>Date.parse(x.inicio)>Date.parse(e.inicio));
  itens.splice(indice<0?itens.length:indice,0,e);
  return {...a,eventos:[...a.eventos,meta],ocorrencias:itens,
    de:day(e.inicio)<a.de?day(e.inicio):a.de,ate:day(e.inicio)>a.ate?day(e.inicio):a.ate};
}
const estadoCS=s=>s?.mundoCS===true?'Mundo do castelo detectado':'Mundo do castelo sem confirmação';
const nextEvents = (agenda,now=Date.now()) => (agenda?.ocorrencias||[]).filter(e=>Date.parse(e.inicio)>now);
const openEvents = (agenda,now=Date.now()) => (agenda?.ocorrencias||[]).filter(e=>e.fim && Date.parse(e.inicio)<=now && Date.parse(e.fim)>now);
function countdown(at) {
  const total=Math.max(0,Math.ceil((Date.parse(at)-Date.now())/1000));
  const pad=num=>String(num).padStart(2,'0');
  return [Math.floor(total/3600),Math.floor(total/60)%60,total%60].map(pad).join(':');
}
const eventServer=s=>s==='GS'?'Mundo normal':s==='GSCS'?'Mundo do castelo':s==='GS + GSCS'?'Ambos os mundos':s;
function eventBlock(agenda, count=4, status) {
  if(!agenda) return unavailable();
  const now=Date.now(), upcoming=nextEvents(agenda,now).slice(0,count), open=openEvents(agenda,now);
  return html`${status?.jogo===false?muted('Mundo normal sem confirmação de acesso. Consulte os horários previstos abaixo.'):''}
    ${open.length?html`<div class="windowNow"><b>Dentro do horário previsto</b>
      ${open.map(e=>html`<div class="split">${link('eventos/'+encodeURIComponent(e.id),eventLabel(e.nome))}
        <small>Até ${date(e.fim)} · ${eventServer(e.servidor)}</small></div>`)}
      ${muted('Confira a abertura no jogo. O calendário não recebe confirmações ao vivo.')}</div>`:''}
    ${upcoming.length?upcoming.map((e,i)=>html`<div class="line"><div><b>${link('eventos/'+encodeURIComponent(e.id),eventLabel(e.nome))}</b><small>${date(e.inicio)} · ${eventServer(e.servidor)}</small></div>${i===0 ? html`<time datetime="${e.inicio}">${countdown(e.inicio)}</time>`:link('eventos/'+encodeURIComponent(e.id),'Detalhes')}</div>`):muted('A agenda publicada não tem outros horários futuros.')}`;
}
function clock(agenda,count,status) {
  const box=$('#upcoming');
  let last='';
  const tick=()=>{
    const time=$('time',box);
    const minute=Math.floor(Date.now()/60000);
    if(last!==minute || (time && Date.parse(time.dateTime)<=Date.now())) { show(box,eventBlock(agenda,count,status));last=minute; }
    else if(time) time.textContent=countdown(time.dateTime);
  };
  tick(); timer=setInterval(tick,1000);
}
const showPost=p => html`<article class="card"><div class="kicker">${p.Tipo} · ${date(p.Data)}</div><h3>${p.Titulo}</h3><div class="bodytext">${p.Texto}</div></article>`;
function stats(s) {
  const data=s?.dados;
  const stat=(val,desc)=>html`<div><strong>${val}</strong><small>${desc}</small></div>`;
  const badge=html`<span class="${s?.jogo?'ok':'bad'}"><i class="dot"></i>${!s?'Indisponível':s.jogo?'Online':'Offline'}</span>`;
  return html`<section class="stats" aria-label="Situação do servidor">
    ${stat(badge,'Servidor local')}${stat(s?.jogo?n(data?.sessoes):'—','Contas conectadas')}
    ${stat(n(data?.contas),'Contas criadas')}${stat(n(data?.personagens),'Personagens')}${stat(n(data?.guildas),'Guildas')}
  </section>${muted(html`Consulta de ${date(s?.utc)} · ${s?.sql?'Sessões registradas pelo jogo':'Banco indisponível'} · <button class="link" data-refresh>Atualizar</button>`)}`;
}
async function home(ctx) {
  const [s,baseAgenda,posts,rank,classes]=await Promise.all(['status','agenda','publicacoes','ranking/nivel','classes'].map(optional));
  const agenda=agendaDesafios(agendaCastelo(baseAgenda,s),s);
  ctx.mount=()=>clock(agenda,4,s);
  const head=(title,target,text)=>html`<div class="head"><h2>${title}</h2>${link(target,text)}</div>`;
  const banner=posts?.find(p=>p.Tipo==='Destaque');
  const news=posts?.filter(p=>!['Wiki','Destaque','Perguntas frequentes'].includes(p.Tipo)).slice(0,3);
  return html`<section class="hero">
    <div class="art" aria-hidden="true"><img src="/arte2.jpg" alt=""><img src="/arte3.jpg" alt=""></div>
    <div class="wrap"><div class="eyebrow">MU Online · Season 20.2-3</div><h1>MU <i>B9</i></h1>
    ${banner?html`<div class="headline"><h2>${banner.Titulo}</h2><p>${banner.Texto}</p></div>`:
      html`<p>Escolha sua classe, encontre um lugar para treinar e prepare-se para o próximo evento.</p>`}
    <div class="row"><a class="btn" href="/cadastro">Criar conta</a>${link('downloads','Baixar cliente','btn outline')}${link('painel','Meu painel')}</div></div>
    </section><div class="wrap">${stats(s)}
    <div class="grid home">
    <section class="card">${head('Próximos eventos','eventos','Ver agenda')}${muted('Horários previstos · Brasília')}${s?.castelo?html`<p>${link('eventos/castle-siege','Cerco ao Castelo')} · ${date(s.castelo.inicio)} · ${estadoCS(s)}</p>`:''}<div id="upcoming">${eventBlock(agenda,4,s)}</div></section>
    <section class="card">${head('Líderes por nível','ranking','Classificação')}${rank?.length ?
      rank.slice(0,5).map((r,i)=>html`<div class="line"><span class="value">${i+1}º</span><div><b>${r.nome}</b><small>${className(classes,r.classe)}</small></div><span>Nv. ${n(r.valor)}</span></div>`):
      rank?muted('Ainda não há personagens classificados.'):unavailable()}</section></div>
    ${nav({taxas:'Taxas configuradas',reset:'Regras de reset','atlas/6':'Mapa da Arena',calculadoras:'Calculadoras'})}
    ${head('Mural da comunidade','noticias','Ver notícias')}
    ${news?.length?grid(news.map(showPost),'three'):news?muted('Ainda não há comunicados publicados.'):unavailable()}
    ${grid([feature('atlas','Atlas e bestiário','Encontre monstros, itens, NPCs e locais de treino.'),feature('classes','Guia de classes','Compare atributos, evoluções e habilidades.'),feature('comandos','Comandos','Consulte a sintaxe, os requisitos e o custo em Zen.')],'three')}
    </div>`;
}

const submit = text => html`<button type="submit">${text}</button><div class="actionmsg" role="alert"></div>`;
function login(target) {
  return page('Acessar o portal',html`<section class="card login"><h2>${target==='suporte'?'Entrar no suporte':'Entrar na conta'}</h2>
    <form method="post" data-action="entrar" data-next="${target}">
    <label>Login do jogo<input name="usuario" required autocomplete="username" minlength="4" maxlength="10" pattern="[a-zA-Z0-9]{4,10}" placeholder="4 a 10 letras ou números"></label>
    <label>Senha<input name="senha" required autocomplete="current-password" minlength="6" maxlength="10" pattern="[a-zA-Z0-9]{6,10}" type="password" placeholder="6 a 10 letras ou números"></label>
    <details ${['admin','operacao'].includes(target)?html`open`:''}><summary>Acesso administrativo</summary>
    <label>Código de uso único<input type="password" name="codigo" pattern="[a-fA-F0-9]{32}" maxlength="32" autocomplete="off" ${['admin','operacao'].includes(target)?html`required`:''}></label>
    ${muted('O operador local pode gerar um código com Autorizar painel.cmd. A validade é de três minutos.')}</details>
    ${submit('Entrar')}</form><a href="/cadastro">Criar uma conta</a></section>`);
}
const playerNav = (user,selected)=>html`<div class="split">${nav({painel:'Minha conta',central:'Central Hard',vippix:'VIP por Pix',progresso:'Progresso',resetconta:'Meu reset',metasconta:'Objetivos de GP',medalhas:'Medalhas',extratozen:'Extrato de Zen',joiasconta:'Joias',planejar:'Atributos',carteira:'Baús e lojas',indicacoes:'Indicações',seguranca:'Segurança',suporte:'Meus chamados',...(user.admin?{admin:'Administração',operacao:'Operação'}:{})},selected)}
    <div class="row">${refresh}<button type="button" data-logout class="outline">Sair</button></div></div>`;
const attributes={forca:'Força',agilidade:'Agilidade',vitalidade:'Vitalidade',energia:'Energia',comando:'Comando'};
const attrTable = ob=>table(Object.values(attributes),[Object.keys(attributes).map(k=>n(ob[k]))],undefined,'pairs');
function progressHard(c,r) {
  if(!r || !Array.isArray(r.faixas)) return null;
  const valid=x=>Number.isSafeInteger(x)&&x>=0;
  // A API também pode devolver um bigint do SQL em texto.
  const zen=typeof c.zen==='string'&&/^\d+$/.test(c.zen)?Number(c.zen):c.zen;
  if(![c.nivel,c.master,c.resets,zen,r.nivel,r.pontos].every(valid) || !c.nivel || !r.pontos ||
      c.resets>=2147483647 || c.nivel+c.master>r.nivel || zen>4294967295) return null;
  const next=c.resets+1;
  const matches=r.faixas.filter(f=>valid(f?.de)&&f.de<=next&&(f.ate===null||(valid(f.ate)&&next<=f.ate)));
  if(matches.length!==1||!valid(matches[0].zen)||!matches[0].zen) return null;
  const cost=matches[0].zen, points=next*r.pontos;
  return {next,cost,missing:Math.max(0,cost-zen),level:c.nivel+c.master,
          levels:r.nivel-c.nivel-c.master,points:points<=2147483647?points:null};
}
function characterPlan(c,r,rates) {
  const q=progressHard(c,r);
  if(!q) return muted('Projeção Hard indisponível para esses dados.');
  const active=enabled(rates)?'O reset normal está configurado para o nível '+n(rates.resetNivel)+' com custo base de '+n(rates.resetZen)+' Zen.':'O reset gratuito está desligado. Esta projeção não altera o personagem.';
  return detail('Simular o reset '+n(q.next)+' no Hard',html`
    ${muted('Simulação com os dados salvos. '+active)}
    ${line('Nível total estimado',n(q.level)+' / '+n(r.nivel))}
    ${line('Níveis que faltam',n(q.levels))}
    ${line('Custo projetado',n(q.cost)+' Zen')}
    ${line('Falta na mochila',n(q.missing)+' Zen')}
    ${line('Pontos acumulados por resets',q.points===null?'Fora do limite':n(q.points))}
    ${muted('A estimativa soma os níveis normal e Master salvos e considera apenas o Zen da mochila.')}
    ${link('central/reset','Agendar na Central Hard','btn')} ${link('reset','Ver as faixas de custo')}`);
}
function character(c,classes,r,rates) {
  const family=classes?.find(x=>x.classeBD===Math.floor(Number(c.classe)/16)*16);
  const total=Number(c.nivel)+Number(c.master);
  return card(c.nome,html`<div class="kicker">${className(classes,c.classe)} · Código ${c.classe}</div>
    ${line('Nível normal / mestre',n(c.nivel)+' / '+n(c.master))}${line('Resets',n(c.resets))}${line('Pontos livres',n(c.pontos))}
    ${line('Zen',n(c.zen))}${line('Ruud',n(c.ruud))}${line('Guilda',c.guilda || 'Sem guilda')}${line('Registros Gremory',n(c.gremory))}${attrTable(c)}
    ${link('planejar/personagem-'+c.ficha,'Distribuir pontos','btn')}
    ${characterPlan(c,r,rates)}
    ${family&&total>=1&&total<=1700?link('missoes/'+family.codigo+'-'+total,'Missões para esta classe e nível'):''}`);
}
function horaVip(s) {
  const m=typeof s==='string'&&s.match(/^(\d{4})-(\d\d)-(\d\d)[ T](\d\d):(\d\d)/);
  return m?m[3]+'/'+m[2]+'/'+m[1]+' às '+m[4]+'h'+m[5]:'—';
}
function contaVip(user) {
  const v=user.vip;
  if(!v) return unavailable();
  const hist=user.historicoVip;
  return html`${v.aviso?note(html`Seu VIP vence em até três dias, em ${horaVip(v.validade)}. Após o vencimento, a conta volta à categoria gratuita.`):''}
    ${v.estado==='Vencido'?note('A validade terminou. A categoria efetiva é Free. A faixa gravada será regularizada na próxima consulta de validade pelo jogo.'):''}
    ${card('Meu plano',html`${line('Categoria vigente',v.nome?planLabel(v.nome):'AL'+v.al)}
    ${line('Situação',v.estado)}
    ${v.validade?line('Vencimento em Brasília',horaVip(v.validade)):''}
    ${v.al>0?line('Dias restantes, arredondados para cima',n(v.dias)):''}
    ${muted('Posição em '+horaVip(v.referencia)+' pelo relógio do SQL.')}
    ${link('vippix','Comprar ou renovar por Pix','btn')}
    ${nav({pedidospix:'Minhas compras',planos:'Comparar benefícios'})}
    ${detail('Histórico de concessões locais',hist==null?muted('Não foi possível conferir o histórico.'):hist.length?
      table(['Data','Operação','Plano','Dias','Validade'],hist.map(x=>[horaVip(x.quando),x.acao,x.plano,n(x.dias),horaVip(x.validade)])):
      muted('Nenhuma concessão local registrada para esta conta.'))}`)}
  `;
}
function panel(user,classes,settings,config) {
  const a=user.conta;
  const al=user.vip?.al??a.plano;
  const rates=settings?.game?.find(row=>row.al===Number(al));
  const notices=user.chamados.filter(t=>t.Estado==='Respondido');
  return page('Minha conta',html`${playerNav(user,'painel')}
    ${notices.length?note(html`Há ${n(notices.length)} chamado(s) com resposta. ${link('suporte','Consultar atendimento')}`):''}
    ${contaVip(user)}
    ${grid([card(user.login,html`${line('Faixa registrada','AL'+a.plano)}
      ${line('Sessão registrada',Number(a.sessao)===1?'Conectada':'Desconectada')}${line('Chamados recentes',link('suporte',n(user.chamados.length)))}`),
      card('Moedas e baú',html`${line('Zen no baú',n(a.zenBau))}${line('Goblin Points',n(a.gp))}${line('WCoin C',n(a.wcoinC))}${line('WCoin P',n(a.wcoinP))}`)])}
    ${rates?detail('Parâmetros da minha categoria no mundo normal',html`
      ${muted(scheduleStamp(settings)+' · AL'+al+' · Valores da configuração, sem conversão em porcentagens.')}
      ${table(['XP normal','XP de mestre','Queda de itens','Zen','Baús'],[[rates.xp,rates.master,rates.itemDrop,rates.zen,rates.armazens].map(n)],undefined,'pairs')}
      ${hasReset(rates)?line('Reset normal',enabled(rates)?'Nível '+n(rates.resetNivel)+' · '+n(rates.resetZen)+' Zen na base fixa':'Desativado ou a confirmar'):''}
      ${line('Treino desconectado',farmEnabled(rates)?n(rates.farmLimite)+' min · '+n(rates.farmZen)+' Zen':'Desativado ou a confirmar')}`):''}
    ${nav({taxas:'Taxas por categoria',reset:'Planejar resets',comandos:'Comandos',eventos:'Ver agenda',atlas:'Locais de treino'})}
    <h2>Personagens</h2>${user.personagens.length?grid(user.personagens.map(c=>character(c,classes,config?.reset,rates))):muted('Crie seu primeiro personagem no jogo.')}
    ${note('Dados salvos pelo jogo. Enquanto você joga, o saldo e os atributos podem mudar antes da próxima gravação. Para distribuir pontos pelo painel, desconecte a conta do jogo e aguarde dois minutos.')}
    ${detail('Quais dados ainda não aparecem aqui?',muted('O baú do jogo é separado do banco de Zen proposto. Banco de joias, extrato de compras, indicações e mercado ainda não estão integrados. Os registros do Gremory indicam entradas salvas e podem incluir recompensas já retiradas ou vencidas.'))}
    ${detail('Segurança da conta',html`<p>Use uma senha exclusiva. Nunca envie a senha ou o código de acesso por chamado. Encerre sua sessão ao sair. Em manutenção, você pode ${link('senha','alterar a senha')}. A recuperação por e-mail está indisponível.</p>`)}`);
}
const bodyField = (title,value='')=>html`<label>${title}<textarea name="texto" rows="4" maxlength="3500" minlength="3" required>${value}</textarea></label>`;
const titleField = (value='')=>html`<label>Título<input name="titulo" value="${value}" minlength="2" maxlength="100" required></label>`;
function ticket(t,operator=false) {
  const historico=t.Mensagens?.length?t.Mensagens:t.Resposta?[{Equipe:true,Data:t.Atualizado,Texto:t.Resposta}]:[];
  const acao=operator?'resposta':'comentar';
  return detail(html`${pill(t.Estado)} ${t.Titulo} · ${t.Tipo}`,html`
    ${muted(html`${operator?t.Dono+' · ':''}${date(t.Data)} · ${t.Id}`)}
    <p class="bodytext">${t.Texto}</p>
    ${historico.map(m=>html`<article class="thread ${m.Equipe?'team':''}">
      <b>${m.Equipe?'Equipe de suporte':operator?t.Dono:'Você'}</b> · <time>${date(m.Data)}</time>
      <p class="bodytext">${m.Texto}</p></article>`)}
    ${t.Estado==='Encerrado'?muted('Chamado encerrado. A conversa permanece disponível para consulta.'):
      html`<form method="post" data-action="${acao}" data-id="${t.Id}" data-version="${t.Mensagens?.length||0}">
        ${operator?html`<label>Estado<select name="estado">${options(['Respondido','Encerrado'],t.Estado)}</select></label>`:''}
        ${bodyField(operator?'Resposta visível ao jogador':'Adicionar mensagem','')}
        ${submit(operator?'Enviar resposta':'Enviar mensagem')}</form>`}`);
}
function support(user) {
  return page('Suporte',html`${playerNav(user,'suporte')}${grid([
    card('Abrir chamado',html`<form method="post" data-action="chamado">
      ${select('tipo','Categoria',['Suporte','Bug','Denúncia','Financeiro'])}${titleField()}${bodyField('Mensagem')}
      ${muted('Informe o personagem, mapa e horário, se necessário. Não envie senhas, códigos ou dados bancários.')}
      ${submit('Enviar chamado')}</form>`),
    card('Meus últimos chamados',user.chamados.length?user.chamados.map(t=>ticket(t)):muted('Nenhum chamado enviado.'))
  ])}`);
}
function postEditor(p={Id:'novo',Visivel:false}) {
  return html`<form method="post" data-action="publicar" data-id="${p.Id}">
    <div class="fields"><label>Categoria<select name="tipo">${options(['Notícia','Atualização','Manutenção','Comunicado','Perguntas frequentes','Destaque','Wiki'],p.Tipo)}</select></label>
    <label>Visibilidade<select name="visivel">${options([['nao','Rascunho'],['sim','Publicar']],p.Visivel?'sim':'nao')}</select></label></div>
    ${muted('O destaque público mais recente aparece na capa. Use até 70 caracteres no título e 215 no texto.')} ${titleField(p.Titulo)}${bodyField('Texto simples',p.Texto)}${submit('Salvar conteúdo')}</form>`;
}
// A API agrupa até 35 datas pelo fuso de Brasília. O histórico contém inteiros em texto.
function amount(raw) {
  if(typeof raw==='number' && (!Number.isSafeInteger(raw)||raw<0))return null;
  if(typeof raw!=='number' && (typeof raw!=='string'||!/^\d{1,19}$/.test(raw)))return null;
  return BigInt(raw);
}
const zenDelta = (total,ref) => {
  if(total==null||ref==null)return null;
  const value=total-ref;
  return (value>0n?'+':'')+n(value)+' Zen';
};
function zenBalance(row) {
  const parts=[row?.personagens,row?.baus,row?.extras].map(amount);
  return parts.every(v=>v!==null)?parts.reduce((sum,v)=>sum+v,0n):null;
}
function zenOverview(d) {
  const now=Date.now(), current=zenBalance(d.economia), days=new Map();
  const midday=ms=>Date.parse(day(ms)+'T12:00:00Z');
  const minDay=day(midday(now)-34*86400000);
  for(const r of Array.isArray(d.saldos)?d.saldos:[]) {
    if(typeof r?.utc!=='string'||!/(?:Z|\+00:00)$/.test(r.utc))continue;
    const ms=Date.parse(r?.utc),total=amount(r?.total);
    if(!Number.isFinite(ms)||ms>now||total===null||total!==zenBalance(r)||amount(r.contas)===null)continue;
    const key=day(ms);
    if(key>=minDay&&(!days.has(key)||days.get(key).ms<ms))days.set(key,{r,total,ms});
  }
  const history=[...days.values()].sort((a,b)=>b.ms-a.ms).map(sample=>({
    ...sample,delta:zenDelta(sample.total,days.get(day(midday(sample.ms)-86400000))?.total)
  }));
  const variation=span=>{
    const ref=days.get(day(midday(now)-span*86400000));
    if(current===null||!ref)return null;
    return {span,at:ref.r.utc,delta:zenDelta(current,ref.total)};
  };
  return {current,history,changes:[7,30].map(variation).filter(Boolean)};
}
function zenReport(data,expanded=false) {
  const {current,history,changes}=data;
  const message=current===null?'O saldo atual está incompleto. As comparações com o total atual estão suspensas.':
    history.length===0?'Ainda não há amostras diárias válidas. Abra Monitorar MU.cmd no servidor para iniciar a coleta.':
    changes.length<2?'Cada comparação requer uma amostra da data exata de 7 ou 30 dias atrás.':'';
  return html`<div class="kicker">Saldo total atual</div>
    <div class="result">${current===null?'Indisponível':n(current)+' Zen'}</div>
    ${changes.map(c=>line('Variação líquida em '+c.span+' dias',c.delta))}
    ${message?muted(message):''}
    ${expanded?html`${changes.map(c=>muted('Referência de '+c.span+' dias · '+date(c.at)))}
        ${muted('A variação líquida compara o total salvo agora à última amostra disponível no dia de referência em Brasília. A diferença não permite identificar emissão, consumo ou transferências.') }`:
      link('admin/economia','Conferir saldos diários') }`;
}
function zenDetails(data) {
  const {history}=data;
  return html`<div class="split"><h2>Economia em Zen</h2>${refresh}</div>
    ${card('Personagens e baús',zenReport(data,true))}
    ${history.length?html`<h2 class="stacked">Últimos saldos diários</h2>
      ${muted('Última leitura de cada dia nos últimos 35 dias, no horário de Brasília. O traço indica que faltou a leitura do dia anterior. A leitura de hoje ainda pode mudar.')}
      ${table(['Data e hora','Total em Zen','Variação diária','Personagens','Baús','Baús extras','Contas'],
        history.map(({r,total,delta})=>[date(r.utc),n(total),delta??'—',n(r.personagens),n(r.baus),n(r.extras),n(r.contas)]),undefined,'pairs zen-table')}`:''}`;
}
function admin(ctx,user,d,s,settings) {
  const tab=ctx.arg || 'resumo';
  const tabs={'admin/resumo':'Visão geral','admin/vip':'Contas VIP','admin/pix':'Pedidos Pix','admin/economia':'Economia','admin/conteudo':'Conteúdo','admin/chamados':'Atendimento','admin/auditoria':'Histórico'};
  const total=d.economia??{}, zen=zenOverview(d);
  let body;
  if(tab==='vip') {
    const faixas=d.faixasVip||[], resumo=d.vigencias||[];
    const divergente=resumo.some(t=>t.al<0||t.al>3)||faixas.length!==4;
    body=html`<h2>Validade por conta</h2>
    ${divergente?note('Uma faixa não pôde ser identificada. Confira o perfil e os arquivos dos dois mundos.'):''}
    ${table(['Faixa','Plano','Contas','Vencem em até 3 dias','XP normal','XP Master','Baús','Farm por sessão'],[0,1,2,3].map(i=>{
      const t=resumo.find(l=>l.al===i), r=settings?.game?.find(l=>l.al===i);
      return ['AL'+i,faixas[i]||'A conferir',n(t?.contas??0),i?n(t?.avisos??0):'—',n(r?.xp),n(r?.master),n(r?.armazens),r?n(r.farmLimite/60)+' h':'—'];
    }))}
    ${muted('O SQL informa a categoria vigente. Contas com prazo encerrado entram em Free. Registros vencidos ainda com uma faixa paga no banco: '+n(resumo.reduce((a,r)=>a+r.expirados,0))+'.')}
    ${note('Abra Gerenciar VIP.cmd no servidor para conceder dias. Só a conta escolhida precisa sair do jogo e encerrar loja e ataque offline. Consulte Pedidos Pix antes de atender uma dúvida de pagamento.')}
    ${nav({planos:'Comparar planos',taxas:'Ver ambos os mundos'})}`;
  } else if(tab==='pix') {
    body=listaPix(ctx,d.pix,true);
  } else if(tab==='economia') {
    body=zenDetails(zen);
  } else if(tab==='conteudo') {
    body=html`${card('Nova publicação',postEditor())}
    <section class="card stacked"><h2>Editar publicações</h2>${d.posts.length ? d.posts.slice().reverse().map(p=>
      detail(html`${pill(p.Visivel?'Publicada':'Rascunho')} ${p.Titulo} · ${p.Tipo}`,postEditor(p))):muted('Nenhuma publicação.')}</section>`;
  } else if(tab==='chamados') {
    body=html`${muted('Até 150 conversas por atividade recente. As respostas ficam registradas no histórico do chamado.')}
    ${listControls('Buscar por jogador, título ou texto',[select('estado','Estado',[['','Todos'],'Aberto','Respondido','Encerrado'])])}`;
    ctx.mount=()=>paginate(q=>d.tickets.filter(t=>(!$('#estado').value||t.Estado===$('#estado').value) &&
      norm([t.Dono,t.Tipo,t.Titulo,t.Texto,t.Id,t.Resposta,...(t.Mensagens||[]).map(m=>m.Texto)].join(' ')).includes(q)),rows=>rows.map(t=>ticket(t,true)));
  } else if(tab==='auditoria') {
    body=html`${muted('Até 100 alterações recentes de publicações e respostas.')}
      ${d.historico.length ? d.historico.map(h=>detail(html`${date(h.Quando)} · ${h.Operador} · ${h.Acao}`,
        html`${muted(h.Id)}<b>Antes</b><p class="bodytext">${h.Antes||'Sem registro anterior'}</p><b>Depois</b><p class="bodytext">${h.Depois}</p>`)):muted('Nenhuma alteração registrada.')}`;
  } else {
    body=html`${stats(s)}${grid([
      card('Processos locais',d.servicos.map(p=>line(p.nome,html`<span class="${p.ativo?'ok':'bad'}">${p.ativo?'Em execução':'Não detectado'}</span>`))),
      card('Saldos de Zen',html`${zenReport(zen)}${line('Personagens',n(amount(total.personagens)))}${line('Baús',n(amount(total.baus)))}
        ${line('Baús extras',n(amount(total.extras)))}${line('Registros Gremory',n(total.registrosGremory))}
        ${muted('A variação líquida usa os três saldos salvos. A causa da diferença não é registrada aqui.')}`),
      card('Armazenamento',html`${line('Espaço livre',n(d.livreGB)+' GiB')}<h3 class="stacked">Backups com confirmação</h3>
        ${d.backups.length?d.backups.map(b=>muted(b)):muted('Nenhum marcador encontrado.')}`),
      card('Revisão de comandos restritos',settings?html`${table(['Mundo','Gerar Zen','Evoluir por comando'],worlds.map(([key,name])=>{
        const row=settings[key]?.[0];
        return [name,switchLabel(row?.gerarZen),switchLabel(row?.evolucaoPorComando)];
      }))}${muted(scheduleStamp(settings))}${muted('Os controles globais não comprovam permissão dos jogadores. Confira as permissões por conta e por função no servidor.')}`:unavailable()),
      card('Configuração em consulta',html`${nav({...guides,eventos:'Agenda',atlas:'Mapas e drops',ranking:'Ranking',planos:'VIP',downloads:'Arquivos'})}
        ${muted('Esta sessão permite editar o mural, a Wiki e as respostas do suporte. As configurações do jogo ficam em leitura.')}`)
    ])}`;
  }
  return page('Administração',html`${playerNav(user,'admin')}${nav(tabs,'admin/'+tab)}${body}`,'Sessão temporária de '+user.login+' · até 15 minutos');
}
async function privatePage(ctx) {
  let user;
  try { user=await get('painel'); }
  catch(e) {
    if(e.status!==401) throw e;
    ctx.session='Entrar'; return login(ctx.route);
  }
  ctx.session='Meu painel';
  if(ctx.route==='central') return centralB9(ctx,user);
  if(ctx.route==='suporte') return support(user);
  if(ctx.route==='vippix')return lojaVip(ctx,user);
  if(ctx.route==='pedidospix')return page('Histórico de pedidos',html`${playerNav(user,'vippix')}${listaPix(ctx,await get('pedidospix'),false)}`);
  if(ctx.route==='senha') return senhaConta(ctx,user);
  if(ctx.route==='resetconta') return resetConta(ctx,user);
  if(ctx.route==='metasconta') return metasConta(ctx,user);
  if(ctx.route==='medalhas') return medalhasConta(ctx,user);
  if(ctx.route==='extratozen') return extratoZen(ctx,user);
  if(ctx.route==='joiasconta') return joiasConta(ctx,user);
  if(ctx.route==='carteira') return carteiraConta(ctx,user);
  if(ctx.route==='indicacoes') return indicacoes(ctx,user);
  if(ctx.route==='progresso') return progressoConta(ctx,user);
  if(ctx.route==='seguranca') return segurancaConta(ctx,user);
  if(ctx.route==='planejar') return planejar(ctx,user);
  if(ctx.route==='admin'||ctx.route==='operacao') {
    if(!user.admin) return page('Acesso restrito',html`${playerNav(user,'painel')}${note('Saia da conta e entre novamente com sua autorização temporária.')}`);
    if(ctx.route==='operacao') return operacaoHard(ctx,user);
    const [data,status,settings]=await Promise.all([get('admin'),optional('status'),optional('taxas')]);
    if(ctx.arg==='pix')data.pix=await get('gestaopix');
    return admin(ctx,user,data,status,settings);
  }
  const [classes,settings,config]=await Promise.all([optional('classes'),optional('taxas'),optional('regras')]);
  return panel(user,classes,settings,config);
}
main.addEventListener('submit',async e=>{
  e.preventDefault();
  const form=e.target, action=form.dataset.action;
  if(!action) return;
  const msg=$('.actionmsg',form), send=$('button[type="submit"]',form);
  if(send.disabled) return;
  const fields=new FormData(form), value=k=>label(fields.get(k)), id=form.dataset.id;
  const args={
    gerarcodigo:['gerar','confirmo'],vincular:['vincular',value('convite').toUpperCase()],
    entrar:[value('usuario'),value('senha'),value('codigo')],
    chamado:[value('tipo'),value('titulo'),value('texto')],
    resposta:[id,value('estado'),value('texto'),form.dataset.version],
    comentar:[id,'mensagem',value('texto'),form.dataset.version],
    publicar:[id,value('titulo'),value('texto'),value('tipo'),value('visivel')]
  }[action];
  if(!args) return;
  if(action==='vincular' && !confirm('Vincular permanentemente esta conta ao convite '+args[1]+'?')) return;
  if(action==='resposta' && args[1]==='Encerrado' && !confirm('Enviar esta resposta e encerrar a conversa?')) return;
  if(action==='publicar' && value('visivel')==='sim' && !confirm('Publicar este conteúdo no portal local?')) return;
  const current=generation;
  send.disabled=true;msg.textContent='';
  try {
    await post(['gerarcodigo','vincular'].includes(action)?'convite':action,args);
    if(action==='entrar') $('#session').textContent='Meu painel';
    toast(({gerarcodigo:'Seu código está disponível.',vincular:'Convite aceito.',entrar:'Sessão iniciada.',chamado:'Chamado enviado.',comentar:'Mensagem enviada.',resposta:'Resposta salva.',publicar:'Conteúdo salvo.'})[action]);
    if(current!==generation) return;
    if(action==='entrar' && args[2] && !['#admin','#operacao'].includes(location.hash)) location.hash='admin';
    else await navigate();
  } catch(err){ msg.textContent=err.message; }
  finally { send.disabled=false;form.querySelectorAll('input[type="password"]').forEach(input=>input.value=''); }
});

const rankNames={nivel:'Nível',resets:'Resets',xp:'Experiência',pve:'Caça PvE',xpcaca:'XP de caça',pk:'PK',gens:'Gens',duelo:'Duelos PvP',castelo:'Cerco ao Castelo',
  blood:eventLabel('Blood Castle'),devil:eventLabel('Devil Square'),chaos:eventLabel('Chaos Castle'),illusion:eventLabel('Illusion Temple'),
  labirinto:'Labirinto',bombas:'Bomb Hunt',desafios:'Desafios',guild:'Guildas'};
const rankPeriods={geral:'Geral',dia:'Hoje',semana:'Semana atual',mes:'Mês atual'};
const rankByDate={desafios:'Medalhas',pve:'Monstros abatidos',xpcaca:'XP de caça',labirinto:'Maior dimensão concluída',bombas:'Melhor pontuação'};
function rankPath(key,period,family) {
  if(!Object.hasOwn(rankByDate,key)) period='geral';
  if(key==='guild') family='todas';
  return 'ranking/'+key+(period==='geral'&&family==='todas'?'':'/'+period+(family==='todas'?'':'/'+family));
}
async function ranking(ctx) {
  const [key,period='geral',family='todas',extra]=(ctx.arg||'nivel').split('/');
  const guild=key==='guild', dated=Object.hasOwn(rankByDate,key);
  if(extra!==undefined||!Object.hasOwn(rankNames,key)||!Object.hasOwn(rankPeriods,period)||
     (!dated&&period!=='geral')||(guild&&family!=='todas')||(family!=='todas'&&!/^[A-Z]{2}$/.test(family)))
    return page('Ranking indisponível',link('ranking','Ver a classificação geral'));
  const [rows,classes]=await Promise.all([get(rankPath(key,period,family)),optional('classes')]);
  const families=(classes||[]).map(c=>[c.codigo,classLabel(c.nome)+' ('+c.codigo+')']);
  if(family!=='todas'&&!families.some(([code])=>code===family)) families.push([family,family]);
  const data=rows.map((r,i)=>({...r,pos:i+1,base:guild?'':className(classes,r.classe)}));
  ctx.mount=()=>{
    const familyInput=$('#classe'), periodInput=$('#rankPeriod');
    function change(){location.hash=rankPath(key,periodInput?.value||'geral',familyInput?.value||'todas');}
    if(familyInput) familyInput.onchange=change;
    if(periodInput) periodInput.onchange=change;
    paginate(q=>data.filter(r=>norm(r.nome).includes(q)),
      entries=>table(['Posição',guild?'Guilda':'Personagem',guild?'Membros':'Classe base',guild?'Pontuação':dated?rankByDate[key]:rankNames[key]],
        entries.map(r=>[r.pos+'º',r.nome,guild?n(r.membros):r.base,n(r.valor)]),undefined,'pairs'),25);
  };
  const choices=Object.fromEntries(Object.entries(rankNames).map(([k,v])=>[rankPath(k,period,family),v]));
  return page('Rankings',html`${nav(choices,rankPath(key,period,family))}
    <div class="head"><h2>${rankNames[key]} · ${rankPeriods[period]}</h2>${refresh}</div>
    ${key==='desafios'?muted('O primeiro acerto de cada rodada vale uma medalha. Contamos as rodadas válidas do mundo normal, em horário de Brasília. A atualização pode levar 20 segundos.'):''}
    ${key==='nivel'?muted('O nível soma a progressão normal e de mestre.'):''}
    ${key==='pve'||key==='xpcaca'?muted('Apenas registros de caça que o personagem marcou como públicos entram na soma. Mapas sem registro e dias apagados ficam de fora.'):''}
    ${dated?muted('Os períodos usam o calendário do servidor. A semana começa na segunda-feira. O geral reúne os registros disponíveis.'):''}
    ${!guild?muted('A seleção de classe considera todas as suas evoluções e recalcula as posições antes do limite de 100.'):''}
    ${listControls('Nome',[
      !guild&&families.length?select('classe','Classe base',[['todas','Todas as classes'],...families],family):'',
      dated?select('rankPeriod','Período',Object.entries(rankPeriods),period):''
    ],'Buscar no top 100')}`,
    'A busca por nome preserva a posição na classificação selecionada.');
}
async function events(ctx) {
  const [baseAgenda,status]=await Promise.all([get('agenda'),optional('status')]);
  const a=agendaDesafios(agendaCastelo(baseAgenda,status),status);
  const today=day(Date.now());
  const start=today<a.de?a.de:today>a.ate?a.ate:today;
  const meta=new Map(a.eventos.map(e=>[e.id,e]));
  const rows=a.ocorrencias.map(e=>({...e,dia:day(e.inicio),key:norm(e.nome+' '+eventLabel(e.nome))}));
  const selected=meta.get(ctx.arg);
  const instructions=e=>html`<p>${e.requisitos.replace('Cadastro da guild.', 'Cadastro da guilda.').replace('1 participante(s)','1 participante').replace('A variante Renewal tem arquivo próprio.','A variante renovada usa configuração própria.')}</p>
    <small>${eventServer(e.servidor)} · ${e.duracaoMin? n(e.duracaoMin)+' min':'Duração não informada'}</small>`;
  ctx.mount=()=>{
    clock(a,3,status);
    paginate(q=>{
      const base=$('#data').value || start;
      const stop=new Date(base+'T12:00:00Z');stop.setUTCDate(stop.getUTCDate()+7);
      const period=$('#periodo').value, type=$('#evento').value;
      return rows.filter(e=>(!type || e.id===type) && e.key.includes(q) &&
        (period==='dia'?e.dia===base:period==='semana'?e.dia>=base && e.dia<day(stop):
          period==='mes'?e.dia.slice(0,7)===base.slice(0,7):period==='ano'?e.dia.slice(0,4)===base.slice(0,4):
          period==='agora'?e.fim && Date.parse(e.inicio)<=Date.now() && Date.parse(e.fim)>Date.now():Date.parse(e.inicio)>=Date.now()));
    },list=>table(['Início previsto','Evento','Mundo','Fim previsto'],list.map(e=>[date(e.inicio),link('eventos/'+encodeURIComponent(e.id),eventLabel(e.nome)),eventServer(e.servidor),date(e.fim)])),20);
  };
  return page('Agenda de eventos',html`
    ${nav({eventos:'Agenda do jogo',medalhas:'Minhas medalhas',campanhas:'Calendário e passe',atividades:'Atividades especiais'},'eventos')}
    ${selected?card(eventLabel(selected.nome),html`${muted(selected.nome)}${instructions(selected)}<p>${link('eventos','Ver agenda completa')}</p>`,'highlight'):''}
    <div class="split"><small>${status?.jogo===true?'Mundo normal detectado':status?.jogo===false?'Mundo normal indisponível':'Estado do mundo indisponível'} · ${estadoCS(status)} · ${date(status?.utc)}</small>${refresh}</div>
    ${status?.desafios?detail('Desafios do mundo normal · Como jogar',guiaDesafio(status)):''}
    ${status?.castelo?card('Cerco ao Castelo',html`<b>${date(status.castelo.inicio)} até ${date(status.castelo.fim)}</b>
      ${muted('Horário de Brasília · ciclo salvo no servidor. Confira a abertura no jogo.')}`):muted('O ciclo do castelo está sem horário confirmado.')}
    ${grid([card('Próximos horários',html`<div id="upcoming">${eventBlock(a,3,status)}</div>`),
    card('Participação',html`<div class="eventGuide" tabindex="0" aria-label="Requisitos por evento">${a.eventos.map(e=>detail(eventLabel(e.nome),html`${e.nome!==eventLabel(e.nome)?muted(e.nome):''}${instructions(e)}`))}</div>`)])}
    <h2>Calendário</h2>${muted('Período publicado de '+a.de+' a '+a.ate+' · Atualizado em '+date(a.atualizadoEm))}
    ${listControls('Buscar evento',[select('evento','Evento',[['','Todos'],...Array.from(meta.values(),e=>[e.id,eventLabel(e.nome)])],ctx.arg),
      select('periodo','Período',[['futuro','Próximos'],['agora','Janela prevista agora'],['dia','Dia'],['semana','Sete dias'],['mes','Mês'],['ano','Ano']]),
      html`<label>Data de referência<input type="date" id="data" min="${a.de}" max="${a.ate}" value="${start}"></label>`])}`,
      'Horários de Brasília. Confira a abertura no jogo. A programação descreve horários previstos e requisitos de participação.');
}
async function downloads() {
  const [packs,s]=await Promise.all([get('downloads'),get('status')]);
  return page('Downloads',html`${note('Pacotes para teste local da Season 20.2-3. A conexão externa não foi validada. Preserve uma cópia do seu cliente antes de aplicar um patch.')}
    ${packs.length ? grid(packs.map(p=>card(p.id==='cliente'?'Cliente completo':'Patch em português',html`<p>${p.nome}</p>
      <p>${n(p.bytes)} bytes</p>${s.teste?muted('Download bloqueado em homologação.'):
      html`<a href="/baixar/${encodeURIComponent(p.id)}" class="btn" download>Baixar ZIP</a>`}
      ${detail('Verificar SHA-256',html`<p>Use o PowerShell na pasta do download e compare a saída com o valor publicado.</p>
      <code>Get-FileHash -Algorithm SHA256 -LiteralPath '.\\${p.nome}'</code><p class="stacked"><code>${p.hash}</code></p>`)}`))):muted('Nenhum pacote com hash disponível.')}
    <h2>Como instalar</h2>
    <p>Extraia o ZIP em uma pasta própria do Windows. Leia as instruções do pacote e abra o inicializador da mesma versão. Se já joga neste computador, use o atalho local <b>Jogar MU.cmd</b>.</p>
    ${detail('Qual inicializador devo usar?',html`<p>No cliente local use <b>1 - StartGame.exe</b> depois de iniciar o servidor. O atalho Jogar MU.cmd já cuida dessa sequência neste computador. Preserve o arquivo mu.devs do pacote correto.</p>`)}
    ${detail('Qual espaço preciso reservar?',html`<p>Reserve espaço para o ZIP e para a pasta extraída. Confira os tamanhos dos pacotes acima. Os requisitos mínimos de hardware ainda não foram medidos nesta versão.</p>`)}
    <p>Se o jogo fechar na seleção de servidor, verifique o status na página inicial e a versão do cliente. Registre o erro no suporte sem enviar credenciais.</p>
    ${nav({noticias:'Atualizações',suporte:'Suporte'})}`);
}
async function publications(ctx) {
  const wiki=ctx.route==='guia';
  const all=await get('publicacoes');
  const posts=all.filter(p=>(p.Tipo==='Wiki'||p.Tipo==='Perguntas frequentes')===wiki);
  const topics=[
    ['Primeiros passos','Crie a conta em Cadastro. Abra o cliente da mesma Season, selecione o servidor local e crie seu personagem.', 'downloads'],
    ['Missões do jogo','Filtre pela sua classe e nível e veja a missão anterior e as recompensas previstas.','missoes'],
    ['Classes e evoluções','Atributos, habilidades, equipamentos, árvores de mestre e aprimoramento e missões de evolução.','classes'],
    ['Treino e itens','Procure pelo mapa, NPC, monstro ou nome do item no atlas e no bestiário.','atlas'],
    ['Mercado','Consulte preços divulgados pelos jogadores ou anuncie um item da sua loja pessoal.','mercado'],
    ['Itens e lojas','Consulte os requisitos do equipamento, a localização dos vendedores e os preços em Ruud.','itens'],
    ['Comandos de jogo','Veja o custo, a sintaxe e as restrições antes de usar um comando.','comandos'],
    ['Reset','Veja o comando nativo e simule as faixas progressivas propostas.','reset'],
    ['Combinações','Encontre receitas, ingredientes e custos divulgados da Chaos Machine.','chaos'],
    ['Eventos','Horário de Brasília e requisitos de participação.','eventos'],
    ['Calendário e passe','Veja as campanhas por mês e acompanhe o passe do jogo.','campanhas'],
    ['Atividades especiais','Compare as regras, os custos e os critérios de vitória dos eventos.','atividades'],
    ['Economia e VIP','Veja os parâmetros de Zen, XP, drop, baús e Goblin Points registrados nos arquivos.','taxas'],
    ['Guildas, Gens e PvP','Compare pontuações de guildas, contribuições, duelos e Castle Siege.','ranking'],
    ['Ruud e saldos','Entre no painel para consultar moedas, pontos e os personagens da conta.','painel'],
    ['Como escolher uma área de treino','Consulte o mapa da Arena, a chegada, o nível dos monstros e o número de grupos. Busque por nome ou ID.','atlas/6'],
    ['Armas, conjuntos e asas','Compare exemplos de equipamentos e habilidades na ficha de cada classe. Procure pelo nome original ou em português.','classes'],
    ['Joias e materiais','Busque um item no bestiário para localizar os monstros associados. A lista mostra possibilidades de queda.','monstros'],
    ['Batalhas e invasões','Confira os horários previstos de chefes, invasões e eventos de guilda. Verifique a abertura dentro do jogo.','eventos'],
    ['Pontos e evolução','Simule a distribuição de atributos e veja quanto sobra para planejar sua próxima evolução.','calculadoras'],
    ['Perguntas frequentes','Como acompanhar a conta e relatar um problema de conexão.','regras']
  ].map(([Titulo,Texto,to])=>({Titulo,Texto,to,Tipo:'Guia'}));
  const rows=wiki?[...posts,...topics]:posts;
  ctx.mount=()=>paginate(q=>rows.filter(p=>norm([p.Titulo,p.Texto,p.Tipo].join(' ')).includes(q) &&
    (wiki || !$('#tipo').value || p.Tipo===$('#tipo').value)),items=>grid(items.map(p=>p.to?feature(p.to,p.Titulo,p.Texto):showPost)));
  return page(wiki?'Wiki do jogador':'Notícias e atualizações',html`${wiki?guideNav('guia'):''}
    ${listControls(wiki?'Pesquisar na Wiki':'Pesquisar notícias',wiki?[]:[select('tipo','Categoria',[['','Todas'],'Notícia','Atualização','Manutenção','Comunicado','Destaque'])])}`);
}
async function classesPage(ctx) {
  const all=await get('classes');
  const c=all.find(x=>String(x.id)===ctx.arg);
  const named=(title,source)=>html`<div class="stacked"><h3>${title}</h3><small>${source}</small></div>`;
  if(!c) {
    ctx.mount=()=>paginate(q=>all.filter(x=>norm([x.nome,classLabel(x.nome),x.codigo,x.guia,
      ...x.evolucoes.flatMap(e=>[e.nome,classLabel(e.nome)]),...x.habilidades.flatMap(h=>[h,translated(skillLabels,h)]),
      ...x.itens.flatMap(i=>[i,translated(itemLabels,i)])].join(' ')).includes(q)),rows=>grid(rows.map(x=>
        link('classes/'+x.id,html`<div class="kicker">${x.codigo}</div>${named(classLabel(x.nome),x.nome)}<p class="stacked">${x.guia}</p>`,'card feature')),'three'),18);
    return page('Classes',html`${guideNav('classes')}${listControls('Procure uma classe, evolução, habilidade ou equipamento',[],'Nome em português, nome original ou sigla')}`,
      'Os nomes em português ajudam na consulta. Use o nome original para localizar a classe no cliente.');
  }
  const collection=(entries,labels)=>table(['Em português','Nome original'],entries.map(v=>[translated(labels,v),v]),undefined,'wrapCells');
  return page(classLabel(c.nome),html`${guideNav('classes')}${muted(c.status)}
    ${grid([card('Atributos iniciais',html`${attrTable(c)}${line('Vida',n(c.vida))}${line('Mana',n(c.mana))}${line('Pontos por nível até 400',n(c.pontosNivel))}${line('Atributos por nível de 401 a 1.700',n(c.pontosNivel))}`),
      card('Evoluções',table(['Classe','Nível final','Missões e níveis'],c.evolucoes.map(e=>[
        html`${classLabel(e.nome)}<br><small>${e.nome}</small>`,n(e.nivel),e.etapas?.map(t=>'#'+t.id+' (Nv. '+n(t.nivel)+')').join(' → ')||String(e.quest)]),undefined,'wrapCells'))])}
    ${grid([card('Habilidades',html`${muted('Exemplos entre '+n(c.qtdHabilidades)+' registros')}${collection(c.habilidades,skillLabels)}
      ${line('Árvore de mestre',n(c.arvoreMaster))}${line('Árvore de aprimoramento',n(c.arvoreEnhanced))}`),
      card('Equipamentos',html`${muted('Exemplos entre '+n(c.qtdEquipamentos)+' registros')}${collection(c.itens,itemLabels)}${link('itens','Abrir catálogo de equipamentos')}`)])}
    ${grid([feature('atlas','Treino contra monstros','Compare o nível e a defesa dos monstros antes de escolher o mapa.'),
      feature('ranking/duelo','Combate entre jogadores','Confira a classificação de duelos por classe base.')])}
    ${link('calculadoras','Simular distribuição de pontos','btn outline')}`,c.nome+' · '+c.codigo+' · '+c.guia);
}
const resetKeys=['resetNivel','resetPontos','resetZen','resetHabilitado','resetLigado'];
const hasReset=row=>!!row && resetKeys.every(k=>Number.isInteger(row[k]));
const switchLabel=value=>value===1?'Ligado':value===0?'Desligado':'A confirmar';
const enabled=row=>hasReset(row) && row.resetLigado===1 && row.resetHabilitado===1;
const farmEnabled=row=>row?.farmLigado===1 && row.farmHabilitado===1;
const friendly=text=>String(text??'').replaceAll('Dark Lord','Lorde Sombrio (Dark Lord)').replaceAll('offline','com o jogo fechado').replaceAll('(Free)','(conta gratuita)').replaceAll(' Free',' gratuita');
function commandActive(c,t) {
  if(c.comando==='/reset')return !!t?.game?.some(enabled);
  if(c.comando==='/offattack')return !!t?.game?.some(farmEnabled);
  return c.ativo;
}
function pointCopyB9(cmd){
  return html`<div data-atributo="${cmd}">
    <label>Pontos para distribuir <input aria-label="Pontos para ${cmd}" type="number" inputmode="numeric" min="1" max="65000" step="1" value="1" required></label>
    <p data-custo>1 ponto · 10.010 Zen</p>
    <div class="split"><code>${cmd} 1</code><button class="outline" type="button" data-copy="${cmd} 1">Copiar comando</button></div>
    <small>Cole no chat normal do jogo e pressione Enter. A distribuição é imediata.</small></div>`;
}
main.addEventListener('input',event=>{
  const box=event.target.closest('[data-atributo]');
  if(!box)return;
  const value=event.target.value,qty=Number(value),ok=/^[1-9][0-9]{0,4}$/.test(value)&&qty<=65000;
  const text=ok?box.dataset.atributo+' '+value:'';
  box.querySelector('[data-custo]').textContent=ok?qty.toLocaleString('pt-BR')+(qty===1?' ponto':' pontos')+' · '+(10000+10*qty).toLocaleString('pt-BR')+' Zen':'Use um número inteiro de 1 a 65.000.';
  box.querySelector('code').textContent=text;
  const button=box.querySelector('button');
  button.disabled=!ok;
  button.dataset.copy=text;
});
function commandBlock(c,settings) {
  const reset=c.comando.toLowerCase()==='/reset',farm=c.comando==='/offattack';
  const rows=(settings?.game||[]).filter(r=>r.al!==1);
  const valid=rows.length>0 && rows.every(hasReset);
  const canCopy=commandActive(c,settings);
  const ready=reset?valid:rows.length>0 && rows.every(r=>Number.isInteger(r.farmLigado)&&Number.isInteger(r.farmHabilitado));
  const state=reset||farm?(ready?(canCopy?'Configurado para pelo menos uma faixa no mundo normal. Confirme no jogo.':'Desligado no mundo normal.'):'Disponibilidade a confirmar.'):c.status;
  return html`<article class="card"><div class="split"><h3>${commandLabel(c.comando)}</h3>${pill(c.categoria)}</div>
    <p>${friendly(c.descricao)}</p><p><code>${c.sintaxe}</code></p>
    ${['/resetinfo','/autoreset','/reset'].includes(c.comando.toLowerCase())?link('central/reset','Agendar ou pausar o reset'):''}
    ${farm && ready?table(['Conta','Treino','Minutos','Zen'],rows.map(r=>['AL'+r.al,farmEnabled(r)?'Ligado':'Desligado',n(r.farmLimite),n(r.farmZen)]),undefined,'compact'):''}
    ${reset?link('reset','Conferir custo, pontos e nível por conta'):farm?link('taxas','Conferir ativação, custo e limite de treino por conta'):html`${line('Custo',friendly(c.custo))}${line('Disponibilidade',c.vip)}
      <p class="stacked">${friendly(c.requisitos)}</p>${muted(friendly(c.restricoes))}`}
    ${line('Intervalo',c.cooldown||'A confirmar')}${muted(state)}
    ${canCopy && /^\/(?:add(?:str|agi|vit|ene|cmd)|[favec])$/.test(c.comando)?pointCopyB9(c.comando):canCopy && c.exemplo ?html`<div class="split"><code>${c.exemplo}</code><button class="outline" data-copy="${c.exemplo}">Copiar exemplo</button></div>`:''}</article>`;
}
async function quests(ctx) {
  const [rows,classes]=await Promise.all([get('missoes'),get('classes')]);
  const chosen=rows.find(q=>String(q.id)===ctx.arg);
  const family=code=>classLabel(classes.find(c=>c.codigo===code)?.nome||code);
  const levels=q=>n(q.minimo)+' a '+(q.maximo>0?n(q.maximo):'sem teto informado');
  const title=q=>q.nome.replace(/^Hunt /i,'Cace ').replace(/^Clear /i,'Conclua ').replace(/ 1 time!/i,' uma vez!').replace(/^Collect /i,'Colete ');
  const msg=muted('Dados do servidor. A faixa de nível sozinha não garante acesso. Confira as condições no jogo antes de viajar.');
  if(chosen){
    const q=chosen,prev=rows.find(x=>x.id===q.anterior);
    return page(title(q),html`${guideNav('missoes')}${grid([
      card('Requisitos',html`${line('Nível',levels(q))}${line('Capítulo',n(q.capitulo))}${line('Zen na missão',n(q.entrada))}
        ${line('Missão anterior',prev?link('missoes/'+prev.id,title(prev)):q.anterior<0?'Sem referência':n(q.anterior))}
        <p>${q.classes.map(family).join(' · ')||'Consulte a classe no jogo.'}</p>`),
      card('Objetivo e recompensas',html`${q.mapa>=0?line('Mapa',link('atlas/'+q.mapa,'Mapa '+q.mapa)) : ''}
        ${q.x>=0&&q.y>=0?line('Coordenadas',q.x+', '+q.y):''}
        ${line('Experiência',n(q.xp))}${line('Zen de recompensa',n(q.zen))}${line('Pontos Gens',n(q.gens))}`)
    ])}${msg}${link('missoes','Voltar ao catálogo')}`);
  }
  const preset=ctx.arg?.split('-')||[];
  const level=Number(preset[1]);
  ctx.mount=()=>paginate(text=>rows.filter(q=>{
    const code=$('#familyQuest').value,l=$('#levelQuest').valueAsNumber;
    return (!code||q.classes.includes(code))&&(!Number.isFinite(l)||(l>=q.minimo&&(q.maximo<=0||l<=q.maximo)))&&
      norm([q.id,q.nome,title(q)].join(' ')).includes(text);
  }),list=>table(['Missão','Nível','XP','Zen de recompensa'],list.map(q=>[link('missoes/'+q.id,title(q)),levels(q),n(q.xp),n(q.zen)])),16);
  return page('Missões do jogo',html`${guideNav('missoes')}${msg}
    ${listControls('Nome ou número',[
      select('familyQuest','Classe',[['','Todas'],...classes.map(c=>[c.codigo,classLabel(c.nome)])],preset[0]||''),
      html`<label>Nível total<input type="number" min="1" max="1700" id="levelQuest" value="${level>0&&level<=1700?level:''}" placeholder="Todos"></label>`
    ])}`,n(rows.length)+' missões do servidor. Selecione uma delas para ver a etapa anterior e os requisitos.');
}
async function commands(ctx) {
  const [all,t]=await Promise.all([get('comandos'),optional('taxas')]);
  const active=c=>commandActive(c,t);
  ctx.mount=()=>paginate(q=>all.filter(c=>norm([commandLabel(c.comando),c.comando,c.categoria,c.sintaxe,c.descricao,c.requisitos,friendly(c.requisitos)].join(' ')).includes(q) &&
    (!$('#cat').value || c.categoria===$('#cat').value) && (!$('#active').value || String(active(c))===$('#active').value)),
    rows=>grid(rows.map(c=>commandBlock(c,t))),12);
  return page('Comandos',html`${guideNav('comandos')}
    ${card('Distribuir pontos',html`<p>Para usar /addstr e os demais comandos de atributo no site, escolha o personagem em Distribuir pontos e abra a prévia. Aplique com a conta desconectada. Dentro do jogo, use o chat normal. Consulte <code>/pontos</code> antes de gastar Zen.</p>
    <div class="row">${link('planejar','Distribuir pelo painel','btn')}<button class="outline" type="button" data-copy="/pontos">Copiar /pontos</button></div>
    ${muted('Se o comando aparecer como mensagem, confira a ficha antes de repetir. Não compartilhe dados da conta pelo chat.')}`)}${listControls('Pesquisar comando ou ação',[
    select('cat','Categoria',[['','Todas'],...unique(all.map(c=>c.categoria))]),
    select('active','Disponibilidade',[['','Todos'],['true','Configurados'],['false','Inativos ou a confirmar']])])}`,
    'Use a instrução original após a barra. Confira sua categoria e o custo antes de colar o exemplo no jogo.');
}

// Terreno público da Arena. Cada linha do arquivo corresponde a uma coordenada Y.
function arenaView(ch) {
  const rows=ch.terreno;
  const strip=kind=>rows.map((row,y)=>{
    let path='';
    for(let x=0;x<row.length;) {
      if(row[x]!==kind){x++;continue;}
      const start=x;
      while(row[x]===kind)x++;
      path+='M'+start+' '+y+'H'+x+'v1H'+start+'Z';
    }
    return path;
  }).join('');
  const gridX=Array.from({length:6},(_,i)=>i*20);
  const gridY=Array.from({length:10},(_,i)=>i*20);
  return html`<section class="card arena">
    <div class="split"><h2>Mapa de treino</h2>${pill(n(ch.spots.length)+' grupos · '+n(ch.spots.reduce((s,r)=>s+r.quantidade,0))+' monstros')}</div>
    <div class="arenaGrid">
      <div>
        <div class="row legend"><span class="spawnKey">● Spot</span><span class="gateKey">◆ Chegada</span><span class="safeKey">■ Área segura</span><span>▧ Caminho</span></div>
        <svg id="arenaMap" viewBox="-7 -6 112 195" role="img" aria-label="Terreno da Arena. A lista também permite localizar os grupos.">
          <rect x="0" y="0" width="102" height="187" class="wall"/>
          <path class="floor" d="${strip('1')}"/><path class="safe" d="${strip('2')}"/>
          <g class="axes">${gridX.map(x=>html`<path d="M${x+.5} 0v187"/><text x="${x+.5}" y="-1.6">${x}</text>`)}
            ${gridY.map(y=>html`<path d="M0 ${y+.5}h102"/><text x="-3.6" y="${y+1.6}">${y}</text>`)}</g>
          <g id="arenaPoints"></g>
          <g id="arrival"><path d="M62.5 115l2.5 2.5-2.5 2.5-2.5-2.5Z"><title>Chegada · X 62, Y 117</title></path>
             <path d="M62.5 120v7h-6" class="leader"/><text x="55" y="128">Chegada · 62, 117</text></g>
          <g id="pin"></g>
        </svg>
        ${muted('X aumenta para a direita e Y para baixo. As áreas escuras indicam obstáculos.')}
      </div>
      <div>
        <div class="fields"><label>Buscar monstro ou ID<input type="search" id="arenaSearch" placeholder="Nome ou número" maxlength="90"></label>
          ${select('zoom','Visualização',[['full','Mapa inteiro'],['pista','Área de treino'],['local','Ampliar seleção']])}</div>
        <div id="spotReadout" aria-live="polite"></div>
        <div class="split"><small id="arenaTotal"></small><button class="link" id="backGate">Ver chegada</button></div>
        <div id="spotList" tabindex="0" aria-label="Grupos de monstros da Arena"></div>
        ${muted('Clique em um círculo ou escolha uma linha da lista. Se houver vários grupos no mesmo ponto, todos aparecem no detalhe.')}
      </div>
    </div>
  </section>`;
}
function bindArena(ch,monsters) {
  const svg=$('#arenaMap'),query=$('#arenaSearch'),zoom=$('#zoom'),list=$('#spotList');
  const arrival={x:62,y:117};
  let active=arrival,visible=ch.spots;
  const same=(x,y)=>x.x===y.x && x.y===y.y;
  const pointKey=s=>s.x+','+s.y;
  function frame() {
    const x=Math.max(-7,Math.min(61,active.x-21)),y=Math.max(-6,Math.min(119,active.y-35));
    svg.setAttribute('viewBox',zoom.value==='local'?[x,y,44,72].join(' '):zoom.value==='pista'?'-7 -6 112 136':'-7 -6 112 195');
  }
  function focus(spot,scroll=false) {
    active=spot;
    const gate=same(spot,arrival),hits=visible.filter(s=>same(s,spot));
    show($('#pin'),gate?'':html`<circle class="pin" cx="${spot.x+.5}" cy="${spot.y+.5}" r="2.4"/>`);
    show($('#spotReadout'),html`<div class="kicker">X ${spot.x} · Y ${spot.y}</div>
      ${gate?html`<b>Chegada à Arena</b>${muted('Selecione um grupo para ver seu nível e a quantidade de monstros.')}`:
       hits.map(s=>html`<div class="split">${link('monstros/'+s.id,s.nome)}<small>Nv. ${n(monsters.get(s.id)?.nivel)} · ${n(s.quantidade)} monstros</small></div>`)}`);
    const nodes=Array.from(list.querySelectorAll('button'));
    for(const btn of nodes) btn.setAttribute('aria-pressed',String(btn.dataset.pos===pointKey(spot)));
    const btn=nodes.find(b=>b.getAttribute('aria-pressed')==='true');
    if(scroll && btn) list.scrollTop=btn.offsetTop-list.clientHeight/2;
    frame();
  }
  function draw() {
    const key=norm(query.value.trim());
    visible=ch.spots.filter(s=>norm(s.nome).includes(key)||String(s.id)===key);
    const grouped=new Map();
    for(const s of visible) {
      const pos=pointKey(s);
      if(!grouped.has(pos)) grouped.set(pos,[]);
      grouped.get(pos).push(s);
    }
    show($('#arenaPoints'),Array.from(grouped.values(),siblings=>{
      const s=siblings[0];
      return html`<circle cx="${s.x+.5}" cy="${s.y+.5}" r="${siblings.length>1?1.2:.9}"><title>${siblings.map(r=>r.nome).join(' / ')} · ${s.x}, ${s.y}</title></circle>`;
    }));
    $('#arenaTotal').textContent=n(visible.length)+' grupos · '+n(visible.reduce((acc,s)=>acc+s.quantidade,0))+' monstros';
    show(list,visible.length ? visible.map((s,i)=>html`<button type="button" data-idx="${i}" data-pos="${pointKey(s)}">
      <span>${s.nome} <small>× ${n(s.quantidade)}</small></span><span>X ${s.x} · Y ${s.y}</span></button>`):muted('Nenhum grupo encontrado.'));
    list.scrollTop=0;
    focus(key && visible.length?visible[0]:arrival);
  }
  query.oninput=draw;
  list.onclick=e=>{
    const btn=e.target.closest('button');
    if(btn) {
      focus(visible[Number(btn.dataset.idx)]);
      if(svg.getBoundingClientRect().bottom<0) svg.scrollIntoView({block:'center'});
    }
  };
  zoom.onchange=frame;
  $('#backGate').onclick=()=>{query.value='';zoom.value='full';draw();};
  svg.onclick=e=>{
    const matrix=svg.getScreenCTM();
    if(!matrix)return;
    const xy=new DOMPoint(e.clientX,e.clientY).matrixTransform(matrix.inverse());
    const dist=s=>Math.hypot(xy.x-s.x-.5,xy.y-s.y-.5);
    let selected=arrival;
    for(const s of visible) if(dist(s)<dist(selected)) selected=s;
    if(dist(selected)<=4) focus(selected,true);
  };
  draw();
}

async function atlas(ctx) {
  const a=await get('atlas'), mobs=ctx.route==='monstros';
  const mapLinks=nav({atlas:'Mapas e NPCs',monstros:'Bestiário',itens:'Itens e lojas'},ctx.route);
  const maps=new Map(a.mapas.map(m=>[m.id,m]));
  const monsters=new Map(a.monstros.map(m=>[m.id,m]));
  const ch=ctx.arg!=='' && /^\d+$/.test(ctx.arg)? (mobs?monsters:maps).get(Number(ctx.arg)):null;
  const stamp='Arquivos de '+date(a.atualizado)+' · Posições de referência dos spots. Monstros podem se mover.';
  if(ch && !mobs) {
    const vendedores=ch.npcs.length?(await optional('itens'))?.lojas||[]:[];
    const vendedor=r=>vendedores.some(l=>l.npc===r.id&&l.ofertas.length&&
      (l.mapa==null||l.mapa===ch.id)&&(l.x==null||l.x===r.x)&&(l.y==null||l.y===r.y));
    const arena=ch.id===6 && ch.terreno?.length===187 && ch.terreno.every(r=>/^[012]{102}$/.test(r));
    if(arena) ctx.mount=()=>bindArena(ch,monsters);
    const spots=ch.spots.map(s=>[monsters.has(s.id)?link('monstros/'+s.id,s.nome):s.nome,s.x,s.y,n(s.quantidade)]);
    return page(ch.nome,html`${mapLinks}${arena?arenaView(ch):''}
      ${grid([card('Teletransporte',table(['Destino','Nível','Zen','Conta'],ch.destinos.map(d=>[d.nome,n(d.nivel),n(d.zen),'AL'+d.al]),'Nenhum destino publicado.')),
        card('Regras do mapa',html`${line('Assistente',yes(ch.helper))}${line('Loja pessoal',yes(ch.loja))}${line('Trocas',yes(ch.troca))}
        ${line('Parâmetros de XP / Zen / drop',[ch.xpMapa,ch.zenMapa,ch.dropMapa].map(n).join(' / '))}`)])}
      ${arena?detail('Tabela completa de spots',table(['Monstro','X','Y','Quantidade'],spots)):
        html`<h2>Spots · ${n(ch.spots.reduce((s,r)=>s+Number(r.quantidade),0))} monstros configurados</h2>
        ${table(['Monstro','X','Y','Quantidade'],spots)}`}<h2 class="stacked">NPCs</h2>
      ${table(['NPC','ID','X','Y'],ch.npcs.map(r=>[vendedor(r)?link('itens/npc-'+r.id,r.nome):r.nome,r.id,r.x,r.y]))}`,stamp);
  }
  if(ch) {
    const spots=a.mapas.flatMap(m=>m.spots.filter(s=>s.id===ch.id).map(s=>[link('atlas/'+m.id,m.nome),s.x,s.y,n(s.quantidade)]));
    const catalogo=new Map();
    for(const item of (await optional('itens'))?.itens||[]){
      catalogo.set(item.nome,catalogo.has(item.nome)?null:item);
    }
    const dropNome=x=>catalogo.get(x)?.pt||translated(itemLabels,x);
    const linkDrop=x=>catalogo.get(x)?link('itens/'+catalogo.get(x).chave,dropNome(x),'pill'):pill(dropNome(x));
    ctx.mount=()=>paginate(q=>ch.drops.filter(x=>norm(x+' '+dropNome(x)).includes(q)),entries=>html`<div class="row">${entries.map(linkDrop)}</div>`,40);
    return page(ch.nome,html`${mapLinks}
      ${table(['ID','Nível','Vida','Dano','Defesa','Tempo de retorno configurado','Elite'],[[ch.id,n(ch.nivel),n(ch.hp),n(ch.danoMin)+' a '+n(ch.danoMax),n(ch.defesa),n(ch.respawn),yes(ch.elite)]])}
      ${muted('Índice de experiência do monstro · '+n(ch.expNivel)+' · A experiência entregue depende das regras do jogo.')}
      <h2>Locais de treino</h2>${table(['Mapa','X','Y','Quantidade'],spots)}
      <h2>Possíveis recompensas</h2>${muted('A lista pública indica itens elegíveis. A chance individual e a XP recebida dependem das condições do jogo.')}
      ${listControls('Procurar um item')}`,stamp);
  }
  if(!mobs) {
    ctx.mount=()=>paginate(q=>a.mapas.filter(m=>(!$('#spots').value || m.spots.length) &&
      (!q || norm([m.id,m.nome,...m.npcs.map(x=>x.nome),...m.spots.map(x=>x.nome)].join(' ')).includes(q))),
      rows=>grid(rows.map(m=>feature('atlas/'+m.id,m.nome,html`Mapa ${m.id} · ${n(m.npcs.length)} NPCs · ${n(m.spots.length)} spots<br>Nível ${n(m.nivel)} · ${n(m.zen)} Zen`)),'three'),18);
  } else {
    const search=a.monstros.map(m=>({m,key:norm([m.id,m.nome,...m.drops].join(' '))}));
    ctx.mount=()=>paginate(q=>search.filter(({m,key})=>key.includes(q) && (!$('#mapa').value ||
      m.mapas.includes(Number($('#mapa').value))) && (!$('#elite').value || m.elite) && Number(m.nivel)>=Number($('#min').value)),
      rows=>table(['Monstro','ID','Nível','Vida','Defesa','Mapas'],rows.map(({m})=>[link('monstros/'+m.id,m.nome),m.id,n(m.nivel),n(m.hp),n(m.defesa),n(m.mapas.length)])),30);
  }
  return page(mobs?'Bestiário':'Atlas do mundo',html`${mapLinks}
    ${!mobs && maps.get(6)?.terreno ? html`<p>${link('atlas/6','Explorar mapa da Arena','btn outline')}</p>`:''}
    ${listControls(mobs?'Monstro, ID ou item':'Mapa, ID, NPC ou monstro',mobs?[
      select('mapa','Mapa',[['','Todos'],...a.mapas.map(m=>[m.id,m.nome])]),select('elite','Tipo',[['','Todos'],['1','Elite']]),number('min','Nível mínimo')]:
      [select('spots','Treino',[['','Todos os mapas'],['1','Com spots']])])}`,stamp);
}
const scheduleStamp=t=>t?.atualizado?'Arquivos exportados em '+date(t.atualizado)+' · Horário de Brasília':'Data da exportação indisponível';
const worlds=[['game','Mundo normal'],['cs','Mundo do castelo']];
function resetSummary(t) {
  const rows=worlds.flatMap(([key,name])=>(t?.[key]||[]).filter(r=>r.al!==1).map(r=>({r,name})));
  if(!rows.some(({r})=>hasReset(r))) return note('O arquivo de taxas ainda não informa os parâmetros de reset. Consulte a equipe antes de usar o comando.');
  return html`<details class="resetMatrix" ${window.matchMedia('(min-width: 701px)').matches?html`open`:''}><summary>Conferir as faixas dos dois mundos</summary>${table(['Mundo','Conta','Comando global','Na faixa','Nível','Pontos','Zen','Automático','Mestre','Avançado'],
    rows.map(({r,name})=>[name,'AL'+r.al,switchLabel(r.resetLigado),switchLabel(r.resetHabilitado),n(r.resetNivel),n(r.resetPontos),n(r.resetZen),switchLabel(r.resetAuto),switchLabel(r.resetMaster),switchLabel(r.resetAvancado)]),undefined,'pairs')}</details>
    ${muted('Nível, pontos e custo pertencem ao reset normal. O automático depende também da ativação global e da faixa. Mestre e avançado são controles separados. Com os comandos desligados, os valores antigos ficam inativos. A tabela Hard abaixo é uma projeção.')}`;
}
async function rates() {
  const t={...await get('taxas')};
  for(const [key] of worlds)t[key]=t[key].filter(row=>row.al!==1);
  const matrix=(rows,measures)=>table(['Parâmetro',...rows.map(r=>'AL'+r.al)],
    measures.map(([label,key])=>[label,...rows.map(r=>n(r[key]))]),undefined,'compact');
  const progress=[['Experiência normal','xp'],['Experiência de mestre','master'],['Experiência de evento','evento'],['Experiência de missão','quest'],['Queda de itens','itemDrop'],['Quantidade de Zen','zen']];
  const benefits=[['GP por ciclo nativo','gpValor'],['Intervalo de GP (unidade não confirmada)','gpIntervalo'],['Baús','armazens'],['Remover PK em Zen','pkZen'],['Treino desconectado em Zen','farmZen'],['Limite de treino em minutos','farmLimite'],['GP no treino desconectado','gpFarm'],['GP na loja desconectada','gpLoja']];
  return page('Taxas configuradas',html`${guideNav('taxas')}<div class="split">${muted(scheduleStamp(t))}${refresh}</div>
    ${note('Os números abaixo vêm dos arquivos da instalação. A experiência recebida e a chance de obter um item também dependem do mapa, do monstro e das regras do jogo.')}
    <h2>Progressão e recompensas</h2>${grid(worlds.map(([key,name])=>card(name,matrix(t[key],progress))))}
    <h2>Conta e serviços</h2>${grid(worlds.map(([key,name])=>card(name,html`${matrix(t[key],benefits)}${table(['Conta','Treino global','Na faixa'],t[key].map(r=>['AL'+r.al,switchLabel(r.farmLigado),switchLabel(r.farmHabilitado)]))}`)))}
    <h2>Reset normal</h2>${resetSummary(t)}
    ${nav({reset:'Central de reset',planos:'Proposta de planos VIP',painel:'Consultar minha categoria'})}`,
    'Free usa AL0, Ouro usa AL2 e Diamante usa AL3. Os números são parâmetros de configuração, sem conversão automática em porcentagens ou multiplicadores.');
}
async function plans(ctx) {
  const r=await get('regras');
  const tiers=r.vip,period=r.diasVip;
  const store=r.lojaGP;
  if(!Array.isArray(tiers)||tiers.length<2||tiers[0].nome!=='Free'||!Number.isSafeInteger(period)||period<=0)
    return page('Planos VIP',unavailable());
  const sampleStart=Date.now();
  const maxRemaining=Math.floor((8640000000000000-sampleStart)/86400000)-period;
  const mapped=Array.isArray(r.faixasJogo)&&r.faixasJogo.length===4&&r.faixasJogo[0]==='Free'&&
    new Set(r.faixasJogo).size===4&&r.faixasJogo[1]==='Reservada'&&r.faixasJogo.filter((_,i)=>i!==1).every((name,i)=>name===tiers[i]?.nome)?r.faixasJogo:[];
  function tierLabel(name) {
    const id=mapped.indexOf(name);
    return id<0?'Em espera':'AL'+id;
  }
  const titleFor=name=>name==='Free'?'Free':planLabel(name);
  const titles=tiers.map((v,i)=>[i,titleFor(v.nome)]);
  // Projeção de uma conta com um único plano em curso, sem passar dados ao servidor.
  function vipTimeline(current,next,left,period) {
    if(![current,next,left,period].every(Number.isSafeInteger) || current<0 || next<0 || left<0 || period<=0 || !Number.isSafeInteger(left+period)) return null;
    const active=current>0 && left>0;
    const steps=[];
    function add(index,days) {
      if(days>0) steps.push({index,days});
    }
    let title;
    if(!next) {
      title=active?'Volta ao gratuito':'Plano gratuito';
      if(active) add(current,left);
    } else if(!active) {
      title='Ativação imediata';
      add(next,period);
    } else if(current===next) {
      title='Renovação';
      add(current,left+period);
    } else if(current<next) {
      title='Upgrade imediato';
      add(next,period+left);
    } else {
      title='Troca manual ao vencer';
      add(current,left);
      add(next,period);
    }
    return {title,steps};
  }
  function vipFields() {
    return [
      ['Categoria no jogo',v=>tierLabel(v.nome)],
      ['Preço do período',v=>v.centavos===0?'Grátis':money(v.centavos)],
      ['XP normal e Master',v=>n(v.xp)+'×'], ['Drop de itens',v=>n(v.drop)+'×'], ['Zen',v=>n(v.zen)+'×'],
      ['Chaos Machine',v=>'+'+n(v.chaos)+' p.p.'], ['Baús',v=>n(v.baus)], ['GP por hora',v=>n(v.gp)],
      ['Farm offline',v=>n(v.farm)+' h'], ['Loja offline',v=>n(v.loja)+' h'],
      ['Tag VIP',v=>yes(v.tag)], ['Mapas VIP',v=>yes(v.mapas)], ['MU Helper grátis',v=>yes(v.helper)]
    ];
  }
  function vipComparison(plans) {
    return table(['Benefício',...plans.map(p=>titleFor(p.nome))],
      vipFields().map(([name,value])=>[name,...plans.map(value)]),undefined,'vipMatrix');
  }
  function vipSchedule(plans,from,to,remaining,period,start) {
    const result=vipTimeline(from,to,remaining,period);
    if(!result) return muted('Use um número inteiro de dias a partir de zero.');
    const days=count=>n(count)+(count===1?' dia':' dias');
    const moment=offset=>dateFmt.format(new Date(start+offset*86400000));
    const label=i=>titleFor(plans[i].nome);
    let elapsed=0;
    const segments=result.steps.map(({index,days:duration})=>{
      const begin=elapsed;
      elapsed+=duration;
      return html`<li><div><b>${label(index)}</b><span>${days(duration)}</span></div>
        <small>${moment(begin)} até ${moment(elapsed)}</small></li>`;
    });
    const info=!to ? (elapsed?'O tempo restante termina antes da volta ao gratuito.':'O acesso gratuito não tem vencimento.')
      : result.steps.length===2 ? 'Para mudar para Ouro, aguarde o vencimento do Diamante e peça uma nova ativação. Não há troca automática.'
      : from&&to>from&&remaining ? 'O tempo que resta de Ouro se soma ao período de Diamante.'
      : !from||!remaining?'O prazo começa agora.':'O novo período se soma aos dias que restam.';
    return html`<h3>${result.title}</h3><p>${info}</p>
      <ol class="vipSteps">${segments}<li><div><b>${label(0)}</b><span>Sem prazo</span></div>
        <small>${elapsed?'A partir de '+moment(elapsed):'Desde agora'}</small></li></ol>
      ${elapsed?line('Tempo total de VIP',days(elapsed)):''}
      ${line('Preço proposto da escolha',to?money(plans[to].centavos):'Grátis')}`;
  }
  ctx.mount=()=>{
    const root=$('#vipPreview'),first=$('#vipFirst',root),next=$('#vipNext',root),left=$('#vipDays',root);
    const buttons=Array.from(root.querySelectorAll('button[data-vip]'));
    const start=sampleStart;
    function recalculate() {
      const from=Number(first.value),to=Number(next.value);
      if(!tiers[from]||!tiers[to]) return;
      const valid=left.disabled||left.checkValidity();
      show($('#vipSchedule',root),valid ? vipSchedule(tiers,from,to,from?left.valueAsNumber:0,period,start)
        : muted('Informe dias inteiros a partir de zero, dentro do calendário disponível.'));
    }
    function compare() {
      left.disabled=first.value==='0';
      left.closest('label').hidden=left.disabled;
      for(const button of buttons) button.setAttribute('aria-pressed',String(button.dataset.vip===next.value));
      show($('#vipComparison',root),vipComparison([tiers[first.value],tiers[next.value]]));
      recalculate();
    }
    first.onchange=next.onchange=compare;
    left.oninput=recalculate;
    for(const button of buttons) button.onclick=()=>{next.value=button.dataset.vip;compare();};
    compare();
  };
  return page('Planos VIP',html`<div id="vipPreview">
    ${note(html`<b>Comparação de planos</b> · Simule os benefícios aqui. Para comprar, acesse VIP por Pix.`)}
    <div class="split vipHeading"><h2>Compare os planos</h2>${link('painel','Consultar minha conta')}</div>
    <p>Escolha um plano para comparar os benefícios propostos. A simulação considera períodos de ${n(period)} dias.</p>
    <div class="vipChoices" role="group" aria-label="Escolher plano para comparação">
      ${tiers.map((v,i)=>html`<button type="button" data-vip="${i}" aria-pressed="false">
        <strong><span aria-hidden="true"></span>${titleFor(v.nome)}</strong>
        <b>${v.centavos===0?'Grátis':money(v.centavos)}</b>
        <small>${n(v.xp)}× XP · ${n(v.gp)} GP/h</small>
        <span class="${mapped.includes(v.nome)?'ok':'muted'}">${tierLabel(v.nome)}</span>
      </button>`)}
    </div>
    ${muted(mapped.length?'O jogo usa Free (AL0), Ouro (AL2) e Diamante (AL3). A faixa AL1 fica reservada.':'Sem correspondência verificada com as categorias do jogo. Todos os planos estão em espera.')}
    <div class="grid vipColumns">
      ${card('Benefícios propostos',html`<div class="vipSelectors">
        ${select('vipFirst','Plano atual',titles,0)}${select('vipNext','Plano simulado',titles,1)}
      </div><div id="vipComparison"></div>
      ${mapped.length?muted('Cada faixa configura XP normal e Master, baús, farm, índice de Zen, GP por ciclo e melhorias de +10 a +15. A quantidade real por hora e o drop de itens ainda aguardam medição.'):''}
      ${muted('O bônus da Chaos Machine é dado em pontos percentuais. Os limites de farm e loja valem por sessão.')}`)}
      ${card('Simular vigência',html`
        ${number('vipDays','Dias restantes do plano atual',7,0,maxRemaining)}
        <div id="vipSchedule" aria-live="polite" aria-atomic="true"></div>
        ${muted('Projeção a partir do relógio deste dispositivo, em horário de Brasília. Considera apenas um plano em andamento.')}
        ${link('vippix','Comprar VIP por Pix','btn')}
      `,'vipCalendar')}
    </div>
    ${detail('Comparar todos os planos',vipComparison(tiers))}
    ${nav({taxas:'Taxas configuradas',calculadoras:'Simular benefícios',reset:'Regras de reset'})}
    <div class="grid vipColumns">
      ${card('Loja de Goblin Points',html`${muted('Ofertas em estudo. O resgate de GP está desativado.')}
        ${table(['Benefício','Duração','Preço'],store.map(v=>[planLabel(v.nome),v.dias?n(v.dias)+(v.dias===1?' dia':' dias'):'—',n(v.gp)+' GP']),undefined,'wrapCells vipShop')}`)}
      ${card('Dúvidas sobre VIP',html`
        ${detail('Posso comprar ou renovar por PIX?',muted('Quando o servidor habilita o Pix, acesse VIP por Pix na sua conta. Cada pedido cobre 30 dias sem cobrança recorrente.'))}
        ${detail('O que acontece com meus dias restantes?',muted('Na simulação, renovar o mesmo plano soma dias. Um upgrade pausa os dias que restam e ativa o plano superior. Um downgrade aguarda o fim do plano atual. Na concessão manual pelo administrador, o tempo restante passa para o plano superior e a troca para um plano inferior exige esperar o vencimento.'))}
        ${detail('Quando volto ao plano gratuito?',muted('Quando os períodos de VIP terminam, a simulação volta ao plano gratuito. Não há renovação automática.'))}
        ${detail('O VIP vale para quais personagens?',html`<p>A proposta vincula o VIP à conta. Consulte sua categoria e a validade registrada em ${link('painel','Minha conta')}.</p>`)}
        ${detail('Os multiplicadores já estão no jogo?',html`<p>A comparação usa os valores propostos para o Hard. Confira os parâmetros de cada categoria do servidor em ${link('taxas','Taxas configuradas')}.</p>`)}
      `)}
    </div></div>`);
}
function calcBox(id,title,fields,help='') {
  return card(title,html`<form id="${id}" method="post"><div class="fields">${fields}</div>
    <output class="result" aria-live="polite"></output>${muted(help)}</form>`);
}
function calculate(id,compute) {
  const form=$('#'+id),out=$('output',form);
  function update() {
    if(!form.checkValidity()) { out.textContent='Confira os limites dos campos.'; return; }
    const input=Object.fromEntries(new FormData(form));
    out.textContent=compute(Object.fromEntries(Object.entries(input).map(([k,v])=>[k,Number(v)])));
  }
  form.oninput=update;update();
}
async function reset(ctx) {
  const [config,t]=await Promise.all([get('regras'),optional('taxas')]);
  const r=config.reset;
  const choices=worlds.flatMap(([key,name])=>(t?.[key]||[]).filter(row=>row.al!==1&&hasReset(row)).map(row=>({name:name+' · AL'+row.al,row})));
  ctx.mount=()=>{
    if(choices.some(c=>enabled(c.row))) calculate('referencia',({faixa,vezes})=>{
      const {row}=choices[faixa];
      if(!enabled(row)) return 'O comando está desativado ou sem confirmação para essa faixa.';
      if([row.resetZen,row.resetPontos,row.resetNivel].some(v=>v<0))return 'Base incompleta. Consulte a equipe.';
      return 'Nível '+n(row.resetNivel)+' · '+n(BigInt(vezes)*BigInt(row.resetZen))+' Zen · '+n(BigInt(vezes)*BigInt(row.resetPontos))+' pontos na base fixa';
    });
    calculate('metas',({agora,meta})=>{
      if(meta<agora) return 'A meta precisa ser igual ou superior ao valor atual.';
      let cost=0n,covered=0;
      for(const f of r.faixas) {
        const count=Math.max(0,Math.min(meta,f.ate??meta)-Math.max(agora+1,f.de)+1);
        cost+=BigInt(count)*BigInt(f.zen);covered+=count;
      }
      if(covered!==meta-agora) return 'A tabela não cobre o intervalo solicitado.';
      return n(cost)+' Zen · '+n(covered*r.pontos)+' pontos adicionais · '+n(meta*r.pontos)+' acumulados';
    });
  };
  return page('Central de reset',html`${guideNav('reset')}${link('central/reset','Agendar ou pausar o reset','btn')} ${link('resetconta','Conferir meu próximo reset')}
    ${note('O agendamento exige validação do personagem. Saia do jogo por pelo menos dois minutos, sem loja ou ataque offline. O automático pausa quando o preço sobe além do valor aceito.')}
    <div class="split"><h2>Comando nativo <code>/reset</code></h2>${refresh}</div>
    ${muted(scheduleStamp(t))}${resetSummary(t)}
    ${choices.some(c=>enabled(c.row))?calcBox('referencia','Estimativa pela base fixa',[select('faixa','Mundo e categoria',choices.map(({name},i)=>[i,name])),number('vezes','Quantidade de resets',1,1)],
      'Multiplica somente os campos de custo e pontos do comando. O cálculo não consulta a tabela de faixas progressivas do jogo e não garante o valor final.'):''}
    <h2 class="stacked">Planejar uma meta Hard</h2>
    ${sandbox}${grid([calcBox('metas','Calcular meta',[number('agora','Resets atuais'),number('meta','Meta',1)],
      'Nível exigido '+n(r.nivel)+' · '+n(r.pontos)+' pontos por reset. O custo considera apenas os resets que faltam.'),
      card('Custo por faixa',table(['Do reset','Até','Zen por reset'],r.faixas.map(f=>[n(f.de),f.ate==null?'Em diante':n(f.ate),n(f.zen)])))])}
    ${detail('Onde encontro minha categoria?',html`<p>Abra ${link('painel','Minha conta')} e confira o número após AL. Use o mundo em que pretende jogar.</p>`)}
    ${detail('O cálculo executa o reset?',muted('A simulação não movimenta Zen. Para agendar uma vez ou repetir, confirme no painel da Central Hard.'))}`);
}
async function calculators(ctx) {
  const r=await get('regras'),s=r.servicos,cal=r.calendario;
  const services={redistribuir:'Reatribuir pontos',pkNivel:'Limpeza por nível de PK',criarGuild:'Criar guilda',nomePersonagem:'Nome do personagem',
    nomeGuild:'Nome da guilda',teleporteMin:'Teleporte mínimo',teleporteMax:'Teleporte máximo',teleporteEndgame:'Teleporte avançado',
    farm:'Treino desconectado',loja:'Loja',eventoMin:'Evento mínimo',eventoMax:'Evento máximo',bau:'Baú',gens:'Gens'};
  const ids=Object.keys(services).filter(k=>s[k]!=null);
  const bonuses=[[1,1,'Sem evento'],[cal.segundaXP,1,'Segunda · XP'],[1,cal.tercaJoias,'Terça · joias'],[1,cal.quintaComuns,'Quinta · itens comuns'],[cal.domingoXP,cal.domingoDrop,'Domingo']];
  ctx.mount=()=>{
    calculate('beneficios',({vip,base,indice,evento})=>{
      const v=r.vip[vip], b=bonuses[evento];
      return n(base*v.xp*b[0])+' XP · índice de drop '+n(indice*v.drop*b[1]);
    });
    calculate('distribuir',vals=>{
      const used=Object.keys(attributes).reduce((a,k)=>a+vals[k],0),left=vals.livres-used;
      return left<0?'Faltam '+n(-left)+' pontos':n(left)+' livres · '+n(Object.keys(attributes).filter(k=>Number(vals[k])>0).length*s.atributoBase+s.atributoPonto*used)+' Zen';
    });
    calculate('servicos',({op,qtd})=>n(BigInt(s[ids[op]])*BigInt(qtd))+' Zen');
    calculate('mercado',({preco,taxa})=>n(preco*taxa/100)+' Zen de taxa estimada');
  };
  return page('Calculadoras',html`${guideNav('calculadoras')}${sandbox}
    ${grid([calcBox('beneficios','Experiência e drop',[select('vip','Plano',r.vip.map((v,i)=>[i,planLabel(v.nome)])),
      select('evento','Evento',bonuses.map((b,i)=>[i,b[2]])),number('base','XP base',100),number('indice','Índice base',1,0,100000,'any')],
      'Estimativa linear usando plano e evento. O índice de drop é relativo e não expressa probabilidade.'),
      calcBox('distribuir','Distribuição de atributos',[number('livres','Pontos disponíveis',r.reset.pontos),...Object.entries(attributes).map(([k,v])=>number(k,v))],
      'Cada comando cobra uma taxa fixa, mais a parcela por ponto. Comando é exclusivo do Dark Lord.'),
      calcBox('servicos','Custos de serviços',[select('op','Serviço',ids.map((k,i)=>[i,services[k]])),number('qtd','Quantidade',1,1)],'Valores propostos por unidade.'),
      calcBox('mercado','Tarifas de venda',[number('preco','Preço em Zen',1000000,0,Number.MAX_SAFE_INTEGER),select('taxa','Modalidade',[[s.mercadoPct,'Mercado'],[s.leilaoPct,'Leilão']])],'Sem arredondamento do jogo.'),
      feature('chaos','Chaos Machine','Ver combinações e estimar tentativas.'),feature('reset','Reset','Planejar custos e pontos acumulados.')])}`);
}
async function chaos(ctx) {
  const [all,r]=await Promise.all([get('chaos'),get('regras')]);
  const rate=v=>v!=null&&v>=0?n(v)+'%':'—';
  const c=all.find(x=>x.id===ctx.arg);
  if(c) {
    const bonus=[[0,'Sem evento'],[r.calendario.quartaChaos,'Quarta'],[r.calendario.frenzy,'Frenzy'],[r.calendario.domingoChaos,'Domingo']];
    ctx.mount=()=>calculate('mix',({tentativas,vip,extra})=>{
      const base=c.al?.length?c.al[0]:c.base;
      const chance=base==null||base<0?'Taxa indisponível':rate(Math.min(c.limite??100,100,base+r.vip[vip].chaos+extra))+' por tentativa';
      return chance+' · '+(c.zen==null?'Custo em Zen indisponível':n(BigInt(c.zen)*BigInt(tentativas))+' Zen');
    });
    return page(c.nome,html`${guideNav('chaos')}${card(c.grupo,html`<p>${c.materiais||'Materiais não informados.'}</p>
      ${line('Base',rate(c.base))}${line('Limite publicado',rate(c.limite))}${line('Zen por tentativa',n(c.zen))}
      ${c.tipoMoeda?line('Outra cobrança registrada',n(c.valor)+' · tipo '+c.tipoMoeda):''}
      ${line('Resultado de sucesso',c.sucesso)}${line('Falha',c.falha)}
      ${c.al?.length?table(c.al.map((_,i)=>'AL'+i).filter((_,i)=>i!==1),[c.al.filter((_,i)=>i!==1).map(rate)]):''}`)}
      ${sandbox}${calcBox('mix','Estimativa de combinação',[select('vip','Plano proposto',r.vip.map((v,i)=>[i,planLabel(v.nome)])),select('extra','Evento proposto',bonus),number('tentativas','Tentativas',1,1)],
        'Usa a base Free para contar o bônus VIP uma única vez, até o limite informado ou 100% teóricos. O custo exclui materiais, tributos e outras moedas. A receita pode ter restrições internas.') }`,c.id);
  }
  ctx.mount=()=>paginate(q=>all.filter(x=>(!$('#grupo').value||x.grupo===$('#grupo').value) &&
    norm([x.nome,x.id,x.materiais,x.sucesso].join(' ')).includes(q)),rows=>table(['Receita','Grupo','Base','Zen','Código'],rows.map(x=>
      [link('chaos/'+encodeURIComponent(x.id),x.nome),x.grupo,rate(x.base),n(x.zen),x.id])),25);
  return page('Chaos Machine',html`${guideNav('chaos')}${listControls('Receita ou ingrediente',[select('grupo','Grupo',[['','Todos'],...unique(all.map(x=>x.grupo))])])}`,
    'Abra a receita para ver materiais, taxas por conta e simulação. O traço indica um parâmetro sem valor público confirmado.');
}

function rules() {
  return page('Regras e dúvidas',html`${guideNav('regras')}
    ${card('Ambiente local',html`<p>Use o cliente da Season 20.2-3. Preserve a pasta original do jogo e consulte as instruções do pacote antes de instalar uma atualização.</p>
    ${detail('Onde crio minha conta?',html`<p>Acesse o <a href="/cadastro">cadastro</a>. Use suas credenciais do jogo para consultar o painel.</p>`)}
    ${detail('Como conferir o reset e os multiplicadores?',html`<p>Consulte a ${link('reset','central de reset')} e as ${link('taxas','taxas configuradas')}. As simulações Hard têm identificação própria.</p>`)}
    ${detail('O servidor aparece offline. O que fazer?',muted('O portal consulta o ConnectServer e o GameServer locais. Confirme a inicialização do jogo com o operador. A presença dos processos e das portas, por si só, não garante que o login esteja funcionando.'))}
    ${detail('Como relatar um erro?',html`<p>Entre no ${link('suporte','suporte')} e informe horário, personagem, mapa e mensagem exibida. Mantenha seus dados de acesso em sigilo.</p>`)}`)}`);
}
/* MODULOS_DO_PORTAL */
const routes={inicio:home,mercado,central:privatePage,vippix:privatePage,pedidospix:privatePage,senha:privatePage,resetconta:privatePage,metasconta:privatePage,medalhas:privatePage,extratozen:privatePage,joiasconta:privatePage,ranking,eventos:events,campanhas,atividades,itens,downloads,noticias:publications,guia:publications,classes:classesPage,
  comandos:commands,missoes:quests,atlas,monstros:atlas,taxas:rates,planos:plans,reset,calculadoras:calculators,chaos,regras:rules,
  painel:privatePage,suporte:privatePage,admin:privatePage,carteira:privatePage,indicacoes:privatePage,
  progresso:privatePage,operacao:privatePage,seguranca:privatePage,planejar:privatePage};
async function navigate() {
  const seq=++generation;
  clearInterval(timer);
  const parts=location.hash.slice(1).split('/'),route=parts[0]||'inicio';
  main.setAttribute('aria-busy','true');
  show(main,html`<div class="wrap page"><p role="status">Consultando o portal local…</p></div>`);
  try {
    const ctx={route,arg:decodeURIComponent(parts.slice(1).join('/'))};
    const body=Object.hasOwn(routes,route)?await routes[route](ctx):
      page('Página não encontrada',link('inicio','Voltar ao início','btn'));
    if(seq!==generation) return;
    show(main,body);
    if(ctx.session) $('#session').textContent=ctx.session;
    ctx.mount?.();
    const active=route==='mercado'?'mercado':Object.hasOwn(guides,route)?'guia':route==='monstros'?'atlas':routes[route]===privatePage?'painel':route;
    document.querySelectorAll('header a[href^="#"]').forEach(a=>{
      const current=a.hash==='#'+active && !a.classList.contains('brand');
      a.classList.toggle('active',current);
      if(current) a.setAttribute('aria-current','page');else a.removeAttribute('aria-current');
    });
  } catch(err) {
    if(seq!==generation) return;
    show(main,page('Consulta indisponível',html`${note(err.message)}<div class="row">${refresh}${link('inicio','Voltar ao início')}</div>`));
  } finally {
    if(seq===generation) {
      main.removeAttribute('aria-busy');
      document.title=($('h1',main)?.textContent||'Portal')+' · MU B9';
      window.scrollTo(0,0);main.focus({preventScroll:true});
    }
  }
}
main.addEventListener('click',async event=>{
  const btn=event.target.closest('button');
  if(!btn) return;
  if(btn.hasAttribute('data-refresh')) return navigate();
  if(btn.hasAttribute('data-copy')) {
    try { await navigator.clipboard.writeText(btn.dataset.copy); toast('Copiado.'); }
    catch { window.prompt('Copie e cole no chat normal do jogo',btn.dataset.copy); }
  }
  if(btn.hasAttribute('data-logout')) {
    btn.disabled=true;
    try {
      await post('sair',['sair']);
      $('#session').textContent='Entrar';
      main.replaceChildren();
      toast('Sessão encerrada.');
      if(location.hash==='#painel') navigate(); else location.hash='painel';
    } catch(e) { toast(e.message);btn.disabled=false; }
  }
});
$('#close').onclick=async()=>{
  if(!confirm('Encerrar o portal local? As sessões deste portal serão finalizadas. O jogo continuará aberto.')) return;
  try {
    await request('/encerrar',['sair']);
    ++generation;clearInterval(timer);
    show(document.body,page('Portal encerrado',muted('Feche esta aba. Para abrir outra sessão, execute Portal MU.cmd.')));
  } catch(err) { toast(err.message); }
};
function begin() {
  if(location.hostname!=='127.0.0.1') {
    show(main,page('Acesso local',muted('Abra o portal usando Portal MU.cmd no computador do servidor.')));return;
  }
  optional('status').then(s=>{
    if(s?.teste && $('#notice')) {
      $('#notice').hidden=false;
      $('#notice').textContent='Homologação do portal · Use apenas dados de teste. Os downloads estão desativados.';
    }
  });
  window.addEventListener('hashchange',navigate);
  window.addEventListener('pageshow',e=>{if(e.persisted)navigate();});
  navigate();
}
begin();
})();
