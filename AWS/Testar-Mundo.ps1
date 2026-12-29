#requires -Version 5.1
# Um acesso normal a lista e ao mundo anunciado. Nao faz login.
$ErrorActionPreference='Stop'
function Read-MuAnswer($reader) {
  $kind=$reader.ReadByte()
  if($kind -eq 0xC1){$left=$reader.ReadByte()-2}
  elseif($kind -eq 0xC2){$left=256*$reader.ReadByte()+$reader.ReadByte()-3}
  else{throw 'Resposta sem cabecalho MU reconhecido.'}
  if($left -lt 2 -or $left -gt 4096){throw 'Tamanho de mensagem inesperado.'}
  $bytes=$reader.ReadBytes($left)
  if($bytes.Length -ne $left){throw 'Resposta incompleta.'}
  return ,$bytes
}

function Test-B9Mundo {
 if(Get-Process -Name main -ErrorAction SilentlyContinue){throw 'Cliente ativo. Confira a sessao atual sem abrir outra conexao.'}
 $local='3.136.153.127'
 $port=44405
 $code=[uint16]20
 $addr=[Net.IPAddress]::Parse($local)
 $sock=[Net.Sockets.TcpClient]::new()
 try {
    $sock.ReceiveTimeout=3000; $sock.SendTimeout=3000
    $job=$sock.ConnectAsync($addr,$port)
    if(!$job.Wait(3500)){throw 'Sem resposta TCP de jogo'}
    $stream=$sock.GetStream()
    $r=[IO.BinaryReader]::new($stream)
    $hello=Read-MuAnswer $r
    "$local porta $port saudacao $([BitConverter]::ToString($hello))"
    if($hello[0] -ne 0 -or $hello[1] -ne 1){throw 'Saudacao diferente do protocolo consultado'}
    [byte[]]$ask=0xc1,4,0xf4,6
    $stream.Write($ask,0,$ask.Length)
    $reply=Read-MuAnswer $r
    if($reply[0] -ne 0xf4 -or $reply[1] -ne 6 -or $reply.Length -lt 4){throw 'Lista nao reconhecida'}
    $count=$reply[2]*256+$reply[3]
    "Lista do ConnectServer com $count servidor(es), $($reply.Length) bytes de dados"
    if(!$count){throw 'Nenhum mundo online'}
    if($count -gt 1 -or [BitConverter]::ToUInt16($reply,4) -ne $code){throw 'Verificar codigo na lista.'}
    "Codigo confirmado $code"
    [byte[]]$info=0xc1,6,0xf4,3,($code -band 255),($code -shr 8)
    $stream.Write($info,0,$info.Length)
    $reply=Read-MuAnswer $r
    if($reply[0] -ne 0xf4 -or $reply[1] -ne 3 -or $reply.Length -lt 20){throw 'Resposta de destino nao reconhecida'}
    $ip=[Text.Encoding]::ASCII.GetString($reply,2,16).Split([char]0)[0]
    $p=[BitConverter]::ToUInt16($reply,18)
    "Destino anunciado para o codigo $code = $ip porta $p"
    if($ip -ne '3.136.153.127' -or $p -ne 55901){throw 'Endereco nao coincide com ServerList.dat'}
 }finally{$sock.Dispose()}
 $world=[Net.Sockets.TcpClient]::new()
 try {
    $world.ReceiveTimeout=3500
    if(!$world.ConnectAsync([Net.IPAddress]::Parse($ip),$p).Wait(3500)){throw 'Tempo de conexao com o mundo esgotado'}
    # A resposta inicial deste cliente nao usa o cabecalho da lista.
    # Verificar que houve resposta, sem interpretar ou registrar o conteudo.
    $n=$world.GetStream().Read([byte[]]::new(64),0,64)
    if(!$n){throw 'GameServer fechou sem responder. Verificar o mundo normal.'}
    "GameServer respondeu antes do login ($n bytes na primeira leitura). Nenhuma conta utilizada."
 }finally{$world.Dispose()}
}


Test-B9Mundo
