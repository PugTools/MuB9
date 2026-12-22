using System;
using System.Collections.Generic;
using System.Linq;
using System.IO;
using System.Text;
using System.Globalization;
using System.Xml;
using System.Xml.Linq;
using System.Web.Script.Serialization;
using System.Security.Cryptography;
namespace MuB9.Eventos {
 public static class Arquivo {
  public static readonly TimeZoneInfo SP=TimeZoneInfo.FindSystemTimeZoneById("E. South America Standard Time");
  public static readonly CultureInfo Inv=CultureInfo.InvariantCulture;
  public static readonly JavaScriptSerializer Json=new JavaScriptSerializer{MaxJsonLength=10000000,RecursionLimit=35};
  public static DateTime Local(){return TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow,SP);}
  public static string Iso(DateTime d){
    var t=DateTime.SpecifyKind(d,DateTimeKind.Unspecified);
    if(SP.IsInvalidTime(t)||SP.IsAmbiguousTime(t))throw new InvalidDataException("Hora local inválida ou ambígua.");
    return new DateTimeOffset(t,SP.GetUtcOffset(t)).ToString("yyyy-MM-ddTHH:mm:sszzz",Inv);
  }
  public static string Hash(string path){using(var s=File.OpenRead(path))using(var h=SHA256.Create())return BitConverter.ToString(h.ComputeHash(s)).Replace("-","");}
  public static void Escrever(string target,object obj){
    string path=Path.GetFullPath(target);
    string temp=path+"."+Guid.NewGuid().ToString("N")+".novo";
    Directory.CreateDirectory(Path.GetDirectoryName(path));
    File.WriteAllText(temp,Json.Serialize(obj),new UTF8Encoding(false));
    if(File.Exists(path))File.Replace(temp,path,null);else File.Move(temp,path);
  }
 }
 public sealed class AgendaNativa {
   readonly string raiz, modelo;
   readonly Dictionary<string,Dictionary<string,string>> cfg=new Dictionary<string,Dictionary<string,string>>();
   readonly Dictionary<string,string> hashes=new Dictionary<string,string>();
   readonly List<object> defs=new List<object>();
   readonly List<Ocorrencia> ocorrencias=new List<Ocorrencia>();
   readonly HashSet<string> chaves=new HashSet<string>();
   readonly DateTime de,ate;
   class Ocorrencia {public string id,nome,inicio,fim,servidor;}
   class Horario {
     public int ano,mes,dia,dow,h,m,s;
     public bool Vale(DateTime d){return (ano<0||ano==d.Year)&&(mes<0||mes==d.Month)&&(dia<0||dia==d.Day)&&(dow<0||dow==1+(int)d.DayOfWeek);}
     public string Rotulo(){
       string pre=dow<0?"":new[]{"","Dom","Seg","Ter","Qua","Qui","Sex","Sáb"}[dow]+" ";
       if(ano>0||mes>0||dia>0)pre+=String.Format("{0}/{1}/{2} ",dia>0?dia.ToString():"*",mes>0?mes.ToString():"*",ano>0?ano.ToString():"*");
       return pre+h.ToString("00")+":"+m.ToString("00")+(s>0?":"+s.ToString("00"):"");
     }
   }
   static int Int(string t,int a,int b,bool wildcard=false){
     if(wildcard&&(t=="*"||t=="-1"))return -1;
     int v;if(!int.TryParse(t,NumberStyles.None,Arquivo.Inv,out v)||v<a||v>b)throw new InvalidDataException("Valor fora da faixa no calendário.");
     return v;
   }
   static Horario H(params string[] r){
    if(r.Length!=7)throw new InvalidDataException("Horário incompatível.");
    return new Horario{ano=Int(r[0],1900,9999,true),mes=Int(r[1],1,12,true),dia=Int(r[2],1,31,true),dow=Int(r[3],1,7,true),h=Int(r[4],0,23),m=Int(r[5],0,59),s=Int(r[6],0,59)};
   }
   static Horario HoraXml(XElement x){return H(new[]{"Year","Month","Day","DayOfWeek","Hour","Minute","Second"}.Select(n=>(string)x.Attribute(n)).ToArray());}
   static IEnumerable<string[]> Dat(string path,int section){
      bool active=false;
      foreach(string raw in File.ReadLines(path,Encoding.Default)){
        string s=raw.Split(new[]{"//"},StringSplitOptions.None)[0].Trim();if(s.Length==0)continue;
        if(!active){if(s==section.ToString())active=true;continue;}
        if(s=="end")yield break;
        yield return s.Split((char[])null,StringSplitOptions.RemoveEmptyEntries);
      }
      throw new InvalidDataException("Seção DAT incompleta em "+Path.GetFileName(path));
   }
   static XElement Xml(string path){
     using(var reader=XmlReader.Create(path,new XmlReaderSettings{DtdProcessing=DtdProcessing.Prohibit,XmlResolver=null,MaxCharactersInDocument=1500000}))
      return XElement.Load(reader);
   }
   string Registro(string relative){
     string path=Path.Combine(raiz,relative);
     if(!String.IsNullOrEmpty(modelo)&&File.Exists(Path.Combine(modelo,relative)))path=Path.Combine(modelo,relative);
     string hash=Arquivo.Hash(path);
     if(hashes.ContainsKey(relative)&&hashes[relative]!=hash)throw new IOException("Configuração alterada durante a leitura.");
     hashes[relative]=hash;return path;
   }
   public AgendaNativa(string root,string staging,DateTime primeiro,DateTime ultimo){
     raiz=Path.GetFullPath(root);modelo=staging;de=primeiro.Date;ate=ultimo.Date;
     if(ate<de||(ate-de).Days>92)throw new ArgumentException("Intervalo deve ter de 1 a 93 dias.");
     foreach(string server in new[]{"GameServer","GameServerCS"}){
       string sigla=server=="GameServer"?"GS":"GSCS";
       var dict=cfg[sigla]=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
       foreach(string tipo in new[]{"Path","Event"}){
         string f=Registro(server+"/DATA/GameServerInfo - "+tipo+".dat");
         foreach(var line in File.ReadLines(f,Encoding.Default)){
            string text=line.Split(';')[0].Trim();int pos=text.IndexOf('=');
            if(pos>0)dict[tipo+"."+text.Substring(0,pos).Trim()]=text.Substring(pos+1).Trim();
         }
       }
     }
   }
   bool On(string server,string flag){
     string value;
     if(!cfg[server].TryGetValue("Event."+flag,out value))return false;
     return Int(value,0,1)==1;
   }
   int Campo(string server,string nome){return Int(cfg[server]["Event."+nome],0,999999);}
   string Fonte(string campo,string arquivo,string chave,out string servidor){
     string rel="Event/"+arquivo;
     var ativos=new List<string>();
     foreach(string s in new[]{"GS","GSCS"}){
       if(!On(s,chave))continue;
       string path=cfg[s]["Path."+campo].Replace('\\','/').Replace("//","/");
       if(!path.Equals(rel,StringComparison.OrdinalIgnoreCase))throw new InvalidDataException("Caminho inesperado para "+campo+". Revisar exportador.");
       ativos.Add(s);
     }
     servidor=String.Join(" + ",ativos);
     return ativos.Count==0?null:Registro("Data/"+rel);
   }
   void Add(string id,string nome,string server,string fonte, IEnumerable<Horario> times, double? duracao,string requisitos){
      var horas=times.ToList();if(horas.Count==0)return;
      if(duracao.HasValue&&(duracao.Value<=0||duracao.Value>1440))throw new InvalidDataException("Duração inválida em "+nome);
      defs.Add(new {id=id,nome=nome,servidor=server,fonte="Data/Event/"+fonte,horarios=horas.Select(x=>x.Rotulo()).Distinct().ToArray(),duracaoMin=duracao,requisitos=requisitos});
      for(var d=de;d<=ate;d=d.AddDays(1))foreach(var h in horas.Where(v=>v.Vale(d))){
         var t=d.AddHours(h.h).AddMinutes(h.m).AddSeconds(h.s);
         string stamp=Arquivo.Iso(t);
         if(!chaves.Add(id+"#"+stamp))throw new InvalidDataException("Horário duplicado em "+id);
         ocorrencias.Add(new Ocorrencia{id=id,nome=nome,inicio=stamp,fim=duracao.HasValue?Arquivo.Iso(t.AddMinutes(duracao.Value)):null,servidor=server});
      }
   }
   void Classico(string key,string title){
      string s,fn=key+".dat",f=Fonte(key,fn,key+"Event",out s);
      if(f==null)return;
      string principal=s.Split(' ')[0];
      string requisitos=key=="BloodCastle"?"Máximo de "+Campo(principal,"BloodCastleMaxUser")+" jogadores. "+(On(principal,"BloodCastleNeedCloakToOpenInterface")?"Capa exigida.":""):
       key=="DevilSquare"?"Máximo de "+Campo(principal,"DevilSquareMaxUser")+" jogadores.":
       key=="ChaosCastle"?"Mínimo de "+Campo(principal,"ChaosCastleMinUser")+" participante(s).":
       "Mínimo de "+Campo(principal,"IllusionTempleMinUser")+" jogadores. A variante Renewal tem arquivo próprio. Confirmar no jogo.";
      Add(key,title,s,fn,Dat(f,1).Select(r=>H(r)),Int(Dat(f,0).Single()[2],1,1440),requisitos);
   }

   public int Exportar(string output){
     string s,f;
     Classico("BloodCastle","Blood Castle");
     Classico("DevilSquare","Devil Square");
     Classico("ChaosCastle","Chaos Castle");
     Classico("IllusionTemple","Illusion Temple");
     f=Fonte("MossMerchant","MossMerchant.dat","MossMerchantEvent",out s);
     if(f!=null)Add("MossMerchant","Mercador Moss",s,"MossMerchant.dat",Dat(f,0).Select(r=>H(r)),Campo(s.Split(' ')[0],"MossMerchantEventTime"),"O valor e a moeda da aposta dependem da categoria.");
     f=Fonte("CastleDeepEvent","CastleDeepEvent.dat","CastleDeepEvent",out s);
     if(f!=null)Add("CastleDeep","Castle Deep",s,"CastleDeepEvent.dat",Dat(f,0).Select(r=>H(r)),Campo(s.Split(' ')[0],"CastleDeepEventTime"),"Invasão de Castle Deep.");
     f=Fonte("Crywolf","Crywolf.dat","CrywolfEvent",out s);
     if(f!=null)Add("Crywolf","Crywolf",s,"Crywolf.dat",Dat(f,0).Where(v=>v.Length==8&&v[0]=="0"&&v[1]=="1").Select(r=>H("*",r[2],r[3],r[4],r[5],r[6],"0")),null,"Fases sucessivas. Confira os avisos no mapa.");
     f=Fonte("InvasionManager","InvasionManager.xml","InvasionManagerSwitch",out s);
     if(f!=null)foreach(var inv in Xml(f).Elements("InvasionInfo")){
        int id=Int((string)inv.Attribute("ID"),0,500);
        string name=(string)inv.Attribute("Name");
        if(String.IsNullOrWhiteSpace(name))throw new InvalidDataException("Invasão sem nome.");
        Add("Invasion-"+id,"Invasão · "+name,s,"InvasionManager.xml",inv.Element("Schedule").Elements("Info").Select(HoraXml),Int((string)inv.Attribute("InvasionTime"),1,86400)/60.0,"Janela configurada. Verifique o anúncio de início no jogo.");
     }
     f=Fonte("BonusManager","BonusManager.dat","BonusManagerSwitch",out s);
     if(f!=null)foreach(var def in Dat(f,1)){
        int id=Int(def[0],0,255);
        Add("Bonus-"+id,"Happy Hour",s,"BonusManager.dat",Dat(f,0).Where(r=>r[0]==def[0]).Select(r=>H(r.Skip(1).ToArray())),Int(def[3],1,86400)/60.0,"Bônus conforme as regras do evento no servidor.");
     }
     f=Fonte("BossBattleEvent","BossBattleEvent.xml","BossBattleEventSwitch",out s);
     if(f!=null){
        var xml=Xml(f);var host=s.Split(' ')[0];
        Add("BossBattle","Boss Battle",s,"BossBattleEvent.xml",xml.Element("Schedule").Elements("Info").Select(HoraXml),Int((string)xml.Attribute("EventTime"),1,1440),"Nível mínimo "+Campo(host,"BossBattleEventMinLevel")+". Até "+Campo(host,"BossBattleMaxUser")+" participantes.");
     }
     f=Fonte("ArcaBattle","ArcaBattle.xml","ArcaBattleEvent",out s);
     if(f!=null){
        var xml=Xml(f);var days=xml.Element("ActiveDay");
        if((string)xml.Attribute("Enable")=="1"){
          var active=new[]{"Sun","Mon","Tue","Wed","Thu","Fri","Sat"}.Select((name,index)=>new {day=index+1,enabled=(string)days.Attribute(name)=="1"}).Where(v=>v.enabled).ToArray();
          var hours=new List<Horario>();
          foreach(var start in xml.Element("Schedule").Elements("Start"))foreach(var day in active)
            hours.Add(H("*","*","*",day.day.ToString(),(string)start.Attribute("Hour"),(string)start.Attribute("Minute"),"0"));
          Add("ArcaBattle","Arca Battle",s,"ArcaBattle.xml",hours,null,"Cadastro da guild. A fase de combate dura "+Int((string)xml.Attribute("Duration"),1,1440)+" min após os preparativos.");
        }
     }
     f=Fonte("DevilSquareBattleSchedule","TormentedSquareBattle/DevilSquareBattle.xml","TormentedSquareBattleSwitch",out s);
     if(f!=null)Add("TormentedSquareBattle","Tormented Square Battle",s,"TormentedSquareBattle/DevilSquareBattle.xml",
       Xml(f).Element("EventSchedule").Elements("Start").Select(x=>H("*","*","*","*",(string)x.Attribute("Hour"),(string)x.Attribute("Minute"),"0")),null,
       "Mínimo de "+Campo(s.Split(' ')[0],"TormentedSquareBattleMinUser")+" participante(s).");
     var obj=new { fuso="America/Sao_Paulo", atualizadoEm=Arquivo.Iso(Arquivo.Local()),de=de.ToString("yyyy-MM-dd"),ate=ate.ToString("yyyy-MM-dd"),eventos=defs,ocorrencias=ocorrencias.OrderBy(o=>o.inicio,StringComparer.Ordinal).ThenBy(o=>o.id,StringComparer.Ordinal).ToList()};
     foreach(var rel in hashes.Keys.ToList())Registro(rel);
     Arquivo.Escrever(output,obj);
     Arquivo.Escrever(Path.Combine(Path.GetDirectoryName(Path.GetFullPath(output)),"fontes.json"),hashes);
     return ocorrencias.Count;
   }
 }
}
