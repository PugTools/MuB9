# Histórico de execução

## 26/12/2026 · Central Hard

- [Sete tabelas da Central](CENTRAL_HARD.md) instaladas vazias e rotas privadas ativas localmente.
- Agendamento de reset, recompensas em GP, custódia, transferências, agrupamento, venda e leilão.
- Rotina de início reutiliza o portal ativo para processar a fila sem criar serviço no Windows.

## 26/12/2026

- [Entrega e pendências](ENTREGA_26.md) com o registro vazio de recibos de Zen, compras do titular e visão administrativa do Pix.
- [Verificações](TESTES.md) da fila do GameServer, das falhas de posição, do reset transacional de laboratório e da apuração de indicações.
- Partida local com sete processos. Nenhuma atualização de contas ou exposição à internet.

## 22/12/2026

- Instalei o perfil nos dois mundos com limpeza nativa de PK desligada, orçamento de PK e distribuição por pesos com confirmação, medição de treino e diagnóstico de reset. Mantive os valores de XP, drops e VIPs.
- Adicionei desafios por hora, medalhas por conta, classificação por classe e período, extrato de Zen e histórico de valores anunciados. A agenda se renova ao abrir o portal em um novo dia.
- Corrigi 21 posições individuais de monstros em três lotes. Cada partida foi precedida de leitura dos contadores online, lojas e ataques offline, sem encerramento forçado.
- Verifiquei o [portal e os módulos](TESTES.md) em isolamento. A [entrega](ENTREGA22.md) detalha arquivos, saldos, SQL e restrições. Nenhuma nova tabela permanente ou conta foi criada.

## 21/12/2026

- À tarde, [objetivos individuais e ciclo do castelo](METAS_CONTA.md), consulta [Joias](BANCO_JOIAS.md) e reconhecimento da carga dos mapas no portal. Confirmação de login recebida antes da atualização.
- [Duas posições](SPOTS.md) corrigidas em Kalima 7 e Kubera Mine 2. Reinício dos dois mundos vazios, sem parar os serviços auxiliares.
- [Lote de reset isolado](RESET_ISOLADO.md) e ampliação dos [testes](TESTES.md). Nenhum crédito real.

- [Fechamento do Hard](FECHAMENTO_HARD.md) com perfil Free, Ouro e Diamante, AL1 reservada e simulação de validade alinhada ao operador local.
- Integração do mural, troca de senha em manutenção, consulta de reset, vínculos do Gremory e apuração privada de objetivos. O cadastro original foi preservado.
- Novos comandos 92 a 99, revisão de dois pontos de monstros e atualização do Atlas.
- [Testes isolados](TESTES.md) com credenciais de laboratório em memória, sem alterar contas do MU.

## 20/12/2026

- [Entrega por seção do Projeto Master](ENTREGA_HARD.md). Código e documentação em `Hard/Portal`, `Hard/Vip`, `Hard/Nucleo`, `Scripts` e `docs`. O portal local foi compilado e o perfil de chat atualizado para a próxima partida dos mundos.
- Guias de treino e ajuda, agenda com avisos opcionais, custo de atributos e comparação de equipamento. Catálogo de itens e lojas consultado a partir dos arquivos do servidor. Preservados preços, equipamentos e inventários.
- Painel de progresso, indicadores de caça, sessões, suporte com histórico, convites, baús e operação. Cadastro original preservado. Sem alteração nos bancos, backup, execução de testes ou reinício de processos nesta etapa.

## 17/12/2026 pela manhã

- **Spots em produção local.** Com os processos desligados, corrigi os pontos bloqueados de 122 e 142. Na primeira carga houve cinco falhas residuais no mapa 122. Reavaliei a área de sorteio, verifiquei que o servidor estava vazio e reiniciei apenas o GameServer pela janela. Às 09h57 ele se registrou no JoinServer. A última leitura mostrou zero falhas nos três mapas trabalhados. [Versões e hashes](SPOTS.md).
- **Portal local.** Corrigidos o caminho de compilação da versão de laboratório e o encerramento de respostas HTTP com corpo pendente. A versão real foi recompilada e aberta em loopback. A página de cadastro e o binário PortalMU foram preservados. Mapa interativo da Arena, CSS responsivo, navegação e conferência de downloads validados. [Resultados](TESTES.md).
- **Laboratórios.** Finalizados os ensaios de objetivos, agendamento, núcleo de classes e cenários de economia. Mudanças de regras permanecem fora dos arquivos consumidos pelo jogo. A nova rotina de monitoramento registra leituras e alertas locais com backup diário opcional.
- **Governança.** Auditoria do banco por leitura, matriz funcional e guia de operação revisados. A verificação de mídia não cria bancos. Não houve criação de usuário real, alteração de registro de personagem, compra, mudança administrativa ou alteração de firewall nesta revisão.

