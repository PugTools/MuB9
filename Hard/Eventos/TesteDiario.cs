using System;
using System.IO;
using System.Threading;
using System.Threading.Tasks;
using System.Linq;
using System.Security.Cryptography;

namespace MuB9.Eventos {
 public static class TesteDiario {
  static int n;
  static void Exigir(bool ok,string nome){
   if(!ok)throw new InvalidDataException("Falha em "+nome);
   n++;
  }
  public static int Main(string[] args){
   if(args.Length!=3)return 2;
   string pasta=args[0],etapa=args[2];
   Guid sessao=Guid.ParseExact(args[1],"N");
   string dir=Path.Combine(pasta,"Laboratorio","Objetivos-reinicio-"+args[1]);
   string arquivo=Path.Combine(dir,"diario.bin");
   var t=new DateTime(2026,12,31,23,58,0,DateTimeKind.Unspecified);
   var d=new DiarioMissoes(pasta,sessao,etapa=="inicio");
   if(etapa=="inicio"){
    Exigir(d.Total()==0,"estado inicial");
    Exigir(!d.Concluir("teste","utc",t.ToUniversalTime(),45,100),"tempo UTC sem conversão");
    Exigir(!d.Concluir("teste","quest",t,45,49),"nível");
    Exigir(d.Concluir("teste","quest",t,45,100),"missão");
    Exigir(d.Pendentes().Length==2,"missão e conquista");
    var premio=d.Pendentes().Single(x=>x.Origem=="conquista");
    Exigir(d.Confirmar(premio,"recibo-1"),"confirmação");
    for(int i=0;i<24;i++)Exigir(d.Fato("teste","a"+i,t,"abate",1,6),"progresso da Arena");
    Exigir(d.Fato("teste","col-a",t,"colecao",1,null,"obj1"),"coleção");
    Exigir(d.Fato("teste","col-b",t,"colecao",1,null,"obj2"),"coleção");
    Exigir(d.Fato("outra","quest",t,"nivel",400),"outra conta");
    Exigir(d.Pendentes().Length==2&&d.Total()==29,"pendências antes de sair");
   }else if(etapa=="retomada"){
    Exigir(d.Pendentes().Length==2&&d.Total()==29,"reconstrução");
    Exigir(d.Pendentes().Single(x=>x.Conta=="teste").Origem=="missao","confirmação persistida");
    Exigir(!d.Concluir("TeStE","quest",t,45,100),"recibo do outro processo");
    Exigir(!d.Fato("teste","a0",t,"abate",1,6),"abate duplicado");
    Exigir(!d.Fato("teste","hora",t.AddMinutes(-1),"boss"),"relógio regressivo após retomada");
    Exigir(d.Fato("teste","col-repetido",t,"colecao",1,null,"obj1")&&d.Pendentes().Length==2,"objeto único");
    Exigir(d.Fato("teste","col-c",t,"colecao",1,null,"obj3")&&d.Pendentes().Length==3,"conjunto completado");
    var m2=new DiarioMissoes(pasta,sessao);
    int aceitos=0;
    Parallel.For(0,16,i=>{if((i%2==0?d:m2).Fato("teste","a24",t,"abate",1,6))Interlocked.Increment(ref aceitos);});
    Exigir(aceitos==1&&d.Pendentes().Length==4,"escrita concorrente");
    var arena=d.Pendentes().Single(x=>x.Referencia.Contains("meta-arena-"));
    Exigir(!d.Confirmar(arena,"recibo-1"),"comprovante reutilizado");
    Exigir(m2.Confirmar(arena,"recibo-2"),"aceita confirmação da outra instância");
    Exigir(!d.Confirmar(arena,"recibo-3"),"segunda confirmação");
    Exigir(!d.Concluir("teste","quest",t.AddMinutes(2),45,100),"reenvio em outro ano");
    Exigir(d.Concluir("teste","jan",t.AddMinutes(2),45,100),"virada diária");
    Exigir(d.Total()==34&&d.Pendentes().Length==4,"entregas após virada");
   }else if(etapa=="conferencia"){
    Exigir(d.Total()==34&&d.Pendentes().Length==4,"abertura final");
    Exigir(!d.Pendentes().Any(x=>x.Referencia.Contains("arena")),"sem reenviar Arena");
    Exigir(d.Pendentes().Count(x=>x.Referencia.Contains("diaria-45-"))==2,"dois períodos diferentes");
    Exigir(d.Pendentes().Count(x=>x.Conta=="outra")==1,"isolamento");
    var copia=File.ReadAllBytes(arquivo);
    d.ValidarCopia(copia);
    copia[copia.Length/2]^=1;
    bool recusou=false;
    try{d.ValidarCopia(copia);}catch(CryptographicException){recusou=true;}
    Exigir(recusou,"cópia adulterada");
    recusou=false;
    try{new DiarioMissoes(pasta,sessao,true);}catch(IOException){recusou=true;}
    Exigir(recusou,"recriação indevida");
    Exigir(d.Total()==34&&Directory.EnumerateFiles(dir,"*.anterior").Count()==34,"versões de recuperação");
   }else return 3;
   Console.WriteLine("{0} {1} {2} {3} {4}",etapa,System.Diagnostics.Process.GetCurrentProcess().Id,n,d.Total(),d.Pendentes().Length);
   return 0;
  }
 }
}
