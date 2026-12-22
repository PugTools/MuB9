using System;
using System.IO;
using System.Text;
using System.Xml;
using System.Linq;
using System.Threading;
using System.Collections.Generic;
using System.Text.RegularExpressions;
using System.Security.Cryptography;
using System.Web.Script.Serialization;

namespace MuB9.Eventos {
 // Apenas homologação. Não há conexões de rede nem dependências de persistência do GameServer.
 public sealed class DiarioMissoes {
  public sealed class Registro {
   public string Tipo,Conta,Recibo,Evento,Elemento,Origem,Referencia;
   public long Instante;
   public int Quest,Valor;
   public int? Mapa;
  }
  public sealed class Estado {
   public string Versao,Fontes;
   public List<Registro> Registros=new List<Registro>();
  }
  private const string Versao="objetivos-homologacao-v1";
  private const int MaxBytes=4194304;
  private readonly string arquivo,fontes,politica;
  private readonly XmlDocument quests,terrenos;
  private readonly byte[] contexto;
  private readonly JavaScriptSerializer json=new JavaScriptSerializer{MaxJsonLength=MaxBytes};
  private static XmlDocument LerXml(byte[] bytes){
   var doc=new XmlDocument{XmlResolver=null};
   using(var f=new MemoryStream(bytes))
   using(var reader=XmlReader.Create(f,new XmlReaderSettings{XmlResolver=null,DtdProcessing=DtdProcessing.Prohibit})){
    doc.Load(reader);
   }
   return doc;
  }
  private static void SemAtalho(string p){
   if((File.GetAttributes(p)&FileAttributes.ReparsePoint)!=0)throw new IOException("Diretório redirecionado.");
  }
  public DiarioMissoes(string eventos,Guid sessao,bool criar=false){
   eventos=Path.GetFullPath(eventos).TrimEnd(Path.DirectorySeparatorChar);
   if(!eventos.EndsWith(@"\Hard\Eventos",StringComparison.OrdinalIgnoreCase)||sessao==Guid.Empty)
    throw new ArgumentException("Destino fora da homologação.");
   var dados=Path.Combine(eventos,@"..\..\Server season 20.2-3\Data");
   byte[] q=File.ReadAllBytes(Path.Combine(dados,@"MuQuest\MUQuest.xml")),
          a=File.ReadAllBytes(Path.Combine(dados,@"Move\MapAttribute.xml")),
          p=File.ReadAllBytes(Path.Combine(eventos,"metas.json"));
   quests=LerXml(q);terrenos=LerXml(a);
   politica=Encoding.UTF8.GetString(p).TrimStart('\uFEFF');
   using(var sha=SHA256.Create()){
    fontes=String.Join("/",new[]{q,a,p}.Select(b=>BitConverter.ToString(sha.ComputeHash(b))));
   }
   var lab=Path.Combine(eventos,"Laboratorio");
   var dir=Path.Combine(lab,"Objetivos-reinicio-"+sessao.ToString("N"));
   contexto=Encoding.UTF8.GetBytes(Versao+"|"+sessao.ToString("N"));
   arquivo=Path.Combine(dir,"diario.bin");
   SemAtalho(eventos);
   if(criar)Directory.CreateDirectory(lab);
   SemAtalho(lab);
   if(criar)Directory.CreateDirectory(dir);
   SemAtalho(dir);
   using(Trava()){
    if(criar){
     if(File.Exists(arquivo)||Directory.EnumerateFiles(dir,"*.anterior").Any())throw new IOException("Sessão existente.");
     Novo();
     Salvar(new Estado{Versao=Versao,Fontes=fontes},true);
    }else{
     if(!File.Exists(arquivo))throw new InvalidDataException("Diário ausente. Restaure a sessão.");
     Ler();
    }
   }
  }
  private Missoes Novo(){return new Missoes(quests,terrenos,politica);}
  private FileStream Trava(){
   for(int i=0;;i++){
    try{return new FileStream(arquivo+".lock",FileMode.OpenOrCreate,FileAccess.ReadWrite,FileShare.None);}
    catch(IOException){if(i>=200)throw;Thread.Sleep(15);}
   }
  }
  private Estado Decodificar(byte[] dados){
   if(dados.Length>MaxBytes)throw new InvalidDataException("Diário maior que o limite do laboratório.");
   var texto=ProtectedData.Unprotect(dados,contexto,DataProtectionScope.CurrentUser);
   try{
    var s=json.Deserialize<Estado>(Encoding.UTF8.GetString(texto));
    if(s==null||s.Versao!=Versao||s.Fontes!=fontes||s.Registros==null)
     throw new InvalidDataException("Fontes ou esquema divergentes. A sessão exige revisão.");
    return s;
   }finally{Array.Clear(texto,0,texto.Length);}
  }
  private Estado Ler(){
   SemAtalho(arquivo);
   if(new FileInfo(arquivo).Length>MaxBytes)throw new InvalidDataException("Arquivo muito grande.");
   return Decodificar(File.ReadAllBytes(arquivo));
  }
  private void Salvar(Estado estado,bool primeiro){
   var texto=Encoding.UTF8.GetBytes(json.Serialize(estado));
   byte[] protegido;
   try{protegido=ProtectedData.Protect(texto,contexto,DataProtectionScope.CurrentUser);}
   finally{Array.Clear(texto,0,texto.Length);}
   if(protegido.Length>MaxBytes)throw new InvalidDataException("Limite do diário atingido.");
   string tmp=arquivo+"."+Guid.NewGuid().ToString("N")+".novo";
   using(var f=new FileStream(tmp,FileMode.CreateNew,FileAccess.Write,FileShare.None)){
    f.Write(protegido,0,protegido.Length);f.Flush(true);
   }
   if(!protegido.SequenceEqual(File.ReadAllBytes(tmp)))throw new IOException("Falha de conferência do diário.");
   if(primeiro)File.Move(tmp,arquivo);
   else File.Replace(tmp,arquivo,tmp+".anterior");
  }
  private static bool Aplicar(Missoes m,HashSet<string> usados,Registro r){
   var local=new DateTime(r.Instante,DateTimeKind.Unspecified);
   switch(r.Tipo){
    case "concluir":return m.Concluir(r.Conta,r.Recibo,r.Quest,r.Valor,local);
    case "fato":return m.RegistrarFato(r.Conta,r.Recibo,local,r.Evento,r.Valor,r.Mapa,r.Elemento);
    case "confirmar":
     if(r.Recibo==null||!Regex.IsMatch(r.Recibo,@"\A[a-z0-9_-]{1,80}\z")||!usados.Add(r.Recibo))return false;
     var item=m.Pendentes().SingleOrDefault(x=>x.Conta==r.Conta&&x.Origem==r.Origem&&x.Referencia==r.Referencia);
     return item!=null&&m.Confirmar(item);
    default:throw new InvalidDataException("Operação desconhecida.");
   }
  }
  private Missoes Reproduzir(Estado s,HashSet<string> usados){
   var m=Novo();
   foreach(var r in s.Registros)if(r==null||!Aplicar(m,usados,r))throw new InvalidDataException("Histórico inconsistente.");
   return m;
  }
  private bool Registrar(Registro r){
   using(Trava()){
    var s=Ler();
    var usados=new HashSet<string>();
    var m=Reproduzir(s,usados);
    if(!Aplicar(m,usados,r))return false;
    s.Registros.Add(r);Salvar(s,false);
    return true;
   }
  }
  public bool Fato(string conta,string recibo,DateTime local,string evento,int valor=1,int? mapa=null,string elemento=null){
   return local.Kind==DateTimeKind.Unspecified&&Registrar(new Registro{Tipo="fato",Conta=conta,Recibo=recibo,
      Instante=local.Ticks,Evento=evento,Valor=valor,Mapa=mapa,Elemento=elemento});
  }
  public bool Concluir(string conta,string recibo,DateTime local,int quest,int nivel){
   return local.Kind==DateTimeKind.Unspecified&&Registrar(new Registro{Tipo="concluir",Conta=conta,Recibo=recibo,
      Instante=local.Ticks,Quest=quest,Valor=nivel});
  }
  public Missoes.Entrega[] Pendentes(){
   using(Trava()){return Reproduzir(Ler(),new HashSet<string>()).Pendentes();}
  }
  // O chamador confirma após receber o comprovante persistente do destinatário.
  public bool Confirmar(Missoes.Entrega item,string comprovante){
   return item!=null&&Registrar(new Registro{Tipo="confirmar",Conta=item.Conta,Origem=item.Origem,
       Referencia=item.Referencia,Recibo=comprovante});
  }
  internal int Total(){using(Trava()){return Ler().Registros.Count;}}
  internal void ValidarCopia(byte[] copia){Reproduzir(Decodificar(copia),new HashSet<string>());}
 }
}
