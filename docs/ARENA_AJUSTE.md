# Arena com menos concentração e mais variedade

Em 26/12, o [perfil de combate](PRIORIDADE_1.md) passou a usar **2.006 monstros**. Os 337 grupos, as 162 classes de treino, os dez chefes e a cobertura de 7.010 casas permanecem. Para conferir a edição instalada, execute `Scripts/Ajustar-Arena.ps1 -ConferirAtual`.

## Histórico de 22/12

O perfil de 22/12 reduz a população configurada de **3.754 para 2.700 monstros** (28,08% a menos). Mantém os 337 grupos, os dez chefes e todas as 112 classes de treino anteriores. Cinquenta classes adicionais da mesma distribuição entram no lugar de reforços repetidos. São **162 classes de treino** no total.

| Grupo de origem no XML | Spots | Antes | Agora |
|---|---:|---:|---:|
| Jaulas A a L | 240 | 2.736 | 1.988 |
| Campos Leste | 72 | 864 | 593 |
| Icarus Red e elites | 9 | 72 | 57 |
| Setores isolados | 6 | 72 | 52 |
| Chefes | 10 | 10 | 10 |
| **Total** | **337** | **3.754** | **2.700** |

O Atlas contabiliza 327 grupos com 2.690 monstros de treino. Os dez grupos de uma unidade são chefes e ficam fora dessa soma. Depois de alterar o XML, atualize também o catálogo do portal e a tabela de indicação de treino do Lua. O perfil de 22/12 já inclui essa sincronização.

## Efeito esperado

| Janela de referência | Maior concentração anterior | Maior concentração no plano |
|---|---:|---:|
| 13 × 13 casas | 123,72 perto de 16, 32 | 69,74 perto de 20, 10 |
| 21 × 21 casas | 266,99 perto de 20, 33 | 150,39 perto de 89, 85 |

A conta distribui cada quantidade uniformemente no retângulo correspondente, incluindo as bordas. Para cada centro livre, somamos a contribuição de todos os retângulos que alcançam a janela. Os máximos são estimativas geométricas. Marcas de renderização, movimento, servidores ocupados, alcance da habilidade e tempo de resposta precisam de observação separada. A queda desses números, por si só, não comprova que uma magia foi corrigida.

Use o [diagnóstico de Arena](../Scripts/Diagnostico-Arena.ps1) para incluir a posição e o ID da magia quando conhecidos. Compare o mesmo personagem, equipamento e habilidade perto do treino de Ghost em X 67, Y 76 e de um ponto com mais concentração. Acompanhe se o efeito visual aparece, se consome mana e se causa dano. Essas observações ajudam a distinguir uma falha de desenho de uma ação rejeitada.

## Como foi distribuída a população

Atribuí pelo menos metade da quantidade anterior a cada grupo comum ou de elite. Distribuí as vagas restantes favorecendo os grupos em áreas de menor concentração nas duas janelas, com uma pequena penalidade proporcional à fração de vagas já ocupadas pelo grupo. Cada grupo de treino recebeu menos monstros. As quantidades finais por ordem estão no [script de ajuste](../Scripts/Ajustar-Arena.ps1) para que cada aplicação use exatamente o mesmo plano.

Somente o segundo reforço de cada trio selecionado troca de classe. A classe nova precisa estar definida em `Monster.xml` como monstro normal, com o mesmo elemento em outro mapa da distribuição. O limite de comparação com o reforço anterior é uma diferença de até 10 níveis, 20% da vida máxima e 12% no índice de experiência. O ajuste preserva local, alcance, direção, elemento e os dados de cada espécie. Não altera tabelas de XP, vida, tempo de renascimento ou drop. Os ganhos por hora podem variar com a quantidade e o tipo de inimigo.

O [validador de terreno](../Ajustes/Arena/Validar-Arena.ps1) identifica o perfil por hash. O novo perfil repete a busca a partir do portão 50 no terreno original e compara cada retângulo com `Ajustes/Arena/posicoes.csv`. Há 7.010 casas distintas cobertas e conectadas à entrada. A faixa de chegada e o campo de futebol permanecem sem centros de nascimento.

## Aplicação local

