#requires -Version 5.1
# Funções da concessão local. Nenhum pedido web executa essas rotinas.
Set-StrictMode -Version Latest
function New-VipPlano([int]$Nivel,[datetime]$Fim,[datetime]$Agora,[int]$Destino,[int]$Dias){
 if($Nivel -lt 0 -or $Nivel -gt 3 -or $Destino -notin 2,3 -or $Nivel -eq 1 -or $Dias -notin 1,7,30){throw 'Faixa ou periodo nao permitido'}
 $vigente=$Nivel -and $Fim -ge $Agora
 if($vigente -and $Destino -lt $Nivel){throw 'Para baixar de plano aguarde o fim da vigencia. Nenhum dia foi cancelado.'}
 $tipo=if(!$vigente){'Ativação'}elseif($Nivel -eq $Destino){'Renovação'}else{'Upgrade'}
 $segundos=[int]($Dias*86400)
 if($vigente -and $Destino -gt $Nivel){
  # A troca da SP parte do relógio de agora. Preserve o tempo não utilizado.
  $segundos=[int]([Math]::Ceiling(($Fim.AddDays($Dias)-$Agora).TotalSeconds))
 }
 $alvo=if($vigente){$Fim.AddDays($Dias)}else{$Agora.AddDays($Dias)}
 if($alvo -ge [datetime]::new(2079,6,6,23,59,0)){throw 'Prazo fora do limite de smalldatetime'}
 return [pscustomobject]@{Acao=$tipo;Segundos=$segundos;Validade=$alvo;Vencido=($Nivel -gt 0 -and !$vigente)}
}
function Test-VipServidorAtivo {
 $on=@(Get-Process -Name 'JoinServer','DataServer','EXDataServer','ConnectServer','GameServer','GameServerCS','ChatServer' -ErrorAction SilentlyContinue)
 return ($on.Count -gt 0)
}
function Save-VipRegistro([string]$Nome,$Registro){
 $texto=$Registro|ConvertTo-Json -Depth 4 -Compress
 $bytes=[Security.Cryptography.ProtectedData]::Protect([Text.Encoding]::UTF8.GetBytes($texto),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
 $s=[IO.File]::Open($Nome,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Test-VipRotinas($Comando){
 $Comando.CommandText="SELECT COUNT(*) FROM sys.procedures WHERE (object_id=OBJECT_ID('dbo.WZ_GetAccountLevel') AND HASHBYTES('SHA2_256',OBJECT_DEFINITION(object_id))=0x3381059613F55FBA093CAB95D7D7E4E72AD0BC77EBE4EABBDA5BF3691379509A) OR (object_id=OBJECT_ID('dbo.WZ_SetAccountLevel') AND HASHBYTES('SHA2_256',OBJECT_DEFINITION(object_id))=0xDF29EE37D18CE054767CADF6B775A6849EF6C525F0D161F4A0891D4D18D592B0)"
 if([int]$Comando.ExecuteScalar() -ne 2){throw 'Procedimentos diferentes dos conferidos. Nenhuma gravacao permitida.'}
}
function Get-VipOcupacaoSql([bool]$Bloquear=$false){
 # A trava de intervalo também protege uma sessão ou loja que ainda não possui linha.
 $hold=if($Bloquear){'WITH (UPDLOCK,HOLDLOCK)'}else{''}
 return "CASE WHEN EXISTS(SELECT 1 FROM dbo.MEMB_STAT m $hold WHERE m.memb___id=a.memb___id AND (m.ConnectStat IS NULL OR m.ConnectStat<>0))
 OR EXISTS(SELECT 1 FROM dbo.RestoreOffline o $hold WHERE o.[Account]=a.memb___id)
 OR EXISTS(SELECT 1 FROM dbo.PersonalShopRenewalList l $hold WHERE l.[Account]=a.memb___id AND (l.[Status] IS NULL OR l.[Status]<>0))
 THEN 1 ELSE 0 END"
}
function Get-VipLista($Comando,[string[]]$Nomes){
 $ocupada=Get-VipOcupacaoSql
 $Comando.CommandText="SELECT a.memb___id, a.AccountLevel, a.AccountExpireDate, GETDATE(),$ocupada
 FROM dbo.MEMB_INFO a WHERE a.bloc_code='0' AND a.ctl1_code='0' AND a.memb_guid>0
 AND a.AccountLevel BETWEEN 0 AND 3
 AND NOT EXISTS(SELECT 1 FROM dbo.MEMB_INFO z WHERE z.memb___id=a.memb___id AND z.memb_guid<>a.memb_guid)
 ORDER BY a.memb___id"
 $r=$Comando.ExecuteReader()
 try{
  while($r.Read()){
   $login=$r.GetString(0)
   if($login -cnotmatch '\A[A-Za-z0-9]{4,10}\z'){continue}
   $al=$r.GetInt32(1)
   $fim=$r.GetDateTime(2)
   $ativo=($al -gt 0 -and $fim -ge $r.GetDateTime(3))
   [pscustomobject]@{
    Conta=$login
    Atual=if($ativo){$Nomes[$al]}else{$Nomes[0]}
    Vencimento=if($al){$fim}else{$null}
    Ocupada=($r.GetInt32(4) -ne 0)
   }
  }
 }finally{$r.Close()}
}
function Get-VipConta($Comando,[bool]$Bloquear=$false){
 $hold=if($Bloquear){'WITH (UPDLOCK,HOLDLOCK)'}else{''}
 $ocupada=Get-VipOcupacaoSql $Bloquear
 $Comando.CommandText="SELECT a.memb_guid,a.AccountLevel,a.AccountExpireDate,GETDATE(),$ocupada,CASE WHEN a.bloc_code='0' AND a.ctl1_code='0' THEN 1 ELSE 0 END FROM dbo.MEMB_INFO a $hold WHERE a.memb___id=@conta"
 $r=$Comando.ExecuteReader()
 try{
  if(!$r.Read() -or $r.GetInt32(5) -ne 1){throw 'Conta comum ativa não localizada. Confira o login ou o bloqueio da conta.'}
  $item=[pscustomobject]@{Id=$r.GetInt32(0);Nivel=$r.GetInt32(1);Fim=$r.GetDateTime(2);Agora=$r.GetDateTime(3);Ocupada=$r.GetInt32(4)}
  if($r.Read() -or $item.Nivel -notin 0,1,2,3 -or $item.Id -le 0){throw 'Conta ou categoria inconsistente'}
  return $item
 }finally{$r.Close()}
}
function Add-VipTipos {
 if(!('VipLocal' -as [type])){Add-Type -Path "$PSScriptRoot\Perfil.cs" -ReferencedAssemblies System,System.Core,System.Security,System.Web.Extensions}
}

function New-VipChavePrevia($Estado,[int]$Destino,[int]$Dias,[long]$Instante){
 # Vincula a confirmação aos dados e ao relógio SQL da prévia. A autenticação é a do Windows.
 $campos=@($Instante,$Estado.Id,$Estado.Nivel,$Estado.Fim.Ticks,$Estado.Ocupada,$Destino,$Dias)
 $sha=[Security.Cryptography.SHA256]::Create()
 try{
  $hash=[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::ASCII.GetBytes(($campos -join '|')))).Replace('-','')
  return "$Instante-$hash"
 }finally{$sha.Dispose()}
}
function Assert-VipChavePrevia($Estado,[int]$Destino,[int]$Dias,[string]$Chave){
 if($Chave -cnotmatch '\A([0-9]{18})-[0-9A-F]{64}\z'){throw 'Faça uma prévia antes de confirmar a concessão.'}
 $instante=[long]$Matches[1]
 if($instante -gt $Estado.Agora.Ticks -or ($Estado.Agora.Ticks-$instante) -gt [timespan]::FromMinutes(5).Ticks){
  throw 'Prévia vencida. Atualize os valores antes de confirmar.'
 }
 if($Chave -cne (New-VipChavePrevia $Estado $Destino $Dias $instante) -or
    ($Estado.Nivel -gt 0 -and $Estado.Fim.Ticks -ge $instante -and $Estado.Fim -lt $Estado.Agora)){
  throw 'A conta, o prazo ou o plano mudou. Consulte a conta novamente.'
 }
}
function Test-VipPendente([string]$Pasta){
 if(![IO.Directory]::Exists($Pasta)){return $false}
 foreach($f in [IO.Directory]::EnumerateFiles($Pasta,'*.reserva')){
  if(![IO.File]::Exists($f+'.ok')){return $true}
 }
 return $false
}
function Invoke-VipConcessao($Comando,$Antes,$PlanoCalculado,[int]$Destino){
 # Sempre invocada dentro de uma transação serializável após conferir o login e reservar a referência.
 if(!$Comando.Transaction -or $Comando.Transaction.IsolationLevel -ne [Data.IsolationLevel]::Serializable){throw 'Transação de concessão indisponível.'}
 if($Antes.Ocupada){throw 'A conta está em uso. Concessão cancelada.'}
 [void]$Comando.Parameters.Add('@nivel',[Data.SqlDbType]::Int)
 $Comando.Parameters['@nivel'].Value=$Destino
 [void]$Comando.Parameters.Add('@seg',[Data.SqlDbType]::Int)
 $Comando.Parameters['@seg'].Value=$PlanoCalculado.Segundos
 $Comando.CommandText='EXEC dbo.WZ_GetAccountLevel @account=@conta; EXEC dbo.WZ_SetAccountLevel @Account=@conta,@AccountLevel=@nivel,@AccountExpireTime=@seg;'
 [void]$Comando.ExecuteNonQuery()
 $depois=Get-VipConta $Comando $true
 if($depois.Nivel -ne $Destino -or $depois.Id -ne $Antes.Id -or $depois.Ocupada -or [Math]::Abs(($depois.Fim-$PlanoCalculado.Validade).TotalSeconds) -gt 40){
  throw 'Sessão, validade ou plano divergente. Operação cancelada.'
 }
 return $depois
}
