# Movimentação local de Zen

[OperadorZen.ps1](../Hard/Transacoes/OperadorZen.ps1) é uma ferramenta de manutenção. Ela transfere Zen entre a mochila e o baú principal da mesma conta. O depósito reduz o saldo da mochila. O saque reduz o saldo do baú. O total permanece igual. A rotina não movimenta itens, joias, moedas de loja, baús extras ou saldos de outra conta.

**Em 26/12/2026, a instalação local recebeu a tabela vazia `MuOnline.dbo.B9ZenRecibo`.** Foram conferidas a chave primária, as 14 colunas e as 11 restrições de verificação. A autorização contemplou somente a estrutura. Nenhum saldo foi movimentado. A consulta de **Operação** resume depósitos e saques por dia UTC nos últimos 30 dias.

## Extrato no portal

Para acompanhar o Zen, entre no portal local e abra **Extrato de Zen** em `#extratozen`. A tela mostra os saldos salvos nas mochilas e no baú principal da conta. O botão **Atualizar** busca os valores mais recentes. Um saldo desconhecido, negativo ou sem vínculo inequívoco aparece como indisponível.

O [endpoint privado](../Hard/Portal/ExtratoZen.cs) atende somente `GET /api/extratozen`. A conta vem da sessão autenticada. A consulta de saldos funciona mesmo sem a tabela de recibos. Nesse caso a [página](../Hard/Portal/extrato-zen.js) avisa que o registro ainda não foi instalado ou está inacessível. Em homologação o portal retorna um marcador de teste sem consultar dados reais.

Quando há recibos, a tela usa os 100 mais recentes vinculados aos personagens atuais, com saldo antes e depois da operação. A consulta confere os vínculos de membro, conta e personagem, sem transmitir índices internos, referências ou o nome do operador Windows. Personagens renomeados ou excluídos podem deixar de aparecer no filtro. O extrato do portal mostra apenas os movimentos do operador de manutenção. Depósitos e saques nativos realizados no jogo não geram esses recibos.

Os filtros por personagem e sentido são locais. O total exibido resume apenas os movimentos selecionados. Não há botão de transferência ou operação de escrita pelo navegador.

## Conferência sem contas do jogo

Na raiz do projeto, em Windows PowerShell, execute apenas o ensaio quando autorizado.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Hard\Transacoes\OperadorZen.ps1" -Isolado
```

O ensaio usa uma conexão de memória compartilhada com `tempdb`. As tabelas locais `#ZEN_*` desaparecem ao fechar a conexão, sem criação de banco ou acesso a contas. O mesmo lote de movimentação trabalha com tabelas temporárias. O modo isolado não aceita parâmetros de contas ou confirmação de gravação.

O resultado esperado inclui dois recibos fictícios e 9.000 Zen ao final. A primeira tentativa força uma falha na atualização do baú após a mudança na mochila. O teste confere se a transação reverteu a primeira escrita. Também cobre depósito, repetição, chave reaproveitada com outro valor, prévia antiga, saldo insuficiente, sessão, loja, baú protegido, vínculo divergente, teto reduzido, saque, histórico e marcadores de itens. Os casos de conflito são sequenciais. A integração com o cliente e a disputa entre processos reais exigem uma validação independente.

## Instalação em outro ambiente

Pule as etapas 1 a 3 quando a tabela já existir. A ferramenta não instala a tabela ao iniciar. Uma movimentação real exige autorização separada.

