# Testes e evidências

## 26/12/2026 · Central

[Operação e ensaios](CENTRAL_HARD.md) com 50 confirmações e 22 recusas ou reversões esperadas em tabelas temporárias. As 120 respostas HTTP e 42 telas e estados incluem a Central. A partida registrada em `evidencias/partida-20261226-120613010.json` confirmou os dois mundos, zero erros Lua e duas falhas de posição fora da Arena, mapa 1 ordem 154 classe 13 e mapa 28 ordem 10 classe 263.

## 26/12/2026

[Resumo de execução e limites](ENTREGA_26.md). Foram validadas 115 respostas HTTP, 34 telas e estados, 12 consultas por metadados e o isolamento de pedidos protegidos em diretório temporário. O ensaio VIP em SQL usou 23 casos de laboratório. O segundo lote de reset validou 240 combinações, nove recusas, duas reversões e repetição de pedido. O operador de Zen preservou o total de 9.000 Zen nos dois recibos fictícios e recusou nove cenários. O cadastro real não foi usado.

A partida foi registrada em `evidencias/partida-20261226-000152403.json` e `evidencias/mapas-20261226-000154527.json`. Em dez partidas, seis dos dez pontos com falha no mundo normal da partida atual já haviam aparecido uma vez. São as combinações de mapa, ordem e classe `2/294/20`, `36/10/331`, `123/147/816`, `131/258/846`, `132/189/859` e `136/72/896`. No CS ocorreu `34/63/311`. Não foram deslocados centros com base apenas no sorteio desta partida. A rotina do portal leu os dois intervalos de fila do monitor. Ainda falta a medição durante o uso da magia.

## 22/12/2026

Os resultados da [entrega](ENTREGA22.md) distinguem o teste do código, a inicialização e o uso pelo jogador. Nenhuma conta de jogo foi movimentada durante as verificações.

| Verificação | Resultado |
|---|---|
| Prévia e Lua instalado | 543 verificações em cada execução, Lua 5.4.4 e ScriptCore do pacote. Preços, confirmações, recusa de repetição, falha de sincronização e reversão em memória |
| Portal de homologação | 92 respostas HTTP. O login e os dados de conta são simulados. O ranking usa SELECT. Conferidos os períodos, a classe e a proteção das consultas de medalhas e extrato |
| Interface em memória | 19 telas, 15 classes e 32 limites de reset |
| [Carga isolada](evidencias/carga-portal-20261222.json) | 24 leituras, 4 clientes simultâneos no máximo e zero falhas. Mediana 22,58 ms e P95 69,79 ms. JavaScript, CSS e catálogo de comandos |
| Reset em variáveis de tabela | 16 faixas, 32 créditos fictícios, 7 recusas e 32 repetições sem nova cobrança. Falha induzida verificada |
| Operador de Zen em tempdb | 2 recibos fictícios, 9 recusas, repetição sem nova cobrança e reversão. Total de 9.000 Zen preservado |
| Agenda | 7.219 horários nativos exportados. A segunda execução do mesmo dia preservou a data de escrita |
| Portal local | SQL e dois mundos ativos. Ranking, agenda e comandos responderam HTTP 200. Medalhas e extrato sem sessão responderam HTTP 401 |

O ensaio de carga cobre três rotas do portal. O teste de concorrência entre jogadores segue pendente.

## Atualização da tarde de 21/12/2026

