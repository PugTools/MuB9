-- Lote parametrizado de OperadorZen.ps1. O chamador controla a transacao.
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET LOCK_TIMEOUT 4000;
IF @@TRANCOUNT<>1 OR XACT_STATE()<>1
    THROW 51310,'Transacao externa ausente ou invalida.',1;
IF ISNULL(CONVERT(nvarchar(40),CONNECTIONPROPERTY('net_transport')),N'')<>N'Shared memory'
    THROW 51311,'Somente memoria compartilhada local.',1;

-- INICIO_ESQUEMA_LOCAL
IF DB_NAME()<>N'MuOnline' OR OBJECT_ID(N'dbo.B9ZenRecibo',N'U') IS NULL
    THROW 51312,'Recibos de Zen indisponiveis. A ferramenta nao instala o esquema.',1;
IF ISNULL(HAS_PERMS_BY_NAME(DB_NAME(),'DATABASE','VIEW DEFINITION'),0)<>1
    THROW 51313,'Nao foi possivel conferir a estrutura do banco.',1;
IF EXISTS (SELECT 1 FROM (VALUES (N'dbo.Character'),(N'dbo.warehouse'),(N'dbo.B9ZenRecibo'),
   (N'dbo.MEMB_INFO'),(N'dbo.AccountCharacter'),(N'dbo.AccountLockout'),(N'dbo.MEMB_STAT'),
   (N'dbo.RestoreOffline'),(N'dbo.PersonalShopRenewalList')) t(nome) WHERE OBJECT_ID(t.nome,N'U') IS NULL)
 OR EXISTS (SELECT 1 FROM sys.triggers WHERE is_disabled=0 AND parent_id IN
    (OBJECT_ID(N'dbo.Character'),OBJECT_ID(N'dbo.warehouse'),OBJECT_ID(N'dbo.B9ZenRecibo')))
 OR 2<>(SELECT COUNT(*) FROM sys.columns WHERE object_id IN
    (OBJECT_ID(N'dbo.Character'),OBJECT_ID(N'dbo.warehouse')) AND name=N'Money'
    AND user_type_id=TYPE_ID(N'int') AND is_computed=0)
 OR NOT EXISTS (SELECT 1 FROM sys.indexes i JOIN sys.index_columns k
    ON i.object_id=k.object_id AND i.index_id=k.index_id AND k.key_ordinal=1
    JOIN sys.columns c ON c.object_id=k.object_id AND c.column_id=k.column_id
    WHERE i.object_id=OBJECT_ID(N'dbo.B9ZenRecibo') AND i.is_primary_key=1 AND i.is_disabled=0
      AND c.name=N'Referencia' AND c.user_type_id=TYPE_ID(N'uniqueidentifier')
      AND NOT EXISTS (SELECT 1 FROM sys.index_columns z WHERE z.object_id=i.object_id
                      AND z.index_id=i.index_id AND z.key_ordinal>1))
    THROW 51314,'Estrutura, protecao de recibos ou gatilhos incompatíveis.',1;
-- FIM_ESQUEMA_LOCAL

DECLARE @operador nvarchar(128)=ORIGINAL_LOGIN();
IF @modo=2
BEGIN
    SELECT TOP (100) Referencia,CriadoUTC,Operador,Conta,Personagem,Sentido,Quantidade,
        MochilaAntes,BauAntes,MochilaDepois,BauDepois
    FROM [dbo].[B9ZenRecibo]
    WHERE Conta COLLATE Latin1_General_100_BIN2=@conta AND DATALENGTH(Conta)=DATALENGTH(@conta)
      AND (@ref IS NULL OR Referencia=@ref)
    ORDER BY CriadoUTC DESC,Referencia;
    RETURN;
END;
IF @modo NOT IN (0,1) OR @ref IS NULL OR @sentido NOT IN (1,2)
   OR @valor NOT BETWEEN 1 AND 999999999 OR @tetoM NOT BETWEEN 1 AND 999999999
   OR @tetoB NOT BETWEEN 1 AND 999999999
    THROW 51315,'Parametros invalidos.',1;

