-- Executar uma vez apenas com autorização explícita para instalar as estruturas vazias.
SET XACT_ABORT ON;
SET NOCOUNT ON;
IF DB_NAME()<>N'MuOnline' OR ISNULL(CONVERT(nvarchar(40),CONNECTIONPROPERTY('net_transport')),N'')<>N'Shared memory'
 OR ISNULL(CONVERT(nvarchar(40),SESSION_CONTEXT(N'B9Central')),N'')<>N'ESTRUTURA VAZIA'
 OR @@TRANCOUNT<>0 THROW 52300,'Instalacao nao autorizada nesta sessao.',1;
EXEC sys.sp_set_session_context @key=N'B9Central',@value=NULL;
BEGIN TRANSACTION;
IF EXISTS (SELECT 1 FROM sys.objects WHERE name LIKE 'B9Central%')
 OR EXISTS (SELECT 1 FROM dbo.MEMB_STAT WITH(HOLDLOCK) WHERE ConnectStat<>0 OR ConnectStat IS NULL)
 OR EXISTS (SELECT 1 FROM dbo.RestoreOffline WITH(HOLDLOCK))
 OR EXISTS (SELECT 1 FROM dbo.PersonalShopRenewalList WITH(HOLDLOCK) WHERE Status<>0 OR Status IS NULL)
 THROW 52301,'Objetos existentes ou atividade detectada.',1;
