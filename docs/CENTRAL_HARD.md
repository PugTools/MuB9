# Central Hard · 26/12/2026

A Central fica em **Portal MU.cmd → Meu painel → Central Hard**. Os mundos podem permanecer ligados. O portal aceita agendamentos enquanto o jogador está conectado. Para movimentar Zen, GP ou itens, todas as contas envolvidas precisam sair do jogo, encerrar a loja e o ataque offline e aguardar pelo menos dois minutos a partir do horário de desconexão salvo pelo SQL.

| Página | Acesso | O que faz |
|---|---|---|
| Reset | `#central/reset` | Agendar uma vez, repetir ou desativar por personagem |
| Recompensas | `#central/premios` | Consultar prazos, resgatar GP e emitir prêmios em sessão de operador |
| Banco de joias | `#central/banco` | Depositar unidades liberadas, agrupar, desfazer pacotes, transferir, anunciar e sacar |
| Marketplace | `#central/mercado` | Buscar ofertas, comprar, dar lances, cancelar e consultar preços de vendas concluídas |
| Extrato | `#central/extrato` | Conferir os 100 movimentos mais recentes da conta, valores e protocolos |

## Como funciona o reset

O jogador escolhe entre uma execução e o modo automático. O agendamento usa a faixa do **próximo reset** de [regras.json](../Hard/regras.json). Cada confirmação fixa o teto de custo por execução. Ao passar do reset 10 para o 11, por exemplo, o preço sobe de 1 milhão para 5 milhões de Zen. A cobrança maior exige nova confirmação.

A fila verifica o nível normal 400 e o Master 1.300, o contador, a identidade, a disponibilidade da conta, o Zen da mochila, a capacidade de pontos e a compatibilidade do estado. A meta é igual para todos os planos. A transação reduz o saldo, volta ao nível 1 e Master 0, zera a experiência dos dois níveis, repõe atributos de classe, incrementa o contador e calcula 500 pontos por reset acumulado mais os pontos permanentes validados. Os dados binários de mochila, habilidades e árvores são preservados.

A função automática roda no portal enquanto ele estiver aberto. **Jogar MU.cmd** e a ação **Iniciar** da rotina local reutilizam ou abrem o portal quando a Central está ativa. Se iniciar exclusivamente pelo Server Manager, abra **Portal MU.cmd** também. A fila verifica os pedidos a cada 30 segundos. As verificações repetem-se para contas ocupadas e ofertas vencidas. Não há serviço novo do Windows. O comando de reset gratuito do emulador permanece desligado.

**Limite técnico**. Para executar o primeiro reset é necessário comprovar em ambiente compatível que a classe, os atributos, os pontos permanentes, as árvores, a posição e os itens funcionam no nível de retorno. O operador registra essa conclusão pelo computador local. O registro é vinculado à conta, ao personagem e ao estado conferido por até 30 dias. Uma alteração de mapa, coordenadas, mochila, árvores, habilidades ou demais campos conferidos pode exigir outra validação. Sem essa evidência o pedido aguarda e não debita Zen. Não foram autorizados perfis fictícios para jogadores reais.

## Recompensas

O operador usa **Autorizar painel.cmd**, entra na sessão administrativa e acessa **Recompensas**. O formulário recebe o personagem de destino, a origem, uma identificação estável da edição e o valor em GP. A emissão não credita automaticamente o saldo. O jogador tem sete dias para resgatar. A mesma conta não pode receber duas vezes a mesma origem e edição. Emissões para a própria conta administrativa são recusadas. Um valor que excederia a capacidade de GP ou uma conta sem saldo nativo reconhecido deixam o prêmio pendente.

O crédito usa `CashShopData.GoblinPoint`. Eventos, bosses, rankings, missões, conquistas, indicações, temporadas e compensações são categorias do registro. A seleção dos vencedores ainda depende de conferência do operador. O painel não distribui itens inventados nem paga tempo AFK.

## Joias e custódia

O caminho de entrada usa **uma unidade real no Gremory pessoal** de cada vez. Só são aceitas unidades já verificadas como permanentes, negociáveis e sem vínculo externo. A integração mantém os 25 bytes originais do item. Uma solicitação de depósito precisa de liberação técnica específica, válida por 24 horas e para uma única entrada. A transferência para custódia e a retirada do registro de origem pertencem à mesma transação.

