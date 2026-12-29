-- O usuário autenticado vem da sessão. Não devolver login, bytes, códigos nativos ou hardware.
SET NOCOUNT ON;
DECLARE @m int,@a bigint,@agora datetime2(3)=SYSUTCDATETIME();
SELECT @m=m.memb_guid,@a=a.AccountIndex FROM dbo.MEMB_INFO m JOIN dbo.AccountCharacter a ON a.Id=m.memb___id
 WHERE m.memb___id=@u AND m.bloc_code='0';
IF @@ROWCOUNT<>1 OR ISNULL(@m,0)<1 OR ISNULL(@a,0)<1 THROW 52403,'Conta sem ficha de jogo.',1;
SELECT TOP(10) c.Name nome,c.cLevel nivel,m.MasterLevel master,c.ResetCount feitos,c.Money zen,
 TRY_CONVERT(int,JSON_VALUE(@regras,'$.reset.pontos')) pontosReset,
 CONVERT(bit,IIF(EXISTS(SELECT 1 FROM dbo.EnhanceSkillTree h WHERE h.CharacterIndex=c.CharacterIndex AND h.Name=c.Name),1,0)) arvore,
 r.Modo modo,r.Pedido pedido,r.LimiteZen teto,r.Base anterior,
 (SELECT zen FROM OPENJSON(@regras,'$.reset.faixas') WITH(de int,ate int,zen int)
  WHERE CONVERT(bigint,c.ResetCount)+1 BETWEEN de AND ISNULL(ate,2147483647)) custo,
 CONVERT(bit,IIF(EXISTS(SELECT 1 FROM dbo.B9CentralLaudo l WHERE l.Membro=@m AND l.Conta=@a AND l.Personagem=c.CharacterIndex AND l.Tipo='reset'
   AND l.Validade>@agora AND l.Usado IS NULL),1,0)) parecer
 FROM dbo.[Character] c JOIN dbo.AccountCharacter a ON c.AccountID=a.Id AND a.AccountIndex=@a
 LEFT JOIN dbo.MasterSkillTree m ON m.CharacterIndex=c.CharacterIndex AND m.Name=c.Name
 LEFT JOIN dbo.B9CentralReset r ON r.Personagem=c.CharacterIndex AND r.Membro=@m AND r.Conta=@a AND r.Nome=c.Name
 WHERE c.AccountID=@u AND c.CtlCode=0 AND c.CharacterIndex IN
 (a.CharacterIndex_1,a.CharacterIndex_2,a.CharacterIndex_3,a.CharacterIndex_4,a.CharacterIndex_5,
 a.CharacterIndex_6,a.CharacterIndex_7,a.CharacterIndex_8,a.CharacterIndex_9,a.CharacterIndex_10) ORDER BY c.Name;
SELECT TOP(100) Premio id,Categoria categoria,Edicao edicao,GP gp,Validade fim,
 CASE WHEN Entrega IS NOT NULL THEN 'entregue' WHEN Validade<=@agora THEN 'vencido' ELSE 'pendente' END estado
 FROM dbo.B9CentralPremio WHERE Membro=@m AND Conta=@a ORDER BY IIF(Entrega IS NULL AND Validade>@agora,0,1),Emissao DESC;
SELECT l.Lote id,l.Item item,l.Atributos atributos,l.Unidades qtd FROM dbo.B9CentralLote l
 WHERE l.Conta=@a AND l.Membro=@m AND l.Estado='banco' ORDER BY l.Item,l.Criado;
SELECT TOP(100) l.Codigo id,l.Atributos atributos,c.Name nome,l.Validade fim FROM dbo.B9CentralLaudo l JOIN dbo.[Character] c
 ON c.CharacterIndex=l.Personagem AND c.AccountID=@u
 JOIN dbo.GremoryCase g ON g.AccountIndex=@a AND g.CharacterIndex=c.CharacterIndex AND g.Account=@u AND g.Name=c.Name
 WHERE g.StorageType=2 AND g.ItemPeriodicTime=0 AND DATALENGTH(g.ItemInfo)=25
 AND l.Assinatura=HASHBYTES('SHA2_256',(SELECT g.AuthCode,g.ItemGUID,g.ItemID,g.ItemInfo,g.RewardSource,
   g.ReceiveDate,g.ExpireDate FOR JSON PATH,INCLUDE_NULL_VALUES)) AND l.Tipo='item' AND l.Conta=@a AND l.Membro=@m
 AND l.Usado IS NULL AND l.Validade>@agora ORDER BY l.Validade;
SELECT TOP(300) o.Oferta id,o.Modalidade modo,o.Minimo minimo,o.Lance lance,o.TaxaPct taxa,o.Fim fim,
 CONVERT(bit,IIF(o.Vendedor=@a AND o.Titular=@m,1,0)) minha,CONVERT(bit,IIF(o.Comprador=@a AND o.Destino=@m,1,0)) lider,
 CONVERT(bit,IIF(o.Fim<=@agora,1,0)) venceu,l.Item item,l.Unidades qtd,l.Atributos atributos
 FROM dbo.B9CentralOferta o JOIN dbo.B9CentralLote l ON l.Lote=o.Lote AND l.Estado='oferta' AND l.Conta=o.Vendedor
 WHERE o.Situacao='aberta' ORDER BY IIF(o.Vendedor=@a OR o.Comprador=@a,0,1),o.Fim;
SELECT TOP(100) Criado dia,Acao acao,Descricao descricao,Zen zen,GP gp,Taxa taxa,Item item,Unidades qtd,Chave chave
 FROM dbo.B9CentralPedido WHERE Membro=@m AND Conta=@a ORDER BY Criado DESC;
SELECT TOP(100) o.Encerrada dia,o.Modalidade modo,o.Lance preco,l.Item item,l.Unidades qtd,l.Atributos atributos
 FROM dbo.B9CentralOferta o JOIN dbo.B9CentralLote l ON l.Lote=o.Lote WHERE o.Situacao='vendida' ORDER BY o.Encerrada DESC;
SELECT TRY_CONVERT(int,JSON_VALUE(@regras,'$.servicos.mercadoPct')) taxaDireta,
 TRY_CONVERT(int,JSON_VALUE(@regras,'$.servicos.leilaoPct')) taxaLeilao,
 (SELECT Money FROM dbo.warehouse WHERE AccountIndex=@a AND AccountID=@u) zen,
 (SELECT GoblinPoint FROM dbo.CashShopData WHERE AccountID=@u) gp,
 CONVERT(bit,IIF(EXISTS(SELECT 1 FROM dbo.MEMB_STAT WHERE memb___id=@u AND ConnectStat=0 AND DisConnectTM<=DATEADD(minute,-2,GETDATE()))
 AND NOT EXISTS(SELECT 1 FROM dbo.RestoreOffline WHERE Account=@u)
 AND NOT EXISTS(SELECT 1 FROM dbo.PersonalShopRenewalList WHERE (AccountIndex=@a OR Account=@u) AND ISNULL(Status,1)<>0),1,0)) livre;
