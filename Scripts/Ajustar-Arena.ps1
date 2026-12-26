#requires -Version 5.1
# MUDevs FREE 20.2-3. Sem argumentos, executa uma prévia sem gravação.
[CmdletBinding(DefaultParameterSetName='Previa')]
param(
    [Parameter(ParameterSetName='Aplicar')][switch]$Aplicar,
    [Parameter(ParameterSetName='Conferir')][switch]$ConferirAtual
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$raiz=Split-Path -Parent $PSScriptRoot
$dados=Join-Path $raiz 'Server season 20.2-3\Data'
$pasta=Join-Path $dados 'Monster\MonsterSetBase'
$arquivo=Join-Path $pasta '006 - Arena.xml'
$original='DCB06AAB11ACB47B6105EF9D755F5B88F4580809CA2DABE7AAF46926431FABE2'
$alvo='E052F30ADBA8E43B3DD2529D2BE4EC68D7C70A79132B10B86073F050D45B3211'
$anterior='E07581F1ED5977FB2FF0E37D4FDE1BF4F82F70A55E89814112F38F559EDDEC6E'
$utf8=[Text.UTF8Encoding]::new($false,$true)
function Get-DigestArena([byte[]]$valor){
    $sha=[Security.Cryptography.SHA256]::Create()
    try {return [BitConverter]::ToString($sha.ComputeHash($valor)).Replace('-','')}
    finally {$sha.Dispose()}
}
function Assert-ArenaParada {
    foreach($nome in 'GameServer','GameServerCS'){
        if([Diagnostics.Process]::GetProcessesByName($nome).Length -gt 0){throw 'Feche os dois mundos de forma normal antes de aplicar.'}
    }
}
function Read-XmlArena([string]$texto){
    $xml=[xml]::new()
    $xml.XmlResolver=$null
    $xml.LoadXml($texto)
    return $xml
}
foreach($caminho in $dados,$pasta,$arquivo){
    if(([IO.File]::GetAttributes($caminho) -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw 'Revise o redirecionamento do caminho do mapa.'}
}
$entrada=[IO.File]::ReadAllBytes($arquivo)
$hash=Get-DigestArena $entrada
if($hash -notin $original,$anterior,$alvo){throw 'Arena diferente da analisada. Nenhuma alteração realizada.'}
if($ConferirAtual -and $hash -ne $alvo){throw 'A Arena em disco ainda não corresponde ao perfil de 2.006.'}
$texto=$utf8.GetString($entrada)

# Quantidades em ordem de Config dentro de SPOT. Cada uma das 12 primeiras linhas
# cobre 20 registros de uma jaula. Os dez chefes não participam do rateio.
# Carga local estimada em janelas 13x13 e 21x21, com limites da área inclusivos.
$quantidades=[int[]]@(
    9,9,9,9,8,9,11,9,11,9,9,11,8,8,11,8,8,7,11,10
    7,7,8,7,9,9,9,10,9,9,8,9,9,10,11,9,11,11,9,11
    9,9,9,9,9,9,9,11,11,8,8,11,11,11,11,11,11,11,9,9
    7,9,9,7,7,7,8,8,7,8,9,7,11,11,9,8,8,11,9,10
    7,8,7,8,7,7,8,8,10,9,9,8,9,9,9,9,9,8,7,9
    6,6,8,6,7,9,8,8,7,7,7,7,8,6,9,9,8,7,7,8
    5,7,5,9,5,6,6,6,7,7,7,7,11,7,8,11,6,7,7,8
    9,6,8,8,6,8,9,8,7,7,7,7,7,10,7,10,7,8,8,8
    6,6,7,6,6,7,9,8,10,8,9,9,8,9,8,10,9,8,9,9
    7,8,8,8,8,8,10,11,9,9,7,10,7,10,6,7,10,7,9,10
    8,5,9,7,6,7,6,9,6,9,8,7,7,8,8,11,7,9,10,9
    7,6,8,8,7,7,10,9,10,8,7,10,9,9,8,7,7,9,6,8
    10,10,10,11,11,9,11,9,8,11,11,8,8,7,7,8,8,9,8,8
    8,8,8,8,9,10,8,10,9,11,11,7,9,8,8,7,7,7,11,7
    7,7,7,6,7,7,7,7,7,7,7,7,7,7,7,7,8,8,7,7
    8,8,8,8,8,9,9,8,8,9,8,8,10,9,11,5,5,4,4,5
    4,9,9,9,8,9,8
)
if($quantidades.Count -ne 327 -or ($quantidades | Measure-Object -Sum).Sum -ne 2690){throw 'Revisar o plano de lotação.'}
# Índices a partir de zero. Trocar somente o segundo reforço de cada trio selecionado.
# Mapa indica uma fonte nativa com a mesma combinação de classe e elemento.
$trocas=@'
Posicao,Anterior,Nova,Mapa
2,11,19,002
5,20,15,001
8,69,294,031
11,70,352,037
14,71,290,031
17,73,61,008
22,5,423,051
25,13,16,001
28,72,442,056
31,74,292,031
34,75,444,056
42,8,9,001
45,10,36,004
48,268,571,080
51,269,332,036
54,273,572,081
57,274,576,081
62,34,39,004
68,331,574,080
71,334,335,036
77,337,554,037
85,40,35,004
91,353,480,063
97,355,304,033
108,356,447,056
111,357,489,063
117,360,333,036
125,62,308,033
131,446,454,057
134,449,448,056
137,557,553,037
142,60,306,033
148,455,573,080
165,305,293,031
202,350,445,056
217,559,556,037
222,443,570,080
225,359,575,081
228,562,558,056
266,730,732,112
272,767,770,116
275,769,774,119
278,775,776,120
284,786,787,122
287,789,788,122
290,832,833,128
293,835,834,129
299,837,846,131
323,75,569,080
326,337,555,037
'@ | ConvertFrom-Csv

$monstros=Join-Path $dados 'Monster\Monster.xml'
if((Get-FileHash -LiteralPath $monstros).Hash -ne '4535053BD8194DA2DD5860B973F7850AFBB1E5B4020010AB71DDAD26066ED52A'){throw 'Monster.xml mudou. Revisar a equivalência de classes.'}
$classes=@{}
# Existem atributos repetidos em outras linhas da distribuição. Ler apenas
# as classes de treino envolvidas e exigir os dados essenciais em cada linha.
$ids=@{}
foreach($t in $trocas){$ids[[int]$t.Anterior]=$true;$ids[[int]$t.Nova]=$true}
foreach($linha in [IO.File]::ReadLines($monstros,$utf8)){
    if($linha -notmatch '<Monster Index="(\d+)" Type="0"'){continue}
    $id=[int]$Matches[1]
    if(!$ids.ContainsKey($id)){continue}
    if($classes.ContainsKey($id)){throw "Classe ambígua $id"}
    $dim=@{}
    foreach($attr in [regex]::Matches($linha,'\b(Name|Level|MaxLife|RegenTime|EliteMonster|MonsterExpLevel)="([^"]+)"')){
        $dim.Add($attr.Groups[1].Value,$attr.Groups[2].Value)
    }
    if($dim.Count -ne 6 -or [int]$dim.Level -lt 1 -or [int]$dim.MaxLife -lt 1 -or [int]$dim.MonsterExpLevel -lt 1){throw "Dados ausentes $id"}
    $classes[$id]=$dim
}
$origem=Read-XmlArena $texto
$registros=$origem.SelectNodes('/MonsterSetBase/SPOT/Config')
$mapas=@{}
$porPosicao=@{}
$novas=[Collections.Generic.HashSet[int]]::new()
foreach($t in $trocas){
    $idx=[int]$t.Posicao
    $ant=$classes[[int]$t.Anterior];$novo=$classes[[int]$t.Nova]
    if(!$ant -or !$novo -or $idx -lt 2 -or $idx -ge 327 -or !$novas.Add([int]$t.Nova)){throw "Troca inválida $idx"}
    if([int]$novo.EliteMonster -ne 0 -or [int]$novo.RegenTime -notin 5..20 -or
       [Math]::Abs([int]$novo.Level-[int]$ant.Level) -gt 10 -or
       [Math]::Abs([int64]$novo.MaxLife-[int64]$ant.MaxLife)*100 -gt 20*[int64]$ant.MaxLife -or
       [Math]::Abs([int]$novo.MonsterExpLevel-[int]$ant.MonsterExpLevel)*100 -gt 12*[int]$ant.MonsterExpLevel){
        throw "Equivalência fora das tolerâncias na ordem $idx"
    }
    $mapa=[string]$t.Mapa
    if(!$mapas.ContainsKey($mapa)){
        $f=@(Get-ChildItem -LiteralPath $pasta -Filter "$mapa -*.xml" -File)
        if($f.Count -ne 1){throw "Origem $mapa ausente ou ambígua"}
        $mapas[$mapa]=Read-XmlArena ([IO.File]::ReadAllText($f[0].FullName))
    }
    $el=$registros[$idx].GetAttribute('Element')
    $xp="/MonsterSetBase/*[self::SPOT or self::MONSTER]/Config[@Class='$($t.Nova)' and @Element='$el']"
    if(!$mapas[$mapa].SelectSingleNode($xp)){throw "Combinação não encontrada na origem $mapa para a ordem $idx"}
    $porPosicao.Add($idx,$t)
}
if($porPosicao.Count -ne 50){throw 'Plano de diversidade incompleto.'}

if($hash -eq $original){
    $linhas=$texto.Split([char]10)
    $num=0;$jaula=0
    for($i=0;$i -lt $linhas.Length;$i++){
        $linha=$linhas[$i]
        if($linha -match '<!-- OVERLOAD:'){
            $linha=$linha.Replace('OVERLOAD: 337 spots, 3744 mobs normais/elite + 10 bosses.','MU B9: 337 spots, 2690 mobs normais/elite + 10 bosses.')
        }
        if($linha -match '<!-- JAULA [A-L] \|'){
            $primeiro=20*$jaula
            $subtotal=($quantidades[$primeiro..($primeiro+19)] | Measure-Object -Sum).Sum
            $linha=$linha.Replace('228 mobs',"$subtotal mobs")
            $jaula++
        }
        if($linha.Contains('<Config Class=')){
            if($num -lt 327){
                $q=$quantidades[$num]
                $base=[int]$registros[$num].Quantity
                if($q -ge $base -or $q*2 -lt $base){throw "Volume fora da faixa na ordem $num"}
                $linha=$linha.Replace(('Quantity="{0}"' -f $base),('Quantity="{0}"' -f $q))
                if($porPosicao.ContainsKey($num)){
                    $t=$porPosicao[$num]
                    $novo=$classes[[int]$t.Nova]
                    if($registros[$num].Class -ne $t.Anterior -or !$linha.Contains('<!-- Reforco 2 - ')){throw "O grupo $num não é o reforço esperado"}
                    $linha=$linha.Replace(('Class="{0}"' -f $t.Anterior),('Class="{0}"' -f $t.Nova))
                    $linha=$linha -replace 'Reforco 2 .+-->',('Reforco 2 - {0} - Lv {1} -->' -f $novo.Name,$novo.Level)
                }
            }
            $num++
        }
        $linhas[$i]=$linha
    }
    if($num -ne 337 -or $jaula -ne 12){throw 'Estrutura de grupos divergente.'}
    $texto=$linhas -join [char]10
}
# Perfil de combate. Redução segundo as interseções em 21x21, 13x13 e 7x7.
# Os chefes continuam com uma unidade. Os centros e os tipos permanecem iguais.
$perfil=[int[]]@(
    5,6,5,6,7,6,10,8,10,8,8,7,5,5,10,6,5,5,7,8
    7,6,5,4,7,8,6,7,6,5,7,6,9,6,6,8,6,6,8,10
    7,5,5,5,6,5,8,8,6,6,7,7,8,6,9,7,7,6,8,6
    7,5,7,5,6,6,6,6,5,6,6,5,8,7,7,6,7,7,5,6
    6,7,5,6,6,5,5,6,9,8,7,6,7,8,6,6,9,7,5,6
    5,5,7,4,5,8,6,7,5,5,5,5,6,4,6,6,5,6,6,7
    4,6,4,8,3,4,4,4,5,5,5,6,6,6,6,6,4,6,5,6
    8,5,7,6,4,6,7,6,5,5,5,5,5,6,5,7,5,6,6,7
    5,5,5,5,4,6,7,6,7,6,6,6,6,7,6,8,6,6,6,6
    5,7,5,5,4,6,5,7,7,5,6,9,6,6,5,5,7,5,6,8
    5,4,7,5,4,5,5,7,5,6,6,5,6,6,5,7,5,7,6,7
    5,5,5,7,7,7,6,5,9,6,6,7,7,6,6,5,5,6,4,6
    8,8,9,9,9,7,11,8,6,9,10,6,6,5,5,5,6,7,6,6
    6,6,6,6,7,8,6,8,6,9,8,5,7,6,6,5,5,5,10,5
    5,5,5,5,5,5,5,5,5,5,5,6,5,5,5,5,5,6,5,5
    6,6,6,6,6,7,7,6,6,7,6,6,9,8,11,4,4,3,3,4
    3,6,6,5,6,7,6
)
if($perfil.Count -ne 327 -or ($perfil | Measure-Object -Sum).Sum -ne 1996){throw 'Revisar a distribuição de treino.'}
if($hash -ne $alvo){
    $linhas=$texto.Split([char]10)
    $n=0;$jaula=0
    for($i=0;$i -lt $linhas.Length;$i++){
        $linha=$linhas[$i].Replace('2690 mobs normais/elite','1996 mobs normais/elite')
        if($linha -match '<!-- JAULA [A-L] \|'){
            $k=20*$jaula
            $subtotal=($perfil[$k..($k+19)] | Measure-Object -Sum).Sum
            $linha=$linha -replace '\d+ mobs \(',"$subtotal mobs ("
            $jaula++
        }
        if($linha.Contains('<Config Class=')){
            if($n -lt 327){
                if($perfil[$n] -lt 1 -or $perfil[$n] -gt $quantidades[$n]){throw "Quantidades incompatíveis no grupo $n"}
                $linha=$linha.Replace(('Quantity="{0}"' -f $quantidades[$n]),('Quantity="{0}"' -f $perfil[$n]))
            }
            $n++
        }
        $linhas[$i]=$linha
    }
    if($n -ne 337 -or $jaula -ne 12){throw 'Estrutura inesperada na revisão da Arena.'}
    $texto=$linhas -join [char]10
}
$quantidades=$perfil
$saida=$utf8.GetBytes($texto)
if((Get-DigestArena $saida) -ne $alvo){throw 'O resultado divergiu da revisão. Nenhum XML foi substituído.'}

# Conferir os retângulos contra o plano anterior e repetir a busca no terreno real.
$plano=Import-Csv -LiteralPath "$raiz\Ajustes\Arena\posicoes.csv"
$terreno=[IO.File]::ReadAllBytes("$dados\Terrain\Terrain7.att")
if($terreno.Length -ne 65539 -or (Get-DigestArena $terreno) -ne '556820D17B6BF377B44BA0C47CB3260872CC7DA47AB3763CE85C3EBB3F02B7E0'){throw 'Revisar terreno.'}
$atributos=Read-XmlArena ([IO.File]::ReadAllText("$dados\Move\MapAttribute.xml"))
$gates=Read-XmlArena ([IO.File]::ReadAllText("$dados\Move\Gate.xml"))
if(!$atributos.SelectSingleNode("/MapAttribute/Map[@MapNumber='6' and @FileName='Terrain7.att']") -or
    $gates.SelectNodes("//Gate[@Index='50' and @Map='6' and @X='62' and @Y='117' and @TX='63' and @TY='117']").Count -ne 1){throw 'Revisar entrada da Arena.'}
$walk=[bool[]]::new(65536)
$fila=[Collections.Generic.Queue[int]]::new()
$gate=62+117*256
if($terreno[$gate+3] -gt 1){throw 'Portão inacessível.'}
$walk[$gate]=$true
$fila.Enqueue($gate)
while($fila.Count){
    $n=$fila.Dequeue()
    foreach($v in ($n-1),($n+1),($n-256),($n+256)){
        if($v -lt 0 -or $v -ge 65536 -or $walk[$v] -or $terreno[$v+3] -gt 1 -or [Math]::Abs($n%256-$v%256) -gt 1){continue}
        $walk[$v]=$true
        $fila.Enqueue($v)
    }
}
$grupos=(Read-XmlArena $texto).SelectNodes('/MonsterSetBase/SPOT/Config')
if($grupos.Count -ne 337 -or $plano.Count -ne 337){throw 'Revisar os 337 grupos.'}
$inicio=[Collections.Generic.HashSet[int]]::new()
$cobertura=[Collections.Generic.HashSet[int]]::new()
$treino=[Collections.Generic.HashSet[int]]::new()
$anteriores=[Collections.Generic.HashSet[int]]::new()
for($i=0;$i -lt 337;$i++){
    $r=$plano[$i]; $g=$grupos[$i]
    $x=[int]$r.x;$y=[int]$r.y;$tx=[int]$r.tx;$ty=[int]$r.ty
    $classe=if($porPosicao.ContainsKey($i)){[int]$porPosicao[$i].Nova}else{[int]$r.classe}
    $q=if($i -lt 327){$quantidades[$i]}else{1}
    if($i -lt 327){[void]$treino.Add($classe);[void]$anteriores.Add([int]$r.classe)}
    if([int]$g.Class -ne $classe -or [int]$g.Quantity -ne $q -or [int]$g.BeginPosX -ne $x -or [int]$g.BeginPosY -ne $y -or
        [int]$g.EndPosX -ne $tx -or [int]$g.EndPosY -ne $ty -or $x -lt 1 -or $tx -gt 100 -or $y -lt 1 -or $ty -ge 117 -or
        $x -ge $tx -or $y -ge $ty -or ($tx-$x)*($ty-$y) -lt $q -or !$inicio.Add($x+256*$y)){throw "Área divergente no grupo $i"}
    for($j=$y;$j -le $ty;$j++){
        for($k=$x;$k -le $tx;$k++){
            $v=$k+256*$j
            if(!$walk[$v] -or $terreno[$v+3] -ne 0 -or ($j -gt 96 -and $k -ge 54 -and $k -le 70)){throw "Casa proibida $k,$j"}
            [void]$cobertura.Add($v)
        }
    }
}
if($treino.Count -ne 162 -or $anteriores.Count -ne 112 -or !$treino.IsSupersetOf($anteriores) -or $cobertura.Count -ne 7010){throw 'Revisar diversidade ou cobertura.'}
$estado='Prévia'
if($hash -eq $alvo){$estado='Já aplicado'}
elseif($Aplicar){
    Assert-ArenaParada
    $temp=Join-Path $pasta ([Guid]::NewGuid().ToString('N')+'.tmp')
    try{
        $fluxo=[IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$fluxo.Write($saida,0,$saida.Length);$fluxo.Flush($true)}finally{$fluxo.Dispose()}
        if((Get-FileHash -LiteralPath $temp).Hash -ne $alvo -or (Get-FileHash -LiteralPath $arquivo).Hash -ne $hash){throw 'Revisar escrita concorrente.'}
        Assert-ArenaParada
        [IO.File]::Replace($temp,$arquivo,[NullString]::Value)
        if((Get-FileHash -LiteralPath $arquivo).Hash -ne $alvo){throw 'Verificar o arquivo aplicado.'}
        $estado='Aplicado'
    }finally{if([IO.File]::Exists($temp)){[IO.File]::Delete($temp)}}
}
[pscustomobject]@{Estado=$estado;Mapa=6;Grupos=$grupos.Count;Treino=1996;Chefes=10;Total=2006;ClassesTreino=$treino.Count;CasasLivresCobertas=$cobertura.Count;SHA256=$alvo}
