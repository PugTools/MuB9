// Teste de renderização em memória. Usa fontes locais e respostas sintéticas.
// Não abre navegador, socket nem conexão SQL e não carrega dados de jogadores.
'use strict';
const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm'),assert=require('node:assert/strict');
const ler=f=>fs.readFileSync(path.join(__dirname,f),'utf8').replace(/^\uFEFF/,'');
const mods=ler('Api.cs').match(/var extras=new\[\]\{("[^}]+)\};/)[1];
let pacote=ler('hard.js').replace('/* MODULOS_DO_PORTAL */',()=>JSON.parse('['+mods+']').map(ler).join('\n'));
assert(pacote.includes('\nbegin();'));
pacote=pacote.replace('\nbegin();','\nglobalThis.expor={routes,progressHard,agendaCastelo,agendaDesafios};');
const dados=f=>JSON.parse(ler('../'+f+'.json'));
const perfil=dados('Vip/perfil'),regras=dados('regras');
regras.faixasJogo=perfil.faixas;
regras.vip=regras.vip.filter(v=>perfil.disponiveis.includes(v.nome));
regras.lojaGP=regras.lojaGP.filter(v=>!v.dias||perfil.disponiveis.includes(v.nome));
const classes=dados('Nucleo/classes');
const resultados={regras,classes,taxas:dados('Economia/taxas'),comandos:dados('Nucleo/comandos'),
 painel:{admin:false,login:'lab'},senha:{disponivel:false},ofertas:{indisponivel:true},
 resetconta:{sessao:0,consulta:'2026-12-21 00:00:00',personagens:classes.map(c=>({...c,nome:'<amostra>',classe:c.classeBD,
 pontos:0,zen:'1000000',nivel:400,master:1300,resets:10,mapa:6}))},
 mercado:{ofertas:[],minutos:30,instante:'2026-12-21T03:00:00Z'},itens:{itens:[]}};
const elementos=new Map();
const document={querySelector(k){
 if(!elementos.has(k))elementos.set(k,{addEventListener(){},selectedIndex:0,valueAsNumber:1,validity:{valid:true},checkValidity:()=>true});
 return elementos.get(k);
}};
const app={document,window:{matchMedia:()=>({matches:true})},fetch:async(r,init)=>{
 if(!r.startsWith('/api/')||init.method)throw Error('Chamada inesperada');
 const item=resultados[r.slice(5)];
 assert(item!==undefined,r);
 return {ok:true,json:async()=>item};
}};
new vm.Script(pacote,{filename:'portal-local.js'}).runInNewContext(app,{timeout:5000});
const {routes,progressHard,agendaCastelo,agendaDesafios}=app.expor;
let telas=0,faixas=0;
async function ver(route,arg='',esperado){
 const ctx={route,arg};
 const html=(await routes[route](ctx)).value;
 assert.match(html,esperado,route);
 assert.doesNotMatch(html,/undefined|\[object Object\]|NaN|<amostra>/);
 telas++;return {ctx,html};
}
(async()=>{
 resultados.vippix={ativo:false,dias:30,planos:[{nome:'Ouro',centavos:5990},{nome:'Diamante',centavos:14990}]};
 await ver('vippix','',/Pix indisponível/);
 resultados.vippix.ativo=true;
 await ver('vippix','',/Revisar e gerar Pix/);
 resultados.vippix.pedido={referencia:'exemplo',estado:'aguardando',centavos:5990,plano:'Ouro'};
 const pix=await ver('vippix','',/Pagamento aprovado/);
 assert.doesNotMatch(pix.html,/pixForm/);
  Object.assign(resultados.vippix.pedido,{estado:'conferindo',copia:'ocultar',qr:'iVBORw0KGgoAAA=='});
  const transicao=await ver('vippix','',/Não pague novamente/);
  assert.doesNotMatch(transicao.html,/pixForm|pixCode|base64,/);
  Object.assign(resultados.vippix.pedido,{estado:'pendente',expira:new Date(Date.now()+60000).toISOString()});
  await ver('vippix','',/data:image\/png;base64,/);
  resultados.vippix.pedido.qr='/9j/AA==';
  await ver('vippix','',/data:image\/jpeg;base64,/);
  resultados.vippix.pedido.qr='arquivo-invalido';
  const semImagem=await ver('vippix','',/Pix Copia e Cola/);
  assert.doesNotMatch(semImagem.html,/base64,/);
 const rel={ativo:false,teste:true,limite:50,pedidos:[],data:new Date().toISOString(),entregues:0,valorEntregue:0,pendentes:0,revisoes:0};
 resultados.central={instalado:false};
 await ver('central','',/estrutura de transações/);
 const lote={id:'abcd1234',qtd:1,item:7181,atributos:'<amostra>'};
 resultados.central={instalado:true,ativo:true,saldo:[{livre:true,zen:5000,gp:33}],banco:[lote,{...lote,qtd:10}],
    depositos:[{id:lote.id,atributos:'Bless',nome:'Lab',fim:rel.data}],
    personagens:[{nome:'Lab',nivel:400,master:1300,custo:1000000,feitos:0,zen:0,modo:'auto',teto:1000000}],
    premios:[{id:lote.id,categoria:'evento',edicao:'beta',gp:15,fim:rel.data,estado:'pendente'}],
    ofertas:[{...lote,modo:'direta',minimo:32,taxa:3,fim:rel.data},{...lote,modo:'leilao',minimo:32,taxa:5,fim:rel.data}],
    vendas:[],extrato:[{chave:lote.id,dia:rel.data,descricao:'Compra',gp:0,zen:-100,taxa:0}]};
 await ver('central','reset',/Desativar programação/);
 const premios=(await ver('central','premios',/Resgatar GP/)).html;
 assert.doesNotMatch(premios,/Emitir prêmio/);
 resultados.painel.admin=true;
 await ver('central','premios',/Emitir prêmio/);
 resultados.painel.admin=false;
 await ver('central','banco',/Desfazer pacote/);
 await ver('central','mercado',/Reservar lance/);
 await ver('central','extrato',/Compra/);
 resultados.central.ativo=false;
 const suspenso=(await ver('central','banco',/Só consulta/)).html;
 assert.doesNotMatch(suspenso,/data-op=/);
 resultados.pedidospix=rel;
 await ver('pedidospix','',/Ainda não há pedidos/);
 rel.pedidos=[{criado:rel.data,estado:'entregue',plano:'Ouro',dias:30,referencia:'<amostra>',centavos:5990}];
 rel.entregues=1;rel.valorEntregue=5990;
 const tela=await ver('pedidospix','',/Buscar pedido/);
 for(const sel of ['#query','#pixEstado'])document.querySelector(sel).value='';
 tela.ctx.mount();
 assert.match(document.querySelector('#results').innerHTML,/&lt;amostra&gt;/);
 await ver('admin','pix',/Acesso restrito/);
 resultados.painel.admin=true;
 resultados.admin={};resultados.gestaopix=rel;resultados.status={};
 await ver('admin','pix',/Pedidos de todas as contas/);
 resultados.operacao={utc:rel.data,servicos:[],avisos:[],registros:[{dia:'2026-12-25',mundo:'A',area:'TRADE',linhas:0}],bancoZen:[],filaMundo:[]};
 await ver('operacao','',/Sem amostras recentes/);
 resultados.operacao.filaMundo=[{fim:rel.data,pico:2,picoEm:rel.data,media:0.5,amostras:15,comFila:2,cliente:1}];
 await ver('operacao','',/Horário do pico/);
 resultados.painel.admin=false;
 resultados.indicacoes={aceitos:0,limite:2,horas:2,resets:1,vinculo:rel.data,conta:{resets:4,segundos:0}};
 await ver('indicacoes','',/sem marco inicial/);
 resultados.indicacoes.marco={desde:'2026-12-23',resets:3,segundos:7260};
 await ver('indicacoes','',/121 min/);
 const planos=(await ver('planos','',/Diamante/)).html;
 assert.match(planos,/Ouro/);assert.match(planos,/AL2/);assert.doesNotMatch(planos,/Bronze|Prata|Platina/);
 assert.equal((planos.match(/data-vip="/g)||[]).length,3);
 const reset=(await ver('reset','',/#resetconta/)).html;
 assert.match(reset,/#central\/reset/);
 assert.equal(classes.length,15);
 for(const classe of classes){
    const tela=(await ver('classes',String(classe.id),/Missões e níveis/)).html;
    const pula=[3,4,6,7].includes(classe.id);
    assert.deepEqual(classe.evolucoes.map(e=>e.conclusao),pula?[6,9,12]:[1,6,9,12]);
    assert.equal(tela.includes('#0 (Nv. 150)'),!pula);
    for(const id of [4,5,6,7,8,9,10,11,12])assert.ok(tela.includes('#'+id+' (Nv. '));
 }
 assert.doesNotMatch(reset,/id="referencia"/);
 await ver('taxas','',/GP por ciclo/);
 await ver('mercado','',/Meus anúncios/);
 await ver('mercado','minhas',/indisponível/);
 Object.assign(resultados.mercado,{historico:[],diasHistorico:30,maxHistorico:2000});
 await ver('mercado','historico',/Ainda sem histórico/);
 await ver('senha','',/manutenção/);
 resultados.senha={disponivel:true,login:'lab'};
 await ver('senha','',/id="trocar-senha"/);
 const metas=[['nivel',400],['resets',1],['abates',100],['arena',25]].map(([campo,alvo])=>({campo,alvo}));
 resultados.metasconta={metas,dia:'2026-12-21',personagens:[
   {nome:'<amostra>',nivel:400,resets:0,abates:'99',arena:'24'},
   {nome:'Outro',nivel:380,resets:0,abates:'88',arena:'19'}
 ]};
 const marcas=(await ver('metasconta','',/Objetivos de GP/)).html;
 assert.equal((marcas.match(/Meta atingida/g)||[]).length,1);
 assert.match(marcas,/&lt;amostra&gt;/);
 assert.match(marcas,/Faltam 1/);
 resultados.metasconta.personagens[0].abates=null;
 resultados.metasconta.personagens[1].abates=null;
 await ver('metasconta','',/Sem registro válido/);
 resultados.metasconta.personagens=[];
 await ver('metasconta','',/Nenhum personagem/);
 const mochila={instante:new Date().toISOString(),validade:new Date(Date.now()+600000).toISOString(),itens:[7,1,2,3,4,5,0]};
 resultados.joiasconta={personagens:[{nome:'<amostra>',mochila}]};
 const bolsa=(await ver('joiasconta','',/Harmony/)).html;
 assert.match(bolsa,/Total de joias avulsas.+>22</);
 mochila.validade=new Date(Date.now()-1).toISOString();
 const vencida=(await ver('joiasconta','',/Sem contagem recente/)).html;
 assert.doesNotMatch(vencida,/Harmony/);
 resultados.agenda={de:'2026-12-01',ate:'2027-01-31',eventos:[],ocorrencias:[]};
 resultados.status={mundoCS:true,castelo:{inicio:'2026-12-27T20:00:00-03:00',fim:'2026-12-27T22:00:00-03:00'}};
 const ag=agendaCastelo(resultados.agenda,resultados.status);
 assert.equal(ag.ocorrencias.length,1);
 assert.equal(resultados.agenda.ocorrencias.length,0);
 assert.equal(ag.eventos[0].duracaoMin,120);
 assert.equal(agendaCastelo(ag,resultados.status).ocorrencias.length,1);
 await ver('eventos','castle-siege',/Cerco ao Castelo/);
 resultados.status={mundoCS:false,castelo:null};
 await ver('eventos','',/sem horário confirmado/);
 resultados.status.desafios={minuto:12,duracaoMin:30};
 const dia=agendaDesafios({de:'2026-12-22',ate:'2026-12-22',eventos:[],ocorrencias:[]},resultados.status);
 assert.equal(dia.ocorrencias.length,24);
 assert.equal(dia.ocorrencias[0].inicio,'2026-12-22T03:12:00.000Z');
 assert.equal(agendaDesafios(dia,resultados.status).ocorrencias.length,24);
 resultados.medalhas={historico:[{dia:'22/12/2026',hora:1,resultado:'vitoria'}]};
 await ver('medalhas','',/1 medalha/);
 resultados['ranking/desafios/semana/DW']=[{nome:'Amostra',classe:0,valor:2}];
 await ver('ranking','desafios/semana/DW',/primeiro acerto/);
 resultados.extratozen={estado:'ausente',instante:new Date().toISOString(),bau:123,personagens:[{personagem:'<amostra>',mochila:10}]};
 await ver('extratozen','',/123 Zen/);
 const {ctx}=await ver('resetconta','',/resetPersonagem/);
 ctx.mount();
 const seletor=document.querySelector('#resetPersonagem');
 for(let i=0;i<classes.length;i++){
   seletor.selectedIndex=i;seletor.onchange();
   const painel=document.querySelector('#resetConsulta').innerHTML;
   assert.match(painel,/5\.500/);assert.match(painel,/5\.000\.000/);
   assert.match(painel,/resetPeso_forca/);
   assert.equal(painel.includes('resetPeso_comando'),classes[i].id===4);
   assert.doesNotMatch(painel,/undefined|NaN|<amostra>/);
   assert.match(painel,/Planejar os próximos gastos/);
   assert.match(painel,/O que falta para o reset/);
 }
 for(const faixa of regras.reset.faixas){
    for(const limite of new Set([faixa.de,faixa.ate??faixa.de+1])){
      const sim=progressHard({resets:limite-1,nivel:400,master:1300,zen:'0'},regras.reset);
      assert.equal(sim.cost,faixa.zen);assert.equal(sim.points,limite*regras.reset.pontos);
      assert.equal(sim.missing,faixa.zen);assert.equal(sim.levels,0);faixas++;
    }
 }
 assert.equal(progressHard({resets:0,nivel:400,master:1301,zen:0},regras.reset),null);
 console.log('Portal JS em memória OK. '+telas+' telas, '+classes.length+' classes, '+faixas+' limites de reset.');
})().catch(e=>{console.error(e);process.exitCode=1});
