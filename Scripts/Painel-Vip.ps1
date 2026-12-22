#requires -Version 5.1
[CmdletBinding()]
param([switch]$Demonstracao,[switch]$Renderizar,[switch]$Verificar)
$ErrorActionPreference='Stop'
$raiz=Split-Path -Parent $PSScriptRoot
$operador=Join-Path $PSScriptRoot 'Vip-Local.ps1'
$arquivo=Join-Path $raiz 'Hard\Dados\mercadopago.dpapi'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Security
try {
 if($Renderizar -and !$Demonstracao){throw 'A captura aceita somente exemplos.'}
 $xml=[xml][IO.File]::ReadAllText("$PSScriptRoot\Painel-Vip.xaml")
 $view=[Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($xml))
 $ui=@{}
 foreach($e in $xml.SelectNodes('//*[@x:Name]',$( $ns=[Xml.XmlNamespaceManager]::new($xml.NameTable);$ns.AddNamespace('x','http://schemas.microsoft.com/winfx/2006/xaml');,$ns ))){
    $n=$e.GetAttribute('x:Name')
    $ui[$n]=$view.FindName($n)
 }
 $area=[Windows.SystemParameters]::WorkArea
 $view.Width=[Math]::Min(1060,$area.Width-12)
 $view.Height=[Math]::Min(638,$area.Height-8)
 $view.MinHeight=[Math]::Min(450,$view.Height)
 $view.MinWidth=[Math]::Min(875,$view.Width)
 if($view.Width -lt 870){$ui.Headline.Visibility='Collapsed'}
 $perfil=([IO.File]::ReadAllText("$raiz\Hard\Vip\perfil.json")|ConvertFrom-Json).valores
 foreach($plano in 'Ouro','Diamante'){
    $p=$perfil|Where-Object nome -eq $plano
    $ui["Info$plano"].Text="$($p.xp)× XP   ·   $($p.baus) baús   ·   $($p.farm) h offline"
 }
 $state=@{lista=@();busy=$false;fase='';previa=$null;salvo='';ok='';erro='';teste=$false}
 $ui.D30.IsChecked=$true
 $ui.Ouro.IsChecked=$true
 $ui.Confirm.IsEnabled=$true
 $ui.Status.ToolTip='As contas são lidas no SQL local. Somente uma confirmação explícita concede dias.'
 function Mostrar-Aviso([string]$msg,[bool]$alerta=$false){
    $ui.Status.Text=$msg
    $ui.Status.ToolTip=$msg
    $ui.Status.Foreground=if($alerta){'#FFBD8D'}else{'#83E8CD'}
 }
 function Ajustar-Tela([bool]$espera) {
    $state.busy=$espera
    $ui.Shell.IsEnabled=!$espera -and $ui.Cover.Visibility -ne 'Visible'
    $ui.Confirm.IsEnabled=!$espera
    $ui.Back.IsEnabled=!$espera
    $ui.PixFields.IsEnabled=!$espera
    $view.Cursor=if($espera){[Windows.Input.Cursors]::Wait}else{$null}
 }
 function Sair-Dialogo {
    $ui.Secret.Clear()
    $ui.Cover.Visibility='Collapsed'
    $ui.PixFields.Visibility='Collapsed'
    $ui.Shell.IsEnabled=$true
    $state.fase=''
 }
 function Mostrar-Erro([string]$texto) {
    $state.erro=$texto
    $ui.Review.IsEnabled=$false
    $state.previa=$null
    $ui.Summary.Text=$texto
    Mostrar-Aviso 'Não foi possível concluir. Confira os detalhes e clique em Atualizar.' $true
    if($Verificar){$view.Close()}
 }
 function Mostrar-Previa($r) {
    if(!$r -or !$r.Conta){throw 'Não foi possível consultar o plano. Atualize as contas.'}
    $state.previa=$r
    $ui.Current.Text=$r.Conta
    $ui.Tier.Text=$r.Atual
    $ui.Tier.Foreground=switch($r.Atual){'Ouro'{'#FFD184'}'Diamante'{'#9FCCFF'}default{'#81E4CB'}}
    $ui.Expires.Text=if($r.Vencimento -and !$r.Expirado){$r.Vencimento.ToString('dd/MM/yyyy HH:mm')}elseif($r.Expirado){'Expirado'}else{'Sem prazo'}
    $ui.Availability.Text=if($r.Ocupada){'Conta em uso'}else{'Conta desconectada'}
    $ui.Server.Text=if($Demonstracao){'Demonstração   •   Dados fictícios'}elseif($r.ServidorAtivo){'MU em execução'}else{'Servidores parados'}
    $ui.Review.IsEnabled=($r.PodeAplicar -and !$Verificar)
    if($r.PodeAplicar){
        $ui.Summary.Text="$($r.Acao) de $($r.Plano) até $($r.Validade.ToString('dd/MM/yyyy HH:mm'))."
        Mostrar-Aviso 'Prévia sem cobrança. A mudança vale após a confirmação e o próximo login.'
    }else{
        $ui.Summary.Text=$r.Motivo
        Mostrar-Aviso 'A concessão está indisponível para esta seleção.' $true
    }
    $entradas=@(foreach($h in $r.Historico){
      $dt=([datetime]$h.quando).ToString('dd/MM/yyyy')
      "$dt    ·    $($h.acao)    ·    $($h.plano)    +$($h.dias) d    ·    até $(([datetime]$h.validade).ToString('dd/MM/yyyy'))"
    })
    $ui.Past.Text=if($entradas.Count){$entradas -join [environment]::NewLine}else{'Não há concessões locais registradas para esta conta.'}
    if($state.ok){Mostrar-Aviso $state.ok;$state.ok=''}
    if($Verificar){$state.teste=$true;$view.Close()}
 }
 function Selecionar-Conta {
    $a=$ui.Accounts.SelectedItem
    $state.previa=$null
    $ui.Review.IsEnabled=$false
    if($null -eq $a){
        $ui.Current.Text='Nenhuma conta'
        $ui.Tier.Text='—';$ui.Expires.Text='—';$ui.Availability.Text=''
        $ui.Summary.Text='Selecione uma conta na lista para começar.'
        $ui.Past.Text='Selecione uma conta para ver o histórico.'
        if($Verificar){$state.teste=$true;$view.Close()}
        return
    }
    $state.salvo=$a.Conta
    $nivel=if($ui.Diamante.IsChecked){'Diamante'}else{'Ouro'}
    $dias=if($ui.D1.IsChecked){1}elseif($ui.D7.IsChecked){7}else{30}
    Iniciar-Consulta 'previa' @{Conta=$a.Conta;Plano=$nivel;Dias=$dias}
 }
 function Filtrar-Contas {
    $filtro=$ui.Search.Text.Trim()
    $ui.Hint.Visibility=if($ui.Search.Text){'Collapsed'}else{'Visible'}
    $itens=@($state.lista|Where-Object {$_.Conta.IndexOf($filtro,[StringComparison]::OrdinalIgnoreCase) -ge 0})
    $ui.Count.Text=if($filtro){"$($itens.Count) de $($state.lista.Count)"}else{[string]$itens.Count}
    $ui.Empty.Text=if(!$itens.Count){if($filtro){'Nenhum login encontrado.'}else{'Nenhuma conta elegível encontrada.'}}else{''}
    $state.selecionando=$true
    $ui.Accounts.ItemsSource=$itens
    $escolha=0
    for($j=0;$j -lt $itens.Count;$j++){if($itens[$j].Conta -eq $state.salvo){$escolha=$j}}
    if($itens.Count){$ui.Accounts.SelectedIndex=$escolha}
    $state.selecionando=$false
    if(!$itens.Count){Selecionar-Conta;return}
    if(!$state.previa -or $ui.Accounts.SelectedItem.Conta -ne $state.previa.Conta){Selecionar-Conta}
 }
 function Exibir-Resultado($modo,$res){
    if($modo -eq 'lista'){
        $state.lista=@(foreach($a in $res){
            if(!$a.Conta){continue}
            [pscustomobject]@{Conta=$a.Conta;Atual=$a.Atual;Ocupada=$a.Ocupada;Sigla=$a.Conta.Substring(0,[Math]::Min(2,$a.Conta.Length)).ToUpperInvariant();Cor=if($a.Ocupada){'#81E5CA'}else{'#6A7A96'}}
        })
        $state.previa=$null
        Mostrar-Aviso 'Lista atualizada.'
        Filtrar-Contas
    }elseif($modo -eq 'salvar'){
        if(!$res[0].Aplicado){throw 'A concessão não foi confirmada. Confira o histórico antes de repetir.'}
        Sair-Dialogo
        $state.ok='VIP registrado. O jogador já pode entrar na conta.'
        Iniciar-Consulta lista @{Listar=$true}
    }else{Mostrar-Previa $res[0]}
 }
 $timer=New-Object Windows.Threading.DispatcherTimer
 $timer.Interval=[TimeSpan]::FromMilliseconds(80)
 $timer.Add_Tick({
    if(!$state.async -or !$state.async.IsCompleted){return}
    $timer.Stop()
    $pipe=$state.pipe
    $modo=$state.modo
    try{
        $result=$pipe.EndInvoke($state.async)
        if($pipe.HadErrors){throw $pipe.Streams.Error[0].Exception.Message}
        Ajustar-Tela $false
        Exibir-Resultado $modo $result
    }catch{
        Ajustar-Tela $false
        Sair-Dialogo
        Mostrar-Erro $_.Exception.GetBaseException().Message
    }finally{$pipe.Dispose()}
 })
 function Iniciar-Consulta($modo,[hashtable]$prm){
    if($state.busy){return}
    $ui.Review.IsEnabled=$false
    if($Demonstracao){
        if($modo -eq 'lista'){
            $itens=@(foreach($ex in 'Orion','Selene','Atlas','Estelar'){
                [pscustomobject]@{Conta=$ex;Atual=if($ex -eq 'Orion'){'Ouro'}elseif($ex -eq 'Selene'){'Diamante'}else{'Free'};Ocupada=$ex -eq 'Atlas'}
            })
        }else{
            $a=$ui.Accounts.SelectedItem
            $itens=@([pscustomobject]@{Conta=$a.Conta;Atual=$a.Atual;Vencimento=if($a.Atual -ne 'Free'){[DateTime]::Today.AddDays(14)};Ocupada=$a.Ocupada;PodeAplicar=!$a.Ocupada;Motivo='Esta conta está em uso.';Plano=$prm.Plano;Dias=$prm.Dias;Validade=[DateTime]::Today.AddDays(14+$prm.Dias);Acao='Renovação';Historico=@([pscustomobject]@{quando='2026-12-09';acao='Ativação';dias=30;validade='2027-01-08';plano=$a.Atual})})
        }
        Exibir-Resultado $modo $itens
        return
    }
    try{
        Ajustar-Tela $true
        Mostrar-Aviso 'Consultando o SQL local…'
        $state.modo=$modo
        $state.pipe=[powershell]::Create()
        [void]$state.pipe.AddCommand($operador).AddParameter('Estruturado').AddParameters($prm)
        $state.async=$state.pipe.BeginInvoke()
        $timer.Start()
    }catch{Ajustar-Tela $false;Mostrar-Erro $_.Exception.GetBaseException().Message}
 }
 function Configurar-Pix {
    if($Demonstracao -or $Verificar){return}
    $state.fase='pix'
    $ui.ModalLabel.Text='MERCADO PAGO'
    $ui.ModalTitle.Text='Configuração do Pix'
    $ui.ModalText.Text='Use as credenciais da sua aplicação. Os dados ficam protegidos pelo usuário do Windows neste PC.'
    $ui.Receiver.Text=''
    $ui.Secret.Clear()
    $ui.EnablePix.IsChecked=$false
    $ui.Confirm.Content='Salvar configuração'
    $ui.Detail.Text='Ouro R$ 59,90  ·  Diamante R$ 149,90  ·  30 dias. A cobrança é iniciada pelo jogador. Deixe desmarcado até validar a conta e os requisitos de produção.'
    if([IO.File]::Exists($arquivo)){
       try{
          $cfg=Ler-ConfigPix
          $ui.Receiver.Text=$cfg.recebedor
          $ui.EnablePix.IsChecked=$cfg.habilitado
          $ui.Detail.Text='O token já está salvo. Deixe o campo em branco para mantê-lo. Desmarque a opção para desativar o Pix.'
          $cfg=$null
       }catch{Mostrar-Aviso 'O arquivo Pix não pôde ser lido. Abra o painel no perfil que o configurou.' $true;return}
    }
    $ui.PixFields.Visibility='Visible'
    $ui.Cover.Visibility='Visible'
    $ui.Shell.IsEnabled=$false
 }
 function Ler-ConfigPix {
    $raw=[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($arquivo),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
    try{return ([Text.Encoding]::UTF8.GetString($raw)|ConvertFrom-Json)}finally{[Array]::Clear($raw,0,$raw.Length)}
 }
 function Gravar-ConfigPix {
    if($Demonstracao -or $Verificar){throw 'Configuração indisponível.'}
    $id=$ui.Receiver.Text.Trim()
    $token=$ui.Secret.Password.Trim()
    if($id -notmatch '^[1-9][0-9]{0,17}$'){throw 'Informe o ID numérico da conta recebedora.'}
    if([IO.File]::Exists($arquivo)){
      $antes=Ler-ConfigPix
      if($antes.recebedor -ne $id){throw 'Para trocar de recebedor, concilie os pedidos em aberto antes da migração.'}
      if(!$token){$token=$antes.token}
    }
    if($token -cnotmatch '^APP_USR-[a-zA-Z0-9_-]{16,490}$'){throw 'Confira o Access Token de produção do Mercado Pago.'}
    $habilitar=[bool]$ui.EnablePix.IsChecked
    if($habilitar){
       $sim=[Windows.MessageBox]::Show($view,'Ao ativar, os pedidos confirmados pelos jogadores poderão gerar cobranças reais. Concluiu a validação da conta e deseja habilitar o Pix?','Ativar Pix','YesNo','Warning','No')
       if($sim -ne 'Yes'){return}
       try{
         [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
         $titular=Invoke-RestMethod -Uri 'https://api.mercadopago.com/users/me' -Headers @{Authorization=('Bearer '+$token)} -TimeoutSec 10 -MaximumRedirection 0 -ErrorAction Stop
       }catch{throw 'Não consegui validar o recebedor no Mercado Pago. Confira a internet e o token.'}
       if([string]$titular.id -cne $id -or $titular.site_id -ne 'MLB'){throw 'O token precisa pertencer à conta brasileira indicada.'}
    }
    $payload=[Text.Encoding]::UTF8.GetBytes((@{token=$token;recebedor=$id;habilitado=$habilitar}|ConvertTo-Json -Compress))
    try{$cipher=[Security.Cryptography.ProtectedData]::Protect($payload,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)}
    finally{[Array]::Clear($payload,0,$payload.Length)}
    $pasta=[IO.Path]::GetDirectoryName($arquivo)
    [void][IO.Directory]::CreateDirectory($pasta)
    $temp=Join-Path $pasta ('pix-'+[guid]::NewGuid().ToString('N')+'.tmp')
    try{
       [IO.File]::WriteAllBytes($temp,$cipher)
       if([IO.File]::Exists($arquivo)){[IO.File]::Replace($temp,$arquivo,[NullString]::Value)}
       else{[IO.File]::Move($temp,$arquivo)}
    }finally{if([IO.File]::Exists($temp)){[IO.File]::Delete($temp)}}
    Sair-Dialogo
    if($habilitar){Mostrar-Aviso 'Recebedor validado. Pix habilitado neste PC.'}else{Mostrar-Aviso 'Configuração protegida. Pix desativado.'}
 }
 $ui.Accounts.Add_SelectionChanged({if(!$state.selecionando -and !$state.busy){Selecionar-Conta}})
 $ui.Search.Add_TextChanged({if(!$state.busy){Filtrar-Contas}})
 $ui.Refresh.Add_Click({Iniciar-Consulta lista @{Listar=$true}})
 foreach($campo in 'D1','D7','D30','Ouro','Diamante'){$ui[$campo].Add_Checked({if(!$state.busy){Selecionar-Conta}})}
 $ui.Review.Add_Click({
    $r=$state.previa
    if(!$r -or !$r.PodeAplicar -or $Verificar){return}
    $state.fase='revisar'
    $state.ref='vip-'+[guid]::NewGuid().ToString('N')
    $ui.ModalLabel.Text="CONTA   /   $($r.Conta)"
    $ui.ModalTitle.Text="$($r.Acao) de VIP $($r.Plano)"
    $ui.ModalText.Text="Plano atual    $($r.Atual)"+[environment]::NewLine+"Duração adicional    $($r.Dias) dia(s)"+[environment]::NewLine+"Previsão de vencimento    $($r.Validade.ToString('dd/MM/yyyy HH:mm'))"
    $ui.Detail.Text='Concessão administrativa sem cobrança. O tempo que ainda resta no plano é preservado. A conta deve continuar desconectada até a confirmação.'
    $ui.Confirm.Content='Confirmar concessão'
    $ui.PixFields.Visibility='Collapsed'
    $ui.Cover.Visibility='Visible';$ui.Shell.IsEnabled=$false
    [void]$ui.Back.Focus()
 })
 $ui.Back.Add_Click({Sair-Dialogo})
 $ui.PixMenu.Add_Click({Configurar-Pix})
 $ui.Confirm.Add_Click({
    if($state.busy -or $Verificar){return}
    if($Demonstracao){Sair-Dialogo;Mostrar-Aviso 'Demonstração. Nenhum dado alterado.';return}
    if($state.fase -eq 'pix'){
       try{Gravar-ConfigPix}catch{$ui.Detail.Text=$_.Exception.Message}
    }elseif($state.fase -eq 'revisar'){
       $r=$state.previa
       if(!$r -or !$r.PodeAplicar -or !$r.ChavePrevia -or $r.Conta -ne $ui.Accounts.SelectedItem.Conta){Sair-Dialogo;Mostrar-Erro 'Refaça a prévia antes de confirmar.';return}
       Iniciar-Consulta salvar @{Conta=$r.Conta;Plano=$r.Plano;Dias=$r.Dias;Aplicar=$true;ChavePrevia=$r.ChavePrevia;Referencia=$state.ref}
    }
 })
 $view.Add_PreviewKeyDown({param($sender,$eventArgs)
    if($eventArgs.Key -eq 'Escape' -and !$state.busy -and $ui.Cover.Visibility -eq 'Visible'){Sair-Dialogo;$eventArgs.Handled=$true}
 })
 $view.Add_Closing({param($sender,$eventArgs) if($state.busy -and $state.modo -eq 'salvar'){$eventArgs.Cancel=$true}})
 $view.Add_Loaded({
    if($Verificar){$view.Opacity=0;$view.ShowInTaskbar=$false}
    Iniciar-Consulta lista @{Listar=$true}
 })
 $view.Add_ContentRendered({
    if(!$Renderizar){return}
    $view.UpdateLayout()
    $bmp=[Windows.Media.Imaging.RenderTargetBitmap]::new([int]$view.ActualWidth,[int]$view.ActualHeight,96,96,[Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($view.Content)
    $png=[Windows.Media.Imaging.PngBitmapEncoder]::new()
    $png.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
    $file=Join-Path $env:TEMP ('demo-vip-'+[guid]::NewGuid().ToString('N')+'.png')
    $arq=[IO.File]::Open($file,[IO.FileMode]::CreateNew)
    try{$png.Save($arq)}finally{$arq.Close()}
    $state.imagem=$file
    $view.Close()
 })
 if($Verificar -or $Renderizar){$view.Opacity=0;$view.ShowInTaskbar=$false}
 [void]$view.ShowDialog()
 $timer.Stop()
 if($state.imagem){$state.imagem}
 if($Verificar){if(!$state.teste){throw "Verificação de prévia falhou. $($state.erro)"};'Painel carregado. Consulta concluida sem conceder VIP.'}
}catch{
 if($Verificar -or $Renderizar){throw}
 [void][Windows.MessageBox]::Show($_.Exception.Message,'MU B9 · Gestão local','OK','Warning')
 exit 1
}
