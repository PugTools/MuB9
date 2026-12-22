'use strict';
const el = id => document.getElementById(id);
const send = (route, body) => fetch(route, { method: 'POST', headers: {'Content-Type':'text/plain', 'X-Portal':document.querySelector('meta[name=portal]').content}, body });
const form = document.querySelector('form');
let running = true, timer, first = true, pending = false;
function showGuide(created) {
  form.reset();
  el('register').hidden = true;
  el('guide').hidden = false;
  el('title').textContent = created ? 'Conta criada' : 'Entrar no jogo';
  el('info').textContent = created ? 'Seu login foi salvo no servidor local.' : 'Use os dados da sua conta local no cliente.';
}
function badge(id, ok, good, bad) {
  el(id).classList.toggle('up',ok);
  el(id).textContent = ok ? good : bad;
}
async function state() {
  if (!running) return;
  try {
    const res = await fetch('/estado');
    if (!res.ok) throw new Error();
    const s = await res.json();
    if (!running) return;
    badge('db',s.banco,'Cadastro online','Cadastro indisponível');
    badge('game',s.jogo,'Servidor ativo','Servidor parado');
    el('client').textContent = !s.cliente ? 'O arquivo mu.devs está ausente.' : s.jogo ? 'ConnectServer e GameServer estão em execução.' : 'Aguardando a partida do servidor de jogo.';
    if(first && s.conta && !form.contains(document.activeElement)) showGuide(false);
    first = false;
  } catch {
    badge('db',false,'Portal sem conexão','Portal sem conexão');
    badge('game',false,'','Sem dados');
  }
  if (running) timer = setTimeout(state, 6500);
}
el('how').onclick = () => showGuide(false);
el('back').onclick = () => { el('register').hidden=false; el('guide').hidden=true; el('login').focus(); };
el('reveal').onclick = () => {
  const reveal=el('password').type==='password';
  for(const id of ['password','repeat']) el(id).type=reveal?'text':'password';
  el('reveal').setAttribute('aria-pressed',String(reveal));
  el('reveal').setAttribute('aria-label',reveal?'Ocultar senhas':'Mostrar senhas');
};
form.onsubmit=async e => {
  e.preventDefault();
  const values=['login','password','repeat','code'].map(id=>el(id).value);
  if(values[1]!==values[2]){el('error').textContent='As senhas estão diferentes.';el('repeat').focus();return;}
  if(pending) return;
  pending=true;
  el('submit').disabled=true; el('error').textContent='';
  try{
    const res=await send('/cadastro',values.join('\n'));
    const status=await res.text();
    if(res.ok && status==='ok'){showGuide(true);return;}
    el('error').textContent=({duplicado:'Esse login já existe. Escolha outro.',invalido:'Confira os campos e use somente letras sem acento e números.',aguarde:'Aguarde dois segundos e tente de novo.',indisponivel:'O cadastro está indisponível. Confira o SQL Server.'})[status]||'Reabra o portal e tente novamente.';
  }catch{el('error').textContent='Não foi possível confirmar o cadastro. Reabra o portal.';}
  finally{pending=false;el('submit').disabled=false;}
};
el('close').onclick=async()=>{
  if(pending) return;
  running=false; clearTimeout(timer);
  try{await send('/encerrar','');}catch{}
  form.reset();el('register').hidden=true;el('guide').hidden=false;
  el('guide').replaceChildren();
  const h=document.createElement('h2');h.textContent='Portal encerrado';el('guide').append(h);
  const p=document.createElement('p');p.textContent='Você pode fechar esta aba. O servidor de jogo continua independente do portal.';el('guide').append(p);
  el('close').hidden=true;document.querySelector('.status').remove();
};
state();
