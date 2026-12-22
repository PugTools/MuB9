# Mural das lojas pessoais

Abra **Portal MU.cmd → Mercado**. A lista é local. Use nome do item, código do catálogo ou personagem para buscar. Os filtros separam tipo de venda, joias e teto do valor. O tipo é o código salvo pelo jogo. Confirme no cliente a moeda e todos os atributos antes de comprar.

## Como divulgar

1. Coloque o item à venda na loja pessoal dentro do jogo. Aguarde o salvamento da posição e do preço.
2. Com a mesma conta no portal, abra **Mercado → Meus anúncios** e selecione uma posição reconhecida.
3. Encontre o item no catálogo pelo nome ou pelo código. Se desejar contribuir para o histórico, marque a opção de registro. Ela começa desmarcada e volta a ficar desmarcada ao trocar o item ou a posição. Confira os dados e autorize a divulgação. Se a posição tiver mudado, atualize a seleção.
4. Para cancelar, use **Retirar**. A remoção afeta somente o mural.

O mural consulta a posição na loja e o preço salvo. O vendedor identifica o item correspondente. A oferta não assegura que a loja esteja aberta, que o item declarado corresponda ao inventário ou que a venda ainda seja possível. A compra, a cobrança e a entrega ocorrem no cliente.

## Histórico de preços pedidos

Abra **Mercado → Histórico** ou use **Ver histórico** em uma oferta. A segunda opção já filtra pelo código. A consulta permite pesquisar nome ou código e filtrar por intervalo de datas, tipo de venda, combinação exata de joias e evidência de identificação. O resumo mostra a faixa de valores e o número de dias registrados apenas quando coincidem código, tipo e quantidades de Bless, Soul e Chaos.

**Os valores representam pedidos dos vendedores.** A consulta não informa preço de venda concluída, volume negociado, estoque, nível de melhoria ou atributos. Um item excelente pode aparecer junto de um comum que tenha o mesmo código.

- **Só declarado** indica um código selecionado pelo vendedor e existente uma única vez no catálogo `Data/Item/Item.xml`.
- **Nome no registro** indica ainda que havia um único `ItemLog.SN` que correspondia ao `PShopItemValue.Serial` da oferta. Esse registro precisa trazer a mesma conta e personagem, data válida até a consulta e o nome exato e único do catálogo, sem risco de truncamento no campo. Essa coincidência não comprova a identidade atual do objeto na loja. A consulta não examina os bytes do inventário.

O registro ocorre somente após uma autorização adicional no momento da publicação. Anúncios anteriores, posições não divulgadas e anúncios sem a opção marcada ficam fora. Cada linha contém somente dia no calendário de São Paulo, código do catálogo, indicador de coincidência, tipo, valor e três valores de joias. A lista exclui login, personagem, posição, serial, hora e identificador de anúncio. Combinações iguais no mesmo dia aparecem uma vez. Se algum desses anúncios tiver nome coincidente, o registro conjunto exibe essa informação.

O portal oferece até 2.000 registros dos últimos 30 dias em `GET /api/mercado`, no campo `historico`. O campo `ofertas` permanece reservado aos anúncios temporários, com o personagem autorizado. O histórico permanece após a retirada do anúncio e após o encerramento do portal. O arquivo local `Hard/Dados/precos-loja-v1.bin` usa proteção do Windows vinculada ao usuário. O portal oculta datas vencidas na leitura e descarta esses registros na próxima gravação. Se não conseguir ler o arquivo protegido, exibe indisponibilidade e preserva o original. A falha de gravação é informada separadamente da publicação no mural.

## Limites e dados

Cada seleção pertence à sessão e vale por até cinco minutos. Cada divulgação dura até 30 minutos. O portal aceita até dez anúncios por conta e 150 no total. O vendedor pode sair da sessão e manter os anúncios até o vencimento. Fechar o processo do portal encerra as divulgações. Uma mudança observada de preço ou de posição invalida a divulgação. Se o identificador do vendedor expuser seu login ou se a propriedade não puder ser conferida, a posição é omitida.

[Consulta e validação](../Hard/Portal/Mercado.cs) usam AccountCharacter, PersonalShopRenewalList, Character e PShopItemValue da mesma instalação. [Interface](../Hard/Portal/mercado.js). A homologação cobriu respostas sem login, bloqueio de escrita, esquema e tela vazia. A publicação com uma loja real permanece pendente. O [leilão com custódia](MARKETPLACE.md) permanece no laboratório.

O módulo de homologação do histórico usa apenas dados sintéticos em memória para conferir datas, campos permitidos, repetição e ofertas com valores distintos. O retorno `historicoIsolado` existe somente nessa compilação. A gravação de um anúncio real, a conferência no registro e a persistência em disco exigem validação separada.