-- Trava da referencia antes dos saldos. Nenhuma repeticao altera a conta.
IF EXISTS (SELECT 1 FROM [dbo].[B9ZenRecibo] WITH (UPDLOCK,HOLDLOCK) WHERE Referencia=@ref)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM [dbo].[B9ZenRecibo] WHERE Referencia=@ref
        AND Operador COLLATE Latin1_General_100_BIN2=@operador
        AND Conta COLLATE Latin1_General_100_BIN2=@conta AND DATALENGTH(Conta)=DATALENGTH(@conta)
        AND Personagem COLLATE Latin1_General_100_BIN2=@nome AND DATALENGTH(Personagem)=DATALENGTH(@nome)
        AND Sentido=@sentido AND Quantidade=@valor)
        THROW 51316,'Referencia ja usada para outro pedido ou operador.',1;
    SELECT 'Repetido' AS Estado,* FROM [dbo].[B9ZenRecibo] WHERE Referencia=@ref;
    RETURN;
END;

-- Os bloqueios de intervalo cobrem tambem as tabelas de atividade vazias.
IF EXISTS (SELECT 1 FROM [dbo].[MEMB_STAT] WITH (UPDLOCK,HOLDLOCK) WHERE ConnectStat IS NULL OR ConnectStat<>0)
 OR EXISTS (SELECT 1 FROM [dbo].[RestoreOffline] WITH (UPDLOCK,HOLDLOCK))
 OR EXISTS (SELECT 1 FROM [dbo].[PersonalShopRenewalList] WITH (UPDLOCK,HOLDLOCK) WHERE [Status] IS NULL OR [Status]<>0)
    THROW 51317,'Sessao, rotina offline ou loja em estado ativo ou desconhecido.',1;

DECLARE @membro int,@ac bigint,@ci bigint,@m bigint,@b bigint,@novoM bigint,@novoB bigint;
IF 1<>(SELECT COUNT_BIG(*) FROM [dbo].[MEMB_INFO] WITH (UPDLOCK,HOLDLOCK) WHERE memb___id=@conta)
 OR 1<>(SELECT COUNT_BIG(*) FROM [dbo].[AccountCharacter] WITH (UPDLOCK,HOLDLOCK) WHERE Id=@conta)
 OR 1<>(SELECT COUNT_BIG(*) FROM [dbo].[Character] WITH (UPDLOCK,HOLDLOCK) WHERE Name=@nome)
 OR 1<>(SELECT COUNT_BIG(*) FROM [dbo].[warehouse] WITH (UPDLOCK,HOLDLOCK) WHERE AccountID=@conta)
    THROW 51318,'Conta, personagem ou bau ausente ou ambiguo.',1;

SELECT @membro=i.memb_guid,@ac=a.AccountIndex,@ci=c.CharacterIndex,
       @m=CONVERT(bigint,c.Money),@b=CONVERT(bigint,w.Money)
FROM [dbo].[MEMB_INFO] i WITH (UPDLOCK,HOLDLOCK)
JOIN [dbo].[AccountCharacter] a WITH (UPDLOCK,HOLDLOCK) ON a.Id=i.memb___id
JOIN [dbo].[Character] c WITH (UPDLOCK,HOLDLOCK) ON c.AccountID=a.Id
JOIN [dbo].[warehouse] w WITH (UPDLOCK,HOLDLOCK) ON w.AccountID=a.Id AND w.AccountIndex=a.AccountIndex
WHERE i.memb___id COLLATE Latin1_General_100_BIN2=@conta AND DATALENGTH(i.memb___id)=DATALENGTH(@conta)
 AND c.Name COLLATE Latin1_General_100_BIN2=@nome AND DATALENGTH(c.Name)=DATALENGTH(@nome)
 AND c.AccountID COLLATE Latin1_General_100_BIN2=@conta AND DATALENGTH(c.AccountID)=DATALENGTH(@conta)
 AND a.Id COLLATE Latin1_General_100_BIN2=@conta AND DATALENGTH(a.Id)=DATALENGTH(@conta)
 AND w.AccountID COLLATE Latin1_General_100_BIN2=@conta AND DATALENGTH(w.AccountID)=DATALENGTH(@conta)
 AND i.bloc_code='0' AND i.ctl1_code='0' AND c.CtlCode=0 AND w.pw=0
 AND i.memb_guid>0 AND a.AccountIndex>0 AND c.CharacterIndex>0;
IF @membro IS NULL OR @m IS NULL OR @b IS NULL
    THROW 51319,'Titularidade divergente, saldo desconhecido, conta especial ou bau protegido.',1;
IF EXISTS (SELECT 1 FROM [dbo].[AccountLockout] WITH (UPDLOCK,HOLDLOCK)
    WHERE ([Account]=@conta OR AccountIndex=@ac) AND
     ([State] IS NULL OR [State]<>0 OR Inventory IS NULL OR Inventory<>0 OR
      Warehouse IS NULL OR Warehouse<>0 OR Trade IS NULL OR Trade<>0 OR
      [Account] IS NULL OR [Account]<>@conta OR AccountIndex<>@ac))
    THROW 51320,'Restricao da conta ou do inventario.',1;

