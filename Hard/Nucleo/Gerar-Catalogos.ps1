#requires -Version 5.1
# Gera somente dados de consulta para o portal. Não executa SQL nem escreve no servidor.
[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$root=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$server=Join-Path $root 'Server season 20.2-3'
$data=Join-Path $server 'Data'
$gs=Join-Path $server 'GameServer\DATA'
$gsCS=Join-Path $server 'GameServerCS\DATA'
function Read-MuXml([string]$File) {
    $x=[xml]::new()
    $x.XmlResolver=$null
    $x.Load((Join-Path $data $File))
    return $x
}
function Read-MuSettings([string]$Folder,[string]$Kind){
    $result=@{}
    foreach($line in [IO.File]::ReadAllLines((Join-Path $Folder "GameServerInfo - $Kind.dat"))){
        if($line -match '^\s*([A-Za-z0-9_]+)\s*=\s*(-?[0-9]+)\s*(;.*)?$'){ $result[$Matches[1]]=[long]$Matches[2] }
    }
    return $result
}
function Publish-MuCatalog([string]$Name,$Rows) {
    $json=ConvertTo-Json -Depth 8 -InputObject @($Rows) -Compress
    $check=$json | ConvertFrom-Json
    if($check.Count -ne $Rows.Count){throw "Falha ao publicar $Name"}
    $path=Join-Path $PSScriptRoot $Name
    [IO.File]::WriteAllText($path,$json+[Environment]::NewLine,[Text.UTF8Encoding]::new($false))
}
$common=Read-MuSettings $gs 'Common'
$commonCS=Read-MuSettings $gsCS 'Common'
$cmd=Read-MuSettings $gs 'Command'
$cmdCS=Read-MuSettings $gsCS 'Command'
$custom=Read-MuSettings $gs 'Custom'
$customCS=Read-MuSettings $gsCS 'Custom'
$quest=Read-MuXml 'Quest\Quest.xml'
$premios=Read-MuXml 'Quest\QuestReward.xml'
$instancias=Read-MuXml 'Quest\QuestInstanceManager.xml'
foreach($indice in 7..12){
    if($instancias.SelectNodes("//Quest[@Index='$indice']").Count -ne 1){throw "Instância de missão ausente ou repetida $indice"}
}
$ability=Read-MuXml 'Skill\AbilityEnhancementCore\AbilityLevelUP.xml'
$master=Read-MuXml 'Skill\MasterSkillTree.xml'
$enhance=Read-MuXml 'Skill\EnhanceSkillTree\EnhanceSkillTree.xml'
$skills=Read-MuXml 'Skill\Skill.xml'
$items=Read-MuXml 'Item\Item.xml'
$sqlFile=@(Get-ChildItem -LiteralPath "$server\DB" -File -Recurse -Filter 'MuOnline Create Script.sql')
if($sqlFile.Count -ne 1){throw 'Script original do MuOnline não localizado'}
$sqlText=[IO.File]::ReadAllText($sqlFile[0].FullName)
$baseIds=@([regex]::Matches($sqlText,'(?im)^INSERT \[dbo\]\.\[DefaultClassType\].*?VALUES\s*\((\d+),\s*1,') | ForEach-Object { [int]$_.Groups[1].Value })
if($baseIds.Count -ne 15){throw 'Verificar classes iniciais no script SQL'}
$milestones=foreach($id in 0,6,7,10){
    $node=$quest.SelectSingleNode("//QuestData[@Index='$id']")
    [int]$node.RequireMinLevel
}
if(($milestones -join '/') -ne '150/400/800/1200'){throw 'Revisar pré-requisitos das quests de classe'}
# Nomes de referência para exibição. Os identificadores reais das quests vêm de Quest.xml.
$labels=@(
    'Dark Wizard|Soul Master|Grand Master|Soul Wizard|Darkness Wizard',
    'Dark Knight|Blade Knight|Blade Master|Dragon Knight|Ignition Knight',
    'Fairy Elf|Muse Elf|High Elf|Noble Elf|Royal Elf',
    'Magic Gladiator||Duel Master|Magic Knight|Duple Knight',
    'Dark Lord||Lord Emperor|Empire Lord|Force Empire',
    'Summoner|Bloody Summoner|Dimension Master|Dimension Summoner|Endless Summoner',
    'Rage Fighter||Fist Master|Fist Blazer|Bloody Fighter',
    'Grow Lancer||Mirage Lancer|Shining Lancer|Arcane Lancer',
    'Rune Wizard|Rune Spell Master|Rune Grand Master|Rune Wizard|Infinity Rune Wizard',
    'Slayer|Royal Slayer|Master Slayer|Slaughterer|Rogue Slayer',
    'Gun Crusher|Gun Breaker|Master Gun Breaker|High Gun Crusher|Magnus Guncrasher',
    'White Wizard (Kundun)|Light Master|Shine Wizard|Luminous Wizard|Glory Wizard',
    'Mage (Lemuria)|Wo Mage|Arch Mage|Mystic Mage|Battle Mage',
    'Illusion Knight|Mirage Knight|Illusion Master|Mystic Knight|Phantom Pain Knight',
    'Alchemist|Alchemic Magician|Alchemic Master|Alchemic Force|Creator'
)
$guide=@(
    'Energia e magia em área. Mantenha distância e observe o consumo de mana.',
    'Força e agilidade. Compare a defesa do conjunto e o dano em curta distância.',
    'Agilidade para ataque ou energia para suporte. Teste cura e alcance em grupo.',
    'Compare especializações em força e energia antes de dividir os pontos.',
    'Comando é exclusivo desta classe no perfil Hard. Planeje seus pontos entre comando e ataque.',
    'Energia. Combine invocações e enfraquecimento mantendo distância.',
    'Força e vitalidade. Avalie a sobrevivência durante o combate corpo a corpo.',
    'Força e agilidade. Compare alcance e mobilidade ao enfrentar grupos.',
    'Energia. Confira os requisitos dos equipamentos rúnicos antes de investir pontos.',
    'Agilidade e força. Use mobilidade para se aproximar e recuar.',
    'Agilidade e força. Confira o consumo das habilidades de ataque à distância.',
    'Energia. Experimente as magias de luz em grupo e compare o custo de mana.',
    'Energia. Alterne apoio à equipe e dano mágico conforme a situação.',
    'Agilidade e força. Compare os requisitos do conjunto com seu estilo de combate.',
    'Energia e força. Confira as habilidades disponíveis em cada estágio antes de distribuir os pontos.'
)
$classes=foreach($line in [IO.File]::ReadAllLines("$data\Character\DefaultClassInfo.txt")){
    if($line -notmatch '^\s*\d+\s+'){ continue }
    $fields=($line.Trim() -split '\s+')
    $id=[int]$fields[0]
    $tree=$master.SelectSingleNode("//Class[@ID='$id']")
    $tree2=$enhance.SelectSingleNode("//Class[@ID='$id']")
    $code=$tree.GetAttribute('Name')
    $names=$labels[$id] -split '\|'
    $db=$id*16
    if(!$tree2 -or $baseIds -notcontains $db -or !$common.ContainsKey($code+'LevelUpPoint') -or $common[$code+'LevelUpPoint'] -ne $commonCS[$code+'LevelUpPoint']){throw "Classe inconsistente $code"}
    $stages=foreach($i in 1..4) {
        $qid=@(0,6,7,10)[$i-1]
        $prereq=[int]$quest.SelectSingleNode("//QuestData[@Index='$qid']").GetAttribute($code)
        if([bool]$prereq -ne [bool]$names[$i]){ throw "Evolução divergente $code $i" }
        if($prereq -eq 0){continue}
        # A missão inicial e a que concede a mudança de classe podem ser diferentes.
        $inicio=@(0,4,7,10)[$i-1]
        $fim=@(1,6,9,12)[$i-1]
        $tipo=@(2,16,32,64)[$i-1]
        $sequencia=foreach($j in $inicio..$fim){
            $passo=$quest.SelectNodes("//QuestData[@Index='$j' and @$code='$prereq']")
            if($passo.Count -ne 1){throw "Pré-requisito incompatível na classe $code, missão $j"}
            [ordered]@{id=$j;nivel=[int]$passo[0].RequireMinLevel;npc=[int]$passo[0].MonsterClass}
        }
        $grant=$premios.SelectNodes("//Reward[@Type='$tipo' and @RequireIndex='$fim' and @RequireState='1' and @$code='$prereq']")
        if($grant.Count -ne 1 -or $sequencia[-1].nivel -ne $milestones[$i-1]){throw "Revisar evolução $i da classe $code"}
        [ordered]@{nome=$names[$i];nivel=$milestones[$i-1];id=$i+1;quest=$qid;requisito=$prereq;etapas=@($sequencia);conclusao=$fim}
    }
    $eligible=$skills.SelectNodes("//Skill[@$code > 0 and @Name != '']")
    $gear=$items.SelectNodes("//Section[@Index <= 11]/Item[@$code > 0 and @Name != '']")
    if(!$gear.Count -or !$tree.SelectNodes('./Skill').Count -or !$tree2.SelectNodes('./Skill').Count -or $stages[-1].id -ne 5){throw "Dados incompletos de $code"}
    foreach($etapa in @(1)+@($stages.id)){
        if(!$skills.SelectSingleNode("//Skill[@$code='$etapa' and @Name != '']")){throw "Habilidade ausente para $code, etapa $etapa"}
    }
    $examples=@($eligible | Where-Object {[int]$_.GetAttribute($code) -eq 1} | Select-Object -First 10 | ForEach-Object {$_.GetAttribute('Name')})
    $gearExamples=foreach($sec in 0..12){
        $ex=$items.SelectSingleNode("//Section[@Index='$sec']/Item[@$code > 0 and @Name != '']")
        if($ex){$ex.GetAttribute('Name')}
    }
    $qa=@($quest.SelectNodes("//QuestData[@$code > 0]")|ForEach-Object {[int]$_.Index})
    [ordered]@{
        id=$id; codigo=$code; classeBD=$db; nome=$names[0]
        forca=[int]$fields[1]; agilidade=[int]$fields[2]; vitalidade=[int]$fields[3]
        energia=[int]$fields[4]; comando=[int]$fields[5]; pontosNivel=[int]$common[$code+'LevelUpPoint']
        vida=[int]$fields[6]; mana=[int]$fields[7]
        evolucoes=@($stages); quests=$qa; habilidades=$examples; itens=@($gearExamples)
        qtdHabilidades=$eligible.Count; qtdEquipamentos=$gear.Count; arvoreMaster=$tree.SelectNodes('./Skill').Count
        arvoreEnhanced=$tree2.SelectNodes('./Skill').Count; guia=$guide[$id]
        status='Configurada nos arquivos. Evoluções e combate aguardam teste no jogo.'
    }
}
if($classes.Count -ne 15 -or ($classes.id|Sort-Object -Unique).Count -ne 15 -or @($classes.evolucoes).Count -ne 56){throw 'Classes ausentes ou repetidas'}
$raw=[IO.File]::ReadAllText("$data\Lang\English.xml")
$commands=[xml][regex]::Match($raw,'(?s)<Command>.*?</Command>').Value
$namesByCmd=@{}
foreach($msg in $commands.Command.Msg){
    if($namesByCmd.ContainsKey([string]$msg.Text)){throw "Comando duplicado $($msg.Text)"}
    $namesByCmd[[string]$msg.Text]=[int]$msg.ID
}
$hard=Get-Content -LiteralPath "$root\Hard\regras.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$fixed=$hard.servicos.atributoBase
$fee=$hard.servicos.atributoPonto
$definitions=@(
@('Atributos','/addstr','Força','1000'),@('Atributos','/addagi','Agilidade','1000'),@('Atributos','/addvit','Vitalidade','1000'),@('Atributos','/addene','Energia','1000'),@('Atributos','/addcmd','Comando','1000'),
@('Atributos','/f','Força','1000'),@('Atributos','/a','Agilidade','1000'),@('Atributos','/v','Vitalidade','1000'),@('Atributos','/e','Energia','1000'),@('Atributos','/c','Comando','1000'),
@('Progressão','/reset','Reset gratuito desativado. Consulte /resetinfo.',''),
@('Progressão','/readd','Redistribuição de atributos. Valide as condições antes de usar.',''),
@('Combate','/pkclear','Serviço de limpeza do estado PK.',''),
@('Utilidades','/move','Teleporte sujeito às exigências do mapa.','Lorencia'),
@('Informações','/post','Publica uma mensagem global.','Olá, pessoal!'),
@('Economia','/Buy','Publica uma intenção de compra.','Compro joias'),
@('Economia','/Sell','Publica uma intenção de venda.','Vendo joias'),
@('Economia','/offstore','Loja offline, sujeita a requisitos do sistema de loja.',''),
@('Combate','/offattack','Combate offline, sujeito às regras do mapa.',''),
@('Utilidades','/ware','Comando de seleção de baú.',''),
@('Joias','/pack','Agrupamento de joias.',''),@('Joias','/unpack','Desagrupamento de joias.','')
)

$dicasChat=[IO.File]::ReadAllText("$data\Scripts\LuaScript\B9Consultas.lua").Contains('local function sugerirTreino(')
$consultasB9=@{
    '/status'='Mostra nível normal, avançado, total e resets.'
    '/pontos'='Consulta pontos livres para distribuir.'
    '/zen'='Consulta o Zen carregado pelo personagem.'
    '/resetinfo'='Simula o próximo reset Hard, níveis e Zen faltantes e pontos projetados.'
    '/vip'='Mostra o plano da conta, baús e duração do farm offline. Confira o vencimento no painel.'
    '/rates'='Consulta os índices de experiência do nível da conta.'
    '/drop'='Mostra os campos de drop de itens e Zen no servidor.'
    '/chaos'='Lista as seis taxas base de melhoria de itens.'
    '/eventos'='Mostra os horários previstos de Blood Castle, Devil Square, Chaos Castle e Illusion Temple.'
    '/boss'='Consulta a agenda de Red Dragon, Golden, White Wizard e Medusa.'
    '/online'='Conta os personagens acompanhados neste mundo desde a carga do módulo.'
    '/ajuda'='Lista as consultas disponíveis no chat.'
    '/gp'='Mostra os Goblin Points por ciclo da sua categoria e onde consultar o saldo.'
    '/treino'='Indica o custo e as coordenadas de treino da Arena.'
    '/ranking'='Orienta o acesso à classificação por modalidade, classe e período.'
    '/joias'='Conta sete tipos de joias avulsas na mochila. Exclui pacotes e baús.'
    '/banco'='Mostra o Zen e o Ruud do personagem e o Zen do baú carregado e desbloqueado.'
    '/bau'='Consulta o saldo do baú como /banco. Para abrir ou trocar de baú, use o acesso do jogo.'
    '/mercado'='Indica as lojas pessoais e o Marketplace de joias na Central Hard.'
    '/recompensa'='Conta abates na Arena nesta sessão e indica o Gremory Case. A contagem zera ao sair ou trocar de mundo e não concede prêmios.'
    '/autostat'='Simula a divisão dos pontos livres por cinco pesos e o custo total dos comandos. Nenhum ponto é gasto.'
    '/autoreset'='Explica como agendar o reset automático na Central Hard do portal.'
    '/participar'='Orienta sobre o acesso a eventos e consulta a agenda. A inscrição é feita no jogo.'
}
foreach($entrada in $consultasB9.Keys |Sort-Object){
 if($namesByCmd.ContainsKey($entrada)){$definitions+=,@('Informações',$entrada,$consultasB9[$entrada],'')}
}
$catalog=foreach($d in $definitions){
    $category,$name,$desc,$argument=$d
    if(!$namesByCmd.ContainsKey($name)){ throw "Comando ausente em English.xml $name" }
    $source="Lang/English.xml · Command $($namesByCmd[$name])"
    $enabled=$true; $cost='A confirmar'; $requirement='Conta conectada'; $cooldown='A confirmar'
    $restriction='Registro nativo. Uso no jogo pendente de teste.'
    $tier='Free, Ouro e Diamante'; $syntax=$name
    switch($name) {
        { $consultasB9.ContainsKey($_) } {
            $prefix='';$cost='Grátis';$cooldown='1 s entre consultas';$source+=' · LuaScript/B9Consultas.lua'
            $restriction='Somente leitura. Aguardando confirmação no chat do cliente.'
            if($name -eq '/eventos'){$syntax='/eventos [bc|ds|cc|it]';$argument='bc'}
            if($name -eq '/boss'){$syntax='/boss [red|golden|wizard|medusa]';$argument='medusa'}
            if($name -eq '/autostat'){$syntax='/autostat <F> <A> <V> <E> <C>';$argument='2 3 1 4 0';$cost="Prévia grátis. $fixed Zen por atributo usado + $fee Zen por ponto";$desc='Distribui todos os pontos livres conforme os cinco pesos após confirmação.';$restriction='Use /autostat confirmar em até 30 s após a prévia. Pesos de 0 a 65.000. Só Dark Lord usa o último peso.'}
            if($name -eq '/autoreset'){$restriction='O chat apenas orienta. Confirme o custo em Central Hard > Reset. Exige validação e dois minutos desconectado, sem loja ou ataque offline.'}
            if($name -eq '/joias' -and [IO.File]::ReadAllText("$data\Scripts\LuaScript\B9Consultas.lua").Contains('local function publicarJoias(')){
                $syntax='/joias [painel|espaco]';$argument='painel'
                $desc+=' Com espaco, mostra as casas livres. Com painel, mostra a última leitura por dez minutos na área privada Joias.'
                $restriction='Não movimenta itens. A última contagem fica em arquivo local até a próxima consulta com painel.'
            }
            if($name -eq '/participar'){
                $syntax='/participar [bc|ds|cc|it|agora|desafio|resposta VALOR]';$argument='desafio'
                $desc='Consulte a agenda ou jogue os desafios do mundo normal. Use /participar resposta seguido da palavra ou do número.'
                $restriction='Desafios gratuitos. Uma tentativa por conta na rodada. O primeiro acerto recebe uma medalha no portal.'
            }
            if($name -eq '/resetinfo'){$restriction='Simulação de custo do perfil Hard. Não executa o reset.'}
            if($dicasChat){
                if($name -eq '/pontos'){$syntax='/pontos [quantidade]';$argument='1000';$desc='Consulta os pontos livres ou estima o custo de distribuir em um atributo sem gastar Zen.'}
                if($name -eq '/treino'){$syntax='/treino [auto|destino|iniciar|medir|cancelar] [grupo]';$argument='auto';$desc='Sugere um grupo pelo nível do monstro e preço da viagem. Use /treino Arena 2 para outro grupo. Use /treino iniciar e /treino medir para acompanhar saldo líquido por hora, XP no mesmo nível e habilidades observadas na Arena.'}
                if($name -eq '/eventos'){$desc+=' Use /eventos off para pausar os lembretes B9 nesta sessão e /eventos on para recebê-los.';$syntax='/eventos [bc|ds|cc|it|on|off]'}
                if($name -eq '/ajuda'){$syntax='/ajuda [tema]';$argument='temas';$desc='Abre as dicas de pontos, banco, mercado, joias, recompensa, participar, reset e treino.'}
                if($name -in '/eventos','/boss'){$syntax=$syntax.Replace(']','|agora]');$desc+=' Use agora para consultar a próxima ocorrência prevista de cada tipo.'}
            }
        }
        {$_ -in '/post','/Buy','/Sell'} {
            $prefix=@{'/post'='CommandPost';'/Buy'='CommandPostBuy';'/Sell'='CommandPostSell'}[$name]
            $syntax="$name <texto>"
            $cooldown="$($cmd[$prefix+'Delay_AL0']) s"
            $requirement="Nível $($cmd[$prefix+'Level_AL0']) e pelo menos $($cmd[$prefix+'Reset_AL0']) resets"
        }
        {$_ -in '/addstr','/addagi','/addvit','/addene','/addcmd','/f','/a','/v','/e','/c'} {
            $prefix=''
            $syntax="$name <pontos>"
            $desc="Distribui pontos em $desc."
            $requirement='Personagem ativo, pontos livres e limite de 65.000 por atributo'
            if($name -in '/addcmd','/c'){$requirement+=' · Dark Lord'}
            $restriction='Somente um inteiro positivo por comando. Aguarde o fim da troca de mapa.'
            $cost="$fixed Zen + $fee Zen por ponto"
            $cooldown='1 s entre distribuições'
            $source+=' · LuaScript/B9Consultas.lua'
        }
        '/reset' {
            $prefix='CommandReset'
            $requirement=if($cmd.CommandResetSwitch -eq 1 -and $cmdCS.CommandResetSwitch -eq 1){"Nível configurado $($cmd.CommandResetLevel_AL0)"}else{'Reset nativo desligado'}
            $restriction="A meta Hard de nível total $($hard.reset.nivel) vale para o agendamento na Central Hard. Use /resetinfo no jogo."
        }
        '/pkclear' {
            $prefix='';$source+=' · LuaScript/B9Consultas.lua';$syntax='/pkclear [confirmar]'
            $desc='Calcula a taxa do PK acima do nível comum 3. A confirmação limpa nível, contagem e tempo de PK.'
            $cost="Prévia grátis. $($hard.servicos.pkNivel) Zen por nível acima de 3";$cooldown='1 s'
            $restriction='Use /pkclear confirmar em até 30 s após a prévia. Feche lojas e trocas antes.'
        }
        '/ware' {$prefix='CommandWare';$requirement="$($cmd.CommandWareNumber_AL0) baú configurado no nível básico";$restriction='Validação do índice do baú pendente.'}
        '/readd' {$prefix='';$enabled=$cmd.CommandReaddEnable_AL0 -eq 1 -and $cmdCS.CommandReaddEnable_AL0 -eq 1;$source+=' · Command.dat'}
        '/move' {$prefix='';$syntax='/move <destino>';$cost='Conforme destino';$source+=' · Move/Move.txt';$tier='Regras por destino'}
        {$_ -in '/offattack','/offstore'} {
            $prefix=if($name -eq '/offattack'){'CustomAttackOffline'}else{'CustomStoreOffline'}
            $enabled=$custom[$prefix+'Switch'] -eq 1 -and $customCS[$prefix+'Switch'] -eq 1
            foreach($al in 0..3){$enabled=$enabled -and $custom[$prefix+'Enable_AL'+$al] -eq 1 -and $customCS[$prefix+'Enable_AL'+$al] -eq 1}
            $requirement="Nível mínimo $($custom[$prefix+'RequireLevel_AL0']), resets $($custom[$prefix+'RequireReset_AL0'])"
            if($name -eq '/offattack'){$cost="$($custom.CustomAttackOfflineRequireMoney_AL0) Zen (Free)";$requirement+=" · até $($custom.CustomAttackOfflineMaxUsingTime_AL0) minutos por sessão Free"}
            $source+=' · Custom.dat';$prefix=''
        }
        default {$prefix='';$enabled=$false;$tier='A confirmar';$restriction='Nome registrado. Sintaxe e ativação não comprovadas.'}
    }
    if($prefix){
        $enabled=$cmd[$prefix+'Switch'] -eq 1 -and $cmdCS[$prefix+'Switch'] -eq 1
        foreach($al in 0..3){$enabled=$enabled -and $cmd[$prefix+'Enable_AL'+$al] -eq 1 -and $cmdCS[$prefix+'Enable_AL'+$al] -eq 1}
        if($cmd.ContainsKey($prefix+'Money_AL0')){$cost="$($cmd[$prefix+'Money_AL0']) Zen"}
        $source+=' · Command.dat'
    }
    [ordered]@{comando=$name;categoria=$category;sintaxe=$syntax;descricao=$desc;exemplo=("$name $argument").Trim();custo=$cost;requisitos=$requirement;restricoes=$restriction;vip=$tier;cooldown=$cooldown;status=$(if($name -eq '/autoreset'){'Orientação no chat e agendamento no portal'}elseif($enabled){'Configurado · teste em jogo pendente'}else{'Ativação não comprovada'});fonte=$source;ativo=[bool]$enabled}
}
$questXml=Read-MuXml 'MuQuest\MUQuest.xml'
$missoes=foreach($q in $questXml.SelectNodes('/MuQuest/QuestInfo')){
    $start=$q.SelectSingleNode('./MissionInfo')
    $goal=$q.SelectSingleNode('./ProgressInfo')
    if(!$start -or !$goal){throw 'Missão nativa sem objetivo'}
    $familias=@(foreach($classe in $classes){if($start.GetAttribute([string]$classe.codigo) -eq '1'){$classe.codigo}})
    [ordered]@{
        id=[int]$q.Index;nome=[string]$q.Name;dia=[int]$q.Day;capitulo=[int]$start.Chapter
        minimo=[int]$start.LevelMin;maximo=[int]$start.LevelMax;anterior=[int]$start.PrecedenceQuest
        classes=$familias;entrada=[long]$start.Zen;mapa=[int]$goal.MapNumber;x=[int]$goal.CoordinateX;y=[int]$goal.CoordinateY
        xp=[long]$goal.RewardExp;zen=[long]$goal.RewardZen;gens=[long]$goal.RewardGensPoint
    }
}
if(!$missoes -or @($missoes.id|Sort-Object -Unique).Count -ne $missoes.Count){throw 'Rever os índices de missão'}
Publish-MuCatalog 'missoes.json' $missoes
Publish-MuCatalog 'classes.json' $classes
Publish-MuCatalog 'comandos.json' $catalog
"Classes $($classes.Count), comandos de consulta $($catalog.Count), registros de linguagem $($namesByCmd.Count)."
