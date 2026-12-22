using System;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.NetworkInformation;
using System.Text.RegularExpressions;

internal static partial class Portal {
    static bool MundoCS() {
        const string dir=@"GameServerCS\";
        try {
            int porta=Port(dir+@"DATA\GameServerInfo - Common.dat","ServerPort");
            if(!IPGlobalProperties.GetIPGlobalProperties().GetActiveTcpListeners().Any(ep=>
                ep.Port==porta && (ep.Address.Equals(IPAddress.Any)||ep.Address.Equals(IPAddress.Loopback))))return false;
            return Running("GameServer",dir+"GameServer.exe");
        }catch{return false;}
    }

    const string CicloCasteloSql=@"
        SELECT TOP (2) MAP_SVR_GROUP grupo, CONVERT(char(10),SIEGE_START_DATE,23) inicio,
          CONVERT(char(10),SIEGE_END_DATE,23) fim,SIEGE_ENDED encerrado
        FROM dbo.MuCastle_DATA ORDER BY MAP_SVR_GROUP";
    static DateTime DataCastelo(string dia){
        return DateTime.ParseExact(dia,"yyyy-MM-dd",CultureInfo.InvariantCulture,DateTimeStyles.None);
    }
    static string HoraCastelo(DateTime data){
        var zona=TimeZoneInfo.FindSystemTimeZoneById("E. South America Standard Time");
        if(zona.IsInvalidTime(data)||zona.IsAmbiguousTime(data))throw new InvalidDataException();
        return new DateTimeOffset(data,zona.GetUtcOffset(data)).ToString("yyyy-MM-dd'T'HH:mm:sszzz",CultureInfo.InvariantCulture);
    }
    // Estados 7 (início do combate) e 8 (encerramento) dentro do único ciclo salvo.
    // Nunca repetir uma data expirada, nem extrapolar o calendário para o ano todo.
    static object JanelaCastelo(string texto,DateTime inicio,DateTime fim,DateTime hoje,bool encerrado) {
        if(encerrado||hoje<inicio||hoje>=fim||inicio.DayOfWeek!=DayOfWeek.Monday||(fim-inicio).Days!=7)return null;
        var linhas=texto.Split('\n').Select(l=>l.Split(new[]{"//"},StringSplitOptions.None)[0].Trim()).Where(l=>l.Length!=0).Take(14).ToArray();
        if(linhas.Length!=14||linhas[0]!="0"||linhas[1]!="7"||linhas[2]!="end"||linhas[3]!="1"||linhas[13]!="end")return null;
        var fases=new DateTime[9];
        for(int i=0;i<9;i++){
            var campos=Regex.Split(linhas[4+i],@"\s+");
            if(campos.Length!=4||campos.Any(v=>!Regex.IsMatch(v,@"^[0-9]{1,2}$")))return null;
            var vls=campos.Select(s=>int.Parse(s,CultureInfo.InvariantCulture)).ToArray();
            if(vls[0]!=i+1||vls[1]>7||vls[2]>23||vls[3]>59)return null;
            fases[i]=inicio.AddDays(vls[1]).AddHours(vls[2]).AddMinutes(vls[3]);
            if(i>0&&fases[i]<=fases[i-1])return null;
        }
        if(fases[0]!=inicio||fases[8]!=fim)return null;
        return new {inicio=HoraCastelo(fases[6]),fim=HoraCastelo(fases[7])};
    }
    static object Castelo() {
        try {
            if(Port(@"GameServerCS\DATA\GameServerInfo - Event.dat","CastleSiegeEvent")!=1)return null;
            var linhas=Rows(CicloCasteloSql);
            if(linhas.Count!=1 || (int)linhas[0]["grupo"]!=0)return null;
            var ciclo=linhas[0];
            var hoje=TimeZoneInfo.ConvertTimeBySystemTimeZoneId(DateTime.UtcNow,"E. South America Standard Time").Date;
            return JanelaCastelo(File.ReadAllText(Path.Combine(Server,@"Data\Event\MuCastleData.dat")),
                DataCastelo((string)ciclo["inicio"]),DataCastelo((string)ciclo["fim"]),hoje,(bool)ciclo["encerrado"]);
        }catch{return null;}
    }
}