-- WZ_CreateCharacter preenche GameID. O indice auxiliar pode estar sem atribuicao.
DECLARE @slots int,@validos int;
SELECT @slots=COUNT(*),@validos=SUM(CASE WHEN a.AccountIndex=@ac AND a.Id=@conta
 AND s.nome COLLATE Latin1_General_100_BIN2=@nome AND DATALENGTH(s.nome)=DATALENGTH(@nome)
 AND (s.indice IN (-1,0) OR s.indice=@ci) THEN 1 ELSE 0 END)
FROM [dbo].[AccountCharacter] a WITH (UPDLOCK,HOLDLOCK)
CROSS APPLY (VALUES (a.GameID1,a.CharacterIndex_1),(a.GameID2,a.CharacterIndex_2),
 (a.GameID3,a.CharacterIndex_3),(a.GameID4,a.CharacterIndex_4),(a.GameID5,a.CharacterIndex_5),
 (a.GameID6,a.CharacterIndex_6),(a.GameID7,a.CharacterIndex_7),(a.GameID8,a.CharacterIndex_8),
 (a.GameID9,a.CharacterIndex_9),(a.GameID10,a.CharacterIndex_10)) s(nome,indice)
WHERE s.nome=@nome OR s.indice=@ci;
IF @slots<>1 OR ISNULL(@validos,0)<>1 THROW 51321,'Vinculo do personagem inconclusivo.',1;

SET @novoM=@m+CASE @sentido WHEN 1 THEN -@valor ELSE @valor END;
SET @novoB=@b+CASE @sentido WHEN 1 THEN @valor ELSE -@valor END;
IF @m NOT BETWEEN 0 AND @tetoM OR @b NOT BETWEEN 0 AND @tetoB
   OR @novoM NOT BETWEEN 0 AND @tetoM OR @novoB NOT BETWEEN 0 AND @tetoB
   OR @m+@b<>@novoM+@novoB
    THROW 51322,'Saldo insuficiente ou limite operacional ultrapassado.',1;
IF @modo=0
BEGIN
    SELECT 'Previa' AS Estado,@ref AS Referencia,@membro AS Membro,@ac AS AccountIndex,@ci AS CharacterIndex,
        @m AS MochilaAntes,@b AS BauAntes,@novoM AS MochilaDepois,@novoB AS BauDepois;
    RETURN;
END;
IF @preMembro IS NULL OR @preAc IS NULL OR @preCi IS NULL OR @preM IS NULL OR @preB IS NULL
   OR @preMembro<>@membro OR @preAc<>@ac OR @preCi<>@ci OR @preM<>@m OR @preB<>@b
    THROW 51323,'Dados alterados desde a autorizacao.',1;

UPDATE [dbo].[Character] SET Money=CONVERT(int,@novoM)
 WHERE CharacterIndex=@ci AND Name=@nome AND AccountID=@conta AND Money=@m;
IF @@ROWCOUNT<>1 THROW 51324,'Conflito ao atualizar a mochila.',1;
UPDATE [dbo].[warehouse] SET Money=CONVERT(int,@novoB)
 WHERE AccountIndex=@ac AND AccountID=@conta AND pw=0 AND Money=@b;
IF @@ROWCOUNT<>1 THROW 51325,'Conflito ao atualizar o bau.',1;
IF NOT EXISTS (SELECT 1 FROM [dbo].[Character] WHERE CharacterIndex=@ci AND Name=@nome AND AccountID=@conta AND Money=@novoM)
 OR NOT EXISTS (SELECT 1 FROM [dbo].[warehouse] WHERE AccountIndex=@ac AND AccountID=@conta AND Money=@novoB)
    THROW 51326,'Divergencia na conferencia dos saldos.',1;
INSERT INTO [dbo].[B9ZenRecibo] (Referencia,CriadoUTC,Operador,Conta,Personagem,Membro,AccountIndex,
    CharacterIndex,Sentido,Quantidade,MochilaAntes,BauAntes,MochilaDepois,BauDepois)
VALUES (@ref,SYSUTCDATETIME(),@operador,@conta,@nome,@membro,@ac,@ci,@sentido,@valor,@m,@b,@novoM,@novoB);
IF @@ROWCOUNT<>1 THROW 51327,'Falha no recibo.',1;
SELECT 'Confirmado' AS Estado,* FROM [dbo].[B9ZenRecibo] WHERE Referencia=@ref;
