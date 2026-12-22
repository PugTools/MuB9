# VIP por conta no MU B9

Atualizado em 22/12/2026. A seleção vigente inclui Free, Ouro e Diamante. A faixa AL1 está reservada, com os valores Free nos campos geridos pelo perfil. O operador recusa a concessão dessa faixa e a migração de uma conta nela. Os outros planos permanecem somente nos cenários históricos do laboratório. A compra por Pix é opcional e vem desativada. O resgate de GP continua desligado.

## O que está configurado nos dois mundos

| Plano | No jogo | XP normal e Master | Baús | Farm offline | Preço por 30 dias |
|---|---|---:|---:|---:|---:|
| Free | AL0 | 10 | 1 | 4 h | Grátis |
| Ouro | AL2 | 80 | 6 | 16 h | R$ 59,90 |
| Diamante | AL3 | 320 | 10 | 24 h | R$ 149,90 |

**IMPLEMENTADO** nos arquivos dos dois mundos em 21/12. Em cada pasta DATA, os arquivos GameServerInfo de Common, Command e Custom guardam os parâmetros `AddExperienceRate`, `AddMasterExperienceRate`, `CommandWareNumber` e `CustomAttackOfflineMaxUsingTime`. O último usa minutos. O ataque offline está ligado e custa 500.000 Zen nas quatro categorias. A medição do ganho real por abate em cada estágio, do número de baús acessíveis e da duração de uma sessão continua **PENDENTE**.

Os campos de evento e de missão continuam em 5 e o índice de itens continua em 40. O perfil de 21/12 aplica os seguintes valores relativos à configuração Free. A unidade do intervalo nativo de GP não foi confirmada. A configuração preserva o intervalo original de 10 e a proporção dos planos. O índice de Zen é limitado a 1,5 vez o de Free. Os valores efetivos por hora e por abate ainda precisam de medição.

| Categoria | Índice de Zen | GP por ciclo | Chaos +10 e +11 | +12 e +13 | +14 e +15 |
|---|---:|---:|---:|---:|---:|
| Free | 50 | 1 | 60 | 50 | 40 |
| Ouro | 65 | 4 | 66 | 56 | 46 |
| Diamante | 75 | 6 | 70 | 60 | 50 |

Sem ajustes nas combinações automáticas. O simulador usa a base Free antes de somar qualquer bônus. A duração de loja offline por categoria, as tags, os mapas VIP, o drop multiplicado e a isenção de Helper continuam em estudo. As metas estão em [regras.json](../Hard/regras.json).

## Conferir o VIP no jogo e no portal

- Use `/vip` para consultar nome, faixa, baús e farm. Para um VIP, a consulta exibe a validade se a API entregar texto de data reconhecível. Caso contrário orienta consultar o painel. `/rates` mostra os índices configurados para sua conta.
- Abra **Portal MU.cmd** e acesse **Planos VIP** para comparar qualquer par dos três planos ou simular 30 dias. Em **Minha conta**, o portal usa o relógio do SQL, informa o plano efetivo, mostra aviso nos três dias finais e consulta até 30 concessões locais confirmadas. O painel administrativo exibe contagens agregadas.
- A página da conta considera Free após o vencimento. A rotina nativa `WZ_GetAccountLevel` grava a volta ao Free quando consultada após o prazo. Ainda é preciso observar quando o jogo atualiza os benefícios de uma sessão já aberta.

## Conceder dias localmente

1. Abra **Gerenciar VIP.cmd**, localize o login e selecione a conta. A consulta não solicita a senha do jogador. Os dois mundos, o Manager e o SQL podem continuar ligados.
2. Para conceder VIP, peça que o titular saia do jogo e encerre a loja e o ataque offline. Os outros jogadores podem continuar jogando.
3. Escolha Ouro ou Diamante e a duração de 1, 7 ou 30 dias. Use **Revisar concessão** e confira o login e o novo vencimento. Apenas **Confirmar concessão** envia a alteração. Se o estado mudou, atualize a consulta e confira de novo.
4. Confira o resultado no painel antes de orientar o jogador a entrar. Se houver uma reserva sem confirmação, confira o histórico e o registro SQL antes de tentar de novo.

A renovação soma dias ao vencimento atual. Ao subir de Ouro para Diamante, o tempo restante passa para Diamante e os novos dias são acrescentados. Para voltar a um plano inferior, aguarde o vencimento. O processo recusa a faixa AL1 reservada.

O [painel](../Scripts/Painel-Vip.ps1) usa o [operador local](../Scripts/Vip-Local.ps1). A alternativa no Windows PowerShell é `./Scripts/Vip-Local.ps1 -Assistente`. O histórico protegido em `Hard/Dados/Vip` pertence ao usuário Windows do operador. Não apague reservas para repetir uma concessão.

## Perfil global e compras

A concessão individual altera a conta no SQL. A alteração da tabela global de benefícios dos mundos é uma operação separada de manutenção em [Perfil-Vip.ps1](../Scripts/Perfil-Vip.ps1). Para conferir os benefícios instalados, veja o [perfil](../Hard/Vip/perfil.json).

O jogador solicita 30 dias pelo [VIP por Pix](PIX.md). A confirmação pelo Mercado Pago e a entrega só operam com a configuração do recebedor. O histórico de laboratório em `Hard/Transacoes` não autoriza concessões.

## Verificações isoladas

Os scripts [Testar-Gravacao](../Hard/Vip/Testar-Gravacao.ps1) e [Testar-Entrega](../Hard/Vip/Testar-Entrega.ps1) exercitam a concessão e a entrega com dados de laboratório. O comando `./Scripts/Painel-Vip.ps1 -Verificar` confere o carregamento e a consulta sem conceder VIP.
