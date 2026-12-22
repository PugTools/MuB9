-- PROPOSTA SEM EXECUTOR. Fila-GP.ps1 não chama este arquivo nem abre transação.
-- Uma futura baixa exigiria autorização, homologação, transação serializável
-- externa e garantia de manutenção antes da transação e antes do COMMIT.
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET LOCK_TIMEOUT 5000;
IF @@TRANCOUNT<>1 OR XACT_STATE()<>1 OR ISNULL(@Fechado,0)<>1 OR @Atestado IS NULL
 OR DB_NAME()<>N'MuOnline'
 OR ISNULL(CONVERT(nvarchar(50),CONNECTIONPROPERTY('net_transport')),N'')<>N'Shared memory'
 OR ISNULL(CONVERT(int,SERVERPROPERTY('IsIntegratedSecurityOnly')),0)<>1
 OR ISNULL(HAS_PERMS_BY_NAME(NULL,NULL,'VIEW SERVER STATE'),0)<>1
 OR ISNULL(HAS_PERMS_BY_NAME(NULL,NULL,'VIEW SERVER PERFORMANCE STATE'),0)<>1
 THROW 52101, 'Sessao sem garantia de manutencao local.', 1;

DECLARE @trava int;
EXEC @trava=sys.sp_getapplock @Resource=N'B9.HardGP.Credito',
 @LockMode='Exclusive', @LockOwner='Transaction', @LockTimeout=5000;
IF @trava<0 THROW 52102, 'Nao foi possivel reservar a operacao.', 1;

IF EXISTS(SELECT 1 FROM sys.dm_exec_sessions
          WHERE session_id<>@@SPID AND is_user_process=1 AND database_id=DB_ID())
 OR EXISTS(SELECT 1 FROM dbo.MEMB_STAT WITH (TABLOCKX,HOLDLOCK) WHERE ISNULL(ConnectStat,1)<>0)
 OR EXISTS(SELECT 1 FROM dbo.RestoreOffline WITH (TABLOCKX,HOLDLOCK))
 THROW 52103, 'Sessao, loja ou estado offline impedem o credito.', 1;

IF EXISTS (SELECT 1 FROM dbo.HardGP_Recibo WITH (UPDLOCK,HOLDLOCK) WHERE Atestado=@Atestado)
BEGIN
 SELECT 'RECIBO_EXISTENTE' Resultado,Atestado,GP,SaldoAnterior,SaldoPosterior,PagoUTC
 FROM dbo.HardGP_Recibo WHERE Atestado=@Atestado;
 RETURN;
END;

DECLARE @agora datetime2(7)=SYSUTCDATETIME(), @origem int, @destino int,
 @po uniqueidentifier, @pd uniqueidentifier, @politica uniqueidentifier, @fato uniqueidentifier,
 @fonte varchar(20), @gp int, @meta int, @max int, @chave varchar(10), @convidado varchar(10),
 @avatar bigint, @data datetime2(7), @horas int, @resets int, @inicio datetime2(7),
 @antes int, @fim datetime2(7), @expira datetime2(7);

SELECT @origem=e.Origem,@destino=e.Destino,@po=e.PessoaOrigem,@pd=e.PessoaDestino,
 @politica=p.Id,@fato=e.Fato,@fonte=p.Fonte,@gp=p.GP,@meta=p.Meta,@max=p.LimiteConvites,
 @avatar=e.Personagem,@data=e.VinculoUTC,@horas=e.HorasAtivasAposVinculo,@resets=e.ResetsAposVinculo,
 @inicio=e.MomentoUTC,@fim=p.FimUTC,@expira=e.ExpiraUTC,@chave=d.LoginMU,@convidado=o.LoginMU
FROM dbo.HardGP_Atestado e WITH (UPDLOCK,HOLDLOCK)
JOIN dbo.HardGP_Politica p WITH (HOLDLOCK) ON p.Id=e.Politica AND p.Ativa=1
JOIN dbo.HardGP_Pessoa d WITH (HOLDLOCK) ON d.Membro=e.Destino AND d.Pessoa=e.PessoaDestino AND d.Ativa=1
JOIN dbo.HardGP_Pessoa o WITH (HOLDLOCK) ON o.Membro=e.Origem AND o.Pessoa=e.PessoaOrigem AND o.Ativa=1
WHERE e.Id=@Atestado AND e.Aprovado=1 AND p.InicioUTC<=e.MomentoUTC AND p.FimUTC>@agora
 AND e.EmitidoUTC<=@agora AND e.ExpiraUTC>@agora
 AND o.VerificadaUTC<=e.EmitidoUTC AND d.VerificadaUTC<=e.EmitidoUTC
 AND ((p.Fonte IN ('nivel-400','primeiro-reset') AND e.Origem=e.Destino AND e.VinculoUTC IS NULL)
  OR (p.Fonte='indicacao' AND e.Origem<>e.Destino AND e.PessoaOrigem<>e.PessoaDestino
   AND e.VinculoUTC>=p.InicioUTC AND e.SemProgressoAnterior=1
   AND e.HorasAtivasAposVinculo>=p.HorasMinimas AND e.ResetsAposVinculo>=p.Meta
   AND DATEDIFF_BIG(SECOND,e.VinculoUTC,e.MomentoUTC)>=CONVERT(bigint,e.HorasAtivasAposVinculo)*3600));

