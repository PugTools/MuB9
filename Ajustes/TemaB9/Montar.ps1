#requires -Version 5.1
# Gera os dois patches em uma pasta nova. O pacote Brasil permanece somente leitura.
[CmdletBinding()]
param(
    [string]$Arte,
    [string]$Base,
    [string]$Destino,
    [switch]$ClienteCompleto
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$distribuicao = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Distribuicao'
if (!$Arte) {$Arte = Join-Path $PSScriptRoot 'Eclipse-B9.png'}
if (!$Base) {$Base = Join-Path $distribuicao 'MU-B9-S20.2-3-PTBR-Brasil.zip'}
if (!$Destino) {$Destino = Join-Path $distribuicao 'Eclipse-B9\Patch'}
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem
$dir = [IO.Path]::GetFullPath($Destino)
if (Test-Path -LiteralPath $dir) {throw 'Escolha uma pasta nova para os pacotes.'}
if ((Get-FileHash -LiteralPath $Base).Hash -ne 'F46B438C05FAA91FA89F4A3DF7EFF1C481C1BD74392C1B1430C15B608513DFF2') {
    throw 'A base deve ser o pacote Brasil verificado da Season 20.2-3.'
}
function Read-TelaB9([IO.Compression.ZipArchiveEntry]$Entrada) {
    $s = $Entrada.Open()
    $m = [IO.MemoryStream]::new()
    try {$s.CopyTo($m); return ,$m.ToArray()} finally {$s.Dispose();$m.Dispose()}
}
function Test-TelaB9([byte[]]$b,[Drawing.Rectangle]$area,[Drawing.Graphics]$g) {
    if ($b.Length -lt 48 -or $b[0] -ne 255 -or $b[1] -ne 216 -or
        [BitConverter]::ToString($b,0,24) -ne [BitConverter]::ToString($b,24,24)) {
        throw 'Cabecalho OZJ inesperado.'
    }
    $s = [IO.MemoryStream]::new($b,24,$b.Length-24,$false)
    try {
        $i = [Drawing.Image]::FromStream($s,$false,$true)
        try {
            if ($i.RawFormat.Guid -ne [Drawing.Imaging.ImageFormat]::Jpeg.Guid -or
                $i.Width -ne $area.Width -or $i.Height -ne $area.Height) {throw 'Tamanho ou formato divergente.'}
            if ($g) {$g.DrawImageUnscaled($i,$area.X,$area.Y)}
        } finally {$i.Dispose()}
    } finally {$s.Dispose()}
}
function Write-TelaB9([IO.Compression.ZipArchive]$z,[string]$nome,[byte[]]$b) {
    $entrada=$z.CreateEntry($nome,[IO.Compression.CompressionLevel]::NoCompression)
    # Data original da edicao Eclipse, para reproduzir o SHA256 publicado.
    $entrada.LastWriteTime=[DateTimeOffset]::new(2026,12,30,21,46,42,[TimeSpan]::FromHours(-3))
    $s=$entrada.Open()
    try {$s.Write($b,0,$b.Length)} finally {$s.Dispose()}
}
$areas=[ordered]@{}
foreach ($y in 0,512) {
    foreach ($x in 0,512,1024) {
        $nome='Data/Interface/lo_back_s5_im{0:D2}.OZJ' -f ($areas.Count+1)
        $areas[$nome]=[Drawing.Rectangle]::new($x,$y,[Math]::Min(512,1280-$x),[Math]::Min(512,735-$y))
    }
}
$fmt=[Drawing.Imaging.PixelFormat]::Format24bppRgb
$tela=[Drawing.Bitmap]::new(1280,735,$fmt)
$arteB9=[Drawing.Image]::FromFile([IO.Path]::GetFullPath($Arte))
$g=[Drawing.Graphics]::FromImage($tela)
$wrap=[Drawing.Imaging.ImageAttributes]::new()
try {
    if ([Math]::Abs($arteB9.Width/$arteB9.Height-1280/735) -gt 0.06) {throw 'Use arte horizontal na proporcao da tela.'}
    $g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode=[Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $wrap.SetWrapMode([Drawing.Drawing2D.WrapMode]::TileFlipXY)
    # Adaptar a tela inteira antes de recortar para evitar bordas entre as partes.
    $g.DrawImage($arteB9,[Drawing.Rectangle]::new(0,0,1280,735),0,0,$arteB9.Width,$arteB9.Height,[Drawing.GraphicsUnit]::Pixel,$wrap)
} finally {$g.Dispose();$arteB9.Dispose();$wrap.Dispose()}
[void][IO.Directory]::CreateDirectory($dir)
$tema="$dir\MU-B9-Eclipse-S20.2-3.zip"
$voltar="$dir\MU-B9-Restaurar-S20.2-3.zip"
$origem=[IO.Compression.ZipFile]::OpenRead([IO.Path]::GetFullPath($Base))
$encoder=[Drawing.Imaging.ImageCodecInfo]::GetImageEncoders()|Where-Object MimeType -eq 'image/jpeg'
$opts=[Drawing.Imaging.EncoderParameters]::new(1)
$opts.Param[0]=[Drawing.Imaging.EncoderParameter]::new([Drawing.Imaging.Encoder]::Quality,[long]98)
$novos=[IO.Compression.ZipFile]::Open($tema,'Create')
$originais=[IO.Compression.ZipFile]::Open($voltar,'Create')
try {
    foreach ($nome in $areas.Keys) {
        $e=$origem.GetEntry(('MU B9/'+$nome).Replace('/','\'))
        if (!$e) {$e=$origem.GetEntry('MU B9/'+$nome)}
        if (!$e) {throw "Textura ausente na base: $nome"}
        $b=Read-TelaB9 $e
        Test-TelaB9 $b $areas[$nome] $null
        Write-TelaB9 $originais $nome $b
        $tile=$tela.Clone($areas[$nome],$fmt)
        $jpg=[IO.MemoryStream]::new()
        try {
            $tile.Save($jpg,$encoder,$opts)
            $ozj=[byte[]]::new($jpg.Length+24)
            [Array]::Copy($jpg.GetBuffer(),0,$ozj,0,24)
            [Array]::Copy($jpg.GetBuffer(),0,$ozj,24,$jpg.Length)
            Write-TelaB9 $novos $nome $ozj
        } finally {$tile.Dispose();$jpg.Dispose()}
    }
} finally {$novos.Dispose();$originais.Dispose();$opts.Dispose();$origem.Dispose();$tela.Dispose()}
# A previa usa somente os bytes lidos de volta do ZIP.
foreach ($file in $tema,$voltar) {
    $z=[IO.Compression.ZipFile]::OpenRead($file)
    $prova=[Drawing.Bitmap]::new(1280,735,$fmt)
    $g=[Drawing.Graphics]::FromImage($prova)
    try {
        if ($z.Entries.Count -ne 6) {throw 'Pacote incompleto.'}
        foreach ($nome in $areas.Keys) {
            $b=Read-TelaB9 $z.GetEntry($nome)
            Test-TelaB9 $b $areas[$nome] $g
        }
        if ($file -eq $tema) {$prova.Save("$dir\Previa-Eclipse-B9.png",[Drawing.Imaging.ImageFormat]::Png)}
    } finally {$g.Dispose();$prova.Dispose();$z.Dispose()}
    $hash=(Get-FileHash -LiteralPath $file).Hash
    [IO.File]::WriteAllText("$file.sha256","$hash  $([IO.Path]::GetFileName($file))"+[Environment]::NewLine,[Text.Encoding]::ASCII)
    Write-Output "$file - 6 texturas validadas - $hash"
}
if ($ClienteCompleto) {
    $pacote=Join-Path (Split-Path -Parent $dir) 'MU-B9-S20.2-3-PTBR-Brasil.zip'
    if (Test-Path -LiteralPath "$pacote.sha256") {throw 'Ja existe uma assinatura para o destino.'}
    if (!('B9Eclipse' -as [type])) {Add-Type -Path "$PSScriptRoot\Reempacotar.cs"}
    $sha=[B9Eclipse]::Build([IO.Path]::GetFullPath($Base),$tema,$pacote)
    [IO.File]::WriteAllText("$pacote.sha256","$sha  $([IO.Path]::GetFileName($pacote))"+[Environment]::NewLine,[Text.Encoding]::ASCII)
    Write-Output "$pacote - $sha"
}
