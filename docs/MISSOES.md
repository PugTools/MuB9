# Missões

**TESTADO em homologação em 17/12/2026. Integração com o jogo BLOQUEADA.** A leitura de `Server season 20.2-3/Data/MuQuest/MUQuest.xml` confirmou 468 índices únicos com `MissionInfo` e `ProgressInfo`. Há 414 linhas com Day 0 e 54 distribuídas pelos códigos 1 a 7. Nenhuma recompensa da instalação foi alterada.

## Objetivos do laboratório

| Ciclo | Objetivo | Regra |
|---|---|---|
| Diário | Completar Blood Castle | Índice 45, níveis 50 a 399 |
| Diário | Caçar na Arena | 25 abates confirmados no mapa 6 |
| Diário | Combinação | Uma combinação elegível confirmada |
| Semanal | Completar Devil Square | Índice 68, níveis 50 a 399 |
| Semanal | Caçar chefes | Uma vitória confirmada |
| Semanal | Participar da guerra de guildas | Uma participação validada |
| Semanal | Comércio | Uma venda concluída válida |
| Mensal | Completar Chaos Castle | Índice 22, níveis 50 a 399 |
| Mensal | Progredir | Um reset concluído |

As periodicidades acima são propostas da homologação. Os três índices do emulador têm Day 0 e RepeatCycle 0 no XML. O código usa o nome e os limites de nível desses registros. Concluir a atividade é necessário no modelo. Entrar no mapa ou apertar um botão não credita a meta. Os ciclos começam à meia-noite de São Paulo, com segunda-feira como primeiro dia da semana e dia 1 como primeiro dia do mês.

Os seis objetivos adicionais são parâmetros de teste em [metas.json](../Hard/Eventos/metas.json). O validador admite somente `ambiente=homologacao` e verifica o mapa contra `Data/Move/MapAttribute.xml`. A escolha de 25 abates na Arena serve à validação de progresso, sujeita a ensaio de duração em jogo. Em `Missoes.cs`, `Concluir` representa uma conclusão já validada. Em `Metas.cs`, `RegistrarFato` recebe observações já confirmadas. Cada conta e recibo pode avançar o progresso uma vez. Um fato pode satisfazer uma missão e uma [conquista](CONQUISTAS.md).

## Como repetir

Da raiz do projeto, use uma nova sessão de Windows PowerShell de 64 bits.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Hard\Eventos\Testar-Missoes.ps1"
```

O teste gera uma pasta exclusiva em `Hard/Eventos/Laboratorio` e um estado isolado em `Hard/Transacoes/Execucoes`, com o mesmo identificador de sessão. Código alterado em 17/12 tem cópia anterior em `Backup/Hard/Eventos-20261217-095045904`. O [resultado](../Hard/Eventos/Laboratorio/Objetivos-a10fc51bd37e49d88cf07f5ba63c59fa/resultado.json) contém 43 verificações iniciais e 221 de metas e entregas. O [manifesto SHA-256](../Hard/Eventos/Laboratorio/Objetivos-a10fc51bd37e49d88cf07f5ba63c59fa/fontes.csv) identifica os 15 arquivos usados.

## Recuperação entre processos

**TESTADO em homologação em 17/12/2026.** O ensaio de 264 verificações usa a fila em memória e reabre o motor de [recompensas](RECOMPENSAS.md). Um ensaio adicional usa o [diário persistente](../Hard/Eventos/DiarioMissoes.cs) para recuperar o próprio progresso, os recibos e as confirmações. Cada execução inicia uma sessão isolada em `Hard/Eventos/Laboratorio/Objetivos-reinicio-<identificador>`. Nenhuma partida real ou banco participa desse segundo ensaio.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Hard\Eventos\Testar-Reinicio.ps1"
```

| Processo | Verificações | Registros aceitos ao fim | O que foi comprovado |
|---|---:|---:|---|
| Início | 34 | 29 | Guardou 24 abates na Arena, objetos de coleção, uma missão, uma confirmação e outra conta |
| Retomada | 14 | 34 | Recuperou progresso parcial e entregas. Apenas um dos 16 envios simultâneos do 25º abate avançou a missão. Houve renovação diária na virada do ano. |
| Conferência | 7 | 34 | Manteve quatro entregas aguardando confirmação, sem repetir a da Arena. Rejeitou uma cópia alterada em memória e a tentativa de recriar a sessão. |

O [resultado das 55 verificações](../Hard/Eventos/Laboratorio/Objetivos-reinicio-6b2c5e8ae90740848065234f5124969f/resultado.json) e o [manifesto de oito arquivos](../Hard/Eventos/Laboratorio/Objetivos-reinicio-6b2c5e8ae90740848065234f5124969f/fontes.csv) se referem a uma execução em três processos distintos. A cópia anterior à alteração documental fica em `Backup/Hard/Objetivos-20261217-145750862`.

### Funcionamento e recuperação

`DiarioMissoes` recebe o caminho da pasta de eventos e o identificador da sessão. Criar uma sessão exige a opção explícita `criar=true`. Para retomar, fornecer o mesmo identificador com `criar=false`, usando o mesmo perfil do Windows. O diário verifica a versão do formato e os hashes de MuQuest, dos mapas e das metas. Uma reconstrução reaplica os fatos aceitos e as confirmações na ordem de gravação. O bloqueio exclusivo cobre leitura, decisão e gravação de cada alteração.

O arquivo `diario.bin` usa proteção de dados do Windows no escopo do usuário atual. A gravação valida os bytes temporários antes de substituir o diário e guarda a versão anterior. Em falha, preservar todos os arquivos da sessão e investigar a divergência de fontes, o perfil Windows e o histórico de saídas já confirmadas. A restauração de uma versão antiga sem conciliação pode reenviar prêmios. A rotina não restaura automaticamente nem elimina cópias.

## Limites operacionais

A persistência local exige reprocessar o histórico no ensaio, preserva uma cópia por escrita e limita o diário protegido a 4 MiB. O modelo serve para validar recuperação e concorrência em pequena escala. Não há proteção contra a substituição deliberada pelo histórico autêntico de uma versão anterior, nem coordenação entre máquinas. A execução testou reaberturas normais. Queda durante a escrita e desconexão real do GameServer permanecem sem validação.

Antes de ligar o jogo, exigir sinais confiáveis de conclusão, autorização de participação, atividade elegível, identidade do participante, armazenamento transacional e conciliação de recibos. O teste de recuperação utiliza comprovantes simulados. É preciso validar a integração com o motor de entrega e o emulador sem duplicações antes de premiar jogadores. O [passe mensal](CALENDARIO_ANUAL.md) permanece separado.