-- Apenas a estrutura do módulo da Central. Sem dados iniciais ou alterações de tabelas nativas.
CREATE TABLE dbo.B9CentralPedido(
 Chave uniqueidentifier NOT NULL PRIMARY KEY, Membro int NOT NULL CHECK(Membro>0),
 Conta bigint NOT NULL CHECK(Conta>0), Acao varchar(18) NOT NULL, Parametros binary(32) NOT NULL,
 Referencia uniqueidentifier NULL, Contraparte bigint NULL, Criado datetime2(3) NOT NULL,
 Descricao nvarchar(160) NOT NULL, Zen bigint NOT NULL DEFAULT 0, Taxa bigint NOT NULL DEFAULT 0 CHECK(Taxa>=0),
 GP int NOT NULL DEFAULT 0, Item int NULL, Unidades int NULL, Personagem bigint NULL
);
CREATE INDEX IX_B9CentralPedido_Conta ON dbo.B9CentralPedido(Conta,Criado DESC);
CREATE TABLE dbo.B9CentralReset(
 Personagem bigint NOT NULL PRIMARY KEY CHECK(Personagem>0), Nome varchar(10) NOT NULL,
 Conta bigint NOT NULL CHECK(Conta>0), Membro int NOT NULL CHECK(Membro>0),
 Modo varchar(9) NOT NULL CHECK(Modo IN ('manual','auto','parado')),
 Base int NOT NULL CHECK(Base>=0), LimiteZen int NOT NULL CHECK(LimiteZen>0),
 Solicitado datetime2(3) NOT NULL, Pedido uniqueidentifier NOT NULL UNIQUE
);
CREATE TABLE dbo.B9CentralPremio(
 Premio uniqueidentifier NOT NULL PRIMARY KEY, Membro int NOT NULL, Conta bigint NOT NULL,
 Categoria varchar(15) NOT NULL CHECK(Categoria IN ('evento','boss','ranking','missao','conquista','indicacao','temporada','compensacao')),
 Edicao varchar(48) NOT NULL, GP int NOT NULL CHECK(GP>0), Emissor int NOT NULL,
 Emissao datetime2(3) NOT NULL, Validade datetime2(3) NOT NULL, Entrega datetime2(3) NULL,
 CHECK(Validade>Emissao AND (Entrega IS NULL OR (Entrega>=Emissao AND Entrega<Validade))),
 UNIQUE(Membro,Categoria,Edicao), UNIQUE(Conta,Categoria,Edicao)
);
-- Só um operador local pode registrar uma validação técnica. Não há rota HTTP para produzir laudos.
CREATE TABLE dbo.B9CentralLaudo(
 Codigo uniqueidentifier NOT NULL PRIMARY KEY, Tipo varchar(8) NOT NULL CHECK(Tipo IN ('reset','item')),
 Membro int NOT NULL, Conta bigint NOT NULL, Personagem bigint NOT NULL, Assinatura binary(32) NOT NULL,
 Permanentes int NULL, Atributos nvarchar(100) NULL,
 Origem nvarchar(120) NOT NULL, Criado datetime2(3) NOT NULL, Validade datetime2(3) NOT NULL,
 Usado datetime2(3) NULL, CHECK(Validade>Criado AND LEN(Origem)>0),
 CHECK((Tipo='reset' AND Permanentes IS NOT NULL AND Permanentes>=0 AND Atributos IS NULL)
    OR (Tipo='item' AND Permanentes IS NULL AND Atributos IS NOT NULL AND LEN(Atributos)>0))
);
CREATE UNIQUE INDEX UX_B9CentralLaudo_Ativo ON dbo.B9CentralLaudo(Tipo,Conta,Personagem,Assinatura) WHERE Usado IS NULL;
CREATE TABLE dbo.B9CentralLote(
 Lote uniqueidentifier NOT NULL PRIMARY KEY, Membro int NOT NULL, Conta bigint NOT NULL,
 Item int NOT NULL CHECK(Item>=0), Unidades int NOT NULL CHECK(Unidades IN (1,10,20,30)),
 Atributos nvarchar(100) NOT NULL, Estado varchar(10) NOT NULL CHECK(Estado IN ('banco','oferta','agrupado','sacado','desfeito')),
 Criado datetime2(3) NOT NULL
);
CREATE INDEX IX_B9CentralLote_Dono ON dbo.B9CentralLote(Conta,Estado);
-- As unidades são indivisíveis. O conteúdo original é opaco para o painel.
CREATE TABLE dbo.B9CentralBem(
 Unidade uniqueidentifier NOT NULL PRIMARY KEY REFERENCES dbo.B9CentralLaudo(Codigo),
 Lote uniqueidentifier NOT NULL REFERENCES dbo.B9CentralLote(Lote),
 Item int NOT NULL, Conteudo varbinary(25) NOT NULL, Origem tinyint NOT NULL, Recebido bigint NOT NULL,
 Vencimento bigint NOT NULL, Retirada datetime2(3) NULL, CHECK(DATALENGTH(Conteudo)=25)
);
CREATE INDEX IX_B9CentralBem_Lote ON dbo.B9CentralBem(Lote);
CREATE TABLE dbo.B9CentralOferta(
 Oferta uniqueidentifier NOT NULL PRIMARY KEY, Lote uniqueidentifier NOT NULL REFERENCES dbo.B9CentralLote(Lote),
 Vendedor bigint NOT NULL, Titular int NOT NULL, Comprador bigint NULL, Destino int NULL,
 Modalidade varchar(7) NOT NULL CHECK(Modalidade IN ('direta','leilao')), Minimo int NOT NULL CHECK(Minimo>0),
 Lance int NULL, TaxaPct int NOT NULL CHECK(TaxaPct BETWEEN 0 AND 99),
 Criada datetime2(3) NOT NULL, Fim datetime2(3) NOT NULL, Encerrada datetime2(3) NULL,
 Situacao varchar(10) NOT NULL CHECK(Situacao IN ('aberta','cancelada','vendida','expirada')),
 CHECK(Fim>Criada AND (Comprador IS NULL OR Comprador<>Vendedor)),
 CHECK((Comprador IS NULL AND Destino IS NULL AND Lance IS NULL) OR
       (Comprador IS NOT NULL AND Destino IS NOT NULL AND Lance IS NOT NULL AND Lance>=Minimo))
);
CREATE UNIQUE INDEX UX_B9CentralOferta_Aberta ON dbo.B9CentralOferta(Lote) WHERE Situacao='aberta';
COMMIT;
