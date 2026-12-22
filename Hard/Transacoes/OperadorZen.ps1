#requires -Version 5.1
# Operador exclusivamente local. Nenhum site chama este arquivo.
[CmdletBinding(DefaultParameterSetName='Movimento')]
param(
    [Parameter(Mandatory,ParameterSetName='Isolado')][switch]$Isolado,
    [Parameter(Mandatory,ParameterSetName='Historico')][switch]$Historico,
    [Parameter(Mandatory,ParameterSetName='Historico')]
    [Parameter(Mandatory,ParameterSetName='Movimento')]
    [ValidatePattern('\A[a-zA-Z0-9]{4,10}\z')][string]$Conta,
    [Parameter(Mandatory,ParameterSetName='Movimento')]
    [ValidatePattern('\A[a-zA-Z0-9]{1,10}\z')][string]$Personagem,
    [Parameter(Mandatory,ParameterSetName='Movimento')]
    [ValidateSet('Depositar','Sacar')][string]$Sentido,
    [Parameter(Mandatory,ParameterSetName='Movimento')]
    [ValidatePattern('\A[1-9][0-9]{0,8}\z')][string]$Quantidade,
    [Parameter(Mandatory,ParameterSetName='Movimento')]
    [Parameter(ParameterSetName='Historico')][guid]$Referencia=[guid]::Empty,
    [Parameter(ParameterSetName='Movimento')][ValidateRange(1,999999999)][int]$TetoMochila=999999999,
    [Parameter(ParameterSetName='Movimento')][ValidateRange(1,999999999)][int]$TetoBau=999999999,
    [Parameter(ParameterSetName='Movimento')][switch]$Aplicar
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$sim=$PSCmdlet.ParameterSetName -eq 'Isolado'
$hist=$PSCmdlet.ParameterSetName -eq 'Historico'
if($sim -and !$Isolado){throw 'Informe -Isolado para o ensaio.'}
if($hist -and !$Historico){throw 'Informe -Historico para a consulta.'}
if(!$sim -and !$hist -and $Referencia -eq [Guid]::Empty){throw 'Forneça uma referência válida e guarde-a para conferir a operação.'}

function Assert-ZenManutencao {
    $impedem='DataServer','EXDataServer','JoinServer','ConnectServer','ChatServer','GameServer','GameServerCS',
        'MuEditor','Server Manager - StartUp','Server Manager Modern','server-manager','PortalHard','PortalMU','PortalTeste'
    $ativos=@(Get-Process -ErrorAction Stop | Where-Object {$_.ProcessName -in $impedem})
    if($ativos.Count){throw 'Manutenção indisponível. Feche os mundos, serviços do MU, gerenciador, portal e editor. Mantenha o SQL Server.'}
}

function Invoke-ZenLote([int]$Modo,[Guid]$Chave,[int]$Tipo,[int]$Valor,$Antes=$null){
    if(!$sim -and $Modo -ne 2){Assert-ZenManutencao}
    $tx=$cn.BeginTransaction([Data.IsolationLevel]::Serializable)
    $cmd=$cn.CreateCommand()
    try{
        $cmd.Transaction=$tx
        $cmd.CommandTimeout=10
        $cmd.CommandText=$sql
        $cmd.Parameters.Add('@modo',[Data.SqlDbType]::TinyInt).Value=$Modo
        $cmd.Parameters.Add('@ref',[Data.SqlDbType]::UniqueIdentifier).Value=$(if($Chave -eq [guid]::Empty){[DBNull]::Value}else{$Chave})
        $cmd.Parameters.Add('@conta',[Data.SqlDbType]::VarChar,10).Value=$Conta
        $cmd.Parameters.Add('@nome',[Data.SqlDbType]::VarChar,10).Value=[string]$Personagem
        $cmd.Parameters.Add('@sentido',[Data.SqlDbType]::TinyInt).Value=$Tipo
        $cmd.Parameters.Add('@valor',[Data.SqlDbType]::Int).Value=$Valor
        $cmd.Parameters.Add('@tetoM',[Data.SqlDbType]::Int).Value=$TetoMochila
        $cmd.Parameters.Add('@tetoB',[Data.SqlDbType]::Int).Value=$TetoBau
        $campos=@{preMembro='Membro';preAc='AccountIndex';preCi='CharacterIndex';preM='MochilaAntes';preB='BauAntes'}
        foreach($nomeCampo in $campos.Keys){
            $val=[DBNull]::Value
            if($null -ne $Antes){$val=$Antes.($campos[$nomeCampo])}
            $cmd.Parameters.Add(('@'+$nomeCampo),[Data.SqlDbType]::BigInt).Value=$val
        }
        $rd=$cmd.ExecuteReader()
        try{
            $linhas=@(while($rd.Read()){
                $d=[ordered]@{}
                for($i=0;$i -lt $rd.FieldCount;$i++){$d[$rd.GetName($i)]=$rd.GetValue($i)}
                [pscustomobject]$d
            })
            if($rd.NextResult()){throw 'O lote devolveu resultados adicionais.'}
        }finally{$rd.Dispose()}
        if($Modo -ne 2){
            if($linhas.Count -ne 1 -or $linhas[0].Referencia -ne $Chave){throw 'Resultado de Zen inconclusivo.'}
            $r=$linhas[0]
            if($r.Estado -ne 'Repetido' -and (($Modo -eq 1 -and $r.Estado -ne 'Confirmado') -or
                ($Modo -eq 0 -and $r.Estado -ne 'Previa'))){throw 'Estado de movimento inesperado.'}
            $delta=if($Tipo -eq 1){-$Valor}else{$Valor}
            if(([long]$r.MochilaDepois-$r.MochilaAntes) -ne $delta -or
               ([long]$r.BauAntes-$r.BauDepois) -ne $delta){throw 'Soma do recibo divergente.'}
            if($r.Estado -eq 'Confirmado' -and !$sim){Assert-ZenManutencao}
        }
        $tx.Commit()
        $linhas
    }finally{
        try{if($null -ne $tx.Connection){$tx.Rollback()}}finally{$tx.Dispose();$cmd.Dispose()}
    }
}

function Invoke-ZenFixture([string]$Texto){
    if(!$sim -or $cn.Database -ne 'tempdb'){throw 'Banco de ensaio incorreto.'}
    $q=$cn.CreateCommand()
    try{
        $q.CommandTimeout=8
        $q.CommandText=$Texto
        [void]$q.ExecuteNonQuery()
    }finally{$q.Dispose()}
}
function Assert-ZenRecusa([int]$Erro,[scriptblock]$Acao){
    try{[void](& $Acao)}
    catch{
        $e=$_.Exception
        while($e -and !($e -is [Data.SqlClient.SqlException])){$e=$e.InnerException}
        if(!$e -or $e.Number -ne $Erro){throw}
        return
    }
    throw "A recusa $Erro não ocorreu."
}

$sql=[IO.File]::ReadAllText("$PSScriptRoot\OperadorZen.Movimento.sql")
if($sim){
    $Conta='TesteZen'
    $Personagem='FichaZen'
    $destino='tempdb'
    # Apenas mapeamentos fixos. Nenhuma entrada de conta compõe o texto SQL.
    $sql=[regex]::Replace($sql,'(?s)-- INICIO_ESQUEMA_LOCAL.*?-- FIM_ESQUEMA_LOCAL',
        "IF DB_NAME()<>N'tempdb' THROW 51390,'Ensaio fora da base temporaria.',1;")
    $sql=$sql.Replace('[dbo].[','[#ZEN_')
    $ddl=[IO.File]::ReadAllText("$PSScriptRoot\OperadorZen.Recibos.sql") -split '-- DDL_RECIBO'
    if($ddl.Count -ne 2){throw 'Modelo de recibo inválido.'}
    $tabela=$ddl[1].Replace('[dbo].[B9ZenRecibo]','[#ZEN_B9ZenRecibo]')
    if(($sql+$tabela) -match '(?i)\bdbo\b|\bMuOnline\b|\bEXEC(?:UTE)?\b|\bUSE\b' -or
        $sql -notmatch '#ZEN_Character' -or $tabela -notmatch 'CREATE TABLE \[#ZEN_B9ZenRecibo\]'){
        throw 'Revise o isolamento do lote.'
    }
}else{
    $destino='MuOnline'
}
$cn=[Data.SqlClient.SqlConnection]::new("Data Source=lpc:(local);Initial Catalog=$destino;Integrated Security=SSPI;Connect Timeout=5;Pooling=False;Enlist=False;Application Name=MU B9 Operador Zen")
try{
    $cn.Open()
    if($cn.Database -ne $destino){throw 'Base local inesperada.'}
    if($sim){
        $baseTeste=@'
IF DB_NAME()<>N'tempdb' OR ISNULL(CONVERT(nvarchar(40),CONNECTIONPROPERTY('net_transport')),N'')<>N'Shared memory'
    THROW 51390,'Ensaio exige tempdb local.',1;
CREATE TABLE #ZEN_MEMB_INFO(memb_guid int,memb___id varchar(10),bloc_code char(1),ctl1_code char(1));
CREATE TABLE #ZEN_MEMB_STAT(ConnectStat tinyint);
CREATE TABLE #ZEN_RestoreOffline([Status] int);
CREATE TABLE #ZEN_PersonalShopRenewalList([Status] int);
CREATE TABLE #ZEN_AccountLockout([Account] varchar(10),AccountIndex bigint,[State] int,Inventory int,Warehouse int,Trade int);
CREATE TABLE #ZEN_AccountCharacter(Id varchar(10),AccountIndex bigint,
    GameID1 varchar(10),GameID2 varchar(10),GameID3 varchar(10),GameID4 varchar(10),GameID5 varchar(10),
    GameID6 varchar(10),GameID7 varchar(10),GameID8 varchar(10),GameID9 varchar(10),GameID10 varchar(10),
    CharacterIndex_1 bigint,CharacterIndex_2 bigint,CharacterIndex_3 bigint,CharacterIndex_4 bigint,CharacterIndex_5 bigint,
    CharacterIndex_6 bigint,CharacterIndex_7 bigint,CharacterIndex_8 bigint,CharacterIndex_9 bigint,CharacterIndex_10 bigint);
CREATE TABLE #ZEN_Character(CharacterIndex bigint,AccountID varchar(10),Name varchar(10),Money int,CtlCode tinyint,Inventory binary(2));
-- Saldo 1333 induz falha depois da primeira gravacao, ainda dentro da transacao.
CREATE TABLE #ZEN_warehouse(AccountIndex bigint,AccountID varchar(10),Money int CHECK(Money<>1333),pw smallint,Items binary(2));
INSERT #ZEN_MEMB_INFO VALUES(10,'TesteZen','0','0');
INSERT #ZEN_AccountCharacter(Id,AccountIndex,GameID1,CharacterIndex_1) VALUES('TesteZen',24,'FichaZen',-1);
INSERT #ZEN_Character VALUES(32,'TesteZen','FichaZen',8000,0,0xA001);
INSERT #ZEN_warehouse VALUES(24,'TesteZen',1000,0,0xB002);
'@
        Invoke-ZenFixture ($baseTeste+[Environment]::NewLine+$tabela)
        $id=[guid]::NewGuid()
        $antes=Invoke-ZenLote 0 $id 1 333
        Assert-ZenRecusa 547 {Invoke-ZenLote 1 $id 1 333 $antes}
        $antes=Invoke-ZenLote 0 $id 1 500
        if($antes.MochilaAntes -ne 8000 -or $antes.BauAntes -ne 1000){throw 'Falha parcial não revertida.'}
        $dep=Invoke-ZenLote 1 $id 1 500 $antes
        $rep=Invoke-ZenLote 1 $id 1 500 $antes
        if($dep.MochilaDepois -ne 7500 -or $dep.BauDepois -ne 1500 -or $rep.Estado -ne 'Repetido'){throw 'Depósito ou repetição divergente.'}
        Assert-ZenRecusa 51316 {Invoke-ZenLote 1 $id 1 501 $antes}
        $id2=[guid]::NewGuid()
        Assert-ZenRecusa 51323 {Invoke-ZenLote 1 $id2 1 100 $antes}
        Assert-ZenRecusa 51322 {Invoke-ZenLote 0 $id2 2 1501}
        Invoke-ZenFixture "INSERT #ZEN_MEMB_STAT VALUES(1);"
        Assert-ZenRecusa 51317 {Invoke-ZenLote 0 $id2 2 1500}
        Invoke-ZenFixture "UPDATE #ZEN_MEMB_STAT SET ConnectStat=0; INSERT #ZEN_PersonalShopRenewalList VALUES(1);"
        Assert-ZenRecusa 51317 {Invoke-ZenLote 0 $id2 2 1500}
        Invoke-ZenFixture "UPDATE #ZEN_PersonalShopRenewalList SET [Status]=0; UPDATE #ZEN_warehouse SET pw=11;"
        Assert-ZenRecusa 51319 {Invoke-ZenLote 0 $id2 2 1500}
        Invoke-ZenFixture "UPDATE #ZEN_warehouse SET pw=0; UPDATE #ZEN_AccountCharacter SET CharacterIndex_1=47;"
        Assert-ZenRecusa 51321 {Invoke-ZenLote 0 $id2 2 1500}
        Invoke-ZenFixture "UPDATE #ZEN_AccountCharacter SET CharacterIndex_1=32;"
        $TetoMochila=8999
        Assert-ZenRecusa 51322 {Invoke-ZenLote 0 $id2 2 1500}
        $TetoMochila=999999999
        $prev=Invoke-ZenLote 0 $id2 2 1500
        $saque=Invoke-ZenLote 1 $id2 2 1500 $prev
        $recibos=@(Invoke-ZenLote 2 ([guid]::Empty) 0 0)
        if($saque.MochilaDepois -ne 9000 -or $saque.BauDepois -ne 0 -or $recibos.Count -ne 2){throw 'Saldo final ou histórico divergente.'}
        Invoke-ZenFixture "IF NOT EXISTS (SELECT 1 FROM #ZEN_Character WHERE Money=9000 AND Inventory=0xA001) OR NOT EXISTS (SELECT 1 FROM #ZEN_warehouse WHERE Money=0 AND Items=0xB002) THROW 51391,'Marcadores alterados.',1;"
        [pscustomobject]@{Ambiente='tempdb';RecibosFicticios=$recibos.Count;TotalZenFicticio=9000;Recusas=9;RepeticaoSemCobranca=$true;Reversao=$true}
        return
    }
    if($hist){
        Invoke-ZenLote 2 $Referencia 0 0
        return
    }
    $direcao=if($Sentido -eq 'Depositar'){1}else{2}
    $previa=Invoke-ZenLote 0 $Referencia $direcao ([int]$Quantidade)
    if($previa.Estado -eq 'Repetido'){$previa;return}
    Write-Host "$Conta / $Personagem · $Sentido $Quantidade Zen · $Referencia"
    Write-Host "Mochila $($previa.MochilaAntes) → $($previa.MochilaDepois) · Baú $($previa.BauAntes) → $($previa.BauDepois)"
    if(!$Aplicar){'Prévia concluída sem movimentação.';return}
    if(![Environment]::UserInteractive -or [Console]::IsInputRedirected -or $Host.Name -ne 'ConsoleHost'){
        throw 'A confirmação deve ser feita em um console local interativo.'
    }
    $relogio=[Diagnostics.Stopwatch]::StartNew()
    $texto="AUTORIZO $Sentido $Quantidade $Conta $Personagem $Referencia"
    $resposta=Read-Host "Digite exatamente $texto"
    if($resposta -cne $texto -or $relogio.Elapsed.TotalSeconds -gt 120){throw 'Confirmação ausente ou vencida. Nenhum movimento solicitado.'}
    try{
        Invoke-ZenLote 1 $Referencia $direcao ([int]$Quantidade) $previa
    }catch{
        Write-Warning "Antes de qualquer nova tentativa confira -Historico -Conta $Conta -Referencia $Referencia. Nunca refaça o pedido com uma chave diferente."
        throw
    }
}finally{$cn.Dispose()}
