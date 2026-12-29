#requires -Version 5.1
# Homologação offline. Execute em Windows PowerShell 64 bits.
[CmdletBinding()]
param([switch]$Instalado,[string]$PreviaLua)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$base=(Resolve-Path "$PSScriptRoot\..\..\Hard").Path
$server=Join-Path (Split-Path -Parent $base) 'Server season 20.2-3'
$lib=Join-Path $server 'GameServer\lua-5.4.4.dll'
$sha='B3A87FDFBB081D44FD7D0BE68F92F89B7694CE6F4D16B54460DC3D1EDE14DEA3'
if(![Environment]::Is64BitProcess -or (Get-FileHash -LiteralPath $lib).Hash -ne $sha -or
   (Get-FileHash -LiteralPath "$server\GameServerCS\lua-5.4.4.dll").Hash -ne $sha){throw 'Revise a arquitetura e a DLL Lua da build.'}
if(!('MuB9.TesteLua' -as [type])){
$src=@"
using System;
using System.Text;
using System.Runtime.InteropServices;
namespace MuB9 {
 public static class TesteLua {
  private const string D=@"$lib";
  [DllImport(D)] static extern IntPtr luaL_newstate();
  [DllImport(D)] static extern void lua_close(IntPtr l);
  [DllImport(D)] static extern void luaL_openlibs(IntPtr l);
  [DllImport(D)] static extern int luaL_loadbufferx(IntPtr l,byte[] code,UIntPtr n,string name,string mode);
  [DllImport(D)] static extern int lua_pcallk(IntPtr l,int args,int results,int err,IntPtr ctx,IntPtr k);
  [DllImport(D)] static extern IntPtr lua_tolstring(IntPtr l,int idx,out UIntPtr len);
  public static string Testar(string script){
   var l=luaL_newstate();
   if(l==IntPtr.Zero)throw new OutOfMemoryException();
   try{
    luaL_openlibs(l);
    byte[] code=Encoding.UTF8.GetBytes(script);
    int rc=luaL_loadbufferx(l,code,(UIntPtr)code.Length,"@Homologacao","t");
    if(rc==0)rc=lua_pcallk(l,0,1,0,IntPtr.Zero,IntPtr.Zero);
    UIntPtr n;
    var p=lua_tolstring(l,-1,out n);
    if(p==IntPtr.Zero||n.ToUInt64()>4096)throw new InvalidOperationException("Saída Lua inválida.");
    byte[] output=new byte[n.ToUInt32()];
    Marshal.Copy(p,output,0,output.Length);
    var text=Encoding.UTF8.GetString(output);
    if(rc!=0)throw new InvalidOperationException(text);
    return text;
   }finally{lua_close(l);}
  }
 }
}
"@
Add-Type -TypeDefinition $src
}
$path=Join-Path $server 'Data\Scripts\LuaScript'
$src=if($Instalado){$path}else{Join-Path $base 'Nucleo\Consultas'}
$main=[IO.File]::ReadAllText("$src\ScriptMain.lua")
$welcome=[IO.File]::ReadAllText("$src\Welcome.lua")
$core=[IO.File]::ReadAllText("$path\System\ScriptCore.lua")
if($PreviaLua -and $Instalado){throw 'Use apenas um modo de leitura'}
$cmd=if($PreviaLua){$PreviaLua}else{[IO.File]::ReadAllText("$src\B9Consultas.lua")}
$xml=[IO.File]::ReadAllText("$server\Data\Lang\English.xml")
$block=[xml][regex]::Match($xml,'(?s)<Command>.*?</Command>').Value
$policy=[IO.File]::ReadAllText("$base\regras.json")|ConvertFrom-Json
if(!$cmd.Contains("local meta = $($policy.reset.nivel)")){throw 'Meta divergente'}
if(!$cmd.Contains("local pontosPorReset = $($policy.reset.pontos)")){throw 'Pontos de reset divergentes'}
foreach($f in $policy.reset.faixas){
 $fim=if($null -eq $f.ate){2147483647}else{$f.ate}
 if(!$cmd.Contains("{$($f.de), $fim, $($f.zen)}")){throw 'Faixa de reset divergente'}
}
$ids=@{}
$names=@{}
foreach($el in $block.Command.Msg){
 if($ids.ContainsKey($el.ID) -or $names.ContainsKey($el.Text)){throw 'Duplicacao de comando'}
 $ids[$el.ID]=$el.Text
 $names[$el.Text]=$el.ID
}
foreach($entry in [regex]::Matches($cmd,'\[(\d+)\] = "(/[^"]+)"')){
 $idcmd=$entry.Groups[1].Value
 $label=$entry.Groups[2].Value
 if($Instalado){
  if($ids[$idcmd] -ne $label){throw 'Comando fora do mapa'}
 }elseif(($ids.ContainsKey($idcmd) -or $names.ContainsKey($label)) -and $ids[$idcmd] -ne $label){throw 'Colisao com comando existente'}
}
# Recusar dados defasados se qualquer um dos mundos ou a agenda mudar.
$chaves=@('AddExperienceRate','AddMasterExperienceRate','AddEventExperienceRate','AddQuestExperienceRate','ItemDropRate','MoneyAmountDropRate') + @(1..6|ForEach-Object {"PlusItemLevelMixRate$_"})
foreach($mundo in 'GameServer','GameServerCS'){
 $ativo=[IO.File]::ReadAllText("$server\$mundo\DATA\GameServerInfo - Command.dat")
 foreach($i in 0..3){
  foreach($campo in @('Switch',("Enable_AL$i"),("Level_AL$i"),("Money_AL$i"))){
   $esperadoNativo=if($campo -like 'Level*'){400}else{0}
   if($ativo -notmatch ("(?m)^CommandReset"+$campo+"\s*=\s*"+$esperadoNativo+"\s*(?:;[^\r\n]*)?$")){throw 'Rever aviso de reset atual'}
  }
 }
 $config=@{}
 foreach($nome in 'Common','ChaosMix'){
   foreach($line in [IO.File]::ReadAllLines("$server\$mundo\DATA\GameServerInfo - $nome.dat")){
     if($line -match '^\s*(\w+_AL[0-3])\s*=\s*(\d+)\s*(;.*)?$' -and $chaves -contains ($Matches[1] -replace '_AL[0-3]$','')){
       $config.Add($Matches[1],[int]$Matches[2])
     }
   }
 }
 foreach($al in 0..3){
   $valores=foreach($chave in $chaves){
      $key=$chave+'_AL'+$al
      if(!$config.ContainsKey($key)){throw "Ausente em $mundo $key"}
      $config[$key]
   }
   if(!$cmd.Contains("[$al] = {"+($valores -join ',')+"},")){throw "Consultar taxas atualizadas de $mundo AL$al"}
 }
}
$agenda=[IO.File]::ReadAllText("$base\Eventos\agenda.json")|ConvertFrom-Json
$eventos=@{bc='BloodCastle';ds='DevilSquare';cc='ChaosCastle';it='IllusionTemple';red='Invasion-1';golden='Invasion-2';wizard='Invasion-3';medusa='Invasion-8'}
foreach($codigo in $eventos.Keys){
 $ev=@($agenda.eventos|Where-Object {$_.id -eq $eventos[$codigo]})
 if($ev.Count -ne 1){throw "Evento ausente ou duplicado $codigo"}
 $nome=$ev[0].nome -replace '^Invas.+? · ',''
 $esperado=$codigo+' = "'+$nome+'|'+($ev[0].horarios -join ' ')+'",'
 if(!$cmd.Contains($esperado)){throw "Revisar agenda em $codigo"}
}
$perfil=[IO.File]::ReadAllText("$base\Vip\perfil.json") | ConvertFrom-Json
if($perfil.faixas.Count -ne 4 -or $perfil.reserva -ne 1 -or ($perfil.disponiveis -join ',') -ne 'Free,Ouro,Diamante'){throw 'Faixas VIP invalidas'}
$itens=[xml]::new()
$itens.XmlResolver=$null
$itens.Load("$server\Data\Item\Item.xml")
foreach($j in '12/15/Chaos','14/13/Bless','14/14/Soul','14/16/Life','14/22/Creation','14/31/Guardian','14/42/Harmony'){
 $secao,$idx,$joia=$j.Split('/')
 if($itens.SelectNodes("/ItemList/Section[@Index='$secao']/Item[@Index='$idx' and @Name='Jewel of $joia']").Count -ne 1){throw "Revisar a joia $joia na Season instalada"}
}
$metas=[IO.File]::ReadAllText("$base\Eventos\metas.json")|ConvertFrom-Json
$arena=@($metas.metas|Where-Object id -eq 'arena')
if($arena.Count -ne 1 -or $arena[0].alvo -ne 25 -or $arena[0].mapa -ne 6){throw 'Rever cenario de abates da Arena'}
$esperados=@()
foreach($al in 0..3){
 $nome=$perfil.faixas[$al]
 $real=if($al -eq 1){'Free'}else{$nome}
 $pl=@($policy.vip|Where-Object nome -eq $real)
 if($pl.Count -ne 1 -or $nome -ne @('Free','Reservada','Ouro','Diamante')[$al]){throw 'Plano desconhecido'}
 $esperados+='['+$al+']={"'+$nome+'",'+$pl[0].xp+','+$pl[0].baus+','+$pl[0].farm+'}'
}
$desafios=[IO.File]::ReadAllText("$base\Eventos\desafios.json")|ConvertFrom-Json
$modoDesafio=$cmd.Contains('-- B9DESAFIOS ')
if(!$modoDesafio){throw 'Desafios ausentes no perfil'}
$origemCodigo=[IO.File]::ReadAllText("$server\GameServer\DATA\GameServerInfo - Common.dat")
if($origemCodigo -notmatch '(?m)^ServerCode\s*=\s*(\d+)\s*$'){throw 'Codigo do GS ausente'}
$codigoTeste=[int]$Matches[1]
$lua=@"
local vipEsperado={$($esperados -join ',')}
local _ENV={math=math,table=table,string=string,assert=assert,pairs=pairs,ipairs=ipairs,pcall=pcall,next=next,error=error,tonumber=tonumber,tostring=tostring,type=type,setmetatable=setmetatable}
local logs, notices, count={}, {}, 0
function print(...) error('Registro invalido') end
function LogAdd(n,msg) table.insert(logs,msg) end
function GCNoticeSend(i,n,msg) assert(i==4) table.insert(notices,msg) end
local now=0
function GetTickCount() return now end
local p={Level=400,MasterLevel=1300,Reset=10,LevelUpPoint=42,Money=5000000,AccountLevel=0,Type=1,Map=6,Live=1,
         RuudMoney=830,LoadWarehouse=0,WarehouseLock=0,WarehouseNumber=2,WarehouseMoney=710,
         AttackCustomOffline=0,PShopCustomOffline=0}
