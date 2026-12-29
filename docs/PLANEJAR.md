# Planejar atributos no portal

**IMPLEMENTADO no código. PENDENTE de validação.** Página privada `#planejar` no Portal MU. O arquivo [planejar.js](../Hard/Portal/planejar.js) usa a conta da sessão. Nenhuma distribuição é enviada ao servidor pelo portal.

## Comparar com um item

Na [ficha do item](ITENS.md), escolha **Comparar com meu personagem**. O planejador mostra a família, o estágio de referência, o nível e o que falta por atributo. A opção **Preencher a simulação com o que falta** exige família com referência, dados completos, saldo, nível e pontos suficientes. O botão preenche a divisão exata e mantém o envio dos comandos a cargo do jogador. Confirme a evolução, as opções de melhoria e os bônus do equipamento no cliente. Por exemplo, `#planejar/5-151` abre essa comparação para o cajado do editor.

## Como usar

1. Entre no painel e abra **Atributos**. Filtre pela classe base e escolha um dos personagens da própria conta. Ao trocar de personagem, a página descarta o plano anterior.
2. Confira no jogo os pontos com `/pontos` e o saldo da mochila com `/zen`. A ficha do portal usa o último salvamento. Se os números divergirem, espere o salvamento e use **Atualizar** antes de prosseguir.
3. Em **Por pesos**, escolha quantos pontos usar e uma proporção inicial. É possível dividir em partes iguais, seguir o exemplo do projeto, priorizar um único atributo ou editar os pesos. Em **Pontos exatos**, informe o acréscimo desejado por atributo. Zeros preservam os valores atuais.
4. Confira a prévia. Cada linha mostra valor atual, acréscimo, valor previsto e taxa em Zen. O portal só oferece os botões de cópia quando há recursos para o plano inteiro.
5. Copie e cole cada comando separadamente no chat do personagem correto. Aguarde a confirmação e pelo menos um segundo entre comandos. Caso algum falhe, confira os valores atualizados antes de continuar. Cada comando tem sua própria cobrança. O plano inteiro não é uma transação única.

## Regras aplicadas

A página lê as taxas de `servicos.atributoBase` e `servicos.atributoPonto` em [regras.json](../Hard/regras.json), além das faixas reconhecidas pelo [perfil](../Hard/Vip/Perfil.cs). Se a conferência de custos estiver ausente da resposta de regras, a página aceita apenas os valores do Lua desta edição, 10.000 Zen por comando mais 10 Zen por ponto.

Exemplo de cálculo com 1.000 pontos e pesos 2, 3, 1, 4, 0, na ordem Força, Agilidade, Vitalidade, Energia e Comando.

| Comando | Acréscimo | Taxa em Zen |
|---|---:|---:|
| `/f 200` | 200 | 12.000 |
| `/a 300` | 300 | 13.000 |
| `/v 100` | 100 | 11.000 |
| `/e 400` | 400 | 14.000 |
| Total | 1.000 | 50.000 |

Os pesos seguem o método dos maiores restos de [Progresso.lua](../Hard/Nucleo/Progresso.lua). A divisão toma a parte inteira de cada proporção, distribui as sobras em ordem decrescente da parte fracionária e resolve empates pela ordem dos campos. O jogador escolhe como corrigir um excesso de capacidade. A página não transfere pontos para outro atributo por conta própria.

- Cada peso vai de 0 a 65.000. Pelo menos um precisa ser positivo. A quantidade efetiva de cada comando vai de 1 a 65.000 e o atributo final tem teto de 65.000.
- A família é identificada no [catálogo](../Hard/Nucleo/classes.json) pelo bloco de 16 códigos do banco. Somente Dark Lord e suas evoluções, família 4, recebem o campo Comando e podem copiar `/c`.
- Pontos e Zen vêm do personagem selecionado. A soma dos acréscimos não pode superar os pontos livres. O custo total precisa caber no saldo da mochila. O planejamento limita os contadores de entrada e as taxas individuais ao intervalo inteiro positivo de 32 bits com sinal, admitindo saldos e pontos iguais a zero.
- O [Lua do servidor](../Hard/Vip/Consultas.base.lua) verifica os valores atuais, a classe e o estado do personagem a cada envio. O personagem precisa estar conectado, vivo e fora de renascimento, teleporte ou transição de mapa.

O planejamento é local à tela. Não agenda comandos, não ativa reset automático e não usa SQL de escrita. A cópia depende do recurso de área de transferência do navegador. Se ele estiver indisponível, digite no chat o comando visível.

## Registro da etapa

As fontes de leitura foram o [Projeto Master](PROJETO_MASTER.md), os módulos Lua acima, as regras do perfil, a resposta de conta em [Api.cs](../Hard/Portal/Api.cs) e os componentes de [hard.js](../Hard/Portal/hard.js). Os arquivos desta funcionalidade são o fragmento e este guia. A integração da rota pertence ao portal. Nenhum dado do jogo ou do banco foi alterado. A etapa de validação ficou adiada por solicitação do responsável.
