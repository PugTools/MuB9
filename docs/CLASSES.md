# Classes e evolução

Em 26/12/2026, a conferência dos arquivos identificou 56 evoluções nas 15 famílias. O portal lista as missões de cada etapa e o nível de conclusão. Os [testes isolados](PRIORIDADE_1.md) cobriram reset, atributos e reconexão simulada. Falta percorrer as missões e validar o combate no cliente.

`Hard/Nucleo/Gerar-Catalogos.ps1` relaciona `Data/Character/DefaultClassInfo.txt`, Quest.xml, Skill.xml, MasterSkillTree.xml, EnhanceSkillTree.xml, Item.xml, Common.dat e os registros DefaultClassType do script de criação do MuOnline. O catálogo fica em [classes.json](../Hard/Nucleo/classes.json). A coluna BD é o identificador inicial do script, não um código de evolução. Os números das árvores contam elementos Skill.

| ID | Código | BD | Classe de referência | Pontos por nível | Master | Enhanced | Segunda classe aos 150 |
|---:|---|---:|---|---:|---:|---:|---|
| 0 | DW | 0 | Dark Wizard | 5 | 71 | 129 | Sim |
| 1 | DK | 16 | Dark Knight | 5 | 70 | 212 | Sim |
| 2 | FE | 32 | Fairy Elf | 5 | 77 | 212 | Sim |
| 3 | MG | 48 | Magic Gladiator | 7 | 77 | 319 | Pula |
| 4 | DL | 64 | Dark Lord | 7 | 67 | 167 | Pula |
| 5 | SU | 80 | Summoner | 5 | 66 | 167 | Sim |
| 6 | RF | 96 | Rage Fighter | 7 | 61 | 129 | Pula |
| 7 | GL | 112 | Grow Lancer | 7 | 69 | 205 | Pula |
| 8 | RW | 128 | Rune Wizard | 5 | 66 | 167 | Sim |
| 9 | SL | 144 | Slayer | 5 | 58 | 129 | Sim |
| 10 | GC | 160 | Gun Crusher | 5 | 56 | 129 | Sim |
| 11 | KM | 176 | White Wizard · Kundun | 5 | 63 | 129 | Sim |
| 12 | LM | 192 | Mage · Lemuria | 5 | 69 | 129 | Sim |
| 13 | IK | 208 | Illusion Knight | 5 | 58 | 129 | Sim |
| 14 | AL | 224 | Alchemist | 5 | 66 | 129 | Sim |

Os nomes de exibição por estágio em classes.json são rótulos de referência do gerador. Validar a grafia no cliente antes de anunciar. O catálogo registra requisito de classe e índice de quest para cada etapa, além de atributos base e amostras de habilidades e equipamentos. A contagem de equipamentos considera as seções de 0 a 11 e o filtro por classe. Não valida todos os requisitos de uso.

`CharacterCreationLimit.xml` habilita o limite de cinco personagens por conta. O script de banco contém dez campos GameID. Respeitar o limite configurado no jogo. A matriz completa requer pelo menos três contas de teste se todas as classes forem mantidas.

O teste Lua conferiu as bases das quinze classes, distribuição de atributos e bloqueio de Comando fora de DL. Nenhuma conta foi criada. A próxima bateria deve cobrir as missões de progressão, pontos, cartas, asas, pets, montarias, animações, PvE, PvP e persistência após reconexão. Registrar classe, estágio, mapa e evidência por caso.
