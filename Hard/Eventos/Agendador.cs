
using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Globalization;
using System.Text.RegularExpressions;
using System.Security.Cryptography;
using System.Text;
namespace MuB9.Eventos {
    public class Grade {
        public string ambiente,fuso;
        public int[] avisos;
        public Evento[] eventos;
    }
    public class Regras { public Dictionary<string,decimal> calendario; }
    public class Evento {
        public string id,nome,tipo,canal,data,mensagem;
        public bool ativo;
        public int[] dias,mapas;
        public int mes,prioridade,duracaoMin,sorteios;
        public string[] horarios,valores;
        public void Validar(){
            if(String.IsNullOrEmpty(id)||!Regex.IsMatch(id,"^[a-z0-9-]{1,50}$")||String.IsNullOrWhiteSpace(canal)||
              String.IsNullOrWhiteSpace(nome)||String.IsNullOrWhiteSpace(mensagem)||
              duracaoMin<1||duracaoMin>1440||prioridade<0||prioridade>1000||horarios==null||
              dias==null||valores==null||mapas==null||horarios.Distinct().Count()!=horarios.Length||
              horarios.Any(h=>!Regex.IsMatch(h,"^(?:[01][0-9]|2[0-3]):[0-5][0-9]$")))
                 throw new InvalidDataException("Campos inválidos na agenda "+id);
            switch(tipo){
             case "manual":case "data":
                DateTime dt;
                if(!DateTime.TryParseExact(data,"yyyy-MM-dd",Arquivo.Inv,DateTimeStyles.None,out dt))throw new InvalidDataException("Data obrigatória em "+id);
                break;
             case "anual":
                if(mes<1||mes>12||dias.Any(d=>d>DateTime.DaysInMonth(2000,mes)))throw new InvalidDataException("Mês ou data inválida em "+id);
                goto case "mensal";
             case "mensal":
                if(dias.Length==0||dias.Any(d=>d<1||d>31))throw new InvalidDataException("Dia do mês inválido em "+id);
                break;
             case "semanal":
                if(dias.Length==0||dias.Any(d=>d<0||d>6))throw new InvalidDataException("Dia da semana inválido em "+id);
                break;
             case "horario":case "diario":break;
             case "aleatorio":
                if(sorteios<1||sorteios>24||mapas.Length==0||duracaoMin>1440/sorteios)throw new InvalidDataException("Sorteio inválido em "+id);
                return;
             default: throw new InvalidDataException("Recorrência inválida em "+id);
            }
            if(horarios.Length==0)throw new InvalidDataException("Horário ausente em "+id);
        }
        public bool Vale(DateTime d){
            switch(tipo){
             case "manual":case "data":return d.ToString("yyyy-MM-dd",Arquivo.Inv)==data;
             case "anual":return d.Month==mes&&dias.Contains(d.Day);
             case "mensal":return dias.Contains(d.Day);
             case "semanal":return dias.Contains((int)d.DayOfWeek);
             default:return true;
            }
        }
        public IEnumerable<Janela> Gerar(DateTime dia,byte[] seed){
            if(!ativo||!Vale(dia))yield break;
            if(tipo=="aleatorio"){
                int bloco=1440/sorteios;
                for(int n=0;n<sorteios;n++){
                    byte[] r;
                    using(var hash=new HMACSHA256(seed)){
                       r=hash.ComputeHash(Encoding.UTF8.GetBytes(id+"|"+dia.ToString("yyyy-MM-dd",Arquivo.Inv)+"|"+n));
                    }
                    var hora=dia.AddMinutes(n*bloco+(BitConverter.ToUInt32(r,0)%(bloco-duracaoMin+1)));
                    yield return new Janela(this,hora,mapas[BitConverter.ToUInt32(r,4)%mapas.Length]);
                }
            }else{
                foreach(string hm in horarios){
                    int minuto=Int32.Parse(hm.Substring(3));
                    int hora=Int32.Parse(hm.Substring(0,2));
                    for(int n=0;n<(tipo=="horario"?24:1);n++)yield return new Janela(this,dia.AddMinutes(((hora+n)%24)*60+minuto),null);
                }
            }
        }
    }
    public class Janela {
        public string id,nome,inicio,fim,canal,ocorrencia;
        public int? mapa;
        public int prioridade;
        [System.Web.Script.Serialization.ScriptIgnore] public DateTime de,ate;
        [System.Web.Script.Serialization.ScriptIgnore] public Evento origem;
        public Janela(){}
        public Janela(Evento e,DateTime t,int? m){
            origem=e;id=e.id;nome=e.nome;canal=e.canal;prioridade=e.prioridade;mapa=m;
            de=t;ate=t.AddMinutes(e.duracaoMin);
            inicio=Arquivo.Iso(de);fim=Arquivo.Iso(ate);ocorrencia=id+"|"+inicio;
        }
        public bool Contem(DateTime t){return t>=de&&t<ate;}
    }
    public class Registro {
        public string chave,acao,quando,mensagem;
    }
    public class Estado {
        public string ambiente="sandbox",atualizadoEm;
        public List<Janela> ativos=new List<Janela>();
        public List<Registro> historico=new List<Registro>();
        public Dictionary<string,decimal> efeitos=new Dictionary<string,decimal>();
        public decimal Xp(decimal taxa){return taxa*efeitos["xp"];}
        public decimal ChanceChaos(decimal basePct,decimal bonusVip,decimal teto){
            if(basePct<0||basePct>100||bonusVip<0||bonusVip>100||teto<0||teto>100)throw new ArgumentOutOfRangeException();
            return Math.Min(teto,basePct+bonusVip+efeitos["chaosPP"]);
        }
    }
    public static class Agendador {
        static Dictionary<string,string> campos=new Dictionary<string,string>{
            {"segundaXP","xp"},{"domingoXP","xp"},{"tercaJoias","joias"},{"quartaChaos","chaosPP"},
            {"frenzy","chaosPP"},{"domingoChaos","chaosPP"},{"quintaComuns","comuns"},{"domingoDrop","elegiveis"}
        };
        static void Log(Estado st,HashSet<string> seen,string item,string tipo,DateTime t,string msg){
            string k=item+"|"+tipo;
            if(seen.Add(k))st.historico.Add(new Registro{chave=k,acao=tipo,quando=Arquivo.Iso(t),mensagem=msg});
        }
        static List<Janela> Vencedores(IEnumerable<Janela> tudo,DateTime t){
            return tudo.Where(j=>j.Contem(t)).GroupBy(j=>j.canal).Select(g=>g.OrderByDescending(x=>x.prioridade).ThenBy(x=>x.ocorrencia,StringComparer.Ordinal).First()).OrderBy(j=>j.canal,StringComparer.Ordinal).ToList();
        }
        public static Estado Recalcular(Grade g,Regras r,DateTime instante,byte[] seed,Estado anterior){
            if(g.ambiente!="sandbox"||g.fuso!="America/Sao_Paulo"||g.eventos==null||g.avisos==null||g.avisos.Any(a=>a<1||a>60)||g.eventos.Select(e=>e.id).Distinct().Count()!=g.eventos.Length)throw new InvalidDataException("Configuração do agendador inválida.");
            var t=new DateTime(instante.Year,instante.Month,instante.Day,instante.Hour,instante.Minute,0);
            var st=new Estado{atualizadoEm=Arquivo.Iso(t)};
            if(anterior==null)anterior=new Estado();
            if(anterior.ambiente!="sandbox"||String.CompareOrdinal(anterior.atualizadoEm,st.atualizadoEm)>0)throw new InvalidDataException("Estado inválido ou relógio retrocedeu.");
            string min=Arquivo.Iso(t.AddDays(-8));
            st.historico=anterior.historico.Where(x=>String.CompareOrdinal(x.quando,min)>=0).ToList();
            var seen=new HashSet<string>(st.historico.Select(a=>a.chave));
            var js=new List<Janela>();
            foreach(var ev in g.eventos.Where(e=>e.ativo)){
                ev.Validar();
                foreach(string key in ev.valores)if(!campos.ContainsKey(key)||!r.calendario.ContainsKey(key)||r.calendario[key]<0||r.calendario[key]>100)throw new InvalidDataException("Taxa inválida "+key);
                for(int i=-1;i<=1;i++)js.AddRange(ev.Gerar(t.Date.AddDays(i),seed));
            }
            if(js.Select(j=>j.ocorrencia).Distinct().Count()!=js.Count)throw new InvalidDataException("Ocorrência repetida.");
            st.ativos=Vencedores(js,t);
            st.efeitos=new Dictionary<string,decimal>{{"xp",1},{"comuns",1},{"joias",1},{"elegiveis",1},{"chaosPP",0}};
            var usados=new HashSet<string>();
            foreach(var j in st.ativos){
                foreach(string key in j.origem.valores){
                    if(!usados.Add(campos[key]))throw new InvalidDataException("Efeito ambíguo "+key);
                    st.efeitos[campos[key]]=r.calendario[key];
                }
                // Uma janela pode voltar depois de perder a prioridade. Não repita o início nem o aviso.
                if(seen.Contains(j.ocorrencia+"|inicio")&&!anterior.ativos.Any(a=>a.ocorrencia==j.ocorrencia))
                    Log(st,seen,j.ocorrencia+"|"+st.atualizadoEm,"retomada",t,j.nome);
                else Log(st,seen,j.ocorrencia,"inicio",t,j.nome);
            }
            foreach(var j in anterior.ativos.Where(a=>!st.ativos.Any(b=>b.ocorrencia==a.ocorrencia))){
                if(String.CompareOrdinal(j.fim,st.atualizadoEm)<=0)Log(st,seen,j.ocorrencia,"fim",t,j.nome);
                else Log(st,seen,j.ocorrencia+"|"+st.atualizadoEm,"suspenso",t,j.nome);
            }
            foreach(var j in js.Where(x=>x.Contem(t)&&!st.ativos.Contains(x)))Log(st,seen,j.ocorrencia,"conflito",t,j.nome);
            foreach(int minAviso in g.avisos.Distinct()){
                DateTime alvo=t.AddMinutes(minAviso);
                foreach(var j in Vencedores(js,alvo).Where(x=>x.de==alvo)){
                    Log(st,seen,j.ocorrencia,"aviso-"+minAviso,t,j.origem.mensagem.Replace("{min}",minAviso.ToString()));
                }
            }
            return st;
        }
        public static Estado Tick(string pasta,string dirEstado,DateTime t){
            Directory.CreateDirectory(dirEstado);
            using(var guard=new FileStream(Path.Combine(dirEstado,"agendador.lock"),FileMode.OpenOrCreate,FileAccess.ReadWrite,FileShare.None)){
              var seedPath=Path.Combine(dirEstado,"sorteio.bin");
              var estadoPath=Path.Combine(dirEstado,"estado.json");
              byte[] seed;
              if(File.Exists(seedPath)){
                 seed=File.ReadAllBytes(seedPath);if(seed.Length!=32)throw new InvalidDataException("Semente inválida.");
              }else{
                 if(File.Exists(estadoPath))throw new InvalidDataException("Restaure o arquivo de sorteio.");
                 seed=new byte[32];using(var rng=RandomNumberGenerator.Create())rng.GetBytes(seed);
                 using(var fd=new FileStream(seedPath,FileMode.CreateNew,FileAccess.Write,FileShare.None))fd.Write(seed,0,seed.Length);
              }
              var g=Arquivo.Json.Deserialize<Grade>(File.ReadAllText(Path.Combine(pasta,"calendario.json")));
              var r=Arquivo.Json.Deserialize<Regras>(File.ReadAllText(Path.Combine(pasta,"..","regras.json")));
              var anterior=File.Exists(estadoPath)?Arquivo.Json.Deserialize<Estado>(File.ReadAllText(estadoPath)):null;
              var st=Recalcular(g,r,t,seed,anterior);
              Arquivo.Escrever(estadoPath,st);return st;
            }
        }
    }
}
