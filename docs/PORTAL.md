# Portal local MU B9

## Versão de 21/12/2026

**Portal MU.cmd** abre a instância local. Após entrar, **Joias** mostra a [contagem solicitada no jogo](BANCO_JOIAS.md) e **Objetivos de GP** mostra as [metas individuais](METAS_CONTA.md). A agenda incorpora a batalha do ciclo vigente do castelo. Use **Mercado** para o [mural de preços](MERCADO_NATIVO.md). No painel, **Meu reset** abre a [prévia por personagem](RESET_CONTA.md). Em **Segurança**, a [troca de senha](SENHA_CONTA.md) só fica disponível em manutenção. **VIP** compara Free, Ouro e Diamante. Veja [resultados e pendências](FECHAMENTO_HARD.md).

## Versão de 20/12/2026

**IMPLEMENTADO e compilado. A validação foi adiada.** [Resumo por seção](ENTREGA_HARD.md). O servidor do site monta `hard.js` com os fragmentos da pasta `Hard/Portal`. Não abra o HTML ou o JavaScript diretamente.

| Destino | Recurso |
|---|---|
| `#itens`, `#itens/5-151`, `#itens/npc-251` | [Itens, lojas e ofertas de Ruud](ITENS.md). O Atlas liga os vendedores ao catálogo. |
| `#campanhas`, `#atividades` | [Agenda e passe](CAMPANHAS_PORTAL.md) e [atividades previstas](ATIVIDADES_PORTAL.md). |
| `#planejar`, `#planejar/5-151` | [Planejar atributos e comparar um item](PLANEJAR.md). |
| `#progresso` | [Caça, guilda, Gremory, níveis, tarefas, competições e passe](PROGRESSO_CONTA.md). |
| `#carteira`, `#indicacoes` | [Baús, lojas pessoais e convites](CARTEIRA_INDICACOES.md). |
| `#seguranca` | [Sessões do próprio portal e alertas](SEGURANCA_CONTA.md). |
| `#suporte`, `#admin/chamados` | Conversa com histórico e bloqueio de respostas concorrentes. |
| `#admin/conteudo`, `#operacao` | Destaque de capa, FAQ, comunicados e [indicadores do operador](OPERACAO_HARD.md). |

## Histórico anterior

Em 17/12/2026, o portal foi **TESTADO** no Chrome do computador do jogo. Acesse **Portal MU.cmd** na raiz do projeto. O script localiza a instância existente ou abre uma em `127.0.0.1`, com porta escolhida pelo Windows. O endereço pode mudar após fechar. O link **Encerrar portal** encerra o site para todos os navegadores locais. O servidor do jogo continua funcionando.

## Missões por personagem

Em **Guias → Missões**, pesquise o nome ou o número, selecione uma família de classe e informe o nível. A ficha mostra pré-requisito, coordenadas e recompensas do arquivo MUQuest. Em **Minha conta**, cada personagem tem um atalho com os filtros preenchidos. As recompensas continuam sob controle do servidor.

## Onde treinar na Arena

Abra **Atlas → Explorar mapa da Arena** ou acrescente `#atlas/6` ao endereço local. O portão de chegada fica em X 62, Y 117. A tabela de teletransporte mostra nível 50 e 10.000 Zen para a configuração atual.

1. Procure pelo nome do monstro ou pelo ID. A busca por `11` mostra os três grupos de Ghost, com 30 monstros no total.
2. Escolha um círculo dourado ou uma linha da lista. Selecione **Ampliar seleção** para ver os acessos. O nome abre a ficha do bestiário.
3. Use **Ver chegada** para restaurar o mapa inteiro, retirar o filtro e localizar o portão.

A planta é uma projeção de `Terrain7.att` pelo exportador `Hard/Economia/Catalogo.cs`. Exibe a área alcançável a partir do portão, obstáculos, zonas seguras e centros aproximados dos retângulos configurados. As posições dos monstros mudam durante o jogo. Os 327 grupos públicos somam 3.744 monstros previstos e aparecem em 320 centros. Grupos com o mesmo centro compartilham o marcador. Dez grupos de chefes individuais ficaram fora da visualização pública. A planta não mede população ao vivo.

