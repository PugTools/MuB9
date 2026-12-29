# Operação local e infraestrutura

## Acompanhamento do servidor

Use `Monitorar MU.cmd` na raiz do projeto. Deixe a janela aberta para manter as verificações, o histórico de Zen, a sincronização dos catálogos e o backup diário. Para interromper, pressione Ctrl+C entre as coletas, de preferência depois da confirmação do backup. Suspender, sair da sessão ou desligar o Windows interrompe a rotina. Nenhum serviço, tarefa agendada ou regra de rede foi instalado.

Para fazer só uma leitura com gravação de log, abra o Windows PowerShell na raiz e execute

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Scripts\Monitor-Hard.ps1" -UmaVez
```

Esse modo ignora a geração de backups. A mensagem de backup pendente significa que o monitor não encontrou um marcador diário em `Backup\Hard\AAAAMMDD-*\confirmado.json`. A presença do marcador indica uma execução concluída do script de cópia. Para conferir o conteúdo e a possibilidade de recuperação, siga o procedimento de backup do projeto.

Em modo contínuo, o monitor consulta o marcador na primeira rodada e em cada rodada posterior. Se faltar a confirmação do dia, o espaço for suficiente e ambos os bancos estiverem online, chama `Scripts\Backup-Hard.ps1 -SeNecessario -RetencaoDias 14`. Após falha de execução, aguarda uma hora antes de tentar de novo. A cópia é síncrona e pode prolongar o intervalo. Com falta de espaço ou banco indisponível, volta a avaliar as condições na rodada seguinte. Antes de uma alteração crítica, execute o script de backup sem `-SeNecessario` para obter uma cópia nova, mesmo que já exista uma no dia.

Apenas uma janela do monitor por sessão do Windows pode executar por vez. Evite rodar backups manuais enquanto o monitor gera uma cópia. A retenção marca conjuntos para revisão e preserva os arquivos.

## Leituras e avisos

| Medida | Origem e interpretação |
|---|---|
| CPU e RAM | Contadores do Windows via CIM. Alertas a partir de 90% em uma amostra. Confirme se o uso permanece alto nas leituras seguintes. |
| Disco | Espaço livre na unidade da pasta do projeto. Menos de 10 GiB adia o backup pelo monitor. Se os arquivos SQL forem movidos para outro volume, monitore também esse volume antes de automatizar cópias. |
| SQL | Serviço MSSQLSERVER, consulta de estado dos bancos MuOnline e BattleCore e contagem de sessões em MEMB_STAT. Usa memória compartilhada local e autenticação integrada do Windows. |
| Jogo | Caminho do executável, processo único, portas TCP e UDP lidas nos INIs e DAT e PID proprietário. O mesmo nome GameServer.exe aparece em duas pastas e é distinguido pelo caminho. |
| Conexões | Soma das conexões TCP estabelecidas por processo, inclusive internas. Esse valor difere da contagem de jogadores. Um processo pronto ainda precisa trocar mensagens válidas com os demais. |
| Capacidade | Uso de memória por processo e, quando a janela informa, contagem de jogadores, lojas, ataques offline e monstros. A partir de 95% do teto de monstros há alerta. |
| Portal | Se PortalHard.exe estiver ativo, exige uma única escuta em 127.0.0.1. A ausência do portal é compatível com jogar localmente. |

Os percentuais são limiares operacionais propostos para o monitor. Não alteram as regras do jogo. Ajuste por parâmetros, por exemplo

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Scripts\Monitor-Hard.ps1" -IntervaloSegundos 120 -RetencaoDias 21 -AlertaCpu 92 -AlertaRam 90 -MinimoLivreGB 15 -AlertaMonstros 96
```

