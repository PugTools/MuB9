using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;
using System.Xml;
using System.Web.Script.Serialization;
using System.Globalization;

namespace MuB9.Eventos {
 public sealed partial class Missoes {
  public sealed class Meta {
   public string id{get;set;}
   public string evento{get;set;}
   public int alvo{get;set;}
   public string ciclo{get;set;}
   public int? mapa{get;set;}
  }
  public sealed class Politica {
   public string ambiente{get;set;}
   public Meta[] metas{get;set;}
  }
  private readonly HashSet<int> mapas=new HashSet<int>();
  private readonly Dictionary<string,int> progresso=new Dictionary<string,int>();
  private readonly HashSet<string> distintos=new HashSet<string>();
  private readonly Meta[] metas=new Meta[0];
  private static readonly string[] tipos={"nivel","evolucao","reset","abate","boss","pvp","guild","comercio","minuto-ativo","colecao","chaos"};
  public Missoes(XmlDocument quests,XmlDocument terrenos,string json):this(quests){
   foreach(XmlElement e in terrenos.SelectNodes("//Map[@MapNumber]"))mapas.Add(int.Parse(e.GetAttribute("MapNumber"),CultureInfo.InvariantCulture));
   var cfg=new JavaScriptSerializer().Deserialize<Politica>(json);
   if(cfg.ambiente!="homologacao"||cfg.metas==null||cfg.metas.Length==0||cfg.metas.Select(m=>m.id).Distinct().Count()!=cfg.metas.Length)
    throw new FormatException("Política de missões inválida.");
   foreach(var m in cfg.metas){
    if(m.id==null||!Regex.IsMatch(m.id,@"\A[a-z0-9-]{1,32}\z")||!tipos.Contains(m.evento)||m.alvo<1||
       (m.evento=="nivel"&&m.alvo>1700)||(m.evento=="evolucao"&&m.alvo>5)||
       (m.mapa.HasValue&&(m.evento!="abate"||!mapas.Contains(m.mapa.Value)))||
       !new[]{"diaria","semanal","mensal","unica"}.Contains(m.ciclo))throw new FormatException("Meta inválida.");
   }
   metas=cfg.metas;
  }
  // Apenas o simulador injeta fatos confirmados. Sem ponte para chat, cliente, banco ou servidor.
  // "nivel" e "evolucao" são marcos absolutos. Os demais eventos avançam uma unidade por recibo.
  public bool RegistrarFato(string conta,string recibo,DateTime local,string evento,int valor=1,int? mapa=null,string elemento=null){
   if(!Valido(conta,recibo,local)||!metas.Any(m=>m.evento==evento))return false;
   bool absoluto=evento=="nivel"||evento=="evolucao";
   if(valor<1||valor>(evento=="nivel"?1700:evento=="evolucao"?5:1))return false;
   if(evento=="abate"?!mapa.HasValue||!mapas.Contains(mapa.Value):mapa.HasValue)return false;
   if(evento=="colecao"?elemento==null||!Regex.IsMatch(elemento,@"\A[a-z0-9_-]{1,40}\z"):elemento!=null)return false;
   conta=conta.ToLowerInvariant();
   lock(gate){
    if(!Aceitar(conta,recibo,local))return false;
    foreach(var m in metas.Where(x=>x.evento==evento&&(!x.mapa.HasValue||x.mapa==mapa))){
     string origem=m.ciclo=="unica"?"conquista":"missao";
     string refId="meta-"+m.id+(m.ciclo=="unica"?"":"-"+m.ciclo+"-"+Periodo(local,m.ciclo));
     string chave=conta+"|"+origem+"|"+refId;
     if(fila.ContainsKey(chave))continue;
     if(evento=="colecao"&&!distintos.Add(chave+"|"+elemento))continue;
     if(evento=="minuto-ativo"&&!distintos.Add(chave+"|"+local.ToString("yyyyMMddHHmm",CultureInfo.InvariantCulture)))continue;
     int atual;
     progresso.TryGetValue(chave,out atual);
     int next=absoluto?Math.Max(valor,atual):checked(atual+1);
     progresso[chave]=next;
     if(next>=m.alvo)Registrar(conta,origem,refId);
    }
    return true;
   }
  }
 }
}
