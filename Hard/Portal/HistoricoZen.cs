using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Web.Script.Serialization;

// Nenhuma coluna de identificação do jogador é copiada do diário para o painel.
public static class HistoricoZen {
    static readonly CultureInfo I=CultureInfo.InvariantCulture;
    static bool Valor(Dictionary<string,object> input,string key,out long value) {
        value=0;
        object v;
        return input.TryGetValue(key,out v) && v!=null &&
            long.TryParse(Convert.ToString(v,I),NumberStyles.None,I,out value) && value>=0;
    }
    public static List<Dictionary<string,string>> Resumir(IEnumerable<string> lines,DateTimeOffset now) {
        var zone=TimeZoneInfo.FindSystemTimeZoneById("E. South America Standard Time");
        var minDay=TimeZoneInfo.ConvertTime(now,zone).Date.AddDays(-34);
        var days=new SortedDictionary<DateTime,Dictionary<string,string>>();
        var serializer=new JavaScriptSerializer{ MaxJsonLength=2048, RecursionLimit=5 };
        foreach(var raw in lines){
            if(String.IsNullOrWhiteSpace(raw)||raw.Length>2048)continue;
            Dictionary<string,object> row;
            try { row=serializer.Deserialize<Dictionary<string,object>>(raw); }
            catch(ArgumentException){continue;} catch(InvalidOperationException){continue;}
            catch(FormatException){continue;} catch(OverflowException){continue;}
            object dt;
            if(row==null||!row.TryGetValue("utc",out dt)||!(dt is string))continue;
            var stamp=(string)dt;
            DateTimeOffset instant;
            if(!(stamp.EndsWith("Z",StringComparison.Ordinal)||stamp.EndsWith("+00:00",StringComparison.Ordinal)) ||
              !DateTimeOffset.TryParse(stamp,I,DateTimeStyles.AdjustToUniversal,out instant) || instant>now)continue;
            DateTime day=TimeZoneInfo.ConvertTime(instant,zone).Date;
            if(day<minDay)continue;
            long chars,bank,extra,total,accounts;
            if(!Valor(row,"personagens",out chars)||!Valor(row,"baus",out bank)||!Valor(row,"extras",out extra)
               ||!Valor(row,"contas",out accounts)||!Valor(row,"total",out total) ||
               (decimal)chars+bank+extra!=(decimal)total)continue;
            string iso=instant.UtcDateTime.ToString("o",I);
            Dictionary<string,string> previous;
            if(days.TryGetValue(day,out previous) && String.CompareOrdinal(previous["utc"],iso)>=0)continue;
            days[day]=new Dictionary<string,string> {
                {"utc",iso},{"personagens",chars.ToString(I)},{"baus",bank.ToString(I)},
                {"extras",extra.ToString(I)},{"total",total.ToString(I)},{"contas",accounts.ToString(I)}
            };
        }
        return days.Values.ToList();
    }
    public static List<Dictionary<string,string>> Ler(string dir){
        var now=DateTimeOffset.UtcNow;
        var lines=new List<string>();
        // Um período de 35 dias pode abranger três arquivos mensais UTC.
        for(int m=0;m<3;m++){
            var f=new FileInfo(Path.Combine(dir,now.AddMonths(-m).ToString("yyyyMM",I)+".jsonl"));
            try{
                if(!f.Exists||(f.Attributes&FileAttributes.ReparsePoint)!=0||f.Length>16777216)continue;
                using(var stream=new FileStream(f.FullName,FileMode.Open,FileAccess.Read,FileShare.ReadWrite|FileShare.Delete))
                using(var reader=new StreamReader(stream)){
                    string line;
                    while((line=reader.ReadLine())!=null)if(line.Length<=2048)lines.Add(line);
                }
            }catch(IOException){continue;}catch(UnauthorizedAccessException){continue;}
        }
        return Resumir(lines,now);
    }
}