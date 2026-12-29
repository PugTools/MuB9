# Pontos de nascimento recorrentes

Em 17/12/2026 às 20h01, com os dois mundos parados, foram ajustados seis arquivos de Data/Monster/MonsterSetBase. A referência são as 11 partidas registradas em GameServer/LOG entre 13/12 e 17/12 às 15h05. O quadro identifica posições pela ordem de Config iniciando em zero. As contagens são ocorrências de Location Error para o mesmo mapa, ordem e classe.

| Mapa | Ordem | Classe | Falhas em 11 partidas | Antes | Depois |
|---|---:|---:|---:|---|---|
| 001 Dungeon | 58 | 8 | 9 | 50,123 | 43,119 |
| 001 Dungeon | 95 | 11 | 6 | 46,146 | 48,159 |
| 001 Dungeon | 160 | 9 | 5 | 18,29 | 6,28 |
| 001 Dungeon | 161 | 9 | 6 | 18,23 | 5,27 |
| 007 Atlans | 132 | 52 | 3 | 163,138 | 166,142 |
| 007 Atlans | 175 | 47 | 3 | 218,47 | 219,54 |
| 007 Atlans | 197 | 51 | 11 | 251,51 | 236,50 |
| 007 Atlans | 228 | 51 | 11 | 7,52 | 19,48 |
| 033 Aida | 14 | 305 | 2 | 83,121 | 86,121 |
| 056 Swamp of Calmness | 137 | 557 | 7 | 121,21 | 127,26 |
| 100 Urk Mountain 1 | 195 | 689 | 11 | 137,132 a 138,133 | 135,132 a 136,133 |
| 132 Crimson Icarus | 233 no log | 0 no log | 11 | Acento grave solto no XML | Removido só o caractere |

O erro de classe 0 em Crimson Icarus coincidia com um nó de texto fora das tags antes do segundo Red Great Drakan em 90,211. Todos os 342 registros da área foram preservados. Os quatro locais de Dungeon permanecem no componente caminhável mais próximo de sua posição anterior, dentre os três andares separados. Em Atlans os dois Great Bahamut dos extremos tinham zero casas disponíveis em suas janelas de 7 por 7. Em Urk todas as quatro casas da Flame Trap estavam bloqueadas. O retângulo mudou duas casas para oeste.

## Validação

**TESTADO em arquivos.** As 49 células ao redor de cada novo centro, incluindo o centro, e as quatro do retângulo de Urk têm atributo 0 no terreno e acesso por um portão. Os 1.756 registros Config mantêm classes, quantidade, direção, alcance, elemento e demais atributos. A comparação da origem usa SHA-256 sobre todos os bytes, incluindo comentários. Os originais foram copiados para `Backup/Hard/Posicoes-20261217-200135649` e conferidos antes de aplicar. Nenhum banco ou executável foi modificado.

O [validador](../Ajustes/Arena/Validar-Posicoes.ps1) exibe os hashes anterior e final e o número de arquivos pendentes. A prévia indicou seis. A conferência após gravar indicou zero. Sem opções, só lê os arquivos. A opção `-Aplicar` exige os mundos parados e origens reconhecidas.

**Verificação no jogo.** Compare o log a partir do primeiro início posterior às 20h01 com as linhas da tabela. A distribuição de pontos individuais varia a cada início. Para o mapa 132 compare também a classe e as coordenadas, pois o índice pode mudar após a remoção do nó. As falhas esporádicas em outros pontos continuam sob observação.
