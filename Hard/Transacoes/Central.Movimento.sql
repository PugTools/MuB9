-- Chamadas parametrizadas pelo portal local. Isolamento por sessão no ensaio.
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET LOCK_TIMEOUT 4000;
IF @@TRANCOUNT<>0 OR DB_NAME()<>N'MuOnline' OR ISNULL(CONVERT(nvarchar(40),CONNECTIONPROPERTY('net_transport')),N'')<>N'Shared memory'
 THROW 52400,'Contexto de execução inválido.',1;
BEGIN TRANSACTION;
DECLARE @lock int;
EXEC @lock=sys.sp_getapplock @Resource=N'MU.B9.Central.v1',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=3000;
IF @lock<0 THROW 52401,'Outra operação está em curso. Atualize o painel.',1;
DECLARE @agora datetime2(3)=SYSUTCDATETIME(),@m int,@a bigint,@n bigint,@b bigint,@mb int,@dono varchar(10),
 @desc nvarchar(160),@gp int=0,@zen bigint=0,@taxa bigint=0,@item int,@qtd int,@atrib nvarchar(100),
 @lote uniqueidentifier,@ref uniqueidentifier=@id,@estado varchar(10),@login varchar(10),@pers varchar(10),
 @hash binary(32),@pago int,@destino bigint,@md int,@atual int,@inicio datetime2(3),@assinatura binary(32),
 @maximo int=TRY_CONVERT(int,JSON_VALUE(@limites,'$.precoMaximo'));
IF @chave IS NULL OR @acao IS NULL OR @u IS NULL OR @num IS NULL OR @horas IS NULL OR @alvo IS NULL OR @tipo IS NULL OR @rotulo IS NULL
 OR @admin IS NULL OR @interno IS NULL OR @chave='00000000-0000-0000-0000-000000000000' OR @maximo IS NULL OR @maximo<1 OR @maximo>2000000000
 THROW 52402,'Pedido incompleto.',1;
IF @interno=0 AND @acao IN ('executar','fechar','validarreset','validaritem') THROW 52457,'Ação interna.',1;
SELECT @m=m.memb_guid,@a=a.AccountIndex,@login=m.memb___id FROM dbo.MEMB_INFO m WITH(UPDLOCK,HOLDLOCK)
 JOIN dbo.AccountCharacter a WITH(UPDLOCK,HOLDLOCK) ON a.Id=m.memb___id WHERE m.memb___id=@u AND m.bloc_code='0';
IF @@ROWCOUNT<>1 OR ISNULL(@m,0)<1 OR ISNULL(@a,0)<1 THROW 52403,'Conta indisponível.',1;
SET @hash=HASHBYTES('SHA2_256',CONCAT(@acao,'|',@id,'|',@num,'|',@horas,'|',@alvo,'|',@tipo,'|',@rotulo));
IF EXISTS(SELECT 1 FROM dbo.B9CentralPedido WHERE Chave=@chave)
BEGIN
 SELECT @desc=Descricao FROM dbo.B9CentralPedido WHERE Chave=@chave AND Membro=@m AND Conta=@a AND Parametros=@hash;
 IF @desc IS NULL THROW 52404,'Pedido divergente. Atualize a página.',1;
 COMMIT; SELECT @desc; RETURN;
END;
IF @alvo<>''
BEGIN
 SELECT @b=a.AccountIndex,@mb=m.memb_guid,@n=c.CharacterIndex,@dono=a.Id,@pers=c.Name
 FROM dbo.AccountCharacter a WITH(UPDLOCK,HOLDLOCK) JOIN dbo.MEMB_INFO m WITH(HOLDLOCK) ON m.memb___id=a.Id
 JOIN dbo.[Character] c WITH(UPDLOCK,HOLDLOCK) ON c.AccountID=a.Id
 WHERE c.Name=@alvo AND m.bloc_code='0' AND c.CtlCode=0 AND c.CharacterIndex IN
  (a.CharacterIndex_1,a.CharacterIndex_2,a.CharacterIndex_3,a.CharacterIndex_4,a.CharacterIndex_5,
   a.CharacterIndex_6,a.CharacterIndex_7,a.CharacterIndex_8,a.CharacterIndex_9,a.CharacterIndex_10);
 IF @@ROWCOUNT<>1 OR ISNULL(@n,0)<1 OR ISNULL(@b,0)<1 OR ISNULL(@mb,0)<1 THROW 52405,'Personagem indisponível.',1;
 IF @acao NOT IN ('transferir','premiar') AND (@b<>@a OR @mb<>@m) THROW 52406,'Personagem de outra conta.',1;