## 16/12/2026

A Arena encontrada no disco já continha 337 grupos. O log registrou 994 erros de posição nesse mapa. Preservada a cópia original, foram alteradas as áreas de nascimento e ajustados os comentários descritivos. A primeira carga corrigida registrou zero erros no mapa 6. O atlas passou a reconhecer o teletransporte público de Arena e omitir os dez chefes da camada pública. Foram verificadas regras nativas, laboratórios de transações e documentos de progressão.

## 14/12/2026 e instalação anterior

Auditoria inicial, configuração de backups com verificação de hashes e mídia SQL e construção dos módulos do perfil Hard. A instalação, o cliente em português parcial, o editor e a configuração local anterior estão no [relatório original](../RELATORIO-MU-LOCAL.md). Os registros históricos são fotografias da época. Para operação atual use o [manual](MANUAL_ADMINISTRADOR.md).

## 17/12/2026 à tarde e à noite

- **Perfil local**. XP Master de AL0 ajustada para 10. Ataque offline com 500.000 Zen nas quatro faixas e até 240 minutos em AL0. Comandos de dinheiro e troca de classe desligados pelas chaves nativas. Preservados resets antigos, drops e limites avançados. Originais em `Backup/Hard/Configuracao-20261217-150122902`.
- **Chat e agenda**. Instalados módulos de [consultas](COMANDOS.md), registro de boas-vindas e mensagens 990 e 991. Seis arquivos de [eventos](EVENTOS_TRADICIONAIS.md) tiveram a agenda atualizada. Backup em `Backup/Hard/Revisao-20261217-195944767`, incluindo o estágio antes da agenda. Os testes conferem a versão publicada e o modelo isolado.
- **Mapas**. Ajustados Dungeon, Atlans, Aida, Swamp of Calmness, Urk Mountain 1 e Crimson Icarus. Os 1.756 registros foram preservados conforme [tabela de posições](POSICOES.md). Nenhuma correção automática de terreno ou de recompensa aplicada. [Diagnóstico de Crywolf](../Ajustes/Arena/Crywolf/DIAGNOSTICO.md).
- **Operação**. Portal recompilado com histórico privado de Zen. Incluídas medições agregadas e atualização automática de catálogos enquanto Monitorar MU.cmd estiver aberto. O alerta inicial ajustável usa 100 milhões de Zen de variação. Incluídos o verificador de partida, os testes de saldos e a validação de objetivos entre reinícios.
- **Partida**. Backup confirmado dos arquivos e dos dois bancos. Os sete executáveis, os registros nos mundos e o portal responderam ao [teste local](TESTES.md). Sem novas contas, mudanças manuais em personagens, serviço adicional ou modificação do firewall. O usuário confirmou uma sessão de jogo anterior. A entrada com as novas configurações continua pendente.

## 18/12/2026 · VIP por conta e avanço Hard

- Conferi as faixas nativas, os perfis Common, Custom e Command nos dois mundos, as tabelas da conta e as rotinas nativas de validade. Os mundos estavam desligados e a única conta era Free, sem sessões. Não houve mudança de conta, banco, serviço do Windows ou firewall.
- Criei [Perfil-Vip.ps1](../Scripts/Perfil-Vip.ps1), o modelo de consultas e o [perfil](../Hard/Vip/perfil.json). Apliquei XP normal e Master, baús e farm em AL0 a AL3, mensagens do idioma, consultas Lua e atualização dos catálogos. A escolha provisória mantém Ouro em espera. O cálculo de reset exibe o custo do próximo número, o saldo e os níveis faltantes e o total projetado de pontos. O comando de reset nativo segue ativo no 400.
- Criei **Gerenciar VIP.cmd**, [Vip-Local.ps1](../Scripts/Vip-Local.ps1) e o módulo [Hard/Vip](../Hard/Vip). O [operador](SISTEMA_VIP.md) restringe concessões à manutenção local. Atualizei o simulador em Hard/Transacoes, o portal em Hard/Portal, a compilação e os testes. Foram recompilados os executáveis dos dois modos do portal. O painel mostra validade, aviso, histórico, dados agregados para administração e uma simulação de reset por personagem. Não há compras reais.
- Cópias anteriores em `Backup/Hard/Vip-20261217-202119185`, `PlanosVip-20261217-202050654`, `PerfilVip-20261218-015119666`, `AvancoVip-20261218-015910716` e `PerfilVip-20261218-020105938` sob Backup/Hard. A primeira versão do motor foi preservada em `Hard/Transacoes/Execucoes/antes-vip-20261217-202035653`. Os testes de concessão usam apenas simulações.
- O servidor foi ligado por script e os sete processos responderam. [Testes e limitações](TESTES.md) e [próximas provas](ROADMAP.md).
