# MU B9 Hard · Entrega local de 22/12/2026

> Para o estado mais recente do VIP, do portal e da Arena, consulte a [atualização de 22/12](ENTREGA_VIP_ARENA.md).

**Servidor local ligado na conferência das 08h31.** SQL e dois mundos responderam. A entrada pelo cliente foi confirmada pelo jogador antes desta rodada. As verificações atuais usaram os processos, os registros do emulador e o laboratório. Mantive o cliente fechado e preservei as contas.

## Jogar e encerrar

1. Abra **Jogar MU.cmd** na pasta do projeto. Com o servidor ligado, o atalho verifica o ambiente e abre o cliente. Para abrir só o servidor, use **Scripts/Iniciar-MU.cmd**. Evite iniciar outra cópia pelo Server Manager.
2. Para cadastro e painel, abra **Portal MU.cmd**. O portal aceita somente este PC e escolhe uma porta local a cada inicialização. Ele encerra após 45 minutos sem uso. O atalho recupera a instância em execução ou inicia outra quando necessário.
3. No mundo normal, use `/participar desafio`. A rodada começa aos 12 minutos de cada hora e dura até o minuto 42 ou até o primeiro acerto. Envie `/participar resposta` seguido da sua resposta. Cada conta tem uma tentativa. Escolhi uma medalha no portal como prêmio. A grade alterna quiz, cálculo e palavra embaralhada no horário de Brasília. Veja **Medalhas** e **Rankings → Desafios**.
4. Para medir o treino, use `/treino iniciar` e depois `/treino medir`. O saldo líquido de Zen inclui gastos. Ao mudar de mapa ou nível, renove a referência. `/joias espaco` consulta a capacidade da mochila.
5. Para desligar, saia do jogo, feche o launcher e confira os contadores. Se o Server Manager estiver aberto, desative o reinício automático e feche o gerenciador. Use **Desligar MU.cmd** e confirme as janelas. A parada respeita a ordem inversa de inicialização e deixa o SQL ligado. O portal tem um botão próprio para encerrar.

A checagem de parada confere o título dos mundos e consulta sessões, lojas e ataques offline. Ela interrompe a sequência se identificar atividade ou falha na leitura. Validei a conferência sem fechar processos e simulei cinco estados de janela. A parada completa dos sete processos fica por testar.

## Configuração e evidências

| Recurso | Resultado |
|---|---|
| Servidor e cliente | MUDevs FREE Season 20.2-3. Mantive o cliente que já entrou no mapa e os arquivos de conexão existentes |
| SQL | SQL Server 2022 Express x64 16.0.1000.6, instância padrão. ODBC Driver 17 x64, autenticação Windows e memória compartilhada em `lpc:(local)`. MuOnline e BattleCore acessíveis |
| Ordem e escutas | DataServer TCP 55960, EXDataServer TCP 55981, JoinServer TCP 55970 e 55557, ConnectServer TCP 44405 e UDP 55557, ChatServer TCP 55980, GameServer TCP 55901 e GameServerCS TCP 55919 |
| Isolamento | Os executáveis escutam em 0.0.0.0. O diagnóstico confirmou os sete bloqueios de entrada externa. Portal em 127.0.0.1. Sem alterações de firewall, roteador, serviços ou configuração administrativa |
| Nível e planos | Teto configurado de 1.700. Free 10×, Ouro 80× e Diamante 320×. AL1 reservado. Sem troca de plano ou mudança nas taxas nesta rodada |
| [Partida final](evidencias/partida-20261222-083133081.json) | Dois mundos prontos. Ambos registraram o módulo Lua. O mundo normal registrou os desafios. Nenhum erro Lua no trecho de partida. O CS registrou o ajuste nativo de Raklion |
| [Mapas](evidencias/mapas-20261222-083133065.json) | Mundo normal com 18.402 de 20.000 monstros e CS com 539 de 7.000 na leitura. Arena com 337 grupos e 3.754 monstros configurados. Zero falhas de posição na Arena, em Swamp of Darkness e em Twisted Karutan |
| [Posições](NASCIMENTOS22.md) | 21 registros individuais corrigidos em 15 mapas. As três prévias finais apontaram zero gravações pendentes. Nenhum dos 21 pontos reincidiu. O último sorteio registrou outras seis falhas de posição no mundo normal, nas combinações mapa/ordem 25/18, 36/10, 38/81, 123/130, 128/207 e 132/188 |
| [Validação](TESTES.md) | 543 verificações Lua na versão instalada, 92 respostas HTTP em homologação, 19 telas em memória e 24 leituras de carga do portal sem falha. O ranking e a agenda responderam no portal local. Extrato e medalhas rejeitaram consultas sem login |

