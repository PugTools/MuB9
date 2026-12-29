# Guildas e competições

**TESTADO em homologação. Integração ao jogo PENDENTE.** Há estruturas nativas `Guild`, `GuildMember`, `MuCastle_SIEGE_GUILDLIST` e tabelas de Arca no script de MuOnline. `GameServerInfo - Common.dat` permite criação e indica nível mínimo 100. `GameServerInfo - Event.dat` e `Data/Event/ArcaBattle.xml` contêm parâmetros do evento. Esses arquivos não foram modificados por este módulo.

`Hard/Transacoes/Guildas.cs` simula fundação por 20 milhões de Zen de `Hard/regras.json`, nomes de até oito caracteres, vínculo único por conta, convite, aceite, promoção, rebaixamento e expulsão. O mestre atribui funções e formaliza alianças com aceite da outra guilda. Oficiais também recrutam. Todos os membros depositam no baú de teste. Apenas mestre e oficial podem retirar. Cada operação tem autor, horário e registro de movimentação dos seriais.

O método interno `Resultado` agrega pontos por ocorrência de Castle Siege, Arca, guerra, missão ou conquista. `Classificacao` ordena os resultados. O simulador não realiza as batalhas nem confirma nível mínimo de personagem. A validação do personagem, das cotas de membros e dos resultados depende do servidor e de uma integração autorizada.

Os [testes](BANCO_ZEN.md) conferem cobrança, recrutamento, autorização, tentativas de elevação de cargo, duas retiradas simultâneas, aliança, pontuação repetida e revogação de permissões.
