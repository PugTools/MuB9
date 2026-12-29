# Conquistas

**TESTADO em homologação. Ativação no jogo BLOQUEADA.** Há 15 marcos em 11 categorias. As quantidades são parâmetros do laboratório de 17/12/2026. Os níveis e a quinta classe acompanham a progressão da build. O crédito das demais metas exige confirmação confiável da atividade.

| Categoria | Critério ensaiado | Proteção exercitada |
|---|---|---|
| Nível | 400 e 1.700 | Usa o maior valor confirmado, inclusive após reset |
| Evoluções | Quinta classe | Recusa um estágio maior que cinco |
| Resets | Primeiro reset | Marco único independente da missão mensal |
| Monstros | Cem abates | Um por recibo, mapa conhecido |
| Chefes | Primeira vitória | Um marco por conta |
| Eventos | Primeira conclusão de Blood Castle, Devil Square e Chaos Castle, mais o conjunto dos três | Repetição do ciclo preserva os quatro marcos |
| PvP | Primeiro duelo elegível | Um fato por recibo |
| Guildas | Primeira guerra elegível | Uma conquista junto da missão semanal |
| Comércio | Primeira venda elegível | Reenvio do comprovante não conta novamente |
| Tempo ativo | Sessenta minutos elegíveis | O mesmo minuto com dois recibos avança uma vez |
| Coleções | Três objetos distintos | Identificador repetido não aumenta o total |

O laboratório usa identificadores internos de teste. O sinal de atividade, o resultado de PvP e a validade da venda são entradas simuladas. O programa não monitora jogadores, não processa dados de contas reais e não concede direitos a clientes.

## Ensaio de entrega

O teste [TesteMetas.cs](../Hard/Eventos/TesteMetas.cs) inicia 16 registros concorrentes do mesmo abate. Um único registro é aceito. Cada um dos 24 resultados, 15 conquistas e 9 [missões](MISSOES.md), gera um recibo para o motor de [recompensas](RECOMPENSAS.md). A simulação usa um GP por recibo apenas para verificar conservação da soma. Não há valor de lançamento aprovado.

O teste reabre o armazenamento de laboratório depois de gravar o prêmio e antes de confirmar a fila de objetivos. Reenviar a operação retorna o mesmo identificador. A segunda confirmação, um segundo resgate e a nova tentativa em conta de teste vinculada à mesma pessoa são recusados. Houve 24 resgates simulados e nenhuma operação no SQL. O [relatório](../Hard/Eventos/Laboratorio/Objetivos-a10fc51bd37e49d88cf07f5ba63c59fa/resultado.json) é compartilhado com as missões e deve ser contado uma vez.

## Retomada do progresso

O [ensaio de reabertura](MISSOES.md#recuperação-entre-processos) acrescentou 55 verificações em três processos de laboratório. Dois objetos distintos registrados no primeiro processo permaneceram na coleção. Uma segunda entrada do mesmo objeto não avançou o objetivo. Um terceiro objeto diferente completou a conquista. O estado manteve a separação entre as duas contas simuladas e excluiu as confirmações anteriores da fila de entrega. O [registro dessa execução](../Hard/Eventos/Laboratorio/Objetivos-reinicio-6b2c5e8ae90740848065234f5124969f/resultado.json) é único para missões e conquistas.

## Para uso futuro

As políticas do arquivo `Hard/Eventos/metas.json` aceitam apenas o ambiente de homologação. O motor ainda precisa validar contra dados de jogo a origem do fato, a unicidade de pessoa, a prevenção de AFK e conluio e a persistência no próprio emulador. A chave temporária da sessão do motor de transações é descartada ao terminar o teste. Títulos, cosméticos, materiais e prêmios de lançamento dependem do catálogo de itens autorizados, de suporte do cliente e de validação do Gremory Case. Não há entrega desses bens no servidor.