END;
DECLARE @envolvidos TABLE(Conta bigint,Membro int);
INSERT @envolvidos VALUES(@a,@m);
IF @acao IN ('comprar','lance','cancelar','fechar')
BEGIN
 DECLARE @fim datetime2(3),@preco int,@pct int,@mod varchar(7);
 SELECT @lote=Lote,@b=Vendedor,@mb=Titular,@destino=Comprador,@md=Destino,@atual=Lance,
  @preco=Minimo,@pct=TaxaPct,@fim=Fim,@mod=Modalidade FROM dbo.B9CentralOferta WITH(UPDLOCK,HOLDLOCK)
  WHERE Oferta=@id AND Situacao='aberta';
 IF @@ROWCOUNT<>1 THROW 52407,'Oferta indisponível.',1;
 INSERT @envolvidos VALUES(@b,@mb);
 IF @destino IS NOT NULL INSERT @envolvidos VALUES(@destino,@md);
 IF @acao='fechar' AND (@interno<>1 OR @fim>@agora OR @a<>@b) THROW 52408,'Fechamento indisponível.',1;
 IF @acao<>'fechar' AND @fim<=@agora THROW 52409,'A oferta venceu.',1;
 IF @acao='cancelar' AND (@b<>@a OR @atual IS NOT NULL) THROW 52410,'Somente o vendedor pode cancelar antes do primeiro lance.',1;
 IF @acao IN ('comprar','lance') AND (@a=@b OR @m=@mb OR @num<@preco OR @num>@maximo OR
    (@acao='comprar' AND (@mod<>'direta' OR @num<>@preco)) OR
    (@acao='lance' AND (@mod<>'leilao' OR @num<=@atual OR @a=@destino)))
    THROW 52411,'Preço, lance ou comprador inválido.',1;
END;
IF @acao='transferir' AND @b IS NOT NULL INSERT @envolvidos VALUES(@b,@mb);
IF EXISTS(SELECT 1 FROM @envolvidos e WHERE
  (SELECT COUNT(*) FROM dbo.AccountCharacter ac WITH(UPDLOCK,HOLDLOCK) WHERE ac.AccountIndex=e.Conta)<>1
  OR (SELECT COUNT(*) FROM dbo.MEMB_INFO z WITH(HOLDLOCK) WHERE z.memb_guid=e.Membro)<>1)
 THROW 52412,'Vínculo da conta alterado.',1;
IF @acao NOT IN ('programar','desativar','premiar')
BEGIN
 IF EXISTS(SELECT 1 FROM @envolvidos e WHERE
    (SELECT COUNT(*) FROM dbo.AccountCharacter ac WITH(UPDLOCK,HOLDLOCK) JOIN dbo.MEMB_INFO u WITH(HOLDLOCK) ON u.memb___id=ac.Id
       WHERE ac.AccountIndex=e.Conta AND u.memb_guid=e.Membro AND u.bloc_code='0')<>1)
  THROW 52412,'Vínculo da conta alterado.',1;
 -- Sem lance, a devolução só altera a custódia da Central, sem tocar no jogo.
 IF NOT (@acao IN ('cancelar','fechar') AND @atual IS NULL)
 AND EXISTS(SELECT 1 FROM @envolvidos e JOIN dbo.AccountCharacter ac ON ac.AccountIndex=e.Conta
   WHERE (SELECT COUNT(*) FROM dbo.MEMB_STAT s WITH(UPDLOCK,HOLDLOCK) WHERE s.memb___id=ac.Id)<>1
   OR NOT EXISTS(SELECT 1 FROM dbo.MEMB_STAT s WITH(UPDLOCK,HOLDLOCK) WHERE s.memb___id=ac.Id AND s.ConnectStat=0
       AND s.DisConnectTM IS NOT NULL AND s.DisConnectTM<=DATEADD(minute,-2,GETDATE()))
   OR EXISTS(SELECT 1 FROM dbo.RestoreOffline o WITH(UPDLOCK,HOLDLOCK) WHERE o.Account=ac.Id)
   OR EXISTS(SELECT 1 FROM dbo.PersonalShopRenewalList l WITH(UPDLOCK,HOLDLOCK) WHERE (l.Account=ac.Id OR l.AccountIndex=e.Conta) AND ISNULL(l.Status,1)<>0))
  THROW 52413,'As contas envolvidas devem sair do jogo por dois minutos e encerrar loja e ataque offline.',1;
