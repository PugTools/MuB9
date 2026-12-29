# Nascimento de monstros em 18/12/2026

Ajustei 13 entradas MONSTER em 10 arquivos de `Data/Monster/MonsterSetBase`. Os dois mundos estavam desligados. Apenas PositionX e PositionY mudaram. Para desfazer uma linha, use a coluna Antes no mesmo nó, com o mundo parado. As ordens começam em zero. A ordem no log considera o número de unidades de cada grupo. A ordem XML conta os elementos Config.

Selecionei combinações de mapa, ordem e classe que falharam pelo menos duas vezes nos logs até a [partida das 02h03](evidencias/partida-20261218-020346612.json). O destino escolhido é a área livre de 7 × 7 mais próxima com centro disponível, dentro do alcance original em cada eixo. As 49 casas têm atributo zero no terreno indicado em MapAttribute.xml e acesso por portão, seguindo os vizinhos horizontais e verticais. Quando o centro original estava bloqueado, usei como referência a célula acessível mais próxima. A coluna Livres mostra a disponibilidade anterior de casas com atributo zero entre as 49.

| Arquivo | Ordem log | Ordem XML | Classe | Ocorrências | Antes | Depois | Livres |
|---|---:|---:|---:|---:|---|---|---:|
| 001 - Dungeon.xml | 64 | 64 | 14 | 2 | 120,232 | 109,233 | 4 |
| 001 - Dungeon.xml | 156 | 156 | 11 | 3 | 240,7 | 228,11 | 17 |
| 002 - Devias.xml | 282 | 53 | 20 | 2 | 184,166 | 187,165 | 29 |
| 004 - Lost Tower.xml | 558 | 558 | 40 | 3 | 15,119 | 29,122 | 28 |
| 004 - Lost Tower.xml | 562 | 562 | 40 | 3 | 24,9 | 31,17 | 28 |
| 031 - Land of Trials.xml | 90 | 90 | 294 | 12 | 14,43 | 36,38 | 0 |
| 037 - Kanturu 1.xml | 31 | 30 | 352 | 2 | 165,157 | 168,160 | 24 |
| 038 - Kanturu 2.xml | 20 | 20 | 359 | 3 | 153,78 | 150,81 | 16 |
| 038 - Kanturu 2.xml | 38 | 38 | 358 | 4 | 163,82 | 162,85 | 24 |
| 125 - Cubera Mine 3.xml | 138 | 39 | 816 | 4 | 120,94 | 123,93 | 25 |
| 128 - Atlans Abyss 1.xml | 241 | 241 | 833 | 4 | 32,148 | 35,149 | 27 |
| 129 - Atlans Abyss 2.xml | 142 | 142 | 835 | 2 | 146,149 | 149,151 | 30 |
| 131 - Scorched Canyon.xml | 26 | 26 | 845 | 3 | 209,97 | 213,94 | 21 |

Em Land of Trials, a área original do Ax Warrior tinha zero casas livres. O ponto mais próximo conectado ao portão fica em 33,41. O centro escolhido em 36,38 mantém a janela inteira acessível. Os índices 64 e 156 de Dungeon são posteriores à lista de alterações de [17/12](POSICOES.md). O validador histórico dessa etapa usa os hashes daquela versão.

## Limites desta revisão

Preservei NPCs, armadilhas, posições de eventos, retângulos de grupos e pontos sem alternativa inequívoca próxima. As variações de terreno de Crywolf exigem atenção na carga. Na partida de 18/12, o CS registrou 45 falhas no mapa 34. Nas três variantes PEACE, WAR e OCCUPIED de Terrain35, os 26 pontos analisados com pelo menos dez ocorrências tinham de 28 a 49 casas livres ao redor. No Terrain34 de Aida, todos esses pontos tinham zero. A referência a Terrain35.att estava sem arquivo base na inspeção inicial. Essa correlação não prova qual terreno o emulador carregou. Mantive intacto o XML dos monstros de Crywolf.

Estado no momento da edição — IMPLEMENTADO nos arquivos, PENDENTE a observação de nova partida dos dois mundos. Este registro cobre somente as coordenadas.
