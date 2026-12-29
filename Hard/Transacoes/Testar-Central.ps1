#requires -Version 5.1
# O único acesso ao banco do jogo lê a definição do procedimento nativo de entrega.
# Todo dado de ensaio vive em tabelas locais de uma sessão tempdb.
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root=Split-Path -Parent $PSScriptRoot
function Read-CentralTexto([string]$arquivo){[IO.File]::ReadAllText((Join-Path $PSScriptRoot $arquivo))}
function ConvertTo-CentralTemporario([string]$sql){
    $sql=$sql.Replace("DB_NAME()<>N'MuOnline'","DB_NAME()<>N'tempdb'").Replace('dbo.[Character]','#Character').Replace('dbo.','#')
    if($sql -match '(?i)\bdbo\.|MuOnline|\bUSE\s+\w+'){throw 'Referência externa ao laboratório.'}
    return $sql
}
$estrutura=Read-CentralTexto 'Central.Estrutura.sql'
$estrutura=ConvertTo-CentralTemporario ($estrutura.Substring($estrutura.IndexOf('-- Apenas a estrutura')).Split(@("COMMIT;"),[StringSplitOptions]::None)[0])
$sql=ConvertTo-CentralTemporario (Read-CentralTexto 'Central.Movimento.sql')
$leitura=ConvertTo-CentralTemporario (Read-CentralTexto 'Central.Consulta.sql')
$fila=ConvertTo-CentralTemporario (Read-CentralTexto 'Central.Fila.sql')
$base=@'
SET NOCOUNT ON;
IF DB_NAME()<>N'tempdb' OR ISNULL(CONVERT(nvarchar(40),CONNECTIONPROPERTY('net_transport')),N'')<>N'Shared memory' THROW 52290,'Exige tempdb local.',1;
CREATE TABLE #MEMB_INFO(memb_guid int,memb___id varchar(10),bloc_code char(1));
CREATE TABLE #MEMB_STAT(memb___id varchar(10),ConnectStat tinyint,DisConnectTM datetime,HWID varchar(10));
CREATE TABLE #RestoreOffline(Account varchar(10));
CREATE TABLE #PersonalShopRenewalList(Account varchar(10),AccountIndex bigint,Status int);
CREATE TABLE #CashShopData(AccountID varchar(10),GoblinPoint int);
CREATE TABLE #warehouse(AccountID varchar(10),AccountIndex bigint,Money int,pw smallint);
CREATE TABLE #AccountCharacter(Id varchar(10), AccountIndex bigint,CharacterIndex_1 bigint,CharacterIndex_2 bigint,CharacterIndex_3 bigint,
 CharacterIndex_4 bigint,CharacterIndex_5 bigint,CharacterIndex_6 bigint,CharacterIndex_7 bigint,CharacterIndex_8 bigint,CharacterIndex_9 bigint,CharacterIndex_10 bigint);
CREATE TABLE #Character(AccountID varchar(10),Name varchar(10),CharacterIndex bigint,CtlCode int,ResetCount int,Class int,
 MapNumber int,MapPosX int,MapPosY int,cLevel int,Money int,Experience int,LevelUpPoint int,Strength int,Dexterity int,Vitality int,Energy int,
 Leadership int,FruitPoint int,FruitAddPoint int,FruitSubPoint int,Inventory varbinary(5975),MagicList varbinary(246),Quest varbinary(50));
CREATE TABLE #MasterSkillTree(Name varchar(10),CharacterIndex bigint,MasterLevel int,MasterExperience bigint,MasterSkill varbinary(360),MasterPoint int);
CREATE TABLE #EnhanceSkillTree(Name varchar(10),CharacterIndex bigint,EnhanceSkill varbinary(480),EnhanceSkillPassive varbinary(160),EnhancePoint int);
CREATE TABLE #GremoryCase(Account varchar(10),Name varchar(10),AccountIndex bigint,CharacterIndex bigint,StorageType int,RewardSource smallint,
 ItemGUID int, AuthCode int,ItemID int,ItemPeriodicTime int,ItemInfo varbinary(25),ReceiveDate bigint,ExpireDate bigint);
