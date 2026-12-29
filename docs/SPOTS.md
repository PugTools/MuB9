# Arena, Swamp of Darkness e Twisted Karutan

## Conferência de 21/12 às 15h42

A [verificação dos mapas](evidencias/mapas-20261221-154211930.json) preservou 337 grupos na Arena e 3.754 monstros configurados. Nenhum erro de posição no mapa 6. Os dois mundos estavam vazios quando receberam as mudanças. Foram alteradas somente as coordenadas dos dois elementos MONSTER indicados abaixo em `Data/Monster/MonsterSetBase`.

| Arquivo | Ordem log | Ordem XML | Classe | Antes | Depois | Acesso |
|---|---:|---:|---:|---|---|---|
| 036 - Kalima 7.xml | 18 | 18 | 332 | 92,6 | 92,18 | Portão 116 |
| 124 - .xml | 83 | 47 | 816 | 120,94 | 124,93 | Portão 601 |

Cada centro tem 49 casas com atributo zero na vizinhança de 7 × 7 e ligação com o portão. No mapa 124 o outro arquivo `124 - Cubera Mine 2.xml` possui um elemento semelhante em ordem diferente. Ele foi preservado. As posições dos mapas 131 e 143 continuam em observação porque falta uma área totalmente livre no alcance original. As ocorrências em 2 e 132 eram isoladas.

Na [partida seguinte](evidencias/partida-20261221-154211560.json) os dois pontos corrigidos não voltaram a falhar. Foram observadas outras cinco ocorrências no mundo normal, nos mapas 1, 7, 29, 37 e 138. O CS não teve erros de posição.

## Histórico

**TESTADO na partida de 17/12/2026 às 20h09.** O mundo mostrou 18.393 de 20.000 monstros com JoinServer e DataServer conectados. A margem de 1.607 pode variar conforme eventos. Falta conferir no cliente e medir em horário de pico.

| Mapa | Entradas de grupo | Monstros previstos incluindo individuais | Erros às 23h21 de 16/12 | Erros na última partida |
|---|---:|---:|---:|---:|
| 6 Arena | 337 | 3.754 | 994 | 0 |
| 122 Swamp of Darkness | 65 | 527 | 52 | 0 |
| 142 Twisted Karutan | 105 | 310 | 45 | 0 |

[Registro da partida](evidencias/mapas-20261217-200953487.json) e [planta da Arena](evidencias/arena-1366.png). No portal, abra Atlas, Arena. Entrada no nível 50 por 10.000 Zen. A chegada fica em X 62, Y 117. Perto de X 67, Y 76 há grupos de Ghost. O mapa exibe os 327 grupos comuns e de elite com 3.744 monstros. A configuração também prevê dez chefes, omitidos da planta. A IA, as recompensas e o renascimento desses chefes fora do mapa de origem ainda precisam de prova no jogo.

## Intervenção

A Arena já continha grupos acumulados na mesma posição e campos além do terreno alcançável. A revisão distribuiu os 337 inícios em retângulos distintos, com sobreposição parcial e 7.010 casas acessíveis cobertas. Ficaram livres de centros de nascimento a faixa do portão e o campo de futebol. Foi usado Terrain7.att, com busca de células conectadas ao portão 50 e exclusão das zonas seguras. Os textos de grupos indicam a origem, sem garantir permanência na mesma jaula.

Em Swamp, a primeira revisão eliminou os retângulos impossíveis, mas sobraram cinco falhas em posições individuais. A revisão final considerou a vizinhança em que o jogo sorteia o ponto. São 197 linhas reposicionadas no plano final. Em Twisted Karutan foram corrigidos 15 grupos próximos às bandeiras. Os NPCs ficaram intactos. A comparação XML manteve ordem, classe, quantidade, alcance, direção e elemento.

## Rastreabilidade

Arquivos ativos em `Server season 20.2-3/Data/Monster/MonsterSetBase`. Os originais ficam em `Backup/Hard/Arena-20261216-234236689` e `Backup/Hard/Mapas-20261217-095324162`. A versão intermediária do mapa 122 está em `Backup/Hard/Mapas-20261217-095551226`. Preserve essas pastas para comparar futuras revisões.

Execute os scripts `Ajustes/Arena/Validar-Arena.ps1` e `Ajustes/Arena/Validar-Mapas.ps1` sem argumentos para validar o terreno. O parâmetro -Aplicar só deve ser usado para origens reconhecidas depois de conferir a versão. O [comparador](../Scripts/Conferir-Mapas.ps1) lê o log do dia em que o processo iniciou, confere o atlas, os atributos e as conexões. Com -Registrar cria uma nova evidência. Use depois que o mundo carregar.

Na leitura da manhã, outras 16 falhas ocorreram nos mapas 1, 7, 33, 38, 56, 100, 125, 128, 131, 132 e 143. São de uma a três por mapa nessa partida. Comparar em novas inicializações antes de mover pontos de evento ou aumentar a lotação. A ausência de erros nos três mapas corrigidos vale para a amostra registrada.

## Conferência após correções nos demais mapas

Os [11 reposicionamentos e a limpeza do XML](POSICOES.md) passaram pela nova partida sem repetir o erro nas doze combinações de mapa e ordem. A [leitura dos dois mundos](evidencias/partida-20261217-200951566.json) ainda contém 15 falhas em outros pontos do mundo normal, inclusive em outra posição de Crimson Icarus, e 46 em CS. Destas, 45 são de Crywolf e uma de Land of Trials. O log também registra a correção automática dos ovos de Raklion.

O mapa 34 referencia `Terrain35.att` em MapAttribute.xml. Existem somente os arquivos com sufixos PEACE, OCCUPIED e WAR. Os arquivos do cliente em World35 são EncTerrain, de tamanho e formato diferentes. Não se comprovou qual estado a build usa durante a carga inicial. Nenhum terreno foi trocado. A [conferência de Crywolf](../Ajustes/Arena/Crywolf/Conferir.ps1) lê as janelas sem alterar as posições.