END;
-- Custo pelo número seguinte e mesma regra para todas as faixas VIP.
IF @acao IN ('programar','desativar','executar','validarreset')
BEGIN
 IF @n IS NULL THROW 52414,'Escolha o personagem.',1;
 DECLARE @feitos int,@custo int,@classe int,@familia int,@mapa int,@nivel int,@master int,
    @saldo int,@modo varchar(9),@base int,@limite int,@pontos bigint,@permanentes int,@comprovante uniqueidentifier,
    @f int,@ag int,@v int,@e int,@c int,@porReset int=TRY_CONVERT(int,JSON_VALUE(@regras,'$.reset.pontos'));
 SELECT @feitos=ResetCount,@classe=Class,@familia=Class/16,@mapa=MapNumber,@nivel=cLevel,@saldo=Money
 FROM dbo.[Character] WHERE CharacterIndex=@n AND Name=@pers AND AccountID=@u;
 SELECT @modo=Modo,@base=Base,@limite=LimiteZen FROM dbo.B9CentralReset WITH(UPDLOCK,HOLDLOCK)
 WHERE Personagem=@n AND Nome=@pers AND Conta=@a AND Membro=@m;
 IF @acao='desativar'
 BEGIN
    UPDATE dbo.B9CentralReset SET Modo='parado',Pedido=@chave WHERE Personagem=@n AND Membro=@m AND Conta=@a AND Pedido=@id;
    IF @@ROWCOUNT<>1 THROW 52415,'A programação mudou. Atualize a página.',1;
    SET @desc=N'Programação desativada.';
 END
 ELSE
 BEGIN
    SELECT @custo=zen FROM OPENJSON(@regras,'$.reset.faixas') WITH(de int,ate int,zen int)
      WHERE CONVERT(bigint,@feitos)+1 BETWEEN de AND ISNULL(ate,2147483647);
    IF @@ROWCOUNT<>1 OR ISNULL(@custo,0)<1 OR ISNULL(@feitos,-1)<0 OR @feitos>=2147483647
       OR ISNULL(@porReset,0)<1 OR ISNULL(JSON_VALUE(@regras,'$.reset.nivel'),'')<>'1700'
       THROW 52416,'Confira as regras de reset.',1;
    SET @ref=@chave;
    IF @acao='programar'
    BEGIN
      IF @tipo NOT IN ('manual','auto') OR @num<>@custo THROW 52417,'O custo mudou. Confira o próximo reset.',1;
      IF @modo IS NULL AND @id IS NULL
        INSERT dbo.B9CentralReset VALUES(@n,@pers,@a,@m,@tipo,@feitos,@custo,@agora,@chave);
      ELSE
      BEGIN
        UPDATE dbo.B9CentralReset SET Modo=@tipo,Base=@feitos,LimiteZen=@custo,Solicitado=@agora,Pedido=@chave
          WHERE Personagem=@n AND Nome=@pers AND Membro=@m AND Conta=@a AND Pedido=@id;
        IF @@ROWCOUNT<>1 THROW 52415,'A programação mudou. Atualize a página.',1;
      END;
      SET @desc=CONCAT(N'Reset ',@tipo,N' agendado. Teto de ',@custo,N' Zen por reset.');
    END
    ELSE
    BEGIN
      IF @nivel<>400 OR @nivel IS NULL OR @classe IS NULL OR @mapa IS NULL OR @saldo IS NULL OR @saldo<@custo OR
       (SELECT COUNT(*) FROM dbo.MasterSkillTree WITH(UPDLOCK,HOLDLOCK) WHERE CharacterIndex=@n AND Name=@pers AND MasterLevel=1300)<>1
       OR (SELECT COUNT(*) FROM dbo.EnhanceSkillTree WITH(UPDLOCK,HOLDLOCK) WHERE CharacterIndex=@n AND Name=@pers)<>1
       THROW 52418,'É necessário nível total 1.700, Zen suficiente e progressão completa.',1;
      SELECT @f=forca,@ag=agilidade,@v=vitalidade,@e=energia,@c=comando FROM OPENJSON(@classes)
       WITH(id int,forca int,agilidade int,vitalidade int,energia int,comando int) WHERE id=@familia;
      IF @@ROWCOUNT<>1 OR @f IS NULL OR @ag IS NULL OR @v IS NULL OR @e IS NULL OR @c IS NULL
       THROW 52419,'Classe desconhecida.',1;
      -- Um parecer técnico local deve validar a classe, os pontos permanentes, mapa, equipamentos e árvores.
      SELECT @assinatura=HASHBYTES('SHA2_256',(SELECT t.Class,t.MapNumber,t.MapPosX,t.MapPosY,t.Inventory,
       t.MagicList,t.FruitPoint,t.FruitAddPoint,t.FruitSubPoint,t.Quest,m.MasterSkill,m.MasterPoint,
       h.EnhanceSkill,h.EnhanceSkillPassive,h.EnhancePoint,@f f,@ag ag,@v v,@e e,@c c,@porReset pts
       FOR JSON PATH,INCLUDE_NULL_VALUES))
       FROM dbo.[Character] t JOIN dbo.MasterSkillTree m ON t.CharacterIndex=m.CharacterIndex
       JOIN dbo.EnhanceSkillTree h ON h.CharacterIndex=t.CharacterIndex WHERE t.CharacterIndex=@n;
      IF @@ROWCOUNT<>1 OR @assinatura IS NULL THROW 52420,'Estado ambíguo.',1;
      IF @acao='validarreset'
      BEGIN
        IF @interno<>1 OR @admin<>1 OR @num<0 OR LEN(@rotulo)<1 THROW 52421,'Parecer restrito ao operador.',1;
        UPDATE dbo.B9CentralLaudo SET Usado=@agora WHERE Tipo='reset' AND Conta=@a AND Membro=@m AND Personagem=@n
          AND Assinatura=@assinatura AND Validade<=@agora AND Usado IS NULL;
        INSERT dbo.B9CentralLaudo VALUES(@chave,'reset',@m,@a,@n,@assinatura,@num,NULL,@rotulo,@agora,DATEADD(day,30,@agora),NULL);
        SET @desc=N'Compatibilidade registrada para o estado informado.';
      END
      ELSE
      BEGIN
        IF @interno<>1 OR ISNULL(@modo,'parado')='parado' OR @base<>@feitos OR @custo>@limite OR
          NOT EXISTS(SELECT 1 FROM dbo.B9CentralReset WHERE Personagem=@n AND Pedido=@id)
          THROW 52422,'Pedido suspenso, alterado ou com novo preço.',1;
        SELECT @permanentes=Permanentes,@comprovante=Codigo FROM dbo.B9CentralLaudo WHERE Tipo='reset' AND Membro=@m
          AND Conta=@a AND Personagem=@n AND Assinatura=@assinatura AND Validade>@agora AND Usado IS NULL;
        IF @@ROWCOUNT<>1 THROW 52423,'A compatibilidade deste estado não foi confirmada.',1;
        SET @pontos=(CONVERT(bigint,@feitos)+1)*@porReset+@permanentes;
        IF @pontos NOT BETWEEN 1 AND 260000-@f-@ag-@v-@e+IIF(@familia=4,65000-@c,0)
           THROW 52424,'Os pontos não cabem nos atributos.',1;
        UPDATE dbo.[Character] SET Money=Money-@custo,ResetCount=ResetCount+1,cLevel=1,Experience=0,
          Strength=@f,Dexterity=@ag,Vitality=@v,Energy=@e,Leadership=@c,LevelUpPoint=@pontos
          WHERE CharacterIndex=@n AND AccountID=@u AND ResetCount=@feitos AND Money>=@custo AND cLevel=400;
        IF @@ROWCOUNT<>1 THROW 52425,'Ficha alterada.',1;
        UPDATE dbo.MasterSkillTree SET MasterLevel=0,MasterExperience=0 WHERE CharacterIndex=@n AND Name=@pers AND MasterLevel=1300;
        IF @@ROWCOUNT<>1 THROW 52426,'Progresso alterado.',1;
        UPDATE dbo.B9CentralReset SET Modo=IIF(@modo='manual','parado','auto'),Base=Base+1,Pedido=@chave WHERE Personagem=@n AND Pedido=@id;
        IF @@ROWCOUNT<>1 THROW 52427,'O pedido mudou.',1;
        SET @ref=@id;SET @zen=-@custo;
        SET @desc=CONCAT(N'Reset ',@feitos+1,N' de ',@pers,N' concluído. ',@pontos,N' pontos disponíveis.');
      END;
    END;
 END;
