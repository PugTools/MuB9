# Baús, lojas e indicações

Desde 26/12, o registro de novos vínculos guarda a data do SQL e o contador de resets de referência. A diferença é calculada sobre os números salvos. A caça só entra a partir do dia seguinte ao vínculo, quando há abate registrado. Cada dia contribui no máximo 86.400 segundos. Vínculos antigos sem referência ficam sem comparação. O portal mantém os indicadores para consulta e não distribui GP.

**IMPLEMENTADO no portal local em 20/12. PENDENTE de validação com conta real.** O [servidor](../Hard/Portal/CarteiraConta.cs) identifica o titular pela sessão autenticada. A [interface](../Hard/Portal/carteira.js) não solicita o login de terceiros.

## Baús e lojas

Em `#carteira`, o jogador vê Zen guardado, Zen e Ruud por personagem, Goblin Points, WCoinC e WCoinP. Pode pesquisar no registro de itens e filtrar lojas por personagem. As leituras consultam `warehouse`, `ExtWarehouse`, `PersonalShopRenewalList`, `PShopItemValue`, `CashShopInventory` e `ItemLog`. As listas de loja, preços, produtos e itens têm limites de 40, 200, 50 e 50 registros. Uma consulta opcional sem tabela, coluna ou autorização indica indisponibilidade.

O valor salvo do produto e o registro de um item não comprovam uma venda finalizada. A visualização do inventário da loja não envolve leitura de binários da mochila. A estimativa de mercado usa as taxas centrais de [regras.json](../Hard/regras.json). O portal não bloqueia itens, não movimenta Zen e não oferece compra. A [custódia](MARKETPLACE.md) permanece em laboratório.

## Indicações

Em `#indicacoes`, use **Gerar meu código**. Uma nova solicitação para a mesma conta devolve o código existente. O convidado acessa o mesmo portal com a própria conta, informa o código e confirma o vínculo. O acesso continua exclusivo ao computador do servidor.

- `GET /api/indicacoes` consulta o código do titular, número de vínculos aceitos, vínculo próprio, meta configurada e contadores de referência. Não gera códigos. O indicador de caça pode incluir tempo sem interação humana.
- `POST /api/convite` exige a sessão, origem, código de proteção do portal e campos válidos. A gravação é limitada a cinco tentativas por conta a cada dez minutos. São recusadas contas administrativas ou bloqueadas, nomes ambíguos, o próprio convite, vínculos circulares, e-mails iguais preenchidos, segundo vínculo e excesso do limite configurado.
- O primeiro registro cria `Hard/Dados/convites.bin` sob a proteção do usuário Windows do portal. A gravação é exclusiva e a substituição do arquivo é atômica. Conserve a identidade do usuário Windows durante a operação. A cópia isolada do arquivo não garante acesso por outro usuário ou computador.
- Os limites ficam em [limites.json](../Hard/Transacoes/limites.json). O vínculo local não é autorização para crédito. Os requisitos de duas horas, primeiro reset e até dez convites são referências de homologação. A entrega exige comprovar atividade, conta distinta e processamento único no GameServer. Não há envio automático de convite nem transferência de GP.
