# Progressão da build MUDevs FREE Season 20.2-3

Verificação local em 16/12/2026. **TESTADO** para os limites dos arquivos e a soma em laboratório. **PENDENTE** para atingir o último nível no cliente, salvar e reconectar.

**O nível máximo configurado é 1700.** Os dois arquivos `GameServer*/DATA/GameServerInfo - Common.dat` declaram a soma de 400 níveis normais, 400 Master e 900 Enhanced. Preservar os limites individuais. Alterar os campos de 400 para 1700 invalidaria a progressão esperada.

| Marco | Evidência local | Validação |
|---|---|---|
| Nível 1 | Valores iniciais de DefaultClassType no script de criação do MuOnline | 15 classes mapeadas |
| 150 | Quest.xml, índices 0 e 1 | MG, DL, RF e GL pulam esta etapa |
| 380 e 400 | Quest 4, seguida de 5 e 6 | Terceira classe |
| 800 | Quests 7 a 9 | Quarta classe e transição para Enhanced |
| 1200 | Quests 10 a 12 para Nuke, Bolt e AoE | Quinta classe. Índices 13 e 14 de montaria exigem o estágio 5 |
| 1700 | MasterSkillTreeMaxLevel 400 e EnhanceSkillTreeMaxLevel 900 | Soma máxima do modelo. O cliente ainda precisa confirmá-la |

## XP, pontos e acesso

Desde 18/12 o [perfil VIP](SISTEMA_VIP.md) define XP normal e Master em 10, 20, 40 e 320, respectivamente de AL0 a AL3. Evento e missão seguem em 5. Os alvos mínimos de monstro correspondem aos níveis 95 para Master e 160 para Enhanced. Estes são valores dos campos de configuração. A taxa final pode variar com grupo, mapa e bônus.

MasterSkillTree e EnhanceSkillTree estão ligados, com um ponto de árvore configurado por nível. O núcleo AbilityEnhacementCore começa em 1200. A pasta `Data/Skill/AbilityEnhancementCore` contém os arquivos de opções, partículas, redução e evolução das cartas. Em AbilityLevelUP.xml existem Skill, Option e Elite. A presença das tabelas não confirma que as cartas funcionem no cliente.

Os quatro limites MaxStatPoint_AL são 65.000. `AllowUseMasterLevelInMoveAfterReset=0` exige cuidado com o mapa de retorno. Antes do reset, conferir exigências dos itens equipados, portais, classe, pontos e árvores. O modelo rejeita a operação por padrão se o adaptador não atestar compatibilidade.

## Persistência e teste

O script local `DB/**/MuOnline Create Script.sql` declara Character.cLevel, Experience, LevelUpPoint e ResetCount como int. MasterSkillTree usa MasterLevel int e MasterExperience bigint. EnhanceSkillTree guarda pontos e estruturas binárias. Não há evidência suficiente para obter um nível Enhanced separado somando os pontos da árvore. Um MasterLevel que já inclua o trecho avançado não pode ser contado duas vezes.

`Hard/Nucleo/Testar-Nucleo.ps1` executou o modelo Lua com personagens apenas em memória. Bloqueou reset em 1699, Enhanced acima de 900 e etapas incompatíveis. Validou a configuração de início e a transição de 1700 para 1 no modelo. Nenhuma consulta ao banco ou mudança de XP, personagem ou serviço.

Próxima prova em ambiente isolado autorizado — comparar cliente, estado do servidor e persistência em 399/400, 799/800, 1199/1200 e 1699/1700, incluindo reconexão e troca de mapa. Ver [classes](CLASSES.md) e [reset](RESET.md).

## Perfil local de 17/12/2026

Nos dois mundos, o valor de experiência Master de AL0 passou a 10, igual ao campo de experiência normal. Os limites de nível e as árvores foram preservados. O atalho de troca de classe está desativado em CommandChangeSwitch. Compare a exibição de `/status` com o cliente antes de usar o total para qualquer operação.

## Atributos após o nível 400

A versão de 29/12 usa o valor LevelUpPoint da classe definido no Common.dat de cada mundo, inclusive nas evoluções. Magic Gladiator, Dark Lord, Rage Fighter e Grow Lancer recebem 7 pontos por nível Master ou Enhanced. As demais classes recebem 5. O nível 400 não recebe o bônus. Os níveis totais 401, 800, 801 e 1700 rendem respectivamente 5, 2.000, 2.005 e 6.500 pontos extras acumulados nas classes de 5, ou 7, 2.800, 2.807 e 9.100 nas de 7. As árvores mantêm sua pontuação própria. O reset recalcula os pontos conforme a Central e inicia outro ciclo de progressão.

O temporizador de B9Consultas verifica fichas carregadas. A pasta privada Hard/Dados/PontosMaster deve ser compartilhada pelos mundos e preservada junto com o banco na migração e restauração. Não apague os recibos. A última linha guarda o maior nível adicional pago naquela conta, personagem e reset. Cada registro tem quatro dígitos e LF. O arquivo inicio.log indica a abertura da biblioteca de arquivos no carregamento.

O registro em disco precede a alteração em memória. Uma queda antes do salvamento do personagem pode deixar um crédito pendente. Verifique o histórico antes de compensar. A verificação presume uma sessão ativa por personagem e MasterLevel cumulativo de 0 a 1300. A transição Enhanced precisa de confirmação no cliente real.

Execute Ajustes/Skills28/Testar-Master.ps1 para testar em fichas simuladas. O teste usa a DLL Lua da instalação e uma pasta temporária exclusiva.
