# Banco de dados do MU B9

**TESTADO em 17/12/2026 por consultas SELECT de metadados.** SQL Server Express Edition x64 16.0.1000.6 na instância padrão `MSSQLSERVER`. A sessão da auditoria confirmou autenticação exclusiva do Windows e transporte por memória compartilhada em `lpc:(local)`. Nenhum endpoint TCP de escuta ou UDP apareceu para o processo SQL na leitura. O diagnóstico local usa o DSN MuOnline x64 com ODBC Driver 17. O editor x86 e o painel do Manager possuem conexões próprias. A porta indicada em um campo da interface do Manager não comprova escuta SQL.

| Banco | Estado | Compatibilidade | Recuperação | Collation | Tabelas de usuário | Procedures SQL | Views |
|---|---|---|---|---|---:|---:|---:|
| MuOnline | ONLINE | 160 | SIMPLE | Latin1_General_CI_AS | 126 | 200 | 2 |
| BattleCore | ONLINE | 160 | SIMPLE | Latin1_General_CI_AS | 10 | 15 | 0 |

A leitura usou `SERVERPROPERTY`, `CONNECTIONPROPERTY`, `DATABASEPROPERTYEX`, `sys.databases`, `sys.objects`, `sys.tables`, `sys.sql_expression_dependencies` e metadados de backup em `msdb`. Os totais excluem objetos marcados como internos da Microsoft. Nenhum registro de usuário foi lido para esse inventário. A conferência não executou DDL, alterações de dados, restauração ou criação de bancos.

## Objetos relevantes

| Área | Tabelas confirmadas em MuOnline | Uso e cuidado |
|---|---|---|
| Contas | MEMB_INFO, MEMB_STAT, AccountCharacter | Cadastro, estado da conexão e vínculo de personagens. O login do jogo difere da identidade Windows usada pela conexão SQL. |
| Personagens | Character, MasterSkillTree, EnhanceSkillTree | Progressão, atributos e árvores. Evitar edição direta de estruturas binárias e alterações com sessão aberta. |
| Armazenamento e moedas | warehouse, ExtWarehouse, CashShopData, GremoryCase | Baús, saldos e entregas. A existência das tabelas não comprova retirada única, reenvio ou sincronização em tempo real. |
| Social | Guild, GuildMember, Gens_Rank | Guildas, membros e contribuição. |
| Classificações | RankingDuel, RankingCastleSiege, RankingBloodCastle, RankingDevilSquare, RankingChaosCastle, RankingIllusionTemple | Fontes dos [rankings](RANKINGS.md). Consultas públicas precisam excluir contas administrativas e registros bloqueados. |

`PortalLocal/Contas.cs` verifica disponibilidade e permissões, valida os campos e usa transação serializável com bloqueios de atualização na checagem de duplicidade. O cadastro é o caminho de escrita existente em MEMB_INFO. Durante homologação, `Hard/Portal/Teste.cs` simula cadastro e login em memória. Os ensaios de eventos e transações usam arquivos próprios. Não há migração automática dessas simulações para os saldos ou inventários do jogador.

## Scripts e dependências

Os scripts originais em `Server season 20.2-3/DB` são `MuOnline Create Script.sql` e `BattleCore DB Create Script.sql`. Os dois bancos já foram importados. Não execute novamente os scripts de criação. [Preparar-Bancos.ps1](../Scripts/Preparar-Bancos.ps1) registra os critérios utilizados na importação. As duas funções opcionais UFN_MD5 de cada banco foram omitidas porque faltam as extensões XP_MD5 correspondentes e o JoinServer está com `MD5Encryption=0`. A política de credenciais exige revisão antes de qualquer acesso externo. Não publique o SQL nem copie segredos para os relatórios.

O [levantamento de dependências](../Inventario/Dependencias-SQL.csv) registra 56 referências não resolvidas. A recontagem pelo catálogo em 17/12 reproduziu os três grupos.

| Origem → destino | Referências | Nomes distintos | Risco |
|---|---:|---:|---|
| MuOnline → MuOnline | 12 | 3 | IGC_ChaosCastleFinal_Ranking, T_LabyrinthInfo e T_LabyrinthMissionInfo |
| MuOnline → BattleCore | 7 | 5 | Transferências e cópia de personagens |
| BattleCore → BattleCore | 37 | 33 | Operações especiais de contas, renomeação e finais de eventos |

A contagem local cobre referências a objetos ou colunas com identificador nulo, sem servidor ou banco explícito, sem ambiguidade e independentes do chamador. Para as referências externas de MuOnline a BattleCore, a busca comparou os nomes com os objetos existentes no destino. Uma procedure pode compilar e falhar durante a execução. A validação de integridade descrita no [relatório local](../RELATORIO-MU-LOCAL.md) encontrou zero erros em CHECKDB na instalação. Ela não exercita essas rotinas. Manter BattleCore dedicado desligado até encontrar dependências oficiais compatíveis e testar o fluxo isoladamente.

## Recuperação

A sessão de 14/12/2026 em `Backup/Hard/20261214-193351-924` registrou 1.201 arquivos verificados e duas cópias SQL. O histórico de backup confirmou COPY_ONLY e checksums em ambos os bancos. [Backup-Hard.ps1](../Scripts/Backup-Hard.ps1) executa RESTORE VERIFYONLY WITH CHECKSUM e guarda um manifesto. A restauração integral continua sem teste por decisão de manter a homologação sem bancos novos. O conjunto de cópias deve permanecer privado. Consulte o [procedimento de recuperação](BACKUP_RESTAURACAO.md).
