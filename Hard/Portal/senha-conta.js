// Fragmento de hard.js. Nenhum dado de senha em hash de URL, cookies ou armazenamento local.
async function senhaConta(ctx,user) {
  const info=await get('senha');
  const voltar=link('seguranca','Voltar à segurança da conta');
  const cabecalho=playerNav(user,'seguranca');
  if(user.admin) return page('Alterar senha',html`${cabecalho}
    ${note('Encerre a sessão administrativa e entre como jogador para acessar a troca de senha.')}${voltar}`);
  if(!info.disponivel || info.login!==user.login) return page('Alterar senha',html`${cabecalho}
    ${card('Troca indisponível',html`
      <p>A alteração da senha do jogo só fica disponível em manutenção local, com os processos do MU, o Server Manager e o editor fechados. As contas precisam estar desconectadas.</p>
      <p>Se a manutenção já começou, peça ao operador para conferir a compatibilidade do cadastro e os registros de atividade da conta.</p>
      ${muted('A página não desliga o servidor nem desconecta personagens. Nunca envie uma senha por chamado.')}
      ${voltar}`)}`);
  ctx.mount=()=>{
    const form=$('#trocar-senha',main);
    const btn=$('button[type="submit"]',form);
    const msg=$('.actionmsg',form);
    const anterior=$('#senha-anterior',form);
    const nova=$('#senha-nova',form);
    const repetir=$('#senha-repetida',form);
    form.addEventListener('submit',async e=>{
      e.preventDefault();
      e.stopPropagation();
      if(btn.disabled || !form.reportValidity()) return;
      msg.textContent='';
      if(nova.value!==repetir.value){
        msg.textContent='A confirmação deve ser igual à nova senha.';
        repetir.value='';repetir.focus();return;
      }
      if([anterior.value,user.login].some(x=>x.toLowerCase()===nova.value.toLowerCase())){
        msg.textContent='Escolha uma senha diferente do login e da senha atual. Mudar apenas maiúsculas e minúsculas não basta.';
        nova.value='';repetir.value='';nova.focus();return;
      }
      if(!confirm('Alterar a senha do jogo e do portal da conta '+user.login+'? Todos os acessos desta conta ao portal serão encerrados.')) {
        form.reset();return;
      }
      btn.disabled=true;
      msg.textContent='Confirmando a alteração…';
      try {
        const envio=post('senha',[info.login,info.inicio,anterior.value,nova.value,repetir.value]);
        form.reset();
        await envio;
        if(!form.isConnected)return;
        $('#session').textContent='Entrar';
        main.replaceChildren();
        toast('Senha alterada. Entre novamente com a nova senha.');
        location.hash='painel';
      } catch(err) {
        if(!form.isConnected)return;
        msg.textContent=err.message;
        if(err.status===400 || err.status===409){
          btn.disabled=false;
          anterior.focus();
        } else {
          msg.textContent+=' Atualize a página antes de continuar.';
        }
      } finally { form.reset(); }
    });
  };
  return page('Alterar senha',html`${cabecalho}
    <section class="card login"><h2>Conta ${user.login}</h2>
      <p>A nova senha valerá no jogo e no portal. Ao salvar, você precisará entrar novamente em todas as sessões.</p>
      <form id="trocar-senha" method="post">
        <label>Senha atual<input type="password" id="senha-anterior" autocomplete="current-password" minlength="6" maxlength="10" required pattern="[A-Za-z0-9]{6,10}"></label>
        <label>Nova senha<input type="password" id="senha-nova" autocomplete="new-password" minlength="6" maxlength="10" required pattern="[A-Za-z0-9]{6,10}" aria-describedby="formato-senha"></label>
        <small id="formato-senha">Use de 6 a 10 letras sem acento ou números. Escolha uma senha exclusiva para o MU, diferente do login e da anterior.</small>
        <label>Repita a nova senha<input type="password" id="senha-repetida" autocomplete="new-password" minlength="6" maxlength="10" required pattern="[A-Za-z0-9]{6,10}"></label>
        ${submit('Alterar senha e sair')}
      </form>
      ${voltar}
    </section>
    ${note('Esta edição usa o formato legado do jogo. A recuperação por e-mail permanece indisponível. Guarde sua senha em local seguro.')}`);
}
