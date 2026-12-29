# Meu progresso

**Implementado para consulta privada.** Entre no portal local e abra **Meu progresso**. Selecione o personagem e uma das sete seções. A seleção reutiliza a resposta da sessão. O botão **Atualizar** consulta o servidor novamente. O jogo pode continuar mostrando valores mais recentes até a próxima gravação.

| Seção | Dados apresentados | Limite da leitura |
|---|---|---|
| Marcos e resets | Níveis normal e Master, contadores de reset normal, Master e avançado, referências de nível 400 e 1.700, primeiro reset e cem abates. | A soma dos níveis usa os campos salvos. Os marcos refletem o estado atual e podem mudar depois de um reset ou da remoção de registros de caça. |
| Missões | Missões, capítulos, estado, objetivo, ciclos e abates por tarefa. A busca usa nome original, número ou capítulo. | O vínculo com o catálogo exige índice e capítulo compatíveis. Os códigos de estado são os do servidor. As tarefas de abate permanecem separadas de MuQuest. |
| Caça | Total de abates, experiência, mapas, dias registrados, últimos 30 dias com dados e soma por mapa. | O titular também vê registros privados. A publicação no [ranking](RANKINGS.md) depende da opção de privacidade do jogo. |
| Metas de caça | Abates por mapa no dia, desde segunda-feira e no mês. A meta diária de Arena vem de `metas.json`. | Contadores de T_HuntingRecord pelo calendário do SQL. A janela mensal inclui o dia 31 e a semanal pode atravessar meses. Ausência de histórico não comprova ausência de atividade. |
| Guilda e eventos | Guilda atual, liderança, membros, pontuação, Arca Battle, cerco, duelos, Gens e quatro placares de eventos. Os últimos 30 resultados datados reúnem Labirinto e Bomb Hunt. | Os placares por nome são acumulados. As vitórias da guilda podem anteceder a entrada do personagem. |
| Passe de temporada | Registros por edição, início, nível, XP, bilhetes e até 50 linhas de missões diárias. | Uma edição salva pode estar encerrada. O portal não libera passe premium, trilhas ou resgates. |
| Gremory Case | Registros agrupados por item, origem e depósito. A conta e o personagem aparecem separados. | Confira disponibilidades e prazos no cliente. Registros removidos pelo jogo não constituem histórico permanente. |

## Origem e privacidade

O [servidor](../Hard/Portal/ProgressoConta.cs) atende `GET /api/progresso` com a sessão autenticada. A [página](../Hard/Portal/progresso-conta.js) usa `#progresso`. O navegador não envia conta, nome ou identificador para selecionar o dono da consulta. As leituras usam o parâmetro SQL `@u` da sessão, confirmam a conta desbloqueada e excluem vínculos ambíguos. O painel não retorna os identificadores internos, os códigos de movimentação do Gremory ou os dados binários dos itens.

- A origem de níveis e resets é `Character` com `MasterSkillTree`. O script de criação de MuOnline mostra que `WZ_SetResetInfo` atualiza o contador. Não há data de cada reset nessa rotina.
- `MuQuestInfo` e `QuestKillCount` guardam os dados de missões e alvos. O catálogo vem de [missoes.json](../Hard/Nucleo/missoes.json). `T_HuntingRecord` consolida a caça por personagem, mapa e dia. A data usa ano, mês e dia da caça.
- `BattlePassInfo` e `BattlePassDailyMissionInfo` conservam os registros do passe. O Gremory usa o login e o `AccountIndex` de uma única linha de `AccountCharacter`. O esquema de MuOnline define esse índice de jogo como `bigint`, o tipo usado por `GremoryCaseGetItemList`. O cadastro gera `memb_guid` de modo independente. O depósito 1 é compartilhado e os depósitos 2, 3 e 4 exigem também o nome e o índice do personagem da conta. Índices ausentes, ambíguos ou divergentes deixam o registro fora da consulta.
- `GuildMember` e `Guild` identificam a guilda atual. As duas tabelas de vitórias de Arca Battle são reunidas sem repetir a mesma combinação de guilda, data e grupo. Os placares usam as fontes públicas de [rankings](RANKINGS.md). Os logs de Labirinto e Bomb Hunt exigem conta e personagem.

Uma fonte opcional indisponível recebe aviso próprio. Uma lista vazia indica ausência de registros vinculados. As consultas são independentes e podem refletir momentos distintos de um salvamento. O modo de homologação retorna somente o indicador de teste, sem acessar o SQL nessa rota.

**Pendente** a validação integrada. Nenhum teste, compilação ou backup foi executado nesta etapa. O painel não emite conquistas permanentes, prêmios, títulos ou créditos. Não há alteração de personagem, operações de guilda, cobrança, retirada ou transferência pela página.
