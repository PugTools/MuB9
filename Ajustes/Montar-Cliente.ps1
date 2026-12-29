#requires -Version 5.1
param([Parameter(Mandatory=$true)][string]$Perfil,[Parameter(Mandatory=$true)][string]$Destino)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$baseCli=Join-Path $PSScriptRoot 'BaseLimpa\[MUDevs Emulator] Base Client S20.2-3'
$patch=Join-Path $PSScriptRoot 'PT-BR\Cliente'
$guia=Join-Path $root 'Distribuicao\Guia-MU-B9.html'
$perfilPath=(Get-Item -LiteralPath $Perfil).FullName
if((Get-Item -LiteralPath $perfilPath).Length -ne 149672){throw 'Tamanho inesperado para o perfil da temporada.'}
if((Get-FileHash -LiteralPath "$baseCli\main.exe").Hash -ne 'CA2AE63DAD25AC5DF90D0C345D7B1495180CBD1B730EE9085AD8A2EA2937B4B7' -or (Get-FileHash -LiteralPath "$baseCli\Main.dll").Hash -ne 'F2836AD18053142C11820CE631B32F14D395C56F27D7C22BD179CA8BE989AD0E' -or (Get-FileHash -LiteralPath "$baseCli\1 - StartGame.exe").Hash -ne 'B1800522B905F2D66F5DAA863E7C23961DD3D452EE273E6403783501224157E7'){throw 'Base divergente.'}
$out=[IO.Path]::GetFullPath($Destino)
if([IO.Path]::GetExtension($out) -ine '.zip' -or (Test-Path -LiteralPath $out) -or (Test-Path -LiteralPath ($out+'.sha256'))){throw 'Use um nome .zip novo.'}
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
Add-Type -ReferencedAssemblies System.IO.Compression,System.IO.Compression.FileSystem,System.Core -TypeDefinition @'
using System;
using System.IO;
using System.IO.Compression;
using System.Collections.Generic;
using System.Text;
using System.Security.Cryptography;
public static class MuClientZip {
 static void Add(Dictionary<string,string> files, string name, string src){
    if(("\\"+name+"\\").Contains("\\..\\") || name.Contains(":") || name.StartsWith("\\") || (File.GetAttributes(src)&FileAttributes.ReparsePoint)!=0)throw new Exception("Arquivo inesperado "+name);
    files.Add("MU B9/"+name.Replace('\\','/'),src);
 }
 public static void Make(string clean, string patch, string guide, string profile, string output) {
    var srcs=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
    var sha=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
    int replaced=0;
    var files=Directory.GetFiles(clean,"*",SearchOption.AllDirectories);
    if(files.Length!=35303)throw new Exception("Quantidade inesperada na base.");
    var skip=new HashSet<string>(new string[]{".log",".rar",".dmp",".bak",".ps1",".cmd",".bat",".lnk",".devs",".reg",".sql",".etl"},StringComparer.OrdinalIgnoreCase);
    foreach(var f in files){
       string name=f.Substring(clean.Length+1);
       if(skip.Contains(Path.GetExtension(f))||name.StartsWith("ScreenShots\\",StringComparison.OrdinalIgnoreCase))continue;
       var alt=Path.Combine(patch,name);
       if(File.Exists(alt)){
         if(!name.Equals("Data\\Custom\\Lang\\English.xml",StringComparison.OrdinalIgnoreCase) && !name.Equals("Data\\Local\\Eng\\Item.bmd",StringComparison.OrdinalIgnoreCase) && !name.StartsWith("Data\\InGameShopScript\\512.2011.006\\IBS",StringComparison.OrdinalIgnoreCase))throw new Exception("Copia nao permitida");
         Add(srcs,name,alt);replaced++;
       }else Add(srcs,name,f);
    }
    if(replaced!=5)throw new Exception("Conferir traducoes do cliente");
    Add(srcs,"Guia-MU-B9.html",guide);Add(srcs,"mu.devs",profile);
    using(var hasher=SHA256.Create()){
      using(var dest=new FileStream(output,FileMode.CreateNew,FileAccess.Write,FileShare.None))
      using(var zip=new ZipArchive(dest,ZipArchiveMode.Create,false,Encoding.UTF8)){
        zip.CreateEntry("MU B9/ScreenShots/");
        foreach(var p in srcs){
          var data=File.ReadAllBytes(p.Value);
          sha.Add(p.Key,BitConverter.ToString(hasher.ComputeHash(data)));
          var entry=zip.CreateEntry(p.Key,CompressionLevel.Fastest);
          using(var stream=entry.Open())stream.Write(data,0,data.Length);
        }
      }
      Console.WriteLine("Criado. Conferindo "+sha.Count+" arquivos.");
      using(var zip=ZipFile.OpenRead(output)){
        foreach(var z in zip.Entries){
          if(z.FullName=="MU B9/ScreenShots/")continue;
          using(var s=z.Open())if(BitConverter.ToString(hasher.ComputeHash(s))!=sha[z.FullName])throw new Exception("Falha no ZIP "+z.FullName);
          sha.Remove(z.FullName);
        }
      }
      if(sha.Count!=0)throw new Exception("Entradas ausentes");
      Console.WriteLine("ZIP verificado. "+srcs.Count+" arquivos. Idioma em "+replaced+" arquivos.");
    }
 }
}
'@
[MuClientZip]::Make($baseCli,$patch,$guia,$perfilPath,$out)
$hash=(Get-FileHash -LiteralPath $out).Hash
[IO.File]::WriteAllText($out+'.sha256',($hash+'  '+[IO.Path]::GetFileName($out)+[Environment]::NewLine),[Text.Encoding]::ASCII)
Get-Item -LiteralPath $out|Select-Object Name,Length
Get-Date -Format s
