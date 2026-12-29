#requires -Version 5.1
param([string]$Pasta,[switch]$TransferirSite)
$ErrorActionPreference='Stop'
$env:Path="$env:LOCALAPPDATA\Programs\Amazon\AWSCLIV2;$env:Path"
$env:AWS_PAGER=''
if($Pasta){
$dir=(Get-Item -LiteralPath $Pasta).FullName
$base=[IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'MuB9\AWS'))
if([IO.Path]::GetDirectoryName($dir) -ine $base -or [IO.Path]::GetFileName($dir) -notmatch '^Entrega-\d{8}-\d{6}-\d{3}$'){throw 'Pasta fora da entrega'}
$zip=Join-Path $dir 'MuB9.zip'
$cmd=Join-Path $dir 'Instalar MU B9.cmd'
$digest=(Get-FileHash -LiteralPath $zip).Hash
if(!(Get-Content -LiteralPath $cmd -Raw).Contains($digest)){throw 'Pacote nao confere com o instalador.'}
}
$ip='3.136.153.127'
$vm='mu-b9-windows-jogo'
$state=aws lightsail get-instance --instance-name $vm --region us-east-2 --profile mu-b9 --output json --no-cli-pager|ConvertFrom-Json
if($LASTEXITCODE -ne 0 -or $state.instance.publicIpAddress -ne $ip -or !$state.instance.isStaticIp -or $state.instance.state.name -ne 'running'){throw 'Maquina nao confirmada pelo Lightsail'}
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type -ReferencedAssemblies System.Windows.Forms,System.Drawing -TypeDefinition @'
using System.Windows.Forms;
public class B9AreaRemota : AxHost {
 public B9AreaRemota() : base("A0C63C30-F08D-4AB4-907C-34905D770C7D") {}
 public object Cliente(){return GetOcx();}
}
'@
[Windows.Forms.Application]::EnableVisualStyles()
$form=[Windows.Forms.Form]::new()
$form.Text='MU B9 | AWS Ohio | '+$ip
$form.StartPosition='CenterScreen'
$w=[Math]::Max(800,[Math]::Min(1440,[Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Width-90))
$h=[Math]::Max(600,[Math]::Min(900,[Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Height-165))
$w=$w-($w%4)
$form.ClientSize=[Drawing.Size]::new($w,($h+62))
$rdp=[B9AreaRemota]::new()
$rdp.Location=[Drawing.Point]::new(0,62)
$rdp.Size=[Drawing.Size]::new($w,$h)
$form.Controls.Add($rdp)
$label=[Windows.Forms.Label]::new()
$form.Controls.Add($label)
if($Pasta){
$copy=[Windows.Forms.Button]::new()
$copy.Text='Copiar os dois arquivos'
$copy.Location=[Drawing.Point]::new(10,10)
$copy.Size=[Drawing.Size]::new(203,40)
$form.Controls.Add($copy)
$label.Location=[Drawing.Point]::new(226,9)
$label.Size=[Drawing.Size]::new(($w-237),49)
$label.Text='Quando abrir o Windows da AWS, clique em Copiar, clique na area de trabalho remota e use Ctrl+V. Ao terminar, abra Instalar MU B9.cmd como administrador.'
$copy.Add_Click({
    try{
        $items=[Collections.Specialized.StringCollection]::new()
        [void]$items.Add($zip)
        [void]$items.Add($cmd)
        [Windows.Forms.Clipboard]::SetFileDropList($items)
        $copy.Text='Copiado. Cole na AWS'
        [void]$rdp.Focus()
    }catch{[Windows.Forms.MessageBox]::Show('Nao foi possivel copiar. Tente novamente.')|Out-Null}
})
}else{
    $label.Location=[Drawing.Point]::new(16,12)
    $label.Size=[Drawing.Size]::new(($w-32),42)
    $label.Text='MU B9   |   Administracao do servidor na AWS' + [Environment]::NewLine + 'Feche pelo X para desconectar e deixar o jogo ligado. Nao use Sign out.'
    # Aproveitar a altura da tela para a mochila e o bau. O X apenas desconecta.
    $label.Visible=$false
    $rdp.Dock=[Windows.Forms.DockStyle]::Fill
    $form.WindowState=[Windows.Forms.FormWindowState]::Maximized
}
$form.Show()
$session=$rdp.Cliente()
$session.Server=$ip
$session.UserName='Administrator'
$session.DesktopWidth=$w
$session.DesktopHeight=$h
$session.ColorDepth=32
$adv=$session.AdvancedSettings9
if(!$Pasta){
    # O inventario do MuEditor precisa de mais espaco que a janela remota pequena.
    $adv.SmartSizing=$true
    $session.DesktopWidth=1600
    $session.DesktopHeight=900
}
$adv.AuthenticationLevel=2
$adv.EnableCredSspSupport=$true
$adv.RedirectDrives=$false
$adv.RedirectPrinters=$false
$adv.RedirectSmartCards=$false
$adv.RedirectClipboard=([bool]$Pasta -or $TransferirSite)
# A senha fornecida pelo Lightsail fica somente na memoria deste processo.
$info=aws lightsail get-instance-access-details --instance-name $vm --protocol rdp --profile mu-b9 --region us-east-2 --output json --no-cli-pager|ConvertFrom-Json
if($LASTEXITCODE -ne 0 -or $info.accessDetails.ipAddress -ne $ip -or $info.accessDetails.username -ne 'Administrator' -or !$info.accessDetails.password){throw 'Sessao remota nao autorizada'}
try{$adv.ClearTextPassword=$info.accessDetails.password}finally{$info=$null}
$session.Connect()
$form.Add_FormClosing({if($session.Connected -eq 1){$session.Disconnect()}})
[Windows.Forms.Application]::Run($form)