| Verificação | Resultado |
|---|---|
| Perfil em prévia e módulo instalado | 412 verificações Lua em cada execução. Arquivo de joias simulado em memória |
| Portal de laboratório | 82 respostas HTTP. Sessões em memória. Checagens de validade, formato da contagem, mapas em carga e datas do ciclo |
| Esquema | Oito consultas descritas pelo SQL, incluindo leitura de joias, metas e castelo |
| Interface | 15 renderizações em memória, 15 classes e 32 limites de faixas |
| [Registro isolado de reset](RESET_ISOLADO.md) | 16 faixas, 32 casos válidos, sete recusas, repetição idempotente e falha induzida |
| [Mundos](evidencias/partida-20261221-154211560.json) | Ambos prontos, sem reincidências nem erros do módulo Lua. Cinco falhas de posicionamento fora da [Arena](evidencias/mapas-20261221-154211930.json) |
| Portal em execução | SQL, mundo normal e CS detectados. Endereço limitado a 127.0.0.1. As duas páginas privadas exigiram sessão com HTTP 401 nas consultas anônimas |

As verificações não incluíram login automatizado nem alteração de contas reais. A confirmação de login pelo jogador é anterior a este reinício. A gravação do resumo de joias pelo Lua do jogo, sua leitura autenticada e a comparação com uma pilha real continuam pendentes.

## Versão de 21/12/2026

[Fechamento e evidências](FECHAMENTO_HARD.md). O operador autorizou testes isolados e partida local, mantendo todas as contas reais fora das operações de escrita. A bateria cobre o módulo instalado em Lua 5.4.4, o núcleo de progressão, as rotinas VIP, o portal local, o agendador e a economia de laboratório. O [teste de interface](../Hard/Portal/Testar-Interface.cjs) usa componentes em memória, sem navegador real. O [teste de esquema](../Hard/Portal/Testar-Esquema.ps1) pede ao SQL a descrição das colunas das consultas de leitura. O gerador de relatórios passou no modo `-Isolado` após corrigir quatro expressões de leitura no PowerShell 5.1.

## Versão de 20/12/2026

**PENDENTE por orientação do usuário.** Esta etapa gerou o perfil Lua, os catálogos e o executável local do portal sem novas cópias de segurança nem testes. Não houve inicialização do servidor ou do cliente nesta rodada. Resultados de versões anteriores não abrangem a [entrega de 20/12](ENTREGA_HARD.md).

## Evidências de 17 e 18/12/2026

## Rodada de 17/12

## No computador do servidor

- Partida pelos scripts locais e nova carga apenas do mundo normal com zero jogadores, lojas e ataques offline. ODBC x64, MuOnline, BattleCore, entradas de rede, sete processos e sockets conferidos. JoinServer registrou o mundo na porta 55901 às 09h57min01. [Conferência dos três mapas](evidencias/mapas-20261217-100017162.json) aprovada, incluindo preservação de atributos, centros públicos da Arena e resposta do DataServer. Restaram 16 erros de localização em outros mapas.
- O portal real respondeu com jogo e SQL ativos e teste desativado. Foram consultadas as classificações por SELECT. A transferência por HTTP local de cada arquivo foi lida em memória, sem nova cópia em disco. Tamanho e SHA-256 coincidiram com os manifestos em Distribuicao.

| Pacote | Bytes | SHA-256 |
|---|---:|---|
| Cliente | 2.114.325.916 | C4A91970CB6002C9537B3A9B716189D3252EC1E649F62AE0FACE32D92ADC221D |
| Patch | 172.894 | 07FD58D2067E574619F2F0DA64B7F857CC7B2D29BECE0CFA82647DC49464EA9C |

- Chrome em larguras de 1.366 e 375 pixels, 25 rotas por largura. Busca, sobreposição, zoom e retorno à chegada testados. [Visualização em computador](evidencias/arena-1366.png) e [celular](evidencias/arena-375.png).
- Monitor em leitura única detectou serviços parados e, em outra leitura, os sete processos ativos. A passagem entre dias com o monitor contínuo fica pendente.

## Homologação separada das contas reais

