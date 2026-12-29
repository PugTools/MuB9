# Operação local do MU B9

## Jogar e consultar a Arena

1. Na raiz, execute **Jogar MU.cmd**. O script aproveita instâncias compatíveis já abertas e espera pelas portas. Não abra outra cópia do cliente. Se estiver usando o Server Manager, não misture os métodos de partida.
2. Para criar conta use **Criar conta.cmd** ou o cadastro de **Portal MU.cmd**. O portal usa uma porta local dinâmica. Na seção Atlas escolha Arena. Para conferir a distribuição em jogo, use um personagem a partir do nível 50 com 10.000 Zen para a viagem. O ponto X 67, Y 76 é uma referência para os grupos de Ghost.
3. Para acompanhar o computador use **Monitorar MU.cmd**. Mantenha a janela aberta para o ciclo diário, os catálogos e as medições de Zen. Ao fechar, a monitoração termina.

## Iniciar só o servidor

Antes da partida confira **Scripts/Diagnostico.cmd**. Os pré-requisitos são SQL local, DSN válido, IP local compatível com o cliente e sete bloqueios efetivos de entrada. Não permita exceções do Windows. Execute **Scripts/Iniciar-MU.cmd** ou, com o perfil revisado, use o Manager como método exclusivo. O script inicia DataServer, EXDataServer e JoinServer, segue por ConnectServer e ChatServer e depois os mundos GameServer e GameServerCS. O indicador verde de processo sozinho não comprova conexão. Confira ServerInfo no JoinServer e os registros do DataServer.

## Castelo após uma parada prolongada

O inicializador confere o carregamento de monstros e a conexão de cada mundo a JoinServer, DataServer e EXDataServer. Se o GameServerCS fechar em `CastleSiege::Init()`, consulte `Scripts/Calendario-Castelo.ps1` sem argumentos. O diagnóstico lê o período vigente no SQL.

Somente se a data final tiver passado e o castelo estiver neutro, sem inscrições, donos, impostos, saldo ou jogadores ativos, o script com `-Aplicar` pode usar `WZ_CS_ModifyCastleSchedule` para estabelecer o ciclo de segunda a segunda. O Manager e o CS precisam estar fechados. A rotina recusa modificações se a definição SQL ou o formato do ciclo mudar. Nenhuma correção de dados é automática na partida. Após a manutenção, **Scripts/Iniciar-MU.cmd** reaproveita os processos que já estão prontos.

## Encerrar

Saia normalmente do jogo. Confira jogadores, lojas e ataques offline nos dois mundos. Se houver atividade, aguarde a saída e o salvamento. Com partida por script e Manager fechado, execute **Scripts/Desligar-MU.cmd**. O encerramento é solicitado pelas janelas na ordem inversa. Confira os avisos de salvamento antes de confirmar. Em caso de espera, examine a janela e os logs. Não force a finalização. Se usou o Manager, desligue a reinicialização automática e encerre pelas janelas em ordem inversa. O SQL permanece como serviço local.

No site use **Sair** para fechar a conta e **Encerrar portal** para parar o site. A autorização de operador é temporária e segue o [procedimento do painel](PAINEL_ADMINISTRATIVO.md).

## Depois de uma mudança

Gere e confira o [backup](BACKUP_RESTAURACAO.md) antes de alterar arquivos. Confira os catálogos exportados logo depois. Os scripts de validação da pasta Ajustes/Arena aceitam execução sem aplicação. Para revisar a última partida abra o Windows PowerShell na raiz.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Scripts\Conferir-Mapas.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Scripts\Conferir-Partida.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Hard\Nucleo\Testar-Consultas.ps1 -Instalado
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Scripts\Monitor-Hard.ps1 -UmaVez
```

Não copie a pasta de homologação sobre Data. Ela contém escolhas incompatíveis entre si, como duas bases de índice de reset para comparação. A lista de impedimentos está em [Limitações](LIMITACOES.md).

## Conferência no jogo

Digite `/ajuda` e aguarde um segundo entre as [consultas](COMANDOS.md). Compare `/status` e `/zen` com o personagem. Consulte `/eventos bc` e `/boss medusa`. No PowerShell, o verificador de partida indica se os dois mundos continuam ligados aos serviços, quantos comandos chegaram ao Lua e se houve falhas. A opção `-Registrar` salva um relatório sem nomes nem argumentos. Evite `/reset` para testar a consulta. A simulação de custos está em `/resetinfo`.

## VIP e progressão

Consulte `/vip`, `/rates` e `/resetinfo` dentro do jogo. Em **Portal MU.cmd**, use **Planos VIP** para comparar e **Minha conta** para ver o vencimento e o próximo reset de cada personagem. Para consultar pelo login sem senha, abra **Gerenciar VIP.cmd** e deixe o campo do plano em branco. O [guia do VIP](SISTEMA_VIP.md) explica a concessão em manutenção, a troca de plano, os backups e os limites desta build. Compras e resgates continuam desativados.
