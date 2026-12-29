# Verificação das magias em 28/12/2026

O script auditar.py lê as tabelas do servidor e gera habilidades.csv e revisao.csv. O cliente.py compara arquivos selecionados do cliente original, do cliente local e do ZIP Brasil. Ambos usam a biblioteca padrão do Python 3.13 e podem ser executados a partir desta pasta.

## Resultado

- Os cinco arquivos de definição de habilidades, itens, árvore Master, requisitos e redução de dano consultados na AWS têm o mesmo SHA-256 das cópias locais. A validação de requisitos está ativa.
- Há 955 IDs únicos. Foram verificadas as referências de 994 entradas Master, 2.481 entradas de evolução e 120 passivas, além dos vínculos iniciais, dos 16 primeiros pergaminhos e das 33 regras de SkillRequire.txt. O ID 736 e o item 12,302 de uma dessas regras estão ausentes das tabelas ativas. Preservar a regra até confirmar o suporte dessa habilidade na versão.
- Os 2.463 arquivos de habilidades e efeitos selecionados são idênticos nas três cópias examinadas.
- Flame normal é ID 5. Para MG, a configuração indica nível 35, Energia 160, mana 50, BP 0, alcance 6 e Delay 0. A árvore Master do MG aponta para 483. A configuração de redução de dano não contém entradas ativas. O observador Lua de habilidades retorna true. Esses dados não demonstram execução dentro do jogo.

## Reprodução

Em 28/12, o GameServer normal da AWS iniciou o diagnóstico B9CAST às 17h13 UTC. A configuração WriteAntiHackLog foi ativada nesse mundo e o AntiSpeed permaneceu ativo. O ScriptMain.lua compartilhado na AWS inclui Medir.lua antes do registro das consultas. O mundo CS não foi reiniciado e só lerá esse arquivo em nova inicialização. Os arquivos locais de produção não receberam a instrumentação temporária.

O primeiro evento de habilidade após entrar no mundo inicia uma janela de até cinco minutos. O comando /treino iniciar reinicia a janela inclusive quando a versão do jogo não envia o evento. /treino cancelar interrompe a coleta. O limite global é 180 resumos B9CAST por processo até recarregar o Lua. Esse limite não se aplica ao log nativo do anticheat.

Em GameServer/LOG, filtre B9CAST. Cada linha identifica uma série temporária pelo campo s, sem nome ou conta. Os campos ms e dt indicam o tempo de acompanhamento e a duração da amostra. n conta validações Lua, skill é o último ID observado, gap é o maior intervalo entre eventos e idle mede o tempo desde o último. Todos os tempos são em milissegundos. mp é a mana no fim da janela e delta é a variação líquida, incluindo poções e regeneração. kills conta eventos de abate. Nenhuma dessas métricas comprova dano individual. A ausência de evento Lua também pode indicar falta de suporte ao evento.

Para encerrar o diagnóstico depois da reprodução, conferir se o ScriptMain.lua remoto ainda tem SHA256 D7BF55BFEE54CEC20537B98AEC1C9F36E578007927F9D740E95336111D57E60F. Se estiver intacto, a versão local original tem SHA256 DC4C21F0DD5710B091F3C538348E576FBB50D3D80AC52ED0FBA4D0B9EE02CC4D. Restaurar apenas esse arquivo e a opção WriteAntiHackLog anterior, com o mundo vazio. Não copiar o Common.dat local sobre o remoto.

Com o MG em área de combate, desative o Helper e a opção Ocultar efeitos. Use apenas Flame contra um monstro a dois ou três passos. Observe o início da animação, o consumo imediato de mana e a vida do alvo. Compare com outra magia no mesmo local. Anote horário de Brasília e mapa. A posição salva no banco não indica necessariamente onde ocorreu o erro.

Caso o personagem já tenha acesso à Arena e o comando esteja disponível, use /treino iniciar, lance só Flame e depois use /treino medir no mesmo mapa. O observador pode mostrar o ID da habilidade recebida pelo Lua. Esse evento não confirma dano e pode estar ausente na versão. Encerre com /treino cancelar. Não altere o personagem para reproduzir o problema.
