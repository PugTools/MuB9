# Arquitetura local do MU B9

O Windows hospeda o cliente, os sete processos gráficos do MUDevs FREE Season 20.2-3, a instância local do SQL Server e o portal opcional. O laboratório Hard tem diretórios próprios. A [matriz de compatibilidade](COMPATIBILIDADE.md) identifica quais recursos estão efetivamente presentes no jogo.

## Caminho de uma partida

1. **Jogar MU.cmd** usa [MU-Local.ps1](../Scripts/MU-Local.ps1). O script verifica os executáveis conhecidos, a configuração, as portas, o ODBC e as condições de isolamento. A alternativa nativa é o Server Manager. Usar um método por partida evita abrir processos concorrentes.
2. DataServer, EXDataServer e JoinServer dependem do SQL local e podem iniciar em paralelo. O script aguarda prontidão, segue com ConnectServer, ChatServer, GameServer e GameServerCS e só então libera o cliente. Os dois últimos usam arquivos chamados `GameServer.exe` em diretórios diferentes. O diretório de execução e o PID distinguem os dois.
3. O cliente consulta o ConnectServer e recebe o destino do mundo. A configuração local examinada usa `IP_LOCAL_DO_SERVIDOR` para o endereço anunciado. Os componentes internos usam também o loopback. Confirme o IP pertencente ao computador, o arquivo `mu.devs`, `ConnectServer/ServerList.dat`, `MapServerInfo.dat` e `EXDataServer.ini` juntos se a rede mudar. O endereço do jogo é independente do endereço do site e da instância SQL.
4. O GameServer registra o mundo no JoinServer. A comunicação com os servidores de dados e a checagem de autenticação são etapas separadas. Um processo com janela aberta, contador zero ou porta em escuta não comprova que um personagem entrou no mapa.
5. Para desligar, finalize o cliente e confirme a ausência de jogadores, lojas e ataques offline. Use **Scripts/Desligar-MU.cmd** quando a partida estiver sob controle dos scripts. O encerramento acontece em ordem inversa, pelas janelas, e pode exigir confirmação de salvamento.

|Componente|Portas observadas no ambiente local|Papel da verificação|
|---|---|---|
|DataServer|TCP 55960|Dados do mundo|
|EXDataServer|TCP 55981|Serviços adicionais de dados|
|JoinServer|TCP 55970 e 55557|Autenticação e registro dos mundos|
|ConnectServer|TCP 44405 e UDP 55557|Entrada e lista de mundos|
|ChatServer|TCP 55980|Comunicação interna. A configuração também referencia 55906.|
|GameServer|TCP 55901|Mundo normal|
|GameServerCS|TCP 55919|Mundo de Castle Siege|

Algumas escutas usam todas as interfaces. Os bloqueios de entrada dos sete caminhos e as verificações de isolamento são importantes. Esta lista registra o diagnóstico local e não autoriza publicações de portas. O protocolo TCP na porta 55557 e o UDP da mesma numeração pertencem a processos distintos.

## Estado e autoridade sobre os dados

|Dado|Origem de referência|Uso e atualização|
|---|---|---|
|Contas e personagens|Instância padrão local de SQL Server 2022 Express, bancos MuOnline e BattleCore|Os serviços usam o driver ODBC x64 conforme configuração. O site usa autenticação integrada em `lpc:(local)` para MuOnline. O navegador não recebe credenciais do banco.|
|Criação de conta| `PortalLocal/Contas.cs`|O cadastro real existente verifica o formato e usa transação serializável com bloqueio para evitar duplicidade. O restante do portal consulta o estado persistido do jogo.|
|Posições e regras nativas| `Server season 20.2-3/Data/` e os dois diretórios `GameServer*/DATA/`|Os processos leem esses arquivos. Editar o portal ou os catálogos não altera os processos que executam a partida.|
|Chamados, artigos e histórico| `Hard/Dados/conteudo.xml`|O site real salva conteúdo sob exclusão mútua no processo, com arquivo temporário e versão anterior. O diretório de teste é `Hard/laboratorio-dados`.|
|Metas de balanceamento| `Hard/regras.json` e configurações dos módulos de teste|Usadas em modelos, testes e calculadoras identificadas como propostas. Não são lidas automaticamente pelo GameServer.|
|Backups e monitoramento| `Backup/Hard/`, diretório padrão de cópias SQL e `Monitoramento/`|Confirmações do ZIP e do SQL têm escopos diferentes. Consulte [infraestrutura](INFRAESTRUTURA.md).|

