# Chaos Machine

**IMPLEMENTADO** o catálogo do portal. **TESTADA** a fórmula em laboratório. **BLOQUEADA** a troca dinâmica no servidor ativo.

[Catalogo.cs](../Hard/Economia/Catalogo.cs) cruza campos do GameServer e GameServerCS com tabelas de socket, Guardian, Elemental, GoblinCombination, Mastery e Item.xml. A rota local `#chaos` permite consulta. A exportação contém 2.921 registros, 2.735 com taxa, 2.380 com Zen e 7 com teto. Nenhum dos 7 inclui simultaneamente uma taxa base explícita. Códigos calculados pelo executável e valores ausentes permanecem sem inferência. Um registro exportado pode ser uma variante de uma receita.

Há diferenças entre GS e CS em Wing5RelicMixRate e ArtifactSpiderRate. O extrator desambigua 15 identificadores repetidos em GoblinCombination e um em MasteryItemMix por ordem e só normaliza duplicações idênticas de atributos XML na leitura. Nenhuma receita original foi regravada.

O cenário usa a taxa 60 de GS.PlusItemLevelMixRate1, mais 10 pontos do plano Diamante e 15 da quarta-feira. O cálculo soma uma vez e limita pelo teto. Foram obtidos 85 com teto hipotético 100 e 70 com teto 70. Sem teto ou base confirmados a função não fornece taxa final. [Evidência](../Hard/Economia/Execucoes/20261217-095904467/resumo.json).

Antes de ativar, verificar os materiais e a regra de falha de cada receita, o custo, a chance do cliente e o resultado registrado no GS. Testar consumo único e recuperação em desconexão usando inventário isolado. Asas, upgrades, convites, pets e itens avançados devem ser aprovados por linha. Cobertura integral de receitas internas não foi demonstrada.
