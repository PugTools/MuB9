# Continuidade do MU B9 Hard

**26/12/2026 · 12h** · [Central Hard local](CENTRAL_HARD.md) ativada com sete tabelas vazias. Fila de reset por adesão, resgate de GP, custódia pelo Gremory e leilões em laboratório com 50 confirmações e 22 recusas ou reversões esperadas. Os dois mundos iniciaram. Próximas evidências necessárias são compatibilidade no retorno ao nível 1 e ciclo de saque pelo Gremory no cliente. Não validar personagens ou itens por suposição.

> [Entrega de 26/12](ENTREGA_26.md) · [Matriz das 54 seções](ENTREGA_HARD.md) · [Evidências](TESTES.md)

**26/12/2026** · Instalada a tabela vazia de recibos. O painel passou a mostrar compras do próprio jogador, visão do operador, depósitos e saques por dia, histórico da fila e progresso após a indicação. O reset passou por 240 cenários transacionais isolados. A próxima verificação é capturar um intervalo de combate na Arena com **Monitorar MU.cmd**, comparar com o horário da falha e conferir os comandos no cliente. Os pagamentos via Pix permanecem desativados. Naquela etapa a Central ainda não havia sido instalada.

**22/12/2026** · [Partida e alterações](ENTREGA22.md), [matriz](ENTREGA_HARD.md), [testes](TESTES.md) e [comandos](COMANDOS.md). A prioridade seguinte é comprovar no cliente o roteamento das consultas e efeitos de sessão. Naquela data, a tabela de recibos ainda aguardava decisão. Acesso externo, novas bases e operações reais de teste continuam fora desta execução.

Atualização de 21/12/2026. Veja o [fechamento](FECHAMENTO_HARD.md) e a [matriz das 54 seções](ENTREGA_HARD.md). A autorização mais recente permite testes isolados e partida local ao fim da implementação. Cadastro preservado. Sem concessão, gravação em contas reais, novos bancos, backups adicionais, abertura de portas externas ou pagamentos.

Atualização das 15h42. O jogador confirmou o login anterior à atualização. Os dois mundos carregaram os [novos comandos](COMANDOS.md). O portal mostra as [metas de GP e o horário do cerco](METAS_CONTA.md). Confira a leitura de `/joias painel` e as marcas registradas após o salvamento do jogo. A [persistência simulada](RESET_ISOLADO.md) mantém o reset efetivo bloqueado até a confirmação dos requisitos avançados.

## Estado e próxima ação por fase

| Fase | Estado verificado | Próximo passo que depende de evidência |
|---|---|---|
| 1 Auditoria | TESTADO o inventário e o cruzamento com a instalação. [Auditoria](AUDITORIA_SERVIDOR.md), [referências](BENCHMARK.md). | Manter os hashes das próximas versões, verificar dependências SQL antes de eventos especiais. |
| 2 Núcleo | IMPLEMENTADO o limite nativo de 1.700. TESTADO o cálculo offline de 15 classes, custos e atributos. | O perfil tem 23 consultas e avisos Lua e 5 comandos curtos de atributo. Os resets gratuitos foram desligados. Confirmar no chat, provar a base de índice de reset e o nível total após reconectar. Sem isso manter o perfil isolado. |
| 3 Economia | TESTADOS [simulador](ECONOMIA.md), regras e custódia em arquivos. IMPLEMENTADOS extrato de Zen, medição de treino e histórico de preços anunciados. TESTADO operador de manutenção em tabelas temporárias. BLOQUEADAS transferências online. | Medir ganhos por hora e identificar uma interface autorizada de débito e entrega atômicos. |
| 4 VIP e serviços | IMPLEMENTADOS Free, Ouro e Diamante, consulta, monitoramento de validade, distribuição de pontos por pesos, limpeza de PK e gestão de VIP com os mundos ativos e histórico de pedidos Pix. Apenas o destinatário precisa estar desconectado e sem atividade offline. TESTADO o ciclo do simulador e o cálculo local de prazo. | AL1 reservada. Validar em conta de teste a sessão, durações e efeitos por faixa. Pagamentos seguem desligados. |
| 5 Eventos | TESTADOS calendário e conflitos no modelo. IMPLEMENTADOS seis arquivos de horários e avisos de Happy Hour. Agenda nativa atualizada no primeiro acesso diário. Quiz, cálculo e palavras no mundo normal com medalhas no portal. | Conferir a primeira rodada com um jogador e o fim do evento. Comprovar disparo, fim e recuperação no jogo antes de usar multiplicadores. |
| 6 Portal | TESTADOS roteamento, download, atlas, cadastro simulado, suporte, histórico de Zen, medalhas, ranking por classe e período, administração local e carga com quatro clientes. | Ensaiar uma conta de teste com personagem sem tocar contas existentes quando houver ambiente autorizado. Revisar recuperação de senha e controle de privilégios. |
| 7 Sistemas avançados | EM DESENVOLVIMENTO. Objetivos, entregas, guildas, indicação e mercado ensaiados em arquivos. | Persistência e recuperação testadas em três processos de laboratório. Provar a identidade de eventos no jogo. Passe candidato de 2027 desligado. |
| 8 Operação | IMPLEMENTADOS painel local, monitor, alertas de Zen, atualização dos catálogos e verificações de backup. | Observar a virada de dia com o monitor em execução. Recuperação integral BLOQUEADA pela decisão de não criar bancos. |
| 9 Validação | TESTADOS três mapas, sete processos e consultas. PENDENTES combate pessoal, fluxo completo de personagem, carga de jogo e segunda rede. | Conferir Arena em X 67, Y 76, avaliar respawn de chefes e medir a margem no pico dos eventos. Acompanhar os [21 pontos de nascimento](NASCIMENTOS22.md) e as [caixas](DROP.md). |

