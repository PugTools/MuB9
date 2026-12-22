#requires -Version 5.1
# Reconstrói cópias públicas do portal. Nenhum dado é escrito no emulador.
[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$work=Join-Path $root 'Monitoramento'
$server='Server season 20.2-3'
$groups=[ordered]@{
    Nucleo=@{script='Gerar-Catalogos.ps1';out=@('classes.json','comandos.json','missoes.json')}
    Economia=@{script='Atualizar.ps1';out=@('atlas.json','taxas.json','chaos.json')}
    Eventos=@{script='Exportar-Agenda.ps1';out=@('agenda.json','fontes.json')}
}
$utf=[Text.UTF8Encoding]::new($false,$true)
$sha=[Security.Cryptography.SHA256]::Create()
$sp=[TimeZoneInfo]::FindSystemTimeZoneById('E. South America Standard Time')
Add-Type -AssemblyName System.Web.Extensions
$json=[Web.Script.Serialization.JavaScriptSerializer]::new()
$json.MaxJsonLength=64MB

function Get-SyncSources([string]$base,[string]$group){
    "Hard\$group\$($groups[$group].script)"
    if($group -eq 'Eventos'){
        'Hard\Eventos\AgendaNativa.cs'
        foreach($module in 'GameServer','GameServerCS'){
            foreach($k in 'Path','Event'){ "$server\$module\DATA\GameServerInfo - $k.dat" }
        }
        foreach($event in 'BloodCastle.dat','DevilSquare.dat','ChaosCastle.dat','IllusionTemple.dat','MossMerchant.dat','CastleDeepEvent.dat','Crywolf.dat',
            'InvasionManager.xml','BonusManager.dat','BossBattleEvent.xml','ArcaBattle.xml','TormentedSquareBattle\DevilSquareBattle.xml'){
            "$server\Data\Event\$event"
        }
        return
    }
    "$server\Data\Item\Item.xml"
    foreach($module in 'GameServer','GameServerCS'){
        foreach($k in 'Common','Command','Custom'){ "$server\$module\DATA\GameServerInfo - $k.dat" }
    }
    if($group -eq 'Nucleo'){
        'Hard\regras.json'
        "$server\DB\MuOnline Create Script.sql"
        foreach($r in 'MuQuest\MUQuest.xml','Quest\Quest.xml','Skill\AbilityEnhancementCore\AbilityLevelUP.xml','Skill\MasterSkillTree.xml','Skill\EnhanceSkillTree\EnhanceSkillTree.xml',
            'Skill\Skill.xml','Character\DefaultClassInfo.txt','Lang\English.xml'){"$server\Data\$r"}
        return
    }
    'Hard\Economia\Catalogo.cs'
    foreach($module in 'GameServer','GameServerCS'){ "$server\$module\DATA\GameServerInfo - ChaosMix.dat" }
    foreach($r in 'Move\MapAttribute.xml','Move\Gate.xml','MapManager.txt','Move\Move.txt','Terrain\Terrain7.att','Monster\Monster.xml',
        'Item\SocketSystemCombination - Settings\SocketSystemCombinationMix.xml','Item\SocketSystemCombination - Settings\SocketSystemCombinationMixUpgrade.xml',
        'Item\Guardian - Settings\GuardianMix.txt','Item\ElementalItemRefinemen - Settings\ElementalItemRefinemenMixRate.xml',
        'Item\ElementalItemRefinemen - Settings\ElementalUpgrade.xml','Item\Pentagram - Settings\PentagramJewelMixRate.txt',
        'Item\ArchangelUpgrade - Setting\ArchangelUpgradeMix.xml','Item\GoblinCombination - Settings\GoblinCombination.xml',
        'Item\Mastery - Settings\MasteryItemMix.xml'){"$server\Data\$r"}
    foreach($r in 'Monster\MonsterSetBase','Item\MonsterDropManager'){
        $rel="$server\Data\$r"
        $files=[IO.Directory]::GetFiles("$base\$rel",'*.xml')
        if(!$files.Length){throw "Pasta sem tabelas em $rel."}
        [array]::Sort($files,[StringComparer]::OrdinalIgnoreCase)
        foreach($f in $files){"$rel\$([IO.Path]::GetFileName($f))"}
    }
}
function Get-SyncHash([string]$path){
    if(![IO.File]::Exists($path)){throw "Arquivo ausente em $([IO.Path]::GetFileName($path))."}
    if([IO.File]::GetAttributes($path) -band [IO.FileAttributes]::ReparsePoint){throw 'Arquivo de sincronização é um link.'}
    $s=[IO.File]::OpenRead($path)
    try{return [BitConverter]::ToString($sha.ComputeHash($s)).Replace('-','')}finally{$s.Dispose()}
}
function Get-SyncDigest([string]$base,[string[]]$paths,[string]$group=''){
    $all=[Text.StringBuilder]::new()
    if($group -eq 'Eventos'){
        # A janela móvel de Exportar-Agenda depende do mês e da virada do primeiro dia.
        $date=[TimeZoneInfo]::ConvertTimeFromUtc([datetime]::UtcNow,$sp)
        [void]$all.AppendLine($date.ToString('yyyyMM')+($date.Day -eq 1).ToString())
    }
    foreach($r in $paths){
        $h=if(!$group -and ![IO.File]::Exists("$base\$r")){'ausente'}else{Get-SyncHash "$base\$r"}
        [void]$all.AppendLine("$r $h")
    }
    return [BitConverter]::ToString($sha.ComputeHash($utf.GetBytes($all.ToString()))).Replace('-','')
}
function Copy-SyncInputs([string]$dest,[string[]]$paths){
    foreach($r in $paths){
        $f="$dest\$r"
        if(![IO.File]::Exists($f)){
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($f))
            [IO.File]::Copy("$root\$r",$f,$false)
        }
    }
}
function Test-SyncOutput([string]$file){
    $s=[IO.File]::ReadAllText($file,$utf)
    $v=$json.DeserializeObject($s)
    $ok=switch([IO.Path]::GetFileName($file)){
        'classes.json'  { $v.Length -eq 15 -and $v[0].ContainsKey('classeBD') }
        'comandos.json' { $v.Length -gt 0 -and $v[0].ContainsKey('comando') }
        'missoes.json'  { $v.Length -gt 0 -and $v[0].ContainsKey('capitulo') }
        'taxas.json'    { $v['game'].Length -eq 4 -and $v['cs'].Length -eq 4 }
        'atlas.json'    { $v['mapas'].Length -gt 0 -and $v['monstros'].Length -gt 0 }
        'chaos.json'    { $v.Length -gt 0 -and $v[0].ContainsKey('id') }
        'agenda.json'   { $v['fuso'] -eq 'America/Sao_Paulo' -and $v['de'] -lt $v['ate'] -and $v.ContainsKey('eventos') -and $v.ContainsKey('ocorrencias') }
        'fontes.json'   { $v.Count -ge 4 -and $v.ContainsKey('GameServer/DATA/GameServerInfo - Event.dat') }
    }
    if(!$ok){throw "Estrutura inválida de $([IO.Path]::GetFileName($file))."}
}
function Compare-SyncContent([string]$a,[string]$b){
    # Atualizações que só trocam o instante de exportação não substituem o JSON.
    $p='"atualizado(?:Em)?":"[^"]*"'
    $old=[regex]::Replace([IO.File]::ReadAllText($a,$utf).TrimEnd(),$p,'')
    $new=[regex]::Replace([IO.File]::ReadAllText($b,$utf).TrimEnd(),$p,'')
    return [string]::Equals($old,$new,[StringComparison]::Ordinal)
}

