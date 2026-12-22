-- PROPOSTA. Não altera tabelas do emulador nem instala procedimentos.
-- O parâmetro externo @MigracaoAprovada bit não é fornecido pelo portal nem pelo operador de fila.
-- A instalação exige decisão administrativa separada. Sem população automática e sem concessão de direitos.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF ISNULL(@MigracaoAprovada,0)<>1 OR DB_NAME()<>N'MuOnline'
 OR ISNULL(CONVERT(nvarchar(50),CONNECTIONPROPERTY('net_transport')),N'')<>N'Shared memory'
 OR @@TRANCOUNT<>0
 THROW 52100, 'Migracao nao autorizada, banco ou sessao incorretos.', 1;
BEGIN TRANSACTION;

-- Identidade estável por pessoa, vinda de uma fonte externa ao cliente.
-- Mais de uma conta pode ter a mesma pessoa. E-mail ou HWID por si só não servem.
CREATE TABLE dbo.HardGP_Pessoa(
 Membro int NOT NULL PRIMARY KEY CHECK (Membro>0),
 LoginMU varchar(10) NOT NULL UNIQUE,
 Pessoa uniqueidentifier NOT NULL CHECK (Pessoa<>'00000000-0000-0000-0000-000000000000'),
 VerificadaUTC datetime2(7) NOT NULL,
 Ativa bit NOT NULL DEFAULT (0)
);

-- Uma versão de política nunca é reutilizada. O emissor deve criar uma nova chave quando a regra mudar.
CREATE TABLE dbo.HardGP_Politica(
 Id uniqueidentifier NOT NULL PRIMARY KEY,
 Fonte varchar(20) NOT NULL CHECK (Fonte IN ('nivel-400','primeiro-reset','indicacao')),
 GP int NOT NULL CHECK (GP>0),
 Meta int NOT NULL CHECK (Meta>0),
 HorasMinimas int NOT NULL CHECK (HorasMinimas>=0),
 LimiteConvites int NOT NULL CHECK (LimiteConvites>=0),
 InicioUTC datetime2(7) NOT NULL,
 FimUTC datetime2(7) NOT NULL,
 Aprovacao uniqueidentifier NOT NULL,
 Ativa bit NOT NULL DEFAULT (0),
 CHECK (InicioUTC<FimUTC),
 CHECK ((Fonte='indicacao' AND HorasMinimas>0 AND LimiteConvites>0)
     OR (Fonte<>'indicacao' AND HorasMinimas=0 AND LimiteConvites=0 AND
         ((Fonte='nivel-400' AND Meta=400) OR (Fonte='primeiro-reset' AND Meta=1))))
);

-- Só um produtor confiável de fatos do servidor poderá emitir atestados.
-- Ele precisa verificar ciclo, contas alternativas, unicidade de pessoa, atividade e origem dos resets.
CREATE TABLE dbo.HardGP_Atestado(
 Id uniqueidentifier NOT NULL PRIMARY KEY,
 Politica uniqueidentifier NOT NULL REFERENCES dbo.HardGP_Politica(Id),
 Destino int NOT NULL REFERENCES dbo.HardGP_Pessoa(Membro),
 Origem int NOT NULL REFERENCES dbo.HardGP_Pessoa(Membro),
 PessoaDestino uniqueidentifier NOT NULL,
 PessoaOrigem uniqueidentifier NOT NULL,
 Personagem bigint NOT NULL CHECK (Personagem>0),
 VinculoUTC datetime2(7) NULL,
 SemProgressoAnterior bit NOT NULL DEFAULT (0),
 HorasAtivasAposVinculo int NOT NULL DEFAULT (0) CHECK (HorasAtivasAposVinculo>=0),
 ResetsAposVinculo int NOT NULL DEFAULT (0) CHECK (ResetsAposVinculo>=0),
 MomentoUTC datetime2(7) NOT NULL,
 EmitidoUTC datetime2(7) NOT NULL,
 ExpiraUTC datetime2(7) NOT NULL,
 Fato uniqueidentifier NOT NULL,
 Aprovado bit NOT NULL DEFAULT (0),
 CHECK (MomentoUTC<=EmitidoUTC AND EmitidoUTC<ExpiraUTC),
 CHECK ((Origem=Destino AND PessoaOrigem=PessoaDestino AND VinculoUTC IS NULL)
   OR (Origem<>Destino AND PessoaOrigem<>PessoaDestino AND VinculoUTC IS NOT NULL AND VinculoUTC<MomentoUTC))
);

-- Origem é o convidado nas indicações e o próprio titular nos marcos únicos.
-- As chaves impedem o reenvio com outro ID, outra conta ou outra versão da mesma política.
CREATE TABLE dbo.HardGP_Recibo(
 Atestado uniqueidentifier NOT NULL PRIMARY KEY REFERENCES dbo.HardGP_Atestado(Id),
 Politica uniqueidentifier NOT NULL REFERENCES dbo.HardGP_Politica(Id),
 Fonte varchar(20) NOT NULL,
 Fato uniqueidentifier NOT NULL,
 Destino int NOT NULL,
 Origem int NOT NULL,
 PessoaDestino uniqueidentifier NOT NULL,
 PessoaOrigem uniqueidentifier NOT NULL,
 GP int NOT NULL CHECK (GP>0),
 SaldoAnterior int NOT NULL CHECK (SaldoAnterior>=0),
 SaldoPosterior int NOT NULL,
 PagoUTC datetime2(7) NOT NULL,
 Operador sysname NOT NULL,
 UNIQUE (Fonte,Fato),
 UNIQUE (Fonte,Origem),
 UNIQUE (Fonte,PessoaOrigem),
 CHECK (CONVERT(bigint,SaldoAnterior)+GP=SaldoPosterior)
);
CREATE INDEX IX_HardGP_Recibo_Indicador ON dbo.HardGP_Recibo(Fonte,PessoaDestino);
COMMIT TRANSACTION;
