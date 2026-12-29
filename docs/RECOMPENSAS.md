# Recompensas, indicações e Goblin Points

> Atualização de 26/12, às 12h. Consulte a [Central Hard](CENTRAL_HARD.md) para a operação atual, os pré-requisitos e os testes. O histórico abaixo descreve a etapa anterior.

**TESTADO em homologação. Entrega nativa BLOQUEADA.** `DB/MuOnline Create Script.sql` declara `CashShopData.GoblinPoint`, `WCoinC`, `WCoinP`, `Character.RuudMoney` e `GremoryCase` com campos de entrega e expiração. `GameServerInfo - Command.dat` menciona `CommandGremoryCaseGMGifSwitch`. O mecanismo nativo precisa ser priorizado após validação de uma interface autorizada. Não foi criada moeda, tabela ou prêmio no servidor.

Em `Hard/Transacoes/Recompensas.cs` a última hora completa em UTC rende a taxa do plano no início do período. Os limites experimentais configurados em `limites.json` exigem 45 minutos ativos, recusam AFK e pagam até 16 horas por dia por pessoa. A mesma pessoa só pode receber uma vez por hora, mesmo em contas distintas. A identidade, a atividade e os resets são fornecidos pelo teste. A ligação a sinais reais confiáveis ainda está pendente.

Cada convite possui código individual. O vínculo deve preceder a evolução. Ciclos, autorreferência e múltiplos vínculos da mesma pessoa são recusados. Depois de duas horas aceitas e um reset confirmado, o indicador fica elegível a 100 GP, com limite de dez indicações por pessoa. Essas escolhas são ajustáveis e permanecem na simulação.

`Premiar` registra evento, boss, ranking, missão, conquista, temporada ou compensação. A indicação tem verificação própria. Cada origem e edição gera no máximo uma entrega por pessoa. O resgate pertence à conta indicada e vence após sete dias. Se a mochila estiver cheia, o prêmio inteiro continua pendente até o prazo. Os testes verificam retirada concorrente, limite diário, AFK, indicação, vencimento, reenvio e os oito produtos de `lojaGP`. Consulte as [evidências](BANCO_ZEN.md).
