# Economia de Zen

**Configuração de 18/12/2026.** Nos dois mundos, o [perfil VIP](SISTEMA_VIP.md) define XP normal e Master em 10 para Free, 20 para Bronze, 40 para Prata e 320 para Diamante. Ouro segue em espera. Os campos de evento e quest seguem em 5, ItemDropRate em 40 e MoneyAmountDropRate em 50, 55, 60 e 75, por faixa. A taxa de ativação de ataque offline é 500.000 Zen nas quatro faixas. Os limites são 240, 480, 720 e 1.440 minutos na ordem das faixas. As chaves são nativas e não confirmam a fórmula efetiva. O portal separa esses valores das propostas em [regras.json](../Hard/regras.json).

## Preços do perfil Hard

O comando de atributo cobra 10.000 Zen mais 10 por ponto em cada distribuição. Cada atributo usa uma operação. A tabela de viagens em `Data/Move/Move.txt` usa pisos de 10.000, 50.000, 100.000, 250.000 e 500.000 Zen a partir dos níveis de acesso 1, 150, 300, 400 e 800. Destinos de nível 1.200 ou superior usam 1.000.000 Zen. Mantive preços já superiores ao piso. A Arena passou a custar 10.000. Consulte o Atlas para o custo no servidor. O cliente tem uma tabela própria em formato BMD e a apresentação do preço no jogo continua pendente.

## O que a simulação mede

[Simular.ps1](../Hard/Economia/Simular.ps1) lê seis planos históricos de laboratório, incluindo Platina, e quatro cenários de uma hora. O portal oferece a comparação dos cinco selecionados. Os nomes, níveis mínimos e preços de viagem vêm do atlas gerado do servidor. [cenarios.json](../Hard/Economia/cenarios.json) define hipóteses explícitas de produção. O bruto é o número de abates vezes o Zen hipotético por abate vezes o fator do plano, limitado a 1,5. As projeções descontam uma viagem por sessão. A última coluna considera produção constante e uma única viagem no período completo. Não inclui reparos, venda de loot ou tempo de deslocamento.

| Destino | Abates/h | Zen base por abate | Líquido Free | Líquido Diamante | Próximo reset | Horas Free / Diamante |
|---|---:|---:|---:|---:|---:|---:|
| Lorencia | 240 | 200 | 46.000 | 70.000 | 1 | 21 / 14 |
| Arena | 1.800 | 600 | 1.078.000 | 1.618.000 | 5 | 1 / 1 |
| Swamp of Darkness | 1.200 | 2.000 | 2.350.000 | 3.550.000 | 31 | 9 / 6 |
| Twisted Karutan | 900 | 4.500 | 4.000.000 | 6.025.000 | 151 | 124 / 83 |

[Resultados de todos os planos](../Hard/Economia/Execucoes/20261217-095904467/zen.csv). O intervalo de 124 horas para o custo de 500 milhões ilustra o risco de progressão lenta. A Arena densa pode favorecer o cenário inverso. Medir o tempo até o nível 1.700 junto do saldo antes de fixar taxas.

## Coleta e controles

| Origem ou saída | Ponto de conferência | Limite atual |
|---|---|---|
| Abates, chefes e farm sem cliente | MapManager.txt, Monster.xml, Common.dat, Custom e bags | Contagem de monstros não mede Zen gerado. Comparar saldos, abates, tempo e regras de mapa em conta de teste. |
| Venda a NPC, reparo e equipamento | ItemValue.txt, CustomSellItem.xml e CustomItemSellSystem.xml | Separar revenda de itens comuns e ganhos no chão, amostrar preço final. |
| Quests, caixas e eventos | Data/Event, EventItemBag, scripts e parâmetros de Event.dat | Verificar premiação efetiva e repetição por conta, inclusive ao desconectar. |
| Conquistas, moedas e resgates | Hard/Transacoes e Hard/Eventos | Ensaios isolados. Nenhum crédito no banco real. |
| Reset, atributos e serviços | regras.json, campo servicos, perfil e módulos de laboratório | Cobrança real bloqueada até confirmar a mesma transação para débito e ação. Consultas são gratuitas. |
| Circulação e armazenamento | Painel administrativo e tabelas de personagem e baú | Saldo agregado é uma fotografia. Transferir não cria riqueza. Não somar duas vezes valores em custódia. |

**PENDENTE** medir por mapa, hora e estágio a emissão líquida de cada fonte, incluindo tempo offline, limites de venda e custos efetivos de reparo. Não há coletor de transações do executável fechado. Manter o histórico de saldo separado da simulação.

Para repetir sem gravar no jogo, use o comando abaixo na raiz. Cada execução gera CSVs e hashes próprios.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Hard\Economia\Simular.ps1
```

## Saldos medidos

O [painel de administração](PAINEL_ADMINISTRATIVO.md) consulta a última amostra agregada de cada dia de Brasília nos últimos 35 dias. As diferenças com um, sete e trinta dias exigem uma leitura na data exata. O [monitor](INFRAESTRUTURA.md) registra a cada dez minutos enquanto estiver em execução. O limiar inicial de alerta é ajustável, em 100 milhões de Zen de variação absoluta. É uma escolha operacional provisória. As amostras representam saldos persistidos, incluindo baús, sem distinguir criação, gasto ou atraso de gravação do jogo.