- A contagem de `/joias painel` continua sendo consulta. Não há retirada direta da mochila ou do baú pelo site.
- É possível combinar 10, 20 ou 30 joias iguais de Chaos, Bless, Soul, Life, Creation, Guardian e Harmony. O pacote existe na Central. Desfaça-o para sacar unidades pelo Gremory de um personagem da própria conta.
- O saque usa a rotina nativa `GremoryCaseAddItem` com conferência do resultado. Por precaução, a partir de 50 registros da conta o saque espera a liberação de espaço, pois o procedimento nativo pode excluir prêmios antigos ao atingir o limite. Se o procedimento instalado divergir do revisado, a integração recusa o movimento.
- O botão de transferência usa o nome do personagem de destino. Confira esse nome antes da confirmação. A Central verifica o titular e rejeita negociação entre contas com o mesmo identificador de máquina conhecido. O identificador não comprova a identidade de uma pessoa.

## Venda direta e leilão

Anuncie a partir de **Banco de joias**. O vendedor escolhe preço e prazo de uma hora a 30 dias. O lote sai do saldo disponível e fica em custódia. O preço e a taxa do anúncio são conferidos no servidor. Os valores usam o baú principal. O comprador precisa de saldo suficiente e baú desbloqueado. A venda cobra 3% e o leilão 5%, com arredondamento da taxa para cima em Zen inteiro.

No leilão, o novo lance reserva o valor integral e devolve o anterior na mesma transação. Só é possível cancelar antes do primeiro lance. Ao vencer sem oferta, o lote retorna ao banco. Após lance vencedor, a fila aguarda as contas disponíveis e espaço no saldo do vendedor para concluir. O comprador recebe o lote no banco. O mural das [lojas pessoais](MERCADO_NATIVO.md) continua separado. Ele contém preços anunciados. O histórico da Central exibe até 100 vendas efetivas.

## Operação local

A instalação desta máquina já tem as sete tabelas em `MuOnline`. O comando de estado é somente leitura.

```powershell
.\Scripts\Central-Hard.ps1 -Acao Estado
```

Para suspender novas operações, o operador usa `-Acao Pausar -Confirmar`. A opção `-Acao Ativar -Confirmar` retoma a fila. Uma pausa não desfaz transações já confirmadas nem libera reservas em andamento. Para uma instalação nova, a ação `Instalar` exige autorização administrativa específica, conectividade local por memória compartilhada, ausência de movimentação e a versão conferida de [Central.Estrutura.sql](../Hard/Transacoes/Central.Estrutura.sql).

O [operador local](../Scripts/Central-Hard.ps1) oferece duas ações de comprovação. Ambas exigem `-Confirmar`, `-Personagem` e `-Evidencia` com a referência do registro técnico, sem nomes de pessoas ou credenciais.

- **ValidarReset** exige `-EstadoCompativel` e `-PontosPermanentes` conferidos. Não atribua zero por suposição. O personagem deve estar no nível alvo, com saldo suficiente e sem atividade.
- **ValidarItem** exige `-ItemGuid`, `-ItemID`, `-Atributos` e `-UnidadePermanenteNegociavel`. Confira no emulador a identidade, a unidade, os atributos, a procedência, o prazo e a possibilidade de transferência. Não aprove itens temporários, empilhados, vinculados ou com dados auxiliares. A tela do navegador não emite esses registros.

## Evidências e limites

A bateria [Testar-Central.ps1](../Hard/Transacoes/Testar-Central.ps1) usa tabelas temporárias locais em `tempdb` e uma cópia temporária da definição conferida do procedimento nativo. Passaram 50 confirmações, incluindo reenvios, e 22 recusas ou reversões esperadas. Houve contenção entre duas conexões SQL, tentativa de segunda compra do lote já vendido, falha induzida depois do débito, troca de faixa, desativação, caixa cheia, titular incorreto, bloqueios por loja e ataque offline e vencimento de prêmio. As 12 unidades foram preservadas. Os 300.000 Zen de ensaio terminaram em 299.930 nos baús e 70 em taxas. Um prêmio de 89 GP foi resgatado uma vez.

O banco de jogo recebeu somente a estrutura vazia. A conferência local abrangeu compilação SQL com `NOEXEC`, rota protegida, fila do portal e processos dos mundos. As 120 respostas HTTP e as 42 telas e estados foram verificadas em ambiente isolado. O ensaio de reset separado cobriu 240 combinações de classe e faixa. Nenhum teste alterou contas reais. Ainda falta a comprovação em jogo do retorno de nível e do ciclo completo de entrega do Gremory. Não houve publicação do serviço na internet.