[Ver captura de computador](evidencias/arena-1366.png) · [Ver captura de celular](evidencias/arena-375.png)

## Recursos e fontes

|Área|O que consultar|
|---|---|
|Início|Processos e portas locais do ConnectServer e GameServer normal, totais em SQL, próximas janelas da agenda, notícias e destaques do ranking. A presença dos processos e portas não garante autenticação.|
|Cadastro|O link `/cadastro` usa o HTML e os recursos de `PortalLocal`, com o mesmo cadastro de `Contas.cs` na compilação real. **Criar conta.cmd** segue disponível.|
|Downloads|O portal apresenta pacotes definidos em `Api.cs` quando existem ZIP e manifesto SHA-256. Compare o hash calculado no computador com o publicado. A versão de testes bloqueia a transferência. O pacote local não tem conectividade externa validada.|
|Atlas e bestiário|O catálogo consulta `atlas.json` gerado dos arquivos do servidor. Atualmente são 120 mapas, 276 criaturas, 1.359 grupos e 181 NPCs. Áreas restritas e informações especiais podem estar omitidas.|
|Eventos|Consulta e contagem regressiva da agenda exportada em `Hard/Eventos/agenda.json`, com fuso de Brasília. O horário previsto depende da abertura real no servidor.|
|Guias|Classes, comandos, parâmetros da configuração, planos, tabelas de reset, receitas e calculadoras. Confira qual tela mostra proposta de homologação. Simular não implanta taxas ou benefícios.|
|Conta|Dados persistidos da própria conta, personagens, classe, níveis, guilda, atributos, pontos, Zen, moedas, validade e Gremory. Valores salvos podem atrasar em relação ao jogo.|
|Suporte|Abra um chamado e veja até 50 registros recentes da conta. Evite dados bancários, códigos e senhas. Respostas e publicações ficam no computador do operador.|
|Gestão|No [painel administrativo](PAINEL_ADMINISTRATIVO.md), abra **Economia** para consultar até 35 dias de saldos de Zen e comparar os valores de hoje com os de 7 e 30 dias atrás. Veja também os [rankings](RANKINGS.md).|

## Guia em português e parâmetros do servidor

- **Classes** permite buscar nas 15 classes pelo nome original, pelo nome em português, pela sigla, evolução, habilidade ou equipamento. A ficha mantém o nome original ao lado da tradução para facilitar a comparação com o jogo. O glossário se aplica ao portal. Ele não altera arquivos do cliente. Os exemplos de equipamentos usam os nomes do arquivo local `Ajustes/PT-BR/Ferramentas/Nomes-itens.tsv` quando disponíveis.
- **Comandos** mostra 37 entradas no catálogo atual. Procure por “Aumentar Agilidade” ou `/addagi` para obter a mesma instrução. **Copiar exemplo** preserva a grafia aceita pelo jogo. O catálogo informa o intervalo, o custo, a disponibilidade e as restrições conhecidas. A indicação de comando configurado ainda depende de confirmação no chat. As 15 consultas estão no [guia do chat](COMANDOS.md). A consulta `/resetinfo` exibe a proposta Hard e não executa o reset.
- **Taxas configuradas** lê a data de exportação e as quatro faixas AL dos dois mundos em `/api/taxas`. Os parâmetros de XP e queda de itens aparecem sem conversão em taxas finais. Para conferir o treino desconectado, veja o controle global e o da sua faixa, o limite em minutos e o custo em Zen. **Minha conta** permite expandir os parâmetros da categoria registrada para o mundo normal. O painel administrativo mostra separadamente os controles globais de geração de Zen e evolução por comando, sem conceder permissões de uso.
- **Reset** oferece dois cálculos separados. A estimativa pela base fixa lê o nível, os pontos, a cobrança e os interruptores do comando normal para cada faixa. A tabela progressiva nativa pode sobrepor os valores se for ativada. Em telas pequenas, expanda **Conferir as faixas dos dois mundos**. O planejamento Hard usa as faixas de `Hard/regras.json` e exibe a identificação de simulação. Nenhum cálculo envia comandos.
- **Eventos** mostra o horário de Brasília, o mundo previsto, requisitos e duração quando publicados. O filtro **Janela prevista agora** considera apenas janelas com início e fim conhecidos. A detecção do mundo normal usa os processos e as portas. Ela não confirma abertura de um evento, estado do mundo do castelo ou resultado de participação.

