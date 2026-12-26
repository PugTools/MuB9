# MU B9 · Season 20.2-3

Código de operação do projeto MU B9 Hard para Windows, SQL Server e MUDevs FREE. A distribuição do emulador, o cliente, os instaladores, o inventário do computador, as credenciais e os bancos de dados ficam fora deste repositório.

Veja a [entrega de 26/12](docs/ENTREGA_26.md) para localizar os pedidos Pix, acompanhar a fila do GameServer e consultar os limites de cada recurso.

Consulte o [relatório da prioridade 1](docs/PRIORIDADE_1.md) para conferir a Arena, as evoluções, a reconexão e os resets da Central.

## Central Hard

Abra **Portal MU.cmd → Meu painel → Central Hard**. A [documentação da Central](docs/CENTRAL_HARD.md) descreve o reset após a desconexão, o resgate de GP, os depósitos pelo Gremory, as vendas e os leilões. Os itens e o reset dependem da comprovação de compatibilidade. A instalação das tabelas e a ativação são separadas.

## Gestão local

- **Gerenciar VIP.cmd** abre o painel WPF. Busque uma conta, escolha Ouro ou Diamante, confira a duração e revise a concessão. Apenas a conta beneficiada precisa estar desconectada e sem atividade offline. O painel não exige desligar os servidores.
- **Portal MU.cmd** abre o portal de jogadores no endereço local. Na conta, a página **VIP por Pix** oferece planos de 30 dias. O pagamento real vem desligado e depende das credenciais do operador e da homologação. O portal não é um serviço de produção exposto na internet.
- **Monitorar MU.cmd** registra a fila durante o combate, sem iniciar backups ou atualizar catálogos. Veja as amostras recentes em **Operação** e encerre o monitor com Ctrl+C.
- **Jogar MU.cmd** usa os executáveis locais previamente verificados. **Desligar MU.cmd** solicita o fechamento pelos controles do Windows após conferir os mundos.
- A Arena usa 337 grupos com 2.690 monstros de treino e 10 chefes. Os parâmetros e a verificação de terreno ficam em `Scripts/Ajustar-Arena.ps1`.

![Painel VIP com dados fictícios](docs/painel-vip-demo.png)

Veja o [resumo da atualização](docs/ENTREGA_VIP_ARENA.md), as [regras de VIP](docs/SISTEMA_VIP.md), a [configuração do Pix](docs/PIX.md) e as [mudanças na Arena](docs/ARENA_AJUSTE.md).

## Como usar esta árvore

Na cópia pública, `IP_LOCAL_DO_SERVIDOR` representa o endereço da interface local usado pelos arquivos de jogo. Em uma instalação própria, confira o endereço antes de substituir esse marcador em `Scripts/MU-Local.ps1`. A publicação não altera as regras de rede no computador.

Este é o código da camada de operação de uma instalação existente. Uma cópia isolada do repositório não instala nem inicializa um servidor de jogo. Preserve as pastas privadas do seu ambiente e compare as configurações antes de atualizar. Os scripts verificam os arquivos específicos da Season 20.2-3, o catálogo de binários, o SQL local e o perfil instalado.

| Diretório | Conteúdo |
|---|---|
| `Hard/Portal` e `PortalLocal` | Código C#, HTML, JavaScript e CSS do portal e do cadastro |
| `Hard/Vip` e `Hard/Nucleo` | Perfil e operações por conta, módulos Lua, catálogos e testes |
| `Hard/Eventos`, `Hard/Economia`, `Hard/Transacoes` | Regras, geradores e rotinas de homologação |
| `Scripts` | Ferramentas em Windows PowerShell 5.1, painel WPF e verificações |
| `docs` | Configuração e limites dos componentes |

O portal é compilado com o .NET Framework de 64 bits pelo `Scripts/Montar-Portal.ps1`. Os testes de homologação usam o executável separado `PortalTeste.exe`. As ferramentas dependem de arquivos locais privados, incluindo catálogos gerados a partir do pacote original e configurações do SQL. Não versione o material de uma instalação ativa.

## Operação contínua

O painel e o portal atuais foram construídos para uso local. Antes de aceitar dinheiro real em outra infraestrutura, valide toda a cadeia de pagamento, expiração, entrega e recuperação no ambiente de destino. O serviço local de pagamentos usa um único processo e o perfil Windows que configurou as credenciais. A mudança para a AWS exige uma implantação própria.