O intervalo padrão é de 60 segundos após cada coleta. A rotação usa a data local da máquina. Os arquivos `Monitoramento\AAAAMMDD.jsonl` contêm uma linha por rodada e `Monitoramento\AAAAMMDD-alertas.jsonl` contêm os avisos das rodadas com problemas. Os logs não incluem senhas, tokens, nomes de contas ou endereços dos jogadores. Os avisos também aparecem no console local. Nenhuma mensagem externa é enviada. Arquive os registros periodicamente para controlar o uso de disco. Os logs do emulador continuam sob o controle de cada executável.

Para ler o último registro do dia

```powershell
$log=Join-Path '.\Monitoramento' ((Get-Date -Format yyyyMMdd)+'.jsonl')
Get-Content -LiteralPath $log -Encoding UTF8 -Tail 1 | ConvertFrom-Json | Format-List
```

## Início, parada e recuperação

1. Execute `Scripts\Diagnostico.cmd` para conferir banco, configuração, rede e bloqueios. O monitor só lê processos e conexões e não valida o firewall.
2. Com o Server Manager fechado, use `Scripts\Iniciar-MU.cmd`. O script coordena DataServer, EXDataServer e JoinServer primeiro, depois ConnectServer, ChatServer, GameServer e GameServerCS. Aguarde as portas e confira os registros dos servidores.
3. Se os processos já estiverem sob controle do Manager, use um único método de inicialização. Para jogar, use `Jogar MU.cmd`. Para o site local, use `Portal MU.cmd`.
4. Para reiniciar, confirme que o usuário autorizou a interrupção, que não há ninguém conectado nem em ataque ou loja offline e que o progresso foi salvo. Feche o cliente e o launcher. Se houver controle pelo Manager, trate primeiro o reinício automático e a saída pelas janelas.
5. Com o Manager fechado, `Scripts\Desligar-MU.cmd` solicita a parada pela janela na ordem inversa. Confirme o salvamento em cada janela. Deixe o serviço SQL ativo. Se algum processo não fechar, investigue a janela antes de seguir.
6. Para voltar, repita o diagnóstico e a partida. Quando um processo ficar vermelho ou sem porta, confira o próprio log e o PID antes de qualquer reinício. O monitor nunca encerra nem abre o jogo.

## Ensaios de 17 de dezembro de 2026

**TESTADO** em Windows PowerShell 5.1. A execução real de `-UmaVez` às 09h51 encontrou os dois bancos online, zero contas conectadas, portal local e os sete executáveis do jogo parados. Registrou CPU de 95%, uso de 18,5% da RAM e 255,22 GiB livres. Houve aviso de CPU, processos ausentes e falta de confirmação do backup do dia. A contagem de diretórios de backup SQL permaneceu igual. Os registros foram relidos como JSON.

Testes isolados em memória confirmaram a discriminação dos dois caminhos de GameServer.exe, a leitura dos contadores, o alerta de lotação, a falha de prontidão com porta de outro PID ou UDP ausente e o reconhecimento de um marcador de backup existente. Em duas rodadas simuladas por cenário, o modo contínuo pediu uma cópia quando faltava o marcador, nenhuma quando já existia e adiou a repetição depois de uma falha.

**PENDENTE** observar o modo contínuo real durante uma virada de dia, validar a rotina fora da sessão interativa e testar recuperação completa em ambiente autorizado. O usuário optou por manter a verificação dos backups sem criar bancos de homologação.

## Sincronização dos catálogos do portal

**TESTADO em cópia isolada em 17/12/2026.** A sincronização passa a funcionar ao abrir `Monitorar MU.cmd`. Se o monitor já estava em execução, encerre apenas essa janela entre os ciclos e abra-a novamente. Cada processo do PowerShell carrega o script na inicialização. O jogo pode continuar ativo.

