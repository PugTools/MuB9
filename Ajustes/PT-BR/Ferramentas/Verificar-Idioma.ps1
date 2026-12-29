#requires -Version 5.1
# Conferencia somente de leitura do pacote PT-BR da Season 20.2-3.
# Para comparar linha a linha use -Original apontando para a raiz original
# do servidor ou para o backup com os dois arquivos sob Data.
[CmdletBinding()]
param(
    [string]$Original,
    [string]$Pacote
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if (!$Pacote) { $Pacote = Join-Path (Split-Path -Parent $PSScriptRoot) 'Servidor' }
$u8 = [Text.UTF8Encoding]::new($false, $true)
function Read-MuTranslationFile([string]$Root, [string]$Path) {
    $file = (Get-Item -LiteralPath (Join-Path $Root $Path)).FullName
    $bytes = [IO.File]::ReadAllBytes($file)
    $body = $u8.GetString($bytes)
    if ($body.StartsWith([string][char]0xfeff, [StringComparison]::Ordinal) -or $body -match '(?<!\r)\n|\r(?!\n)|\r\n\z') {
        throw "BOM ou quebra de linha diferente do original em $Path"
    }
    return $body
}
function Read-MuTranslationXml([string]$Raw) {
    # O pacote usa tags HTML literais nos atributos Text. Escapar apenas na
    # copia em memoria para o parser XML do .NET, sem regravar o arquivo.
    $copy = $Raw.Replace('<FONT ', '&lt;FONT ').Replace('</FONT>', '&lt;/FONT&gt;').Replace('<BR>', '&lt;BR&gt;')
    $xml = [Xml.XmlDocument]::new()
    $xml.XmlResolver = $null
    $xml.LoadXml($copy)
    return $xml
}
function Get-MuTextTokens([string]$Line) {
    return ([regex]::Matches($Line, '%(?:[-+0-9.]*[dsuifxX]|%)|<[^>]+>|/[a-zA-Z][a-zA-Z0-9_]*') | ForEach-Object { $_.Value }) -join '|'
}

$name = 'Data\Lang\English.xml'
$welcome = 'Data\Scripts\LuaScript\Welcome.lua'
$body = Read-MuTranslationFile $Pacote $name
$lua = Read-MuTranslationFile $Pacote $welcome
$xml = Read-MuTranslationXml $body
$counts = [ordered]@{Message=774; MapName=134; InvacionMsg=17; Notice=1; Messages=3; Command=70}
foreach ($section in $counts.Keys) {
    if ($xml.SelectNodes("//$section/Msg").Count -ne $counts[$section]) {throw "Contagem incorreta em $section"}
}
if ($xml.SelectNodes('//Msg').Count -ne 999 -or $xml.SelectNodes('//Message/Msg[@ID="830"]').Count -ne 2) {
    throw 'IDs ou quantidade de mensagens incorretos.'
}
if (!$lua.Contains('>Boas-vindas!</FONT>')) {throw 'Saudacao nao encontrada.'}
if ($Original) {
    $before = Read-MuTranslationFile $Original $name
    $beforeLua = Read-MuTranslationFile $Original $welcome
    if ($beforeLua.Replace('>Bienvenido</FONT>','>Boas-vindas!</FONT>') -cne $lua) { throw 'Lua alterado fora da saudacao.' }
    $a = $before -split '\r\n'
    $b = $body -split '\r\n'
    if ($a.Count -ne $b.Count) { throw 'Quantidade de linhas alterada.' }
    $pattern = '^(\s*<Msg ID=\s*"\d+"\s+Text=\s*")([^"]*)(".*)$'
    $changed = 0
    for ($k = 0; $k -lt $a.Count; $k++) {
        if ($a[$k] -ceq $b[$k]) { continue }
        $n = $k+1
        $left = [regex]::Match($a[$k], $pattern)
        $right = [regex]::Match($b[$k], $pattern)
        $lt = $left.Groups[2].Value
        $rt = $right.Groups[2].Value
        if (!$left.Success -or !$right.Success -or !$rt -or $lt.StartsWith('/') -or
            $left.Groups[1].Value -cne $right.Groups[1].Value -or
            $left.Groups[3].Value -cne $right.Groups[3].Value -or
            (Get-MuTextTokens $lt) -cne (Get-MuTextTokens $rt)) {
            throw "ID, formato, marcador ou comando divergente na linha $n."
        }
        $changed++
    }
    $originalXml = Read-MuTranslationXml $before
    foreach ($section in 'MapName','Notice','NoticeSystem/Tags','Command') {
        if ($originalXml.SelectSingleNode("/Language/$section").OuterXml -cne $xml.SelectSingleNode("/Language/$section").OuterXml) {
            throw "Secao alterada indevidamente em $section"
        }
    }
    if ($changed -ne 713) { throw "Encontradas $changed alteracoes em vez de 713." }
    Write-Output 'Comparacao aprovada. 713 textos e uma saudacao em Lua. Estrutura, comandos e marcadores preservados.'
} else {
    foreach ($pair in @(
        @($name, '95BFC53BF677D4670D837ABAD3120371FA4B82B39E5B238FF3EC9D81AD3EE21D'),
        @($welcome, '3C838F87086F04C4077229DCC7824EE3849C8616719887BF4F53956BEF787909')
    )) {
        if ((Get-FileHash -LiteralPath (Join-Path $Pacote $pair[0])).Hash -ne $pair[1]) {
            throw "O arquivo $($pair[0]) difere da versao validada. Use -Original para conferir alteracoes."
        }
    }
    Write-Output 'Pacote PT-BR conferido por SHA-256. 999 elementos Msg e uma saudacao em Lua.'
}
