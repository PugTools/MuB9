# Nascimentos de monstros em 22/12/2026

O [ajuste de posições](../Scripts/Ajustar-Nascimentos.ps1) trata sete registros da pasta `Data/Monster/MonsterSetBase`. A referência é o log do GameServer de 21/12. Os cinco primeiros erros apareceram às 15h41. Os dois últimos ocorreram às 10h26 e já tinham aparecido em dias anteriores. As ocorrências contam o histórico disponível até 21/12.

| Mapa | Ordem no log | Ordem XML | Classe | Ocorrências | Centro anterior | Novo centro | Casas livres em 7 × 7 |
|---|---:|---:|---:|---:|---:|---:|---:|
| 001 Dungeon | 253 | 253 | 15 | 2 | 188,145 | 186,160 | 18 → 49 |
| 007 Atlans | 283 | 283 | 48 | 1 | 221,158 | 224,156 | 29 → 49 |
| 029 Kalima 6 | 19 | 19 | 272 | 1 | 92,6 | 96,10 | 28 → 49 |
| 037 Kanturu 1 | 58 | 57 | 353 | 2 | 225,86 | 229,83 | 20 → 49 |
| 138 Ignis Volcano | 49 | 49 | 912 | 1 | 194,196 | 188,201 | 33 → 49 |
| 131 Scorched Canyon | 5 | 5 | 845 | 2 | 238,37 | 238,44 | 27 → 49 |
| 143 Kardamahal UnderGround Temple | 216 | 120 | 963 | 3 | 83,173 | 69,174 | 28 → 42 |

As ordens começam em zero. O log inclui cada unidade dos grupos e mostra a coordenada sorteada. A coluna de origem usa o centro da configuração. O XML considera cada elemento ativo uma vez. Em Ignis Volcano há também entradas comentadas que devem permanecer intactas.

## Como foi escolhido cada centro

O script usa o terreno declarado em `Data/Move/MapAttribute.xml` e procura um caminho até um portão de chegada de `Data/Move/Gate.xml`. A busca segue vizinhos horizontais e verticais por casas de atributo 0 ou 1. Somente casas de atributo zero contam para nascimento. O núcleo de 3 × 3 precisa ficar livre, nenhum destino pode coincidir com outro centro e a janela não pode interceptar um portão. O caminho também precisa alcançar a vizinhança da posição antiga sem um desvio longo.

Quatro destinos ficam dentro do alcance original de deslocamento em ambos os eixos. Em Ignis Volcano e Scorched Canyon o primeiro centro totalmente livre no corredor exige avançar, respectivamente, uma e três casas além desse limite. Esses deslocamentos mudam a origem do monstro e conservam o valor de `Range` usado pelo jogo.

Em Kardamahal, três classes compartilham o ponto e a passagem tem quatro casas de largura. Mover o centro em até cinco casas por eixo manteria no máximo 28 casas livres. A curva em 69,174 oferece 42. A primeira janela completamente livre fica a 27 casas no eixo X, longe da posição original. O ajuste desloca só a classe 963 até a curva, conserva as classes 964 e 965 e mantém a ordem dos grupos. **Ainda há sete casas bloqueadas na janela dessa curva.** A melhora do terreno disponível não garante que todo sorteio de posição dará certo.

## Aplicação

Na raiz do projeto, a prévia lê os XML, terrenos, portões e o registro de 21/12. Ela aceita a origem conhecida e o estado já aplicado. Qualquer outra alteração de conteúdo interrompe o plano.

```powershell
.\Scripts\Ajustar-Nascimentos.ps1
```

Com GameServer e GameServerCS parados, aplique o plano e atualize o Atlas para refletir os arquivos ativos.

```powershell
.\Scripts\Ajustar-Nascimentos.ps1 -Aplicar
.\Hard\Economia\Atualizar.ps1
```

A aplicação preserva o XML byte a byte fora de `PositionX` e `PositionY` dos sete elementos. Confere os arquivos antes de substituir cada um e tenta reverter em memória os já substituídos se ocorrer falha enquanto os mundos estiverem parados. Nenhum backup é criado. Após a partida, confira no log do novo horário se há `Location Error` combinando mapa, ordem e classe. Para reverter manualmente, com os dois mundos parados, restaure a coluna **Centro anterior** em cada elemento correspondente e atualize o Atlas novamente.

## Outras posições identificadas nas partidas de 22/12

A [primeira partida](evidencias/partida-20261222-082137417.json) mostrou nove falhas diferentes das sete anteriores. A [segunda](evidencias/partida-20261222-082729521.json) indicou mais cinco. O [segundo validador](../Scripts/Corrigir-Posicoes22.ps1) trata esses lotes na ordem do log. As três prévias após as alterações reconheceram todos os 21 pontos como aplicados, sem pendência de escrita.

| Log | Mapa | Ordem | Classe | Centro anterior | Centro atual | Casas livres em 7 × 7 |
|---|---:|---:|---:|---:|---:|---:|
| 08h21 | 24 | 10 | 147 | 60,9 | 49,15 | 28 → 49 |
| 08h21 | 56 | 139 | 557 | 123,22 | 126,22 | 28 → 43 |
| 08h21 | 126 | 121 | 811 | 168,21 | 169,27 | 21 → 27 |
| 08h21 | 128 | 93 | 832 | 93,73 | 97,71 | 28 → 45 |
| 08h21 | 131 | 11 | 845 | 220,58 | 223,58 | 24 → 34 |
| 08h21 | 131 | 261 | 846 | 55,227 | 57,230 | 24 → 33 |
| 08h21 | 132 | 333 | 861 | 63,6 | 62,10 | 28 → 34 |
| 08h21 | 137 | 263 | 905 | 072,131 | 072,135 | 15 → 19 |
| 08h21 | 143 | 344 | 965 | 83,173 | 88,174 | 28 → 28 |
| 08h27 | 125 | 121 | 811 | 168,21 | 169,27 | 21 → 27 |
| 08h27 | 128 | 236 | 833 | 55,218 | 59,214 | 28 → 45 |
| 08h27 | 132 | 334 | 859 | 63,6 | 66,8 | 28 → 30 |
| 08h27 | 136 | 135 | 897 | 137,121 | 143,124 | 14 → 28 |
| 08h27 | 143 | 297 | 964 | 181,74 | 180,70 | 30 → 31 |

Os 14 centros novos têm uma área de 3 × 3 livre. No mapa 136, ordem 135, o trecho inicial do corredor só comportava duas casas de largura. O novo centro fica seis casas a leste e três no outro eixo, no mesmo corredor acessível, com o alcance original de cinco. Nos demais registros o deslocamento por eixo ficou dentro do alcance original. Nos mapas 131 e 143 verifiquei também os hashes que incluem as mudanças anteriores.

Foram mantidos a quantidade, o elemento, a classe e o alcance. Um ponto central livre reduz o risco de falha na escolha de posição pelo servidor. O resultado depende da casa sorteada durante cada partida. Veja o [registro da última leitura](ENTREGA22.md).
