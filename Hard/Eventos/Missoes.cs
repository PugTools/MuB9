using System;
using System.Text.RegularExpressions;
using System.Collections.Generic;
using System.Linq;
using System.Xml;
using System.Globalization;

namespace MuB9.Eventos {
 // Laboratório sem conexão ao servidor. As confirmações representam fatos já verificados pelo jogo.
 public sealed partial class Missoes {
  public sealed class Entrega {
   public readonly string Conta,Origem,Referencia;
   internal Entrega(string conta,string origem,string referencia){Conta=conta;Origem=origem;Referencia=referencia;}
  }
  private sealed class Desafio {
   internal string ciclo;
   internal int min,max;
  }
  private readonly Dictionary<int,Desafio> objetivos=new Dictionary<int,Desafio>();
  private readonly HashSet<string> recebidos=new HashSet<string>();
  private readonly Dictionary<string,Entrega> fila=new Dictionary<string,Entrega>();
  private readonly HashSet<string> confirmados=new HashSet<string>();
  private readonly object gate=new object();
  private readonly Dictionary<string,DateTime> ultimo=new Dictionary<string,DateTime>();
  // A conta segue o identificador canônico da transação. Recibos são opacos e sensíveis a maiúsculas.
  private static bool Valido(string conta,string recibo,DateTime local){
   return conta!=null&&recibo!=null&&Regex.IsMatch(conta,@"\A[A-Za-z0-9][A-Za-z0-9_]{0,9}\z")&&
     Regex.IsMatch(recibo,@"\A[A-Za-z0-9_-]{1,80}\z")&&local.Kind==DateTimeKind.Unspecified&&local.Year>=2000;
  }
  private bool Aceitar(string conta,string recibo,DateTime local){
   DateTime anterior;
   if(ultimo.TryGetValue(conta,out anterior)&&local<anterior)return false;
   if(!recebidos.Add(conta+"|"+recibo))return false;
   ultimo[conta]=local;
   return true;
  }
  public Missoes(XmlDocument fonte){
   foreach(var par in new[]{new {id=45,ciclo="diaria",nome="Blood Castle"},new {id=68,ciclo="semanal",nome="Devil Square"},new {id=22,ciclo="mensal",nome="Chaos Castle"}}){
    var nodes=fonte.SelectNodes("/MuQuest/QuestInfo[@Index='"+par.id+"']");
    if(nodes.Count!=1||!((XmlElement)nodes[0]).GetAttribute("Name").Contains(par.nome))throw new FormatException("Objetivo nativo ausente.");
    var regra=(XmlElement)nodes[0].SelectSingleNode("MissionInfo");
    int min=int.Parse(regra.GetAttribute("LevelMin"),CultureInfo.InvariantCulture);
    int max=int.Parse(regra.GetAttribute("LevelMax"),CultureInfo.InvariantCulture);
    if(min<1||max<min||max>1700)throw new FormatException("Nível inválido.");
    objetivos.Add(par.id,new Desafio{ciclo=par.ciclo,min=min,max=max});
   }
  }
  private static string Periodo(DateTime t,string ciclo){
   if(ciclo=="semanal")t=t.AddDays(-(((int)t.DayOfWeek+6)%7));
   return t.ToString(ciclo=="mensal"?"yyyyMM":"yyyyMMdd",CultureInfo.InvariantCulture);
  }
  private void Registrar(string conta,string origem,string referencia){
   string chave=conta+"|"+origem+"|"+referencia;
   if(!fila.ContainsKey(chave))fila.Add(chave,new Entrega(conta,origem,referencia));
  }
  // Um recibo por conta e fato. Repetir o mesmo recibo em outro mês não cria outra entrega.
  public bool Concluir(string conta,string recibo,int quest,int nivel,DateTime local){
   if(!Valido(conta,recibo,local))return false;
   conta=conta.ToLowerInvariant();
   Desafio regra;
   if(!objetivos.TryGetValue(quest,out regra)||nivel<regra.min||nivel>regra.max)return false;
   lock(gate){
    if(!Aceitar(conta,recibo,local))return false;
    Registrar(conta,"missao",regra.ciclo+"-"+quest+"-"+Periodo(local,regra.ciclo));
    Registrar(conta,"conquista","primeira-"+quest);
    if(objetivos.Keys.All(k=>fila.ContainsKey(conta+"|conquista|primeira-"+k)))Registrar(conta,"conquista","tres-castelos");
    return true;
   }
  }
  public Entrega[] Pendentes(){
   lock(gate)return fila.Where(x=>!confirmados.Contains(x.Key)).Select(x=>x.Value).ToArray();
  }
  // Confirmar apenas depois que o módulo de recompensas aceitar a mesma referência de forma durável.
  public bool Confirmar(Entrega entrega){
   if(entrega==null)return false;
   var chave=entrega.Conta+"|"+entrega.Origem+"|"+entrega.Referencia;
   lock(gate){Entrega local;return fila.TryGetValue(chave,out local)&&Object.ReferenceEquals(local,entrega)&&confirmados.Add(chave);}
  }
 }
}