INSERT #MEMB_INFO VALUES(1,'LabA','0'),(2,'LabB','0'),(3,'LabC','0');
INSERT #MEMB_STAT SELECT memb___id,0,DATEADD(minute,-6,GETDATE()),memb___id FROM #MEMB_INFO;
INSERT #warehouse SELECT memb___id,10*memb_guid,100000,0 FROM #MEMB_INFO;
INSERT #CashShopData SELECT memb___id,0 FROM #MEMB_INFO;
INSERT #AccountCharacter(Id,AccountIndex,CharacterIndex_1) SELECT memb___id,memb_guid*10,memb_guid*100 FROM #MEMB_INFO;
INSERT #Character SELECT Id,RIGHT(Id,1)+'Mage',CharacterIndex_1,0,0,4,0,123,123,400,1000017,400,5,100,100,100,100,0,0,0,0,0x11,0x22,0x33 FROM #AccountCharacter;
INSERT #MasterSkillTree SELECT Name,CharacterIndex,1300,9000000000,0x44,0 FROM #Character;
INSERT #EnhanceSkillTree SELECT Name,CharacterIndex,0x55,0x66,0 FROM #Character;
DECLARE @i int=1;
WHILE @i<=12
BEGIN
 INSERT #GremoryCase VALUES('LabA','AMage',10,100,2,1,@i,@i,7181,0,CONVERT(binary(25),@i),100,0);
 SET @i+=1;
