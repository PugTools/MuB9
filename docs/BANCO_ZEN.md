# Banco de Zen e testes do módulo de transações

**TESTADO em arquivos isolados. BLOQUEADO para o inventário nativo.** A auditoria do script `Server season 20.2-3/DB/MuOnline Create Script.sql` identificou `Character.Money`, `warehouse.Money` e `ExtWarehouse.Money` como `int`. O teto efetivo do protocolo e do cliente ainda precisa de medição. O módulo não envia valores ao cliente, não grava no SQL e não apresenta saldos simulados como reais no portal.

## Operação de teste

`Hard/Transacoes/Motor.cs` implementa depósito e saque entre mochila e banco, transferência entre bancos e consulta por `Consultar().Contas[id]`. `Historico(id)` permite conferir movimentos. Os saldos internos usam inteiros de 64 bits e aritmética verificada. `limites.json` define tetos de laboratório de 2 bilhões para a mochila e 9 trilhões para o banco, incluindo cauções e receitas de leilão comprometidas. Não são limites comprovados do cliente.

Cada operação recebe um identificador único. Repetir a mesma chamada devolve o resultado anterior. Alterar os argumentos ou o autor com a chave anterior gera recusa. Cada gravação exige acesso exclusivo ao arquivo de trava, revisão consistente e conservação de Zen e GP. A publicação do arquivo ocorre por substituição com cópia da versão anterior. A assinatura HMAC vincula os dados à sessão. A proteção não cobre restauração maliciosa de uma versão antiga assinada. Em produção seriam necessários armazenamento transacional durável, autorização de conta e controle externo de revisões.

## Reproduzir no Windows

Na raiz, com .NET Framework 4.8 e Windows PowerShell 5.1, execute o script local inspecionado.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Hard\Transacoes\Testar.ps1"
```

O script compila a lista explícita de fontes com verificações de estouro e trata avisos como erros. Cada execução cria novas sessões com relógio controlado, chave aleatória em memória e dados sintéticos. Os testes reabrem o mesmo arquivo com a chave disponível no processo. Ao encerrar, a chave é descartada. Use uma nova execução para repetir os testes. Não reutilize estados como base de produção.

A execução de referência aprovou 115 verificações em sete sessões. [Resultado completo](../Hard/Transacoes/Execucoes/teste-7f0be8bae9d14985a8403d5f0066b6dc/resultado.txt) e [hashes dos fontes](../Hard/Transacoes/Execucoes/teste-7f0be8bae9d14985a8403d5f0066b6dc/fontes.csv). O backup anterior fica em `Backup/Antes-Transacoes-20261216-233810-339`. A pasta de execuções é local e pode ficar fora de backups do projeto.

O simulador recebe o identificador do ator do chamador de confiança. Uma API futura precisa obter essa identidade da sessão autenticada e expor só os dados da própria conta. O motor inteiro e os arquivos de estado devem permanecer inacessíveis ao navegador.
