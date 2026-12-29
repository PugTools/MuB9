# Livros de habilidades do MU B9

Os dois arquivos `GameServerInfo - Skill.dat` do projeto desativavam a verificação de nível e atributos. A documentação do próprio arquivo, nas linhas 489 a 491, define `DisableSkillVerification=0` como o padrão que ativa essa verificação. A cópia de cada mundo altera somente esse dígito.

Execute `Conferir.ps1` para verificar as duas cópias, os 16 primeiros pergaminhos de magia e os requisitos da Bola de Fogo. Para a entrega, use somente os dois arquivos `.dat` nos caminhos relativos correspondentes sob `Server season 20.2-3`. Se o arquivo instalado tiver outras alterações, preserve-as e ajuste apenas a opção. Reinicie cada mundo vazio de forma normal.

## Validação pendente em jogo

Em ambiente de teste, use um Dark Wizard de nível 5 ou superior sem Bola de Fogo e sem bônus de energia. A loja da Pasi lista o pergaminho 15,3. A habilidade 4 exige 40 de energia em `Data/Skill/Skill.xml`.

1. Com 39 de energia, tente aprender a magia. Confira se o livro permanece na mochila e a magia continua ausente.
2. Com 40 de energia, tente de novo. Confira se o jogo consome um único livro e adiciona a habilidade.
3. Reconecte e confira se o inventário e a habilidade persistem.

O ajuste também pode impedir o uso de uma habilidade já aprendida se os atributos atuais forem insuficientes. Os registros locais só mostram carregamento e uso de habilidades. A API Lua documenta coleta e descarte de itens, sem um evento de veto antes de ler o livro. O teste estático não comprova a preservação do livro durante o uso. Nenhum item perdido foi reposto.
