-- Escolher só pedidos do vínculo original. Uma conta ocupada não atrasa a fila inteira.
SET NOCOUNT ON;
DECLARE @agora datetime2(3)=SYSUTCDATETIME();
SELECT TOP (20) a.Id login,r.Nome nome,r.Pedido pedido,'executar' acao
 FROM dbo.B9CentralReset r JOIN dbo.AccountCharacter a ON r.Conta=a.AccountIndex
 JOIN dbo.MEMB_INFO m ON m.memb___id=a.Id AND m.memb_guid=r.Membro
 JOIN dbo.[Character] c ON c.AccountID=a.Id AND c.Name=r.Nome AND c.CharacterIndex=r.Personagem AND c.ResetCount=r.Base
 JOIN dbo.MasterSkillTree t ON t.CharacterIndex=r.Personagem AND t.Name=c.Name AND t.MasterLevel=1300
 WHERE r.Modo IN ('auto','manual') AND m.bloc_code='0' AND c.cLevel=400 AND
 -- Triagem de leitura. A transação repete as verificações sob bloqueio.
 c.CtlCode=0 AND c.Money>0 AND
 EXISTS(SELECT 1 FROM dbo.EnhanceSkillTree h WHERE h.CharacterIndex=r.Personagem AND h.Name=c.Name) AND
 EXISTS(SELECT 1 FROM dbo.MEMB_STAT s WHERE s.memb___id=a.Id AND s.ConnectStat=0
     AND s.DisConnectTM<=DATEADD(minute,-2,GETDATE())) AND
 NOT EXISTS(SELECT 1 FROM dbo.RestoreOffline o WHERE o.Account=a.Id) AND
 NOT EXISTS(SELECT 1 FROM dbo.PersonalShopRenewalList p WHERE (p.Account=a.Id OR p.AccountIndex=r.Conta)
     AND ISNULL(p.Status,1)<>0) AND
 EXISTS(SELECT 1 FROM dbo.B9CentralLaudo l WHERE l.Tipo='reset' AND l.Conta=r.Conta AND l.Membro=r.Membro
     AND l.Personagem=r.Personagem AND l.Validade>@agora AND l.Usado IS NULL)
 ORDER BY NEWID();
SELECT TOP (20) a.Id login,'' nome,o.Oferta pedido,'fechar' acao
 FROM dbo.B9CentralOferta o JOIN dbo.AccountCharacter a ON o.Vendedor=a.AccountIndex
 JOIN dbo.MEMB_INFO m ON m.memb___id=a.Id AND m.memb_guid=o.Titular
 WHERE o.Situacao='aberta' AND o.Fim<=@agora ORDER BY NEWID();
