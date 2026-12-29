# Objetivos de GP e consultas de 21/12

Abra **Portal MU.cmd**, entre em **Meu painel** e escolha **Objetivos de GP**. O atalho é `#metasconta`. A página compara a melhor marca individual de cada objetivo e mostra os registros por personagem. É possível atingir uma meta com cada personagem. As marcas de dois personagens não se somam.

| Indicador | Origem | Período |
|---|---|---|
| Nível normal | Character.cLevel | Último salvamento entre 1 e 400 |
| Resets | Character.ResetCount | Último contador válido |
| Monstros | T_HuntingRecord.MonsterKillCount | Dias válidos até hoje |
| Arena | Mesmo histórico no mapa 6 | Dia do SQL local |

Os quatro alvos vêm de [metas.json](../Hard/Eventos/metas.json). A consulta usa os filtros de titularidade e data da [apuração de GP](PREMIOS_OPERACAO.md). Exige uma conta comum, ativa e sem ambiguidades. As caçadas exigem que nome, conta e índice sejam os mesmos na ficha e no registro. O navegador não fornece o membro consultado. A ausência de histórico aparece como traço. A resposta não concede créditos, não emite recibos de pagamento e não expõe os índices das contas.

A contagem do comando `/recompensa` recomeça a cada sessão. A marca diária do painel pode diferir desse número até o próximo salvamento do jogo. Para consultar as sete joias, use [Joias da mochila](BANCO_JOIAS.md).

## Calendário do castelo

A página inicial e **Eventos** mostram o combate do ciclo salvo em MuCastle_DATA. O portal só usa um grupo de mapa 0 e o ciclo semanal local vigente. Os horários vêm dos estados 7 e 8 de `Data/Event/MuCastleData.dat`. Se o evento for desligado ou o ciclo estiver inválido, encerrado ou vencido, a página omite o horário. A data prevista não garante inscrição, abertura nem participação. O status do mundo exige executável no caminho correto, porta TCP detectada e contagem de monstros positiva. A confirmação de conexões por processo fica em [Conferir-Partida.ps1](../Scripts/Conferir-Partida.ps1).

## Validação

O laboratório confere a sessão e o bloqueio das rotas privadas, o esquema SQL, cenários de ausência de informação, contagens expiradas e a renderização das páginas com personagens fictícios. O jogador confirmou a entrada antes da atualização. Continuam pendentes a primeira leitura das joias pelo comando com o personagem e a comparação dos indicadores com a partida salva.
