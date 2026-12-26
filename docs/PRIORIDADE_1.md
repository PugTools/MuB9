# Prioridade 1 • 26 de dezembro de 2026

O último início local registrou os dois mundos no ConnectServer, com conexão ao JoinServer e ao DataServer. O mundo normal carregou 16.660 monstros para uma capacidade de 20.000. Os dois mundos carregaram os comandos e as consultas Lua. Os registros desta partida continham zero erros de posição. No CS, o próprio emulador comunicou uma correção automática dos ovos de Raklion.

## Arena

| Indicador | Perfil anterior | Perfil aplicado |
|---|---:|---:|
| População configurada | 2.700 | 2.006 |
| Monstros de treino | 2.690 | 1.996 |
| Chefes | 10 | 10 |
| Tipos de treino | 162 | 162 |
| Grupos | 337 | 337 |
| Pico estimado em 21 × 21 casas | 150,4 | 109,9 |
| Pico estimado em 13 × 13 casas | 69,7 | 48,0 |
| Pico estimado em 7 × 7 casas | 32,4 | 18,0 |

A distribuição reduz sobreposições e preserva os retângulos, o alcance de visão 10, o preço da viagem, as características de cada monstro, a XP e as taxas de drop. As quantidades menores podem mudar o rendimento por hora. A estimativa divide a população de cada grupo entre as casas livres e soma as contribuições na janela. O número real varia com o sorteio, o deslocamento e o combate.

Em jogo, use `/treino iniciar` na Arena, lance a habilidade e consulte `/treino medir`. A consulta inclui abates, o número de chamadas recebidas por `OnValidateSkillUse` e o ID mais recente quando o evento chega ao Lua. O observador devolve o retorno padrão do módulo, sem modificar o custo, a recarga ou o alvo. A falta de chamadas pode indicar que a versão do emulador não emite o evento. Uma chamada não prova que houve dano. Use `/treino cancelar` para encerrar. A saída do personagem limpa a medição.

## Nascimentos

A primeira rodada reposicionou 319 centros em 37 arquivos de 36 mapas. Onze centros de monstros comuns estavam bloqueados. O algoritmo limita a busca a áreas de combate alcançáveis, com margem dos portões. Preserva NPCs, armadilhas, quantidade, classe, elemento, direção e alcance. A primeira partida ainda registrou uma falha em Scorched Canyon e duas em Crimson Icarus.

A segunda rodada limitou o sorteio de 325 registros a retângulos de solo livre, cada um com quantidade 1. A área inclui o centro anterior. As rodadas se sobrepõem. Os 325 registros não representam monstros extras. Os comentários B9 permitem associar a nova ordem às posições históricas. Outros pontos individuais continuam sujeitos ao sorteio do emulador. Confira os logs a cada partida.

## Evolução, reset e reconexão

O [catálogo das classes](CLASSES.md) cruza os níveis e requisitos de cada família com as instâncias das missões, recompensas de evolução, árvores, equipamentos e habilidades. A evolução aos 150 usa as missões 0 e 1, exceto nas quatro famílias que pulam a etapa. A seguinte começa na missão 4 aos 380 e termina na 6 aos 400. As missões 7 a 9 e 10 a 12 concluem as etapas de nível 800 e 1.200.

Abra **Portal MU → Central Hard → Reset** para programar uma vez, repetir ou pausar. O chat orienta o jogador com `/resetinfo`, `/autoreset` e `/reset auto`. A [Central](CENTRAL_HARD.md) exige a comprovação de compatibilidade do estado atual, 400 níveis normais e 1.300 adicionais, Zen suficiente e pelo menos dois minutos fora do jogo, sem loja nem ataque offline. A fila filtra sessões ocupadas e a transação revalida as condições. O custo superior ao teto aceito exige nova confirmação.

O reset repõe os atributos iniciais e concede 500 pontos por reset acumulado mais os permanentes validados. A persistência dos dados de equipamento e das árvores não garante que o cliente permita usar cada item ou magia no nível 1.

| Conferência | Resultado |
|---|---|
| SQL do portal em tabelas temporárias | 15 resets manuais e 15 automáticos, com reenvios, recusas no nível 1.699, sessão ativa e desconexão recente. Dados sintéticos de tamanho nativo preservados. |
| Matriz de custos isolada | 15 famílias × 16 faixas, com reversões e proteção contra cobrança repetida |
| Lua 5.4.4 | 384 verificações de regras e 841 verificações com o ScriptCore instalado, incluindo saída e nova entrada simuladas |
| Portal | 57 telas em memória e 32 limites de custo. A API local retornou 15 famílias e 56 evoluções. |
| Rede | O ConnectServer respondeu em duas conexões pelo endereço do próprio PC anunciado na lista. A conexão TCP direta ao GameServer, sem sessão iniciada no cliente, foi encerrada antes do login. |

Falta confirmar o combate na Arena, o ciclo de missões, o uso dos equipamentos após o reset e a reconexão de personagem no cliente. Nenhuma conta real foi usada nos testes.

## Conferência local

Execute no Windows PowerShell de 64 bits, a partir da raiz da instalação, com os dados da mesma edição. Os comandos abaixo não alteram personagens.

```powershell
.\Scripts\Ajustar-Arena.ps1 -ConferirAtual
.\Scripts\Ajustar-Centros.ps1 -ConferirAtual
.\Scripts\Conferir-Partida.ps1
.\Scripts\Conferir-Mapas.ps1
.\Scripts\Diagnostico-Arena.ps1 -Segundos 3 -X 89 -Y 85
.\Hard\Nucleo\Testar-Consultas.ps1 -Instalado
.\Hard\Nucleo\Testar-Nucleo.ps1
.\Hard\Nucleo\ResetIsolado.ps1
.\Hard\Transacoes\Testar-Central.ps1
```

O código público não inclui os arquivos do emulador, os bancos ou os registros da instalação. As verificações de mapa dependem do material local. Os lotes de escrita são restritos às revisões de origem verificadas do projeto.