1. Execute `Scripts/Ajustar-Arena.ps1` sem parâmetros para conferir o plano em memória. A instalação local original e o XML da Arena redistribuída são necessários.
2. Aguarde os dois mundos ficarem vazios, inclusive lojas e ataques offline. Com autorização, feche ambos normalmente. Use `Scripts/Ajustar-Arena.ps1 -Aplicar`. A operação altera somente `Data/Monster/MonsterSetBase/006 - Arena.xml` e confere o SHA-256 antes e depois da substituição. O script de ajuste não cria backup.
3. Rode `Hard/Economia/Atualizar.ps1` para atualizar o Atlas e `Scripts/Perfil-Vip.ps1 -ValidarPrevia` para revisar a geração da tabela de treino. Com o perfil aprovado, atualize o Lua com `Scripts/Perfil-Vip.ps1 -Aplicar -SemBackup -AdiarTestes`. Confira o módulo instalado com `Hard/Nucleo/Testar-Consultas.ps1 -Instalado`.
4. Use `Scripts/Ajustar-Arena.ps1 -ConferirAtual` para validar a versão gravada. Depois da partida, confira as conexões e o log com `Scripts/Conferir-Mapas.ps1`. A verificação de posição depende do log do processo atual.

## Onde encontrar os novos inimigos

Os índices abaixo começam em zero dentro de `SPOT`. O mapa de origem confirma a combinação de classe e elemento. O centro representa o ponto médio aproximado da área de nascimento.

