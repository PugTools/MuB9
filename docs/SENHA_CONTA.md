# Alteração da senha de jogo em manutenção

**IMPLEMENTADO em código. Validação pendente.** Este fluxo cobre a troca da própria senha prevista no item 32 do [Projeto Master](PROJETO_MASTER.md). O cadastro original foi preservado. A recuperação de senha e a verificação por e-mail continuam indisponíveis.

## Uso pelo jogador

1. Durante uma manutenção local, entre no portal com seu login e senha de jogo em uma sessão comum. Abra **Segurança** e selecione **Alterar senha**.
2. Informe a senha atual, escolha outra e repita a nova senha. O formato do cadastro admite de 6 a 10 letras ASCII ou números. O login e a senha anterior são recusados como nova senha, inclusive com mudanças apenas de maiúsculas e minúsculas.
3. Confirme a alteração da senha do jogo e do portal. Após o sucesso, os acessos dessa conta ao portal são encerrados. Entre novamente com a nova senha.

Use uma senha exclusiva para este ambiente local. A edição do jogo mantém o segredo em campo legível. Não o envie ao suporte. Se a conexão cair durante a confirmação, confira o acesso antes de repetir a operação.

## Condições da manutenção

- O SQL local deve continuar em execução. O operador mantém os sete processos do MU, o Server Manager e o MuEditor fechados. A página não encerra aplicativos.
- O portal recusa o fluxo no modo de homologação, em sessão administrativa e se houver outra instância com o mesmo nome de processo. O operador deve manter apenas uma instância do portal, sem renomear os executáveis nem iniciar o jogo durante a operação.
- A consulta de disponibilidade exige conta comum ativa, identificação única e ausência de conexões ou estados de conexão desconhecidos em `MEMB_STAT`. Uma conta sem linha de conexão anterior pode fazer a troca com o jogo desligado.
- O fluxo recusa personagens com controle especial ou incerto, bloqueios de conta, registros em `RestoreOffline` para o titular ou personagem e lojas pessoais com estado ativo ou incerto. Uma inconsistência permanece disponível para investigação do operador. O portal não apaga esses registros.
- A verificação dos processos ocorre na consulta e durante a operação, inclusive antes da confirmação. Ela não impede fisicamente outro programa de iniciar um processo. Os bloqueios de banco são mantidos até o fim da transação.

## Origem e limites técnicos

`PortalLocal/Contas.cs` valida o destino local por memória compartilhada e a configuração de `JoinServer/JoinServer.ini`. O cadastro usa `MEMB_INFO.memb__pwd` em `varchar(10)` e o modo de autenticação do pacote. O script `Server season 20.2-3/DB/MuOnline Create Script.sql` não fornece procedimento de troca dessa senha. Não foi criada uma rotina de criptografia paralela. A integração mantém o formato esperado pelo JoinServer e deve ficar restrita ao ambiente local.

`Hard/Portal/SenhaConta.cs` utiliza a mesma abertura de conexão do cadastro. O código exige estrutura compatível, permissão de atualização e visibilidade de definição, sem gatilhos ativos na tabela de login. A confirmação revalida as condições sob uma transação serializável. A única coluna atualizada é a senha. A operação confere comprimento e igualdade binária da senha atual no próprio comando parametrizado, exige uma única linha alterada e revalida a sessão. Em recusa antes da confirmação, a transação aberta é descartada.

O login e a alteração compartilham a trava `CredenciaisSync`. Assim, uma autenticação anterior não abre uma sessão com a senha antiga depois da troca dentro da mesma instância. A confirmação invalida os acessos da conta, inclusive quando há uma exceção durante o pedido de confirmação ao SQL e o resultado fica incerto. A revogação não cancela solicitações que já tenham sido atendidas.

`Hard/Portal/senha-conta.js` consulta `GET /api/senha` e usa `POST /api/senha` após confirmação. O servidor obtém a identidade a partir da sessão e compara os dados de abertura com a página exibida para evitar a troca de conta entre abas. A rota mantém os requisitos de origem e proteção do portal e limita o envio a três tentativas em cinco minutos por conta, além dos limites compartilhados com o login. Os limites desta instância ficam em memória. O código não envia senhas pela URL, não as devolve em respostas e não grava credenciais em logs do portal.

**Histórico desta entrega.** Somente leitura de fontes do projeto e edição de código e documentação. Não houve consultas ao SQL, troca de senha, alteração de banco, backup, compilação ou testes nesta implementação. Para a continuidade, revisar a compatibilidade com o JoinServer e validar a concorrência em ambiente autorizado. Consulte também [Segurança da conta](SEGURANCA_CONTA.md) e [Segurança local](SEGURANCA.md).
