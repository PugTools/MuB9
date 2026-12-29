# Calendário e campanhas do portal

Abra **Portal MU.cmd** e acesse `#campanhas`. A área **No jogo** consulta `/api/agenda` e mostra os horários publicados para cada dia e mundo em Brasília. Confirme no cliente se o evento abriu.

**Semana Hard**, **Ano** e **Eventos especiais** mostram propostas de `Hard/Eventos/calendario.json`. A semana considera a prioridade entre faixas simultâneas do mesmo canal. O calendário anual deixa a data de cada campanha pendente. O portal não consulta sorteios privados. Em **Objetivos**, filtre as metas de `metas.json` e as referências a missões de `MuQuest.xml` pela frequência. O portal não contabiliza progresso de jogadores nesta área.

**Passe** distingue o arquivo instalado do modelo em estudo. Consulte os períodos, as tarefas e as referências de premiação por nível e trilha. A interface não inicia campanhas, concede bônus, processa vendas ou resgata itens.

`Hard/Portal/Campanhas.cs` lê campos públicos para `/api/campanhas`. `Hard/Portal/campanhas.js` fornece a tela interativa. Implementação pendente de validação integrada.
