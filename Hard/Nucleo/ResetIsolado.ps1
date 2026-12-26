#requires -Version 5.1
# Lote fechado de homologação. A conexão só usa memória compartilhada e tempdb.
[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$base=Split-Path -Parent $PSScriptRoot
$cfg=Get-Content -LiteralPath "$base\regras.json" -Encoding UTF8 -Raw | ConvertFrom-Json
$classes=Get-Content -LiteralPath "$PSScriptRoot\classes.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$classe=@($classes | Where-Object { $_.id -eq 0 })
if($cfg.ambiente -ne 'homologacao' -or $cfg.grandReset -ne $false -or
   $cfg.reset.nivel -ne 1700 -or $cfg.reset.faixas.Count -ne 16 -or $classe.Count -ne 1){
    throw 'Política de reset ou classe de referência incompatível.'
}
function Assert-InteiroReset([object]$Valor,[long]$Min,[long]$Max){
    if(($Valor -isnot [int] -and $Valor -isnot [long]) -or $Valor -lt $Min -or $Valor -gt $Max){
        throw 'Valor fora dos limites do cenário de reset.'
    }
}
Assert-InteiroReset $cfg.reset.pontos 1 ([int]::MaxValue)
$capacidade=0
foreach($campo in 'forca','agilidade','vitalidade','energia'){
    Assert-InteiroReset $classe[0].$campo 0 65000
    $capacidade+=65000-$classe[0].$campo
}
$proximo=1L
$faixas=for($i=0;$i -lt 16;$i++){
    $f=$cfg.reset.faixas[$i]
    Assert-InteiroReset $f.de $proximo $proximo
    Assert-InteiroReset $f.zen 1 ([int]::MaxValue)
    if($i -eq 15){
        if($null -ne $f.ate){throw 'A faixa final deve ser aberta.'}
        $fim=[int]::MaxValue
    }else{
        Assert-InteiroReset $f.ate $proximo ([int]::MaxValue-1)
        $fim=$f.ate
    }
    $proximo=1L+$fim
    [pscustomobject]@{ordem=$i+1;inicio=$f.de;fim=$fim;zen=$f.zen}
}
$cn=[System.Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=tempdb;Integrated Security=SSPI;Connect Timeout=5;Pooling=False;Enlist=False;Application Name=MU B9 Reset Isolado')
$cmd=$cn.CreateCommand()
try{
    $cmd.CommandTimeout=15
    $cmd.Parameters.Add('@faixasJson',[Data.SqlDbType]::NVarChar,-1).Value=(ConvertTo-Json -InputObject $faixas -Compress)
    $cmd.Parameters.Add('@porReset',[Data.SqlDbType]::Int).Value=$cfg.reset.pontos
    $cmd.Parameters.Add('@limite',[Data.SqlDbType]::Int).Value=$capacidade
    $cmd.CommandText=@'
SET NOCOUNT ON;
SET XACT_ABORT OFF;
IF DB_NAME()<>N'tempdb' OR ISNULL(CONVERT(nvarchar(40),CONNECTIONPROPERTY('net_transport')),N'')<>N'Shared memory'
    THROW 51001, 'Este lote exige tempdb local por memoria compartilhada.', 1;

DECLARE @Faixas TABLE (ordem int PRIMARY KEY, inicio int NOT NULL, fim int NOT NULL, zen int NOT NULL);
INSERT INTO @Faixas (ordem,inicio,fim,zen)
    SELECT ordem,inicio,fim,zen FROM OPENJSON(@faixasJson)
    WITH (ordem int, inicio int, fim int, zen int);
IF (SELECT COUNT(*) FROM @Faixas)<>16 THROW 51002, 'As 16 faixas sao obrigatorias.', 1;

-- Versao inicial imutavel. Os marcadores binarios sao ficticios e opacos.
DECLARE @Origem TABLE (
    ficha int PRIMARY KEY, versao int, normal int, avancado int, feitos int,
    saldo int, permanentes int, compativel bit, ocupado bit, evolucao tinyint,
    equipamento binary(2), mochila binary(2), arvores binary(2), esperado int
);
-- Inicio e fim de cada faixa. Na faixa aberta, usar inicio e inicio + 1.
INSERT INTO @Origem
SELECT f.ordem+16*v.ponta,7,400,1300,v.alvo-1,
    CASE WHEN v.ponta=0 THEN f.zen ELSE f.zen+37 END,3,1,0,5,
    0xB901,0xB902,0xB903,f.zen
FROM @Faixas f CROSS APPLY (VALUES (0,f.inicio),
    (1,CASE WHEN f.ordem=16 THEN f.inicio+1 ELSE f.fim END)) v(ponta,alvo);
-- Falta de Zen, nivel 1699, combinacao indevida, sessao ocupada,
-- permanentes desconhecidos, limite de distribuicao e contador esgotado.
INSERT INTO @Origem
SELECT 32+v.caso,7,400,CASE WHEN v.caso=2 THEN 1299 ELSE 1300 END,
    CASE WHEN v.caso=7 THEN 2147483647 ELSE 0 END,
    CASE WHEN v.caso=1 THEN f.zen-1 ELSE f.zen END,
    CASE WHEN v.caso=5 THEN NULL WHEN v.caso=6 THEN @limite ELSE 0 END,
    CASE WHEN v.caso=3 THEN 0 ELSE 1 END,CASE WHEN v.caso=4 THEN 1 ELSE 0 END,
    5,0xB901,0xB902,0xB903,NULL
FROM @Faixas f CROSS JOIN (VALUES (1),(2),(3),(4),(5),(6),(7)) v(caso) WHERE f.ordem=1;

-- O recibo e todo o novo estado sao a mesma linha. Sem mutacao parcial.
-- ROLLBACK de transacao de usuario nao protege variaveis de tabela.
DECLARE @Livro TABLE (
    pedido int PRIMARY KEY, ficha int NOT NULL, versao int NOT NULL,
    normal int NOT NULL, avancado int NOT NULL, feitos int NOT NULL, custo int NOT NULL,
    saldo int NOT NULL, pontos int NOT NULL, evolucao tinyint NOT NULL,
    equipamento binary(2) NOT NULL, mochila binary(2) NOT NULL, arvores binary(2) NOT NULL,
    confirmado bit NOT NULL CHECK (confirmado=1),
    UNIQUE(ficha,versao), UNIQUE(ficha,feitos)
);
DECLARE @etapa int=1,@gravados int=0,@falhou bit=0,@repetidos int=0;
WHILE @etapa<=4
BEGIN
    -- 1 falha induzida no INSERT, 2 nova tentativa, 3 mesmo pedido,
    -- 4 outro pedido que leu a versao antiga da mesma ficha.
    SET @gravados=0;
    BEGIN TRY
        INSERT INTO @Livro
        SELECT p.pedido,o.ficha,o.versao+1,1,0,p.numero,f.zen,o.saldo-f.zen,
            p.numero*@porReset+o.permanentes,o.evolucao,o.equipamento,o.mochila,o.arvores,
            CASE WHEN @etapa=1 THEN 0 ELSE 1 END
        FROM @Origem o
        CROSS APPLY (VALUES (CONVERT(bigint,o.feitos)+1,
            o.ficha+CASE WHEN @etapa=4 THEN 100 ELSE 0 END)) p(numero,pedido)
        INNER JOIN @Faixas f ON p.numero BETWEEN f.inicio AND f.fim
        WHERE o.normal=400 AND o.avancado=1300 AND o.feitos>=0 AND o.saldo>=f.zen
          AND o.compativel=1 AND o.ocupado=0 AND o.permanentes>=0
          AND p.numero*@porReset+o.permanentes BETWEEN 1 AND @limite
          AND NOT EXISTS (SELECT 1 FROM @Livro l WHERE l.pedido=p.pedido)
          AND NOT EXISTS (SELECT 1 FROM @Livro l WHERE l.ficha=o.ficha AND l.versao>o.versao);
        SET @gravados=@@ROWCOUNT;
    END TRY
    BEGIN CATCH
        IF @etapa<>1 OR ERROR_NUMBER()<>547 THROW;
        SET @falhou=1;
    END CATCH;
    IF @etapa=1 AND (@falhou<>1 OR EXISTS(SELECT 1 FROM @Livro))
        THROW 51003, 'A falha deveria deixar o livro vazio.',1;
    IF @etapa=2 AND @gravados<>32 THROW 51004, 'Quantidade de creditos inesperada.',1;
    IF @etapa>=3 AND @gravados<>0 THROW 51005, 'Duplicacao de pedido ou de versao.',1;
    IF @etapa=3
        SELECT @repetidos=COUNT(*) FROM @Origem o JOIN @Livro l ON l.pedido=o.ficha
            AND l.ficha=o.ficha AND l.versao=o.versao+1 WHERE o.esperado IS NOT NULL;
    SET @etapa+=1;
END;
IF @repetidos<>32 OR (SELECT COUNT(*) FROM @Livro)<>32 OR EXISTS (
    SELECT 1 FROM @Origem o LEFT JOIN @Livro l ON l.ficha=o.ficha
    WHERE (o.esperado IS NULL AND l.pedido IS NOT NULL) OR
        (o.esperado IS NOT NULL AND (l.pedido IS NULL OR l.pedido<>o.ficha OR
         l.versao<>o.versao+1 OR l.normal<>1 OR l.avancado<>0 OR l.feitos<>CONVERT(bigint,o.feitos)+1 OR
         l.custo<>o.esperado OR l.saldo<>o.saldo-o.esperado OR
         l.pontos<>(CONVERT(bigint,o.feitos)+1)*@porReset+o.permanentes OR
         l.evolucao<>o.evolucao OR l.equipamento<>o.equipamento OR
         l.mochila<>o.mochila OR l.arvores<>o.arvores)))
    THROW 51006, 'Divergencia no estado final ou nos recibos.',1;
SELECT (SELECT COUNT(*) FROM @Faixas) AS Faixas,
       (SELECT COUNT(*) FROM @Livro) AS Creditos,
       (SELECT COUNT(*) FROM @Origem WHERE esperado IS NULL) AS Recusas,
       @repetidos AS RepeticoesSemCobranca,@falhou AS FalhaInduzida;
'@
    $cn.Open()
    $rd=$cmd.ExecuteReader()
    try{
        if(!$rd.Read()){throw 'Lote sem resumo.'}
        [pscustomobject]@{
            Ambiente='homologacao local em variaveis de tabela'
            Faixas=$rd['Faixas']
            CreditosFicticios=$rd['Creditos']
            Recusas=$rd['Recusas']
            RepeticoesSemCobranca=$rd['RepeticoesSemCobranca']
            FalhaInduzida=$rd['FalhaInduzida']
        }
    }finally{$rd.Dispose()}
    if($classes.Count -ne 15 -or @($classes|Where-Object {$_.evolucoes[-1].id -ne 5}).Count){throw 'Verificar catálogo das quinze famílias.'}
    $cmd.Parameters.Add('@classes',[Data.SqlDbType]::NVarChar,-1).Value=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'classes.json'))
    $cmd.CommandText=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'ResetTransacional.sql'))
    $rd=$cmd.ExecuteReader()
    try{
        if(!$rd.Read() -or $rd['casos'] -ne 240 -or $rd['origens'] -ne 2 -or $rd['reversoes'] -ne 2){throw 'Lote transacional sem confirmação.'}
        'Transações isoladas OK. 15 classes × 16 faixas, 9 recusas, 2 reversões e reenvios sem duplicar o débito.'
    }finally{$rd.Dispose()}
}finally{$cmd.Dispose();$cn.Dispose()}