| Escopo | Execução e resultado |
|---|---|
| Login, painel, controle de acesso e suporte | [Testar-Portal.ps1](../Scripts/Testar-Portal.ps1) validou 56 respostas, inclusive limite de cadastro, duplicata, Origin, chave da página, autorização de uso único, publicação, histórico, encerramento do chamado e saída. Registro e login efêmeros, rankings e totais com SELECT. [Painel em navegador](evidencias/painel-homologacao-20261217-100029288.json) aprovado em duas larguras. |
| Progressão e comandos | [Testar-Nucleo.ps1](../Hard/Nucleo/Testar-Nucleo.ps1) com 384 verificações Lua e 32 linhas das duas convenções de reset. Nenhum perfil copiado para o jogo. |
| Agenda | [Execução](../Hard/Eventos/Laboratorio/Execucao-968083336f4047978e1ae7812ff234c5/resultado.json) com 161 verificações, 7.210 ocorrências de 22 eventos em dezembro e janeiro. Horários representam configuração. |
| Missões e conquistas | [264 verificações](../Hard/Eventos/Laboratorio/Objetivos-a10fc51bd37e49d88cf07f5ba63c59fa/resultado.json), incluindo reenvio e corrida por entrega. |
| Mercado, bancos, VIP, guilda e prêmios | [115 verificações](../Hard/Transacoes/Execucoes/teste-7f0be8bae9d14985a8403d5f0066b6dc/resultado.txt) de regras e armazenamento local. |
| Zen, drop e combinações | [Resumo](../Hard/Economia/Execucoes/20261217-095904467/resumo.json) com 24 projeções de saldo, 12 cenários estatísticos e limites da fórmula Chaos. Hipóteses descritas em [Economia](ECONOMIA.md). |

Não somar essas contagens como cobertura de produção. O cadastro original foi preservado. Sem nova gravação de conta real, recuperação completa de bancos, testes de carga, autenticação de personagem ou combate manual nessa rodada. A comparação de logs depende de uma inicialização completa. Reexecutar após alterações de emulador ou terreno.

## Backup

Em 17/12 a rotina confirmou os dois bancos por VERIFYONLY com checksum e 1.326 entradas por hash. O monitor observou o marcador diário enquanto os sete processos estavam ativos. Uma leitura de CPU ficou indisponível nessa rodada. Foi acrescentada uma fonte secundária por Win32_Processor em caso de falha do contador principal.

## Partida de 17/12/2026 às 20h09

- **Servidor em execução**. A [leitura de partida](evidencias/partida-20261217-200951566.json) conferiu nos dois mundos os pares de sockets locais com JoinServer e DataServer, o registro das portas de jogo, o idioma, as configurações de comandos e o módulo Lua. JoinServer registrou MuDevs às 20h09min16 e GameServerCS às 20h09min23. Monitor às 20h09min53 com sete de sete processos e ambos os bancos online.
- **Mapas**. [Conferência do mundo](evidencias/mapas-20261217-200953487.json) sem erros em Arena, Swamp of Darkness e Twisted Karutan. Nenhuma das 12 posições tratadas voltou a falhar nesta partida. Foram registrados outros 15 erros de posição no GS e 46 no GSCS. Consulte [Crywolf](../Ajustes/Arena/Crywolf/DIAGNOSTICO.md) e [caixas](DROP.md).
- **Chat**. 167 verificações do script instalado com Lua 5.4.4 e estado de jogador simulado. Testes de não interceptação dos comandos anteriores, consultas, parâmetros, temporização e quatro faixas. Conferência dos índices de dois mundos, preços e oito horários de evento ou invasão. O primeiro registro de uma consulta real por comando e o recebimento no cliente ainda precisam de validação.
- **Agendamento**. [Rodada de revisão](../Hard/Eventos/Laboratorio/Execucao-052d9b591226404e9176d4e082a3c757/resultado.json) com 161 testes, 11 grades conferidas e 7.219 ocorrências nativas. Às 20h09 o log do GSCS calculou os próximos inícios de Devil Square em 20 min, Chaos Castle em 50 e Blood Castle em 110. Ambos os mundos registraram 180 min até Boss Battle. O cálculo de horário não garante premiação.
- **Objetivos**. [55 verificações em três processos](../Hard/Eventos/Laboratorio/Objetivos-reinicio-6b2c5e8ae90740848065234f5124969f/resultado.json) de persistência e retomada. Sem acesso ao jogo, SQL ou entrega de prêmio.
- **Portal**. Homologação com 56 respostas HTTP esperadas. Histórico com 11 amostras sintéticas, quatro resultados diários válidos, 31 verificações em JavaScript e um dia de dados reais. Na versão real, jogo e SQL ativos, teste desligado, 29 comandos, horários consultados e resposta 401 na tentativa de abrir a área administrativa sem sessão.
- **Integridade**. `Backup/Hard/20261217-200816-297` contém o manifesto confirmado dos 1.347 arquivos anteriores à partida. MuOnline e BattleCore foram verificados com COPY_ONLY, CHECKSUM e VERIFYONLY. A revisão do script de conferência posterior à partida passou a usar leitura compartilhada dos logs abertos. Nenhuma restauração nem criação de banco.

