#requires -Version 5.1
# Uma amostra do saldo gravado. Não representa renda, gasto nem transações individuais.
[CmdletBinding()]
param([long]$AlertaVariacaoZen=100000000)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
if($AlertaVariacaoZen -lt 1){throw 'O limiar de alerta precisa ser positivo.'}
$root=Split-Path -Parent $PSScriptRoot
$base=Join-Path $root 'Monitoramento'
$folder=Join-Path $base 'Economia'
$utf=[Text.UTF8Encoding]::new($false,$true)
$inv=[Globalization.CultureInfo]::InvariantCulture
Add-Type -AssemblyName System.Web.Extensions
$js=[Web.Script.Serialization.JavaScriptSerializer]::new()

function Get-ZenSample {
    $cn=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=MuOnline;Integrated Security=SSPI;Connect Timeout=3;Pooling=False;Application Name=Medicao local B9')
    try{
        $cn.Open()
        $cmd=$cn.CreateCommand()
        $cmd.CommandTimeout=4
        # Uma instrução em autocommit com leitura serializável. Não ativa snapshot na instância.
        # Tabela vazia tem saldo 0. Valor NULL numa linha existente invalida a amostra.
        $cmd.CommandText=@'
SET DEADLOCK_PRIORITY LOW;
SET LOCK_TIMEOUT 1000;
SELECT SYSUTCDATETIME(),
 (SELECT CASE WHEN COUNT_BIG(*)=0 THEN CONVERT(bigint,0) WHEN COUNT_BIG(Money)=COUNT_BIG(*) THEN SUM(CONVERT(bigint,Money)) END FROM dbo.[Character] WITH (HOLDLOCK)),
 (SELECT CASE WHEN COUNT_BIG(*)=0 THEN CONVERT(bigint,0) WHEN COUNT_BIG(Money)=COUNT_BIG(*) THEN SUM(CONVERT(bigint,Money)) END FROM dbo.warehouse WITH (HOLDLOCK)),
 (SELECT CASE WHEN COUNT_BIG(*)=0 THEN CONVERT(bigint,0) WHEN COUNT_BIG(Money)=COUNT_BIG(*) THEN SUM(CONVERT(bigint,Money)) END FROM dbo.ExtWarehouse WITH (HOLDLOCK)),
 (SELECT COUNT_BIG(*) FROM dbo.MEMB_INFO WITH (HOLDLOCK));
'@
        $r=$cmd.ExecuteReader()
        try{
            if(!$r.Read()){throw 'Amostra ausente'}
            $ts=[datetime]::SpecifyKind($r.GetDateTime(0),[DateTimeKind]::Utc)
            $a=$r.GetInt64(1);$b=$r.GetInt64(2);$c=$r.GetInt64(3)
            $sum=[long]([decimal]$a+$b+$c)
            return [ordered]@{utc=$ts.ToString('o',$inv);personagens=$a;baus=$b;extras=$c;total=$sum;contas=$r.GetInt64(4)}
        }finally{$r.Dispose()}
    }catch{throw 'Sem amostra consistente do MuOnline. Confira a instância, o acesso, os campos Money e os bloqueios.'}
    finally{$cn.Dispose()}
}
function Test-ZenRow([string]$line,[string]$month){
    $v=$js.DeserializeObject($line)
    if($v.Count -ne 6 -or $v['utc'] -isnot [string] -or !$v['utc'].EndsWith('Z')){throw 'Formato de amostra inválido.'}
    foreach($k in 'personagens','baus','extras','total','contas'){
        if(($v[$k] -isnot [int] -and $v[$k] -isnot [long]) -or $v[$k] -lt 0){throw 'Valor de amostra inválido.'}
    }
    if(([decimal]$v['personagens']+$v['baus']+$v['extras']) -ne $v['total']){throw 'Soma de saldos inconsistente.'}
    $ts=[datetime]::ParseExact($v['utc'],'o',$inv,[Globalization.DateTimeStyles]::RoundtripKind)
    if($ts.ToString('yyyyMM',$inv) -ne $month){throw 'Mês de amostra incorreto.'}
    return $v
}
function Assert-ZenPath([string]$path){
    if([IO.File]::GetAttributes($path) -band [IO.FileAttributes]::ReparsePoint){throw 'Link inesperado na área de medições.'}
}
[void][IO.Directory]::CreateDirectory($base)
Assert-ZenPath $base
if(![IO.Directory]::Exists($folder)){
    # Restringe somente o novo diretório da série ao operador atual e SYSTEM.
    $acl=[Security.AccessControl.DirectorySecurity]::new()
    $acl.SetAccessRuleProtection($true,$false)
    $user=[Security.Principal.WindowsIdentity]::GetCurrent().User
    foreach($sid in $user,([Security.Principal.SecurityIdentifier]::new('S-1-5-18'))){
        $rule=[Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','ContainerInherit,ObjectInherit','None','Allow')
        $acl.AddAccessRule($rule)
    }
    [void][IO.Directory]::CreateDirectory($folder,$acl)
}
Assert-ZenPath $folder
$guard=Join-Path $folder 'zen.lock'
if([IO.File]::Exists($guard)){Assert-ZenPath $guard}
$lock=[IO.File]::Open($guard,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
try{
    $sample=Get-ZenSample
    $str=$js.Serialize($sample)
    $month=$sample.utc.Substring(0,7).Replace('-','')
    $current=Test-ZenRow $str $month
    $dst=Join-Path $folder "$month.jsonl"
    $files=@(Get-ChildItem -LiteralPath $folder -File -Filter '*.jsonl' | Where-Object { $_.Name -match '^\d{4}(?:0[1-9]|1[012])\.jsonl$' } | Sort-Object Name -Descending)
    $prev=$null
    $body=''
    if($files.Count){
        $last=$files[0]
        Assert-ZenPath $last.FullName
        if($last.Length -gt 16MB){throw 'Arquivo de amostras acima do limite de leitura do painel.'}
        $data=[IO.File]::ReadAllText($last.FullName,$utf)
        if(!$data.EndsWith([Environment]::NewLine)){throw 'Linha interrompida. Confira a série antes de continuar.'}
        $lines=$data.TrimEnd().Split([char]10)
        foreach($line in $lines){
            $v=Test-ZenRow $line $last.BaseName
            if($null -ne $prev -and [string]::CompareOrdinal($v['utc'],$prev['utc']) -le 0){throw 'Amostras fora de ordem.'}
            $prev=$v
        }
        if($last.FullName -eq $dst){$body=$data}
    }
    $alert=$false
    if($null -ne $prev){
        if([string]::CompareOrdinal($current['utc'],$prev['utc']) -le 0){throw 'Relógio fora de ordem. Nenhum dado foi gravado.'}
        $alert=[math]::Abs([decimal]$current['total']-$prev['total']) -ge $AlertaVariacaoZen
    }
    $tmp=Join-Path $folder ([guid]::NewGuid().ToString('N')+'.tmp')
    $content=$body+$str+[Environment]::NewLine
    if($utf.GetByteCount($content) -gt 16MB){throw 'O próximo registro excede o limite de leitura do painel.'}
    [IO.File]::WriteAllText($tmp,$content,$utf)
    if($body.Length){
        if(![string]::Equals([IO.File]::ReadAllText($dst,$utf),$body,[StringComparison]::Ordinal)){throw 'Alteração concorrente da série.'}
        [IO.File]::Replace($tmp,$dst,[NullString]::Value)
    }else{ [IO.File]::Move($tmp,$dst) }
    [pscustomobject]@{utc=$sample.utc;alerta=$alert}
}finally{$lock.Dispose()}
