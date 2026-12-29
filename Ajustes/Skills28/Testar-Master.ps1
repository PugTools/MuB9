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
$arquivo=Join-Path $base 'Nucleo\Consultas\B9Consultas.lua'
$codigo=[IO.File]::ReadAllText($arquivo)
if((Get-FileHash $arquivo).Hash -ne (Get-FileHash "$server\Data\Scripts\LuaScript\B9Consultas.lua").Hash){throw 'Versoes diferentes'}
$tmp=[IO.Directory]::CreateDirectory((Join-Path $env:TEMP ('B9Lab-'+[Guid]::NewGuid()))).FullName
$lab=$codigo.Replace('../../Hard/Dados/PontosMaster/',$tmp.Replace('\','/')+'/')
$casos=@'
local p={Class=0,DBClass=4,Index=8,AccountIndex=1,CharacterIndex=2,Level=400,MasterLevel=35,LoadMasterLevel=1,Type=1,Reset=0,LevelUpPoint=0,MasterPoint=32,EnhancePoint=0}
local eventos={}
function BridgeFunctionAttach(k,v) eventos[k]=v end
function GetUser(i) assert(i==8) return p end
function gObjIsConnectedGP(i) return true end
function UserInfoSend(i) return true end
function LogAdd() end
function GCNoticeSend() end
function GetTickCount() return 1 end
local function mundo()
-- INSERIR
end
mundo()
local function entrar() eventos.OnCharacterEntry(8) end
local function testar(m,saldo)
 p.MasterLevel=m
 eventos.OnTimerThread()
 assert(p.LevelUpPoint==saldo,'nivel '..m..' esperado '..saldo..' obtido '..p.LevelUpPoint)
 assert(p.MasterPoint==32 and p.EnhancePoint==0)
end
entrar()
p.LoadMasterLevel=0 testar(35,0)
p.LoadMasterLevel=1 testar(35,175)
p.LevelUpPoint=0 testar(35,0)
eventos.OnCharacterClose(8) entrar() testar(35,0)
mundo() entrar() testar(35,0)
testar(36,5) testar(400,1825) testar(401,1830) testar(1300,6325) testar(1301,6325)
p.Reset=1 p.LevelUpPoint=500 testar(0,500) testar(1,505)
p.CharacterIndex=3 p.LevelUpPoint=0 testar(1300,6500)
p.CharacterIndex=4 p.Level=399 testar(100,6500)
p.Level=400 p.LevelUpPoint=0
local abrir=io.open io.open=function() return nil end testar(10,0) io.open=abrir testar(10,50)
for classe=0,14 do
 p.Class=classe p.DBClass=classe*16+4 p.CharacterIndex=20+classe p.LevelUpPoint=0
 local taxa=({[3]=7,[4]=7,[6]=7,[7]=7})[classe] or 5
 testar(1,taxa) testar(35,35*taxa) testar(400,400*taxa)
 mundo() entrar() testar(400,400*taxa) testar(401,401*taxa) testar(1300,1300*taxa)
end
p.Class=15 p.CharacterIndex=90 p.LevelUpPoint=0 testar(35,0)
return 'OK: 15 classes, retroativo, gasto, reconexao, recarga, 800/801, 1700, reset, troca e falha de disco'
'@
foreach($mundo in 'GameServer','GameServerCS'){
 $conf="$server\$mundo\DATA\GameServerInfo - Common.dat".Replace('\','/')
 $previa=$lab.Replace('DATA/GameServerInfo - Common.dat',$conf)
 [MuB9.TesteLua]::Testar($casos.Replace('-- INSERIR',$previa))
 $tmp2=[IO.Directory]::CreateDirectory((Join-Path $env:TEMP ('B9Lab-'+[Guid]::NewGuid()))).FullName
 $lab=$lab.Replace($tmp.Replace('\','/'),$tmp2.Replace('\','/'))
}
