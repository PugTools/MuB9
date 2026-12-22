#requires -Version 5.1
# Homologação offline. Execute em Windows PowerShell 64 bits.
[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$base=Split-Path -Parent $PSScriptRoot
$server=Join-Path (Split-Path -Parent $base) 'Server season 20.2-3'
$lib=Join-Path $server 'GameServer\lua-5.4.4.dll'
$sha='B3A87FDFBB081D44FD7D0BE68F92F89B7694CE6F4D16B54460DC3D1EDE14DEA3'
if(![Environment]::Is64BitProcess -or (Get-FileHash -LiteralPath $lib).Hash -ne $sha -or
   (Get-FileHash -LiteralPath "$server\GameServerCS\lua-5.4.4.dll").Hash -ne $sha){throw 'Revise a arquitetura e a DLL Lua da build.'}
$cfg=Get-Content -LiteralPath "$base\regras.json" -Raw -Encoding UTF8|ConvertFrom-Json
if($cfg.ambiente -ne 'homologacao' -or $cfg.grandReset -or $cfg.reset.nivel -ne 1700){throw 'Política diferente da homologada.'}
$classes=Get-Content -LiteralPath "$PSScriptRoot\classes.json" -Raw -Encoding UTF8|ConvertFrom-Json
if($classes.Count -ne 15 -or ($classes.id|Sort-Object -Unique).Count -ne 15){throw 'Classes ausentes ou repetidas'}
$dir=Join-Path $PSScriptRoot 'Homologacao'
$regras=[IO.File]::ReadAllText("$dir\Regras.lua")
if(!$regras.Contains("level=$($cfg.reset.nivel), points=$($cfg.reset.pontos), maxStat=65000, baseCost=$($cfg.servicos.atributoBase), perPoint=$($cfg.servicos.atributoPonto),")){throw 'Regenere os parâmetros Lua.'}
foreach($classe in $classes){
    $stats=$classe.forca,$classe.agilidade,$classe.vitalidade,$classe.energia,$classe.comando
    if(!$regras.Contains("[$($classe.id)]={"+($stats -join ',')+'},') -or $classe.classeBD -ne 16*$classe.id -or $classe.arvoreMaster -le 0 -or $classe.arvoreEnhanced -le 0){throw "Revisar classe $($classe.id)"}
}
$rows=0
foreach($b in 0,1){
    $table=[IO.File]::ReadAllLines("$dir\ResetTable-base$b.amostra")
    if($table.Count -ne $cfg.reset.faixas.Count+2 -or $table[-1] -ne 'end'){throw "Layout inesperado na tabela $b"}
    $next=1L
    foreach($faixa in $cfg.reset.faixas){
        $end=if($null -eq $faixa.ate){[int]::MaxValue}else{$faixa.ate}
        if($faixa.de -ne $next -or $end -lt $next -or $faixa.zen -le 0 -or !$regras.Contains("{$next,$end,$($faixa.zen)},")){throw "Faixa inconsistente em $next"}
        $expected=@(($next-1+$b),($end-1+$b))+(@($cfg.reset.nivel)*4)+(@($faixa.zen)*4)+(@($cfg.reset.pontos)*4)
        $actual=$table[1+($rows%$cfg.reset.faixas.Count)].Trim() -split '\s+'
        if(($actual -join ' ') -ne ($expected -join ' ')){throw "Divergência na base $b em $next"}
        $next=1L+$end
        $rows++
    }
    if($next -ne 2147483648L){throw 'Faixa final ausente'}
}
# Somente o código em texto dos três arquivos do núcleo recebe funções básicas, strings, matemática e tabelas.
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
$module=[IO.File]::ReadAllText("$PSScriptRoot\Progresso.lua")
$checks=[IO.File]::ReadAllText("$PSScriptRoot\Teste-Nucleo.lua")
$script=@"
local _ENV={math=math,table=table,string=string,assert=assert,pairs=pairs,ipairs=ipairs,pcall=pcall,next=next,error=error,tonumber=tonumber,tostring=tostring,type=type}
local core=(function()
$module
end)()
local cfg=(function()
$regras
end)()
return (function(...)
$checks
end)(core,cfg)
"@
$result=[int][MuB9.TesteLua]::Testar($script)
if($result -le 0){throw 'Nenhum teste confirmado'}
[pscustomobject]@{Ambiente='homologacao';TestesLua=$result;Classes=$classes.Count;Faixas=$cfg.reset.faixas.Count;LinhasComparadas=$rows;DLL=$sha}
