# Calendário semanal Hard

**TESTADO** no simulador de 16/12/2026. O arquivo `Hard/Eventos/calendario.json` declara `ambiente=sandbox` e fuso `America/Sao_Paulo`. Os multiplicadores usam `Hard/regras.json`. O processo não escreve no GameServer ou no banco. Os horários da instalação estão em [eventos tradicionais](EVENTOS_TRADICIONAIS.md).

| Dia | Efeito ou agenda no simulador |
|---|---|
| Segunda | XP ×2. Taxas de referência de 20, 40, 80, 160, 320 e 640 |
| Terça | Joias ×2. Equipamentos comuns e XP ficam em ×1 |
| Quarta | Chaos +15 pontos percentuais. Das 21h às 22h, +25 substitui +15 |
| Quinta | Equipamentos comuns ×2. Sem multiplicador de joias |
| Sexta | Invasões às 12h, 16h, 20h e 23h por 20 minutos. Apocalipse às 22h |
| Sábado | Guerra das Nações às 19h e Battle Royale às 21h |
| Domingo | XP e drop elegível ×1,5. Chaos +10 pontos. Janela reservada para Siege às 20h |

Taxas de domingo por ordem Free até Diamante — 15, 30, 60, 120, 240 e 480. O cálculo limita a chance de Chaos ao teto fornecido pela receita. Os efeitos de dia inteiro começam à meia-noite e deixam de valer no início do dia seguinte. A distinção entre joias, comuns e itens elegíveis ainda depende da classificação de cada drop no servidor.

## Coordenação e testes

O maior valor de prioridade vence por canal. Em empate vale a ordem da chave de ocorrência. O estado é calculado a partir das janelas atuais. O ensaio restaurou a quarta-feira de +15 às 22h e removeu o efeito à meia-noite. A correção em `Agendador.cs` registra a retomada de uma janela suspensa sem repetir seu início. A agenda mantém oito dias de histórico, recusa relógio regressivo, trava acesso concorrente ao mesmo diretório e conserva a semente dos sorteios. As mensagens de 15, 5 e 1 minuto são registros internos. Não há emissão global para clientes.

Para repetir após revisar os arquivos locais, abra o Windows PowerShell na raiz.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Hard\Eventos\Testar-Eventos.ps1"
```

O teste cria um diretório exclusivo em `Hard/Eventos/Laboratorio`. A execução `Execucao-73d99c0384c04380916b47d6a289eda9/resultado.json` registrou 161 verificações do agendador, incluindo prioridades, término, retomada, reinício, duplicidade, bloqueio concorrente, horários inválidos e sorteios. Testou ciclos horário, diário, semanal, mensal, anual, por data, manual e aleatório. Backup prévio em `Backup/Hard/Antes-Nucleo-Eventos-20261216-233914`.

`Agendador.ps1` calcula o minuto corrente em `Privado`. A opção `-Continuo` repete a cada minuto até Ctrl+C, sem instalar serviço. Usar uma instância por diretório e preservar estado.json e sorteio.bin juntos. A trava local não coordena máquinas com estados separados. **BLOQUEADO** para bônus reais até validar seleção de itens e receitas, comunicação e remoção de bônus nos dois GameServers.