## VIP, chat e partida de 18/12/2026

- **Instalação real** — [Os dois mundos](evidencias/partida-20261218-020346612.json) registraram idioma e consultas Lua, conexão com o JoinServer e DataServer, sem falhas registradas das consultas. O relatório é anterior ao primeiro uso dos comandos na nova partida. [Mapas](evidencias/mapas-20261218-020348481.json) com 18.399 de 20.000 posições ocupadas. Nenhuma falha em 6, 122 e 142. Outros pontos somaram 9 falhas no mundo normal e 46 no CS. Nenhuma das 12 correções anteriores reincidiu.
- **Integridade** — O backup de partida `Backup/Hard/20261218-020237-025` conferiu 1.374 arquivos e os dois bancos por COPY_ONLY, CHECKSUM e VERIFYONLY. Sem restaurar ou criar bancos.
- **Operador VIP** — [103 verificações](../Hard/Transacoes/Execucoes/VipLocal-89599c84d1b545ab980b069a40c35eab/resultado.json), incluindo 18 combinações de prazo com variável de tabela SQL. Credenciais e contas reais não foram usadas para conceder dias. As assinaturas de duas rotinas foram conferidas por hash. Teste de login repetido inclusive com linha bloqueada e recusa de troca para plano inferior durante vigência em dados sintéticos.
- **Vigência em laboratório** — [50 verificações em nove processos](../Hard/Transacoes/Execucoes/f9db004b41544b6fb80c9fbadace8958/LEIA-ME.md), com uma única confirmação e um único débito de GP em corrida de três processos. [115 verificações de regressão](../Hard/Transacoes/Execucoes/teste-a96e1b0917cb431883674e119898f70f/resultado.txt).
- **Chat e eventos** — 222 verificações de Lua com o módulo instalado e jogador sintético. Conferência do valor por categoria, validade, metas de nível e Zen, pontos, contador extremo, entrada inválida e comandos originais. [161 testes de agenda](../Hard/Eventos/Laboratorio/Execucao-1f7fede049c54120b765fe474b296702/resultado.json) para 11 grades, com 7.219 ocorrências nativas.
- **Portal** — [58 respostas HTTP](../Scripts/Testar-Portal.ps1) em homologação. Em JavaScript com DOM simulado, 132 verificações de VIP com as respostas públicas de regras, incluindo os 25 pares de planos. Mais 649 verificações da projeção de personagem, das quatro faixas e dos limites de preço. O navegador automatizado não pôde abrir para a revisão visual nesta rodada. Na instância local foram confirmados jogo e SQL ativos, modo de teste desativado, quatro correspondências de conta, cinco planos públicos, compras desligadas e 401 em administração sem sessão.
- **Pendente** — Primeiro uso destas consultas no cliente após a carga, concessão em conta de teste autorizada, reconexão, efeito real sobre XP, baús e duração do farm. O reset Hard permanece apenas uma estimativa.
