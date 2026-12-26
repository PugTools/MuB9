#requires -Version 5.1
# Apuração offline e privada. Só há SELECT no MuOnline. Nenhum arquivo SQL é lido.
[CmdletBinding(DefaultParameterSetName='Fila')]
param(
 [Parameter(Mandatory=$true,ParameterSetName='Fila')][ValidateRange(1,2147483647)][int]$Membro,
 [Parameter(ParameterSetName='Fila')][switch]$Salvar,
 [Parameter(Mandatory=$true,ParameterSetName='Ler')][guid]$LerFila,
 [Parameter(Mandatory=$true,ParameterSetName='Isolado')][switch]$Isolado
)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Security
Add-Type -AssemblyName System.Web.Extensions
$hard=Split-Path -Parent $PSScriptRoot
$dados=Join-Path $hard 'Dados'
$arquivo=Join-Path $dados 'convites.bin'
$folder=Join-Path $dados 'FilaGP'
$utf=[Text.UTF8Encoding]::new($false,$true)
$ser=[Web.Script.Serialization.JavaScriptSerializer]::new()
$ser.MaxJsonLength=4000000
$ser.RecursionLimit=12
$escopo=[Security.Cryptography.DataProtectionScope]::CurrentUser
function Assert-SemMu {
 $ocupado=@('GameServer','GameServerCS','JoinServer','ConnectServer','DataServer','EXDataServer',
  'ChatServer','MuEditor','Server Manager - StartUp','Server Manager Modern','server-manager',
  'PortalHard','PortalTeste','main','1 - StartGame')
 foreach($p in [Diagnostics.Process]::GetProcesses()){
  try { if($p.ProcessName -in $ocupado){throw 'Apuração bloqueada. Há processo do MU, editor, Manager, portal ou jogo em execução.'} }
  finally { $p.Dispose() }
 }
}
function Assert-PastaGP([string]$Caminho){
 if(![IO.Directory]::Exists($Caminho) -or ([IO.File]::GetAttributes($Caminho) -band [IO.FileAttributes]::ReparsePoint)){
  throw 'Pasta local indisponível ou redirecionada.'
 }
}
function Protect-DocumentoGP($Documento){
 $bytes=$utf.GetBytes(($Documento|ConvertTo-Json -Depth 7 -Compress))
 try{ return ,([Security.Cryptography.ProtectedData]::Protect($bytes,$null,$escopo)) }
 finally{[Array]::Clear($bytes,0,$bytes.Length)}
}
function Unprotect-DocumentoGP([byte[]]$Binario){
 $clear=[Security.Cryptography.ProtectedData]::Unprotect($Binario,$null,$escopo)
 try{return ,($ser.DeserializeObject($utf.GetString($clear)))}
 finally{[Array]::Clear($clear,0,$clear.Length)}
}
function Read-DocumentoGP([string]$Caminho){
 $f=Get-Item -LiteralPath $Caminho -Force
 if($f.Length -gt 4000000 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Documento local inválido.'}
 $obj=Unprotect-DocumentoGP ([IO.File]::ReadAllBytes($Caminho))
 return ,$obj
}
function ConvertTo-InstanteGP([string]$Valor){
 $data=[datetime]::ParseExact($Valor,'o',[cultureinfo]::InvariantCulture,[Globalization.DateTimeStyles]::RoundtripKind)
 if($data.Kind -ne 'Utc' -or $data -gt [datetime]::UtcNow){throw 'Data UTC inválida.'}
 return $data
}
function Get-VinculosGP($Rows){
 if($Rows -isnot [array]){throw 'Lista de convites inválida.'}
 $donos=@{}; $codigos=@{}; $criados=@{}
 foreach($r in $Rows){
  if($r.Dono -isnot [int] -or $r.Origem -isnot [int] -or $r.Dono -lt 1 -or $r.Origem -lt 0 -or $r.Origem -eq $r.Dono -or
    $r.Codigo -cnotmatch '\A[A-F0-9]{16}\z' -or $donos.ContainsKey($r.Dono) -or $codigos.ContainsKey($r.Codigo)){
   throw 'Identidade de convite ambígua.'
  }
  $donos[$r.Dono]=$r
  $codigos[$r.Codigo]=$true
  $criados[$r.Dono]=ConvertTo-InstanteGP $r.Criado
 }
 $vistos=@{}
 foreach($r in $Rows){
  $id=$r.Dono; $caminho=@{}
  while($id -gt 0 -and !$vistos.ContainsKey($id)){
   if(!$donos.ContainsKey($id) -or $caminho.ContainsKey($id)){throw 'Ciclo ou vínculo incompleto.'}
   $caminho[$id]=$true; $id=$donos[$id].Origem
  }
  foreach($i in $caminho.Keys){$vistos[$i]=$true}
  if($r.Origem -eq 0){
   if($null -ne $r.Vinculo){throw 'Convite com data sem origem.'}
   continue
  }
  $data=ConvertTo-InstanteGP $r.Vinculo
  if($data -lt $criados[$r.Origem] -or $data -lt $criados[$r.Dono]){throw 'Cronologia de indicação inválida.'}
  $diaBase=$null;$resetBase=$null
  if($null -ne $r['DiaBase'] -or $null -ne $r['ResetBase']){
   if($r['ResetBase'] -isnot [int] -or $r['ResetBase'] -lt 0 -or $r['DiaBase'] -isnot [string]){throw 'Marco inicial inválido.'}
   $diaBase=[datetime]::ParseExact($r['DiaBase'],'yyyy-MM-dd',[cultureinfo]::InvariantCulture)
   if([math]::Abs(($diaBase-$data.Date).TotalDays) -gt 1){throw 'Data do marco incompatível.'}
   $resetBase=$r['ResetBase']
  }
  [pscustomobject]@{Destino=$r.Origem;Convidado=$r.Dono;VinculoUTC=$data.ToString('o');DiaBase=$diaBase;ResetBase=$resetBase}
 }
}
function Get-PoliticaGP {
 $regras=$ser.DeserializeObject([IO.File]::ReadAllText((Join-Path $hard 'Transacoes\limites.json'),$utf))
 $metas=$ser.DeserializeObject([IO.File]::ReadAllText((Join-Path $hard 'Eventos\metas.json'),$utf))
 if($regras.ambiente -cne 'homologacao' -or $metas.ambiente -cne 'homologacao'){throw 'Origem de referência desconhecida.'}
 foreach($nome in 'horasIndicacao','resetsIndicacao','indicacoesMaximas'){
  if($regras[$nome] -isnot [int] -or $regras[$nome] -lt 1){throw 'Limites de indicação inválidos.'}
 }
 $fontes=@{'nivel-400'='nivel';'primeiro-reset'='reset';'cem-abates'='abate';arena='abate'}
 $ativos=@{}
 foreach($m in $metas.metas){
  if(!$fontes.ContainsKey($m.id)){continue}
  $arena=$m.id -ceq 'arena'
  if($ativos.ContainsKey($m.id) -or $m.alvo -isnot [int] -or $m.alvo -lt 1 -or $m.evento -cne $fontes[$m.id] -or
    ($arena -and ($m.ciclo -cne 'diaria' -or $m.mapa -isnot [int] -or $m.mapa -ne 6)) -or
    (!$arena -and ($m.ciclo -cne 'unica' -or $null -ne $m.mapa))){
   throw 'Meta sem correspondência inequívoca.'
  }
  $ativos[$m.id]=$m
 }
 if($ativos.Count -ne $fontes.Count){throw 'Faltam referências de missão.'}
 [pscustomobject]@{Limites=$regras;Metas=$ativos}
}
function Get-MarcosGP([Data.SqlClient.SqlConnection]$Cn,[int]$Id,[int]$Mapa,$DiaBase=$null){
 $cmd=$Cn.CreateCommand()
 try {
  $cmd.CommandTimeout=10
  $cmd.CommandText=@'
;WITH conta AS (
 SELECT a.memb_guid,a.memb___id,CONVERT(date,GETDATE()) dia
 FROM dbo.MEMB_INFO a
 WHERE a.memb_guid=@id AND a.bloc_code='0' AND a.ctl1_code='0'
   AND (SELECT COUNT_BIG(*) FROM dbo.MEMB_INFO x WHERE x.memb___id=a.memb___id)=1
   AND (SELECT COUNT_BIG(*) FROM dbo.MEMB_INFO x WHERE x.memb_guid=a.memb_guid)=1
   AND NOT EXISTS (SELECT 1 FROM dbo.MEMB_STAT WHERE ISNULL(ConnectStat,1)<>0)
   AND NOT EXISTS (SELECT 1 FROM dbo.RestoreOffline)
   AND NOT EXISTS (SELECT 1 FROM dbo.PersonalShopRenewalList WHERE ISNULL([Status],1)<>0)
), personagens AS (
 SELECT c.AccountID,c.CharacterIndex,c.Name,c.cLevel,c.ResetCount,a.dia
 FROM conta a JOIN dbo.[Character] c ON c.AccountID=a.memb___id AND c.CtlCode=0
 WHERE (SELECT COUNT_BIG(*) FROM dbo.[Character] d WHERE d.Name=c.Name)=1
   AND (SELECT COUNT_BIG(*) FROM dbo.[Character] d WHERE d.CharacterIndex=c.CharacterIndex)=1
), caca AS (
 SELECT c.CharacterIndex, SUM(CONVERT(bigint,h.MonsterKillCount)) abates,
   SUM(CASE WHEN h.MapIndex=@mapa AND t.dia=c.dia THEN CONVERT(bigint,h.MonsterKillCount) ELSE 0 END) arena
 FROM personagens c JOIN dbo.T_HuntingRecord h
  ON h.CharacterIndex=c.CharacterIndex AND h.Name=c.Name AND h.AccountID=c.AccountID
 CROSS APPLY (VALUES(TRY_CONVERT(date,CONVERT(varchar(20),
   CONVERT(bigint,h.mYear)*10000+CONVERT(bigint,h.mMonth)*100+h.mDay),112))) t(dia)
 WHERE h.MonsterKillCount>=0 AND h.mMonth BETWEEN 1 AND 12 AND h.mDay BETWEEN 1 AND 31
   AND h.mYear BETWEEN 1 AND 9999 AND t.dia<=c.dia AND h.MapIndex>=0
 GROUP BY c.CharacterIndex
), periodos AS (
 SELECT t.dia,SUM(CONVERT(bigint,h.HuntingAccrueSecond)) segundos
 FROM personagens c JOIN dbo.T_HuntingRecord h
 ON h.CharacterIndex=c.CharacterIndex AND h.Name=c.Name AND h.AccountID=c.AccountID
 CROSS APPLY (VALUES(TRY_CONVERT(date,CONVERT(varchar(20),
   CONVERT(bigint,h.mYear)*10000+CONVERT(bigint,h.mMonth)*100+h.mDay),112))) t(dia)
 WHERE t.dia>@base AND t.dia<=c.dia AND h.MapIndex>=0
 AND h.mDay BETWEEN 1 AND 31 AND h.mMonth BETWEEN 1 AND 12 AND h.HuntingAccrueSecond>0 AND h.MonsterKillCount>0
 GROUP BY t.dia
)
SELECT a.memb_guid,CONVERT(char(10),a.dia,23),
       MAX(CASE WHEN c.cLevel BETWEEN 1 AND 400 THEN c.cLevel END),
       MAX(CASE WHEN c.ResetCount>=0 THEN c.ResetCount END),MAX(h.abates),MAX(h.arena),
       (SELECT COALESCE(SUM(CASE WHEN segundos BETWEEN 1 AND 86400 THEN segundos ELSE 0 END),0) FROM periodos)
FROM conta a LEFT JOIN personagens c ON c.AccountID=a.memb___id
LEFT JOIN caca h ON h.CharacterIndex=c.CharacterIndex
GROUP BY a.memb_guid,a.dia
'@
  $cmd.Parameters.Add('@base',[Data.SqlDbType]::Date).Value=$(if($null -eq $DiaBase){[DBNull]::Value}else{$DiaBase})
  $cmd.Parameters.Add('@id',[Data.SqlDbType]::Int).Value=$Id
  $cmd.Parameters.Add('@mapa',[Data.SqlDbType]::Int).Value=$Mapa
  $r=$cmd.ExecuteReader()
  try{
   if(!$r.Read() -or $r.GetInt32(0) -ne $Id){throw 'Membro indisponível, sessão ativa ou atividade offline.'}
   $m=[pscustomobject]@{
    Dia=$r.GetString(1)
    SegundosPosteriores=$r.GetInt64(6)
    Nivel=$(if(!$r.IsDBNull(2)){$r.GetInt32(2)})
    Resets=$(if(!$r.IsDBNull(3)){$r.GetInt32(3)})
    Abates=$(if(!$r.IsDBNull(4)){$r.GetInt64(4)})
    Arena=$(if(!$r.IsDBNull(5)){$r.GetInt64(5)})
   }
   if($r.Read()){throw 'Membro duplicado.'}
   return $m
  }finally{$r.Dispose()}
 }finally{$cmd.Dispose()}
}
function New-CandidatoGP([int]$Destino,[string]$Fonte,[int]$Origem,$Observado,$Meta,[string]$Pendente,
                         [string]$Ciclo='unica',$Data=$null){
 [pscustomobject][ordered]@{
  Chave=('gp/{0}/{1}/{2}/{3}' -f $Destino,$Fonte,$Origem,$Ciclo)
  Destino=$Destino;Fonte=$Fonte;Origem=$Origem;Ciclo=$Ciclo;VinculoUTC=$Data
  Observado=$Observado;Meta=$Meta;ValorGP=$null;Estado='BLOQUEADO';Motivo=$Pendente
 }
}
function Get-CandidatosGP([int]$Id,$Politica,[hashtable]$Marcos,[array]$Vinculos){
 $x=$Marcos[$Id]
 if(!$x -or $x.Dia -cnotmatch '\A[0-9]{4}-[0-9]{2}-[0-9]{2}\z'){throw 'Referência diária ausente.'}
 $restricoes='Sem política de GP aprovada ou atestado de origem e pessoa.'
 $valores=[ordered]@{'nivel-400'=$x.Nivel;'primeiro-reset'=$x.Resets;'cem-abates'=$x.Abates;'arena'=$x.Arena}
 foreach($nome in $valores.Keys){
  $m=$Politica.Metas[$nome]
  $v=$valores[$nome]
  $ciclo=if($m.ciclo -eq 'diaria'){$x.Dia}else{'unica'}
  if($null -ne $v -and $v -ge $m.alvo){
   New-CandidatoGP $Id $nome $Id $v $m.alvo $restricoes $ciclo
  }
 }
 $ligados=@($Vinculos|Where-Object {$_.Destino -eq $Id}|Sort-Object Convidado)
 if($ligados.Count -gt $Politica.Limites.indicacoesMaximas){throw 'Limite de vínculos excedido.'}
 $vistos=@{}
 foreach($v in $ligados){
  $convidado=$Marcos[$v.Convidado]
  if(!$convidado -or $convidado.Dia -ne $x.Dia -or $v.Convidado -eq $Id -or $vistos.ContainsKey($v.Convidado)){
   throw 'Vínculo duplicado, incompleto ou com data de consulta divergente.'
  }
  $vistos[$v.Convidado]=$true
  $aviso='Faltam confirmação de pessoa distinta, atividade sem AFK e política de crédito aprovada.'
  $alvo=$Politica.Limites.resetsIndicacao
  $observado=$null;$segundos=$null
  if($null -eq $v.ResetBase -or $null -eq $v.DiaBase){
   $aviso='Sem marco inicial verificável. '+$aviso
  }else{
   $segundos=$convidado.SegundosPosteriores
   if($null -ne $convidado.Resets -and $convidado.Resets -ge $v.ResetBase){$observado=$convidado.Resets-$v.ResetBase}
   if($null -eq $segundos -or $segundos -lt (3600L*$Politica.Limites.horasIndicacao)){$aviso='Caça posterior insuficiente. '+$aviso}
  }
  if($null -eq $observado -or $observado -lt $alvo){$aviso='Reset insuficiente ou ausente. '+$aviso}
  $linha=New-CandidatoGP $Id 'indicacao' $v.Convidado $observado $alvo $aviso 'unica' $v.VinculoUTC
  $linha|Add-Member -NotePropertyName SegundosCacaAposDiaVinculo -NotePropertyValue $segundos -PassThru
 }
}
function New-ResumoGP([int]$Id,$Politica,[hashtable]$Marcos,[array]$Vinculos){
 $fila=@(Get-CandidatosGP $Id $Politica $Marcos $Vinculos)
 [ordered]@{versao=2;tipo='APURACAO';membro=$Id;diaServidor=$Marcos[$Id].Dia;creditado=$false;candidatos=$fila}
}
function ConvertFrom-ReciboGP($Doc,[guid]$Id){
 if($Doc.versao -ne 2 -or $Doc.id -cne $Id.ToString('N') -or $Doc.corpo -isnot [string]){
  throw 'Recibo de apuração inválido.'
 }
 $null=ConvertTo-InstanteGP $Doc.geradoUTC
 $res=$ser.DeserializeObject($Doc.corpo)
 if($res.versao -ne 2 -or $res.tipo -cne 'APURACAO' -or $res.creditado -isnot [bool] -or $res.creditado -or
    $res.membro -isnot [int] -or $res.membro -lt 1 -or $res.candidatos -isnot [array]){throw 'Apuração inconsistente.'}
 $vistos=@{}
 foreach($c in $res.candidatos){
  $chave='gp/{0}/{1}/{2}/{3}' -f $c.Destino,$c.Fonte,$c.Origem,$c.Ciclo
  if($c.Destino -ne $res.membro -or $c.Estado -cne 'BLOQUEADO' -or $null -ne $c.ValorGP -or
     $c.Chave -cne $chave -or $vistos.ContainsKey($chave)){throw 'Candidato inválido ou duplicado.'}
  $vistos[$chave]=$true
 }
 [pscustomobject]@{Recibo=$Doc.id;GeradoUTC=$Doc.geradoUTC;Apuracao=($Doc.corpo|ConvertFrom-Json)}
}
function New-ReciboGP([string]$Corpo){
 [ordered]@{versao=2;id=[guid]::NewGuid().ToString('N');geradoUTC=[datetime]::UtcNow.ToString('o');corpo=$Corpo}
}
function Save-ResumoGP($Resumo){
 [void][IO.Directory]::CreateDirectory($folder)
 Assert-PastaGP $folder
 $trava=Join-Path $folder 'apuracao.lock'
 if([IO.File]::Exists($trava) -and ([IO.File]::GetAttributes($trava) -band [IO.FileAttributes]::ReparsePoint)){throw 'Trava inválida.'}
 $guard=[IO.File]::Open($trava,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
 try{
  # A hora de geração fica fora do corpo. Repetições idênticas reutilizam o mesmo recibo.
  $corpo=$Resumo|ConvertTo-Json -Depth 7 -Compress
  foreach($path in [IO.Directory]::EnumerateFiles($folder,'*.bin')){
   $id=[guid]::ParseExact([IO.Path]::GetFileNameWithoutExtension($path),'N')
   $doc=Read-DocumentoGP $path
   if($doc.versao -eq 1){continue}
   $recibo=ConvertFrom-ReciboGP $doc $id
   if($doc.corpo -ceq $corpo){return $recibo}
  }
  $doc=New-ReciboGP $corpo
  $bin=Protect-DocumentoGP $doc
  if($bin.Length -gt 4000000){throw 'Resumo maior que o limite.'}
  $file=Join-Path $folder ($doc.id+'.bin')
  $tmp=$file+'.tmp'
  $s=[IO.File]::Open($tmp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
  try{$s.Write($bin,0,$bin.Length);$s.Flush($true)}finally{$s.Dispose()}
  $recibo=ConvertFrom-ReciboGP (Read-DocumentoGP $tmp) ([guid]$doc.id)
  [IO.File]::Move($tmp,$file)
  return $recibo
 }finally{$guard.Dispose()}
}

if($PSCmdlet.ParameterSetName -eq 'Isolado'){
 if(!$Isolado){throw 'O teste requer -Isolado.'}
 # Esta ramificação não abre banco, diretório Dados nem arquivos de jogadores.
 $pol=Get-PoliticaGP
 $id=101
 $dia='2026-01-02'
 $a=[pscustomobject]@{Nivel=400;Resets=1;Abates=$pol.Metas['cem-abates'].alvo;Arena=$pol.Metas['arena'].alvo;Dia=$dia}
 $b=[pscustomobject]@{Nivel=1;Resets=0;Abates=0;Arena=0;Dia=$dia}
 $marcos=@{101=$a;102=$b}
 $criado=[datetime]::UtcNow.AddHours(-2).ToString('o')
 $vinculo=[datetime]::UtcNow.AddHours(-1).ToString('o')
 $rows=@(
  @{Dono=101;Origem=0;Codigo='1111111111111111';Criado=$criado;Vinculo=$null}
  @{Dono=102;Origem=101;Codigo='2222222222222222';Criado=$criado;Vinculo=$vinculo}
 )
 $pares=@(Get-VinculosGP $rows)
 $resumo=New-ResumoGP $id $pol $marcos $pares
 $corpo=$resumo|ConvertTo-Json -Depth 7 -Compress
 $doc=New-ReciboGP $corpo
 $lido=Unprotect-DocumentoGP (Protect-DocumentoGP $doc)
 $recibo=ConvertFrom-ReciboGP $lido ([guid]$doc.id)
 if($recibo.Apuracao.candidatos.Count -ne 5 -or $recibo.Apuracao.candidatos[3].Ciclo -ne $dia -or
  $recibo.Apuracao.candidatos[4].Motivo -notlike 'Reset insuficiente*' -or $lido.corpo -cne $corpo -or
  (New-ResumoGP $id $pol $marcos $pares|ConvertTo-Json -Depth 7 -Compress) -cne $corpo){throw 'Falha de apuração ou repetição.'}
 if($null -ne $resumo.candidatos[4].Observado){throw 'Vínculo antigo sem marco foi contado.'}
 $rows[1].ResetBase=3;$rows[1].DiaBase=$vinculo.Substring(0,10);$b.Resets=3
 $b|Add-Member -NotePropertyName SegundosPosteriores -NotePropertyValue 1
 $pares=@(Get-VinculosGP $rows)
 $cand=(New-ResumoGP $id $pol $marcos $pares).candidatos[4]
 if($cand.Observado -ne 0 -or $cand.Motivo -notlike '*Caça posterior insuficiente*'){throw 'Progresso anterior ou atividade insuficiente contou.'}
 $b.Resets=3+$pol.Limites.resetsIndicacao;$b.SegundosPosteriores=3600*$pol.Limites.horasIndicacao
 $cand=(New-ResumoGP $id $pol $marcos $pares).candidatos[4]
 if($cand.Observado -ne $pol.Limites.resetsIndicacao -or $cand.Motivo -like '*insuficiente*' -or $cand.Estado -ne 'BLOQUEADO'){throw 'Sinais de atividade não são licença para creditar.'}
 $b.Resets=0
 $b.Nivel=399;$b.Arena=$pol.Metas['arena'].alvo-1;$b.Abates=$pol.Metas['cem-abates'].alvo-1
 $vazio=New-ResumoGP 102 $pol $marcos $pares
 if($vazio.candidatos.Count -ne 0){throw 'Meta ainda incompleta.'}
 $rows[0].Origem=102;$rows[0].Vinculo=$vinculo
 $recusado=$false
 try{$null=Get-VinculosGP $rows}catch{if($_.Exception.Message -eq 'Ciclo ou vínculo incompleto.'){$recusado=$true}else{throw}}
 if(!$recusado){throw 'Ciclo aceito.'}
 $resumo.candidatos+=@($resumo.candidatos[0])
 $invalido=New-ReciboGP ($resumo|ConvertTo-Json -Depth 7 -Compress)
 $recusado=$false
 try{$null=ConvertFrom-ReciboGP $invalido ([guid]$invalido.id)}catch{if($_.Exception.Message -eq 'Candidato inválido ou duplicado.'){$recusado=$true}else{throw}}
 if(!$recusado){throw 'Duplicata aceita.'}
 'Apuração isolada OK. 5 origens, limites, ciclo, repetição, duplicidade e proteção do recibo em memória. Sem SQL ou gravação.'
 return
}
Assert-PastaGP $dados
if($PSCmdlet.ParameterSetName -eq 'Ler'){
 Assert-PastaGP $folder
 $doc=Read-DocumentoGP (Join-Path $folder ($LerFila.ToString('N')+'.bin'))
 if($doc.versao -eq 1){$doc;return}
 ConvertFrom-ReciboGP $doc $LerFila
 return
}
Assert-SemMu
$pol=Get-PoliticaGP
$cn=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=MuOnline;Integrated Security=SSPI;Pooling=False;Connect Timeout=5;Application Name=MU B9 Premios')
$hold=$null
try{
 $pares=@()
 if([IO.File]::Exists($arquivo)){
  $hold=[IO.File]::Open($arquivo,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
  $pares=@(Get-VinculosGP (Read-DocumentoGP $arquivo)|Where-Object {$_.Destino -eq $Membro})
 }
 if($pares.Count -gt $pol.Limites.indicacoesMaximas){throw 'Limite de vínculos excedido.'}
 $cn.Open()
 $marcos=@{}
 $mapa=$pol.Metas['arena'].mapa
 $marcos[$Membro]=Get-MarcosGP $cn $Membro $mapa
 foreach($par in $pares){$marcos[$par.Convidado]=Get-MarcosGP $cn $par.Convidado $mapa $par.DiaBase}
 $resumo=New-ResumoGP $Membro $pol $marcos $pares
 Assert-SemMu
 if($Salvar){Save-ResumoGP $resumo}else{[pscustomobject]$resumo}
}finally{
 $cn.Dispose()
 if($hold){$hold.Dispose()}
}