1. Obtenha autorização específica para a instalação do registro e confirme os limites de operação pretendidos. Encerre normalmente os mundos, serviços do MU, Server Manager, MuEditor e portal. Mantenha o SQL local em execução. Não permita reinicialização desses processos durante a operação.
2. O administrador deve revisar [OperadorZen.Recibos.sql](../Hard/Transacoes/OperadorZen.Recibos.sql). O arquivo prevê somente a nova tabela `dbo.B9ZenRecibo`, com chave única e verificações de conservação. Recusa substituir um objeto existente ou instalar com atividade detectada. Não há concessão de permissões, serviço adicional ou criação de banco.
3. Apenas depois dessa autorização, em uma conexão Windows local por memória compartilhada com `MuOnline`, o administrador habilita uma única execução do arquivo na mesma sessão. A instrução que habilita a instalação é `EXEC sys.sp_set_session_context @key=N'B9_RecibosZen', @value=N'CRIAR APENAS RECIBOS'`. O arquivo consome essa autorização. O script em PowerShell nunca executa essa instalação sobre o jogo.
4. Restrinja o uso ao operador local autorizado. A consulta exige acesso de leitura e visibilidade da estrutura do banco. A escrita requer permissão de atualização das colunas `Money` de `Character` e `warehouse` e de inserção de recibos. Mantenha o registro e o código fora do acesso público. O portal, a API e o chat não têm rota para acionar a ferramenta.

## Conferir, autorizar e recuperar uma movimentação

Com o jogo fechado, informe o login e o personagem com a grafia registrada no servidor. Os parâmetros abaixo são coletados no console. O primeiro comando do operador solicita somente uma prévia.

```powershell
$operador = '.\Hard\Transacoes\OperadorZen.ps1'
$pedido = @{
    Conta = Read-Host 'Login da conta'
    Personagem = Read-Host 'Nome do personagem'
    Sentido = Read-Host 'Depositar ou Sacar'
    Quantidade = Read-Host 'Quantidade em Zen'
    Referencia = [guid]::NewGuid()
}
$pedido.Referencia
& $operador @pedido
```

Guarde a referência antes de prosseguir. Use o mesmo pedido em todas as consultas ou repetições. Se a operação tiver autorização individual, `& $operador @pedido -Aplicar` mostra os saldos novamente e exige digitar a frase exata com o sentido, o valor, a conta, o personagem e a referência em até dois minutos. A ferramenta não pede senha. Não confirme se o valor ou o vínculo estiver diferente do esperado.

```powershell
& $operador -Historico -Conta $pedido.Conta -Referencia $pedido.Referencia
& $operador -Historico -Conta $pedido.Conta
```

A última consulta exibe os 100 recibos mais recentes da conta. Em queda de conexão, verifique o recibo pela referência original. Um pedido já confirmado devolve o recibo anterior e não movimenta Zen. A referência com outros dados ou outro operador é recusada. Se o resultado continuar incerto, mantenha a manutenção, confira os saldos e o registro e não crie outro pedido. Uma restauração do banco a um instante anterior também pode retirar recibos do histórico e exige conciliação.

## Regras da instalação

- O script de criação do MuOnline define `Character.Money` e `warehouse.Money` como `int`. Não foi localizada uma rotina de transferência de Zen entre esses dois saldos. A rotina utiliza diretamente as duas colunas em uma transação serializável. Usa cálculos em `bigint`, trava a referência e os vínculos e exige que ambas as atualizações, a reconferência e o recibo sejam confirmados juntos.
- A titularidade exige uma conta comum ativa e única, um único personagem com esse nome, `AccountCharacter.Id` e `AccountIndex` iguais aos do baú, além de um único espaço `GameID1` a `GameID10` correspondente. O índice de personagem auxiliar precisa coincidir quando preenchido. O cadastro `WZ_CreateCharacter` preenche os nomes dos espaços e o esquema inicializa os índices auxiliares com −1.
- O movimento recusa registros de restauração offline, lojas e sessões em estado ativo ou indeterminado, restrições de conta, baú ausente ou protegido, saldo desconhecido e mudanças de identidade ou saldo após a confirmação. Verifica os processos antes da transação e antes da confirmação final. Não desliga processos nem impede o Windows de iniciar programas.
- O teto operacional é de **999.999.999 Zen por saldo** pela referência visual do MuEditor. A captura não comprova o limite de protocolo. O operador aceita limites menores por meio de `-TetoMochila` e `-TetoBau` e verifica ambos os saldos antes e depois. Não use o teto de nove trilhões do [simulador](BANCO_ZEN.md) no baú nativo. Este operador não envia pacotes ao cliente.
