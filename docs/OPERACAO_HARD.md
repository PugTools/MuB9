# Operação e economia do MU B9

Abra **Monitorar MU.cmd** para acompanhar uma sessão. O monitor agrega as amostras da fila em intervalos de 15 segundos. O painel exibe os 15 minutos mais recentes, com a média, o pico, o horário e a presença do cliente. Para encerrar a coleta, pressione Ctrl+C. O atalho não agenda serviços nem inicia backups. A fila do servidor por si só não mede latência e FPS.

A seção de Zen consulta os últimos 30 dias UTC em `dbo.B9ZenRecibo`. Os totais mostram os movimentos entre mochila e baú registrados pelo operador. Consulte a [entrega de 26/12](ENTREGA_26.md).

**IMPLEMENTADO e integrado ao portal local em 20/12/2026. PENDENTE de validação em uso.**

O painel complementa [Administração](PAINEL_ADMINISTRATIVO.md) e [Economia](ECONOMIA.md). No portal local, abra a sessão de administrador e acesse **Operação** em `#operacao`. A rota de leitura `/api/operacao` exige a mesma autorização no servidor em cada pedido, inclusive quando os resultados estão em memória. A página atualiza sob demanda e pode reutilizar a leitura anterior por até 15 segundos. O horário mostrado indica o início da coleta.

## Antes de uma manutenção

- Confira se aparece uma única instância de cada executável na pasta prevista. GameServer e GameServerCS são identificados pelo caminho porque ambos usam GameServer.exe.
- A coluna TCP considera a porta configurada em cada INI ou em Common.dat. A coluna UDP considera o ConnectServer. A presença de uma porta por si só não comprova o processo responsável, a comunicação entre mundos nem o acesso pela rede.
- Confira jogadores, ataques e lojas offline nos dois mundos. Os três contadores vêm do título das janelas. Um traço indica que a leitura não foi possível. Se faltarem dados ou houver atividade, aguarde antes de parar o servidor.
- O resumo de linhas usa até os últimos 2 MiB dos cinco canais diários de cada mundo. Um arquivo vazio tem contagem zero. Arquivo ausente ou inacessível aparece como um traço. A quantidade de quebras de linha indica atividade de registro. Uma linha de segurança exige análise humana, sem atribuição automática de infração.

## Como interpretar os dados

| Medida | Origem e significado |
|---|---|
| Patrimônio em Zen | O SQL agrupa por login após unir MEMB_INFO, Character, warehouse e ExtWarehouse. Cada saldo entra uma vez. As faixas agrupam o Zen acumulado da conta. |
| Exceções | O total conciliado exclui vínculos ausentes, logins repetidos e grupos com saldos nulos ou negativos. As faixas de revisão mostram quantos grupos exigem atenção. Consulte o total geral no painel de economia. |
| Moedas | Os saldos de CashShopData e o Ruud de Character aparecem separadamente. Saldos ausentes ou negativos na loja produzem aviso. |
| Mercado | PersonalShopRenewalList e PShopItemValue fornecem contagens e somas dos campos de preço. A unidade de Value depende da modalidade. Preço pedido não comprova venda, disponibilidade de item nem estoque de joias. |
| Progressão | ResetCount de Character e EntryCount de EventEntryCount são contadores salvos. Não há cobrança individual associada à leitura. |
| Castelo | MuCastle_MONEY_STATISTICS registra as mudanças no cofre. Para cada data, as entradas somam as mudanças positivas e as saídas mostram o valor absoluto das negativas. A diferença é a variação líquida do cofre em todos os grupos do servidor. |
| Caça | T_HuntingRecord fornece segundos, abates e experiência por dia de referência gravado pelo jogo. Registros do mesmo dia podem mudar ou ser descartados. O painel só soma os que permanecem no banco. |

Castelo e caça abrangem o dia corrente do SQL e os 29 dias anteriores. Dias sem registros ficam ausentes. O [histórico de Zen](ECONOMIA.md) preserva a comparação de saldos disponíveis em sete e trinta dias. Os blocos do painel são leituras independentes. Pode haver mudança de valores entre elas.

Transferências movem Zen entre proprietários. Uma saída do cofre pode virar saldo de outra conta. Deduzir geração ou destruição a partir do saldo líquido perderia essa distinção. O volume efetivamente negociado, a inflação, a oferta de itens raros e o custo efetivo por reset, evento, combinação ou serviço permanecem pendentes de registros de cada operação com valor e origem verificáveis.

## Arquivos e segurança

O [módulo do servidor](../Hard/Portal/OperacaoHard.cs) usa apenas consultas agregadas e arquivos locais, com limite de espera por bloqueio SQL de 700 ms e prioridade baixa em impasses. Uma fonte indisponível gera aviso. O módulo não executa comandos do jogo, altera saldos, cria tabelas ou registra credenciais. A resposta omite logins, identificadores de processo e personagem, caminhos, endereços e linhas de log. No modo de homologação o método retorna apenas o indicador de teste antes de consultar o banco ou os processos.

A [tela administrativa](../Hard/Portal/operacao-hard.js) compartilha os componentes do portal. Permanece pendente a conferência final da integração, incluindo controle de acesso à rota e leitura dos registros reais.
