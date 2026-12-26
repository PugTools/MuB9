#requires -Version 5.1
# Extrai as consultas da versão em disco. O SQL descreve colunas, sem executar o texto.
$ErrorActionPreference='Stop'
function Get-TrechoConsulta([string]$Arquivo,[string]$Inicio){
 $s=[IO.File]::ReadAllText((Join-Path $PSScriptRoot $Arquivo))
 $pos=$s.IndexOf($Inicio,[StringComparison]::Ordinal)
 if($pos -lt 0 -or $s.LastIndexOf($Inicio,[StringComparison]::Ordinal) -ne $pos){throw "Revise o marcador de $Arquivo"}
 $pos+=$Inicio.Length
 $fim=$s.IndexOf('"',$pos)
 if($fim -le $pos){throw "Consulta incompleta em $Arquivo"}
 $s.Substring($pos,$fim-$pos)
}
$base=Get-TrechoConsulta 'ProgressoConta.cs' 'const string DonosProgresso = @"'
$consultas=[ordered]@{
 RecibosZen=$base+(Get-TrechoConsulta 'ExtratoZen.cs' 'const string ConsultaRecibosZen=@"')
 BancoZen=Get-TrechoConsulta 'OperacaoHard.cs' 'var bancoZen=OpLer(@"'
 ProgressoConvite=Get-TrechoConsulta 'CarteiraConta.cs' 'cmd.CommandText=@"'
 ExtratoZen=$base+(Get-TrechoConsulta 'ExtratoZen.cs' 'const string ConsultaSaldosZen=@"')
 Castelo=Get-TrechoConsulta 'Castelo.cs' 'const string CicloCasteloSql=@"'
 Joias=$base+(Get-TrechoConsulta 'JoiasConta.cs' 'const string JoiasContaSql=@"')
 Metas=Get-TrechoConsulta 'MetasConta.cs' 'const string MetasContaSql=@"'
 Reset=$base+(Get-TrechoConsulta 'ResetConta.cs' 'Rows(DonosProgresso+@"')
 Mercado=(Get-TrechoConsulta 'Mercado.cs' 'const string LerLojaSql=@"')+'m.memb___id=@u ORDER BY c.Name,v.Slot'
 Permissao=Get-TrechoConsulta 'SenhaConta.cs' 'const string SqlPermitirSenha=@"'
 Gremory=$base+(Get-TrechoConsulta 'ProgressoConta.cs' 'var gremory=SerieProgresso(s,@"')
 Personagens=Get-TrechoConsulta 'Api.cs' 'var chars=Rows(@"'
}
$c=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=MuOnline;Integrated Security=SSPI;Connect Timeout=5;Pooling=False;Application Name=Metadados do portal')
try{
 $c.Open()
 foreach($nome in $consultas.Keys){
  $q=$c.CreateCommand()
  $q.CommandTimeout=10
  $q.CommandText="SELECT column_ordinal,system_type_name,error_number,error_message FROM sys.dm_exec_describe_first_result_set(@consulta,N'@u varchar(10),@base date',0) ORDER BY column_ordinal"
  $q.Parameters.Add('@consulta',[Data.SqlDbType]::NVarChar,-1).Value=$consultas[$nome]
  $r=$q.ExecuteReader()
  $tipos=@()
  try{
   while($r.Read()){
    if(!$r.IsDBNull(2)){throw "Erro de esquema em $nome. $($r[3])"}
    $tipos+=$r.GetString(1)
   }
  }finally{$r.Close();$q.Dispose()}
  if(!$tipos.Count){throw "Sem metadados em $nome"}
  if($nome -eq 'Mercado' -and ($tipos -join ',') -notmatch '^int,bigint,bigint,(n?varchar|n?char)\(\d+\),(n?varchar|n?char)\(\d+\)(,int){8}$'){
   throw "Revise tipos do mural. $($tipos -join ',')"
  }
  "$nome conferido em $($tipos.Count) colunas."
 }
}finally{$c.Dispose()}
