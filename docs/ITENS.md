# Catálogo de itens e lojas

**IMPLEMENTADO no código. PENDENTE de validação em uso.** No Portal MU, abra a Wiki e escolha **Itens e lojas**. A consulta pública usa o catálogo do servidor e as referências disponíveis no atlas.

## Como encontrar um item

| Busca | Resultado esperado |
|---|---|
| `#itens` | Catálogo com filtros por categoria, classe, nível exigido, origem da oferta e NPC |
| `#itens/5-151` | Ficha do Temple Guard Wizard Staff |
| `#itens/npc-251` | Ofertas registradas para Hanzo e suas coordenadas públicas |
| `5-151` ou `5/151` na pesquisa | Seção 5, índice 151 |
| `2711` na pesquisa | ItemIndex correspondente ao cajado no editor |

Para um número isolado, a busca considera o ItemIndex, calculado por seção × 512 + índice. Para filtrar por ID de vendedor, escolha o número na lista de NPCs. A pesquisa textual compara o nome em português, o original, a categoria e o vendedor. A lista exibe 24 itens por página.

O filtro de classe inclui os itens que possuem um código positivo para aquela família. O de nível usa o requisito básico `RequireLevel` de `Item.xml`. Um campo ausente aparece como traço. Ao aplicar um limite de nível, a lista exclui fichas sem esse requisito informado. As melhorias podem alterar as exigências no cliente.

## Como ler a ficha

O cajado selecionado no editor ocupa **uma coluna por quatro linhas**. No arquivo desta edição, o requisito básico é nível 1.500, 176 de Força e 61 de Agilidade. O parâmetro `DW` tem valor 5. A durabilidade normal está em zero e a mágica em 100. Esses valores descrevem a ficha de referência do item. O portal não cria equipamentos nem grava durabilidade no personagem.

Os nomes de evolução vêm do catálogo de classes. O código da família continua visível para conferência no arquivo. As traduções seguem os glossários da instalação quando disponíveis e mantêm a grafia original pesquisável.

### Ofertas

- As lojas de NPC exibem vendedor, aba, melhoria, sorte, habilidade e opção. O preço em Zen deve ser conferido no jogo.
- Os links de mapa cruzam o ID do NPC e as restrições de mapa e coordenadas da loja com o atlas. Uma loja sem posições públicas continua pesquisável.
- O quadro de Ruud conserva o código de classe, o valor e a quantidade conforme as ofertas publicadas. Um zero no campo de quantidade não permite deduzir quantas unidades o NPC entrega.
- Os filtros se combinam. Ao selecionar uma loja de NPC e a origem Ruud ao mesmo tempo, a lista exige que o item apareça em ambas. Use **Limpar filtros** para recomeçar.

### Possíveis drops

O bestiário expõe os nomes dos itens por monstro. A ficha localiza correspondências pelo nome original completo e sinaliza nomes repetidos no catálogo. Os links mostram os mapas em que a criatura aparece. Eles não garantem a queda do item em todos os mapas, nem informam sua chance.

## Fontes e limites

O [frontend](../Hard/Portal/itens.js) consulta `/api/itens`, `/api/classes` e o [atlas](../Hard/Economia/Catalogo.cs). Na ausência do atlas, o catálogo mantém os requisitos e as ofertas. Os dados de referência vêm de `Server season 20.2-3/Data/Item/Item.xml`, `ShopManager.txt`, `ShopRuud/RuudShop.txt` e das lojas da edição. As traduções usam `Ajustes/PT-BR/Ferramentas/Nomes-itens.tsv` e `Nomes-NPCs.csv`.

A tela só consulta dados públicos. Nenhum preço, inventário, personagem, NPC ou registro de banco foi alterado. A validação do catálogo no navegador ficou adiada conforme solicitado.