END;
IF @acao='premiar'
BEGIN
 DECLARE @dias int=TRY_CONVERT(int,JSON_VALUE(@limites,'$.diasPremio'));
 IF @admin<>1 OR @b IS NULL OR @b=@a OR @m=@mb OR @num<1 OR ISNULL(@dias,0) NOT BETWEEN 1 AND 365
   OR @tipo NOT IN ('evento','boss','ranking','missao','conquista','indicacao','temporada','compensacao')
   OR LEN(@rotulo) NOT BETWEEN 1 AND 48 OR @rotulo COLLATE Latin1_General_BIN2 LIKE '%[^A-Za-z0-9_.-]%'
   THROW 52430,'Confira o prêmio, a edição e o personagem de destino.',1;
 IF EXISTS(SELECT 1 FROM dbo.B9CentralPremio WHERE (Membro=@mb OR Conta=@b) AND Categoria=@tipo AND Edicao=@rotulo)
  THROW 52431,'A conta já recebeu esta edição.',1;
 INSERT dbo.B9CentralPremio VALUES(@chave,@mb,@b,@tipo,@rotulo,@num,@m,@agora,DATEADD(day,@dias,@agora),NULL);
 SET @ref=@chave; SET @desc=CONCAT(N'Prêmio de ',@num,N' GP disponível por ',@dias,N' dias.');
END;
IF @acao='resgatar'
BEGIN
 SELECT @gp=GP FROM dbo.B9CentralPremio WITH(UPDLOCK,HOLDLOCK) WHERE Premio=@id AND Membro=@m AND Conta=@a
   AND Entrega IS NULL AND Emissao<=@agora AND Validade>@agora;
 IF @@ROWCOUNT<>1 THROW 52432,'Prêmio vencido, entregue ou indisponível.',1;
 UPDATE dbo.CashShopData WITH(UPDLOCK,HOLDLOCK) SET GoblinPoint=GoblinPoint+@gp
   WHERE AccountID=@u AND GoblinPoint BETWEEN 0 AND 2147483647-@gp;
 IF @@ROWCOUNT<>1 THROW 52433,'Saldo GP indisponível. O prêmio continua pendente.',1;
 UPDATE dbo.B9CentralPremio SET Entrega=@agora WHERE Premio=@id AND Entrega IS NULL;
 IF @@ROWCOUNT<>1 THROW 52434,'O prêmio mudou.',1;
 SET @desc=CONCAT(@gp,N' GP creditados.');
