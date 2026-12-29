# Drop e raridade

**TESTADO em laboratório.** O exportador leu 119 arquivos de MonsterDropManager com 95.759 linhas de drop. O catálogo público cruza as classes com os mapas de treino e exclui informações reservadas. A tabela específica de Arena está vazia. O arquivo global ItemDrop.xml, as regras de ItemDropLimit.xml, os atributos dos monstros e as bolsas de evento também precisam ser considerados. Uma tabela local vazia não comprova ausência de loot.

## Amostra reproduzível

Na tabela de Lorencia, a classe 3 tem 121 entradas com peso positivo, todas com DropRate de 1.000.000. O ensaio simula uma escolha proporcional aos pesos entre essas entradas. Para Apple, índice 7168, a fração condicional é 1/121. Não foi identificada a sequência completa de filtros, rolagens e denominadores internos do executável. Portanto o resultado se refere a sorteios hipotéticos dentro dessa tabela.

Com semente 1723, Free produziu 848 ocorrências em 100.000 sorteios, com esperança de 826,45. No cenário de evento dobrado, foram 1.609 em 200.000. No ensaio Diamante com evento, foram 6.783 em 800.000. A fração por sorteio permaneceu constante. [Resultados dos doze cenários](../Hard/Economia/Execucoes/20261217-095904467/drop.csv).

## Regras independentes

[cenarios.json](../Hard/Economia/cenarios.json) separa comuns, excellent, ancient, socket, mastery, legendary, joias, materiais, evolução, chefes, eventos e moedas. Cada regra possui base, frequência VIP máxima, fator de evento máximo, teto por sorteio, limite por hora, mapas e classes elegíveis, restrição de evento e nível. Somente a amostra de comuns em Lorencia está ativa no simulador. Base ou teto ausentes impedem a simulação da categoria. O limite horário é um filtro de elegibilidade dependente da contagem fornecida, sem integração com o relógio do servidor.

A frequência VIP divide a meta do plano pela do Free e respeita o teto do cenário. Para comuns o teto experimental é quatro vezes, com fator de evento de até duas vezes. O campo de taxa real continua em 40. Não foi aplicado multiplicador de 320 a equipamentos raros. A validação no servidor depende de evidências de abates, elegibilidade, emissões por item e inventário persistido.

## Avisos de caixas na partida de 17/12 às 20h09

Os dois mundos avisaram que cinco XML existem sem entrada correspondente em EventItemBagManager.txt. [Conferir-Caixas.ps1](../Scripts/Conferir-Caixas.ps1) compara os nomes em Item.xml, o tipo das caixas, a ausência de registro em duplicidade e as referências do evento. `-Preparar` grava uma nova cópia isolada em Ajustes/Caixas. [Associações propostas](../Ajustes/Caixas/Revisao-20261217-201233849/associacoes.csv).

| Índice | Item candidato | Validação necessária |
|---|---|---|
| 434 | 10318 Jewel of Harmony Box | É prêmio de Boss Battle. O conteúdo lista Chaos, Bless, Soul, Life e Creation. Falta confirmar a ausência de Harmony. |
| 435 | 10343 Spider Artifact Box | Pedra e artefatos de 1 a 5. |
| 436 | 10346 Spider Artifact Type 6,7 Box | Artefatos 6 e 7. |
| 437 | 10347 Artifact Upgrade Stone Box | Mesmo item de saída que a caixa 438. |
| 438 | 10350 Group Boss Battle Bonus Box | É prêmio de Boss Battle. Confirmar quantidade e prêmio da caixa. |

Em 435 a 438 há duas ocorrências por arquivo do atributo IK repetido com o mesmo valor. A normalização elimina a repetição apenas nas cópias de revisão. Não atribui uma classe ausente. A entrega, consumo único e compatibilidade de classe ainda não foram testados em jogo. As tabelas ativas e os prêmios não foram modificados.