O banco pode refletir a última gravação enquanto a sessão do jogo ainda mantém dados em memória. Escritas paralelas em inventários, resets, saldos e pontos pelo site poderiam ser sobrescritas. Essas operações permanecem fora do portal.

## Portal e catálogos

**Portal MU.cmd** abre a instância compilada por [Montar-Portal.ps1](../Scripts/Montar-Portal.ps1). O servidor em C# usa porta dinâmica exclusiva em `127.0.0.1`. O navegador recebe o frontend local e solicita rotas explícitas de `Hard/Portal/Api.cs`. O endpoint de status verifica dois processos e portas e consulta totais SQL. Os rankings e o painel usam consultas em tempo de leitura. O conteúdo administrativo requer autorização temporária vinculada ao usuário do Windows. Consulte [portal](PORTAL.md), [rankings](RANKINGS.md) e [permissões](PAINEL_ADMINISTRATIVO.md).

|Leitor|Entradas principais|Saída para o site|
|---|---|---|
| `Hard/Nucleo/Gerar-Catalogos.ps1`|Classes, atributos, árvores, quests, itens, linguagem e comandos| `classes.json` e `comandos.json`|
| `Hard/Economia/Atualizar.ps1` e `Catalogo.cs`|Destinos, portões, mapas, terreno da Arena, NPCs, monstros, drops, receitas e parâmetros dos dois GS| `atlas.json`, `chaos.json` e `taxas.json`|
| `Hard/Eventos/Exportar-Agenda.ps1`|Configurações de eventos, caminhos e agendas nativas| `agenda.json` com janelas previstas no intervalo exportado|

Esses arquivos refletem a última exportação. Antes de regenerar, preservar as versões anteriores. Comparar o número de registros e as advertências do exportador, conferir a fonte e recarregar a rota no portal. Para um novo mapa, primeiro confirmar o número, o terreno e o portão pelo XML, depois verificar os grupos no log da inicialização. O atlas público omite dados de áreas especiais e localizações individuais de chefes na Arena.

## Limites do laboratório

- **Núcleo** usa a DLL Lua 5.4.4 da instalação com hashes verificados e arquivos de `Hard/Nucleo/Homologacao`. O teste valida regras e simula chamadas. Ele não registra um comando no chat. As integrações devem seguir `Data/Scripts/Server_LuaAPI_Documentation.md`.
- **Eventos** separa a agenda nativa exibida no site de `Hard/Eventos/Modelo`, `calendario.json` e dos testes em `Laboratorio`. O agendador simulado não dispara ações nos mapas. Missões e conquistas usam eventos de teste e recibos simulados.
- **Transações** serializa operações com trava de arquivo, aritmética verificada, identificadores de repetição e conferência de saldos e seriais. A chave de integridade pertence ao laboratório. Estados e histórico sintéticos em `Hard/Transacoes/Execucoes` não podem ser importados para o jogo.
- **PortalTeste.exe** é uma compilação distinta, com cadastro e autenticação em memória. Rankings e alguns agregados ainda fazem consultas reais em leitura. Os testes não precisam criar bancos nem adicionar personagens. A transferência de ZIPs é desabilitada nessa compilação.

Para promover uma operação financeira ou de inventário, identificar primeiro a chamada nativa autorizada e sua confirmação persistida. Demonstrar conservação de saldo ou de propriedade em sucesso, falha, desconexão e repetição. Requer ainda cópia íntegra, teste de recuperação autorizado, plano de retorno e conferência no cliente. Enquanto faltar uma dessas garantias, preservar o recurso isolado e manter a partida local independente dele.
