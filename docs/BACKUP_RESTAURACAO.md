# Backup e recuperação

[Backup-Hard.ps1](../Scripts/Backup-Hard.ps1) cria uma pasta datada em Backup/Hard. O ZIP reúne parâmetros dos servidores, terreno, arquivos selecionados do cliente, scripts, módulo Hard, portal, documentos e atalhos. Não é uma imagem completa do Windows ou de todos os executáveis e dados do cliente. Guarde o pacote exato da Season à parte. A pasta contém informações privadas.

1. Para gerar uma cópia manual, execute na raiz `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Scripts\Backup-Hard.ps1`.
2. O script reabre o ZIP, verifica cada entrada contra SHA-256 e grava sha256.json. O SQL usa COPY_ONLY com CHECKSUM em arquivos próprios, seguido de RESTORE VERIFYONLY WITH CHECKSUM em MuOnline e BattleCore. O destino físico vem da instância e consta em confirmado.json. A opção -SemSQL grava um marcador distinto, insuficiente para confirmar o backup diário.
3. O atalho **Monitorar MU.cmd** aciona a verificação diária enquanto aberto. A retenção padrão sinaliza conjuntos com mais de 14 dias para revisão. Não apaga arquivos. Confira [Infraestrutura](INFRAESTRUTURA.md) e espaço livre antes de manter a rotina.

## Retorno de configuração

Identifique a última cópia confirmada, verifique os hashes do ZIP e extraia em uma pasta vazia fora da árvore ativa. Compare só os caminhos afetados e preserve a revisão atual separadamente. Pare o processo afetado pela janela depois de verificar os jogadores. Não force o fechamento. Restaure apenas os arquivos aprovados, parta pelos scripts existentes e confronte logs, portas e configurações. Para mapas, consulte o [histórico das versões](SPOTS.md). O validador do novo plano recusará coordenadas de outra revisão.

## Limite do ensaio

O conjunto de 14/12 em Backup/Hard/20261214-193351-924 contém 1.201 arquivos e dois backups SQL verificados. A conferência de mídia não restaura os bancos nem prova o ciclo cadastro, login, salvamento e reconexão. A decisão do operador foi manter somente a verificação. Não criar bancos ou sobrescrever instâncias para teste. Se a autorização mudar, planejar uma restauração em ambiente separado, validar nomes e destinos exclusivos, consistência e login de teste antes de qualquer promoção. Não há cópia externa automática.

## Conferência de 17/12

O conjunto confirmado em `Backup/Hard/20261217-100545-287` reúne os manifestos de 1.326 arquivos, MuOnline e BattleCore verificados. Os arquivos SQL permanecem na pasta de backup da instância. O ensaio anterior em `20261217-100516-725` ficou incompleto porque o ConnectServer mantinha aberto um log diário. Mantido para diagnóstico, sem marcador de conclusão. O script ignora esses logs, os arquivos transitórios de autorização e dados privados de homologação. Não exclui listas de configuração estáticas de bloqueio. Evidências de execuções e pastas de logs devem ser preservadas separadamente quando necessárias. Cópias posteriores com somente-arquivos.json complementam os dados de configuração e não incluem novas cópias SQL.

## Cobertura da revisão de 17/12 à noite

A rotina inclui os arquivos mensais de saldos agregados de `Monitoramento/Economia`, sem os alertas operacionais. Em `Hard/Eventos/Laboratorio`, mantém somente resultados JSON e CSV. Exclui dessa pasta executáveis temporários, estados protegidos, cópias anteriores e travas. O arquivo de implantação das grades e os scripts de conferência também ficam no ZIP.