| Ordem | Classe anterior (nível) | Nova classe (nível) | ID | Mapa de origem | Elemento | Centro X, Y | Quantidade |
|---:|---|---|---:|---:|---:|---|---:|
| 2 | Ghost (32) | Yeti (30) | 19 | 002 | 0 | 66, 93 | 10 → 9 |
| 5 | Elite Yeti (36) | Skeleton Archer (34) | 15 | 001 | 0 | 68, 74 | 10 → 9 |
| 8 | Alquamos (75) | Ax Warrior (75) | 294 | 031 | 0 | 57, 66 | 12 → 11 |
| 11 | Queen Rainier (82) | Iron Rider (82) | 352 | 037 | 0 | 68, 93 | 12 → 11 |
| 14 | Mega Crust (78) | Lizard Warrior (78) | 290 | 031 | 0 | 49, 95 | 12 → 11 |
| 17 | Drakan (86) | Beam Knight (84) | 61 | 008 | 0 | 83, 77 | 12 → 7 |
| 22 | Hell Hound (38) | Totem Golem (36) | 423 | 051 | 0 | 31, 91 | 10 → 8 |
| 25 | Hell Spider (40) | Chief Skeleton Warrior (42) | 16 | 001 | 0 | 38, 68 | 10 → 9 |
| 28 | Phantom Knight (96) | Sapi-Duo (96) | 442 | 056 | 0 | 30, 76 | 12 → 9 |
| 31 | Alpha Crust (92) | Queen Bee (92) | 292 | 031 | 0 | 46, 59 | 12 → 9 |
| 34 | Great Drakan (100) | Shadow Pawn (98) | 444 | 056 | 0 | 46, 111 | 12 → 11 |
| 42 | Poison Bull Fighter (46) | Thunder Lich (44) | 9 | 001 | 0 | 13, 91 | 10 → 9 |
| 45 | Dark Knight (48) | Shadow (47) | 36 | 004 | 0 | 29, 111 | 10 → 9 |
| 48 | Death Angel (105) | Orcus (105) | 571 | 080 | 0 | 12, 94 | 12 → 11 |
| 51 | Death Centurion (114) | Rogue Centurion (114) | 332 | 036 | 0 | 22, 111 | 12 → 11 |
| 54 | Necron (109) | Gollock (108) | 572 | 081 | 0 | 12, 110 | 12 → 11 |
| 57 | Schriker (119) | Narcondra (120) | 576 | 081 | 0 | 47, 113 | 12 → 11 |
| 62 | Cursed Wizard (54) | Poison Shadow (50) | 39 | 004 | 0 | 14, 112 | 10 → 9 |
| 68 | Aegis (111) | Crypos (114) | 574 | 080 | 0 | 11, 58 | 12 → 7 |
| 71 | Death Angel (121) | Necron (125) | 335 | 036 | 0 | 20, 56 | 12 → 7 |
| 77 | Schriker (135) | Kentauros Warrior (126) | 554 | 037 | 0 | 32, 113 | 12 → 11 |
| 85 | Death Knight (62) | Death Gorgon (64) | 35 | 004 | 0 | 48, 55 | 10 → 7 |
| 91 | Satyros (85) | Zombie Fighter (90) | 480 | 063 | 0 | 46, 39 | 12 → 8 |
| 97 | Kentauros (93) | Witch Queen (94) | 304 | 033 | 0 | 63, 41 | 12 → 8 |
| 108 | Gigantis (98) | Thunder Napin (97) | 447 | 056 | 0 | 20, 42 | 12 → 7 |
| 111 | Genocider (105) | Burning Lava Giant (111) | 489 | 063 | 0 | 12, 41 | 12 → 7 |
| 117 | Dreadfear (119) | Blood Soldier (117) | 333 | 036 | 0 | 20, 43 | 12 → 7 |
| 125 | Mutant (72) | Death Tree (72) | 308 | 033 | 0 | 31, 36 | 10 → 6 |
| 131 | Shadow Look (104) | Ice Walker (102) | 454 | 057 | 0 | 11, 27 | 12 → 7 |
| 134 | Blaze Napin (107) | Ghost Napin (106) | 448 | 056 | 0 | 11, 55 | 12 → 8 |
| 137 | Sapi Queen (131) | Berserker Warrior (123) | 553 | 037 | 0 | 36, 27 | 12 → 7 |
| 142 | Bloody wolf (76) | Death Rider (78) | 306 | 033 | 0 | 76, 56 | 10 → 8 |
| 148 | Giant Mammoth (112) | Crypta (111) | 573 | 080 | 0 | 59, 34 | 12 → 7 |
| 165 | Blue Golem (84) | Poison Golem (84) | 293 | 031 | 0 | 56, 44 | 10 → 7 |
| 202 | Berserker (100) | Shadow Knight (100) | 445 | 056 | 0 | 4, 10 | 10 → 9 |
| 217 | Shadow Master (137) | Genocider Warrior (129) | 556 | 037 | 0 | 57, 87 | 12 → 9 |
| 222 | Sapi-Tres (102) | Bone Scorpion (103) | 570 | 080 | 0 | 61, 6 | 10 → 8 |
| 225 | Twin Tale (117) | Condra (117) | 575 | 081 | 0 | 65, 39 | 10 → 7 |
| 228 | Dark Mammoth (140) | Ice Napin (135) | 558 | 056 | 0 | 74, 7 | 12 → 10 |
| 266 | Ferea Knight (121) | Ferea Fighter (123) | 732 | 112 | 3 | 85, 44 | 12 → 8 |
| 272 | Deep Dungeon Skeleton Warrior (170) | Deep Dungeon Larva (170) | 770 | 116 | 5 | 81, 59 | 12 → 9 |
| 275 | Deep Dungeon Elite Skeleton War (250) | Deep Dungeon Hell Spider (250) | 774 | 119 | 1 | 95, 66 | 12 → 7 |
| 278 | Deep Dungeon Thunder Lich (275) | Deep Dungeon Poison Bull Fighte (275) | 776 | 120 | 4 | 75, 56 | 12 → 11 |
| 284 | Swarmface (275) | Wooden Beast (275) | 787 | 122 | 1 | 96, 71 | 12 → 7 |
| 287 | Mutton Tile (275) | Swamp Wizard (275) | 788 | 122 | 2 | 95, 83 | 12 → 7 |
| 290 | Bahamut of Abyss (410) | Vepar of Abyss (410) | 833 | 128 | 5 | 83, 90 | 12 → 7 |
| 293 | Silver Valkyrie of Abyss (430) | Medium Bahamut of Abyss (430) | 834 | 129 | 1 | 85, 80 | 12 → 7 |
| 299 | Lizard King of Abyss (460) | Scorched Assasin (470) | 846 | 131 | 3 | 83, 95 | 12 → 7 |
| 323 | Great Drakan (100) | Venomous Chain Scorpion (99) | 569 | 080 | 0 | 38, 9 | 12 → 9 |
| 326 | Schriker (135) | Gigantis Warrior (128) | 555 | 037 | 0 | 66, 29 | 12 → 8 |
