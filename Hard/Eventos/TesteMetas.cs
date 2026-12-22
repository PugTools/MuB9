using System;
using System.IO;
using System.Linq;
using System.Xml;
using System.Threading;
using System.Threading.Tasks;
using System.Security.Cryptography;
using B9.Laboratorio;

namespace MuB9.Eventos {
 public static class TesteMetas {
  static int n;
  static void Check(bool result,string label){
   if(!result)throw new InvalidOperationException("Falha em "+label);
   n++;
  }
  static void Rejeitar(Action op,string label){
   try{op();}catch(InvalidOperationException){n++;return;}
   throw new InvalidOperationException("Deveria recusar "+label);
  }
  public static int[] Executar(XmlDocument quests,XmlDocument terrenos,string json,string pasta,Guid sessao){
   n=0;
   var t=new DateTime(2026,12,27,18,0,0);
   var m=new Missoes(quests,terrenos,json);
   try{new Missoes(quests,terrenos,json.Replace("homologacao","producao"));throw new InvalidOperationException("Ambiente inválido");}
   catch(FormatException){n++;}
   Check(!m.RegistrarFato("teste","x",t,"saldo"),"fato desconhecido");
   Check(!m.RegistrarFato("teste","x",t,"nivel",1701),"teto de nível");
   Check(!m.RegistrarFato("teste","x",t,"abate",1,99999),"mapa inválido");
   Check(!m.RegistrarFato("teste","x",t,"abate",25,6),"lote não confirmado");
   Check(!m.RegistrarFato("teste","x",t,"colecao"),"coleção sem identificador");
   Check(!m.RegistrarFato("teste","x",t,"guild",1,6),"mapa adulterado");
   Check(m.RegistrarFato("teste","x",t,"nivel",399)&&m.Pendentes().Length==0,"antes do 400");
   Check(!m.RegistrarFato("TesTe","x",t,"nivel",1700),"variação de caixa");
   Check(m.RegistrarFato("teste","y",t,"nivel",400)&&m.Pendentes().Length==1,"nível normal");
   Check(m.RegistrarFato("teste","z",t,"nivel",1700)&&m.Pendentes().Length==2,"nível máximo");
   Check(m.RegistrarFato("teste","reset",t,"reset")&&m.RegistrarFato("teste","baixo",t,"nivel",1),"reset");
   Check(m.RegistrarFato("teste","evolucao",t,"evolucao",5),"quinta classe");
   Check(!m.RegistrarFato("teste","extra",t,"evolucao",6),"classe inválida");
   for(int i=0;i<75;i++)Check(m.RegistrarFato("teste","lorencia"+i,t,"abate",1,0),"outro mapa");
   for(int i=0;i<24;i++)Check(m.RegistrarFato("teste","arena"+i,t,"abate",1,6),"arena");
   Check(!m.Pendentes().Any(x=>x.Referencia.Contains("abates")||x.Referencia.Contains("arena")),"limite do mapa");
   int accepted=0;
   Parallel.For(0,16,i=>{if(m.RegistrarFato("teste","ultimo",t,"abate",1,6))Interlocked.Increment(ref accepted);});
   Check(accepted==1,"16 recibos concorrentes");
   Check(m.Pendentes().Count(x=>x.Referencia.Contains("abates")||x.Referencia.Contains("arena"))==2,"dois objetivos");
   foreach(string ev in new[]{"boss","chaos","guild","comercio","pvp"})Check(m.RegistrarFato("teste",ev,t,ev),"eventos confirmados");
   foreach(int id in new[]{45,68,22})Check(m.Concluir("teste","q"+id,id,50,t),"missão");
   Check(!m.Concluir("tEsTe","q45",45,100,t),"mesma conta");
   Check(m.RegistrarFato("teste","col1",t,"colecao",1,null,"obj1")&&
      m.RegistrarFato("teste","col2",t,"colecao",1,null,"obj1")&&
      m.RegistrarFato("teste","col3",t,"colecao",1,null,"obj2")&&
      !m.Pendentes().Any(x=>x.Referencia.Contains("colecao")),"repetição de coleção");
   Check(m.RegistrarFato("teste","col4",t,"colecao",1,null,"obj3"),"terceiro objeto");
   for(int i=0;i<59;i++)Check(m.RegistrarFato("teste","tempo"+i,t.AddMinutes(i),"minuto-ativo"),"tempo elegível");
   Check(m.RegistrarFato("teste","mesmo",t.AddMinutes(58),"minuto-ativo")&&!m.Pendentes().Any(x=>x.Referencia.Contains("hora")),"minuto duplicado");
   Check(m.RegistrarFato("teste","fim",t.AddMinutes(59),"minuto-ativo"),"uma hora validada");
   var todos=m.Pendentes().ToArray();
   int conquistas=todos.Count(x=>x.Origem=="conquista"),missoes=todos.Count(x=>x.Origem=="missao");
   Check(conquistas==15&&missoes==9,"metas e conquistas");
   Check(!m.RegistrarFato("teste","voltar",t,"boss"),"relógio regressivo da conta");
   Check(m.RegistrarFato("outra","x",t,"boss"),"contas independentes");
   Check(m.RegistrarFato("teste","diaria",t.AddDays(1),"chaos")&&
         m.RegistrarFato("teste","semanal",t.AddDays(1),"boss")&&
         m.RegistrarFato("teste","mensal",new DateTime(2027,1,1),"reset"),"renovação");
   Check(m.Pendentes().Length==todos.Length+5,"renovação apenas das missões");
   // Simulação do consumo por um armazenamento isolado. A chave existe somente durante este teste.
   byte[] key=new byte[32];
   using(var rng=RandomNumberGenerator.Create())rng.GetBytes(key);
   Func<Motor> reabrir=()=>new Motor(pasta,sessao,()=>1800000000L,key);
   var motor=reabrir();
   motor.CriarConta("inicio","teste","participante",0);
   motor.CriarConta("segunda","outra","participante",0);
   foreach(var p in todos){
    var op="premio-"+p.Conta+"-"+p.Origem+"-"+p.Referencia;
    var original=motor.Premiar(op,p.Conta,p.Origem,p.Referencia,1);
    // Falha simulada entre gravar o prêmio e confirmar no módulo de objetivos.
    var repetido=reabrir().Premiar(op,p.Conta,p.Origem,p.Referencia,1);
    Check(original.Id==repetido.Id&&m.Confirmar(p)&&!m.Confirmar(p),"retentativa após reabertura");
    motor.Resgatar("resgate-"+p.Origem+"-"+p.Referencia,p.Conta,original.Id);
   }
   var estado=reabrir().Consultar();
   Check(estado.Premios.Count==todos.Length&&estado.Contas["teste"].GP==todos.Length,"conservação de GP");
   Rejeitar(()=>motor.Premiar("duplicado","outra",todos[0].Origem,todos[0].Referencia,1),"mesma pessoa em conta alternativa");
   Rejeitar(()=>motor.Resgatar("resgate-duplicado","teste",estado.Premios.Keys.First()),"resgate repetido");
   Check(m.Pendentes().Length==5,"somente o lote inicial confirmado");
   Array.Clear(key,0,key.Length);
   return new[]{n,missoes,conquistas,todos.Length};
  }
 }
}
