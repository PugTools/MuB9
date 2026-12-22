#requires -Version 5.1
# Recuperação local do ciclo expirado, apenas para castelo neutro e desocupado.
# Sem -Aplicar, limita-se à leitura. O ciclo de 7 dias inicia segunda. Batalha domingo às 20h.
[CmdletBinding()]
param([switch]$Aplicar)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$server=Join-Path $root 'Server season 20.2-3'
$grade=[IO.File]::ReadAllText("$server\Data\Event\MuCastleData.dat")
if($grade -notmatch '(?ms)^\s*0\s+//Cycle\s+7\s+end\s+1\s+//State[^\r\n]+\s+1\s+0\s+0\s+0\s+.*?^\s*7\s+6\s+20\s+0\s+8\s+6\s+22\s+0\s+9\s+7\s+0\s+0\s+end'){throw 'Confirme o ciclo de sete dias da Season instalada.'}
function Assert-CasteloVazio {
 if(Get-Process -Name 'server-manager','Server Manager - StartUp','Server Manager Modern','GameServerCS' -ErrorAction SilentlyContinue){throw 'Feche o Manager e o CS primeiro.'}
 foreach($p in Get-Process -Name GameServer -ErrorAction SilentlyContinue){
  if($p.Path -ne "$server\GameServer\GameServer.exe" -or $p.MainWindowTitle -notmatch 'PlayerCount\s*:\s*0/' -or $p.MainWindowTitle -notmatch 'OffAttack:\s*0 - OffStore:\s*0'){throw 'Mundo ocupado ou CS em execução.'}
 }
}
if($Aplicar){Assert-CasteloVazio}
$cn=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=MuOnline;Integrated Security=SSPI;Pooling=False;Connect Timeout=5;Application Name=Calendario do castelo local')
$tx=$null
try{
 $cn.Open()
 $tx=$cn.BeginTransaction([Data.IsolationLevel]::Serializable)
 $q=$cn.CreateCommand()
 $q.Transaction=$tx
 $q.CommandTimeout=5
 $q.CommandText=@'
 SELECT MAP_SVR_GROUP,SIEGE_START_DATE,SIEGE_END_DATE,CAST(GETDATE() AS date)
 FROM dbo.MuCastle_DATA WITH(HOLDLOCK)
'@
 $r=$q.ExecuteReader()
 try{
  if(!$r.Read()){throw 'Grupo de castelo ausente.'}
  $grupo=[int16]$r[0];$inicio=$r.GetDateTime(1);$fim=$r.GetDateTime(2);$hoje=$r.GetDateTime(3)
  if($r.Read() -or $grupo -ne 0){throw 'Confirme os grupos de mapa.'}
 }finally{$r.Close()}
 if($hoje -ge $inicio.Date -and $hoje -lt $fim.Date){'Ciclo vigente até '+$fim.ToString('dd/MM/yyyy');return}
 if($hoje -lt $inicio.Date -or ($fim.Date-$inicio.Date).Days -ne 7){throw 'Datas inconsistentes ou ciclo futuro.'}
 $de=$hoje.AddDays(-(([int]$hoje.DayOfWeek+6)%7))
 $ate=$de.AddDays(7)
 if($de -lt $fim.Date){throw 'O ciclo proposto sobrepõe o anterior.'}
 "Grupo $grupo. Fim anterior $($fim.ToString('dd/MM/yyyy')). Novo ciclo de $($de.ToString('dd/MM/yyyy')) a $($ate.ToString('dd/MM/yyyy')) (fim exclusivo)."
 if(!$Aplicar){return}
 $q.CommandText=@'
 SELECT CASE WHEN
     HASHBYTES('SHA2_256',OBJECT_DEFINITION(OBJECT_ID('dbo.WZ_CS_ModifyCastleSchedule')))=0x7184A2938B87136CFEA4650955C16178A93E1229A5DF0E9F5473A9C9924000B9
 AND NOT EXISTS(SELECT 1 FROM sys.triggers WHERE parent_id=OBJECT_ID('dbo.MuCastle_DATA') AND is_disabled=0)
 AND EXISTS(SELECT 1 FROM dbo.MuCastle_DATA WITH(UPDLOCK,HOLDLOCK)
      WHERE MAP_SVR_GROUP=0 AND SIEGE_GUILDLIST_SETTED=0 AND SIEGE_ENDED=0
      AND CASTLE_OCCUPY=0 AND ISNULL(OWNER_GUILD,'')='' AND MONEY=0 AND TAX_RATE_CHAOS=0 AND TAX_RATE_STORE=0 AND TAX_HUNT_ZONE=0)
 AND NOT EXISTS(SELECT 1 FROM dbo.MuCastle_REG_SIEGE)
 AND NOT EXISTS(SELECT 1 FROM dbo.MuCastle_SIEGE_GUILDLIST)
 AND NOT EXISTS(SELECT 1 FROM dbo.MEMB_STAT WHERE ISNULL(ConnectStat,1)<>0)
 AND NOT EXISTS(SELECT 1 FROM dbo.RestoreOffline)
 AND NOT EXISTS(SELECT 1 FROM dbo.PersonalShopRenewalList WHERE ISNULL([Status],1)<>0)
 THEN 1 ELSE 0 END
'@
 if([int]$q.ExecuteScalar() -ne 1){throw 'Reveja ocupação, inscrições e a rotina nativa de datas.'}
 Assert-CasteloVazio
 $q.CommandText='EXEC dbo.WZ_CS_ModifyCastleSchedule @grupo,@de,@ate'
 $q.Parameters.Add('@grupo',[Data.SqlDbType]::SmallInt).Value=$grupo
 $q.Parameters.Add('@de',[Data.SqlDbType]::VarChar,18).Value=$de.ToString('yyyy-MM-dd')
 $q.Parameters.Add('@ate',[Data.SqlDbType]::VarChar,18).Value=$ate.ToString('yyyy-MM-dd')
 if([int]$q.ExecuteScalar() -ne 1){throw 'Alteração recusada pelo SQL.'}
 $q.CommandText='SELECT COUNT(*) FROM dbo.MuCastle_DATA WHERE MAP_SVR_GROUP=@grupo AND SIEGE_START_DATE=CONVERT(datetime,@de,20) AND SIEGE_END_DATE=CONVERT(datetime,@ate,20)'
 if([int]$q.ExecuteScalar() -ne 1){throw 'O SQL não confirmou as datas.'}
 Assert-CasteloVazio
 $tx.Commit()
 'Datas do castelo atualizadas pela rotina nativa. Nenhuma operação em contas.'
}finally{
 if($tx){$tx.Dispose()}
 $cn.Dispose()
}
