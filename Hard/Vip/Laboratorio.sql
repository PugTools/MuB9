-- Objetos temporários para a conferência isolada das duas interfaces de VIP.
IF DB_NAME()<>N'tempdb' THROW 50000, 'Use somente uma conexão isolada com tempdb.', 1;
CREATE TABLE #MEMB_INFO(memb_guid int PRIMARY KEY,memb___id varchar(10),AccountLevel int,AccountExpireDate smalldatetime,bloc_code char(1),ctl1_code char(1));
CREATE TABLE #MEMB_STAT(memb___id varchar(10), ConnectStat tinyint);
CREATE TABLE #RestoreOffline(Account varchar(10));
CREATE TABLE #PersonalShopRenewalList(Account varchar(10),Status int);
INSERT INTO #MEMB_INFO VALUES (1,'amostra',0,GETDATE(),'0','0'),(2,'outra',0,GETDATE(),'1','0');
GO
CREATE PROCEDURE #WZ_GetAccountLevel @account varchar(10)
AS BEGIN
 SET NOCOUNT ON;
 SET XACT_ABORT ON;
 UPDATE #MEMB_INFO SET AccountLevel=0 WHERE memb___id=@account AND AccountLevel<>0 AND GETDATE()>AccountExpireDate;
 SELECT AccountLevel,AccountExpireDate FROM #MEMB_INFO WHERE memb___id=@account;
END
GO
CREATE PROCEDURE #WZ_SetAccountLevel @Account varchar(10), @AccountLevel int, @AccountExpireTime int
AS BEGIN
 SET NOCOUNT ON;
 SET XACT_ABORT ON;
 DECLARE @al int,@fim smalldatetime;
 SELECT @al=AccountLevel,@fim=AccountExpireDate FROM #MEMB_INFO WHERE memb___id=@Account;
 IF @al=@AccountLevel SET @fim=DATEADD(second,@AccountExpireTime,@fim);
 ELSE SET @fim=DATEADD(second,@AccountExpireTime,GETDATE());
 UPDATE #MEMB_INFO SET AccountLevel=@AccountLevel,AccountExpireDate=@fim WHERE memb___id=@Account;
END
