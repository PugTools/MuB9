# Calendário anual e passe

**IMPLEMENTADO** como modelo editável em `Hard/Eventos/calendario.json`. As 12 campanhas anuais e os 29 modelos manuais estão desligados. O primeiro dia de cada mês à meia-noite e a duração de 1.440 minutos são valores iniciais da simulação. Carnaval, Páscoa e Natal ainda precisam de datas da edição, regras e prêmios aprovados.

| Mês | Chave | Campanha |
|---|---|---|
| Janeiro | anual-1 | Invasão de Ano-Novo |
| Fevereiro | anual-2 | Carnaval de MU |
| Março | anual-3 | Festival das Joias |
| Abril | anual-4 | Invasão de Páscoa |
| Maio | anual-5 | Guerra dos Titãs |
| Junho | anual-6 | Festival Junino |
| Julho | anual-7 | Festival de Inverno |
| Agosto | anual-8 | Despertar dos Dragões |
| Setembro | anual-9 | Guerra das Nações |
| Outubro | anual-10 | Halloween |
| Novembro | anual-11 | Festival dos Tesouros |
| Dezembro | anual-12 | Natal e Cursed Santa |

## Edição e teste

1. Guarde uma cópia de `calendario.json` e trabalhe numa pasta isolada com a mesma estrutura de `Hard`. Preserve `ambiente=sandbox` e `fuso=America/Sao_Paulo`.
2. Para uma recorrência anual, edite `mes`, `dias`, `horarios` e `duracaoMin`. Para uma festa móvel, use `tipo=data`, `data` em AAAA-MM-DD e `horarios` em HH:mm. Há também modelos manuais 1 a 5 para inauguração, aniversário, retorno, novos jogadores e comemorações.
3. Na grade original, `Testar-Eventos.ps1` exige campanhas anuais desligadas. Para inspecionar janelas na cópia, utilize `Agendador.ps1` na data desejada ou chame `Evento.Validar` e `Evento.Gerar` em memória. Empates por canal usam a prioridade e depois a chave da ocorrência. Os testes verificam o dia 29/02/2028 e recusam 30/02.
4. Não copie o JSON para a pasta do emulador. A execução efetiva depende das [modalidades disponíveis](EVENTOS_CUSTOMIZADOS.md).

## Passe mensal

O XML nativo `Data/Event/BattlePass/BattlePass.xml` tem `Enabled=1`, `EnableGoldPass=1` e `EnablePremiumPass=0`. A última janela terminou em 30/12/2025 às 23h59. O estado efetivo no cliente requer verificação. O arquivo original foi preservado.

A cópia de `Hard/Eventos/Modelo/Data/Event/BattlePass/BattlePass.xml` contém 12 meses de 2027 do primeiro minuto ao último de cada mês. O passe e as opções Gold e Premium estão desligados. O teste comparou as 3 trilhas com os 20 níveis, XP crescente até 6.000, 25 missões diárias, uma especial, 14 recompensas distintas e 85 referências. A fonte do candidato é `Gerar-Modelo.ps1` com parâmetro `-AnoPasse`. Antes de regenerar, preserve o diretório Modelo e reveja as diferenças de todas as nove configurações geradas.

Abertura de temporada, XP no cliente, persistência, expiração e resgate no jogo seguem **BLOQUEADOS** até validação em uma instalação isolada, inclusive histórico de temporada e entrega irrepetível. Nenhum preço ou venda foi habilitado. A agenda real extraída do servidor fica em [eventos tradicionais](EVENTOS_TRADICIONAIS.md). Os resultados de 17/12/2026 podem ser consultados em `Hard/Eventos/Laboratorio/Execucao-968083336f4047978e1ae7812ff234c5/resultado.json`.
