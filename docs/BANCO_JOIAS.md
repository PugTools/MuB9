# Banco de joias

> Atualização de 26/12, às 12h. Consulte a [Central Hard](CENTRAL_HARD.md) para a operação atual, os pré-requisitos e os testes. O histórico abaixo descreve a etapa anterior.

## Consulta da mochila

No jogo, `/joias` mostra os sete valores no chat. Para exibi-los também na sua sessão privada, use `/joias painel`, abra **Portal MU.cmd → Meu painel → Joias** e clique em **Atualizar**. A leitura vale por dez minutos. Repita o comando para atualizar depois de negociar. Nenhuma joia sai da mochila.

O módulo consulta `InventoryGetItemCount`. O teste com dados fictícios confirma a ordem de Chaos, Bless, Soul, Life, Creation, Guardian e Harmony. Confirme dentro do jogo como a função trata uma pilha com mais de uma unidade. O resultado exclui baús, pacotes e Gremory. Depósito, saque e transferência virtuais seguem bloqueados.

Só a opção `painel` grava um resumo em `Hard/Dados/Joias`. Ele contém índices numéricos de conta e personagem, hora e sete quantidades. O último arquivo permanece local até a próxima publicação para o mesmo par de índices. A expiração restringe a exibição no site. Mantenha essa pasta fora do cliente e da distribuição. Uma falha de escrita mantém a consulta no chat e não renova uma leitura anterior.

O portal resolve os dois índices a partir da sessão e do SQL. A rota de leitura `/api/joiasconta` rejeita acessos sem sessão, vínculos ambíguos, linhas truncadas, contagens negativas, data futura ou vencida. A leitura nunca autoriza uma operação econômica.

## Custódia de laboratório

**TESTADO em homologação. BLOQUEADO para o inventário do jogo.** Em `Data/Item/Item.xml` foram encontrados Jewel of Bless, Soul, Chaos, Life, Creation, Harmony e Guardian. O script de criação de MuOnline usa `Character.Inventory` binário. A integração depende de uma operação nativa autorizada que transfira a propriedade e preserve o serial.

`Hard/Transacoes/Bens.cs` controla um único local por serial sintético. O depósito move da mochila para o banco. O saque faz a operação inversa com controle de espaço. A transferência exige que o remetente possua a joia e a conta de destino exista. `SaldoJoia(conta, tipo)` contabiliza unidades soltas e o conteúdo de cada pacote no banco.

`Agrupar` aceita 10, 20 ou 30 unidades do mesmo tipo conforme `limites.json`. Os seriais ficam vinculados ao pacote e perdem a disponibilidade individual. `Desfazer` libera as mesmas unidades no banco do titular e arquiva o agrupamento para manter as referências históricas de vendas. Um pacote em custódia do mercado fica indisponível para saque e desmontagem.

Os [testes](BANCO_ZEN.md) conferem os sete depósitos, tipo desconhecido, quantidade incorreta, pacote de dez, transferência, custódia, desmontagem repetida e saques concorrentes. A custódia do laboratório permanece separada da contagem da mochila.
