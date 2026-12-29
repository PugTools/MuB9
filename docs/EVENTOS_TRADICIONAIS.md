# Eventos nativos

## Lembretes no chat em 20/12

A rotina `OnTimerThread` do [modelo Lua](../Hard/Vip/Consultas.base.lua) entrega avisos aos personagens acompanhados no mundo atual. As antecedências de 15, 5 e 1 minuto vêm do campo `avisos` em `Hard/Eventos/calendario.json`. A grade de horários vem exclusivamente de `Hard/Eventos/agenda.json`. O gerador compara as fontes instaladas com `fontes.json`. Se o calendário ou o Atlas mudar, sincronize os catálogos e gere o perfil de chat durante a próxima manutenção.

São elegíveis Blood Castle, Devil Square, Chaos Castle, Illusion Temple, Red Dragon, Golden, White Wizard, Medusa, Moss, Boss Battle, Crywolf e Arca Battle. Os quatro primeiros já têm campos nativos 5 e 1. A rotina suplementar omite esses valores para esses eventos e o aviso de 5 para Boss Battle. Ainda é preciso observar o significado exato de WarningTime e NotifyTime no cliente.

O relógio local precisa coincidir com UTC−3 e a biblioteca de horário precisa estar exposta ao Lua. Sem essas condições a rotina suspende os lembretes. A primeira janela após a carga é ignorada. Um minuto já processado no mundo não dispara de novo na mesma execução. Os avisos do mesmo minuto são agrupados. O jogador pode silenciar as mensagens B9 da sessão com `/eventos off`. Não há disparo do evento pelo Lua, bônus econômico ou entrega de prêmio. A sincronização na troca de mundo ainda precisa de observação.

**TESTADO em arquivos em 17/12/2026.** A [agenda instalada](../Hard/Eventos/agenda.json) registra 22 tipos e 7.219 ocorrências em dezembro de 2026 e janeiro de 2027. A [agenda de laboratório](../Hard/Eventos/Modelo/agenda.json) registra 23 e 7.174. O [teste](../Hard/Eventos/Laboratorio/Execucao-052d9b591226404e9176d4e082a3c757/resultado.json) confere 11 grades, 17 fontes por agenda, a integridade dos nove arquivos e 161 verificações do agendador. Os horários indicam programação. Abertura e premiação exigem confirmação no jogo.

O exportador lê `GameServer*/DATA/GameServerInfo - Path.dat` e `Event.dat`, segue os arquivos de `Data/Event` e informa o responsável GS ou GSCS. Quando ambos têm a opção ativa, a agenda combina os nomes em uma ocorrência. Conferir separadamente a execução de cada servidor.

| Evento | Configuração atual | Modelo isolado |
|---|---|---|
| Blood Castle | GSCS, 12 janelas por dia nas horas pares. 15 min, 10 jogadores, capa | Horas pares |
| Devil Square | GSCS, 00h30 e a cada 2 h, 20 min, 15 jogadores | A cada 2 h desde 00h30 |
| Chaos Castle | GSCS, horas ímpares, 10 min, mínimo 1 | Horas ímpares |
| Illusion Temple | GSCS, a cada 4 h desde 01h30, 15 min, mínimo 2 | Preservado. Checar Renewal e League |
| Golden e Red Dragon | GS, a cada 4 h, minutos 25 e 15 | Preservados |
| White Wizard | GS, a cada 6 h desde 00h50 | A cada 6 h desde 00h50 |
| Medusa | GS, 09h40 e 21h40 | 09h40 e 21h40 |
| Boss Battle | GS e GSCS, 11h10 e 23h10, nível mínimo 800, até 6 | 11h10 e 23h10. As opções incluem Illusion of Kundun e Medusa. Sem garantia de chefe específico |
| Moss Merchant | GS, 02h, 08h, 14h e 20h, 120 min | Preservado |
| Castle Deep | GSCS, 04h, 12h e 20h | Preservado |
| Crywolf | GSCS, quarta e sábado às 20h30 pela convenção de dia do exportador | Preservado |
| Arca Battle | Ambos, sexta às 10h45 | Sexta às 10h45 |
| Tormented Square Battle | GSCS, 11h24, 17h25, 18h05 e 22h30 | Preservado |
| Happy Hour | Ambos, 21h por 60 min, +10% XP normal e Master e bônus Excellent por AL | Segunda e domingo para XP, sob validação |

## Regras que precisam do jogo

Doppelganger, Imperial Guardian e Labyrinth têm chaves habilitadas no GSCS. A variante TormentedSquare.xml tem fases próprias. ChaosCastleSurvival.dat separa classificatórias, semifinais e final. Não tratar as variantes como uma repetição simples. Em MuCastleData.dat há ciclo de sete dias e transições no dia 6 às 20h e 22h. Sem ancorar o ciclo no estado real do castelo, domingo às 20h fica **PENDENTE**.

O modelo em `Hard/Eventos/Modelo` contém BloodCastle, DevilSquare, ChaosCastle, InvasionManager, BossBattleEvent, ArcaBattle, BonusManager, English.xml e BattlePass. Os avisos 990 e 991 referenciados por BonusManager.dat foram incluídos no idioma do jogo em português. Sete atributos Text têm tags literais de cor com sinal de menor que no formato do pacote. O teste normaliza esse sinal só em memória e valida a presença dos avisos. A verificação cobre o modelo e a instalação.

Antes de adotar os bônus do modelo, revisar a substituição da Happy Hour de Excellent, a correspondência dos dias do BonusManager e as chaves ativas nos dois processos. Não somar o bônus desse arquivo ao do simulador. Validar uma sessão de cada evento, com e sem participantes, e registrar resultados por servidor.

Para atualizar a consulta local após mudanças, preservar agenda.json e fontes.json e executar `Hard/Eventos/Exportar-Agenda.ps1`. A opção `-Modelo` atualiza apenas os arquivos equivalentes da pasta de homologação. A exportação considera o mês corrente e o seguinte.

## Alterações em uso

Foram instalados os horários de BloodCastle.dat, DevilSquare.dat, ChaosCastle.dat, InvasionManager.xml, BossBattleEvent.xml e ArcaBattle.xml. O horário final de Underworld passou para 20h05 e o de Red Dragon para 20h15. Comparação das seções restantes e dos demais nós XML confirmou que níveis, recompensas e requisitos foram preservados. O [manifesto de implantação](../Hard/Eventos/implantado.csv) separa a referência da distribuição e o perfil atual. BonusManager.dat e BattlePass.xml permanecem como antes. Não há garantia de avisos globais em todos os minutos pedidos. Os horários de um chefe específico dependem do sorteio do evento.
