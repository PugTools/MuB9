-- Opcional. Somente apos autorizacao especifica de instalacao em manutencao.
-- O operador de Zen nunca executa este arquivo contra a base do jogo.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME()<>N'MuOnline' OR ISNULL(CONVERT(nvarchar(40),CONNECTIONPROPERTY('net_transport')),N'')<>N'Shared memory'
    THROW 51300,'A instalacao exige a base local do jogo via memoria compartilhada.',1;
IF ISNULL(CONVERT(nvarchar(64),SESSION_CONTEXT(N'B9_RecibosZen')),N'')<>N'CRIAR APENAS RECIBOS'
    THROW 51301,'Instalacao desativada por padrao. Consulte docs/OPERADOR_ZEN.md.',1;
EXEC sys.sp_set_session_context @key=N'B9_RecibosZen',@value=NULL;
IF OBJECT_ID(N'dbo.B9ZenRecibo') IS NOT NULL THROW 51302,'Objeto ja existente. Nao substituir.',1;
IF EXISTS (SELECT 1 FROM dbo.MEMB_STAT WHERE ConnectStat IS NULL OR ConnectStat<>0)
    OR EXISTS (SELECT 1 FROM dbo.RestoreOffline)
    OR EXISTS (SELECT 1 FROM dbo.PersonalShopRenewalList WHERE [Status] IS NULL OR [Status]<>0)
    THROW 51303,'Ha atividade ou estado incerto.',1;

-- DDL_RECIBO
CREATE TABLE [dbo].[B9ZenRecibo] (
    Referencia uniqueidentifier NOT NULL PRIMARY KEY,
    CriadoUTC datetime2(3) NOT NULL,
    Operador nvarchar(128) NOT NULL,
    Conta varchar(10) NOT NULL,
    Personagem varchar(10) NOT NULL,
    Membro int NOT NULL CHECK (Membro>0),
    AccountIndex bigint NOT NULL CHECK (AccountIndex>0),
    CharacterIndex bigint NOT NULL CHECK (CharacterIndex>0),
    Sentido tinyint NOT NULL CHECK (Sentido IN (1,2)),
    Quantidade int NOT NULL CHECK (Quantidade BETWEEN 1 AND 999999999),
    MochilaAntes int NOT NULL CHECK (MochilaAntes BETWEEN 0 AND 999999999),
    BauAntes int NOT NULL CHECK (BauAntes BETWEEN 0 AND 999999999),
    MochilaDepois int NOT NULL CHECK (MochilaDepois BETWEEN 0 AND 999999999),
    BauDepois int NOT NULL CHECK (BauDepois BETWEEN 0 AND 999999999),
    CHECK (MochilaDepois-MochilaAntes=CASE Sentido WHEN 1 THEN -Quantidade ELSE Quantidade END),
    CHECK (MochilaDepois-MochilaAntes=BauAntes-BauDepois)
);
