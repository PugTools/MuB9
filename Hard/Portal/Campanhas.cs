using System;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using System.Web.Script.Serialization;
using System.Xml;

internal static partial class Portal {
    // Contrato público fechado. Não publicar o arquivo de estado, o sorteio, as
    // contas do laboratório, os registros de participação ou os caminhos locais.
    sealed class EventoCampanha {
        public string id { get;set; }
        public string nome { get;set; }
        public string tipo { get;set; }
        public string canal { get;set; }
        public int[] dias { get;set; }
        public string[] horarios { get;set; }
        public int mes { get;set; }
        public int duracaoMin { get;set; }
        public int prioridade { get;set; }
        public bool ativo { get;set; }
        public int sorteios { get;set; }
        public string[] valores { get;set; }
        public int?[] participantes { get;set; }
        public int?[] nivel { get;set; }
        public int?[] resets { get;set; }
        public int custoZen { get;set; }
        public string recompensas { get;set; }
        public string requisitos { get;set; }
        public string criterio { get;set; }
        public string desconexao { get;set; }
        public string abuso { get;set; }
        public int[] mapas { get;set; }
    }
    sealed class GradeCampanha {
        public string ambiente { get;set; }
        public string fuso { get;set; }
        public int[] avisos { get;set; }
        public EventoCampanha[] eventos { get;set; }
    }
    sealed class MetaCampanha {
        public string id { get;set; }
        public string evento { get;set; }
        public int alvo { get;set; }
        public string ciclo { get;set; }
        public int? mapa { get;set; }
    }
    sealed class MetasCampanha {
        public string ambiente { get;set; }
        public MetaCampanha[] metas { get;set; }
    }
    static string LerCampanha(string path) {
        var f=new FileInfo(path);
        if(!f.Exists || f.Length>1048576 || (f.Attributes&FileAttributes.ReparsePoint)!=0)
            throw new InvalidDataException();
        return File.ReadAllText(path,new UTF8Encoding(false,true));
    }
    static XmlElement RaizCampanha(string path) {
        var doc=new XmlDocument {XmlResolver=null};
        var settings=new XmlReaderSettings {XmlResolver=null,DtdProcessing=DtdProcessing.Prohibit,MaxCharactersInDocument=1048576};
        using(var reader=XmlReader.Create(new StringReader(LerCampanha(path)),settings)) doc.Load(reader);
        return doc.DocumentElement;
    }
    static int InteiroCampanha(XmlElement el,string campo) {
        return Int32.Parse(el.GetAttribute(campo),CultureInfo.InvariantCulture);
    }
    static string DataCampanha(XmlElement el,string campo) {
        return DateTime.ParseExact(el.GetAttribute(campo),"yyyy-MM-dd HH:mm",CultureInfo.InvariantCulture)
            .ToString("yyyy-MM-dd HH:mm",CultureInfo.InvariantCulture);
    }
    static object PasseCampanha(string path,bool modelo) {
        var root=RaizCampanha(path);
        if(root.Name!="BattlePass") throw new InvalidDataException();
        var janelas=root.SelectNodes("Schedule/Info").Cast<XmlElement>().Select(x=>new {
            inicio=DataCampanha(x,"StartDate"), fim=DataCampanha(x,"EndDate")
        }).OrderBy(x=>x.inicio,StringComparer.Ordinal).ToArray();
        var faixas=root.SelectNodes("Level/Info").Cast<XmlElement>().Select(x=>new {
            nivel=InteiroCampanha(x,"Level"),xp=InteiroCampanha(x,"MaxExperience")
        }).OrderBy(x=>x.nivel).ToArray();
        var tarefas=root.SelectNodes("DailyMission/Info|SpecialMission/Info").Cast<XmlElement>().Select(x=>new {
            tipo=x.ParentNode.Name=="SpecialMission"?"Especial":"Diária",
            id=InteiroCampanha(x,"Index"),alvo=InteiroCampanha(x,"MissionRequiere"),
            repeticoes=InteiroCampanha(x,"MissionRepeat"),
            xp=InteiroCampanha(x,x.HasAttribute("MissionExp")?"MissionExp":"MissionExperience")
        }).ToArray();
        var itens=root.SelectNodes("Reward/Info").Cast<XmlElement>()
            .ToDictionary(x=>InteiroCampanha(x,"ID"),x=>x.GetAttribute("Name"));
        var trilhas=root.SelectNodes("RewardList/PassInfo").Cast<XmlElement>().Select(t=>new {
            id=InteiroCampanha(t,"ID"),
            etapas=t.SelectNodes("Info").Cast<XmlElement>().Select(x=>new {
                nivel=InteiroCampanha(x,"Level"),
                referencias=Enumerable.Range(0,6).Select(i=>InteiroCampanha(x,"Reward"+i))
                    .Where(i=>i>=0).Select(i=>itens[i]).ToArray()
            }).ToArray()
        }).ToArray();
        return new {
            modelo=modelo, habilitado=root.GetAttribute("Enabled")=="1",
            janelas=janelas,niveis=faixas,missoes=tarefas,trilhas=trilhas
        };
    }
    static object ObjetivosCampanha() {
        var quest=RaizCampanha(Path.Combine(Server,@"Data\MuQuest\MUQuest.xml"));
        // Mesmas referências e ciclos de Hard/Eventos/Missoes.cs.
        var pares=new[]{new {id=45,ciclo="diaria",nome="Blood Castle"},
            new {id=68,ciclo="semanal",nome="Devil Square"},new {id=22,ciclo="mensal",nome="Chaos Castle"}};
        return pares.Select(c=>{
            var q=quest.SelectNodes("QuestInfo").Cast<XmlElement>()
                .Single(x=>InteiroCampanha(x,"Index")==c.id && x.GetAttribute("Name").Contains(c.nome));
            var regra=(XmlElement)q.SelectSingleNode("MissionInfo");
            if(regra==null) throw new InvalidDataException();
            return new {id=c.id,ciclo=c.ciclo,nome=c.nome,min=InteiroCampanha(regra,"LevelMin"),
                max=InteiroCampanha(regra,"LevelMax")};
        }).ToArray();
    }
    // Cada fonte é opcional para o restante da página.
    static object DadosCampanha(Func<object> ler) {
        try { return ler(); }
        catch(IOException) {} catch(UnauthorizedAccessException) {} catch(InvalidDataException) {}
        catch(XmlException) {} catch(InvalidOperationException) {} catch(FormatException) {}
        catch(ArgumentException) {} catch(OverflowException) {} catch(System.Collections.Generic.KeyNotFoundException) {}
        return null;
    }
    static object Campanhas() {
        var pasta=Path.Combine(Hard,"Eventos");
        var json=new JavaScriptSerializer {MaxJsonLength=1048576,RecursionLimit=20};
        const string passe=@"Data\Event\BattlePass\BattlePass.xml";
        var hora=TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow,TimeZoneInfo.FindSystemTimeZoneById("E. South America Standard Time"));
        var grade=DadosCampanha(()=>{
            var g=json.Deserialize<GradeCampanha>(LerCampanha(Path.Combine(pasta,"calendario.json")));
            if(g==null || g.ambiente!="sandbox" || g.fuso!="America/Sao_Paulo" || g.eventos==null) return null;
            foreach(var e in g.eventos) {
                if(e==null) throw new InvalidDataException();
                if(e.tipo=="aleatorio"){e.horarios=new string[0];e.mapas=new int[0];}
            }
            return new {eventos=g.eventos,avisos=g.avisos};
        });
        var objetivos=DadosCampanha(()=>{
            var m=json.Deserialize<MetasCampanha>(LerCampanha(Path.Combine(pasta,"metas.json")));
            return m!=null && m.ambiente=="homologacao"?m.metas:null;
        });
        return new {
            horario=hora.ToString("yyyy-MM-dd HH:mm",CultureInfo.InvariantCulture),
            proposta=grade, metas=objetivos, desafios=DadosCampanha(ObjetivosCampanha),
            instalado=DadosCampanha(()=>PasseCampanha(Path.Combine(Server,passe),false)),
            candidato=DadosCampanha(()=>PasseCampanha(Path.Combine(pasta,"Modelo",passe),true))
        };
    }
}
