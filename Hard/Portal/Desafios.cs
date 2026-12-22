using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

internal static partial class Portal {
    sealed class ConfigDesafio {
        public int versao {get;set;}
        public bool ativo {get;set;}
        public string fuso {get;set;}
        public int minuto {get;set;}
        public int duracaoMin {get;set;}
        public string[] ordem {get;set;}
    }

    static object GradeDesafios(){
        try{
            var cfg=Path.Combine(Hard,"Eventos","desafios.json");
            var regra=new JavaScriptSerializer().Deserialize<ConfigDesafio>(LerCampanha(cfg));
            if(regra==null||!regra.ativo||regra.versao!=1||regra.fuso!="America/Sao_Paulo"||
               regra.minuto<0||regra.minuto>=60||regra.duracaoMin<=0||regra.duracaoMin>60-regra.minuto||
               regra.ordem==null||!regra.ordem.SequenceEqual(new[]{"quiz","calculo","palavra"}))return null;
            string digest;
            using(var h=SHA256.Create())digest=BitConverter.ToString(h.ComputeHash(File.ReadAllBytes(cfg))).Replace("-","");
            var lua=Path.Combine(Server,@"Data\Scripts\LuaScript\B9Consultas.lua");
            if(!File.ReadLines(lua).Any(line=>line=="-- B9DESAFIOS "+digest))return null;
            return new {minuto=regra.minuto,duracaoMin=regra.duracaoMin};
        }catch{return null;}
    }

