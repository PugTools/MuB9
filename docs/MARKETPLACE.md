# Mercado e leilões

> Atualização de 26/12, às 12h. Consulte a [Central Hard](CENTRAL_HARD.md) para a operação atual, os pré-requisitos e os testes. O histórico abaixo descreve a etapa anterior.

O [mural das lojas pessoais](MERCADO_NATIVO.md) está no portal local desde 21/12/2026. As operações abaixo são exclusivas do laboratório.

**TESTADO em homologação. Integração nativa e portal transacional BLOQUEADOS.** A implementação em `Hard/Transacoes/Bens.cs` movimenta somente itens sintéticos. O limite de preço da simulação é 2 bilhões de Zen. A única moeda aceita é Zen. Não houve alteração de loja pessoal ou inventário real.

- `Anunciar` exige posse e transfere o serial para custódia exclusiva. `Buscar` filtra nome, atributos, preço e situação. As vendas preservam preço final, comprador, vendedor, taxa e horário.
- `Comprar` confirma o preço apresentado. A venda deduz o valor do banco do comprador, credita o vendedor e desconta a taxa de 3% prevista em `Hard/regras.json`. Na simulação a taxa é arredondada para cima até o Zen inteiro.
- `Lance` exige leilão aberto, saldo, preço mínimo e oferta superior. O valor fica reservado e a oferta anterior é devolvida na mesma operação. Uma pessoa não compra de sua conta alternativa quando o vínculo é conhecido.
- `EncerrarLeilao` é uma chamada interna após o vencimento. Cobra 5% na liquidação ou devolve o lote sem ofertas. Um agendador que efetue a chamada automaticamente ainda precisa ser conectado. O prazo máximo de teste é 30 dias.
- O vendedor pode cancelar antes de receber lance. `Recolher` move a entrega para a mochila quando houver espaço. Falhas deixam a entrega pendente. A chave da operação impede débito duplicado após reconexão.

Os [testes](BANCO_ZEN.md) cobrem compradores simultâneos, bloqueio de anúncio repetido, preço adulterado, cancelamento indevido, caução após lance sem saldo, vencimento, retirada e taxas. A reabertura de arquivos simula reconexão. Quedas reais do GameServer e persistência do inventário nativo ainda precisam de validação separada.
