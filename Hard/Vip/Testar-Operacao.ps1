#requires -Version 5.1
# Prova isolada. Procedimentos reais são lidos por metadados, nunca invocados.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$raiz=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. "$PSScriptRoot\Operacao.ps1"
Add-Type -AssemblyName System.Security
Add-VipTipos
$nomes=[VipLocal]::Conferir($raiz)
$script:n=0
function Exigir-Vip([bool]$Teste,[string]$Parte){if(!$Teste){throw $Parte};$script:n++}
$teste=Join-Path $raiz ('Hard\Transacoes\Execucoes\VipLocal-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory("$teste\1")
$base='2027-01-15 12:34:00'
$agora=[datetime]::ParseExact($base,'yyyy-MM-dd HH:mm:ss',[cultureinfo]::InvariantCulture)
foreach($al in 1..3){
 foreach($d in -1,0,1,259200,259201){
  $prazo=$agora.AddSeconds($d).ToString('yyyy-MM-dd HH:mm:ss')
  $v=[VipLocal]::Resumo($nomes,$al,$prazo,$base)
  Exigir-Vip ($v.al -eq $(if($d -lt 0){0}else{$al})) 'Limite do plano'
  Exigir-Vip ($v.aviso -eq ($d -ge 0 -and $d -le 259200)) 'Aviso de tres dias'
  Exigir-Vip ($v.nome -eq $nomes[$v.al]) 'Plano trocado'
 }
}
$free=[VipLocal]::Resumo($nomes,0,$base,$base)
Exigir-Vip (!$free.validade -and !$free.aviso -and $free.al -eq 0) 'Free exibe validade'
foreach($caso in @(@(0,1,30),@(1,3,30),@(3,1,30),@(3,2,30),@(0,4,30),@(0,0,30),@(0,2,0),@(0,2,31))){
 $negado=$false
 try{[void](New-VipPlano $caso[0] $agora.AddDays(2) $agora $caso[1] $caso[2])}catch{$negado=$true}
 Exigir-Vip $negado 'Entrada não permitida'
}
$registro=[ordered]@{id=1;acao='Ativação';plano=$nomes[2];quando=$agora.ToString('s');dias=30;estado='confirmado';validade=$agora.AddDays(30).ToString('s');operador='operador de teste';referencia='referencia de teste'}
Save-VipRegistro "$teste\1\amostra.confirmado" $registro
$negado=$false
try{Save-VipRegistro "$teste\1\amostra.confirmado" $registro}catch{$negado=$true}
Exigir-Vip $negado 'Duplicata de referência'
$hist=[VipLocal]::Historico($teste,1)
Exigir-Vip ($hist.Count -eq 1 -and $hist[0].plano -eq $nomes[2]) 'Leitura da concessão'
Exigir-Vip ([VipLocal]::Historico($teste,2).Count -eq 0) 'Histórico de outra conta'
Exigir-Vip (($hist|ConvertTo-Json) -notmatch 'operador|referencia') 'Vazamento de campos internos'
# Prova de elegibilidade e unicidade do login, inclusive duplicata com bloqueio.
foreach($estado in 'unica','bloqueada','repetida','ausente','ocupada'){
 $tab=[Data.DataTable]::new()
 foreach($tipo in [int],[int],[datetime],[datetime],[int],[int]){[void]$tab.Columns.Add('col'+$tab.Columns.Count,$tipo)}
 if($estado -ne 'ausente'){[void]$tab.Rows.Add(1,0,$agora,$agora,[int]($estado -eq 'ocupada'),[int]($estado -ne 'bloqueada'))}
 if($estado -eq 'repetida'){[void]$tab.Rows.Add(2,0,$agora,$agora,0,0)}
 $fake=[pscustomobject]@{CommandText='';Dados=$tab}
 $fake|Add-Member -MemberType ScriptMethod -Name ExecuteReader -Value {return ,$this.Dados.CreateDataReader()}
 $invalida=$false
 try{$resultado=Get-VipConta $fake $true}catch{if($_.Exception.Message -notmatch 'Conta comum ativa|Conta ou categoria'){throw};$invalida=$true}
 Exigir-Vip ($invalida -eq ($estado -in 'repetida','bloqueada','ausente')) 'Conta inválida ou repetida'
 if(!$invalida){Exigir-Vip ($resultado.Ocupada -eq ($estado -eq 'ocupada')) 'Estado da sessão'}
 Exigir-Vip ($fake.CommandText -match 'WITH \(UPDLOCK,HOLDLOCK\) WHERE a\.memb___id=@conta$') 'Conferir todas as contas do login'
}
$c=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=MuOnline;Integrated Security=SSPI;Connect Timeout=5;Pooling=False;Application Name=Prova de prazos VIP B9')
try{
 $c.Open()
 $q=$c.CreateCommand()
 $q.CommandTimeout=5
 Test-VipRotinas $q
 # Apenas a matemática de soma e a resolução smalldatetime das duas rotinas conferidas.
 $q.CommandText=@'
 DECLARE @agora datetime=DATETIMEFROMPARTS(2026,12,18,5,4,31,0);
 DECLARE @conta TABLE(nivel int,fim smalldatetime);
 INSERT @conta VALUES(@al,DATEADD(day,@dias,@agora));
 DECLARE @atual int,@fim smalldatetime;
 SELECT @atual=nivel,@fim=fim FROM @conta;
 IF @atual<>0 AND @agora>@fim SET @atual=0;
 SET @fim=DATEADD(second,@seg,CASE WHEN @atual=@destino THEN CONVERT(datetime,@fim) ELSE @agora END);
 UPDATE @conta SET nivel=@destino,fim=@fim;
 SELECT fim FROM @conta;
'@
 foreach($k in '@al','@dias','@seg','@destino'){[void]$q.Parameters.Add($k,[Data.SqlDbType]::Int)}
 $t=[datetime]::new(2026,12,18,5,4,31)
 foreach($caso in @(@(0,0,2),@(2,-4,2),@(3,-2,2),@(2,8,2),@(3,3,3),@(2,2,3))){
  foreach($dias in 1,7,30){
   $a=$caso[0];$d=$caso[1];$z=$caso[2]
   $fim=$t.AddDays($d).AddSeconds(29)
   $v=New-VipPlano $a $fim $t $z $dias
   $q.Parameters['@al'].Value=$a;$q.Parameters['@dias'].Value=$d;$q.Parameters['@destino'].Value=$z;$q.Parameters['@seg'].Value=$v.Segundos
   $resultado=$q.ExecuteScalar()
   $desejado=$t.AddDays($dias+[Math]::Max($d,0)).AddSeconds(29)
   Exigir-Vip ($resultado -eq $desejado) 'Data final calculada pelo SQL'
   Exigir-Vip ([Math]::Abs(($resultado-$v.Validade).TotalSeconds) -lt 40) 'Prévia e gravação'
  }
 }
}finally{$c.Dispose()}
$saida=[ordered]@{faixas=$nomes;testes=$script:n;casosPrazoSql=18;rotinasConferidas=2;tabela='variavel local ao lote';concessaoReal=$false;pagamentos=$false}
$saida|ConvertTo-Json|Set-Content -LiteralPath "$teste\resultado.json" -Encoding UTF8
"VIP local conferido em $script:n verificações. $teste"
