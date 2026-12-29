# Registro de reset em lote isolado

> Atualização de 26/12, às 12h. Consulte a [Central Hard](CENTRAL_HARD.md) para a operação atual, os pré-requisitos e os testes. O histórico abaixo descreve a etapa anterior.

O [script de homologação](../Hard/Nucleo/ResetIsolado.ps1) modela a gravação de um reset em dados fictícios. O PowerShell lê as 16 faixas e a quantidade de pontos de [regras.json](../Hard/regras.json). A capacidade de distribuição parte dos atributos iniciais da família de código 0 em [classes.json](../Hard/Nucleo/classes.json) e do teto de 65.000 por atributo.

## Execução local

Execute a partir da pasta principal em um Windows com acesso ao SQL Server local pelo usuário atual.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Hard\Nucleo\ResetIsolado.ps1"
```

O lote usa a conexão de memória compartilhada com `tempdb`. O primeiro lote usa variáveis de tabela. O segundo cria apenas tabelas temporárias locais da sessão. O lote não cria bancos, tabelas permanentes, procedimentos, contas ou personagens. Todos os números de ficha, versões, pedidos e marcadores de estado são sintéticos. Ao fim da chamada os resultados permanecem apenas no resumo do console.

## O que o lote confere

- As fichas aptas partem de 400 níveis normais e 1.300 avançados. O preço depende do próximo reset. Cada faixa cobre dois cenários com saldo exato ou com sobra de 37 Zen. A última faixa usa seus dois primeiros números.
- A transição registra em uma única linha o recibo, a versão seguinte, o saldo após a cobrança, o contador incrementado, o nível normal 1, o nível avançado 0 e os pontos acumulados. Cada ficha tem três pontos permanentes simulados. A evolução e os marcadores de equipamento, mochila e árvores seguem intactos.
- Uma violação proposital da restrição de confirmação força a primeira tentativa a falhar. O script exige que o livro continue vazio. A ficha original é imutável. O modelo evita depender de uma reversão de transação para desfazer alterações em variáveis de tabela.
- A segunda tentativa registra o estado final. A repetição da mesma chave encontra um recibo único. Outra chave calculada sobre a versão anterior também precisa ser recusada.
- Os casos negativos cobrem saldo insuficiente, nível 1.699, incompatibilidade, sessão ocupada, pontos permanentes desconhecidos, capacidade de distribuição excedida e contador esgotado.

O resumo esperado mostra 16 faixas, 32 créditos fictícios, 7 recusas, 32 repetições sem cobrança e falha induzida confirmada. Qualquer divergência interrompe o lote.

## Lote transacional de 26/12/2026

O mesmo comando carrega [ResetTransacional.sql](../Hard/Nucleo/ResetTransacional.sql) com o catálogo de classes e os preços do perfil. A execução exige `tempdb` por memória compartilhada. As tabelas temporárias separam estado da ficha, Master, progressão avançada e recibo. Os 240 casos cobrem 15 famílias nas 16 faixas. Os dois testes de falha interrompem a transação em etapas distintas e conferem a reversão. Nove cenários impróprios foram recusados. O reenvio da mesma chave manteve o débito único.

## Resultado em 21/12/2026

O lote concluiu as 16 faixas com 32 créditos fictícios, sete recusas, 32 reenvios sem nova cobrança e uma falha induzida sem registro parcial. As tabelas eram variáveis do lote local. Nenhum banco foi criado.

## Limites da evidência

Os dois lotes usam uma única sessão de SQL. A repetição sobre uma versão antiga simula um conflito lógico. Concorrência real entre processos, durabilidade após reinício e sincronização entre GameServer e DataServer ainda precisam de comprovação. Os marcadores opacos não validam os formatos de itens e árvores nem os requisitos de nível do mapa e dos equipamentos.

A instalação separa os comandos de reset normal, Master e avançado em `GameServer/DATA/GameServerInfo - Command.dat`. A rotina `WZ_SetResetInfo` do script de criação do banco grava somente o contador normal. A ponte Lua `OnCommandManager` pode aceitar ou bloquear o comando, sem fornecer confirmação do conjunto de gravações. Esta simulação mantém [o reset real](RESET.md) desativado.