    // Só há uma linha por conta. O primeiro acerto encerra o arquivo da hora.
    // Recusar o arquivo inteiro quando houver truncamento ou mais de um vencedor.
    static string ResultadoDesafio(string linhas,string rodada,HashSet<string> meus){
        string vencedor;
        return ResultadoDesafio(linhas,rodada,meus,out vencedor);
    }
    static string ResultadoDesafio(string linhas,string rodada,HashSet<string> meus,out string vencedor){
        vencedor=null;
        if(linhas.Length==0)return null;
        if(linhas.Length>65536||!linhas.EndsWith("\n",StringComparison.Ordinal))throw new InvalidDataException();
        bool fechada=false;
        var contas=new HashSet<string>();
        string resultado=null;
        foreach(var l in linhas.Substring(0,linhas.Length-1).Split('\n')){
            var campos=l.Split('|');
            if(fechada||campos.Length!=6||campos[0]!="R1"||campos[1]!=rodada||campos[5]!="fim"||
                !Regex.IsMatch(campos[2],@"\A[1-9][0-9]{0,15}\z")||
                !Regex.IsMatch(campos[3],@"\A[1-9][0-9]{0,15}\z")||
                !contas.Add(campos[2])||(campos[4]!="1"&&campos[4]!="0"))throw new InvalidDataException();
            fechada=campos[4]=="1";
            if(fechada)vencedor=campos[2]+"-"+campos[3];
            if(meus.Contains(campos[2]+"-"+campos[3]))resultado=fechada?"vitoria":"tentativa";
        }
        return resultado;
    }
    static readonly object TravaPlacar=new object();
    static readonly HashSet<string> SemConta=new HashSet<string>();
    static List<KeyValuePair<DateTime,string>> ganhadores;
    static DateTime atualizacao;
    static DateTime InicioPlacar(DateTime agora,string periodo){
        var hoje=agora.Date;
        if(periodo=="dia")return hoje;
        if(periodo=="semana")return hoje.AddDays(-(((int)hoje.DayOfWeek+6)%7));
        if(periodo=="mes")return hoje.AddDays(1-hoje.Day);
        if(periodo=="geral")return DateTime.MinValue;
        throw new ArgumentException();
    }
    static List<KeyValuePair<DateTime,string>> LerVitorias(DateTime agora){
        if(TestMode)return new List<KeyValuePair<DateTime,string>>();
        lock(TravaPlacar){
            if(ganhadores!=null && atualizacao<=agora && agora<atualizacao.AddSeconds(20))return ganhadores;
            var pasta=new DirectoryInfo(Path.Combine(DataDir,"Desafios"));
            if(!pasta.Exists||(pasta.Attributes&FileAttributes.ReparsePoint)!=0)throw new InvalidDataException();
            var lista=new List<KeyValuePair<DateTime,string>>();
            foreach(var arq in pasta.EnumerateFiles("??????????.txt")){
                string id=Path.GetFileNameWithoutExtension(arq.Name);
                DateTime hora;
                if(!DateTime.TryParseExact(id,"yyyyMMddHH",CultureInfo.InvariantCulture,DateTimeStyles.None,out hora)||hora>agora)continue;
                if((arq.Attributes&FileAttributes.ReparsePoint)!=0||arq.Length>65536||arq.Length==0)continue;
                try{
                    string vencedor;
                    ResultadoDesafio(File.ReadAllText(arq.FullName,Encoding.ASCII),id,SemConta,out vencedor);
                    if(vencedor!=null)lista.Add(new KeyValuePair<DateTime,string>(hora,vencedor));
                }catch(InvalidDataException){continue;}
                 catch(FileNotFoundException){continue;}
            }
            atualizacao=agora;
            ganhadores=lista;
            return lista;
        }
    }
    // Apenas pares de índices numéricos já validados. O resultado público contém só personagem, classe e medalhas.
    static string SomarVitorias(IEnumerable<KeyValuePair<DateTime,string>> lista,DateTime inicio,DateTime agora){
        var xml=new StringBuilder("<m>");
        foreach(var g in lista.Where(v=>v.Key>=inicio&&v.Key<=agora).GroupBy(v=>v.Value)){
            if(!Regex.IsMatch(g.Key,@"\A[1-9][0-9]{0,15}-[1-9][0-9]{0,15}\z"))throw new InvalidDataException();
            var par=g.Key.Split('-');
            xml.AppendFormat(CultureInfo.InvariantCulture,"<v a=\"{0}\" c=\"{1}\" n=\"{2}\"/>",par[0],par[1],g.Count());
        }
        return xml.Append("</m>").ToString();
    }
    static object PlacarDesafios(string periodo,string filtro){
        var agora=TimeZoneInfo.ConvertTimeBySystemTimeZoneId(DateTime.UtcNow,"E. South America Standard Time");
        string xml=SomarVitorias(LerVitorias(agora),InicioPlacar(agora,periodo),agora);
        const string sql=@";WITH v AS (
            SELECT x.p.value('@a','bigint') conta,x.p.value('@c','bigint') personagem,x.p.value('@n','int') total
            FROM @placar.nodes('/m/v') x(p)
        ), finalistas AS (
            SELECT DISTINCT c.Name nome,c.Class classe,c.CharacterIndex personagem,c.AccountID dono "+Eligible;
        return Rows(sql+filtro+@"
            AND 1=(SELECT COUNT_BIG(*) FROM dbo.[Character] b WHERE b.CharacterIndex=c.CharacterIndex)
        )
        SELECT TOP 100 f.nome,f.classe,v.total valor
        FROM v JOIN finalistas f ON f.personagem=v.personagem
        JOIN dbo.AccountCharacter ac ON ac.Id=f.dono AND ac.AccountIndex=v.conta
        WHERE 1=(SELECT COUNT_BIG(*) FROM dbo.AccountCharacter b WHERE b.Id=ac.Id)
          AND 1=(SELECT COUNT_BIG(*) FROM dbo.AccountCharacter b WHERE b.AccountIndex=ac.AccountIndex)
        ORDER BY v.total DESC,f.nome",placar:xml);
    }
    static object Medalhas(Sessao s){
        if(s==null||String.IsNullOrWhiteSpace(s.User))throw new InvalidOperationException();
        if(TestMode)return new {teste=true,historico=new object[0],parcial=false};
        var lista=Rows(DonosProgresso+JoiasContaSql,s.User);
        var chaves=new HashSet<string>(lista.Select(c=>(string)c["conta"]+"-"+(string)c["personagem"]));
        var resultado=new List<object>();
        var pasta=new DirectoryInfo(Path.Combine(DataDir,"Desafios"));
        if(!pasta.Exists||(pasta.Attributes&FileAttributes.ReparsePoint)!=0)throw new InvalidDataException();
        var agora=TimeZoneInfo.ConvertTimeBySystemTimeZoneId(DateTime.UtcNow,"E. South America Standard Time");
        bool parcial=false;
        for(int i=0;i<168&&chaves.Count!=0;i++){
            var hora=agora.AddHours(-i);
            string id=hora.ToString("yyyyMMddHH",CultureInfo.InvariantCulture);
            var arquivo=new FileInfo(Path.Combine(pasta.FullName,id+".txt"));
            if(!arquivo.Exists||arquivo.Length==0)continue;
            if(arquivo.Length>65536||(arquivo.Attributes&FileAttributes.ReparsePoint)!=0){parcial=true;continue;}
            try {
                string situacao=ResultadoDesafio(File.ReadAllText(arquivo.FullName,Encoding.ASCII),id,chaves);
                if(situacao!=null)resultado.Add(new {dia=hora.ToString("dd/MM/yyyy",CultureInfo.InvariantCulture),hora=hora.Hour,resultado=situacao});
            }catch(InvalidDataException){parcial=true;}
             catch(IOException){parcial=true;}
             catch(UnauthorizedAccessException){parcial=true;}
        }
        return new {historico=resultado,parcial=parcial};
    }
}
