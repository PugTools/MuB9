# MU B9 Hard · 26/12/2026

**Atualização das 12h** · A [Central Hard](CENTRAL_HARD.md) recebeu sete tabelas próprias. O portal processa a fila local de reset e liquidação, com verificações de titular, saldo disponível, elegibilidade e estado salvo. As seções abaixo registram a entrega anterior, da madrugada.

O jogo e o portal estão em operação local. A abertura de vendas e o acesso pela internet seguem desligados. O cadastro existente foi preservado.

## Como usar

| Para | Abra | O que conferir |
|---|---|---|
| Jogar no PC do servidor | **Jogar MU.cmd** | Se os mundos já estão ativos, evite abrir outro gerenciador. |
| Ver seu histórico | **Portal MU.cmd → VIP por Pix → Minhas compras** | A página `#pedidospix` mostra até 50 pedidos do titular. A porta do portal pode mudar quando ele é reaberto. |
| Ver as compras do servidor | **Administração → Pedidos Pix** | A página `#admin/pix` exige sessão de operador e mostra até 200 registros. Use a referência para conferir o pedido. |
| Ajustar VIP manualmente | **Gerenciar VIP.cmd** | Somente a conta de destino precisa sair do jogo e encerrar a loja e o ataque offline. |
| Ver Zen | **Extrato de Zen** | Consulte a mochila, o baú principal e os recibos da conta. Em **Administração → Operação**, confira os totais diários dos últimos 30 dias em UTC. |
| Acompanhar uma falha de magia | **Monitorar MU.cmd** | Deixe a janela aberta durante o combate. Em **Administração → Operação**, compare o horário da falha com o pico da fila. Use Ctrl+C para encerrar o monitor. |
| Desligar o jogo | **Desligar MU.cmd** | Saia do jogo e encerre a loja e o ataque offline antes de solicitar a parada dos mundos. |

## Compras e recibos

O histórico usa a referência para contar cada compra uma vez e verifica o identificador da conta. O portal avisa se algum registro não puder ser lido. Os totais cobrem só os registros exibidos. O histórico omite CPF, e-mail, código de pagamento, QR Code, login e dados do recebedor. O jogador pode consultar a cobrança atual na tela **VIP por Pix**. A conta comercial e a confirmação real do [Pix](PIX.md) ainda precisam de validação.

A única alteração permanente de banco nesta rodada foi a criação autorizada de `MuOnline.dbo.B9ZenRecibo`. A verificação encontrou 14 colunas, chave primária, 11 restrições de verificação ativas e validadas e zero linhas. Não reinstale a tabela nesta máquina. A consulta fica disponível no portal. Depósitos e saques reais continuam restritos à [ferramenta de manutenção](OPERADOR_ZEN.md) e exigem autorização própria. Nenhuma conta recebeu VIP ou teve o saldo alterado nesta rodada.

## Arena e outros mapas

A Arena continua com 2.690 monstros de treino de 162 tipos e dez chefes em 337 grupos. O mundo normal registrou 17.344 monstros de uma capacidade de 20.000. O [ajuste da Arena](ARENA_AJUSTE.md) foi preservado. A leitura de dez inicializações distintas do mundo normal encontrou zero falhas de posição na Arena. Na partida de 26/12 houve dez ocorrências em outros mapas do mundo normal e uma no CS.

O novo monitor acompanha o contador do GameServer a cada segundo e grava intervalos com pico, média e presença do processo do cliente. A tela mostra até 60 intervalos dos últimos 15 minutos. Na verificação local, o portal leu dois intervalos de 15 amostras, com fila zero e cliente fechado. Essa leitura não verifica a execução da magia nem mede FPS ou latência. Para uma comparação durante a luta, registre horário, coordenadas, habilidade, consumo de mana e dano observado.

Para conferir o histórico de posições ou medir o estado atual sem mudar os mapas, execute na raiz do projeto em Windows PowerShell.

```powershell
.\Scripts\Tendencia-Mapas.ps1 -Partidas 10
.\Scripts\Diagnostico-Arena.ps1 -Segundos 15
```

O primeiro comando depende das evidências locais de partidas. Os registros de operação ficam fora do repositório público.

## Progresso do Hard

- A prévia do reset mostra o Zen necessário para as etapas seguintes. Em laboratório, o novo lote em `tempdb` exercitou 15 famílias nas 16 faixas de preço, nove recusas, duas reversões forçadas e repetição de pedido. Os 240 casos usam personagens fictícios. O reset com cobrança e o automático permanecem desativados até validar a gravação conjunta com o emulador.
- Novos convites guardam a data e o contador de resets de partida. A apuração mostra a diferença e a atividade de caça observável a partir do dia seguinte ao vínculo, sem reconstruir datas de convites antigos. O tempo registrado pode incluir jogo offline. Não houve crédito de GP.
- As verificações incluíram 115 respostas HTTP em ambiente isolado, 34 telas e estados de interface, 12 consultas descritas pelo SQL e leitura do histórico de pedidos em pasta temporária. O ensaio de arquivos simulou interrupção, titular divergente, duplicidade, acesso indevido e arquivo danificado. Nenhuma cobrança saiu para o provedor.

## O que falta validar

A próxima verificação em jogo é repetir o combate com o monitor ligado. Também faltam os efeitos dos comandos e do VIP na sessão e a progressão avançada por classe. A seleção automática dos vencedores, o passe premium e parte dos eventos personalizados continuam pendentes. O banco e a custódia da Central precisam de unidades elegíveis no Gremory. A recuperação por e-mail, a publicação na AWS e os pagamentos reais dependem de integrações externas. A publicação do código no GitHub mantém o jogo, os bancos e o portal no computador do operador.
