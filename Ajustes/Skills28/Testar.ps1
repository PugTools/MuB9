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
$p='Ajustes\Skills28';$base=(Resolve-Path 'Server season 20.2-3\Data\Scripts\LuaScript').Path;$src=[IO.File]::ReadAllText((Resolve-Path "$p\Medir.lua"));$test=[IO.File]::ReadAllText((Resolve-Path "$p\Simular.lua"));$script=[IO.File]::ReadAllText("$base\ScriptMain.lua").Replace('murequire("LuaScript.B9Consultas")',$src+[Environment]::NewLine+'murequire("LuaScript.B9Consultas")');$lua="local function core() "+[IO.File]::ReadAllText("$base\System\ScriptCore.lua") + [Environment]::NewLine + "end core() " + $test.Replace('-- TESTE',"function murequire(_) end"+[Environment]::NewLine+$script);[MuB9.TesteLua]::Testar("local function testB9() "+$lua+[Environment]::NewLine+"end local ok,msg=xpcall(testB9,debug.traceback) if not ok then error(tostring(msg)) end return msg");$dir="$env:LOCALAPPDATA\MuB9\AWS\Site20261227\B9Cast28";[void][IO.Directory]::CreateDirectory($dir);[IO.File]::WriteAllText("$dir\ScriptMain.lua",$script,[Text.UTF8Encoding]::new($false));(Get-FileHash "$dir\ScriptMain.lua").Hash
