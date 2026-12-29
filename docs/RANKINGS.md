# Rankings do MU B9

Entre em **Rankings** e escolha uma modalidade. Para comparar apenas os personagens da sua família de classe, selecione a classe base. O servidor aplica o filtro antes de ordenar e limitar o resultado aos cem primeiros. Um personagem fora dos cem primeiros da classificação geral pode aparecer na lista da sua classe. O portal exibe 25 posições por página. A busca por nome procura no conjunto consultado e preserva a posição. Uma lista vazia indica que a consulta não retornou resultados elegíveis. Falhas de leitura aparecem separadamente.

O filtro inclui as evoluções da família. O catálogo [classes.json](../Hard/Nucleo/classes.json) identifica as 15 famílias com códigos iniciais de 0 a 224 em blocos de 16. A classificação de guildas independe da classe.

**Caça PvE, XP de caça, Labirinto e Bomb Hunt** admitem os períodos geral, hoje, semana atual e mês atual pelo calendário local do SQL. A semana começa na segunda-feira. O geral considera os registros disponíveis na base. A remoção de histórico pelo próprio jogo pode alterar posições anteriores. As outras modalidades apresentam os valores acumulados disponíveis nas tabelas sem inferir datas.

## Fontes SQL

|Rota após `#ranking/`|Métrica de ordenação|
|---|---|
|nivel|Soma de `Character.cLevel` e `MasterSkillTree.MasterLevel`, com zero para o segundo valor ausente.|
|resets|Contador `Character.ResetCount`.|
|xp|Soma de `Character.Experience` e `MasterSkillTree.MasterExperience`. Os campos refletem os valores salvos e podem mudar em resets.|
|pve|Soma de `T_HuntingRecord.MonsterKillCount` nos registros públicos da caça.|
|xpcaca|Soma de `T_HuntingRecord.AccrueExp` nos registros públicos da caça.|
|pk|Contador `Character.TotalPKCount`.|
|gens|Soma de `Gens_Rank.Contribution` conferindo o identificador e o nome do personagem.|
|duelo|Soma de `RankingDuel.WinScore`.|
|castelo|Soma de `RankingCastleSiege.KillScore`.|
|blood|Soma de `RankingBloodCastle.Score`.|
|devil|Soma de `RankingDevilSquare.Score`.|
|chaos|Soma de `RankingChaosCastle.Score`.|
|illusion|Soma de `RankingIllusionTemple.Score`.|
|labirinto|Maior dimensão registrada em `T_LabyrinthClearLog.mDimensionLevel`.|
|bombas|Melhor pontuação registrada em `T_BombHuntLog.mScore`.|
|guild|Pontuação `Guild.G_Score` e quantidade de membros. Somente guildas com líder elegível.|

O script `DB/MuOnline Create Script.sql` define as fontes. Em caça, a rotina `WZ_HuntingRecordInfoSave` consolida por personagem, mapa e data. A classificação usa `mYear`, `mMonth` e `mDay` porque `mDate` marca a última gravação. Somente personagens com `T_HuntingRecordOption.UserOpen = 1` participam, conforme o atributo de privacidade documentado no script. Identificador, nome e conta devem coincidir. Sem permissão explícita o registro fica de fora. Os logs de Labirinto e Bomb Hunt usam `mDate`, conta e nome. As consultas excluem datas futuras.

## Rotas e privacidade

A API `GET /api/ranking/<modalidade>/<período>/<família>` aceita somente valores previstos no [servidor](../Hard/Portal/Api.cs). Omita os dois últimos segmentos para ver o geral. Os períodos aceitos são `geral`, `dia`, `semana` e `mes`. A família aceita `todas` ou uma das siglas da [lista de classes](CLASSES.md).

| Página no portal | Escopo |
|---|---|
| `#ranking/nivel/geral/DW` | Nível na família Dark Wizard |
| `#ranking/pve/dia` | Abates públicos de hoje |
| `#ranking/xpcaca/semana/AL` | XP pública de caça da família Alchemist na semana |
| `#ranking/bombas/mes` | Recordes mensais de Bomb Hunt |
| `#ranking/labirinto` | Maior dimensão concluída nos registros disponíveis |

Personagens precisam ter valor positivo, códigos de controle e bloqueio normais e nenhum personagem da conta com código especial. Nomes duplicados e contas com login duplicado ficam fora da classificação. O desempate usa nome em ordem crescente. Para guildas, a filtragem ocorre pelo líder e admite pontuação zero. O portal expõe nome, classe e valor, ou nome da guilda, membros e valor. Não inclui login, endereço IP, senha ou saldos individuais. Autorizações temporárias do portal são independentes dos códigos de controle no MU.

## Verificação e próximos passos

**TESTADO** em 17/12/2026. O script `Scripts/Testar-Portal.ps1` conferiu as doze modalidades em leitura e a resposta 404 para modalidade desconhecida. A página geral abriu em Chrome em duas larguras. Não houve alteração de pontuação ou criação de personagens. Ainda falta validar empates, exclusões administrativas e alterações de nome com dados de teste isolados.

**IMPLEMENTADO em 18/12/2026** o filtro de família antes do limite de cem e as quatro modalidades com período. A validação das novas rotas está reservada à etapa final, incluindo uma consulta com dados de caça privados, uma família sem personagens, registros no início da semana e respostas 404 para combinações inválidas.

**PENDENTE** obter registros próprios de chefes, conquistas e Battle Royale. Para premiar, será necessário congelar cada período, confirmar identidades e pontuações no servidor, revisar alterações administrativas e garantir recibo único por período, modalidade e beneficiário. Os acumulados que usam somente o nome do personagem exigem cuidado em caso de renomeação ou reutilização do nome. A classificação de riqueza permanece desativada por privacidade.
