# Teste isolado em tabelas temporarias. Nunca enviar nomes reais.
$ErrorActionPreference='Stop'
$src=[IO.File]::ReadAllText("$PSScriptRoot\..\..\Hard\Portal\Api.cs")
$sql=[regex]::Match($src,'(?s)const string DistribuirSql=@"(.*?)";').Groups[1].Value.Replace('dbo.[Character]','#Hero').Replace('dbo.',''+'#')
if(!$sql -or $sql.Contains('dbo.') -or !$sql.Contains('UPDATE #Hero SET')){throw 'Lote inesperado'}
$fixture=@"
SET NOCOUNT ON;
CREATE TABLE #AccountCharacter(Id varchar(10),AccountIndex bigint,CharacterIndex_1 bigint,CharacterIndex_2 bigint,CharacterIndex_3 bigint,CharacterIndex_4 bigint,CharacterIndex_5 bigint,CharacterIndex_6 bigint,CharacterIndex_7 bigint,CharacterIndex_8 bigint,CharacterIndex_9 bigint,CharacterIndex_10 bigint);
CREATE TABLE #MEMB_INFO(memb___id varchar(10),bloc_code char(1),AccountLevel int);
CREATE TABLE #MEMB_STAT(memb___id varchar(10),ConnectStat int,DisConnectTM datetime);
CREATE TABLE #RestoreOffline(Account varchar(10));
CREATE TABLE #PersonalShopRenewalList(Account varchar(10),AccountIndex bigint,Status int);
CREATE TABLE #Hero(AccountID varchar(10),CharacterIndex bigint,CtlCode int,Class tinyint,Strength int,Dexterity int,Vitality int,Energy int,Leadership int,LevelUpPoint int,Money int);
INSERT #AccountCharacter(Id,AccountIndex,CharacterIndex_1) VALUES ('fake',1,41);
INSERT #MEMB_INFO VALUES ('fake','0',0);
INSERT #MEMB_STAT VALUES ('fake',0,DATEADD(minute,-5,GETDATE()));
INSERT #Hero VALUES ('fake',41,0,0,20,30,40,60,0,100,1000000);
DECLARE @id bigint=41,@u varchar(10)='fake',@classe int=0,@f0 int=20,@d0 int=30,@v0 int=40,@e0 int=60,@l0 int=0,@f int=25,@d int=25,@v int=25,@e int=25,@l int=0,@total int=100,@custo int=41000,@livres int=100,@zen int=1000000;
"@
foreach($case in @('ok','replay','UPDATE #MEMB_STAT SET ConnectStat=1','UPDATE #MEMB_STAT SET DisConnectTM=GETDATE()','INSERT #RestoreOffline VALUES(''fake'')','INSERT #PersonalShopRenewalList VALUES(''fake'',1,1)','SET @id=40','SET @u=''other''','SET @l=1','SET @zen=0','SET @livres=99','UPDATE #Hero SET Strength=64999;SET @f0=64999','UPDATE #Hero SET CtlCode=1')){
 $db=New-Object System.Data.SqlClient.SqlConnection 'Server=lpc:.;Database=tempdb;Integrated Security=SSPI;Pooling=False;Connect Timeout=4'
 try{
  $db.Open()
  $cmd=$db.CreateCommand()
  $setup=if($case -in 'ok','replay'){''}else{$case+';'}
  $run=if($case -eq 'replay'){$sql+' '+$sql.Replace('@a ','@a2 ').Replace('@a=','@a2=').Replace('@a,','@a2,').Replace('=@a)','=@a2)')}else{$sql}
  $cmd.CommandText=$fixture+$setup+"BEGIN TRY $run END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK;IF ERROR_NUMBER() NOT IN(52901,52902,52903) THROW;SELECT -1;RETURN;END CATCH;SELECT COUNT(*) FROM #Hero WHERE Strength=45 AND Dexterity=55 AND Vitality=65 AND Energy=85 AND Leadership=0 AND LevelUpPoint=0 AND Money=959000;"
  $want=if($case -eq 'ok'){1}else{-1}
  if($cmd.ExecuteScalar() -ne $want){throw $case}
  "OK $case"
 }finally{$db.Dispose()}
}
