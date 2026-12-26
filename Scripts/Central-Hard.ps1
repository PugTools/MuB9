#requires -Version 5.1
# Ferramenta local de operação. O estado é somente leitura. Nenhuma rota do portal emite laudos.
[CmdletBinding()]
param(
 [ValidateSet('Estado','Instalar','Ativar','Pausar','ValidarItem','ValidarReset')][string]$Acao='Estado',
 [string]$Personagem,[string]$Evidencia,[string]$Atributos,
 [int]$PontosPermanentes=-1,[int]$ItemGuid=-1,[int]$ItemID=-1,
 [switch]$Confirmar,[switch]$UnidadePermanenteNegociavel,[switch]$EstadoCompativel
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$hard=Join-Path (Split-Path -Parent $PSScriptRoot) 'Hard'
$dir=Join-Path $hard 'Transacoes'
$dados=Join-Path $hard 'Dados'
$sinal=Join-Path $dados 'central-local.txt'
$ativo='MU-B9-CENTRAL-V1-LOCAL'
$pausa='MU-B9-CENTRAL-V1-PAUSA'
if($Acao -ne 'Estado' -and !$Confirmar){throw 'Ação de escrita. Exige decisão explícita do operador e -Confirmar.'}
function Get-EstadoDaCentral {
 if(!(Test-Path -LiteralPath $sinal)){return $false}
 $f=Get-Item -LiteralPath $sinal
 if($f.Length -gt 96 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Marcador inválido.'}
 $t=[IO.File]::ReadAllText($sinal).Trim()
 if($t -cnotin $ativo,$pausa){throw 'Marcador desconhecido.'}
 return ($t -ceq $ativo)
}
function Set-EstadoDaCentral([string]$estado){
 [void][IO.Directory]::CreateDirectory($dados)
 if((Get-Item -LiteralPath $dados).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Diretório inválido.'}
 [void](Get-EstadoDaCentral)
 $tmp=Join-Path $dados ('central-'+[Guid]::NewGuid().ToString('N')+'.tmp')
 [IO.File]::WriteAllText($tmp,$estado,[Text.Encoding]::ASCII)
 if([IO.File]::Exists($sinal)){[IO.File]::Replace($tmp,$sinal,[NullString]::Value)}
 else{[IO.File]::Move($tmp,$sinal)}
}
if($Acao -eq 'Pausar'){Set-EstadoDaCentral $pausa;'Central em consulta. As operações em andamento podem terminar.';return}
$cn=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=MuOnline;Integrated Security=SSPI;Pooling=False;Connect Timeout=5;Application Name=MU B9 Central local')
try{
 $cn.Open()
 $cmd=$cn.CreateCommand()
 $cmd.CommandTimeout=12
 $tabelas="SELECT COUNT(*) FROM sys.tables WHERE schema_id=SCHEMA_ID('dbo') AND name IN ('B9CentralPedido','B9CentralReset','B9CentralPremio','B9CentralLaudo','B9CentralLote','B9CentralBem','B9CentralOferta')"
 $cmd.CommandText=$tabelas
 $total=[int]$cmd.ExecuteScalar()
 if($Acao -eq 'Instalar' -and !$total){
   if(Get-EstadoDaCentral){throw 'Pause a central antes da instalação.'}
   $arquivo=Join-Path $dir 'Central.Estrutura.sql'
   $texto=[IO.File]::ReadAllText($arquivo).Replace(([string][char]13+[char]10),[string][char]10).Replace([string][char]10,([string][char]13+[char]10))
   $hash=[Security.Cryptography.SHA256]::Create()
   try{$valor=[BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($texto))).Replace('-','')}finally{$hash.Dispose()}
   if($valor -ne '5E0DC8741F61E9BEBAA6928385A26151DF6B713310AF5A8B1416DD199C10C6CF'){throw 'Revise a integridade da estrutura.'}
   $cmd.CommandText="EXEC sys.sp_set_session_context @key=N'B9Central',@value=N'ESTRUTURA VAZIA';"
   [void]$cmd.ExecuteNonQuery()
   $cmd.CommandText=$texto
   [void]$cmd.ExecuteNonQuery()
   $cmd.CommandText=$tabelas
   $total=[int]$cmd.ExecuteScalar()
 }
 if($total -ne 7 -and $Acao -ne 'Estado'){throw 'A estrutura da Central não está completa.'}
 if($Acao -eq 'Ativar'){
    $cmd.CommandText="SELECT COUNT(*) FROM sys.check_constraints WHERE OBJECT_NAME(parent_object_id) LIKE 'B9Central%' AND (is_disabled=1 OR is_not_trusted=1)"
    if([int]$cmd.ExecuteScalar() -ne 0){throw 'Revise as restrições.'}
    Set-EstadoDaCentral $ativo
 }
 if($Acao -in 'ValidarItem','ValidarReset'){
   if(!(Get-EstadoDaCentral)){throw 'Central pausada.'}
   if($Personagem -notmatch '^[a-zA-Z0-9_]{1,10}$' -or $Evidencia -notmatch '^[\p{L}0-9 ._-]{4,120}$'){throw 'Informe personagem e referência de evidência técnica sem dados pessoais.'}
   $cmd.Parameters.Add('@alvo',[Data.SqlDbType]::VarChar,10).Value=$Personagem
   $cmd.CommandText='SELECT AccountID FROM dbo.[Character] WHERE Name=@alvo'
   $login=[string]$cmd.ExecuteScalar()
   if(!$login){throw 'Personagem não localizado.'}
   if($Acao -eq 'ValidarItem'){
     if(!$UnidadePermanenteNegociavel -or $ItemGuid -lt 0 -or $ItemID -lt 0 -or $Atributos -notmatch '^[\p{L}0-9 +._()/,-]{2,100}$'){throw 'É preciso confirmar uma unidade permanente e negociável, seu GUID, ID e atributos conferidos.'}
     $cmd.Parameters.Add('@guid',[Data.SqlDbType]::Int).Value=$ItemGuid
     $cmd.Parameters.Add('@itemid',[Data.SqlDbType]::Int).Value=$ItemID
     $cmd.CommandText='SELECT IIF(COUNT(*)=1,MAX(AuthCode),NULL) FROM dbo.GremoryCase WHERE Name=@alvo AND ItemGUID=@guid AND ItemID=@itemid AND ItemPeriodicTime=0 AND StorageType=2'
     $numero=$cmd.ExecuteScalar()
     if($numero -is [DBNull] -or $numero -lt 1){throw 'Unidade não localizada.'}
     $tipo=$Atributos
   }else{
     if(!$EstadoCompativel -or $PontosPermanentes -lt 0){throw 'Confirme a compatibilidade no nível de retorno e informe os pontos permanentes comprovados.'}
     $numero=$PontosPermanentes;$tipo=''
   }
   $cmd.CommandText=[IO.File]::ReadAllText((Join-Path $dir 'Central.Movimento.sql'))
   foreach($entry in @{regras='regras.json';classes='Nucleo\classes.json';limites='Transacoes\limites.json'}.GetEnumerator()){
     $cmd.Parameters.Add('@'+$entry.Key,[Data.SqlDbType]::NVarChar,-1).Value=[IO.File]::ReadAllText((Join-Path $hard $entry.Value))
   }
   $cmd.Parameters.Add('@id',[Data.SqlDbType]::UniqueIdentifier).Value=[DBNull]::Value
   foreach($entry in @{u=$login;acao=$Acao.ToLowerInvariant();chave=[Guid]::NewGuid();rotulo=$Evidencia;tipo=$tipo;num=$numero;horas=0;admin=$true;interno=$true}.GetEnumerator()){
     [void]$cmd.Parameters.AddWithValue('@'+$entry.Key,$entry.Value)
   }
   $cmd.ExecuteScalar()
   return
 }
 [pscustomobject]@{Tabelas=$total;Ativa=(Get-EstadoDaCentral)}
 if($total -eq 7){
   $cmd.CommandText="SELECT t.name AS Tabela,SUM(p.rows) AS Linhas FROM sys.tables t JOIN sys.partitions p ON p.object_id=t.object_id AND p.index_id IN (0,1) WHERE t.name LIKE 'B9Central%' GROUP BY t.name ORDER BY t.name"
   $tab=[Data.DataTable]::new();$tab.Load($cmd.ExecuteReader());$tab|Format-Table -AutoSize
 }
}finally{$cn.Dispose()}
