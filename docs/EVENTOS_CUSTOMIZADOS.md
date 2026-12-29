# Eventos personalizados

Em 17/12/2026 o agendamento e a resolução de conflitos estão **TESTADOS** em laboratório. A execução de atividades no jogo está **BLOQUEADA** até existir um mecanismo validado para participantes, resultado e entrega. A grade pública do [portal](PORTAL.md) deriva de `Hard/Eventos/agenda.json`. A grade do laboratório fica em `Hard/Eventos/calendario.json` e não envia anúncios ao cliente.

| Atividade simulada | Início e duração em São Paulo | Critério proposto | Falta comprovar no jogo |
|---|---|---|---|
| A Ira de Kundun | Diariamente às 21h por 30 min | Dano acumulado e participação válida | Origem do dano, mapa e limite por pessoa |
| Apocalipse Dourado | Sexta às 22h por 30 min | Grupos em mapas 0, 3 e 2 | Spawns específicos e contribuição individual |
| Guerra das Nações | Sábado às 19h por 45 min | Pontos da facção e desempate por objetivos | Pontuação de Gens, facções opostas e impedimento de combinação de resultados |
| Battle Royale | Sábado às 21h por 40 min | Último vivo em faixa de reset comparável | Inscrições, isolamento da arena, equipamentos, morte e desconexão |
| Caça ao Tesouro | Diariamente às 15h e 19h por 20 min | Primeiro a abrir o baú autorizado | Células válidas, pistas, abertura e retirada únicas |
| Mercador Misterioso | Três janelas diárias de 30 min | Estoque limitado e cotas por conta | Inventário, preço, posição e débito atômico |
| Chaos Frenzy | Quarta às 21h por 60 min | Substitui o bônus semanal por 25 pontos percentuais | Receita permitida, chance no cliente e transação nativa |

As janelas usam entradas gratuitas de teste, nível de 1 a 1.700 e reset mínimo zero. A Guerra das Nações e o Battle Royale exigem ao menos dois participantes no desenho atual. O teto de participantes e as faixas competitivas ainda precisam de definição. A proposta admite uma participação por conta e ocorrência, sem pontuação enquanto desconectado. No Battle Royale a desconexão elimina e impede a reinscrição na rodada. Os campos de regras e recompensas no JSON expressam intenções de design. O programa aplica apenas as janelas, os mapas sorteados, os avisos internos e os efeitos matemáticos da [grade semanal](EVENTOS_SEMANAIS.md).

## Conflitos e recuperação

O canal principal reserva sábado às 19h para Nações em lugar da Caça, sábado às 21h para Battle Royale em lugar de Kundun e domingo das 20h às 22h para Siege. Uma janela que perdeu todo o intervalo fica sem execução. As janelas em canais independentes podem coexistir. O mercador usa blocos distintos do dia e mapas 0, 2, 3 e 51. O simulador preserva o resultado após reinício usando o mesmo arquivo privado de sorteio. Nenhum endereço futuro do mercador é publicado.

Os 29 registros manuais desligados contêm critérios para campanhas, quiz, matemática, palavras, corrida, PvE, PvP, guildas e demais modalidades. Exigem data e horários para simulação. Não há prêmio monetário ou aposta. Antes de liberar qualquer modalidade, definir limites, critério de vitória verificável pelo servidor, inventário, tratamento de empate, reconexões e recibo de prêmio. Testar duas execuções concorrentes e reprocessamento de entrega em ambiente isolado.

## Integração

A documentação local `Data/Scripts/Server_LuaAPI_Documentation.md` lista `OnMonsterDie`, `OnUserDie`, `OnItemGet` e `OnTradeConfirm`. Exemplo e assinatura de `OnMonsterDie` apresentam os dois argumentos em ordens diferentes. A morte isolada não comprova a contribuição por dano. Confirmar callbacks com dados controlados antes de premiar. Consulte [recompensas](RECOMPENSAS.md) e [calendário anual](CALENDARIO_ANUAL.md).

As 161 verificações de `Testar-Eventos.ps1` incluem conflitos e transições relevantes, restauração de estado e três sorteios por dia durante 31 dias. A evidência de 17/12 está em `Hard/Eventos/Laboratorio/Execucao-968083336f4047978e1ae7812ff234c5/resultado.json`. Contas, processos do jogo e SQL permaneceram intactos.
