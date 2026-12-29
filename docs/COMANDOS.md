# Comandos do chat

## Painel do jogador em 29/12

Em **Minha conta → Distribuir pontos**, selecione o personagem e digite um comando de atributo ou preencha os campos. O botão **Ver prévia** substitui a seleção. Confira o valor de Zen e o personagem antes de confirmar. Para gravar pelo site, encerre loja e ataque offline, saia do jogo por dois minutos e atualize a ficha. O servidor recusa pedidos com saldos ou atributos alterados, conta em uso, personagem de outro titular ou atributo acima de 65.000. A distribuição é definitiva. Caso a conexão caia, confira o saldo no painel antes de repetir.

No jogo, use apenas o chat normal. O botão de copiar não executa o comando. Se a mensagem aparecer como texto, confira os pontos antes de usar o painel. O painel aceita as dez grafias de atributos da tabela. Outros comandos continuam exclusivos do jogo.


Este guia descreve os arquivos do perfil Hard de 22/12/2026. O comportamento no cliente depende da geração do perfil, da carga do mundo e da ordem em que o GameServer encaminha os comandos para o Lua. A confirmação em jogo e a persistência depois de reconectar ainda estão pendentes.

**Para consultar sem gastar Zen**, comece com `/ajuda`, `/status`, `/pontos 1000` ou `/resetinfo`. As consultas do módulo são gratuitas e compartilham um intervalo de 1 segundo por personagem. Se uma consulta não responder, aguarde antes de repetir. As ações de distribuição, as confirmações e o pedido de preço de PK compartilham outro intervalo de 1 segundo.

## Pontos e limpeza de PK

### Distribuição direta

**Os comandos abaixo aplicam os pontos imediatamente, sem uma segunda confirmação.** Informe um inteiro de 1 a 65.000. O personagem precisa estar ativo, com pontos e Zen suficientes e fora de uma troca de mapa. O atributo final não pode superar 65.000.

| Atributo | Exemplo curto | Forma equivalente |
|---|---|---|
| Força | `/f 1000` | `/addstr 1000` |
| Agilidade | `/a 1000` | `/addagi 1000` |
| Vitalidade | `/v 1000` | `/addvit 1000` |
| Energia | `/e 1000` | `/addene 1000` |
| Comando, exclusivo do Dark Lord | `/c 1000` | `/addcmd 1000` |

O preço é **10.000 Zen por atributo alterado mais 10 Zen por ponto**. `/pontos` mostra os pontos livres. `/pontos 1000` estima o custo de 20.000 Zen para um único atributo e informa o que falta em pontos e Zen. A consulta não verifica o teto de um atributo específico.

### Distribuição por pesos

1. Digite `/autostat 2 3 1 4 0`. Os cinco pesos seguem a ordem da tabela. Use inteiros entre 0 e 65.000, pelo menos um positivo. Fora do Dark Lord, o último precisa ser zero.
2. Confira a divisão e o preço. Para 1.000 pontos livres, o exemplo propõe 200 em força, 300 em agilidade, 100 em vitalidade e 400 em energia. O custo total é de **50.000 Zen**. Em divisões inexatas, os maiores restos recebem os pontos que sobraram. Empates seguem a ordem dos atributos.
3. Só para gastar os pontos e o Zen, use `/autostat confirmar` após receber a instrução de confirmação. A proposta usa todos os pontos livres uma única vez. Não programa distribuições futuras.

### Limpeza de PK

No módulo Lua, `/pkclear` consulta o preço e `/pkclear confirmar` tenta voltar ao nível 3, zerando a contagem e o tempo de PK. A taxa de 2.000.000 Zen por nível acima de 3 resulta em 2.000.000 no nível 4, 4.000.000 no 5 e 6.000.000 no 6. Até o nível 3 não há limpeza. O módulo rejeita níveis superiores a 6.

**Limpeza nativa desativada.** Os dois mundos carregaram o perfil com `CommandPKClearSwitch = 0`. O módulo passou no teste isolado de preço, confirmação e reversão. Falta confirmar no cliente se o emulador entrega o comando 8 ao Lua com essa chave desligada. Se o preço não aparecer, evite confirmar. A redução natural do tempo de PK é aceita enquanto a proposta está aberta. Um aumento do tempo ou uma alteração de nível ou contagem exige novo cálculo.

### Regras de confirmação

O orçamento de `/pkclear` ou `/autostat` vale por **30 segundos**. Cada personagem mantém uma única proposta. Uma nova proposta substitui a anterior. Sair do mundo ou tentar confirmar consome a pendência. Se não quiser prosseguir, aguarde o vencimento.

A confirmação exige a mesma conta, personagem e classe, os valores envolvidos sem alteração e Zen suficiente na mochila. Feche lojas e trocas, saia do modo offline e espere o personagem estar vivo, fora de teleporte e com a troca de mapa concluída. Se a ficha mudou, peça outra cotação. Em caso de falha, o código tenta restaurar os valores anteriores. Se aparecer aviso de bloqueio, procure a administração antes de repetir.