Para rodar uma só sincronização, sem iniciar o monitor ou o backup SQL, execute na raiz do projeto

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Scripts\Sincronizar-Hard.ps1"
```

A execução contínua confere os catálogos na primeira rodada e depois na próxima coleta disponível a cada dez minutos. O valor pode ser alterado com `-IntervaloCatalogosMinutos` em `Scripts\Monitor-Hard.ps1`. O modo `-UmaVez` do monitor continua somente com leitura e log. Use `-SemSincronizacao` para acompanhar a saúde e manter o backup diário sem atualizar nenhum catálogo. Os dois parâmetros pertencem ao monitor.

| Grupo | Fontes conferidas | Resultados em Hard |
|---|---|---|
| Nucleo | Regras do laboratório, arquivos Common, Command e Custom dos dois GameServers, definições de classe, texto de criação do banco, habilidades, itens, missões e idioma | Nucleo/classes.json e Nucleo/comandos.json |
| Economia | Mapas e portões, terreno da Arena, tabelas de monstros e de drops, itens, receitas e configurações dos dois GameServers | Economia/atlas.json, Economia/chaos.json e Economia/taxas.json |
| Eventos | Configurações Path e Event dos dois GameServers e programas de eventos do emulador | Eventos/agenda.json e Eventos/fontes.json |

Os geradores e suas dependências entram no cálculo SHA-256. Datas de modificação sozinhas não disparam uma reconstrução. A agenda considera também a janela móvel de São Paulo usada por `Exportar-Agenda.ps1` nos dois primeiros dias do mês. Ao acrescentar uma dependência a um gerador, atualize a lista de `Get-SyncSources` no sincronizador. A primeira execução faz a conferência completa e cria `Monitoramento\catalogos-v1.json`. A partir dela, fontes e resultados íntegros dispensam a geração. Ausência ou divergência em um JSON pede uma nova conferência do grupo. Faça alterações nos arquivos de origem. Edições manuais nos arquivos gerados podem ser substituídas.

### Como o script protege os resultados

1. A trava de arquivo `Monitoramento\catalogos.lock` exclui sincronizações simultâneas. O arquivo vazio pode permanecer depois da execução. Só o uso exclusivo pelo processo determina a trava.
2. Antes da geração, o script copia os resultados dos grupos afetados em `Backup\Hard\Catalogos` e confere os hashes. Cada execução que precisa gerar dados usa uma pasta própria. A retenção dessas cópias é manual.
3. Os geradores existentes trabalham em uma árvore temporária. O sincronizador verifica a estrutura do JSON, confere novamente as fontes e os destinos e ignora diferenças exclusivas do instante de exportação. A data visível no catálogo pode permanecer anterior à conferência.
4. A publicação troca cada arquivo individualmente e grava o marcador por último. Em erro durante a troca, o script tenta reverter os arquivos que já publicou. Um leitor pode observar versões diferentes entre dois arquivos durante esse breve intervalo. Uma queda de energia ainda exige revisão do último backup.
5. Os registros diários do monitor mostram `catalogos` e `ultimaSincronizacao`. Quando há falha, a rotina retenta em uma hora. Para identificar a causa antes disso, rode a sincronização avulsa. Sem espaço mínimo, o monitor aguarda a próxima verificação. As rodadas são síncronas e podem durar mais quando há geração.

O ensaio isolado conferiu os sete JSON da cópia e publicou zero arquivos na primeira rodada. Alterar só a data de um arquivo não provocou geração. Uma mudança de custo atualizou somente comandos.json. O ensaio com trava ocupada e o ensaio com XML inválido mantiveram as saídas e o marcador. Ao bloquear o segundo de dois destinos, a reversão preservou os dois conteúdos anteriores. Após liberar o arquivo, a rodada seguinte publicou os dois JSON. A cópia do monitor, com SQL e backup substituídos para o ensaio, preservou os catálogos em `-UmaVez` e `-SemSincronizacao` e atualizou o grupo alterado em modo contínuo. O teste não publicou dados no portal real.

## Histórico de Zen

O modo contínuo de `Monitorar MU.cmd` mede o saldo na primeira rodada com o MuOnline online e espaço livre suficiente. Depois, repete na primeira rodada disponível após dez minutos. Os ciclos são síncronos, por isso backups demorados e suspensões podem deixar intervalos maiores. Reabrir a janela inicia um novo ciclo. Se ela já estava aberta durante a atualização dos scripts, reabra quando terminar a rodada atual.

A leitura usa a autenticação integrada do Windows. O script `Scripts\Medir-Zen.ps1` soma o campo `Money` de `Character`, `warehouse` e `ExtWarehouse` e conta os registros em `MEMB_INFO`. O horário UTC vem do SQL. Uma única consulta local usa bloqueios de leitura até seu término, prioridade baixa em impasses e limite de um segundo para aguardar bloqueios. Se faltar um valor, houver conflito ou a soma for inválida, o script recusa a amostra. O monitor registra o aviso e tenta novamente no próximo intervalo.

Cada linha de `Monitoramento\Economia\AAAAMM.jsonl` guarda a data e hora UTC, as três somas, o saldo total e a quantidade de contas. O diretório é criado com acesso restrito ao operador e ao SYSTEM. O bloqueio de arquivo `zen.lock` evita duas gravações simultâneas. O script valida a série mais recente antes de substituir o arquivo do mês. Se detectar uma linha interrompida ou horários fora de ordem, preserva o histórico. O limite de leitura do painel é de 16 MiB por arquivo mensal. O painel administrativo seleciona a última amostra de cada dia no horário de São Paulo nos últimos 35 dias.

**Interpretação.** O saldo reflete os valores salvos no banco. Uma diferença entre coletas pode incluir salvamentos atrasados e diferentes tempos entre amostras. Para apurar criação de Zen, destruição ou gastos por categoria, ainda é necessário registrar as transações na origem.

O monitor mostra `coletaZen` e `ultimaColetaZenUtc` no log diário. O alerta local dispara quando a diferença absoluta no saldo total entre duas amostras atinge 100 milhões de Zen. Esse valor inicial serve para observação e pode ser calibrado após acompanhar dias normais e dias de evento. A primeira amostra estabelece a base de comparação. Um aviso pede revisão e não aplica punição.

| Parâmetro de Monitor-Hard.ps1 | Efeito |
|---|---|
| `-IntervaloZenMinutos` | Ajusta o intervalo mínimo entre tentativas, de 1 a 1.440 minutos. |
| `-AlertaVariacaoZen` | Define o limiar positivo para a variação absoluta do saldo total. |
| `-SemColetaZen` | Desativa a série econômica e mantém as outras rotinas. |
| `-UmaVez` | Lê o estado geral, grava o log diário e mantém a série econômica intacta. |

Para registrar uma amostra avulsa quando o monitor estiver fechado, execute na pasta do projeto

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Scripts\Medir-Zen.ps1"
```

