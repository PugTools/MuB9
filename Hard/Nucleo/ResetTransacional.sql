-- Ensaio local. Cada ficha é fictícia. A transação só altera tabelas temporárias da sessão.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME()<>N'tempdb' OR ISNULL(CONVERT(nvarchar(40),CONNECTIONPROPERTY('net_transport')),N'')<>N'Shared memory'
    THROW 52100,'Exige tempdb por memoria compartilhada.',1;

CREATE TABLE #B9Base(id int PRIMARY KEY, f int, a int, v int, e int, c int);
INSERT INTO #B9Base
 SELECT id,f,a,v,e,c FROM OPENJSON(@classes)
 WITH(id int,f int '$.forca',a int '$.agilidade',v int '$.vitalidade',e int '$.energia',c int '$.comando');
IF (SELECT COUNT(*) FROM #B9Base)<>15 OR EXISTS(
 SELECT 1 FROM #B9Base WHERE id NOT BETWEEN 0 AND 14 OR f<1 OR a<1 OR v<1 OR e<1 OR c<0)
 THROW 52101,'Bases de classe divergentes.',1;
CREATE TABLE #B9Faixa(num int PRIMARY KEY, inicio int, fim int, zen int);
INSERT INTO #B9Faixa SELECT ordem,inicio,fim,zen FROM OPENJSON(@faixasJson)
 WITH(ordem int,inicio int,fim int,zen int);
IF (SELECT COUNT(*) FROM #B9Faixa)<>16 THROW 52102,'Faixas incompletas.',1;

-- São quatro estados independentes. Compatibilidade só existe no cenário de teste.
CREATE TABLE #B9Ficha(id int PRIMARY KEY, familia int, estagio int, nivel int, xp bigint,
 feitos int, zen int CHECK (zen>=0), livres int, permanentes int, versao int,
 forca int, agilidade int, vitalidade int, energia int, comando int,
 sessao bit, loja bit, ataque bit, mapaPermitido bit, equipamentoCompativel bit, arvoreCompativel bit,
 inventario varbinary(32), habilidades varbinary(32));
CREATE TABLE #B9Master(id int PRIMARY KEY,nivel int,xp bigint,arvore varbinary(32));
CREATE TABLE #B9Avanco(id int PRIMARY KEY,arvore varbinary(32),passivos varbinary(32));
CREATE TABLE #B9Livro(id int,versao int, pedido uniqueidentifier PRIMARY KEY,
 numero int, custo int, antes int, depois int, pontos int, origem varchar(10),
 UNIQUE(id,versao), UNIQUE(id,numero), CHECK(antes-depois=custo AND custo>0));
INSERT INTO #B9Ficha
 SELECT b.id*16+t.num,b.id,5,400,7000000000,t.inicio-1,t.zen+17,7,3,1,
 120,120,120,120,IIF(b.id=4,120,0),0,0,0,1,1,1,0xB901,0xB902
 FROM #B9Base b CROSS JOIN #B9Faixa t;
INSERT INTO #B9Master SELECT id,1300,9000000000,0xB903 FROM #B9Ficha;
INSERT INTO #B9Avanco SELECT id,0xB904,0xB905 FROM #B9Ficha;
DECLARE @etapa int=0,@n int,@falhas int=0,@gravados int=0;
CREATE TABLE #B9Pedidos(id int PRIMARY KEY, pedido uniqueidentifier, versao int);
INSERT INTO #B9Pedidos SELECT id,NEWID(),versao FROM #B9Ficha;
-- Rejeitar casos com atividade, combinação incompatível, saldo ou nível insuficientes.
UPDATE #B9Ficha SET sessao=IIF(id=1,1,0),loja=IIF(id=2,1,0),ataque=IIF(id=3,1,0),
 mapaPermitido=IIF(id=4,0,1),equipamentoCompativel=IIF(id=5,0,1),arvoreCompativel=IIF(id=6,0,1),
 zen=IIF(id=7,0,zen),permanentes=IIF(id=8,NULL,permanentes);
UPDATE #B9Master SET nivel=1299 WHERE id=9;

