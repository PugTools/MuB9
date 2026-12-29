# Segurança no ambiente local

Em 17/12/2026, o diagnóstico encontrou os sete bloqueios de entrada do MU. Os binários escutam também em 0.0.0.0. A operação depende desses bloqueios. Antes de abrir o cliente use `Scripts/Diagnostico.cmd`. Se a conferência falhar, suspenda a partida e verifique o motivo. Não autorize exceções de entrada e mantenha o SQL local. O portal faz escuta exclusiva em 127.0.0.1 e porta dinâmica. Uma conta do Windows com acesso à pasta, à sessão ou ao SQL pertence ao perímetro de confiança.

| Risco | Medida disponível | O que ainda falta |
|---|---|---|
| SQL e inventário | Parâmetros em consulta de login, chaves de classificação em lista fechada e agregados por SELECT. Cadastro original preservado. | Permissões mínimas em identidade dedicada e teste de restauração antes de integrar escritas de economia. |
| Furto de sessão e CSRF | Host local exato, Origin e chave da página para POST, cookie HttpOnly e SameSite Strict, expiração, troca de sessão e saída. | O cookie local usa HTTP. Cookies não são isolados por porta. Exigir ambiente protegido, HTTPS e revisão independente antes de hospedagem. |
| XSS e conteúdo | Política CSP local, cabeçalhos de proteção, limites de tamanho, XML sem DTD, formulários validados pelo servidor. | Revisar cada novo campo renderizado. Não usar HTML enviado por usuários. |
| Abuso de login e escalada | Limites por janela, sessão administrativa de até 15 minutos, autorização local, hash protegido pela DPAPI, código válido por três minutos e de uso único. | Limites em memória zeram ao reiniciar. O cadastro usa o formato legado exigido pelo jogo. Não reutilizar a senha fora do MU. |
| Dupe, desconexão e pagamentos | Identificadores únicos, custódia, repetição e recuperação testadas em arquivos de homologação. Pagamentos desligados. | Transação atômica no adaptador oficial, conciliação de inventário e ledger, recuperação real e autenticação de notificações de pagamento. |
| Manipulação de atributos, XP e drop | Verificações em Lua de laboratório e limites de categorias. | A integração não está instalada. Validar os comandos ativos em conta sem privilégios. |
| Pacotes e velocidade | O isolamento local reduz a superfície de rede. | Validação interna dos executáveis e capacidade antitrapaça da edição FREE sem comprovação. Não há agente invasivo ou testes de exploração. |

## Prioridades antes de qualquer abertura

Nos dois mundos, CommandMoneySwitch e CommandChangeSwitch valem 0. CommandMakeSwitch e CommandSetMoneySwitch seguem em 1. CommandMakeGameMasterLevel vale 0. O valor isolado não comprova que qualquer conta consegue executar o comando. O risco impede promover a configuração para acesso externo. O perfil em `Hard/Nucleo/Homologacao` permanece fora do jogo. Revisar o despacho real, negar comandos de criação e moeda para jogadores e comprovar o resultado em contas isoladas.

Tratar backups, conteúdo de chamados, arquivos locais de autorização e logs do emulador como material privado. Distribuir somente o pacote de cliente revisado. Não colocar a raiz do projeto em um servidor web. O ensaio de permissões está em [Testes](TESTES.md).