## Alterações aplicadas

- **Personagem.** O módulo aceita orçamento por pesos em `/autostat 2 3 1 4 0`. Para aplicar, o jogador precisa digitar `/autostat confirmar`. A taxa é de 10.000 Zen por atributo alterado e 10 Zen por ponto. A limpeza de PK custa 2.000.000 Zen por nível acima de 3 e exige `/pkclear confirmar`. A proposta vence em 30 segundos. Desativei a limpeza nativa gratuita nos dois mundos. A entrega do comando 8 pelo jogo ao Lua ainda exige prova no cliente. Consulte os [comandos](COMANDOS.md) antes de confirmar qualquer cobrança.
- **Portal.** O [histórico de anúncios](MERCADO_NATIVO.md) mostra preços declarados com adesão do anunciante. Ele não comprova vendas. O [extrato de Zen](OPERADOR_ZEN.md) permite consultar saldos salvos. Medalhas e extrato são privados. O ranking de desafios filtra as vitórias por período e classe e exclui contas administrativas. A agenda passa a se renovar ao primeiro acesso diário pelo atalho. Mantive os horários nativos.
- **Economia.** Atualizei o Atlas e o catálogo de receitas e comandos. Permanecem as diferenças originais entre os mundos em `Wing5RelicMixRate` e `ArtifactSpiderRate`. O catálogo registra 2.921 receitas, 120 mapas, 1.359 spots e 181 NPCs. Nenhum preço de loja ou drop foi modificado.
- **Banco.** As simulações de reset e de movimentação de Zen usaram variáveis de tabela ou tabelas temporárias. Não criei bancos, tabelas permanentes, contas ou backups. A tabela de recibos `dbo.B9ZenRecibo` está ausente. A movimentação real continua bloqueada até autorização específica para criar a tabela e até uma manutenção sem processos do MU.

## Onde ficam os arquivos

| Área | Arquivos e pastas relevantes |
|---|---|
| Perfil e jogo | `Scripts/Perfil-Vip.ps1`, `Hard/Vip/{Consultas.base.lua,Acoes.lua,perfil.json}`, `Hard/Eventos/{Desafios.lua,desafios.json}`, `Hard/Nucleo/Consultas/B9Consultas.lua`, `Data/Scripts/LuaScript/B9Consultas.lua` e o `GameServerInfo - Command.dat` de cada mundo |
| Mapas | XML de `Data/Monster/MonsterSetBase` identificados na [tabela de posições](NASCIMENTOS22.md), `Scripts/Ajustar-Nascimentos.ps1`, `Scripts/Corrigir-Posicoes22.ps1` e `Scripts/Conferir-Partida.ps1` |
| Site | `Hard/Portal` com API, mercado, desafios, extrato, integração e testes. `Hard/Eventos/Exportar-Agenda.ps1`, `agenda.json`, `Scripts/Montar-Portal.ps1`, `Scripts/Portal-Hard.ps1`, `PortalLocal/PortalHard.exe` e `PortalLocal/PortalTeste.exe` |
| Operação | `Hard/Transacoes/OperadorZen*`, `Desligar MU.cmd`, `Scripts/MU-Local.ps1`, `Scripts/Testar-Portal.ps1`, `Scripts/Carga-PortalIsolado.ps1`, `Hard/Nucleo/Testar-Consultas.ps1`, `Hard/Nucleo/Gerar-Catalogos.ps1`, catálogos em `Hard/Nucleo` e `Hard/Economia` |

## Limites da entrega

O [quadro das 54 seções](ENTREGA_HARD.md) separa o que foi implementado do que ainda depende de suporte ou autorização. O reset Hard com cobrança, o reset automático, a custódia de joias e itens, o leilão e a concessão automática de prêmios seguem fora da operação real. Para essas funções faltam garantias de gravação única e recuperação sem duplicar ou perder bens. Os demais eventos personalizados e o passe permanecem em homologação. Também faltam a confirmação da progressão avançada no cliente, os testes com vários jogadores, recuperação por e-mail e acesso externo. O pacote LAN exige uma rede alcançável e os bloqueios atuais impedem conexões de outras casas. O relatório local anterior descreve o [cliente e o ambiente](../RELATORIO-MU-LOCAL.md).
