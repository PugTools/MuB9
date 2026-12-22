#requires -Version 5.1
# Laboratório independente. Todas as gravações são em tabelas locais de tempdb.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
. "$PSScriptRoot\Operacao.ps1"
$cs='Data Source=lpc:(local);Initial Catalog=tempdb;Integrated Security=SSPI;Connect Timeout=5;Pooling=False;Application Name=Prova isolada VIP B9'
$con=[Data.SqlClient.SqlConnection]::new($cs)
try{
 $con.Open()
 if($con.Database -cne 'tempdb'){throw 'Banco de laboratório inválido'}
 $q=$con.CreateCommand()
 $q.CommandTimeout=5
 foreach($lote in ([IO.File]::ReadAllText("$PSScriptRoot\Laboratorio.sql") -split '(?m)^GO\s*$')){
  $q.CommandText=$lote
  [void]$q.ExecuteNonQuery()
 }
 $sql=$con.CreateCommand()
 $sql.CommandTimeout=5
 [void]$sql.Parameters.Add('@conta',[Data.SqlDbType]::VarChar,10)
 $sql.Parameters['@conta'].Value='amostra'
 $cmd=[pscustomobject]@{CommandText='';Parameters=$sql.Parameters;Sql=$sql;Transaction=$null}
 $cmd|Add-Member ScriptMethod Preparar {
  $s=$this.CommandText.Replace('dbo.','#')
  if($this.Sql.Connection.Database -cne 'tempdb' -or $s -match '\b(?:FROM|EXEC)\s+(?!#)|\b(?:UPDATE|INSERT|DELETE|ALTER|MERGE|DROP|CREATE|USE)\b'){throw 'SQL não isolado'}
  $this.Sql.CommandText=$s
  $this.Sql.Transaction=$this.Transaction
 }
 $cmd|Add-Member ScriptMethod ExecuteReader {$this.Preparar();return ,$this.Sql.ExecuteReader()}
 $cmd|Add-Member ScriptMethod ExecuteNonQuery {$this.Preparar();return $this.Sql.ExecuteNonQuery()}
 $nomes=@('Free','Reservada','Ouro','Diamante')
 $mo=@(Get-VipLista $cmd $nomes)
 if($mo.Count -ne 1 -or $mo[0].Atual -ne 'Free' -or $mo[0].Vencimento -or $mo[0].Ocupada){throw 'Listagem simulada incoerente'}
 $base=Get-VipConta $cmd
 $token=New-VipChavePrevia $base 2 7 $base.Agora.Ticks
 Assert-VipChavePrevia $base 2 7 $token
 foreach($vetor in @(@(2,30,$token),@(3,7,$token),@(2,7,(New-VipChavePrevia $base 2 7 $base.Agora.AddMinutes(-6).Ticks)),@(2,7,'inválida'))){
  $recusa=$false
  try{Assert-VipChavePrevia $base $vetor[0] $vetor[1] $vetor[2]}catch{$recusa=$true}
  if(!$recusa){throw 'Era esperado rejeitar prévia trocada ou vencida'}
 }
 foreach($entrada in @("INSERT #MEMB_STAT VALUES('amostra',1)","INSERT #MEMB_STAT VALUES('amostra',NULL)","INSERT #RestoreOffline VALUES('amostra')","INSERT #PersonalShopRenewalList VALUES('amostra',1)")){
  $q.CommandText=$entrada
  [void]$q.ExecuteNonQuery()
  if(!(Get-VipConta $cmd).Ocupada -or !(@(Get-VipLista $cmd $nomes)[0]).Ocupada){throw 'Sessão, loja ou ataque ignorado'}
  $q.CommandText='DELETE FROM #MEMB_STAT;DELETE FROM #RestoreOffline;DELETE FROM #PersonalShopRenewalList'
  [void]$q.ExecuteNonQuery()
 }
 foreach($caso in @(@(2,1,'Ativação'),@(2,7,'Renovação'),@(3,30,'Upgrade'),@(3,1,'Renovação'))){
  $al=$caso[0];$dias=$caso[1]
  $cmd.Transaction=$con.BeginTransaction([Data.IsolationLevel]::Serializable)
  try{
   $antes=Get-VipConta $cmd $true
   if($antes.Ocupada){throw 'Sessão inesperada'}
   $plano=New-VipPlano $antes.Nivel $antes.Fim $antes.Agora $al $dias
   if($plano.Acao -ne $caso[2]){throw 'Operação inesperada'}
   $depois=Invoke-VipConcessao $cmd $antes $plano $al
   if($depois.Nivel -ne $al){throw 'Plano não gravado'}
   if($dias -eq 1 -and $al -eq 3){$cmd.Transaction.Rollback()}else{$cmd.Transaction.Commit()}
  }finally{$cmd.Transaction.Dispose();$cmd.Transaction=$null}
  $cmd.Parameters.RemoveAt('@nivel');$cmd.Parameters.RemoveAt('@seg')
  $final=Get-VipConta $cmd
  if($dias -eq 1 -and $al -eq 3){
   if($final.Fim -ne $antes.Fim){throw 'Reversão incorreta'}
  }elseif($final.Fim -ne $depois.Fim){throw 'Persistência incorreta'}
 }
 $recusa=$false
 try{Assert-VipChavePrevia $final 2 7 $token}catch{$recusa=$true}
 if(!$recusa){throw 'Prévia usada novamente'}
 'VIP isolado em tempdb. Ativação, renovação, upgrade, reversão, 5 recusas de prévias e 4 bloqueios de ocupação conferidos.'
}finally{$con.Dispose()}
