#if HOMOLOGACAO
using System;
using System.Collections.Generic;
using System.Text.RegularExpressions;
using Row=System.Collections.Generic.Dictionary<string,object>;
internal static class TestePortal {
    private static readonly Dictionary<string,string> Simulados=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
    private static bool Valid(string x,string p){return Regex.IsMatch(x,@"\A"+p+@"\z");}
    public static string Registrar(string[] input){
        if(input.Length!=4||!Valid(input[0],"[a-zA-Z0-9]{4,10}")||!Valid(input[1],"[a-zA-Z0-9]{6,10}")||
           input[1]!=input[2]||!Valid(input[3],"[0-9]{7}"))return "invalido";
        lock(Simulados){
            if(Simulados.ContainsKey(input[0]))return "duplicado";
            Simulados.Add(input[0],input[1]);return "ok";
        }
    }
    public static List<Row> Rows(string sql,string user,string pwd){
        var rows=new List<Row>();
        lock(Simulados){
            string key;
            if(!Simulados.TryGetValue(user,out key))return rows;
            if(pwd!=null){
                if(pwd==key)rows.Add(new Row{{"usuario",user.ToLowerInvariant()}});
            }else if(sql.Contains("AccountExpireDate"))rows.Add(new Row{{"plano",0},{"sessao",0},{"codigo",0},{"validade","1900-01-01 00:00:00"},{"horarioServidor","2026-12-18 00:00:00"}});
            else if(!sql.Contains("c.CharacterIndex"))throw new InvalidOperationException();
        }
        return rows;
    }
}
internal static partial class Portal {
    static void ConferirModulos() {
        var marco=new DateTime(2026,12,22,11,0,0);
        if(InicioPlacar(marco,"semana")!=new DateTime(2026,12,21)||InicioPlacar(marco,"mes")!=new DateTime(2026,12,1)
            ||InicioPlacar(marco,"dia")!=marco.Date||InicioPlacar(marco.AddDays(5),"semana")!=marco.Date.AddDays(-1))
            throw new InvalidOperationException("Periodos dos desafios");
        var placares=new List<KeyValuePair<DateTime,string>>();
        foreach(int h in new[]{-25,-2,0,1})placares.Add(new KeyValuePair<DateTime,string>(marco.AddHours(h),"6123-9876"));
        if(SomarVitorias(placares,marco.Date,marco)!="<m><v a=\"6123\" c=\"9876\" n=\"2\"/></m>")
            throw new InvalidOperationException("Total do dia");
        var donos=new HashSet<string>{"6123-9876"};
        const string rodada="2026122201", ganho="R1|2026122201|6123|9876|1|fim\n";
        if(ResultadoDesafio(ganho,rodada,donos)!="vitoria"||ResultadoDesafio(ganho,rodada,new HashSet<string>())!=null)
            throw new InvalidOperationException("Medalha privada");
        foreach(string invalida in new[]{ganho.Trim(),ganho+ganho,ganho.Replace(rodada,"2026122203")}) {
            try {ResultadoDesafio(invalida,rodada,donos);throw new InvalidOperationException("Registro inconsistente");}
            catch(System.IO.InvalidDataException){}
        }
        if(MapaPronto("MonsterCount : 0/20000")||MapaPronto("Erro")||
           !MapaPronto("MonsterCount : 18403/20000")||!MapaPronto("MonsterCount : 539/7000"))
            throw new InvalidOperationException("Estado dos mundos");
        var agora=new DateTime(1970,1,1,0,0,0,DateTimeKind.Utc).AddSeconds(1800000000);
        string chave="6123-9876",texto="J1|6123-9876|1800000000|7|1|2|3|4|5|0|fim";
        if(ContagemJoias(texto,chave,agora)==null||
           ContagemJoias(texto,chave,agora.AddSeconds(599))==null||
           ContagemJoias(texto,chave,agora.AddMinutes(10))!=null||
           ContagemJoias(texto,chave,agora.AddSeconds(-1))!=null||
           ContagemJoias(texto,"123-9876",agora)!=null||
           ContagemJoias(texto.Replace("|7|","|-1|"),chave,agora)!=null||
           ContagemJoias(texto.Replace("|7|","|2147483648|"),chave,agora)!=null||
           ContagemJoias(texto.Replace("|fim",""),chave,agora)!=null)
            throw new InvalidOperationException("Contagem da mochila");
        DateTime d=DataCastelo("2026-12-21"),f=d.AddDays(7);
        const string grade="0\n//Cycle\n7\nend\n1\n1 0 0 0\n2 1 23 59\n3 2 0 0\n4 3 0 0\n5 4 12 0\n6 4 19 0\n7 6 20 0\n8 6 22 0\n9 7 0 0\nend";
        string janela=new System.Web.Script.Serialization.JavaScriptSerializer().Serialize(JanelaCastelo(grade,d,f,d,false));
        if(!janela.Contains("2026-12-27T20:00:00-03:00")||!janela.Contains("2026-12-27T22:00:00-03:00")||
           JanelaCastelo(grade,d,f,d,true)!=null||JanelaCastelo(grade,d,f,f,false)!=null||
           JanelaCastelo(grade,d,f,d.AddDays(-1),false)!=null||
           JanelaCastelo(grade.Replace("22","20"),d,f,d,false)!=null||
           JanelaCastelo(grade.Replace("22","24"),d,f,d,false)!=null)
            throw new InvalidOperationException("Calendario do castelo");
    }
}
#endif
