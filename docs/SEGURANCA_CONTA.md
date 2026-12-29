# Segurança e avisos da conta

**IMPLEMENTADO em código. Validação pendente.** Abrange os itens 42 e 48 do [Projeto Master](PROJETO_MASTER.md). A página `#seguranca` usa a sessão de jogador do [portal local](PORTAL.md).

## Como usar

1. Entre no portal e acesse **Segurança** no painel do jogador.
2. Confira o horário de início, a última atividade e a expiração prevista de cada sessão. Os horários aparecem no fuso de Brasília.
3. Se houver algum acesso desconhecido, pressione **Encerrar outras sessões do portal** e confirme. O navegador mantém o acesso atual, inclusive as abas que compartilham o mesmo cookie.
4. Use **Sair** para encerrar o acesso atual. Registre no suporte o horário de qualquer acesso desconhecido. Preserve a senha e os códigos de uso único.

A página identifica outros acessos administrativos da própria conta e reúne o aviso de vencimento do VIP, a resposta mais recente do suporte e o estado de conexão salvo pelo jogo. A contagem de chamados considera os 50 registros mais recentes do painel. O estado salvo pelo jogo pode diferir momentaneamente da partida. Todas as notificações aparecem no portal. Não há envio de e-mail.

## Prazos e alcance

| Perfil | Inatividade | Limite total desde o login |
|---|---|---|
| Jogador | 20 minutos | 4 horas |
| Administração | 20 minutos, limitada pelo término do acesso | 15 minutos |

Vale o primeiro vencimento. O relógio na tela usa os horários recebidos do servidor. O contador funciona sem consultas periódicas. Consultar outra página autenticada pode estender o prazo de inatividade. Atualize a tela para obter a nova previsão. A confirmação da revogação consulta a sessão novamente antes do envio.

Cada instância mantém as próprias sessões em memória. A lista não identifica aparelhos, endereços IP ou logins antigos. A revogação afeta somente os próximos acessos ao portal da mesma conta, inclusive outros acessos administrativos. O jogo permanece conectado. Requisições iniciadas antes da revogação podem estar em andamento.

## Implementação

- `Hard/Portal/SegurancaConta.cs` define os prazos, projeta os acessos vigentes e remove as demais sessões do titular sob o mesmo bloqueio usado no login.
- `Hard/Portal/seguranca-conta.js` reúne os avisos com dados privados de `/api/painel` e mostra as sessões de `GET /api/seguranca`. A conta provém da autenticação. A resposta não contém tokens, cookies nem códigos.
- A ação `POST /api/revogar` aceita somente o texto `outras`. Acesso autenticado, origem local e cabeçalho do portal são exigidos. O servidor limita a ação a três solicitações por minuto e conta. O retorno informa quantas sessões foram encerradas.
- A funcionalidade usa as sessões em memória e os dados que o painel já fornece. Não grava dados no SQL, em arquivos de conta ou no GameServer.

O portal oferece [troca de senha em manutenção](SENHA_CONTA.md). Recuperação por e-mail continua indisponível. Consulte também as [limitações de segurança local](SEGURANCA.md). Nenhum teste foi executado nesta etapa.
