# Painel administrativo local

## Entrada

1. Abra **Portal MU.cmd** com o usuário do Windows que opera o servidor. Se estiver em uma sessão normal do site, use **Sair**.
2. Execute **Autorizar painel.cmd** no mesmo usuário do Windows e informe o login existente que precisa de acesso temporário.
3. Em até três minutos, abra **Entrar → Acesso administrativo**, informe login, senha e código de uso único. Feche a janela que exibe o código. A sessão administrativa tem duração máxima de 15 minutos.
4. Ao terminar use **Sair**. Antes de editar novamente confira o histórico se a conexão foi interrompida.

O script `Scripts/Autorizar-Portal.ps1` gera um código aleatório de 16 bytes. O arquivo local `Hard/Dados/autorizacao.bin` contém o resumo SHA-256, login e expiração protegidos com DPAPI do usuário do Windows. Uma autorização nova invalida a pendente. A autorização consumida é movida para um arquivo de uso registrado. Mantenha o diretório e a sessão do Windows restritos ao operador. Quem controla esse perfil pode gerar autorizações. A permissão do painel não concede poderes de GM no jogo.

## Escopo verificado

|Aba|Operação|
|---|---|
|Visão geral|Ver processos do jogo, totais de contas, personagens, sessões, guildas, Zen, registros do Gremory, espaço livre e as dez confirmações de backup mais recentes encontradas no disco.|
|Economia|Consultar a composição do saldo de Zen, a última amostra de cada dia e as diferenças entre datas com leituras válidas.|
|Conteúdo|Criar e revisar textos da Wiki, notícias, manutenções e atualizações. Confirmar visibilidade antes de publicar. Para retirar um texto do mural, salvar como oculto.|
|Atendimento|Pesquisar até 150 chamados recentes. Responder ou encerrar usando o identificador do chamado. O jogador vê a última resposta.|
|Histórico|Consultar até cem alterações recentes de publicações e respostas com operador, data, ação, identificador e valores anterior e posterior.|

## Como ler os saldos de Zen

Entre em **Administração → Economia** ou use o atalho **Conferir saldos diários**. Selecione **Atualizar** para consultar o total de Zen salvo em personagens (`Character.Money`), baús (`warehouse.Money`) e baús extras (`ExtWarehouse.Money`). Alterações recentes no jogo podem demorar a aparecer no banco.

O histórico em `/api/admin` usa as amostras agregadas de `Monitoramento/Economia`. Para coletar, mantenha **Monitorar MU.cmd** aberto no servidor. A tela exibe a última amostra válida por data de Brasília dentro dos últimos 35 dias. A leitura de hoje ainda pode mudar. A tabela mostra o horário da amostra e o total de contas, sem identificar jogadores.

- **Variação diária** subtrai o total salvo no dia anterior do total da linha. O traço indica falta de referência. Um resultado de 0 Zen indica saldos iguais.
- **Variações de 7 e 30 dias** comparam o saldo atual com a última amostra de cada uma das duas datas exatas. Cada comparação aparece quando há referência válida. Uma semana sem coleta pode deixar lacunas na tabela.
- **Transferências entre jogadores** podem deixar o total inalterado. O histórico mede variação líquida. Atribuir geração, destruição ou consumo a um serviço exige registrar origem, destino, valor e identificador de cada operação. Inflação e patrimônio individual também exigem outras fontes.

Em 17/12/2026, as funções do painel passaram por 31 verificações em JavaScript com dados sintéticos, incluindo virada de dia em Brasília, leituras repetidas, datas ausentes, amostras inconsistentes e diferenças de um Zen acima do limite de precisão dos números comuns do navegador. O teste isolado não abre sessão no jogo.

## Arquivos, controle e limites

A API verifica a sessão e o papel administrativo no servidor. Escritas usam validação de origem e token da página. O portal mantém chamados, publicações e histórico em `Hard/Dados/conteudo.xml`, grava o novo conteúdo em arquivo temporário e mantém a versão substituída em `.anterior`. Arquivos com mais de 15 milhões de bytes impedem novas gravações. Preserve cópias privadas, inclusive do histórico que pode conter mensagens de suporte. A trilha local pode ser alterada por quem controla o computador.

**TESTADO** em homologação com `Scripts/Testar-Portal.ps1` para negação de acesso sem sessão, recusa de usuário comum, autorização de uso único, publicação, resposta, histórico e saída. Esses testes usam `Hard/laboratorio-dados` e contas em memória. O atendimento real e a operação administrativa com conta real continuam **PENDENTES** de validação autorizada.

Configurações de mapas, monstros, comandos, preços, VIP e eventos estão disponíveis para consulta conforme os catálogos exportados. O painel não altera o servidor, os saldos ou os personagens, não reinicia processos e não restaura bancos. Gestão financeira, concessão de itens, edição de banners e permissões permanentes continuam desativadas.

## VIP por conta

Desde 18/12, a sessão administrativa pode consultar totais por categoria e vencimentos nos próximos três dias. O titular vê a validade e o histórico local no próprio painel. A concessão de dias é exclusiva do [operador no Windows](SISTEMA_VIP.md), com o MU parado e conferência de backup.