END;
-- Não interpretar bytes da mochila. Aceitar só uma unidade permanente e negociável comprovada no Gremory pessoal.
IF @acao IN ('validaritem','depositar')
BEGIN
 DECLARE @auth int,@guid int,@dados varbinary(25),@fonte int,@recebido bigint,@vence bigint,@ficha uniqueidentifier;
 IF ISNULL(HASHBYTES('SHA2_256',OBJECT_DEFINITION(OBJECT_ID('dbo.GremoryCaseAddItem'))),0x00)<>0x147BB7F9FD986864109AA987E277730268CDE9979E4331BA5C924B65C4BC37AF
    THROW 52456,'Revise a versão da entrega nativa.',1;
 IF @n IS NULL THROW 52435,'Personagem ausente.',1;
 IF @acao='validaritem' AND (@interno<>1 OR @admin<>1 OR @num<1 OR LEN(@rotulo)<1 OR LEN(@tipo)<1)
    THROW 52436,'Atestado restrito ao operador.',1;
 SELECT @auth=g.AuthCode,@guid=g.ItemGUID,@item=g.ItemID,@dados=g.ItemInfo,@fonte=g.RewardSource,
    @recebido=g.ReceiveDate,@vence=g.ExpireDate,@assinatura=h.valor,@atrib=l.Atributos,@ficha=l.Codigo
 FROM dbo.GremoryCase g WITH(UPDLOCK,HOLDLOCK)
 CROSS APPLY (SELECT HASHBYTES('SHA2_256',(SELECT g.AuthCode,g.ItemGUID,g.ItemID,g.ItemInfo,g.RewardSource,
   g.ReceiveDate,g.ExpireDate FOR JSON PATH,INCLUDE_NULL_VALUES)) valor) h
 LEFT JOIN dbo.B9CentralLaudo l ON l.Tipo='item' AND l.Assinatura=h.valor AND l.Personagem=@n AND l.Conta=@a AND l.Membro=@m AND l.Usado IS NULL
 WHERE g.AccountIndex=@a AND g.CharacterIndex=@n AND g.Account=@u AND g.Name=@pers AND g.StorageType=2
   AND g.ItemPeriodicTime=0 AND DATALENGTH(g.ItemInfo)=25 AND g.RewardSource BETWEEN 0 AND 255
   AND g.ReceiveDate IS NOT NULL AND g.ExpireDate IS NOT NULL AND g.AuthCode>0
   AND ((@acao='validaritem' AND g.AuthCode=@num) OR
        (@acao='depositar' AND l.Codigo=@id AND l.Usado IS NULL AND l.Validade>@agora));
 IF @@ROWCOUNT<>1 OR @item IS NULL OR @guid IS NULL OR
    (SELECT COUNT(*) FROM dbo.GremoryCase WITH(UPDLOCK,HOLDLOCK) WHERE AuthCode=@auth)<>1
    THROW 52437,'Unidade ausente, alterada ou sem validação técnica.',1;
 IF @acao='validaritem'
 BEGIN
   UPDATE dbo.B9CentralLaudo SET Usado=@agora WHERE Tipo='item' AND Conta=@a AND Membro=@m AND Personagem=@n
     AND Assinatura=@assinatura AND Validade<=@agora AND Usado IS NULL;
   INSERT dbo.B9CentralLaudo VALUES(@chave,'item',@m,@a,@n,@assinatura,NULL,@tipo,@rotulo,@agora,DATEADD(day,1,@agora),NULL);
   SET @desc=N'Unidade liberada para depósito pelo titular.';
 END
 ELSE
 BEGIN
   SET @ref=@chave; SET @qtd=1;
   INSERT dbo.B9CentralLote VALUES(@chave,@m,@a,@item,1,@atrib,'banco',@agora);
   INSERT dbo.B9CentralBem VALUES(@ficha,@chave,@item,@dados,@fonte,@recebido,@vence,NULL);
   UPDATE dbo.B9CentralLaudo SET Usado=@agora WHERE Codigo=@ficha AND Usado IS NULL;
   IF @@ROWCOUNT<>1 THROW 52438,'Unidade já utilizada.',1;
   DELETE FROM dbo.GremoryCase WHERE AccountIndex=@a AND CharacterIndex=@n AND AuthCode=@auth AND ItemGUID=@guid AND ItemInfo=@dados;
   IF @@ROWCOUNT<>1 THROW 52439,'Origem mudou. Depósito revertido.',1;
   SET @desc=N'Unidade em custódia no banco.';
 END;