## Níveis e reset

| Comando | Resultado previsto |
|---|---|
| `/status` | Mostra os níveis normal e Master informados pela API, a soma e os resets. O cálculo não soma pontos da árvore Enhance como níveis. |
| `/resetinfo` | Projeta o próximo reset no nível total 1.700, com 500 pontos acumulados por reset. Mostra o preço da [faixa](RESET.md) e quanto falta em níveis e Zen da mochila. Os dez primeiros custam 1.000.000 Zen cada na projeção. |
| `/reset` | Solicita a previsão e, se a ficha estiver disponível e ativa, indica se as etapas Master e Enhance são reconhecidas pelo jogo. Pode avisar que faltam dados Master ou que há uma atividade em andamento. |
| `/autoreset`, `/reset auto` | Mostram como ativar o automático em **Central Hard → Reset**. Confirme o custo no portal. A execução exige validação e dois minutos desconectado, sem loja ou ataque offline. |
| `/mreset`, `/ereset` | Informam que o reset está desligado. |

Nenhum desses comandos de reset executa a operação ou cobra a projeção no perfil descrito. Os exemplos de reset automático do laboratório pertencem ao [núcleo isolado](../Hard/Nucleo/Progresso.lua).

## Treino e medição

| Exemplo | Como usar |
|---|---|
| `/treino` | Mostra a entrada da Arena, nível 50, 10.000 Zen e o grupo de Ghost perto de X 67, Y 76. A viagem é separada, com `/move Arena`. |
| `/treino auto` | Sugere um grupo acessível pelo nível mínimo e Zen disponível. Prioriza a proximidade entre nível do monstro e do personagem. Em empate prefere a viagem mais barata. |
| `/treino Arena 2` | Procura o segundo grupo da Arena no Atlas. Substitua Arena pelo destino. O índice é opcional e começa em 1. O centro é aproximado e o acesso depende das regras do mapa. |
| `/treino iniciar` | Começa uma medição ou descarta a anterior e estabelece uma nova referência. |
| `/treino medir` | Mostra duração, variação líquida de Zen, projeção por hora, variações de XP normal e Master e, na Arena, abates e chamadas de habilidade recebidas pelo Lua. O último ID indica uma tentativa observada. Não comprova dano. Sem uma referência, inicia a medição. |
| `/treino cancelar` | Apaga a referência desta sessão. |
| `/recompensa` | Consulta abates da Arena na sessão. O aviso aos 25 abates é uma meta de treino sem prêmio. A contagem recomeça ao entrar no mundo. O Gremory Case é consultado no cliente. |

A medição requer uma sessão ativa. O Zen líquido inclui compras, gastos e trocas. A referência expira após 24 horas. Mudanças de mapa, faixa ou contador de resets exigem reinício. Se subir de nível ou a base de XP diminuir, use `/treino iniciar` para voltar a medir XP. As medições e os abates de treino não concedem créditos.

## Joias, baús e lojas

| Exemplo | O que consultar |
|---|---|
| `/zen` | Zen da mochila. |
| `/banco`, `/bau` | Zen e Ruud do personagem. O Zen do baú só aparece quando o baú está carregado e desbloqueado. |
| `/joias` | Contagem devolvida pelo jogo para Chaos, Bless, Soul, Life, Creation, Guardian e Harmony na mochila. Os pacotes, o baú e o Gremory ficam de fora. |
| `/joias espaco` | Quantas casas estão livres e se o jogo informa espaço para uma Bless. Confira as pilhas diretamente na mochila. |
| `/joias painel` | Envia a última [contagem da mochila](BANCO_JOIAS.md) para **Minha conta → Joias** por dez minutos. Atualize a página. O último arquivo local permanece até a próxima publicação. |
| `/mercado` | Orienta sobre o [mural de preços e anúncios](MERCADO_NATIVO.md). Para leilões e compras de joias, abra **Central Hard → Marketplace**. |

Use o baú do jogo para guardar ou retirar bens. As consultas não transferem valores. A configuração das sete joias prevê pilhas de até 50. A forma como a API contabiliza uma pilha ainda requer confirmação no cliente.

## Eventos e desafios

O portal mostra as últimas 168 rodadas da conta em **Medalhas**. O [ranking](ENTREGA_HARD.md) usa o nome do personagem vencedor e permite filtrar por classe, dia, semana e mês. O resultado pode levar até 20 segundos para aparecer. A vitória concede uma medalha no portal. Não há crédito automático de GP ou itens.