local alvo={Type=2,Map=6}
function GetUser(i)
 assert(i==4 or i==2)
 return setmetatable({}, {__index=i==4 and p or alvo, __newindex=function() error('Consulta tentou gravar') end})
end
function gObjIsConnectedGP(i) return i==4 end
function OBJECT_USER_RANGE(i) return i==4 end
function OBJECT_MONSTER_RANGE(i) return i==2 end
function GET_ITEM(s,i) return 512*s+i end
local itens={[12*512+15]=7,[14*512+13]=1,[14*512+14]=2,[14*512+16]=3,[14*512+22]=4,[14*512+31]=5,[14*512+42]=0}
function InventoryGetItemCount(i,id,n)
 assert(i==4 and n==-1 and itens[id])
 return itens[id]
end
local ativoRodadas=$($desafios.ativo.ToString().ToLowerInvariant())
io={open=function(nome,modo)
    if nome=="../../Hard/Dados/PontosMaster/inicio.log" and modo=="ab" then
        return {write=function(_,s) assert(s=="B9-MASTER-CLASSE\n") return true end,close=function()return true end}
    end
    assert(nome=="DATA/GameServerInfo - Common.dat" and modo=="rb")
    return {read=function()return "ServerCode = $codigoTeste\r\n" end,close=function()return true end}
end}
local mods={}
mods['LuaScript.System.ScriptCore']=function()
$core
end
mods['LuaScript.Welcome']=function()
$welcome
end
mods['LuaScript.B9Consultas']=function()
$cmd
end
function murequire(n) return mods[n]() end
$main
io=nil
local function check(b) if not b then error('falha na assercao '..(count+1),2) end count=count+1 end
BridgeFunction_OnCharacterEntry(4)
check(#notices==3)
check(#logs==(ativoRodadas and 3 or 2))
for i=1,71 do
 local handled=(i>=3 and i<=8) or i==12 or i==23 or i==65
 check(BridgeFunction_OnCommandManager(4,i,'')==(handled and 1 or 0))
end
local function verify(code,expected,arg)
 now=now+1001
 notices={}
 check(BridgeFunction_OnCommandManager(4,code,arg or '')==1)
 assert(notices[1] and notices[1]:find(expected,1,true), 'codigo '..code..' esperado '..expected..' recebido '..(notices[1] or '-')); count=count+1
end
verify(78,'Master 10')
verify(79,'itens 40, Zen 50')
verify(80,'bases 1 a 6')
check(notices[2]=='60 / 60 / 50 / 50 / 40 / 40')
verify(81,'Use /eventos bc')
verify(81,'Blood Castle','  BC  ')
check(notices[2]:find('14:00 16:00',1,true))
verify(81,'Chaos Castle','cc')
verify(81,'Devil Square','ds')
verify(81,'Illusion Temple','it')
verify(81,'Use /eventos','golden')
verify(82,'Use /boss red')
verify(82,'Medusa','medusa')
verify(82,'Golden','golden')
verify(82,'Red Dragon','red')
verify(82,'White Wizard','wizard')
verify(82,'Use /boss','BC')
verify(83,'modulo: 1')
BridgeFunction_OnCharacterEntry(4)
verify(83,'modulo: 1')
BridgeFunction_OnCharacterClose(4)
BridgeFunction_OnCharacterClose(4)
verify(83,'modulo: 0')
BridgeFunction_OnCharacterEntry(4)
p.AccountLevel=1
verify(78,'Master '..vipEsperado[1][2])
p.AccountLevel=5
verify(78,'indisponivel')
p.AccountLevel=0
for al=0,3 do
 p.AccountLevel=al
 local esperado=vipEsperado[al]
 verify(78,'AL'..al..' | XP normal '..esperado[2]..' | Master '..esperado[2]..' |')
 p.AccountExpireDate='2027-01-18 08:00:00'
 verify(76,'Plano '..esperado[1]..' (AL'..al..') | Baus: '..esperado[3]..' | Farm offline: '..esperado[4]..' h')
 if al==2 or al==3 then
  check(notices[2] and notices[2]:find(p.AccountExpireDate,1,true))
  p.AccountExpireDate='<html>'
  verify(76,esperado[1])
  check(notices[2] and notices[2]:find('painel',1,true))
 else check(#notices==1) end
 verify(79,'AL'..al..' | Indices de drop')
 verify(80,'AL'..al..' | Melhoria')
end
p.AccountLevel=0
verify(81,'Use /eventos',string.rep('X',128))
verify(82,'Use /boss','red foo')
check(BridgeFunction_OnCommandManager(4,120,'')==0)
verify(89,'1 GP por ciclo')
verify(90,'Rankings')
verify(91,'10000 Zen')
verify(91,'/move Arena','Arena 2')
verify(91,'/move ','auto')
verify(73,'20000 Zen','1000')
verify(81,'pausados','off')
verify(81,'ativos','on')
verify(92,'Chaos 7 | Bless 1 | Soul 2 | Life 3')
check(notices[2]=='Creation 4 | Guardian 5 | Harmony 0')
verify(92,'Use apenas','depositar')
p.AccountIndex,p.CharacterIndex=6123,9876
local encaminhado,aberturas=nil,0
verify(92,'Chaos 7','painel')
check(notices[3]:find('indisponivel',1,true))
os={time=function()return 1800000000 end}
io={open=function(nome,modo)
 aberturas=aberturas+1
 assert(nome=='../../Hard/Dados/Joias/6123-9876.txt' and modo=='wb')
 return {write=function(_,linha)encaminhado=linha return true end,close=function()return true end}
end}
verify(92,'Chaos 7')
check(aberturas==0)
verify(92,'Chaos 7',' PAINEL ')
check(notices[3]:find('10 min',1,true))
check(encaminhado=='J1|6123-9876|1800000000|7|1|2|3|4|5|0|fim')
p.AccountIndex=0
verify(92,'Chaos 7','painel')
check(aberturas==1 and notices[3]:find('indisponivel',1,true))
p.AccountIndex,p.AttackCustomOffline=6123,1
verify(92,'Chaos 7','painel')
check(aberturas==1)
p.AttackCustomOffline=0
verify(92,'Use apenas','painel 9876')
check(aberturas==1)
io={open=function()return nil end}
verify(92,'Chaos 7','painel')
check(notices[3]:find('indisponivel',1,true))
os,io=nil,nil
itens[14*512+13]=-1
verify(92,'indisponivel')
itens[14*512+13]=1
verify(93,'5000000 Zen | 830 Ruud')
check(notices[2]:find('desbloqueie',1,true))
p.LoadWarehouse,p.WarehouseLock=1,1
verify(94,'830 Ruud')
check(notices[2]:find('desbloqueie',1,true))
p.WarehouseLock=0
for _,code in ipairs({93,94}) do
 verify(code,'830 Ruud')
 check(notices[2]=='Bau 2 carregado | 710 Zen')
 verify(code,'Use apenas','sacar')
end
verify(95,'Mercado > Meus anuncios')
check(notices[2]:find('/offstore',1,true))
p.Class,p.Strength,p.Dexterity,p.Vitality,p.Energy,p.Leadership=0,18,18,15,30,0
verify(98,'/f 8 | /a 13 | /v 4 | /e 17','2 3 1 4 0')
check(notices[2]:find('Nada foi aplicado',1,true))
verify(98,'/f 11 | /a 11 | /v 10 | /e 10','1 1 1 1 0')
verify(98,'Dark Lord','1 1 1 1 1')
p.Class=4
verify(98,'/c 42','0 0 0 0 1')
p.Class,p.Strength=0,65000
verify(98,'Limite','1 0 0 0 0')
p.Strength=18
for _,a in ipairs({'0 0 0 0 0','1 2 3 4','-1 2 3 4 0','2 3 1 4 0 extra','65001 0 0 0 0'}) do
 verify(98,'Use /autostat',a)
end
verify(99,'Central Hard > Reset','2 3 1 4 0')
verify(12,'Central Hard > Reset','  AuTo ')
check(notices[2]:find('2 min desconectado',1,true))
check(p.LevelUpPoint==42 and p.Money==5000000)
verify(97,'/participar bc')
verify(97,'Blood Castle','bc')
verify(97,'Use /eventos','invalido')
verify(96,'0 abates nesta sessao')
check(notices[3]:find('Gremory Case',1,true))
BridgeFunction_OnMonsterDie(4,4)
BridgeFunction_OnMonsterDie(2,2)
p.AttackCustomOffline=1
BridgeFunction_OnMonsterDie(4,2)
p.AttackCustomOffline,p.PShopCustomOffline=0,1
BridgeFunction_OnMonsterDie(4,2)
p.PShopCustomOffline,p.Map=0,0
BridgeFunction_OnMonsterDie(4,2)
p.Map,alvo.Map=6,0
BridgeFunction_OnMonsterDie(4,2)
alvo.Map,alvo.Type=6,3
BridgeFunction_OnMonsterDie(4,2)
alvo.Type=2
verify(96,'0 abates nesta sessao')
notices={}
for k=1,12 do
 BridgeFunction_OnMonsterDie(4,2)
 BridgeFunction_OnMonsterDie(2,4)
end
check(#notices==0)
BridgeFunction_OnMonsterDie(4,2)
BridgeFunction_OnMonsterDie(2,4)
check(#notices==1 and notices[1]:find('25 abates',1,true))
verify(96,'26 abates nesta sessao | Meta de treino 25')
BridgeFunction_OnCharacterClose(4)
BridgeFunction_OnMonsterDie(4,2)
BridgeFunction_OnCharacterEntry(4)
verify(96,'0 abates nesta sessao')
verify(72,'400 + 1300 = 1700')
verify(73,'42')
verify(74,'5000000 Zen')
verify(75,'reset 11 no nivel 1700 por 5000000 Zen')
check(notices[2]=='Faltam 0 niveis e 0 Zen da mochila.')
check(notices[3]:find(''..(11*$($policy.reset.pontos))..' ($($policy.reset.pontos) por reset)',1,true))
check(notices[4]:find('Central Hard > Reset',1,true))
p.Reset=150
verify(75,'500000000 Zen')
check(notices[2]:find('495000000 Zen',1,true))
p.Level=100
p.MasterLevel=0
p.Reset=0
p.Money=9000
for i=0,3 do
 p.AccountLevel=i
 verify(75,'reset 1 no nivel 1700 por 1000000 Zen')
 check(notices[2]=='Faltam 1600 niveis e 991000 Zen da mochila.')
 check(notices[3]:find('$($policy.reset.pontos) ($($policy.reset.pontos) por reset)',1,true))
 check(#notices==4)
end
p.Money=10000000
p.Level=400
p.MasterLevel=1300
p.Reset=2147483646
verify(75,'500000000 Zen')
check(notices[3]:find('fora do limite',1,true))
p.Reset=2147483647
verify(75,'indisponivel')
p.Reset=-1
verify(75,'indisponivel')
p.Reset=10
p.MasterLevel=nil
verify(75,'indisponivel')
check(#notices==1)
p.MasterLevel=1300
p.AccountLevel=0
verify(76,'Free')
p.AccountLevel=3
verify(76,'AL3')
verify(77,'/resetinfo')
verify(74,'Use apenas','-1')
check(BridgeFunction_OnCommandManager(4,73,'')==1 and #notices==1)
BridgeFunction_OnCharacterClose(4)
check(BridgeFunction_OnCommandManager(4,73,'')==1 and #notices==2)
p.Money=nil
verify(74,'indisponivel')
check(BridgeFunction_OnCommandManager(4,500,'')==0)
-- Simulacao do objeto nativo em memoria, sem chamar SQL ou enviar pacotes.
local fail,reenter=nil,false
function gObjCharacterReduceZen(o,z)
 if fail=='zen' then return false end
 o.Money=o.Money-z
 return true
end
function gObjCharacterSetZen(o,z) o.Money=z end
function UserCalcAttribute(i)
 if reenter then reenter=false; check(BridgeFunction_OnCommandManager(i,84,'42')==1) end
 if fail=='calc' then error('recalculo') end
 return true
end
function UserInfoSend(i) return fail~='sync' end
function GetUser(i) assert(i==4) return p end
p.Live,p.Teleport,p.DieRegen,p.MapServerMoveRequest,p.MapServerMoveQuit=1,0,0,0,0
p.Money,p.LevelUpPoint,p.Class=10000000,15000,4
local privado={}
p.Index=4
function GCChatTargetSend(user,target,txt)
 assert(user==p and target==4 and txt:sub(1,5)=='B9 | ' and #txt<=75)
 table.insert(privado,txt)
end
local stats={'Strength','Dexterity','Vitality','Energy','Leadership'}
for id,attr in ipairs(stats) do
 p[attr]=30
 for _,code in ipairs({id+2,id+83}) do
  local before,pts,z=p[attr],p.LevelUpPoint,p.Money
  reenter=true
  verify(code,'20000 Zen','1000')
  check(privado[#privado]:find('20000 Zen',1,true)~=nil)
  check(p[attr]==before+1000 and p.LevelUpPoint==pts-1000 and p.Money==z-20000)
  check(BridgeFunction_OnCommandManager(4,code,'100')==1 and p.LevelUpPoint==pts-1000)
 end
end
p.Class=1
local before,pts,z=p.Strength,p.LevelUpPoint,p.Money
verify(84,'inteira','/addene 70')
verify(6,'insuficientes','/addene 6000')
check(p.LevelUpPoint==pts and p.Money==z)
verify(88,'Dark Lord','100')
for _,arg in ipairs({'','1.5','-1','66000','1 1','0','1000000000000000000000'}) do verify(84,'inteira',arg) end
verify(84,'insuficientes','5001')
check(before==p.Strength and p.Money==z and p.LevelUpPoint==pts)
p.Strength=65000
verify(84,'limite','1')
p.Strength=before
p.Money=10000
verify(84,'Zen insuficiente','1')
p.Money=z
for _,f in ipairs({'zen','calc','sync'}) do
 fail=f
 verify(84,'preservados','100')
 check(before==p.Strength and p.Money==z and p.LevelUpPoint==pts)
end
for _,code in ipairs({12,23,65}) do verify(code,'desligado') end
p.LoadMasterLevel=1
p.Transaction,p.PShopOpen,p.PShopTransaction=0,0,0
function CheckMasterLevel(u) return true end
function CheckEnhanceLevel(u) return true end
verify(12,'desligado')
check(notices[#notices]:find('Master: sim | Enhance: sim',1,true))
function InventoryGetFreeSlotCount(i) return 2 end
function InventoryCheckSpaceByItem(i,id) return id==GET_ITEM(14,13) end
verify(92,'2 casas livres','espaco')
check(notices[1]:find('Bless: sim',1,true))
p.Experience,p.MasterExperience=1250,3200
p.Map=6
verify(91,'iniciada','iniciar')
check(BridgeFunction_OnValidateSkillUse(4,7,2)==true)
check(BridgeFunction_OnValidateSkillUse(4,15,2)==true)
check(BridgeFunction_OnValidateSkillUse(4,nil,2)==true)
check(BridgeFunction_OnValidateSkillUse(27,25,2)==true)
p.Money,p.Experience,p.MasterExperience=p.Money-7,1280,3210
verify(91,'Zen liquido -7','medir')
check(notices[2]:find('XP normal +30 | XP Master +10',1,true))
check(notices[4]:find('Habilidades observadas: 2 | Ultimo ID: 15',1,true))
BridgeFunction_OnCharacterClose(4)
BridgeFunction_OnCharacterEntry(4)
verify(91,'iniciada','medir')
verify(91,'Zen liquido','medir')
check(notices[4]:find('Sem registro',1,true))
p.Map=4
verify(91,'mudou','medir')
p.Map=6
verify(91,'encerrada','cancelar')
p.PKLevel,p.PKCount,p.PKTime=5,3,999
p.LevelUpPoint,p.Money=42,12000000
function PKLevelSend(i,pk) return fail~='pk' end
for _,falha in ipairs({'zen','sync','pk'}) do
 fail=falha
 verify(8,'Custo 4000000 Zen')
 verify(8,'preservados','confirmar')
 check(p.Money==12000000 and p.PKLevel==5 and p.PKCount==3 and p.PKTime==999)
end
fail=nil
verify(8,'Custo 4000000 Zen')
p.PKTime=997
fail='pk'
verify(8,'cancelada','confirmar')
check(p.PKTime==997 and p.PKCount==3 and p.PKLevel==5 and p.Money==12000000)
fail=nil
verify(8,'Custo 4000000 Zen')
p.PKTime=995
verify(8,'concluido','confirmar')
check(p.Money==8000000 and p.PKLevel==3 and p.PKCount==0 and p.PKTime==0)
verify(8,'Sem previsao','confirmar')
verify(8,'nao tem PK')
p.PKLevel=6
verify(8,'Custo 6000000 Zen')
p.PKTime=500
verify(8,'ficha mudou','confirmar')
check(p.Money==8000000)
local valores={}
for i,k in ipairs(stats) do valores[i]=p[k] end
for _,falha in ipairs({'zen','sync','calc'}) do
 fail=falha
 verify(98,'Simulacao','2 3 1 4 0')
 verify(98,'preservados','confirmar')
 for i,k in ipairs(stats) do check(p[k]==valores[i]) end
 check(p.Money==8000000 and p.LevelUpPoint==42)
end
fail=nil
verify(98,'Simulacao','2 3 1 4 0')
p.LevelUpPoint=43
verify(98,'ficha mudou','confirmar')
p.LevelUpPoint=42
verify(98,'Simulacao','2 3 1 4 0')
now=now+30001
verify(98,'Sem previsao','confirmar')
verify(98,'Simulacao','2 3 1 4 0')
p.PShopOpen=1
verify(98,'Sem previsao','confirmar')
p.PShopOpen=0
verify(98,'Simulacao','2 3 1 4 0')
p.CharacterIndex=12
verify(98,'Sem previsao','confirmar')
p.CharacterIndex=9876
verify(98,'Simulacao','2 3 1 4 0')
reenter=true
verify(98,'concluido','confirmar')
for i,v in ipairs({8,13,4,17,0}) do check(p[stats[i]]==valores[i]+v) end
check(p.LevelUpPoint==0 and p.Money==8000000-40420)
verify(98,'Sem previsao','confirmar')
if ativoRodadas then
 local t={hour=1,min=$($desafios.minuto),year=2026,month=12,day=22,yday=356,wday=3}
 local arquivos={}
 os={time=function()return 1800000000 end,date=function()return t end}
 io={open=function(caminho,modo)
   assert(modo=="a+b" and caminho:match("^%.%./%.%./Hard/Dados/Desafios/20261222%d%d%.txt$"))
   arquivos[caminho]=arquivos[caminho] or ""
   return {seek=function(_,tipo) if tipo=="end" then return #arquivos[caminho] end return 0 end,
     read=function()return arquivos[caminho] end,
     write=function(_,v) arquivos[caminho]=arquivos[caminho]..v return true end,
     flush=function()return true end, close=function()return true end}
 end}
 verify(97,'Calculo','desafio')
 local a,b,c=notices[1]:match("(%d+) x (%d+)%) %+ (%d+)")
 local certo=tostring(tonumber(a)*tonumber(b)+tonumber(c))
 verify(97,'Use /participar resposta','resposta -')
 verify(97,'incorreta','resposta 0')
 BridgeFunction_OnCharacterClose(4)
 BridgeFunction_OnCharacterEntry(4)
 verify(97,'ja respondeu','resposta '..certo)
 p.AccountIndex,p.CharacterIndex=1001,1002
 verify(97,'medalha','resposta '..certo)
 verify(97,'venceu','resposta '..certo)
 p.AccountIndex,p.CharacterIndex=1003,1004
 verify(97,'vencedor','desafio')
 check(arquivos["../../Hard/Dados/Desafios/2026122201.txt"]=="R1|2026122201|6123|9876|0|fim\nR1|2026122201|1001|1002|1|fim\n")
 t.hour=2
 verify(97,'Palavra embaralhada','desafio')
 t.hour=3
 verify(97,'Quiz','desafio')
 arquivos["../../Hard/Dados/Desafios/2026122203.txt"]="parcial"
 verify(97,'indisponivel','desafio')
 t.min=t.min+$($desafios.duracaoMin)
 verify(97,'nesse horario','desafio')
end
-- Simula entrada e reconexão com o mesmo índice de jogador em cada família.
-- Nenhuma confirmação anterior pode sobreviver à saída da sessão.
for familia=0,14 do
 BridgeFunction_OnCharacterClose(4)
 p.Class,p.AccountIndex,p.CharacterIndex=familia,9000+familia,9100+familia
 p.Money,p.Reset,p.Level,p.MasterLevel,p.LevelUpPoint=2000000,0,400,1300,500
 p.Map,p.AccountLevel=6,0
 BridgeFunction_OnCharacterEntry(4)
 verify(75,'reset 1 no nivel 1700 por 1000000 Zen')
 verify(99,'Central Hard > Reset')
 verify(12,'desligado')
 check(notices[#notices]:find('Master: sim | Enhance: sim',1,true))
 verify(91,'iniciada','iniciar')
 check(BridgeFunction_OnValidateSkillUse(4,15,2)==true)
 verify(98,'Simulacao',familia==4 and '1 1 1 1 1' or '1 1 1 1 0')
 BridgeFunction_OnCharacterClose(4)
 BridgeFunction_OnCharacterEntry(4)
 verify(98,'Sem previsao','confirmar')
 verify(91,'iniciada','medir')
 verify(96,'0 abates')
 check(p.Money==2000000 and p.LevelUpPoint==500 and p.Reset==0)
end
return tostring(count)
"@
$total=[int][MuB9.TesteLua]::Testar($lua)
if($total -lt 800){throw "Verificacoes insuficientes"}
"$total testes em Lua 5.4.4 com ScriptCore da instalacao. Instalado=$Instalado"