END;
'@
$cs='Data Source=lpc:(local);Initial Catalog=tempdb;Integrated Security=SSPI;Pooling=False;Connect Timeout=6;Application Name=MU B9 Central isolada'
$cn=[Data.SqlClient.SqlConnection]::new($cs)
$script:aceitos=0;$script:recusas=0
function Invoke-EnsaioSql([string]$texto){
    $q=$cn.CreateCommand()
    try{$q.CommandText=$texto;$q.CommandTimeout=10;$q.ExecuteScalar()}finally{$q.Dispose()}
}
function Assert-Ensaio([string]$condicao){
    if((Invoke-EnsaioSql "SELECT IIF(($condicao),1,0)") -ne 1){throw "Falha na verificação $condicao"}
}
function Invoke-CentralLab {
 param([string]$Acao,[string]$Usuario='LabA',[string]$Alvo='',[int]$Num=0,[string]$Tipo='',
       [object]$Id,[string]$Rotulo='',[switch]$Admin,[switch]$Interno,[int]$Erro=0,[Guid]$Chave=[Guid]::NewGuid(),[switch]$Falhar)
 $q=$cn.CreateCommand()
 try{
    $q.CommandText=$sql
    if($Falhar){$q.CommandText=$sql.Replace('COMMIT;'+[char]13+[char]10+'SELECT @desc;', "THROW 52499,'Falha induzida.',1;").Replace('COMMIT;'+[char]10+'SELECT @desc;', "THROW 52499,'Falha induzida.',1;")}
    foreach($k in $arquivos.Keys){$q.Parameters.Add("@$k",[Data.SqlDbType]::NVarChar,-1).Value=$arquivos[$k]}
    $q.Parameters.Add('@id',[Data.SqlDbType]::UniqueIdentifier).Value=$(if($Id){[guid]$Id}else{[DBNull]::Value})
    $q.Parameters.Add('@chave',[Data.SqlDbType]::UniqueIdentifier).Value=$Chave
    foreach($kv in @{acao=$Acao;u=$Usuario;alvo=$Alvo;num=$Num;tipo=$Tipo;rotulo=$Rotulo;admin=[bool]$Admin;interno=[bool]$Interno;horas=24}.GetEnumerator()){
      [void]$q.Parameters.AddWithValue('@'+$kv.Key,$kv.Value)
    }
    try{$msg=$q.ExecuteScalar()}
    catch{
        $ex=$_.Exception.GetBaseException()
        if($ex -isnot [Data.SqlClient.SqlException] -or $ex.Number -ne $Erro){throw}
        if((Invoke-EnsaioSql 'SELECT @@TRANCOUNT') -ne 0){throw 'Transação de teste ficou aberta.'}
        $script:recusas++
        return
    }
    if($Erro -or !$msg){throw "Ação $Acao não produziu o resultado esperado ($Erro)."}
    $script:aceitos++
    $Chave
 }finally{$q.Dispose()}
}
$arquivos=@{regras=[IO.File]::ReadAllText("$root\regras.json");classes=[IO.File]::ReadAllText("$root\Nucleo\classes.json");limites=Read-CentralTexto 'limites.json'}
try{
 $cn.Open()
 $origem=Invoke-EnsaioSql "SELECT definition FROM MuOnline.sys.sql_modules WHERE object_id=OBJECT_ID(N'MuOnline.dbo.GremoryCaseAddItem') AND HASHBYTES('SHA2_256',definition)=0x147BB7F9FD986864109AA987E277730268CDE9979E4331BA5C924B65C4BC37AF"
 if(!$origem){throw 'A definição do Gremory mudou. Revise o procedimento antes de usar.'}
 $local=$origem.Replace('[dbo].[GremoryCaseAddItem]','#GremoryCaseAddItem') -replace '\bGremoryCase\b','#GremoryCase'
 if($local -match 'dbo|(?<!#)\bGremoryCase\b'){throw 'Fora do escopo de teste.'}
 [void](Invoke-EnsaioSql $base)
 [void](Invoke-EnsaioSql $estrutura)
 [void](Invoke-EnsaioSql $local)
 # O corpo original foi conferido pelo hash antes da substituição dos nomes por tabelas temporárias.
 $sql=$sql.Replace("OBJECT_DEFINITION(OBJECT_ID('#GremoryCaseAddItem'))","@procedimento")
 $arquivos['procedimento']=$origem
 $outra=[Data.SqlClient.SqlConnection]::new($cs)
 try{
   $outra.Open()
   $bloqueio=$outra.CreateCommand()
   $bloqueio.CommandText="BEGIN TRANSACTION; DECLARE @r int;EXEC @r=sys.sp_getapplock @Resource=N'MU.B9.Central.v1',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=1000;SELECT @r"
   if($bloqueio.ExecuteScalar() -lt 0){throw 'Falha ao criar contenção.'}
   Invoke-CentralLab programar -Alvo AMage -Tipo auto -Num 1000000 -Erro 52401
   Assert-Ensaio "NOT EXISTS(SELECT 1 FROM #B9CentralPedido)"
   $bloqueio.CommandText='ROLLBACK;'
   [void]$bloqueio.ExecuteNonQuery()
 }finally{$outra.Dispose()}
 $programa=Invoke-CentralLab programar -Alvo AMage -Tipo auto -Num 1000000
 Invoke-CentralLab executar -Id $programa -Alvo AMage -Interno -Erro 52423
 [void](Invoke-CentralLab validarreset -Alvo AMage -Admin -Interno -Rotulo 'Laboratorio' -Num 3)
 [void](Invoke-EnsaioSql "UPDATE #MEMB_STAT SET ConnectStat=1 WHERE memb___id='LabA'")
 Invoke-CentralLab executar -Id $programa -Alvo AMage -Interno -Erro 52413
 [void](Invoke-EnsaioSql "UPDATE #MEMB_STAT SET ConnectStat=0;UPDATE #Character SET Inventory=0x88 WHERE Name='AMage'")
 Invoke-CentralLab executar -Id $programa -Alvo AMage -Interno -Erro 52423
 [void](Invoke-EnsaioSql "UPDATE #Character SET Inventory=0x11")
 Assert-Ensaio "EXISTS(SELECT 1 FROM #B9CentralReset WHERE Modo='auto')"
 foreach($bloqueado in @(
   "UPDATE #MEMB_STAT SET ConnectStat=1 WHERE memb___id='LabA'",
   "UPDATE #MEMB_STAT SET ConnectStat=0,DisConnectTM=GETDATE() WHERE memb___id='LabA'",
   "UPDATE #MEMB_STAT SET DisConnectTM=DATEADD(minute,-3,GETDATE()) WHERE memb___id='LabA';INSERT #RestoreOffline VALUES('LabA')",
   "UPDATE #RestoreOffline SET Account='LabC';INSERT #PersonalShopRenewalList VALUES('LabA',10,1)"
 )){
   [void](Invoke-EnsaioSql $bloqueado)
   if(Invoke-EnsaioSql $fila){throw 'Fila selecionou conta ocupada.'}
 }
 [void](Invoke-EnsaioSql "UPDATE #PersonalShopRenewalList SET Status=0;UPDATE #RestoreOffline SET Account='Inativo'")
 $agendado=Invoke-EnsaioSql $fila
 if($agendado -ne 'LabA'){throw 'O agendador não encontrou a conta.'}
 Invoke-CentralLab executar -Id $programa -Alvo AMage -Interno -Falhar -Erro 52499
 Assert-Ensaio "EXISTS(SELECT 1 FROM #Character WHERE Name='AMage' AND Money=1000017 AND cLevel=400 AND ResetCount=0)"
 $reset=Invoke-CentralLab executar -Id $programa -Alvo AMage -Interno
 [void](Invoke-CentralLab executar -Id $programa -Alvo AMage -Interno -Chave $reset)
 Assert-Ensaio "EXISTS(SELECT 1 FROM #Character c JOIN #MasterSkillTree t ON c.Name=t.Name WHERE c.Name='AMage' AND Money=17 AND ResetCount=1 AND cLevel=1 AND t.MasterLevel=0 AND LevelUpPoint=503 AND c.Inventory=0x11 AND t.MasterSkill=0x44)"
 [void](Invoke-CentralLab desativar -Id $reset -Alvo AMage)
 # Nonos e décimos resets custam o mesmo. O 11º exige revalidação do teto.
 [void](Invoke-EnsaioSql "UPDATE #Character SET ResetCount=8,Money=7000000 WHERE Name='BMage'")
 $auto=Invoke-CentralLab programar -Usuario LabB -Alvo BMage -Tipo auto -Num 1000000
 [void](Invoke-CentralLab validarreset -Usuario LabB -Alvo BMage -Admin -Interno -Rotulo 'Laboratorio' -Num 0)
 foreach($contador in 9,10){
   $auto=Invoke-CentralLab executar -Usuario LabB -Alvo BMage -Id $auto -Interno
   Assert-Ensaio "EXISTS(SELECT 1 FROM #Character WHERE Name='BMage' AND ResetCount=$contador AND cLevel=1 AND LevelUpPoint=$contador*500)"
   [void](Invoke-EnsaioSql "UPDATE #Character SET cLevel=400 WHERE Name='BMage';UPDATE #MasterSkillTree SET MasterLevel=1300 WHERE Name='BMage'")
 }
 Invoke-CentralLab executar -Usuario LabB -Alvo BMage -Id $auto -Interno -Erro 52422
 Assert-Ensaio "EXISTS(SELECT 1 FROM #Character WHERE Name='BMage' AND Money=5000000 AND ResetCount=10 AND cLevel=400)"
 $unico=Invoke-CentralLab programar -Usuario LabB -Alvo BMage -Tipo manual -Num 5000000 -Id $auto
 [void](Invoke-CentralLab executar -Usuario LabB -Alvo BMage -Id $unico -Interno)
 Assert-Ensaio "EXISTS(SELECT 1 FROM #B9CentralReset WHERE Nome='BMage' AND Modo='parado' AND Base=11) AND EXISTS(SELECT 1 FROM #Character WHERE Name='BMage' AND Money=0 AND ResetCount=11)"

 Invoke-CentralLab premiar -Alvo BMage -Tipo evento -Num 89 -Rotulo 'edicao1' -Erro 52430
 $premio=Invoke-CentralLab premiar -Admin -Alvo BMage -Tipo evento -Num 89 -Rotulo 'edicao1'
 Invoke-CentralLab premiar -Admin -Alvo BMage -Tipo evento -Num 89 -Rotulo 'edicao1' -Erro 52431
 Invoke-CentralLab resgatar -Usuario LabC -Id $premio -Erro 52432
 [void](Invoke-CentralLab resgatar -Usuario LabB -Id $premio)
 Invoke-CentralLab resgatar -Usuario LabB -Id $premio -Erro 52432
 Assert-Ensaio "(SELECT SUM(GoblinPoint) FROM #CashShopData)=89"
 $vencido=Invoke-CentralLab premiar -Admin -Alvo BMage -Tipo boss -Num 1 -Rotulo 'edicao2'
 [void](Invoke-EnsaioSql "UPDATE #B9CentralPremio SET Emissao=DATEADD(day,-8,SYSUTCDATETIME()),Validade=DATEADD(day,-1,SYSUTCDATETIME()) WHERE Premio='$vencido'")
 Invoke-CentralLab resgatar -Usuario LabB -Id $vencido -Erro 52432
 $lotes=@(foreach($i in 1..12){
    $ok=Invoke-CentralLab validaritem -Alvo AMage -Admin -Interno -Num $i -Tipo 'Bless' -Rotulo 'Laboratorio'
    Invoke-CentralLab depositar -Alvo AMage -Id $ok
 })
 Invoke-CentralLab depositar -Alvo AMage -Id $ok -Erro 52437
 Assert-Ensaio "(SELECT COUNT(*) FROM #GremoryCase)=0 AND (SELECT COUNT(*) FROM #B9CentralBem)=12"
 $pacote=Invoke-CentralLab agrupar -Num 10 -Id $lotes[0]
 $oferta=Invoke-CentralLab anunciar -Id $pacote -Num 1000 -Tipo direta
 Invoke-CentralLab desfazer -Id $pacote -Erro 52440
 Invoke-CentralLab comprar -Usuario LabB -Id $oferta -Num 99 -Erro 52411
 Invoke-CentralLab comprar -Usuario LabB -Id $oferta -Num 1000 -Falhar -Erro 52499
 Assert-Ensaio "(SELECT SUM(Money) FROM #warehouse)=300000"
 [void](Invoke-CentralLab comprar -Usuario LabB -Id $oferta -Num 1000)
 Invoke-CentralLab comprar -Usuario LabC -Id $oferta -Num 1000 -Erro 52407
 [void](Invoke-CentralLab desfazer -Usuario LabB -Id $pacote)
 $avulso=Invoke-EnsaioSql "SELECT TOP(1) Lote FROM #B9CentralLote WHERE Conta=20 AND Estado='banco'"
 [void](Invoke-CentralLab transferir -Usuario LabB -Alvo CMage -Id $avulso)
 [void](Invoke-EnsaioSql "INSERT #GremoryCase(AccountIndex) SELECT TOP(50) 30 FROM #B9CentralBem a CROSS JOIN #B9CentralBem b")
 Invoke-CentralLab sacar -Usuario LabC -Alvo CMage -Id $avulso -Erro 52447
 Assert-Ensaio "(SELECT COUNT(*) FROM #GremoryCase)=50"
 [void](Invoke-EnsaioSql "DELETE FROM #GremoryCase WHERE AccountIndex=30")
 [void](Invoke-CentralLab sacar -Usuario LabC -Alvo CMage -Id $avulso)
 Invoke-CentralLab sacar -Usuario LabC -Alvo CMage -Id $avulso -Erro 52440
 Assert-Ensaio "(SELECT COUNT(*) FROM #GremoryCase WHERE AccountIndex=30 AND ItemID=7181)=1 AND (SELECT COUNT(*) FROM #B9CentralBem WHERE Retirada IS NULL)=11"
 $retorno=[Guid](Invoke-EnsaioSql "SELECT Codigo FROM #B9CentralLaudo WHERE Conta=30 AND Tipo='item' AND Usado IS NULL")
 $novo=Invoke-CentralLab depositar -Usuario LabC -Alvo CMage -Id $retorno
 Invoke-CentralLab depositar -Usuario LabC -Alvo CMage -Id $retorno -Erro 52437
 [void](Invoke-CentralLab sacar -Usuario LabC -Alvo CMage -Id $novo)
 $leilao=Invoke-CentralLab anunciar -Id $lotes[10] -Num 500 -Tipo leilao
 [void](Invoke-CentralLab lance -Usuario LabB -Id $leilao -Num 600)
 Invoke-CentralLab cancelar -Id $leilao -Erro 52410
 Invoke-CentralLab lance -Usuario LabC -Id $leilao -Num 500 -Erro 52411
 [void](Invoke-EnsaioSql "INSERT #RestoreOffline VALUES('LabB')")
 Invoke-CentralLab lance -Usuario LabC -Id $leilao -Num 800 -Erro 52413
 [void](Invoke-EnsaioSql "DELETE FROM #RestoreOffline;INSERT #PersonalShopRenewalList VALUES('LabC',30,1)")
 Invoke-CentralLab lance -Usuario LabC -Id $leilao -Num 800 -Erro 52413
 [void](Invoke-EnsaioSql "DELETE FROM #PersonalShopRenewalList")
 [void](Invoke-CentralLab lance -Usuario LabC -Id $leilao -Num 800)
 Assert-Ensaio "(SELECT Money FROM #warehouse WHERE AccountIndex=20)=99000"
 [void](Invoke-EnsaioSql "UPDATE #B9CentralOferta SET Criada=DATEADD(hour,-2,SYSUTCDATETIME()),Fim=DATEADD(hour,-1,SYSUTCDATETIME()) WHERE Oferta='$leilao'")
 [void](Invoke-CentralLab fechar -Interno -Id $leilao)
 $semLance=Invoke-CentralLab anunciar -Id $lotes[11] -Num 200 -Tipo leilao
 [void](Invoke-EnsaioSql "UPDATE #MEMB_STAT SET ConnectStat=1 WHERE memb___id='LabA'")
 [void](Invoke-CentralLab cancelar -Id $semLance)
 [void](Invoke-EnsaioSql "UPDATE #MEMB_STAT SET ConnectStat=0 WHERE memb___id='LabA'")
 Assert-Ensaio "(SELECT SUM(Money) FROM #warehouse)=299930 AND (SELECT SUM(Taxa) FROM #B9CentralPedido)=70"
 $cmd=$cn.CreateCommand();$cmd.CommandText=$leitura
 $cmd.Parameters.Add('@regras',[Data.SqlDbType]::NVarChar,-1).Value=$arquivos.regras
 $cmd.Parameters.Add('@u',[Data.SqlDbType]::VarChar,10).Value='LabB'
 $reader=$cmd.ExecuteReader();$totais=@()
 try{do{$i=0;while($reader.Read()){$i++};$totais+=$i}while($reader.NextResult())}finally{$reader.Dispose();$cmd.Dispose()}
 if($totais.Count -ne 8 -or $totais[0] -ne 1 -or $totais[1] -ne 2 -or $totais[2] -ne 9 -or $totais[6] -ne 2){throw "Visão do titular divergente. $totais"}
 # Agendamento e execução com os mesmos lotes do portal e fichas sintéticas.
 # O sufixo de classe é sentinela de preservação, não uma codificação de evolução.
 $catalogo=$arquivos.classes|ConvertFrom-Json
 if($catalogo.Count -ne 15 -or @($catalogo.id|Sort-Object -Unique).Count -ne 15){throw 'Revisar catálogo.'}
 foreach($cl in $catalogo){
    $i=[int]$cl.id
    if($i -notin 0..14 -or $cl.classeBD -ne 16*$i -or $cl.evolucoes[-1].id -ne 5){throw 'Família inválida.'}
    $cod=[int]$cl.classeBD+4
    $a=1000+$i;$n=5000+$i;$u="Conta$i";$nome="Teste$i"
    $iniciais=@([int]$cl.forca,[int]$cl.agilidade,[int]$cl.vitalidade,[int]$cl.energia,[int]$cl.comando)
    [void](Invoke-EnsaioSql @"
INSERT #MEMB_INFO VALUES($a,'$u','0');
INSERT #MEMB_STAT VALUES('$u',0,DATEADD(minute,-6,GETDATE()),'$u');
INSERT #AccountCharacter(Id,AccountIndex,CharacterIndex_1) VALUES('$u',$a,$n);
INSERT #Character VALUES('$u','$nome',$n,0,0,$cod,6,67,76,400,2000025,999,123,300,310,320,330,340,7,9,2,
 CONVERT(binary(5975),REPLICATE('A',5975)),CONVERT(binary(246),REPLICATE('B',246)),CONVERT(binary(50),REPLICATE('C',50)));
INSERT #MasterSkillTree VALUES('$nome',$n,1300,9000000000,CONVERT(binary(360),REPLICATE('D',360)),13);
INSERT #EnhanceSkillTree VALUES('$nome',$n,CONVERT(binary(480),REPLICATE('E',480)),CONVERT(binary(160),REPLICATE('F',160)),17);
"@)
    $p=Invoke-CentralLab programar -Usuario $u -Alvo $nome -Tipo manual -Num 1000000
    [void](Invoke-CentralLab validarreset -Usuario $u -Alvo $nome -Interno -Admin -Num 7 -Rotulo 'Teste isolado')
    [void](Invoke-EnsaioSql "UPDATE #MasterSkillTree SET MasterLevel=1299 WHERE CharacterIndex=$n")
    Invoke-CentralLab executar -Usuario $u -Alvo $nome -Id $p -Interno -Erro 52418
    [void](Invoke-EnsaioSql "UPDATE #MasterSkillTree SET MasterLevel=1300 WHERE CharacterIndex=$n")
    foreach($vez in 1,2){
       if($vez -eq 2){
          [void](Invoke-EnsaioSql "UPDATE #Character SET cLevel=400 WHERE CharacterIndex=$n;UPDATE #MasterSkillTree SET MasterLevel=1300 WHERE CharacterIndex=$n")
          $p=Invoke-CentralLab programar -Usuario $u -Alvo $nome -Tipo auto -Num 1000000 -Id $fim
          [void](Invoke-EnsaioSql "UPDATE #MEMB_STAT SET ConnectStat=1 WHERE memb___id='$u'")
          Invoke-CentralLab executar -Usuario $u -Alvo $nome -Id $p -Interno -Erro 52413
          [void](Invoke-EnsaioSql "UPDATE #MEMB_STAT SET ConnectStat=0,DisConnectTM=GETDATE() WHERE memb___id='$u'")
          Invoke-CentralLab executar -Usuario $u -Alvo $nome -Id $p -Interno -Erro 52413
          [void](Invoke-EnsaioSql "UPDATE #MEMB_STAT SET DisConnectTM=DATEADD(minute,-3,GETDATE()) WHERE memb___id='$u'")
       }
       if((Invoke-EnsaioSql $fila) -ne $u){throw "Fila de reset divergente em $nome"}
       $fim=Invoke-CentralLab executar -Usuario $u -Alvo $nome -Id $p -Interno
       [void](Invoke-CentralLab executar -Usuario $u -Alvo $nome -Id $p -Interno -Chave $fim)
       $modo=if($vez -eq 1){'parado'}else{'auto'}
       Assert-Ensaio @"
EXISTS(SELECT 1 FROM #Character c JOIN #MasterSkillTree m ON m.CharacterIndex=c.CharacterIndex
 JOIN #EnhanceSkillTree h ON h.CharacterIndex=c.CharacterIndex JOIN #B9CentralReset r ON r.Personagem=c.CharacterIndex
 WHERE c.CharacterIndex=$n AND c.AccountID='$u' AND c.Name='$nome' AND c.Class=$cod AND c.MapNumber=6 AND MapPosX=67 AND MapPosY=76
 AND r.Modo='$modo' AND r.Base=$vez AND ResetCount=$vez AND Money=2000025-$vez*1000000 AND cLevel=1 AND Experience=0
 AND MasterLevel=0 AND MasterExperience=0 AND LevelUpPoint=$vez*500+7 AND Strength=$($iniciais[0]) AND Dexterity=$($iniciais[1])
 AND Vitality=$($iniciais[2]) AND Energy=$($iniciais[3]) AND Leadership=$($iniciais[4]) AND FruitPoint=7 AND FruitAddPoint=9 AND FruitSubPoint=2
 AND Inventory=CONVERT(binary(5975),REPLICATE('A',5975)) AND DATALENGTH(Inventory)=5975
 AND MagicList=CONVERT(binary(246),REPLICATE('B',246)) AND Quest=CONVERT(binary(50),REPLICATE('C',50))
 AND MasterSkill=CONVERT(binary(360),REPLICATE('D',360)) AND MasterPoint=13
 AND EnhanceSkill=CONVERT(binary(480),REPLICATE('E',480)) AND EnhanceSkillPassive=CONVERT(binary(160),REPLICATE('F',160)) AND EnhancePoint=17)
"@
    }
 }
 '15 famílias. 15 manuais, 15 automáticos, reenvios, nível 1699 e reconexão. Equipamentos, magias, missões, árvores e pontos conferidos.'
 "Central em tempdb. $script:aceitos confirmações, $script:recusas recusas e reversões. GP 89, Zen 299930, taxas 70, 12 unidades preservadas."
}finally{$cn.Dispose()}
