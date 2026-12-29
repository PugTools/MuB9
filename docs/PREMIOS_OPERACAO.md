# Apuração privada de Goblin Points

> Atualização de 26/12, às 12h. Consulte a [Central Hard](CENTRAL_HARD.md) para a operação atual, os pré-requisitos e os testes. O histórico abaixo descreve a etapa anterior.

O [operador de apuração](../Hard/Premios/Fila-GP.ps1) consulta o SQL local com autenticação Windows e emite um relatório privado por membro. **Todo candidato permanece bloqueado, com valor de GP indefinido.** O recibo registra a apuração. Nenhum comando deste operador credita saldo, grava personagens, envia itens ou instala extensões SQL.

## Uso em manutenção

Execute no PowerShell do usuário Windows que guarda os [convites do portal](CARTEIRA_INDICACOES.md), na raiz do projeto. A apuração exige que os processos do jogo, servidores, editores, Manager e portal estejam fechados. Também recusa sessões conectadas e registros em `RestoreOffline`. A ferramenta não fecha processos.

```powershell
$membro = [int](Read-Host 'Código numérico do membro no painel')
$apuracao = & '.\Hard\Premios\Fila-GP.ps1' -Membro $membro
$apuracao.candidatos | Format-List
```

Sem `-Salvar`, o resultado fica em memória. Para registrar uma apuração atual e consultá-la pelo identificador, use

```powershell
$registro = & '.\Hard\Premios\Fila-GP.ps1' -Membro $membro -Salvar
$registro.Recibo
$consulta = & '.\Hard\Premios\Fila-GP.ps1' -LerFila $registro.Recibo
$consulta.Apuracao.candidatos | Format-List
```

A leitura pelo recibo dispensa SQL e dispensa parar o jogo. Os arquivos ficam em `Hard/Dados/FilaGP`, sob proteção do Windows vinculada ao usuário local. Mantenha o diretório e os resultados fora do cliente, da distribuição e do site público. A gravação usa uma trava exclusiva, valida o arquivo temporário e publica o recibo com nome único. Se os dados e a data de referência forem iguais, reutiliza o recibo anterior. Se algum dado mudar, o histórico conserva as duas apurações. As versões antigas de relatório continuam legíveis em seu formato original.

## Como interpretar

As [metas](../Hard/Eventos/metas.json) e os [limites](../Hard/Transacoes/limites.json) vêm das regras de homologação. A consulta usa somente contas comuns, personagens comuns e vínculos sem ambiguidade. A data do servidor SQL define o dia da missão da Arena. As contagens são agrupadas por personagem antes de usar o maior valor da conta para cada meta. Os personagens podem ser diferentes entre metas. Nomes de personagens, senhas, e-mails e códigos de convite ficam fora do recibo.

| Origem | Evidência usada | Limite da interpretação |
|---|---|---|
| Nível 400 | Nível básico atual em `Character.cLevel` | Não comprova nível 1700 ou histórico anterior a reset |
| Primeiro reset | Maior `Character.ResetCount` | Não informa o instante do reset |
| Cem abates | Abates disponíveis em `T_HuntingRecord` | O histórico disponível pode ser parcial |
| Arena | Abates do dia no mapa 6 em `T_HuntingRecord` | A contagem não comprova atividade humana |
| Indicação | Vínculo, variação nos resets e caça registrada a partir do dia seguinte ao convite | Também lista vínculos incompletos e explica o bloqueio |

Os identificadores combinam destino, origem da recompensa, membro de origem e ciclo. A Arena recebe uma chave por dia. Os demais marcos mantêm a mesma chave em apurações futuras. Não some candidatos de recibos distintos como se fossem novos prêmios. Contas alternativas e progresso anterior ao convite exigem verificação adicional.

## Teste isolado

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Hard\Premios\Fila-GP.ps1" -Isolado
```

Esse modo usa registros sintéticos em memória e os dois catálogos locais. Exercita as cinco origens, metas incompletas, ciclos, repetição, duplicidade e proteção do recibo. Não abre SQL, pasta de jogadores ou arquivo de relatório. A persistência em disco e a compatibilidade da consulta com o banco ativo dependem de validação em manutenção.

## O que continua bloqueado

Os arquivos `Estrutura.proposta.sql` e `Credito.proposta.sql` são propostas separadas, sem instalação ou chamada pelo operador. Cobrem somente nível 400, primeiro reset e indicação. Não os execute no banco de jogo. A entrega automática exige comprovação de fatos do GameServer, identidade independente por pessoa, controle de AFK, política aprovada e homologação de lançamento único no saldo nativo. O [modelo de recompensas](RECOMPENSAS.md) trata outras origens em laboratório.
