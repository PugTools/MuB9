# Central de atividades

**IMPLEMENTADO no código do portal** · 20/12/2026. **BLOQUEADO no jogo** para inscrições, apuração e entrega dos eventos Hard. A alteração não iniciou processos, criou bancos, executou testes ou gerou backups.

A rota `#atividades` reúne as 31 modalidades da seção 20 do [Projeto Master](PROJETO_MASTER.md) e o Torneio PvP já previsto no calendário. A busca aceita nome, objetivo, referência nativa e recompensa. Os filtros separam modalidades, programação e mínimo de participantes. O mínimo do modelo indica a condição inicial de abertura. Uma disputa por equipes ainda depende da composição das equipes e das regras de inscrição.

Abra o título de qualquer evento para consultar a ficha completa. Por exemplo, `#atividades/kundun` mostra a classificação prevista por dano e a alternativa Batalha de Chefes quando constar da programação instalada. A Batalha de Chefes pode escolher outro inimigo. A ficha `#atividades/royale` indica que perder a conexão elimina o participante daquela rodada. A ficha `#atividades/manual-24` separa a proposta manual de Happy Hour da Hora do Bônus nativa.

## Como o portal monta as fichas

| Origem | Uso |
|---|---|
| [atividades.js](../Hard/Portal/atividades.js) | Liga o ID à categoria, ao critério prático proposto e, quando existe, a uma atividade nativa relacionada. |
| [calendario.json](../Hard/Eventos/calendario.json) via `/api/campanhas` | Fornece duração, taxa de entrada, requisitos, limites, critério, recompensa prevista, tratamento de desconexões e restrições. A API omite os locais e horários privados do mercador. |
| [agenda.json](../Hard/Eventos/agenda.json) via `/api/agenda` | Identifica alternativas por ID e calcula a próxima ocorrência futura publicada. O jogador pode abrir o evento para conferir o mundo e seus requisitos. |
| `/api/regras` | Informa o efeito previsto de Chaos Frenzy em pontos percentuais, sujeito às receitas e limites da [Chaos Machine](CHAOS_MACHINE.md). |

Os horários estão em Brasília. Os conflitos de sábado e domingo têm precedência sobre as janelas nominais de Kundun e Caça ao Tesouro. Consulte a grade resolvida em `#campanhas/semana`. Um sorteio do mercador continua privado. Quando a agenda ou as regras estão indisponíveis, a página omite os dados que dependem delas.

## Limites para ativação

Os critérios específicos de disputa descritos no fragmento são propostas. A execução continua subordinada às condições de [eventos personalizados](EVENTOS_CUSTOMIZADOS.md) e [recompensas](RECOMPENSAS.md). Quando o calendário não define teto, a ficha indica que a equipe ainda precisa escolher esse valor. Prêmios sem definição ficam bloqueados. Nenhum valor de GP ou regra de entrega decorre de semelhança com um evento nativo.

O fragmento usa somente consultas públicas e filtros locais. Nenhum resultado é homologado pelo navegador. A próxima etapa é comprovar no emulador os eventos de participação, os critérios de resultado, a proteção contra duplicidade e a entrega única por conta antes de habilitar uma modalidade.
