#requires -Version 5.1
# Operador local. Não há pagamento ou integração de escrita com o navegador.
[CmdletBinding()]
param(
 [string]$Conta,[string]$Plano,[ValidateSet(1,7,30)][int]$Dias=30,
 [string]$Referencia,[switch]$Aplicar,[switch]$Assistente,
 [switch]$Listar,[switch]$Estruturado,[string]$ChavePrevia
)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. "$root\Hard\Vip\Operacao.ps1"
Add-Type -AssemblyName System.Security
Add-VipTipos
$nomes=[VipLocal]::Conferir($root)
if($Listar -and (!$Estruturado -or $Aplicar -or $Assistente -or $Conta -or $Plano)){throw 'Use -Listar -Estruturado sem solicitar alteração.'}
if($Assistente){
 if($Estruturado -or $Aplicar){throw 'O modo assistente solicita sua própria confirmação.'}
 Write-Host 'VIP local por conta. Prévia antes de confirmar. Nenhum pagamento.'
 $Conta=Read-Host 'Login da conta, sem senha'
 $Plano=Read-Host ('Plano disponível ('+($nomes[2..3] -join ', ')+') ou Enter para consultar')
 if($Plano){
  $prazo=Read-Host 'Dias (1, 7 ou 30). Enter para 30'
  if($prazo){$Dias=[int]$prazo}
 }
}
$Conta=([string]$Conta).Trim()
$Plano=([string]$Plano).Trim()
if(!$Listar -and $Conta -cnotmatch '\A[A-Za-z0-9]{4,10}\z'){throw 'Informe um login de 4 a 10 letras ou números.'}
$nivel=if($Plano){[Array]::IndexOf([string[]]($nomes|ForEach-Object{$_.ToLowerInvariant()}),$Plano.ToLowerInvariant())}else{0}
if($Plano -and $nivel -notin 2,3){throw 'Escolha Ouro ou Diamante para conceder dias.'}
if(!$nivel -and $Aplicar){throw 'Selecione um plano para a concessão local.'}
$con=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=MuOnline;Integrated Security=SSPI;Connect Timeout=5;Pooling=False;Application Name=Operador VIP B9')
$tr=$null
$reservado=$false
$confirmando=$false
$gravado=$false
try{
 $con.Open()
 $cmd=$con.CreateCommand()
 $cmd.CommandTimeout=6
 Test-VipRotinas $cmd
 if($Listar){
  Get-VipLista $cmd $nomes
  return
 }
 [void]$cmd.Parameters.Add('@conta',[Data.SqlDbType]::VarChar,10)
 $cmd.Parameters['@conta'].Value=$Conta
 $pre=Get-VipConta $cmd
 $area=Join-Path $root 'Hard\Dados\Vip'
 $dir=Join-Path $area ([string]$pre.Id)
 $vigente=($pre.Nivel -gt 0 -and $pre.Fim -ge $pre.Agora)
 $resposta=[pscustomobject]@{
  Conta=$Conta
  Atual=if($vigente){$nomes[$pre.Nivel]}else{$nomes[0]}
  Vencimento=if($pre.Nivel){$pre.Fim}else{$null}
  Expirado=($pre.Nivel -gt 0 -and !$vigente)
  Ocupada=[bool]$pre.Ocupada
  ServidorAtivo=Test-VipServidorAtivo
  PodeAplicar=$false
  Motivo=''
  Plano=if($nivel){$nomes[$nivel]}else{''}
  Dias=$Dias
  Acao=''
  Validade=$null
  Aplicado=$false
  Historico=@()
  ChavePrevia=''
 }
 if($Estruturado){
  try{$resposta.Historico=@([VipLocal]::Historico($area,$pre.Id))}
  catch{$resposta.Motivo='Histórico indisponível. Confira os recibos e use o mesmo usuário do Windows.'}
 }else{
  "Plano vigente: $($resposta.Atual)"
  if($vigente){"Vencimento: $($pre.Fim.ToString('dd/MM/yyyy HH:mm'))"}
 }
 if($pre.Ocupada){$resposta.Motivo='Conta em uso. Saia do jogo, feche a loja e encerre o ataque offline. Aguarde antes de atualizar.'}
 elseif($pre.Nivel -eq 1){$resposta.Motivo='A conta usa uma faixa reservada e não pode receber concessões.'}
 elseif(Test-VipPendente $dir){$resposta.Motivo='Há uma operação pendente. Confira a conta e os recibos antes de continuar.'}
 elseif(!$nivel -and !$resposta.Motivo){$resposta.Motivo='Escolha um plano e uma duração para simular.'}
 if(!$nivel){
  if($Estruturado){return $resposta}
  if($pre.Ocupada){"$($resposta.Motivo)"}
  return
 }
 if($pre.Nivel -ne 1){
  try{
   $novo=New-VipPlano $pre.Nivel $pre.Fim $pre.Agora $nivel $Dias
   $resposta.Acao=$novo.Acao
   $resposta.Validade=$novo.Validade
  }catch{$resposta.Motivo=$_.Exception.Message}
 }
 if($resposta.Motivo){
  if($Estruturado -and !$Aplicar){return $resposta}
  throw $resposta.Motivo
 }
 $resposta.PodeAplicar=$true
 $resposta.ChavePrevia=New-VipChavePrevia $pre $nivel $Dias $pre.Agora.Ticks
 if(!$Estruturado){
  "Prévia para $Conta. $($novo.Acao) de $($nomes[$nivel]) por $Dias dia(s), até aproximadamente $($novo.Validade.ToString('dd/MM/yyyy HH:mm'))."
  if($novo.Acao -eq 'Upgrade'){'O tempo restante passa ao plano superior imediatamente, além dos dias concedidos.'}
 }
 if($Assistente){
  $Referencia=Read-Host 'Referência única desta concessão (6 a 48 letras, números ou hífens). Enter cancela'
  if(!$Referencia){return}
  $Aplicar=(Read-Host 'Escreva CONCEDER para confirmar a alteração desta conta') -ceq 'CONCEDER'
 }
 if(!$Aplicar){
  if($Estruturado){return $resposta}
  'Prévia encerrada sem alterações.'
  return
 }
 if($Referencia -cnotmatch '\A[a-zA-Z0-9-]{6,48}\z'){throw 'Referência inválida. Use de 6 a 48 letras, números ou hífens.'}
 if($Estruturado -or $ChavePrevia){Assert-VipChavePrevia $pre $nivel $Dias $ChavePrevia}
 else{$ChavePrevia=$resposta.ChavePrevia}
 [void][IO.Directory]::CreateDirectory($dir)
 $op=Join-Path $dir ('op-'+$Referencia.ToLowerInvariant()+'.reserva')
 if([IO.File]::Exists($op)){throw 'Referência já reservada. Confira o histórico antes de qualquer nova concessão.'}
 if(([VipLocal]::Conferir($root) -join '/') -ne ($nomes -join '/')){throw 'O perfil mudou.'}
 $tr=$con.BeginTransaction([Data.IsolationLevel]::Serializable)
 $cmd.Transaction=$tr
 Test-VipRotinas $cmd
 $a=Get-VipConta $cmd $true
 if(Test-VipPendente $dir){throw 'Existe uma concessão pendente de conciliação.'}
 if($a.Id -ne $pre.Id -or $a.Nivel -ne $pre.Nivel -or $a.Fim -ne $pre.Fim -or $a.Ocupada){throw 'A conta mudou após a prévia.'}
 Assert-VipChavePrevia $a $nivel $Dias $ChavePrevia
 $v=New-VipPlano $a.Nivel $a.Fim $a.Agora $nivel $Dias
 if($v.Acao -ne $novo.Acao){throw 'Prévia vencida.'}
 # Uma referência identifica uma única tentativa. Não reaplicar automaticamente após uma queda.
 $dados=[ordered]@{id=$a.Id;acao=$v.Acao;estado='reservado';operador=[Security.Principal.WindowsIdentity]::GetCurrent().Name;referencia=$Referencia;quando=$a.Agora.ToString('s');antes=$nomes[$a.Nivel];anterior=$a.Fim.ToString('s');plano=$nomes[$nivel];dias=$Dias;validade=$v.Validade.ToString('s')}
 Save-VipRegistro $op $dados
 $reservado=$true
 $b=Invoke-VipConcessao $cmd $a $v $nivel
 $dados.validade=$b.Fim.ToString('s')
 $confirmando=$true
 $tr.Commit()
 $gravado=$true
 $tr=$null
 $dados.estado='confirmado'
 Save-VipRegistro (Join-Path $dir ($a.Agora.ToString('yyyyMMddHHmmssfff')+'-'+$Referencia+'.confirmado')) $dados
 Save-VipRegistro ($op+'.ok') $dados
 if($Estruturado){
  $resposta.Aplicado=$true
  $resposta.PodeAplicar=$false
  $resposta.Motivo='Concessão concluída. O plano entra em vigor no próximo login.'
  $resposta.ChavePrevia=''
  $resposta.Atual=$nomes[$nivel]
  $resposta.Expirado=$false
  $resposta.Vencimento=$b.Fim
  $resposta.Validade=$b.Fim
  $resposta.Historico=@([VipLocal]::Historico($area,$pre.Id))
  return $resposta
 }
 "Registrado. $($dados.plano) até $($b.Fim.ToString('dd/MM/yyyy HH:mm'))."
}catch{
 if($gravado){throw 'O plano foi gravado, mas não foi possível concluir o histórico. Não repita. Confira os recibos.'}
 if($confirmando){throw 'O SQL não confirmou o resultado. Não repita. Confira a conta e os recibos.'}
 if($tr -and $tr.Connection){
  $tr.Rollback()
  $tr=$null
  if($reservado){
   # Só desbloqueia uma nova referência após reversão confirmada pelo SQL.
   $dados.estado='cancelado'
   Save-VipRegistro ($op+'.ok') $dados
  }
 }
 throw
}finally{
 if($tr){$tr.Dispose()}
 $con.Dispose()
}