WHILE @etapa<6
BEGIN
 SET @etapa+=1;
 IF @etapa=2
 BEGIN
   UPDATE f SET sessao=0,loja=0,ataque=0,mapaPermitido=1,equipamentoCompativel=1,
    arvoreCompativel=1,zen=t.zen+17,permanentes=3
    FROM #B9Ficha f JOIN #B9Faixa t ON f.feitos+1=t.inicio;
   UPDATE #B9Master SET nivel=1300;
 END;
 IF @etapa=6 UPDATE #B9Pedidos SET pedido=NEWID();
 BEGIN TRY
  BEGIN TRANSACTION;
  INSERT INTO #B9Livro
   SELECT f.id,f.versao,p.pedido,f.feitos+1,t.zen,f.zen,f.zen-t.zen,calc.pontos,
      IIF(@etapa=6 OR f.id%2=0,'auto','manual')
   FROM #B9Ficha f WITH(UPDLOCK,HOLDLOCK) JOIN #B9Pedidos p ON p.id=f.id AND p.versao=f.versao
   JOIN #B9Master m WITH(UPDLOCK,HOLDLOCK) ON f.id=m.id
   JOIN #B9Avanco a WITH(UPDLOCK,HOLDLOCK) ON f.id=a.id
   JOIN #B9Base b ON f.familia=b.id
   JOIN #B9Faixa t ON CONVERT(bigint,f.feitos)+1 BETWEEN t.inicio AND t.fim
   CROSS APPLY(VALUES((CONVERT(bigint,f.feitos)+1)*@porReset+f.permanentes)) calc(pontos)
   WHERE f.nivel=400 AND m.nivel=1300 AND f.estagio=5 AND f.feitos BETWEEN 0 AND 2147483646
    AND f.sessao=0 AND f.loja=0 AND f.ataque=0 AND f.mapaPermitido=1
    AND f.equipamentoCompativel=1 AND f.arvoreCompativel=1 AND f.zen>=t.zen AND t.zen>0
    AND f.permanentes>=0 AND calc.pontos BETWEEN 1 AND 260000-b.f-b.a-b.v-b.e+IIF(b.id=4,65000-b.c,0)
    AND NOT EXISTS(SELECT 1 FROM #B9Livro l WITH(UPDLOCK,HOLDLOCK)
       WHERE l.pedido=p.pedido OR (l.id=f.id AND l.versao=f.versao));
  SET @n=@@ROWCOUNT;
  IF @etapa=1
  BEGIN
   IF @n<>231 OR EXISTS(SELECT 1 FROM #B9Livro WHERE id<=9)
      THROW 52103,'Caso proibido aceito ou elegivel recusado.',1;
   ROLLBACK TRANSACTION;
   CONTINUE;
  END;
  IF @etapa>=5
  BEGIN
   IF @n<>0 THROW 52104,'Reenvio alterou o livro.',1;
   COMMIT TRANSACTION;
   CONTINUE;
  END;
  IF @n<>240 THROW 52105,'Lote incompleto.',1;
  UPDATE f SET zen=l.depois,feitos=l.numero,livres=l.pontos,xp=0,nivel=1,versao=f.versao+1,
   forca=b.f,agilidade=b.a,vitalidade=b.v,energia=b.e,comando=b.c
   FROM #B9Ficha f JOIN #B9Livro l ON f.id=l.id AND f.versao=l.versao
   JOIN #B9Base b ON b.id=f.familia;
  IF @@ROWCOUNT<>@n THROW 52106,'Conflito na ficha.',1;
  IF @etapa=2 THROW 52107,'Teste de falha apos debito.',1;
  UPDATE m SET nivel=0,xp=0 FROM #B9Master m JOIN #B9Livro l ON m.id=l.id;
  IF @@ROWCOUNT<>@n THROW 52108,'Conflito na arvore.',1;
  IF @etapa=3 THROW 52109,'Teste de falha antes da confirmacao.',1;
  COMMIT TRANSACTION;
  SET @gravados=@n;
 END TRY
 BEGIN CATCH
  IF XACT_STATE()<>0 ROLLBACK TRANSACTION;
  IF NOT ((@etapa=2 AND ERROR_NUMBER()=52107) OR (@etapa=3 AND ERROR_NUMBER()=52109)) THROW;
  IF EXISTS(SELECT 1 FROM #B9Livro) OR EXISTS(
   SELECT 1 FROM #B9Ficha f JOIN #B9Master m ON m.id=f.id JOIN #B9Faixa t ON t.num=(f.id-1)%16+1
   WHERE f.versao<>1 OR f.zen<>t.zen+17 OR f.nivel<>400 OR f.xp<>7000000000 OR f.feitos<>t.inicio-1
    OR f.livres<>7 OR m.nivel<>1300 OR m.xp<>9000000000)
   THROW 52110,'Reversao incompleta.',1;
  SET @falhas+=1;
 END CATCH;
END;
IF @falhas<>2 OR @gravados<>240 OR (SELECT COUNT(*) FROM #B9Livro)<>240 OR EXISTS(
 SELECT 1 FROM #B9Ficha f JOIN #B9Master m ON m.id=f.id JOIN #B9Avanco a ON a.id=f.id
 JOIN #B9Livro l ON l.id=f.id JOIN #B9Base b ON b.id=f.familia JOIN #B9Faixa t ON t.num=(f.id-1)%16+1
 WHERE f.versao<>2 OR f.zen<>17 OR f.nivel<>1 OR f.xp<>0 OR f.feitos<>t.inicio OR l.custo<>t.zen OR
  f.livres<>CONVERT(bigint,t.inicio)*@porReset+3 OR f.estagio<>5 OR m.nivel<>0 OR m.xp<>0 OR
  f.forca<>b.f OR f.agilidade<>b.a OR f.vitalidade<>b.v OR f.energia<>b.e OR f.comando<>b.c OR
  f.inventario<>0xB901 OR f.habilidades<>0xB902 OR m.arvore<>0xB903 OR a.arvore<>0xB904 OR a.passivos<>0xB905)
 THROW 52111,'Conferencia final falhou.',1;
SELECT @gravados AS casos,@falhas AS reversoes,COUNT(DISTINCT origem) AS origens FROM #B9Livro;
