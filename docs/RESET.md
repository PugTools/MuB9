# Reset Hard

> Atualização de 26/12, às 12h. Consulte a [Central Hard](CENTRAL_HARD.md) para a operação atual, os pré-requisitos e os testes. O histórico abaixo descreve a etapa anterior.

**TESTADO** em memória e em [lote SQL isolado](RESET_ISOLADO.md). **BLOQUEADO** para uso no servidor em produção. Não copiar as tabelas de amostra para Data.

Na distribuição de 16/12/2026, `Data/Util/ResetTable.txt` contém somente o cabeçalho e o terminador. O Command.dat normal configura reset a partir de 400 com custo 0, início em 1, incremento 1 e zero pontos de reset em AL0. O limite configurado em AL0 é 10.000, inclusive nos campos diário, semanal e mensal. Os caminhos Master e Enhance também estão ligados. Isso permite que o ambiente de testes siga regras diferentes da meta Hard.

## Política em laboratório

A [configuração central](../Hard/regras.json) exige nível total 1700 para todas as contas. Grand Reset está desligado. O custo usa o próximo reset, sem desconto VIP. Valores em milhões de Zen por operação.

| Próximo | Milhões | Próximo | Milhões |
|---|---:|---|---:|
| 1–10 | 1 | 81–90 | 150 |
| 11–20 | 5 | 91–100 | 200 |
| 21–30 | 10 | 101–110 | 250 |
| 31–40 | 20 | 111–120 | 300 |
| 41–50 | 40 | 121–130 | 350 |
| 51–60 | 60 | 131–140 | 400 |
| 61–70 | 80 | 141–150 | 450 |
| 71–80 | 100 | 151 em diante | 500 |

`Progresso.lua` calcula os pontos disponíveis como 500 vezes o novo contador mais os pontos permanentes informados pelo adaptador. Recomeça com atributos da classe, nível 1 e experiência normal e avançada zerada. Se houver cinco pesos, reparte os pontos pelos maiores restos, com desempate pela ordem dos atributos. Preserva os demais campos no adaptador simulado. Exige confirmação explícita de compatibilidade com equipamentos, mapa, estágio e árvores. Recusa saldo ou capacidade insuficiente, contador inválido, versão desatualizada, sessão travada e transação sem confirmação.

## Como repetir o teste

Na raiz do projeto, em Windows PowerShell 64 bits, execute o script local já inspecionado.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Hard\Nucleo\Testar-Nucleo.ps1"
```

O script confere os hashes das duas cópias Lua 5.4.4 e usa a biblioteca do próprio GameServer em processo de teste. As 384 asserções de `Teste-Nucleo.lua` passaram, incluindo comandos e todos os limites de faixa. Foram comparadas 32 linhas, 16 em cada hipótese de indexação, com as quatro colunas de nível, preço e pontos. `Gerar-Perfil.ps1` gera cópias de laboratório e registra 154 bloqueios nos dois perfis de comandos. O backup anterior à validação está em `Backup/Hard/Antes-Nucleo-Eventos-20261216-233914`.

A tabela base 0 supõe consulta pelo contador já realizado. A base 1 supõe consulta pelo próximo número. Falta registrar qual o servidor usa, se compara nível total ou normal e como interpreta Point. Não aplicar as duas variantes. Para publicar será necessário comprovar que a API efetua cobrança, pontos, contador, inventário, árvores, reconexão e sincronização em uma operação consistente, com chave única compartilhada pelos servidores. O bloqueio de reentrada e o controle de versão foram testados com um adaptador em memória. Sem gravação SQL e sem registro de comandos no servidor.

## Projeção no jogo e no portal em 18/12

Use `/resetinfo` para conferir a meta de 1.700, o preço do próximo reset, o que falta em níveis e Zen da mochila e o total projetado de pontos de reset. O painel de cada personagem calcula a mesma estimativa a partir dos dados salvos. Os cálculos somam o nível normal e o valor Master disponível, sem contar pontos das árvores como níveis. O baú fica fora do saldo. O cliente ainda precisa confirmar a representação dos níveis avançados. O aviso de limite aparece quando a projeção dos pontos supera um inteiro de 32 bits.

A atualização de 18/12 desligou os comandos de reset normal, Master, Enhanced e automático nas quatro faixas para impedir o reset gratuito. Os valores antigos de 400 e custo zero estão inativos. O gerador usa os custos e pontos de [regras.json](../Hard/regras.json) para a consulta. A execução do reset de 1.700 depende da confirmação indicada acima. Nenhum contador ou atributo existente foi zerado.