END;
IF @acao IN ('sacar','transferir','agrupar','desfazer','anunciar','comprar','cancelar','fechar','lance')
BEGIN
 SET @lote=ISNULL(@lote,@id);
 SELECT @item=Item,@qtd=Unidades,@atrib=Atributos,@estado=Estado FROM dbo.B9CentralLote WITH(UPDLOCK,HOLDLOCK)
 WHERE Lote=@lote AND ((@acao IN ('comprar','cancelar','fechar','lance') AND Estado='oferta' AND Conta=@b AND Membro=@mb)
    OR (@acao NOT IN ('comprar','cancelar','fechar','lance') AND Estado='banco' AND Conta=@a AND Membro=@m));
 IF @@ROWCOUNT<>1 OR (SELECT COUNT(*) FROM dbo.B9CentralBem WITH(UPDLOCK,HOLDLOCK) WHERE Lote=@lote AND Item=@item AND Retirada IS NULL)<>@qtd
    THROW 52440,'Lote indisponível ou com titular divergente.',1;
 DECLARE @joia bit=IIF(@item IN (12*512+15,14*512+13,14*512+14,14*512+16,14*512+22,14*512+31,14*512+42),1,0);
 IF @acao='transferir'
 BEGIN
   IF @n IS NULL OR @b=@a OR @mb=@m THROW 52441,'Escolha o personagem de outra conta.',1;
   UPDATE dbo.B9CentralLote SET Conta=@b,Membro=@mb WHERE Lote=@lote;
   SET @desc=CONCAT(N'Transferência para ',@pers,N' concluída.');
 END;
 IF @acao='agrupar'
 BEGIN
   IF @joia=0 OR @qtd<>1 OR @num NOT IN (10,20,30) OR NOT EXISTS(SELECT 1 FROM OPENJSON(@limites,'$.tamanhos') WHERE value=@num)
     THROW 52442,'Escolha 10, 20 ou 30 joias iguais.',1;
   DECLARE @grupo TABLE(id uniqueidentifier PRIMARY KEY);
   INSERT @grupo SELECT TOP (@num) l.Lote FROM dbo.B9CentralLote l
    WHERE l.Item=@item AND l.Atributos=@atrib AND l.Membro=@m AND l.Conta=@a AND l.Estado='banco' AND l.Unidades=1
      AND (SELECT COUNT(*) FROM dbo.B9CentralBem x WHERE x.Lote=l.Lote AND x.Item=l.Item AND x.Retirada IS NULL)=1
    ORDER BY IIF(l.Lote=@lote,0,1),l.Criado,l.Lote;
   IF @@ROWCOUNT<>@num THROW 52443,'Joias avulsas insuficientes.',1;
   INSERT dbo.B9CentralLote VALUES(@chave,@m,@a,@item,@num,@atrib,'banco',@agora);
   UPDATE dbo.B9CentralBem SET Lote=@chave WHERE Lote IN(SELECT id FROM @grupo) AND Retirada IS NULL;
   IF @@ROWCOUNT<>@num THROW 52444,'Conferência das unidades falhou.',1;
   UPDATE dbo.B9CentralLote SET Estado='agrupado' WHERE Lote IN(SELECT id FROM @grupo);
   SET @qtd=@num; SET @ref=@chave; SET @desc=CONCAT(N'Pacote de ',@qtd,N' joias formado.');
 END;
 IF @acao='desfazer'
 BEGIN
   IF @joia=0 OR @qtd=1 THROW 52445,'Escolha um pacote de joias.',1;
   DECLARE @avulsas TABLE(unidade uniqueidentifier PRIMARY KEY, novo uniqueidentifier);
   INSERT @avulsas SELECT Unidade,NEWID() FROM dbo.B9CentralBem WHERE Lote=@lote AND Retirada IS NULL;
   INSERT dbo.B9CentralLote SELECT novo,@m,@a,@item,1,@atrib,'banco',@agora FROM @avulsas;
   UPDATE x SET Lote=l.novo FROM dbo.B9CentralBem x JOIN @avulsas l ON x.Unidade=l.unidade;
   IF @@ROWCOUNT<>@qtd THROW 52444,'Conferência das unidades falhou.',1;
   UPDATE dbo.B9CentralLote SET Estado='desfeito' WHERE Lote=@lote;
   SET @desc=CONCAT(@qtd,N' unidades disponíveis.');
 END;
 IF @acao='sacar'
 BEGIN
   IF ISNULL(HASHBYTES('SHA2_256',OBJECT_DEFINITION(OBJECT_ID('dbo.GremoryCaseAddItem'))),0x00)<>0x147BB7F9FD986864109AA987E277730268CDE9979E4331BA5C924B65C4BC37AF
     THROW 52456,'Revise a versão da entrega nativa.',1;
   IF @qtd<>1 OR @n IS NULL THROW 52446,'Desfaça o pacote e escolha um personagem.',1;
   -- O procedimento nativo remove o prêmio mais antigo quando cheio. Travar e recusar antes da chamada.
   IF (SELECT COUNT(*) FROM dbo.GremoryCase WITH(UPDLOCK,HOLDLOCK) WHERE AccountIndex=@a)>=50
     THROW 52447,'O Gremory está cheio. A unidade permanece no banco.',1;
   SELECT @dados=Conteudo,@fonte=Origem,@recebido=Recebido,@vence=Vencimento FROM dbo.B9CentralBem WHERE Lote=@lote AND Retirada IS NULL;
   DECLARE @ret TABLE(ItemGUID int,AuthCode int);
   INSERT @ret EXEC dbo.GremoryCaseAddItem @u,@pers,@a,@n,2,@fonte,@item,0,@dados,@recebido,@vence;
   IF (SELECT COUNT(*) FROM @ret)<>1 OR (SELECT COUNT(*) FROM dbo.GremoryCase g JOIN @ret r
     ON g.ItemGUID=r.ItemGUID AND g.AuthCode=r.AuthCode WHERE g.AccountIndex=@a AND g.CharacterIndex=@n
     AND g.StorageType=2 AND g.ItemInfo=@dados AND g.ItemID=@item)<>1 THROW 52448,'O Gremory não confirmou a entrega.',1;
   -- A entrega recém-confirmada herda a validação da unidade em custódia.
   -- Vincular ao novo AuthCode e GUID. Coleta ou modificação invalida o vínculo.
   INSERT dbo.B9CentralLaudo
    SELECT NEWID(),'item',@m,@a,@n,HASHBYTES('SHA2_256',(SELECT g.AuthCode,g.ItemGUID,g.ItemID,g.ItemInfo,g.RewardSource,
     g.ReceiveDate,g.ExpireDate FOR JSON PATH,INCLUDE_NULL_VALUES)),NULL,@atrib,'Retorno Gremory',@agora,DATEADD(day,1,@agora),NULL
    FROM dbo.GremoryCase g JOIN @ret r ON g.ItemGUID=r.ItemGUID AND g.AuthCode=r.AuthCode
    WHERE g.AccountIndex=@a AND g.CharacterIndex=@n AND g.Account=@u AND g.Name=@pers AND g.StorageType=2
      AND g.ItemInfo=@dados AND g.ItemID=@item AND g.ItemPeriodicTime=0 AND g.RewardSource=@fonte
      AND g.ReceiveDate=@recebido AND g.ExpireDate=@vence AND g.AuthCode>0;
   IF @@ROWCOUNT<>1 THROW 52448,'Entrega divergente. Unidade mantida no banco.',1;
   UPDATE dbo.B9CentralBem SET Retirada=@agora WHERE Lote=@lote AND Retirada IS NULL;
   UPDATE dbo.B9CentralLote SET Estado='sacado' WHERE Lote=@lote;
   SET @desc=CONCAT(N'Unidade enviada ao Gremory de ',@pers,N'.');
 END;
 IF @acao='anunciar'
 BEGIN
    IF @tipo NOT IN ('direta','leilao') OR @num NOT BETWEEN 1 AND @maximo OR @horas NOT BETWEEN 1 AND 720
     OR @horas>24*ISNULL(TRY_CONVERT(int,JSON_VALUE(@limites,'$.diasMaxLeilao')),0)
     THROW 52449,'Confira preço e duração.',1;
    SET @pct=IIF(@tipo='direta',TRY_CONVERT(int,JSON_VALUE(@regras,'$.servicos.mercadoPct')),TRY_CONVERT(int,JSON_VALUE(@regras,'$.servicos.leilaoPct')));
    IF ISNULL(@pct,-1) NOT BETWEEN 0 AND 99 OR @num<=CEILING(CONVERT(bigint,@num)*@pct/100.0)
     THROW 52450,'O valor deve cobrir a taxa e deixar saldo para o vendedor.',1;
    INSERT dbo.B9CentralOferta VALUES(@chave,@lote,@a,@m,NULL,NULL,@tipo,@num,NULL,@pct,@agora,DATEADD(hour,@horas,@agora),NULL,'aberta');
    UPDATE dbo.B9CentralLote SET Estado='oferta' WHERE Lote=@lote;
    SET @ref=@chave;SET @desc=N'Anúncio publicado com custódia.';
 END;
 IF @acao='cancelar' OR (@acao='fechar' AND @atual IS NULL)
 BEGIN
    UPDATE dbo.B9CentralOferta SET Situacao=IIF(@acao='cancelar','cancelada','expirada'),Encerrada=@agora WHERE Oferta=@id;
    UPDATE dbo.B9CentralLote SET Estado='banco' WHERE Lote=@lote;
    SET @desc=N'Lote devolvido ao banco.';
 END;
 IF @acao IN ('comprar','lance','transferir')
 BEGIN
   -- Recusar negociação própria ou de contas com o mesmo identificador de máquina conhecido.
   IF EXISTS(SELECT 1 FROM dbo.MEMB_STAT x JOIN dbo.MEMB_STAT y ON x.HWID=y.HWID
     JOIN dbo.AccountCharacter z ON z.Id=y.memb___id WHERE x.memb___id=@u AND z.AccountIndex=@b AND LEN(x.HWID)>0)
    THROW 52451,'Contas vinculadas não podem negociar entre si.',1;
 END;
 IF @acao IN ('comprar','lance')
 BEGIN
    UPDATE dbo.warehouse WITH(UPDLOCK,HOLDLOCK) SET Money=Money-@num WHERE AccountIndex=@a AND AccountID=@u AND Money>=@num AND ISNULL(pw,0)=0;
    IF @@ROWCOUNT<>1 THROW 52452,'Verifique o saldo e o bloqueio do baú principal.',1;
    SET @zen=-@num;
    IF @atual IS NOT NULL
    BEGIN
      UPDATE w SET Money=Money+@atual FROM dbo.warehouse w WITH(UPDLOCK,HOLDLOCK)
       JOIN dbo.AccountCharacter ac ON ac.Id=w.AccountID AND ac.AccountIndex=w.AccountIndex
       WHERE w.AccountIndex=@destino AND Money BETWEEN 0 AND 2000000000-@atual;
      IF @@ROWCOUNT<>1 THROW 52453,'Sem espaço para devolver o lance anterior.',1;
      INSERT dbo.B9CentralPedido(Chave,Membro,Conta,Acao,Parametros,Referencia,Criado,Descricao,Zen,Item,Unidades)
       VALUES(NEWID(),@md,@destino,'devolucao',@hash,@id,@agora,N'Lance superado. Zen devolvido.',@atual,@item,@qtd);
    END;
    SET @destino=@a; SET @md=@m; SET @atual=@num;
    UPDATE dbo.B9CentralOferta SET Comprador=@a,Destino=@m,Lance=@num WHERE Oferta=@id;
    SET @desc=N'Lance registrado com reserva de Zen.';
 END;
 IF @acao='comprar' OR (@acao='fechar' AND @atual IS NOT NULL)
 BEGIN
    SET @taxa=CEILING(CONVERT(bigint,@atual)*@pct/100.0);
    SET @pago=@atual-@taxa;
    UPDATE w SET Money=Money+@pago FROM dbo.warehouse w WITH(UPDLOCK,HOLDLOCK)
      JOIN dbo.AccountCharacter ac ON ac.Id=w.AccountID AND ac.AccountIndex=w.AccountIndex
      WHERE w.AccountIndex=@b AND Money BETWEEN 0 AND 2000000000-@pago;
    IF @@ROWCOUNT<>1 THROW 52454,'O vendedor precisa liberar espaço para Zen no baú.',1;
    UPDATE dbo.B9CentralLote SET Estado='banco',Conta=@destino,Membro=@md WHERE Lote=@lote;
    UPDATE dbo.B9CentralOferta SET Situacao='vendida',Encerrada=@agora WHERE Oferta=@id;
    INSERT dbo.B9CentralPedido(Chave,Membro,Conta,Acao,Parametros,Referencia,Criado,Descricao,Zen,Taxa,Item,Unidades)
     VALUES(NEWID(),@mb,@b,'venda',@hash,@id,@agora,N'Venda liquidada no baú.',@pago,@taxa,@item,@qtd);
    IF @acao='fechar'
     INSERT dbo.B9CentralPedido(Chave,Membro,Conta,Acao,Parametros,Referencia,Criado,Descricao,Item,Unidades)
      VALUES(NEWID(),@md,@destino,'ganhou',@hash,@id,@agora,N'Leilão ganho. Lote entregue ao banco.',@item,@qtd);
    SET @taxa=0;
    SET @desc=IIF(@acao='fechar',N'Leilão liquidado.',N'Compra concluída. Veja o banco.');
 END;
END;
IF @desc IS NULL THROW 52455,'Operação desconhecida.',1;
INSERT dbo.B9CentralPedido(Chave,Membro,Conta,Acao,Parametros,Referencia,Contraparte,Criado,Descricao,Zen,Taxa,GP,Item,Unidades,Personagem)
 VALUES(@chave,@m,@a,@acao,@hash,@ref,@b,@agora,@desc,@zen,@taxa,@gp,@item,@qtd,@n);
IF @acao='transferir'
 INSERT dbo.B9CentralPedido(Chave,Membro,Conta,Acao,Parametros,Referencia,Contraparte,Criado,Descricao,Item,Unidades)
 VALUES(NEWID(),@mb,@b,'recebido',@hash,@ref,@a,@agora,N'Transferência recebida.',@item,@qtd);
COMMIT;
SELECT @desc;
