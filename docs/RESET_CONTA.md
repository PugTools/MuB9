# Prévia privada de reset Hard

> Atualização de 26/12, às 12h. Consulte a [Central Hard](CENTRAL_HARD.md) para a operação atual, os pré-requisitos e os testes. O histórico abaixo descreve a etapa anterior.

Abra o portal local pelo `Portal MU.cmd`, entre na sua conta e acesse `#resetconta`. Escolha um personagem. A consulta mostra os níveis e o Zen que ainda faltam, o custo do próximo reset e o saldo que restaria na mochila. Use **Atualizar** para ler o último salvamento do jogo.

## Distribuição de pontos

Os campos de peso permitem simular a divisão dos pontos acumulados por reset a partir dos atributos iniciais da família. Pesos iguais repartem os pontos igualmente. Se o total não for divisível, a parcela restante segue a ordem dos maiores restos e, em empate, a ordem dos atributos. Apenas a família Dark Lord tem o campo Comando.

A página compara atributos salvos, base da classe, pontos distribuídos e valor projetado. Ela avisa quando a capacidade total da classe ou o limite de 65.000 em um atributo seria ultrapassado. Os pesos ficam na página e são descartados ao atualizar ou mudar de personagem.

## Origem e limites da consulta

- `GET /api/resetconta` usa a conta da sessão. A consulta parametrizada em [ResetConta.cs](../Hard/Portal/ResetConta.cs) reutiliza a seleção de titulares de [ProgressoConta.cs](../Hard/Portal/ProgressoConta.cs). Nenhum nome de personagem é recebido pelo endpoint. Em homologação a resposta informa o modo de teste e a execução desativada, sem consultar personagens.
- [reset-conta.js](../Hard/Portal/reset-conta.js) usa [regras.json](../Hard/regras.json), [classes.json](../Hard/Nucleo/classes.json) e a projeção do painel. O próximo número é `ResetCount + 1`. O perfil prevê 1.700 níveis e 500 pontos por reset, com o mesmo custo para todos os planos. Apenas o Zen da mochila entra no cálculo.
- A estimativa soma `cLevel` a `MasterLevel`. Sem registro Master, a página sinaliza a ausência e estima zero nessa parcela. A tabela avançada guarda pontos, sem nível separado confirmado. Pontos das árvores e frutos aparecem como referência, sem conversão em níveis ou bônus permanentes.
- O inventário aparece apenas como presença de dados. O portal não recebe os binários de itens ou habilidades. A presença de uma loja ou de uma linha de restauração offline não comprova atividade atual. O estado da sessão se refere à conta inteira.
- A leitura de loja exige uma única linha de `AccountCharacter` para o login e confere o respectivo `AccountIndex` junto ao nome e ao índice do personagem. Um vínculo ausente ou ambíguo aparece como indisponível.

**A página só faz consultas.** O reset manual e o automático continuam indisponíveis. Para executá-los com segurança, ainda falta confirmar a compatibilidade de mapas, classe, árvores, equipamentos e pontos permanentes no nível inicial e a gravação conjunta de custo e progresso. Veja [Reset Hard](RESET.md).
