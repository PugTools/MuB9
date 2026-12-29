#requires -Version 5.1
[CmdletBinding()]
param([ValidateSet('Conferir','Planejar','Criar','Estado','PublicarJogo')][string]$Acao='Conferir',
      [switch]$AutorizarMaquina,[switch]$AutorizarIPv4Publico)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$env:AWS_PAGER=''
$env:AWS_CLI_AUTO_PROMPT='off'
$env:AWS_CLI_OUTPUT_ENCODING='UTF-8'
$region='us-east-2'
$profileName='mu-b9'
$stack='mu-b9-windows'
$change='primeiro-servidor'
$template=Join-Path $PSScriptRoot 'lightsail.json'
$bin=(Get-Command aws.exe -ErrorAction Stop).Source
function Invoke-B9Aws([string[]]$Op) {
    $response=& $bin @Op --profile $profileName --region $region --output json --no-cli-pager
    if ($LASTEXITCODE -ne 0) {throw "Falhou AWS $($Op[0]) $($Op[1]). Nenhuma nova tentativa automatica."}
    if($response){return (($response -join [Environment]::NewLine) | ConvertFrom-Json)}
}
if((& $bin configure get region --profile $profileName) -ne $region){throw 'Perfil ou regiao incorretos'}
$who=Invoke-B9Aws @('sts','get-caller-identity')
if(!$who.Account){throw 'Login necessario'}
if ($Acao -in 'Estado','PublicarJogo'){
    $st=(Invoke-B9Aws @('cloudformation','describe-stacks','--stack-name',$stack)).Stacks[0]
    "Stack $($st.StackStatus)"
    if($st.StackStatus -ne 'CREATE_COMPLETE'){return}
    $vm=(Invoke-B9Aws @('lightsail','get-instance','--instance-name',"$stack-jogo")).instance
    $addr=(Invoke-B9Aws @('lightsail','get-static-ip','--static-ip-name',"$stack-ipv4")).staticIp
    if(!$addr.isAttached -or $addr.attachedTo -ne $vm.name -or $vm.publicIpAddress -ne $addr.ipAddress){throw 'Conferir IPv4 fixo'}
    $allowed=($st.Parameters|Where-Object ParameterKey -eq 'Admin').ParameterValue
    if($allowed -notmatch '^\d+\.\d+\.\d+\.\d+/32$'){throw 'Admin deve ser um unico IPv4'}
    $game=44405,55901,55919
    function Get-B9Ingress {
        $ports=(Invoke-B9Aws @('lightsail','get-instance-port-states','--instance-name',$vm.name)).portStates
        $open=@($ports|Where-Object state -eq 'open')
        if(@($open|Where-Object fromPort -eq 3389).Count -ne 1){throw 'Falta a regra administrativa'}
        foreach($r in $open){
            if($r.protocol -ne 'tcp' -or $r.toPort -ne $r.fromPort -or ($r.ipv6Cidrs -join '') -or ($r.cidrListAliases -join '')){throw 'Regra fora do escopo'}
            if($r.fromPort -eq 3389){
                if(($r.cidrs -join ',') -ne $allowed){throw 'RDP divergente'}
            }elseif($r.fromPort -in 80,443){
                if(($r.cidrs -join ',') -ne '0.0.0.0/0'){throw 'Site com origem diferente da prevista'}
            }elseif($r.fromPort -notin $game -or !$r.cidrs -or @($r.cidrs|Where-Object {$_ -notin $allowed,'0.0.0.0/0'}).Count){throw 'Verifique o escopo do jogo'}
        }
        $open
    }
    $rules=@(Get-B9Ingress)
    if($Acao -eq 'PublicarJogo'){
        if(!$AutorizarIPv4Publico -or $vm.publicIpAddress -ne '3.136.153.127' -or $vm.state.name -ne 'running'){throw 'Confira a maquina e a autorizacao de IPv4 publico'}
        # O Lightsail rejeita combinar uma origem /32 e 0.0.0.0/0 na mesma porta.
        # A lista completa preserva o /32 administrativo e todas as demais portas fechadas.
        if(@($rules|Where-Object {$_.fromPort -in $game -and ($_.cidrs -join ',') -eq '0.0.0.0/0'}).Count -ne 3){
            if($rules|Where-Object fromPort -in 80,443){throw 'Site ativo. Preserve as regras da Web ao ajustar as portas do jogo.'}
            $specs=@("fromPort=3389,toPort=3389,protocol=tcp,cidrs=[$allowed]")
            foreach($port in $game){$specs+="fromPort=$port,toPort=$port,protocol=tcp,cidrs=[0.0.0.0/0]"}
            $op=Invoke-B9Aws (@('lightsail','put-instance-public-ports','--instance-name',$vm.name,'--port-infos')+$specs)
            if($op.operation.status -in 'Failed','Cancelled'){throw 'Falha ao publicar as portas do MU'}
        }
        Start-Sleep -Seconds 4
        $rules=@(Get-B9Ingress)
    }
    "Maquina $($vm.name) | $($vm.state.name) | IPv4 fixo $($addr.ipAddress) | RDP restrito"
    foreach($r in $rules|Where-Object fromPort -in 80,443){"Site TCP $($r.fromPort) IPv4 publico"}
    foreach($port in $game){
        $active=@($rules|Where-Object fromPort -eq $port)
        if($active|Where-Object {$_.cidrs -contains '0.0.0.0/0'}){"TCP $port IPv4 publico"}
        elseif($Acao -eq 'PublicarJogo'){throw "Publicacao pendente TCP $port"}
        elseif($active.Count){"TCP $port teste restrito"}else{"TCP $port fechado"}
    }
    return
}
$plan=Invoke-B9Aws @('freetier','get-account-plan-state')
if ($plan.accountPlanStatus -ne 'ACTIVE'){throw 'Plano sem status ACTIVE'}
$bundle=(Invoke-B9Aws @('lightsail','get-bundles')).bundles|Where-Object bundleId -eq 'large_win_3_0'
if(!$bundle -or !$bundle.isActive -or $bundle.ramSizeInGb -ne 8 -or $bundle.publicIpv4AddressCount -ne 1 -or $bundle.price -gt 74){throw 'Plano indisponivel ou preco acima do autorizado'}
if(!((Invoke-B9Aws @('lightsail','get-blueprints')).blueprints|Where-Object {$_.isActive -and $_.blueprintId -eq 'windows_server_2022'})){throw 'Windows 2022 indisponivel'}
if(@((Invoke-B9Aws @('lightsail','get-instances')).instances |Where-Object name -eq "$stack-jogo").Count -or @((Invoke-B9Aws @('lightsail','get-static-ips')).staticIps|Where-Object name -eq "$stack-ipv4").Count){throw 'Maquina ou IP ja existente. Consulte -Acao Estado.'}
$spec=Get-Content -Raw -LiteralPath $template -Encoding UTF8|ConvertFrom-Json
$ports=$spec.Resources.Mundo.Properties.Networking.Ports
if(($spec.Resources.PSObject.Properties.Name -join ',') -ne 'Mundo,Endereco' -or $ports.Count -ne 1 -or $ports[0].FromPort -ne 3389 -or $ports[0].ToPort -ne 3389 -or $ports[0].Protocol -ne 'tcp' -or $ports[0].Cidrs[0].Ref -ne 'Admin' -or $ports[0].Cidrs.Count -ne 1 -or $ports[0].Ipv6Cidrs.Count -or $spec.Resources.Mundo.Properties.BundleId -ne $bundle.bundleId){throw 'Revisar recursos e portas'}
[void](Invoke-B9Aws @('cloudformation','validate-template','--template-body',"file://$template"))
"Perfil $profileName em $region | $($plan.accountPlanType) | Windows 2022 | USD $($bundle.price)/mes"
if($Acao -eq 'Conferir'){return}
if(!$AutorizarMaquina){throw 'Informe -AutorizarMaquina somente com consentimento para o custo.'}
$ip=([string](Invoke-RestMethod 'https://checkip.amazonaws.com/' -TimeoutSec 12)).Trim()
if($ip -notmatch '^\d+\.\d+\.\d+\.\d+$' -or [ipaddress]::Parse($ip).ToString() -ne $ip -or $ip -match '^(0|10|127|169\.254|172\.(1[6-9]|2\d|3[01])|192\.168|100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7]))\.'){throw 'IPv4 de administracao invalido'}
if($Acao -eq 'Planejar'){
    [void](Invoke-B9Aws @('cloudformation','create-change-set','--stack-name',$stack,'--change-set-name',$change,'--change-set-type','CREATE','--template-body',"file://$template",'--parameters',"ParameterKey=Admin,ParameterValue=$ip/32"))
    'Plano de criacao enviado para validacao, ainda sem maquina.'
    return
}
$cs=Invoke-B9Aws @('cloudformation','describe-change-set','--stack-name',$stack,'--change-set-name',$change)
if($cs.Status -ne 'CREATE_COMPLETE' -or $cs.ExecutionStatus -ne 'AVAILABLE' -or $cs.Changes.Count -ne 2 -or $cs.Parameters.Count -ne 1 -or $cs.Parameters[0].ParameterValue -ne "$ip/32"){throw 'Plano nao esta pronto ou o IP mudou'}
foreach($item in $cs.Changes.ResourceChange){if($item.Action -ne 'Add' -or $item.ResourceType -notin 'AWS::Lightsail::Instance','AWS::Lightsail::StaticIp'){throw 'Mudanca inesperada'}}
$remote=(Invoke-B9Aws @('cloudformation','get-template','--stack-name',$stack,'--change-set-name',$cs.ChangeSetId,'--template-stage','Original')).TemplateBody
if ($remote -is [string]){$remote=$remote |ConvertFrom-Json}
if (($remote|ConvertTo-Json -Depth 40 -Compress) -cne ($spec|ConvertTo-Json -Depth 40 -Compress)){throw 'O modelo remoto diverge do revisado'}
Invoke-B9Aws @('cloudformation','execute-change-set','--stack-name',$stack,'--change-set-name',$cs.ChangeSetId)
'Criacao iniciada. Consulte -Acao Estado.'