Na segunda verificação de 17/12, o Chrome percorreu 37 rotas em cada largura de 1.366 e 375 pixels, incluindo as 15 fichas de classe. A busca funcionou em português e pelo nome original. Foram conferidos os exemplos das seis consultas, as oito faixas de reset e, na exportação de 15h04, o parâmetro de XP de mestre 10 e o treino de 240 minutos por 500.000 Zen em AL0 no mundo normal. A referência de reset nessa exportação era nível 400, zero Zen e zero pontos para a faixa básica. O simulador Hard apresentou um milhão de Zen e 500 pontos para a primeira meta. Esses números registram a exportação testada e não são constantes do frontend.

A sessão sintética em `PortalTeste.exe` confirmou dados da faixa AL0 no painel, formulário de suporte, recusa da área administrativa e revogação da sessão nas duas larguras. O processo de homologação foi encerrado após a verificação. Sem validação de personagem real ou alteração no SQL.

## Planos e ficha de personagem

Em **Planos VIP**, o comparador mostra Free, Ouro e Diamante. Confira o indicador AL de cada faixa. A indicação **Em espera** sinaliza ausência de correspondência na configuração do jogo. A linha de tempo simula renovação, upgrade, mudança após vencimento e retorno ao Free. O site mantém as compras desligadas. Consulte a [política de prazos locais](SISTEMA_VIP.md) antes de conceder dias.

Em **Minha conta**, a validade é lida pelo relógio do SQL. O aviso aparece nos últimos três dias. Para consultar o próximo reset, abra o simulador dentro da ficha de um personagem. A projeção usa o saldo gravado na mochila e os níveis salvos. O painel informa o custo base atual e a projeção Hard em separado. Essa tela não executa o comando do jogo.

## Operação e validação

O executável `PortalLocal/PortalHard.exe` serve `Hard/Portal/home.html`, `hard.js` e `hard.css`. Alterações nesses três arquivos entram ao atualizar a página. Mudanças no C# exigem fechar a instância correspondente e recompilar via `Scripts/Montar-Portal.ps1`. O processo do site se encerra depois de 45 minutos de inatividade. A sessão do jogador expira após 20 minutos sem uso ou 4 horas de duração. Use **Sair** em computadores compartilhados.

Os dados do atlas, agenda e tabelas são exportados. Após alterar a configuração do jogo, preserve os catálogos vigentes e execute o exportador da área modificada. Para o atlas, o script é `Hard/Economia/Atualizar.ps1`. Confira as contagens e os avisos antes de recarregar a página. Os rankings e os saldos atuais usam leituras do banco a cada consulta. O histórico de Zen depende das amostras gravadas pelo monitor. Datas sem referência válida ficam sem comparação.

Em Chrome sem login, 25 rotas foram abertas a 1.366 e a 375 pixels de largura, incluindo o cadastro, sem exceções JavaScript ou extrapolação horizontal da página. A busca da Arena, seleção pela lista e pelo mapa, zoom e retorno à chegada foram exercitados nas duas larguras. O centro X 20, Y 36 exibiu os dois grupos compartilhados, e uma pesquisa inexistente exibiu zero resultados. Os comandos exibidos de SHA-256 passaram a ter os nomes reais dos ZIPs. O teste HTTP isolado `Scripts/Testar-Portal.ps1` validou 56 respostas com autenticação simulada em memória e consultas de rankings e agregados em leitura.

No laboratório, a [sessão em navegador](evidencias/painel-homologacao-20261217-100029288.json) passou nas duas larguras, inclusive a negação de acesso administrativo. No portal local, ambos os downloads foram lidos até o último byte e conferidos contra o manifesto. Consulte [Testes](TESTES.md).

**PENDENTE** no ambiente real ficam cadastro e login de uma conta de teste autorizada, verificação das telas após autenticação no navegador, recuperação por e-mail e prova da troca de senha em manutenção, operações sobre personagens, integração de eventos ao vivo e canal de Discord confirmado. O site atende somente ao computador local. Publicação pela internet e pagamentos permanecem fora da operação.
