# MU B9 Hard em 26/12/2026

A [entrega de 26/12](ENTREGA_26.md) inclui o registro de Zen, o monitor de fila e os históricos do Pix. Confira também o [guia dos novos pedidos](PIX.md).

Veja a [entrega de 22/12](ENTREGA22.md) e o [histórico de 21/12](FECHAMENTO_HARD.md) para evidências e restrições por recurso. A matriz acompanha o [Projeto Master](PROJETO_MASTER.md), a [compatibilidade](COMPATIBILIDADE.md) e o [roteiro](ROADMAP.md). Os testes desta rodada usam dados sintéticos, metadados do SQL e leituras locais. O jogador confirmou o login na versão anterior. As atualizações de 22/12 preservaram as contas. O login após a última partida continua sem comprovação.

## Onde encontrar as alterações

- **Portal MU.cmd** abre o site local. A página de cadastro continua em `/cadastro`. Os atalhos abaixo são o final do endereço desse portal, cuja porta o Windows escolhe.
- **Guias → Itens e lojas** permite procurar por nome em português, nome original ou código do editor. O cajado da captura aparece em `#itens/5-151`. A opção **Comparar com meu personagem** abre `#planejar/5-151`. Escolha quem vai usar o item. A prévia calcula a diferença entre os requisitos básicos e os valores salvos. O botão de preenchimento só altera a simulação. Consulte os [itens](ITENS.md) e o [planejador](PLANEJAR.md).
- **Meu painel** reúne [objetivos de GP](METAS_CONTA.md), [joias da mochila](BANCO_JOIAS.md), [progresso](PROGRESSO_CONTA.md), atributos, [baús, lojas e indicações](CARTEIRA_INDICACOES.md), [sessões](SEGURANCA_CONTA.md) e atendimento. O jogador pode acompanhar a conversa, responder e ler o histórico encerrado. Uma resposta concorrente exige atualizar a conversa.
- **Eventos** mantém a agenda instalada ao lado do [calendário](CAMPANHAS_PORTAL.md) e das [atividades previstas](ATIVIDADES_PORTAL.md). A agenda indica previsão de abertura. O cliente e os avisos do mundo confirmam a entrada.
- **Administração → Conteúdo** permite editar notícias, atualizações, manutenção, comunicados, perguntas frequentes e destaques. O destaque público mais recente ocupa a capa. Rascunhos ficam fora do site público. O histórico administrativo registra as versões. **Operação** abre [processos e indicadores econômicos](OPERACAO_HARD.md) para um operador com sessão autorizada.
- **Chat** usa o [módulo Lua](COMANDOS.md). Experimente `/treino auto`, `/treino Arena 2`, `/pontos 1000`, `/ajuda temas`, `/eventos agora` e `/boss agora`. As consultas são gratuitas. A distribuição de pontos tem custo e exige um comando separado.

- **Desafios** em `#eventos`, `#medalhas` e `#ranking/desafios/semana`. O primeiro acerto no mundo normal ganha uma medalha. A semana começa na segunda-feira.
- **Economia** em `#extratozen` e `#mercado/historico`. O extrato mostra os saldos salvos e informa a situação do registro de recibos. O histórico de preços usa apenas anúncios com autorização do anunciante.

## Posição das 54 seções

