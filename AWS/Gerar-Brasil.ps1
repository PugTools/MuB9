#requires -Version 5.1
# DB-IP Lite, https://db-ip.com/ (CC BY 4.0). Seleciona apenas IPv4 BR e agrega intervalos adjacentes.
param([Parameter(Mandatory)][string]$Saida)
$ErrorActionPreference='Stop'
$base=Join-Path $env:LOCALAPPDATA 'MuB9\AWS'
$file=Join-Path $base 'dbip-country-lite-2026-12.csv.gz'
if(!(Test-Path -LiteralPath $file)){
    [void][IO.Directory]::CreateDirectory($base)
    Invoke-WebRequest -Uri 'https://download.db-ip.com/free/dbip-country-lite-2026-12.csv.gz' -UseBasicParsing -OutFile $file -TimeoutSec 90
}
$gz=[IO.Compression.GzipStream]::new([IO.File]::OpenRead($file),[IO.Compression.CompressionMode]::Decompress)
try{if((Get-FileHash -InputStream $gz -Algorithm SHA1).Hash -ne '54E57BDFDA449E0BE2DC91C3331E1A6AA6F5D7AC'){throw 'Divergencia no CSV oficial da DB-IP'}}finally{$gz.Dispose()}
if(!('MuB9Faixas' -as [type])){
Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Net;
using System.Collections.Generic;
public static class MuB9Faixas {
 public static long Numero(string ip) {
    byte[] b=IPAddress.Parse(ip).GetAddressBytes();
    if(b.Length!=4)throw new InvalidDataException("Apenas IPv4");
    return ((long)b[0]<<24) + ((long)b[1]<<16) + ((long)b[2]<<8) + b[3];
 }
 static string Ip(long n) {
    return String.Format("{0}.{1}.{2}.{3}",n>>24,(n>>16)&255,(n>>8)&255,n&255);
 }
 static string Intervalo(long a,long b){return a==b?Ip(a):Ip(a)+"-"+Ip(b);}
 public static string[] Ler(TextReader csv,string admin) {
    long ultimo=-1, a=-1, b=-1, cliente=Numero(admin);
    string linha,origem="desconhecido";
    List<string> faixas=new List<string>();
    while((linha=csv.ReadLine())!=null) {
      if(linha.IndexOf(':')>=0)continue;
      string[] s=linha.Split(',');
      if(s.Length!=3)throw new InvalidDataException("Layout CSV");
      long inicio=Numero(s[0]), fim=Numero(s[1]);
      if(inicio<=ultimo || fim<inicio)throw new InvalidDataException("Ordem IPv4");
      ultimo=fim;
      if(inicio<=cliente && cliente<=fim)origem=s[2];
      if(s[2]!="BR") continue;
      if(inicio<=16777215 || fim>=3758096384 || (inicio<2147483648L && fim>=2130706432L))throw new InvalidDataException("Intervalo invalido");
      if(inicio==b+1){b=fim;continue;}
      if(a>=0)faixas.Add(Intervalo(a,b));
      a=inicio;b=fim;
    }
    if(a>=0)faixas.Add(Intervalo(a,b));
    if(faixas.Count<1000 || faixas.Count>75000)throw new InvalidDataException("Conferir tamanho da lista");
    Console.WriteLine("Pais do IP administrativo na base: "+origem);
    return faixas.ToArray();
 }
}
'@
}
$addr=([string](Invoke-RestMethod 'https://checkip.amazonaws.com' -TimeoutSec 12)).Trim()
$sr=[IO.StreamReader]::new([IO.Compression.GzipStream]::new([IO.File]::OpenRead($file),[IO.Compression.CompressionMode]::Decompress))
try{$list=[MuB9Faixas]::Ler($sr,$addr)}finally{$sr.Dispose()}
if(Test-Path -LiteralPath $Saida){throw 'Arquivo de saida ja existe'}
[IO.File]::WriteAllLines($Saida,$list,[Text.Encoding]::ASCII)
"IPv4 brasileiros: $($list.Length) intervalos, base de dezembro de 2026"