## Entrega de 21/12

Consulte [VIP](SISTEMA_VIP.md), [novos comandos](COMANDOS.md), [prévia por personagem](RESET_CONTA.md), [troca de senha](SENHA_CONTA.md), [mural](MERCADO_NATIVO.md) e [apuração privada](PREMIOS_OPERACAO.md). O [fechamento](FECHAMENTO_HARD.md) detalha o que pode ser usado e os limites da versão.

## Entrega de 20/12

- **Fase 2** com ajuda por assunto, custo por comando e recomendação de treino pelo Atlas. O perfil de chat foi gravado para a próxima carga.
- **Fase 5** com avisos suplementares da agenda por mundo e por sessão. Visões diária, semanal, mensal e anual, incluindo a distinção entre campanhas planejadas e agenda da instalação.
- **Fases 6 e 7** com consulta de requisitos e lojas, comparação do item com o personagem, planejamento por pesos, sessões, chamados com conversa, destaques, baús, objetivos de caça, passe, guildas e convite individual. Entrega de GP, mercado, passe premium e prêmios automáticos permanecem bloqueados.
- **Fase 8** com a nova área [Operação](OPERACAO_HARD.md), indicadores de distribuição do Zen, serviços e lojas. Próxima etapa de implementação dos fluxos depende de registros de débito e crédito com origem, destino e identificador da operação.
- **Fase 9** adiada. O portal foi compilado. A versão de 20/12 ainda não foi executada.

## Atualização de 18/12 pela manhã

O perfil em `Scripts/Perfil-Vip.ps1` também gera os índices de Zen, GP por ciclo, seis melhorias da Chaos e bloqueia os resets gratuitos. [Comandos](COMANDOS.md) de atributo e [preços de viagem](ECONOMIA.md) atualizados. Foram tratados [13 pontos adicionais](POSICOES18.md) e a referência do terreno de Crywolf. O portal disponibiliza [rankings](RANKINGS.md) e busca de missões por classe e nível. A etapa de uso real deve conferir a sincronização de atributos e o preço da viagem no cliente antes da divulgação.

## Retomada segura

Na última partida o mundo registrou 18.399/20.000. Verifique o estado atual por `Scripts/Diagnostico.cmd` e `Scripts/Conferir-Mapas.ps1`. Não reaplique os XML já carregados. Confira o [histórico](CHANGELOG.md) e a pasta mais recente de Backup/Hard com confirmado.json. O [monitor](INFRAESTRUTURA.md) é opcional. O servidor de produção local não consome as regras do simulador. O [perfil VIP](SISTEMA_VIP.md) gerou os parâmetros nativos de quatro faixas. A venda, o reset Hard, o crédito financeiro e a entrega de mercado continuam fora da operação.

As evidências do laboratório e os logs de monitoramento ficam no próprio computador. O [procedimento de backup](BACKUP_RESTAURACAO.md) descreve os artefatos cobertos. Ao retomar após mudança de build ou dia, examine diferenças desde a última partida e registre testes novos sem apagar os anteriores.

## Sessão de 17/12 às 20h09

[Conferência do GS e GSCS](evidencias/partida-20261217-200951566.json) e [mundo normal](evidencias/mapas-20261217-200953487.json). Servidor iniciado por script e portal local recompilado. Não iniciar outra cópia. Acompanhe `/ajuda`, `/status` e `/eventos bc` com [Conferir-Partida.ps1](../Scripts/Conferir-Partida.ps1). Naquela data o reset legado ainda estava ativo. Foi desativado em 18/12. Nunca usar `/reset` como consulta. A documentação das fases 4 a 6 deste quadro usa as linhas temáticas. O roteiro principal numera VIP como 4, eventos como 5 e portal como 6.

## Sessão anterior de 18/12 às 02h03

[Partida dos mundos](evidencias/partida-20261218-020346612.json) e [mapas](evidencias/mapas-20261218-020348481.json). Os sete processos iniciaram com bloqueios externos ativos. O [perfil aplicado](../Hard/Vip/perfil.json) usa Free, Bronze, Prata e Diamante. Ouro permanece no comparador. A etapa seguinte é conferir `/vip`, `/rates` e `/resetinfo` no cliente, comparar a ficha salva após reconectar e medir o ganho por abate controlado. Mantenha o reset Hard em projeção até confirmar o total avançado e a segurança da gravação. Sem autorização para novos bancos ou concessões reais. Veja os [resultados](TESTES.md).