- `/eventos` lista os códigos de Blood Castle (`bc`), Devil Square (`ds`), Chaos Castle (`cc`) e Illusion Temple (`it`). `/eventos bc` mostra a agenda de um tipo. `/eventos agora` procura a próxima ocorrência de cada tipo em horário de Brasília.
- `/boss` lista `red`, `golden`, `wizard` e `medusa`. `/boss medusa` consulta a agenda. `/boss agora` mostra os próximos horários previstos, sem informar se o chefe continua vivo.
- `/participar` orienta a entrada. `/participar bc` aceita também `ds`, `cc` e `it` no lugar de `bc`. `/participar agora` consulta a agenda. A inscrição ocorre no jogo.
- `/eventos off` pausa os lembretes do módulo nesta sessão, inclusive os anúncios de desafios. `/eventos on` retoma os avisos. Os avisos nativos são independentes.

### Rodada por hora no mundo normal

A [agenda de desafios](../Hard/Eventos/desafios.json) prevê uma rodada por hora, do minuto 12 até antes do minuto 42, no horário de Brasília. O ciclo começa à meia-noite com quiz, seguido de cálculo à 1h e palavra embaralhada às 2h. Repete a cada três horas. A rodada depende do módulo habilitado e do relógio do servidor.

1. Use `/participar desafio` com o personagem conectado, vivo e sem ataque ou loja offline. Fora da janela, o comando indica a próxima abertura.
2. Para responder, use `/participar resposta 42` ou `/participar resposta palavra`, substituindo o exemplo pela sua resposta. Envie até 16 caracteres contínuos. São aceitos algarismos e letras de A a Z sem acentos. O comando ignora maiúsculas e minúsculas.
3. Cada conta tem **uma tentativa por rodada**, mesmo trocando de personagem. Consultar o enunciado não consome a tentativa. O primeiro acerto encerra a rodada e concede uma medalha no portal. Não há pagamento de Zen, GP ou itens. O histórico local registra a rodada, os identificadores de conta e personagem e se houve acerto.

## Conta e ajuda

| Comando | Conteúdo |
|---|---|
| `/ajuda`, `/ajuda temas` | Lista comandos e assuntos. Experimente `/ajuda pontos` ou substitua o tema por `banco`, `joias`, `mercado`, `recompensa`, `participar`, `reset` ou `treino`. |
| `/vip` | Faixa, número de baús, duração do ataque offline e, para Ouro e Diamante, vencimento quando informado pelo jogo. |
| `/gp` | GP por ciclo da categoria. O saldo fica em **Minha conta** no portal. O ataque e a loja offline não rendem GP no perfil. |
| `/rates`, `/drop`, `/chaos` | Taxas de XP, índices de item e Zen e seis bases de melhoria da faixa. Os índices de drop e os campos de melhoria não garantem uma probabilidade final. |
| `/online` | Entradas menos saídas acompanhadas neste mundo desde a carga do módulo. Pode incluir personagens offline e omitir quem já estava presente ao recarregar. |
| `/ranking` | Indica como escolher modalidade, período e classe no portal. |

## Referência dos comandos nativos

No [perfil VIP](SISTEMA_VIP.md), as faixas oferecidas são Free (AL0), Ouro (AL2) e Diamante (AL3). AL1 fica reservada. A tabela resume a configuração, sujeita às permissões e aos requisitos do mapa.

| Exemplo | Condições |
|---|---|
| `/post Olá` | Nível 6, sem mínimo de resets, 0 Zen, intervalo de 5 segundos. |
| `/Buy Compro joias`, `/Sell Vendo joias` | Nível 6, sem mínimo de resets, 0 Zen, intervalo de 30 segundos. |
| `/move Lorencia` | O destino define a taxa e os requisitos em `Data/Move/Move.txt`. |
| `/offattack` | 500.000 Zen. Até 4 horas no Free, 16 no Ouro e 24 no Diamante. |
| `/offstore` | Loja offline. A taxa ainda requer confirmação. O nome `/offtrade` não consta no registro de linguagem. |
| `/ware` | Seleção de baú. O perfil prevê 1 no Free, 6 no Ouro e 10 no Diamante. A sintaxe de seleção e os índices ainda precisam de confirmação. |
| `/pack`, `/unpack` | Nomes registrados. A sintaxe, o preço e a disponibilidade ainda precisam de confirmação. |
| `/readd` | A opção nativa consta na configuração. Taxa e requisitos ainda precisam de confirmação. |

## Fontes de manutenção

O [gerador de perfil](../Scripts/Perfil-Vip.ps1) combina [consultas e distribuição](../Hard/Vip/Consultas.base.lua), [serviços com confirmação](../Hard/Vip/Acoes.lua), [desafios](../Hard/Eventos/Desafios.lua), [preços](../Hard/regras.json), agenda e Atlas. Para revisar uma alteração, compare o [catálogo de comandos](../Hard/Nucleo/comandos.json) com o perfil gerado e com as permissões dos dois mundos. Antes de receber jogadores, confirme as permissões de GM em conta sem privilégios. Não publique as tabelas de homologação sobre os arquivos ativos.
