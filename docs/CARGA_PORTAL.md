# Carga moderada no portal de homologação

O [roteiro de carga](../Scripts/Carga-PortalIsolado.ps1) exercita a entrega de arquivos e do catálogo de comandos. O resultado vale apenas para o portal de homologação no computador local. Ele não mede a capacidade dos servidores de jogo, do SQL, da autenticação ou de conexões externas.

## Execução

Use o Windows PowerShell 5.1 na raiz do projeto, com `PortalTeste.exe` já compilado e fechado. Guarde o SHA-256 informado pela compilação de homologação. Informe esse valor ao executar o roteiro. O operador de carga não recompila o portal.

```powershell
$hashTeste = Read-Host 'SHA-256 fornecido pela compilação do PortalTeste'
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Scripts\Carga-PortalIsolado.ps1" -Sha256 $hashTeste
```

O roteiro recusa uma instância de homologação em uso. Antes da abertura, confere o hash, a identidade do assembly e a presença do módulo de teste. Mantém o arquivo aberto para leitura durante a execução e inicia somente o `PortalLocal/PortalTeste.exe` em segundo plano. Não altera nem encerra o portal de produção.

O próprio portal de teste escolhe uma porta e atualiza `PortalLocal/instancia-teste.txt`. O roteiro confere PID, caminho, hash e escuta TCP no endereço `127.0.0.1`. Repete a conferência antes de cada rodada e do encerramento. Não admite outros alvos, proxy, redirecionamento, cookies, credenciais automáticas ou parâmetros que aumentem a carga.

## Escopo da medição

O primeiro acesso à página inicial obtém a chave temporária usada exclusivamente para fechar o portal pelo comando normal `POST /encerrar`. As duas operações de controle ficam fora dos tempos. Se houver falha na sinalização inicial, o roteiro só tenta fechar o processo que iniciou e cuja identidade e escuta confirmar novamente. O encerramento nunca é forçado.

Cada uma das seis rodadas envia até quatro leituras assíncronas. A rodada seguinte aguarda todas as conclusões e uma pausa de 150 ms. Ao completar o roteiro são oito respostas por rota, 24 no total.

| Rota | Conteúdo |
|---|---|
| `/hard.css` | Folha de estilos |
| `/hard.js` | Interface e módulos montados pelo portal |
| `/api/comandos` | Catálogo local de comandos |

Cada leitura tem prazo de cinco segundos e limite de 4 MiB. O roteiro confere URL final, HTTP 200, tipo de conteúdo, tamanho declarado e estabilidade do SHA-256 de cada resposta em relação à primeira válida da rota. Ao acumular quatro falhas, encerra após a rodada atual. Não há login, consulta SQL, cadastro, POST em API, gravação de placar ou uso de contas de jogadores.

## Leitura do resultado

O JSON no terminal informa hash do executável, limite de simultaneidade, encerramento, totais, resultados por rota e detalhes de falhas. As latências de sucesso medem o intervalo entre o envio e a observação da conclusão pelo PowerShell, incluindo a leitura do conteúdo em memória. Os tempos não incluem a conferência de processos e a pausa entre rodadas. P50 e P95 usam o posto inteiro imediatamente superior. Com oito leituras por rota, o P95 de cada rota coincide com o maior tempo observado.

O critério de conclusão exige 24 respostas válidas, zero falhas e encerramento normal. O roteiro retorna erro se um desses critérios falhar. Uma falha de identidade, de inicialização ou de encerramento pode interromper a execução antes do JSON final. O roteiro não grava um relatório nem impõe uma meta de latência sem referência medida neste computador.
