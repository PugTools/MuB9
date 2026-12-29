# Site MU B9 na AWS

Compartilhe https://3.136.153.127/ com os jogadores. O cadastro fica em [/cadastro](https://3.136.153.127/cadastro), o painel em [/#painel](https://3.136.153.127/#painel) e o cliente em [/#downloads](https://3.136.153.127/#downloads). Use uma senha exclusiva. O formato atual do emulador mantém a senha do jogo em texto simples no SQL.

## Operação

- A tarefa MuB9-Operacao na Lightsail em us-east-2 inicia o jogo e o PortalHard sem login, usando o perfil local via S4U. Um segundo gatilho verifica a cada cinco minutos se o supervisor saiu. O Agendador ignora execuções sobrepostas. SQL, B9Jogadores e B9Https são serviços do Windows.
- No desktop remoto, abra **MU B9 - Estado automacao**. A primeira partida pode levar alguns minutos. Os processos iniciados em segundo plano ficam fora das janelas do RDP. Não execute o Server Manager em paralelo. Consulte estado.txt e historico.log em C:\Program Files\MuB9-Operacao.
- **Pausar automacao** suspende a recuperação sem parar o jogo. Aguarde PAUSADO antes de manutenção. A pausa persiste após reiniciar o Windows. **Retomar automacao** cancela a pausa. A tarefa verifica a cada 30 segundos se há processos ausentes, serviços parados, resposta do portal local e portas abertas. Um processo travado ou uma porta ocupada exige revisão manual. Não há encerramento forçado nem reinício periódico do Windows.
- Em uma nova implantação compatível, após configurar SQL, ODBC, jogo e site, confira AWS/Operacao.ps1 e execute no PowerShell elevado do Administrator local com argumento Instalar. A instalação recusa substituir uma tarefa ou pasta existente. Para desativar a partida, pause, aguarde PAUSADO e desabilite a tarefa no Agendador. Não encerre a tarefa com jogadores conectados.
- A partir da raiz do projeto, execute `powershell.exe -NoProfile -File .\AWS\Site\Testar-Site.ps1` e `powershell.exe -NoProfile -File .\AWS\Testar-Jogo.ps1`. As verificações usam leitura e dispensam credenciais.
- Se o painel ficar indisponível, confira PortalHard, SQL e os serviços B9Jogadores e B9Https. O arquivo `C:\MuB9\PortalLocal\instancia-hard.txt` identifica a porta local em uso. A ponte lê esse arquivo a cada pedido. Para verificar o HTTPS, consulte `C:\B9Web\var\caddy.log`. O Caddy renova o certificado de IP automaticamente. Mantenha TCP 80 e 443 disponíveis.
- A interface administrativa, os arquivos de configuração, os certificados e os backups devem ficar privados. O CMD de cadastro na raiz do projeto abre a instalação local. Para usar o servidor da AWS, abra **Criar conta na AWS.url**.

## Conexão ao jogo

Na implantação de 27/12/2026, o cliente chegou ao ConnectServer pelo IPv4 público e recebeu o mundo 20 em `3.136.153.127:55901`. A primeira queda ocorria antes da lista. A opção **Allow IP** do ConnectServer liberou apenas o IP confirmado do jogador. Evite repetir testes que abrem e fecham a conexão TCP sem ler a resposta.

A segunda queda acontecia ao escolher o mundo, mesmo depois de reiniciar o GameServer vazio. Com autorização, foi alterado somente `UseControlIP = 0` em `GameServer\DATA\GameServerInfo - Common.dat` na AWS. Esse ajuste reduz a filtragem de IP do mundo normal. O ConnectServer e o GameServerCS mantêm o controle ativo. Foram preservados `MaxIpConnection = 20` e `MaxPacketPerSecond = 2500` na configuração do mundo e as regras dos dois firewalls. Após a alteração, a porta 55901 respondeu, a conexão do cliente permaneceu estabelecida e os jogadores confirmaram o login. A mudança para mapas atendidos pelo mundo 19 ainda precisa de confirmação em jogo.

O gerador `AWS\Enderecos.ps1` aplica o ajuste apenas ao pacote da AWS destinado a esse IPv4. Para reverter, restaure `UseControlIP = 1` no mundo normal, retire a regra correspondente do gerador e reinicie o mundo pela janela quando não houver jogadores, lojas ou ataques offline. Mantenha o servidor local separado.

Use `AWS\Testar-Jogo.ps1` para diagnóstico pontual. Com o cliente em execução, ele observa as conexões existentes. Com o cliente fechado, ele consulta o mundo publicado e verifica se a porta de jogo devolve dados. A resposta inicial é anterior ao login. O teste não envia credenciais nem troca de mapa.

## Atualização da interface

Para mudar textos, páginas, imagens e estilos, edite os fontes locais e rode `.\Preparar-Interface.ps1 -Versao PortalB9v4` na pasta deste documento. Escolha um nome novo para cada publicação. O script reúne os oito arquivos da interface, o manifesto SHA-256 e o atualizador em uma pasta com o nome da versão. O destino padrão é `%LOCALAPPDATA%\MuB9\AWS\Site20261227`. Transfira somente a pasta de versão. A imagem dos três atalhos de `arte\atalhos.jpg` é incorporada à folha de estilos durante a montagem.

Na máquina da AWS, copie apenas essa pasta de versão para a área de trabalho administrativa e execute o arquivo `Atualizar-Interface.ps1` que está nela. Ele verifica o manifesto antes de trocar os arquivos e mantém os serviços ligados. Valide de fora do servidor com `Testar-Site.ps1 -Manifest <caminho-do-manifest.json>`. A versão PortalB9v3 foi publicada e conferida em 27/12/2026. A verificação de navegador em `Conferir-Interface.py` usa Playwright e Edge, sem enviar formulários.

## Instalação ou atualização dos serviços

O script `Montar.ps1` gera a interface dos jogadores a partir de Hard e PortalLocal e compila a ponte. Use uma pasta de saída vazia. Transfira apenas a pasta gerada para o administrador da máquina correta. Nela, execute `Instalar.ps1` no Windows da AWS. O instalador valida a configuração e o estado do portal. Alterar o executável da ponte encerra as sessões web. Uma nova entrada no painel restabelece o acesso.

A instalação inicial usou `Receber.ps1` com um endereço privado temporário de transferência. O objeto e o bucket temporários já foram removidos. Esse passo é dispensável nas atualizações que mantêm o cliente e o Caddy existentes. Nunca publique a pasta do servidor. O ZIP de distribuição fica em `C:\B9Web\dist`. O arquivo, seu tamanho e SHA-256 estão vinculados a esta versão nos scripts. Ao trocar de IP ou de cliente, revise também a origem HTTPS, o certificado, as regras de rede, os links e as validações.

## Limites da verificação

A consulta pública confirma a disponibilidade informada pelo servidor. Os testes de leitura não criam contas, não alteram personagens e não fazem pagamentos. As compras reais por Pix ficam fora da lista de operações da ponte pública.