**Teste de 17/12/2026.** O SQL local forneceu a primeira amostra às 19h58, horário de São Paulo. A execução de `-UmaVez` às 19h59 preservou o hash SHA-256 do histórico. Em memória, os testes verificaram valores de 64 bits, rejeição de linhas inconsistentes, intervalos, avisos, falta de espaço, indisponibilidade do banco e recuperação após falha. A observação contínua durante vários dias ainda está pendente.

## Futura migração para VPS Windows

Esta é uma proposta para homologação. Nenhum recurso foi contratado. Meça primeiro CPU, memória, disco e conexões com a Arena cheia e durante eventos. Dimensione a máquina com base nos picos registrados. Separe diretórios do jogo, dados SQL e backups. Planeje uma cópia protegida fora do host, sem publicar o diretório de backup. A replicação externa exige autorização.

Em um Windows isolado, reproduza a versão dos executáveis, os drivers e a instância SQL compatíveis. Verifique a operação dos aplicativos gráficos sob a conta que ficará conectada, valide a recuperação aprovada e reavalie os caminhos e os endereços fixos nos scripts. Teste cadastro, login, transferência de mapa e salvamento antes da troca. Abertura pública exige nova análise dos serviços, isolamento dos dados administrativos, autorização de rede, proteção do portal e um procedimento de retorno ao ambiente anterior. Não reutilize diretamente o portal local na internet.
