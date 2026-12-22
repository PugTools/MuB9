# Atualização de 22/12/2026

## Gerenciamento

Abra **Gerenciar VIP.cmd**. O painel oferece busca, situação da conta, prazo, revisão da alteração e configuração do Pix. A concessão individual mantém os mundos ligados. Só a conta escolhida precisa sair do jogo e encerrar loja e ataque offline. Consulte as [regras do operador](SISTEMA_VIP.md).

## Compras no portal

O acesso fica em **Portal MU.cmd → VIP por Pix**. Há duas opções de 30 dias, Ouro por R$ 59,90 e Diamante por R$ 149,90. A confirmação automática depende da API do Mercado Pago. As cobranças reais estão desligadas nesta instalação. Consulte o [guia de configuração e operação](PIX.md).

## Arena

O mundo normal recebeu [o novo perfil de treino](ARENA_AJUSTE.md). A quantidade caiu de 3.754 para 2.700 e a variedade de treino subiu de 112 para 162 tipos. Os dez chefes foram mantidos. O ajuste preservou as tabelas de XP e de drop. A estimativa de concentração máxima numa área de 21 × 21 casas caiu de 267 para cerca de 150.

O teste em repouso registrou fila zero. A falha intermitente de magia não foi reproduzida com um personagem em combate. Se ela ocorrer, anote a hora, a magia, a posição, o consumo de mana e se houve dano. O comando `./Scripts/Diagnostico-Arena.ps1 -Segundos 15` permite medir o intervalo durante o jogo. Na inicialização das 18h42 houve cinco falhas de posição fora da Arena.

## Posições fora da Arena

Quatro centros individuais foram revisados na rodada das 19h01. Todos têm as nove casas centrais livres, no mesmo corredor acessível, sem mudar classe, elemento, quantidade ou alcance. Para conferir a instalação original, use `./Scripts/Corrigir-Posicoes22.ps1 -PartidaNoite` em modo de leitura. O script compara os registros e os arquivos dessa instalação.

| Mapa | Classe | Centro anterior | Novo centro | Casas livres em 7 × 7 |
|---|---:|---:|---:|---:|
| Kalima 3 | 186 | 92, 6 | 95, 10 | 28 → 47 |
| Kalima 6 | 271 | 60, 9 | 55, 12 | 28 → 46 |
| Scorched Canyon | 845 | 199, 118 | 202, 119 | 28 → 38 |
| Old Kethotum | 892 | 81, 73 | 82, 76 | 27 → 40 |

O centro de Cubera Mine 1, classe 816, ficou no lugar. As alternativas de núcleo livre dentro do alcance coincidiam com outros grupos. Na partida seguinte, nenhum dos quatro pontos ajustados reincidiu. O mundo normal registrou sete falhas em outros pontos. As combinações de mapa e ordem foram 25/10, 27/10, 27/18, 29/14, 128/133, 130/59 e 136/210. A Arena e o mundo CS não registraram falha de posição.

## Verificações e limites

Foram verificadas as consultas do painel, a concessão em ambiente SQL isolado, a entrega com dados fictícios e 104 respostas HTTP de laboratório. O teste de interface percorreu 26 telas e estados. O portal local respondeu com os dois mundos e o SQL disponíveis. Nenhum teste concedeu VIP a uma conta real ou movimentou dinheiro. A publicação do código não disponibiliza o servidor de jogo pela internet.