| Seções | Entrega e situação | Condição restante |
|---|---|---|
| 1 a 5 | IMPLEMENTADOS inventário, [auditoria](AUDITORIA_SERVIDOR.md) e [referências](BENCHMARK.md). A identificação dos arquivos é MUDevs FREE 20.2-3. | Os cabeçalhos de componentes antigos da própria distribuição continuam identificados. |
| 6 e 7 | IMPLEMENTADOS limite configurado de 1.700, 15 famílias, etapas e referências de habilidades. | PENDENTE comprovar evolução até a quinta classe em cada família. |
| 8 | IMPLEMENTADAS faixas, custo seguinte, [prévia por personagem](RESET_CONTA.md) e projeção de 500 pontos. [Gravação simulada](RESET_ISOLADO.md) testada nas 16 faixas e nas 15 famílias com reversão após falhas. Os resets gratuitos continuam desativados. | IMPLEMENTADOS agendamento manual e automático na [Central Hard](CENTRAL_HARD.md). A transação depende de comprovação de compatibilidade do estado no nível inicial. |
| 9 e 10 | IMPLEMENTADOS cinco atalhos, custos, treino, participação, agenda, saldos, contagem de Arena, medição por hora, /autostat por pesos e limpeza de PK com confirmação. | PENDENTES uso no cliente, limite, sincronização e reconexão. O catálogo identifica separadamente os comandos sem operação comprovada. |
| 11 | IMPLEMENTADOS Free, Ouro e Diamante conforme a escolha final. AL1 reservada. Histórico Pix por titular e painel de pedidos para o operador. | PENDENTES prova dos ganhos por abate e atualização de validade durante uma sessão. Pagamentos desligados. |
| 12 a 16 | IMPLEMENTADOS parâmetros de Zen, preços de viagem, melhorias +10 a +15, catálogos, leituras de baú, espaço de mochila, extrato e simulações econômicas. TESTADO [operador de Zen](OPERADOR_ZEN.md) em tabelas temporárias. | PENDENTES fórmula de queda e medição de ganhos. Tabela de recibos instalada vazia. Movimentações reais dependem de autorização. Custódia de joias pelo Gremory sujeita à validação de cada unidade. Efeito temporário das receitas pendente. |
| 17 a 21 | IMPLEMENTADOS horários nativos, lembretes, calendário de referência, atualização diária da agenda ao abrir o portal, quiz, cálculo, palavras e central de atividades. | PENDENTES confirmação dos avisos, disparos e conflitos. Os outros eventos personalizados e bônus de laboratório continuam fora da operação. |
| 22 a 26 | IMPLEMENTADAS consultas de objetivos, períodos, Gremory, moedas, passe, competição, Gens e guilda. | IMPLEMENTADOS emissão pelo operador e resgate de GP. Premiação automática por evento pendente. A [apuração](PREMIOS_OPERACAO.md) apenas relata candidatos. O passe premium continua desabilitado. |
| 27 a 29 | IMPLEMENTADOS código individual, registro de indicação e apuração de resets e caça após o vínculo, [mural das lojas pessoais](MERCADO_NATIVO.md), histórico de preços anunciados, taxas simuladas e rankings por fontes disponíveis, incluindo medalhas por período e classe. | PENDENTES prova de atividade, entrega única e classificação das modalidades sem fonte. Venda direta e leilões instalados para lotes na Central. Falta validar o ciclo no cliente. |
| 30 a 34 | IMPLEMENTADOS portal local, sessão, cadastro preservado, [troca de senha em manutenção](SENHA_CONTA.md), destaques, informações e downloads disponíveis no computador. | PENDENTES acesso externo, canal oficial de comunicação, recuperação por e-mail e teste real da troca de senha. O pacote LAN é para rede local. |
| 35 a 41 | IMPLEMENTADOS guias, comandos, calculadoras, calendário, loja de NPCs, ofertas de Ruud, Atlas e comparação de planos. | PENDENTES condições de acesso e preços exibidos no cliente. |
| 42 a 44 | IMPLEMENTADOS painel pessoal, extrato de Zen, medalhas, alertas, sessões, planejador de atributos e suporte com conversa. | PENDENTES históricos que o jogo não salva e autoatendimento que depende de integração com a conta. |
| 45 a 49 | IMPLEMENTADOS autorização temporária, leitura de serviços e estoques, histórico de Zen, resumo diário de recibos, alertas e histórico da fila do mundo normal. | PENDENTES fluxo monetário por origem e destino, publicação e monitoramento contínuo. Restauração em novos bancos fora da autorização. |
| 50 a 54 | IMPLEMENTADOS documentação e controle de execução. TESTADAS as rotinas isoladas de 22/12 e 26/12 e a carga local do portal. | PENDENTES os comandos no cliente, a progressão completa e a carga simultânea do jogo. Manter recursos incompletos fora da operação pública. |

## Histórico da rodada de 20/12

- O [gerador de perfil](../Scripts/Perfil-Vip.ps1) passou a compor os spots do Atlas e os horários do jogo no [modelo de chat](../Hard/Vip/Consultas.base.lua). Atualizou as cópias de `B9Consultas.lua` em `Hard/Nucleo/Consultas` e `Server season 20.2-3/Data/Scripts/LuaScript`, junto de `Hard/Vip/perfil.json`. O [gerador dos catálogos](../Hard/Nucleo/Gerar-Catalogos.ps1) republicou as classes, missões e comandos. A atualização do perfil usou as opções `-SemBackup -AdiarTestes`.
- O portal compõe a interface de [hard.js](../Hard/Portal/hard.js) com os módulos em `Hard/Portal`. A [API](../Hard/Portal/Api.cs) realiza a autorização e a consulta das fontes. O [perfil](../Hard/Vip/Perfil.cs) compara os custos de atributos com o Lua em disco. O [montador](../Scripts/Montar-Portal.ps1) compilou `PortalLocal/PortalHard.exe` sem criar outra cópia. Mantenha os arquivos de interface junto do projeto.
- Sem DDL, gravação SQL, concessão de plano, mudança de inventário, geração de código para uma conta real, publicação, instalação administrativa ou alteração de portas. O gerador de perfil usou a proteção de manutenção por leitura do SQL. Os processos do jogo e o portal não foram iniciados para esta entrega.

## Provas pelo cliente que ainda exigem uma sessão de jogo

O [manual de operação](MANUAL_ADMINISTRADOR.md) contém partida e desligamento. Use uma única forma de inicialização. As prioridades são acompanhar a troca de mapa e o aviso de evento, conferir os atributos ao reconectar e validar o isolamento entre contas do portal. Mantenha as regras de rede e a decisão de não criar bancos adicionais.
