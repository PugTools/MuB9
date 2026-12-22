using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Text;

namespace MuB9.Eventos {
 public static class TesteAgenda {
  static int count;
  static void Check(bool ok,string label){ if(!ok)throw new InvalidDataException(label); count++; }
  static void Recusar(Action a,string label){
   try{a();}catch(InvalidDataException){count++;return;}
   throw new InvalidDataException(label);
  }
  static DateTime Dia(int n,int h=0,int m=0){ return new DateTime(2026,12,n,h,m,0); }
  static Evento EventoTeste(string tipo){
   return new Evento{id="teste",nome="Teste",tipo=tipo,canal="laboratorio",mensagem="Teste {min}",
    ativo=true,duracaoMin=15,prioridade=1,dias=new[]{29},horarios=new[]{"00:15"},valores=new string[0],
    mapas=new int[0],data="2026-12-16",mes=2};
  }
  public static int Executar(string dir,string temp){
   count=0;
   var g=Arquivo.Json.Deserialize<Grade>(File.ReadAllText(Path.Combine(dir,"calendario.json")));
   var r=Arquivo.Json.Deserialize<Regras>(File.ReadAllText(Path.Combine(dir,"..","regras.json")));
   var seed=new byte[32];
   Func<DateTime,Estado> ver=t=>Agendador.Recalcular(g,r,t,seed,null);
   string dia="America/Sao_Paulo";
   Check(g.fuso==dia&&Arquivo.Iso(Dia(16))=="2026-12-16T00:00:00-03:00","Fuso");
   var seg=ver(Dia(14));
   foreach(var xp in new[]{10,20,40,80,160,320}){
    Check(seg.Xp(xp)==2*xp,"Segunda");
    Check(ver(Dia(20)).Xp(xp)==1.5m*xp,"Domingo");
   }
   var ter=ver(Dia(15));
   Check(ter.efeitos["xp"]==1&&ter.efeitos["comuns"]==1&&ter.efeitos["joias"]==2,"Joias");
   var qua=ver(Dia(16,20,45));
   Check(qua.efeitos["chaosPP"]==15,"Quarta");
   foreach(var min in g.avisos){
    qua=Agendador.Recalcular(g,r,Dia(16,21).AddMinutes(-min),seed,qua);
    Check(qua.historico.Count(a=>a.chave.StartsWith("frenzy|")&&a.acao=="aviso-"+min)==1,"Aviso único");
   }
   var high=Agendador.Recalcular(g,r,Dia(16,21),seed,qua);
   Check(high.efeitos["chaosPP"]==25&&high.ChanceChaos(60,5,100)==90&&high.ChanceChaos(95,10,100)==100,"Frenzy");
   Check(high.historico.Any(x=>x.acao=="suspenso"&&x.chave.StartsWith("chaos|")),"Suspensão");
   var replay=Agendador.Recalcular(g,r,Dia(16,21),seed,high);
   Check(replay.historico.Count==high.historico.Count,"Repetição");
   var back=Agendador.Recalcular(g,r,Dia(16,22),seed,replay);
   Check(back.efeitos["chaosPP"]==15&&back.historico.Count(x=>x.acao=="retomada"&&x.chave.StartsWith("chaos|"))==1,"Retomada");
   Check(back.historico.Any(x=>x.acao=="fim"&&x.chave.StartsWith("frenzy|")),"Fim do Frenzy");
   var qui=Agendador.Recalcular(g,r,Dia(17),seed,back);
   Check(qui.efeitos["chaosPP"]==0&&qui.efeitos["comuns"]==2&&qui.efeitos["joias"]==1,"Quinta");
   foreach(int h in new[]{12,16,20,23})Check(ver(Dia(18,h)).ativos.Any(x=>x.id=="sexta"),"Sexta");
   Check(ver(Dia(18,22)).ativos.Any(x=>x.id=="apocalipse"),"Apocalipse");
   foreach(var v in new[]{new {d=19,h=19,id="nacoes"},new {d=19,h=21,id="royale"},new {d=20,h=21,id="siege"}}){
    var agora=ver(Dia(v.d,v.h));
    Check(agora.ativos.Single(j=>j.canal=="principal").id==v.id&&agora.historico.Any(x=>x.acao=="conflito"),"Prioridade "+v.id);
   }
   var dom=ver(Dia(20,23,59));
   Check(dom.efeitos["elegiveis"]==1.5m&&dom.efeitos["chaosPP"]==10,"Bônus de domingo");
   var prox=Agendador.Recalcular(g,r,Dia(21),seed,dom);
   Check(prox.efeitos["elegiveis"]==1&&prox.efeitos["chaosPP"]==0&&prox.efeitos["xp"]==2,"Virada");
   Recusar(()=>Agendador.Recalcular(g,r,Dia(20),seed,prox),"Relógio retrocedeu");
   foreach(string tipo in new[]{"manual","data","horario","mensal","anual"}){
    var ev=EventoTeste(tipo);
    ev.Validar();
    DateTime t=tipo=="anual"?new DateTime(2028,2,29):tipo=="mensal"?Dia(29):Dia(16);
    Check(ev.Gerar(t,seed).Count()==(tipo=="horario"?24:1),"Tipo "+tipo);
    if(tipo!="horario")Check(!ev.Gerar(t.AddDays(1),seed).Any(),"Janela indevida "+tipo);
    ev.ativo=false;
    Check(!ev.Gerar(t,seed).Any(),"Desativação "+tipo);
   }
   foreach(var ev in g.eventos.Where(a=>a.tipo=="anual")){ev.Validar();Check(!ev.ativo,"Sazonal ligado");}
   var inv=EventoTeste("anual");inv.dias=new[]{30};Recusar(inv.Validar,"30 de fevereiro");
   inv=EventoTeste("mensal");inv.horarios=new[]{"25:00"};Recusar(inv.Validar,"Hora inválida");
   inv=EventoTeste("manual");inv.data=null;Recusar(inv.Validar,"Data ausente");
   var vend=g.eventos.Single(x=>x.id=="mercador");
   for(int i=1;i<=31;i++){
    var windows=vend.Gerar(Dia(i),seed).ToList();
    Check(windows.Count==3&&windows.All(x=>x.mapa.HasValue&&vend.mapas.Contains(x.mapa.Value)),"Sorteio de mapas");
    Check(windows[0].ate<=windows[1].de&&windows[1].ate<=windows[2].de&&windows[2].ate<=Dia(i).AddDays(1),"Intervalo aleatório");
    Check(windows.Select(x=>x.ocorrencia+x.mapa).SequenceEqual(vend.Gerar(Dia(i),seed).Select(x=>x.ocorrencia+x.mapa)),"Sorteio após reinício");
   }
   var old=g.eventos;
   g.eventos=g.eventos.Concat(new[]{old[0]}).ToArray();
   Recusar(()=>ver(Dia(16)),"IDs duplicados");
   g.eventos=old;
   if(Directory.Exists(temp))throw new IOException("Diretório de teste já existe");
   var first=Agendador.Tick(dir,temp,Dia(16,21));
   var second=Agendador.Tick(dir,temp,Dia(16,21));
   Check(first.historico.Count==second.historico.Count&&first.efeitos["chaosPP"]==second.efeitos["chaosPP"],"Reabertura do estado");
   var third=Agendador.Tick(dir,temp,Dia(16,22));
   Check(third.efeitos["chaosPP"]==15&&third.historico.Any(x=>x.acao=="fim"),"Fim após abertura");
   using(var l=new FileStream(Path.Combine(temp,"agendador.lock"),FileMode.Open,FileAccess.ReadWrite,FileShare.None)){
    bool bloqueou=false;try{Agendador.Tick(dir,temp,Dia(16,23));}catch(IOException){bloqueou=true;}
    Check(bloqueou,"Acesso concorrente");
   }
   return count;
  }
 }
}