IF @@ROWCOUNT<>1 OR @gp IS NULL OR @gp<=0
 THROW 52104, 'Falta politica vigente, identidade ou comprovante valido.', 1;
IF @fonte='indicacao' AND
  (@VinculoUTC IS NULL OR @data IS NULL OR @VinculoUTC<>@data OR @OrigemPortal IS NULL OR
   @DestinoPortal IS NULL OR @OrigemPortal<>@origem OR @DestinoPortal<>@destino OR
   (SELECT COUNT_BIG(*) FROM dbo.HardGP_Recibo WITH (UPDLOCK,HOLDLOCK)
    WHERE Fonte='indicacao' AND PessoaDestino=@pd)>=@max)
 THROW 52105, 'Vinculo divergente ou limite por pessoa atingido.', 1;
IF EXISTS(SELECT 1 FROM dbo.HardGP_Recibo WITH (UPDLOCK,HOLDLOCK)
  WHERE Fonte=@fonte AND (Fato=@fato OR Origem=@origem OR PessoaOrigem=@po))
 THROW 52106, 'Fato ou pessoa ja premiada para esta origem.', 1;

IF (SELECT COUNT_BIG(*) FROM dbo.MEMB_INFO WITH (HOLDLOCK) WHERE memb_guid=@destino OR memb___id=@chave)<>1
 OR (SELECT COUNT_BIG(*) FROM dbo.MEMB_INFO WITH (HOLDLOCK) WHERE memb_guid=@origem OR memb___id=@convidado)<>1
 OR NOT EXISTS(
  SELECT 1 FROM dbo.MEMB_INFO d WITH (HOLDLOCK)
  JOIN dbo.MEMB_INFO o WITH (HOLDLOCK) ON o.memb_guid=@origem AND o.memb___id=@convidado
  WHERE d.memb_guid=@destino AND d.memb___id=@chave AND d.bloc_code='0' AND o.bloc_code='0'
    AND d.ctl1_code='0' AND o.ctl1_code='0'
    AND (@destino=@origem OR (d.memb___id<>o.memb___id AND
      (NULLIF(LTRIM(RTRIM(o.mail_addr)),'') IS NULL OR d.mail_addr IS NULL
       OR LOWER(LTRIM(RTRIM(o.mail_addr)))<>LOWER(LTRIM(RTRIM(d.mail_addr))))))
 )
 THROW 52107, 'Conta invalida ou vinculo ambiguo.', 1;
IF NOT EXISTS(SELECT 1 FROM dbo.[Character] c WITH (HOLDLOCK)
 WHERE c.AccountID=@convidado AND c.CharacterIndex=@avatar AND c.CtlCode=0
 AND NOT EXISTS (SELECT 1 FROM dbo.[Character] z WHERE z.CharacterIndex=c.CharacterIndex AND z.Name<>c.Name)
 AND NOT EXISTS (SELECT 1 FROM dbo.[Character] z WHERE z.Name=c.Name AND z.CharacterIndex<>c.CharacterIndex)
 AND ((@fonte='nivel-400' AND c.cLevel=400 AND @meta=400)
  OR (@fonte='primeiro-reset' AND c.ResetCount>=1 AND @meta=1)
  OR (@fonte='indicacao' AND c.ResetCount>=@resets AND @resets>=@meta)))
 THROW 52108, 'Personagem ou meta sem confirmacao.', 1;

IF EXISTS(SELECT 1 FROM sys.triggers
 WHERE parent_id IN (OBJECT_ID('dbo.CashShopData'),OBJECT_ID('dbo.HardGP_Recibo')) AND is_disabled=0)
 THROW 52109, 'Automacao de saldo ou recibo nao revisada.', 1;
SELECT @antes=GoblinPoint FROM dbo.CashShopData WITH (UPDLOCK,HOLDLOCK) WHERE AccountID=@chave;
IF @@ROWCOUNT<>1 OR @antes IS NULL OR @antes<0 OR CONVERT(bigint,@antes)+@gp>2147483647
 THROW 52110, 'Saldo ausente, inconsistente ou sem capacidade.', 1;
SET @agora=SYSUTCDATETIME();
IF @agora>=@expira OR @agora>=@fim THROW 52111, 'Prazo expirado.', 1;

UPDATE dbo.CashShopData SET GoblinPoint=@antes+@gp WHERE AccountID=@chave AND GoblinPoint=@antes;
IF @@ROWCOUNT<>1 THROW 52112, 'Saldo divergente.', 1;

INSERT dbo.HardGP_Recibo(Atestado,Politica,Fonte,Fato,Destino,Origem,PessoaDestino,PessoaOrigem,
 GP,SaldoAnterior,SaldoPosterior,PagoUTC,Operador)
VALUES(@Atestado,@politica,@fonte,@fato,@destino,@origem,@pd,@po,@gp,@antes,@antes+@gp,@agora,ORIGINAL_LOGIN());

SELECT 'CREDITADO' Resultado,Atestado,GP,SaldoAnterior,SaldoPosterior,PagoUTC
FROM dbo.HardGP_Recibo WHERE Atestado=@Atestado;
