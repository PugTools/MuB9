# VIP por Pix no MU B9

Ouro custa **R$ 59,90** e Diamante **R$ 149,90** por 30 dias. O jogador pode renovar quando quiser. Cada compra exige uma nova autorização no aplicativo do banco. Não há débito recorrente.

## Para o jogador

Entre pelo **Portal MU.cmd** e acesse **VIP por Pix** na conta. Saia do jogo e encerre lojas e ataques offline. Escolha o plano, revise o preço e informe o e-mail e o CPF do pagador no formulário. O portal envia esses campos ao Mercado Pago para criar o Pix, sem incluí-los no arquivo do pedido. Confira o recebedor e o valor no banco antes de pagar.

Use o QR Code ou o Pix Copia e Cola uma única vez. O código tem prazo de 45 minutos. Se um pedido ficar em conferência, aguarde o resultado. Informe somente a referência ao operador se precisar de atendimento. Se voltar ao jogo antes de receber o plano, saia novamente para permitir a entrega.

## Consultar compras

Em **VIP por Pix → Minhas compras** (`#pedidospix`), o jogador encontra até 50 pedidos associados ao login e ao identificador da conta. O operador autorizado encontra até 200 pedidos em **Administração → Pedidos Pix** (`#admin/pix`). Os totais se referem à seleção exibida. A consulta mostra a referência, o plano, o valor, os horários e o estado. Ela não libera VIP nem faz outra cobrança.

Quando um pedido encerrado dá lugar a outra compra, o portal arquiva o registro anterior. Após uma interrupção, o extrato agrupa as cópias pela referência. Se o painel sinalizar registros ilegíveis, confira a identidade do usuário Windows que executa o portal antes de conciliar os pedidos. Preserve os arquivos para a conferência.

O [ensaio de pedidos](../Hard/Portal/Testar-PedidosPix.ps1) executa a leitura e a gravação protegidas em pasta temporária, com contas simuladas. Ele também verifica a recusa de pedidos concorrentes em sequência e o tratamento de registros corrompidos.

## Para o operador

As vendas reais começam **desativadas**. O laboratório usa uma simulação sem tráfego financeiro. Ele não valida uma conta comercial, as respostas reais da API nem o destino do dinheiro.

1. Confira a conta comercial e os requisitos do [Pix via API Payments](https://www.mercadopago.com.br/developers/pt/docs/checkout-api-payments/integration-configuration/integrate-pix). Valide a integração com o provedor em ambiente controlado antes de vender. O laboratório integrado não usa tokens. Confira o ambiente selecionado no painel do Mercado Pago, pois o prefixo do token sozinho não identifica o ambiente. O portal exige um pagamento com `live_mode` ativo para uma entrega real.
2. No computador do portal, abra **Gerenciar VIP.cmd → Configurar Pix**. Use o ID numérico do recebedor e o [Access Token privado da aplicação](https://www.mercadopago.com.br/developers/pt/docs/your-integrations/credentials). Não coloque o token no cliente, no chat ou no Git. Mantenha a opção de ativação desmarcada durante a preparação.
3. Só depois da homologação, confirme a ativação para autorizar cobranças. O painel confere o ID da conta brasileira com o Mercado Pago. A credencial fica protegida pela conta do Windows em `Hard/Dados/mercadopago.dpapi`. Execute o portal no mesmo perfil.
4. Para suspender novos pedidos, desmarque a ativação e salve. Preserve as credenciais e os arquivos de pedidos para a conferência das compras abertas.

A página consulta a situação a cada 15 segundos. O portal também verifica pendências a cada 45 segundos, mesmo com a página fechada. Ele permanece aberto enquanto o Pix estiver habilitado ou houver pedidos em processamento com credenciais válidas. Se o processo parar, reabra **Portal MU.cmd** para retomar a conferência. Não execute vários portais de vendas.

## Quando a entrega é permitida

- O servidor calcula o preço e a duração e vincula o pedido à conta autenticada. Uma referência identifica cada pedido. As requisições de criação usam essa referência como chave de idempotência.
- A aplicação consulta a API do Mercado Pago. Ela exige pagamento de produção por Pix, em reais, aprovado e creditado, com recebedor, referência, identificador, valor e data compatíveis e sem estorno identificado. Uma tela ou comprovante enviado pelo jogador não libera VIP.
- Se o banco ainda processa o pagamento ao vencer o QR Code, a opção de pagar de novo permanece bloqueada. Se a conta estiver ocupada após a aprovação, a entrega aguarda a saída do jogo e o fim das atividades offline.
- O sistema reserva o pagamento e valida o prazo na transação SQL. Se houver inconsistência ou interrupção entre reserva e confirmação, confira o pedido, o extrato do provedor e o histórico da conta. Não apague a reserva nem conceda novamente sem conciliar.
- Os arquivos de `Hard/Dados/Pix` e `Hard/Dados/Vip` são privados. O fluxo atual não processa automaticamente contestações ou devoluções posteriores à entrega.

## Antes de vender na AWS

O portal atual atende apenas o próprio computador. Para uma implantação pública, separe a área do jogador da administração local. Planeje HTTPS, segredos fora do código, um banco privado e um processo supervisionado de entrega. Migre o histórico com reconciliação por referência e identificador de pagamento antes de trocar de máquina. Os arquivos protegidos pelo perfil Windows não são um histórico compartilhado entre servidores.

Para várias instâncias, use um registro transacional persistente com unicidade de pedido e pagamento, notificações verificadas do provedor e consultas de reconciliação. Valide interrupções, tentativas simultâneas, aprovação tardia, estornos, recuperação do histórico e atendimento antes de abrir as vendas.
