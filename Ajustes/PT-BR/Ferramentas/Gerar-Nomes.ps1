#requires -Version 5.1
param([Parameter(Mandatory=$true)][string]$Origem,[Parameter(Mandatory=$true)][string]$Destino)
$ErrorActionPreference='Stop'
Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Text;
using System.Collections.Generic;
public static class MuLocalNames {
 public static uint Check(byte[] b,int p,int count,uint key) {
  unchecked{
  uint sum=key<<9;
  for(int i=0;i+3<count;i+=4) {
   uint f=BitConverter.ToUInt32(b,p+i);
   if((((uint)(i>>2)+key)&1)==0)sum^=f;else sum+=f;
   if(i%16==0)sum^=(sum+key)>>((i>>2)%8+1);
  }
  return sum;
  }
 }
 public static string[] Names(byte[] b,int size){
  var enc=Encoding.GetEncoding(1252); int n=BitConverter.ToInt32(b,0);
  if(n*size+8!=b.Length)throw new InvalidDataException("unexpected record layout");
  var keys=new byte[]{252,207,171};
  var result=new string[n];
  var copy=new byte[64];
  for(int i=0;i<n;i++){
   int at=4+i*size;
   for(int j=0;j<64;j++)copy[j]=(byte)(b[at+528+j]^keys[j%3]);
   int length=Array.IndexOf<byte>(copy,0);
   if(length < 0)throw new InvalidDataException("unexpected length");
   result[i]=enc.GetString(copy,0,length);
  }
  return result;
 }
}
"@

$src=(Get-Item -LiteralPath $Origem -ErrorAction Stop).FullName
$dest=[IO.Path]::GetFullPath($Destino)
if(Test-Path -LiteralPath $dest){throw 'Escolha uma nova copia de destino.'}
$b=[IO.File]::ReadAllBytes($src)
if($b.Length -ne 3073436 -or [BitConverter]::ToInt32($b,0) -ne 4341 -or [BitConverter]::ToUInt32($b,$b.Length-4) -ne 3294869716 -or [MuLocalNames]::Check($b,4,$b.Length-8,0xe2f1) -ne 3294869716){throw 'Requer Item.bmd Eng original da base S20.2-3 validada.'}
$names=[MuLocalNames]::Names($b,708)
$x=$b.Clone()
$mask=@(252,207,171)
$enc=[Text.Encoding]::GetEncoding(1252,[Text.EncoderFallback]::ExceptionFallback,[Text.DecoderFallback]::ExceptionFallback)
$rows=Import-Csv -LiteralPath "$PSScriptRoot\Nomes-itens.tsv" -Delimiter ([char]9) -Encoding utf8
$ids=@{}
foreach($line in $rows){
 $i=[int]$line.Registro
 if($i -lt 0 -or $i -ge $names.Length -or $ids.ContainsKey($i) -or $names[$i] -cne $line.Original){throw "Divergencia no registro $i"}
 $nome=$line.PSObject.Properties['Português'].Value
 $tmp=$enc.GetBytes($nome)
 if($tmp.Length -gt 60 -or !$tmp.Length -or $nome -match '[\x00-\x1F]'){throw "Tamanho ou caracteres invalidos no registro $i"}
 $ids[$i]=$nome
 $at=4+708*$i+528
 $num=[Math]::Max($tmp.Length,$names[$i].Length)+1
 for($j=0;$j -lt $num;$j++){
   $v=if($j -lt $tmp.Length){$tmp[$j]}else{0}
   $x[$at+$j]=$v -bxor $mask[$j%3]
 }
}
$stamp=[MuLocalNames]::Check($x,4,$x.Length-8,0xe2f1)
[BitConverter]::GetBytes($stamp).CopyTo($x,$x.Length-4)
$read=[MuLocalNames]::Names($x,708)
$test=$x.Clone()
for($i=0;$i -lt $names.Length;$i++){
 $target=if($ids.ContainsKey($i)){$ids[$i]}else{$names[$i]}
 if($read[$i] -cne $target){throw "Nome divergente $i"}
 if($ids.ContainsKey($i)){[Buffer]::BlockCopy($b,4+708*$i+528,$test,4+708*$i+528,64)}
}
[Buffer]::BlockCopy($b,$b.Length-4,$test,$b.Length-4,4)
if(![Linq.Enumerable]::SequenceEqual($b,$test)){throw 'Atributos ou IDs alterados'}
[void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
[IO.File]::WriteAllBytes($dest,$x)
$final=[IO.File]::ReadAllBytes($dest)
if([MuLocalNames]::Check($final,4,$final.Length-8,0xe2f1) -ne [BitConverter]::ToUInt32($final,$final.Length-4) -or ![Linq.Enumerable]::SequenceEqual($x,$final)){throw 'Falha de gravacao'}
"Traducoes $($ids.Count) / $($names.Length), nomes conferidos, atributos e IDs preservados, checksum valido."