[void][IO.Directory]::CreateDirectory($work)
if([IO.File]::GetAttributes($work) -band [IO.FileAttributes]::ReparsePoint){throw 'Monitoramento deve ser local.'}
$manifest='catalogos-v1.json'
$id=[guid]::NewGuid().ToString('N')
$stage="$work\geracao-$id"
$backup="$root\Backup\Hard\Catalogos\$(Get-Date -Format yyyyMMdd-HHmmssfff)-$($id.Substring(0,8))"
try{
    $lock=[IO.File]::Open("$work\catalogos.lock",[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
}catch{$sha.Dispose();throw 'Não foi possível obter a trava de sincronização. Confira se há outra janela ativa.'}
try{
    $state=@{}
    if([IO.File]::Exists("$work\$manifest")){
        $state=$json.DeserializeObject([IO.File]::ReadAllText("$work\$manifest",$utf))
    }
    $changed=@()
    $replace=@()
    foreach($g in $groups.Keys){
        $plan=$groups[$g]
        $plan.src=@(Get-SyncSources $root $g)
        $plan.dst=@(foreach($file in $plan.out){"Hard\$g\$file"})
        $plan.from=Get-SyncDigest $root $plan.src $g
        $plan.before=Get-SyncDigest $root $plan.dst
        if($state.ContainsKey($g) -and $state[$g]['fonte'] -eq $plan.from -and $state[$g]['saida'] -eq $plan.before){continue}
        $changed+=$g
    }
    if(!$changed.Count){return 'Sem alterações'}
    [void][IO.Directory]::CreateDirectory($stage)
    # Cópia verificada dos resultados anteriores antes de executar qualquer gerador.
    foreach($g in $changed){
        $plan=$groups[$g]
        Copy-SyncInputs $backup @($plan.dst | Where-Object {[IO.File]::Exists("$root\$_")})
        if((Get-SyncDigest $backup $plan.dst) -ne $plan.before){throw "Backup divergente em $g."}
        Copy-SyncInputs $stage $plan.src
        if((Get-SyncDigest $stage $plan.src $g) -ne $plan.from){throw "Fontes instáveis em $g."}
    }
    if([IO.File]::Exists("$work\$manifest")){
        [IO.File]::Copy("$work\$manifest","$backup\$manifest",$false)
    }
    $ps="$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    foreach($g in $changed){
        $plan=$groups[$g]
        # Um processo por gerador para não reutilizar tipos de versões anteriores do C#.
        $null=& $ps -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "$stage\Hard\$g\$($plan.script)" 2>&1
        if($LASTEXITCODE -ne 0){throw "Falha ao gerar $g."}
        foreach($r in $plan.dst){
            Test-SyncOutput "$stage\$r"
            if(![IO.File]::Exists("$backup\$r") -or !(Compare-SyncContent "$backup\$r" "$stage\$r")){
                $replace+=$r
            }
        }
    }
    foreach($g in $changed){
        $plan=$groups[$g]
        if((Get-SyncDigest $root @(Get-SyncSources $root $g) $g) -ne $plan.from -or (Get-SyncDigest $root $plan.dst) -ne $plan.before){
            throw "Arquivos de $g mudaram durante a geração. Tente novamente."
        }
    }
    $done=@()
    try{
        foreach($r in $replace){
            if([IO.File]::Exists("$backup\$r")){
                [IO.File]::Replace("$stage\$r","$root\$r","$stage\$r.anterior")
            }else{
                [IO.File]::Move("$stage\$r","$root\$r")
            }
            $done+=$r
        }
        foreach($g in $changed){
            $plan=$groups[$g]
            $state[$g]=@{fonte=$plan.from;saida=(Get-SyncDigest $root $plan.dst)}
        }
        [IO.File]::WriteAllText("$stage\$manifest",$json.Serialize($state),$utf)
        if([IO.File]::Exists("$work\$manifest")){
            [IO.File]::Replace("$stage\$manifest","$work\$manifest","$stage\$manifest.anterior")
        }else{[IO.File]::Move("$stage\$manifest","$work\$manifest")}
    }catch{
        $fail=$_
        [array]::Reverse($done)
        foreach($r in $done){
            if([IO.File]::Exists("$stage\$r.anterior")){
                [IO.File]::Replace("$stage\$r.anterior","$root\$r","$stage\$r.falha")
            }else{[IO.File]::Move("$root\$r","$stage\$r.falha")}
        }
        throw $fail
    }
    "Grupos conferidos $($changed -join ', '). Publicados $($replace.Count) arquivos."
}finally{
    try {
        # Somente a área temporária desta execução, criada dentro de Monitoramento.
        if([IO.Directory]::Exists($stage)){
            $tmp=Get-Item -Force -LiteralPath $stage
            if($tmp.Parent.FullName -ne $work -or $tmp.Name -ne "geracao-$id" -or ($tmp.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Diretório temporário inesperado.'}
            Remove-Item -LiteralPath $tmp.FullName -Recurse -Force
        }
    }finally{$lock.Dispose();$sha.Dispose()}
}
