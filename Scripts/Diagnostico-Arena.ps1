#requires -Version 5.1
<#
.SYNOPSIS
    Estima a densidade da Arena e mede CPU, memória e fila do jogo local.
.EXAMPLE
    .\Scripts\Diagnostico-Arena.ps1 -Segundos 15 -MagiaId 9 -X 67 -Y 76
.EXAMPLE
    .\Scripts\Diagnostico-Arena.ps1 -Segundos 0 -Json
.NOTES
    Leitura local sem SQL, tráfego de teste ou arquivos de saída. Os índices de
    concentração são estimativas baseadas no XML em disco. Não medem os modelos
    que o cliente desenha, FPS, tempo de rede ou sucesso de lançamento de magia.
#>
[CmdletBinding()]
param(
    [ValidateRange(0,180)][int]$Segundos=10,
    [ValidateRange(0,65535)][int]$MagiaId,
    [ValidateRange(0,255)][int]$X,
    [ValidateRange(0,255)][int]$Y,
    [switch]$Json
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$temPonto=$PSBoundParameters.ContainsKey('X')
if($temPonto -ne $PSBoundParameters.ContainsKey('Y')){throw 'Informe as duas coordenadas, -X e -Y.'}
$raiz=Split-Path -Parent $PSScriptRoot
$servidor=Join-Path $raiz 'Server season 20.2-3'
$dados=Join-Path $servidor 'Data'
$cliente=Join-Path $raiz 'Client S20.2-3\[MUDevs Emulator] Base Client S20.2-3\main.exe'
$gs=Join-Path $servidor 'GameServer\GameServer.exe'
$arena=Join-Path $dados 'Monster\MonsterSetBase\006 - Arena.xml'

function Read-DadosArena([string]$Caminho){
    $cfg=[Xml.XmlReaderSettings]::new()
    $cfg.XmlResolver=$null
    $cfg.DtdProcessing=[Xml.DtdProcessing]::Prohibit
    $cfg.MaxCharactersInDocument=8388608
    $arquivo=[IO.File]::OpenRead($Caminho)
    try {
        $leitor=[Xml.XmlReader]::Create($arquivo,$cfg)
        try {
            $doc=[xml]::new()
            $doc.XmlResolver=$null
            $doc.Load($leitor)
            return $doc
        } finally { $leitor.Dispose() }
    } finally { $arquivo.Dispose() }
}

$linhas=@([IO.File]::ReadAllLines("$dados\MapManager.txt"))
$linha=@($linhas -match '^\s*0*6\s')
if($linha.Count -ne 1 -or !($linhas -match '^//Index\s+NonPK\s+ViewRange\s')){throw 'Verifique o ViewRange do mapa 6 em MapManager.txt.'}
$visao=[int](($linha[0].Trim() -split '\s+')[2])
if($visao -lt 1 -or $visao -gt 255){throw 'Valor de ViewRange inesperado.'}
$mapas=Read-DadosArena "$dados\Move\MapAttribute.xml"
$nome=$mapas.SelectSingleNode('/MapAttribute/Map[@MapNumber="6"]').GetAttribute('FileName')
if($nome -notmatch '^Terrain\d+\.att$'){throw 'Terreno da Arena não reconhecido.'}
$terreno=[IO.File]::ReadAllBytes("$dados\Terrain\$nome")
if($terreno.Length -ne 65539){throw 'Formato de terreno não reconhecido.'}
$magia=$null
if($PSBoundParameters.ContainsKey('MagiaId')){
    $habilidades=Read-DadosArena "$dados\Skill\Skill.xml"
    $n=$habilidades.SelectNodes("//Skill[@Index='$MagiaId']")
    if($n.Count -ne 1){throw 'O ID precisa identificar uma única habilidade em Data\Skill\Skill.xml.'}
    $magia=[ordered]@{
        id=$MagiaId;nome=$n[0].GetAttribute('Name');mana=[int]$n[0].GetAttribute('Mana');bp=[int]$n[0].GetAttribute('BP')
        alcance=[int]$n[0].GetAttribute('Range');raio=[int]$n[0].GetAttribute('Radio');intervaloXmlMs=[int]$n[0].GetAttribute('Delay')
    }
}

# Cada grupo distribui seu peso igualmente pelas células livres do retângulo.
# A janela quadrada tem os limites incluídos. O servidor pode sortear posições
# de outro modo e os monstros podem se deslocar durante o combate.
$xml=Read-DadosArena $arena
$grupos=$xml.SelectNodes('/MonsterSetBase/SPOT/Config')
if(!$grupos.Count -or $xml.SelectNodes('/MonsterSetBase/MONSTER/Config').Count){throw 'A Arena mudou de formato. Confirme os grupos no XML.'}
$tipos=[Collections.Generic.HashSet[int]]::new()
$carga=[double[]]::new(65536)
$total=0
foreach($r in $grupos){
    $x0=[int]$r.BeginPosX; $x1=[int]$r.EndPosX
    $y0=[int]$r.BeginPosY; $y1=[int]$r.EndPosY
    $q=[int]$r.Quantity
    if($x0 -lt 0 -or $x1 -gt 255 -or $x1 -lt $x0 -or $y0 -lt 0 -or $y1 -gt 255 -or $y1 -lt $y0 -or $q -lt 1){throw 'Grupo inválido no XML da Arena.'}
    $celulas=[Collections.Generic.List[int]]::new()
    for($j=$y0;$j -le $y1;$j++){
        for($i=$x0;$i -le $x1;$i++){
            $p=$i+256*$j
            if($terreno[3+$p] -eq 0){$celulas.Add($p)}
        }
    }
    if(!$celulas.Count){throw "Grupo sem posição livre em $x0,$y0."}
    $peso=$q/[double]$celulas.Count
    foreach($p in $celulas){$carga[$p]+=$peso}
    [void]$tipos.Add([int]$r.Class)
    $total+=$q
}
# Tabela de somas acumuladas. Cada consulta de densidade usa quatro leituras.
$prefixo=[double[]]::new(257*257)
for($j=0;$j -lt 256;$j++){
    $acum=0.0
    for($i=0;$i -lt 256;$i++){
        $acum+=$carga[$i+256*$j]
        $k=$i+1+257*$j
        $prefixo[$k+257]=$prefixo[$k]+$acum
    }
}
if([math]::Abs($prefixo[-1]-$total) -gt 0.00001){throw 'Divergência de quantidade na estimativa.'}
$raios=@($visao)
if($magia -and $magia.raio -gt 0 -and $magia.raio -lt $visao){$raios+=$magia.raio}
$estimativas=foreach($raio in $raios){
    $maior=-1.0
    $local=$null
    for($j=0;$j -lt 256;$j++){
        $topo=[math]::Max(0,$j-$raio)*257
        $base=[math]::Min(256,$j+$raio+1)*257
        for($i=0;$i -lt 256;$i++){
            if($terreno[$i+256*$j+3] -ne 0){continue}
            $esq=[math]::Max(0,$i-$raio)
            $dir=[math]::Min(256,$i+$raio+1)
            $v=$prefixo[$base+$dir]-$prefixo[$topo+$dir]-$prefixo[$base+$esq]+$prefixo[$topo+$esq]
            if($v -gt $maior){$maior=$v;$cx=$i;$cy=$j}
            if($temPonto -and $i -eq $X -and $j -eq $Y){$local=[math]::Round($v,1)}
        }
    }
    if($maior -lt 0){throw 'Nenhuma célula de combate encontrada.'}
    [pscustomobject]@{raio=$raio;lado=2*$raio+1;picoEstimado=[math]::Round($maior,1);centroX=$cx;centroY=$cy;estimadoNoPonto=$local}
}

# Os títulos do cliente podem conter nomes pessoais. Considere apenas o
# consumo do processo. No mundo normal aproveitamos só os contadores numéricos.
function New-AmostragemArena([string]$Papel,[string]$Arquivo){
    $app=[IO.Path]::GetFileNameWithoutExtension($Arquivo)
    $estado='ausente'
    $processo=$null
    foreach($candidato in @(Get-Process -Name $app -ErrorAction SilentlyContinue)){
        try {
            if(!$candidato.Path){$estado='caminho indisponível';continue}
            if($candidato.Path -ne $Arquivo){continue}
            $processo=$candidato
            $estado='ativo'
            break
        }catch{$estado='leitura indisponível'}
    }
    [pscustomobject]@{
        papel=$Papel;estado=$estado;processo=$processo;cpuAnterior=$null;instanteAnterior=$null
        cpu=[Collections.Generic.List[double]]::new();memoriaPicoMiB=$null
        filaMaxima=$null;monstros=$null;capacidade=$null
    }
}
$amostras=@((New-AmostragemArena 'GameServer' $gs),(New-AmostragemArena 'Cliente' $cliente))
$relogio=[Diagnostics.Stopwatch]::StartNew()
for($passo=0;$passo -le $Segundos;$passo++){
    if($passo -gt 0){Start-Sleep -Milliseconds 1000}
    foreach($am in $amostras){
        if($am.estado -ne 'ativo'){continue}
        try{
            $app=$am.processo
            $app.Refresh()
            if($app.HasExited){$am.estado='encerrado durante a medição';continue}
            $cpu=$app.TotalProcessorTime.TotalMilliseconds
            $instante=$relogio.Elapsed.TotalMilliseconds
            if($null -ne $am.cpuAnterior -and $instante -gt $am.instanteAnterior){
                $am.cpu.Add(100*($cpu-$am.cpuAnterior)/($instante-$am.instanteAnterior))
            }
            $am.cpuAnterior=$cpu
            $am.instanteAnterior=$instante
            $m=[math]::Round($app.WorkingSet64/1MB,1)
            if($null -eq $am.memoriaPicoMiB -or $m -gt $am.memoriaPicoMiB){$am.memoriaPicoMiB=$m}
            if($am.papel -eq 'GameServer'){
                $titulo=$app.MainWindowTitle
                if($titulo -match 'QSize\s*:\s*(\d+)' -and ($null -eq $am.filaMaxima -or [int]$Matches[1] -gt $am.filaMaxima)){$am.filaMaxima=[int]$Matches[1]}
                if($titulo -match 'MonsterCount\s*:\s*(\d+)\s*/\s*(\d+)'){
                    $am.monstros=[int]$Matches[1]
                    $am.capacidade=[int]$Matches[2]
                }
            }
        }catch{$am.estado='leitura interrompida'}
    }
    if(!($amostras.estado -contains 'ativo')){break}
}
$relogio.Stop()
$resumos=foreach($am in $amostras){
    $media=$null;$pico=$null
    if($am.cpu.Count){
        $medidas=$am.cpu|Measure-Object -Average -Maximum
        $media=[math]::Round($medidas.Average,1)
        $pico=[math]::Round($medidas.Maximum,1)
    }
    [pscustomobject]@{
        papel=$am.papel;estado=$am.estado;intervalos=$am.cpu.Count
        cpuMediaPctUmProcessador=$media;cpuMaxPctUmProcessador=$pico;memoriaPicoMiB=$am.memoriaPicoMiB
        filaMaxima=$am.filaMaxima;monstrosMundo=$am.monstros;capacidadeMundo=$am.capacidade
    }
}
$ponto=if($temPonto){[pscustomobject]@{x=$X;y=$Y;terrenoLivre=($terreno[$X+256*$Y+3] -eq 0)}}
$resultado=[pscustomobject]@{
    arena=[pscustomobject]@{grupos=$grupos.Count;monstros=$total;classes=$tipos.Count;viewRange=$visao}
    ponto=$ponto;magia=$magia;janelas=@($estimativas);segundosMedidos=[math]::Round($relogio.Elapsed.TotalSeconds,2)
    processos=@($resumos)
}
if($Json){$resultado|ConvertTo-Json -Depth 5;return}
"Arena configurada com $total monstros, $($tipos.Count) classes e $($grupos.Count) grupos. ViewRange $visao."
if($magia){"Habilidade $MagiaId · $($magia.nome) · Mana $($magia.mana) · BP $($magia.bp) · alcance $($magia.alcance) · raio $($magia.raio) · intervalo do XML $($magia.intervaloXmlMs) ms."}
foreach($e in $estimativas){
    "Janela $($e.lado) × $($e.lado) · pico estimado de $($e.picoEstimado) monstros perto de $($e.centroX),$($e.centroY)."
    if($temPonto -and $ponto.terrenoLivre){"Estimativa no ponto $X,$Y · $($e.estimadoNoPonto) monstros."}
}
if($temPonto -and !$ponto.terrenoLivre){"O ponto $X,$Y está fora das casas livres de combate."}
'As estimativas usam distribuição uniforme no XML em disco. A movimentação dos monstros e o desenho na tela podem diferir.'
foreach($r in $resumos){
    "$($r.papel) · $($r.estado)."
    if($r.intervalos){"CPU média $($r.cpuMediaPctUmProcessador)% · pico $($r.cpuMaxPctUmProcessador)% de um processador lógico · RAM máxima $($r.memoriaPicoMiB) MiB em $($r.intervalos) intervalos."}
    if($null -ne $r.filaMaxima){"Maior fila observada $($r.filaMaxima)."}
    if($null -ne $r.monstrosMundo){"Monstros no mundo normal · $($r.monstrosMundo) de $($r.capacidadeMundo)."}
}
'A CPU de vários processadores pode passar de 100%. Não há medição de FPS, latência de rede ou acerto da magia.'
