using System;
using System.IO;
using System.Linq;
using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;

internal static partial class Portal {
    // Os índices ficam no servidor. A URL não recebe nome de personagem ou caminho.
    const string JoiasContaSql=@"
        SELECT c.Name nome,ac.AccountIndex conta,c.CharacterIndex personagem
        FROM meus c JOIN dbo.AccountCharacter ac ON ac.Id=c.AccountID
        WHERE c.AccountID=@u AND ac.AccountIndex BETWEEN 1 AND 9007199254740991
          AND c.CharacterIndex BETWEEN 1 AND 9007199254740991
          AND 1=(SELECT COUNT_BIG(*) FROM dbo.AccountCharacter z WHERE z.Id=ac.Id)
          AND 1=(SELECT COUNT_BIG(*) FROM dbo.AccountCharacter z WHERE z.AccountIndex=ac.AccountIndex)
          AND 1=(SELECT COUNT_BIG(*) FROM dbo.[Character] z WHERE z.CharacterIndex=c.CharacterIndex)
        ORDER BY c.Name";
    static object ContagemJoias(string texto,string chave,DateTime agora) {
        var campos=texto.Split('|');
        if(campos.Length!=11||campos[0]!="J1"||campos[1]!=chave||campos[10]!="fim"||
            !Regex.IsMatch(campos[2],@"\A[0-9]{10}\z"))return null;
        var instante=new DateTime(1970,1,1,0,0,0,DateTimeKind.Utc).AddSeconds(long.Parse(campos[2],CultureInfo.InvariantCulture));
        if(agora<instante||agora>=instante.AddMinutes(10))return null;
        var itens=new int[7];
        for(int i=0;i<7;i++) {
            if(!int.TryParse(campos[3+i],NumberStyles.None,CultureInfo.InvariantCulture,out itens[i])||
                itens[i].ToString(CultureInfo.InvariantCulture)!=campos[3+i])return null;
        }
        return new {instante=instante.ToString("o"),validade=instante.AddMinutes(10).ToString("o"),itens=itens};
    }
    static object UltimasJoias(string chave) {
        try {
            var pasta=new DirectoryInfo(Path.Combine(DataDir,"Joias"));
            if(!pasta.Exists||(pasta.Attributes&FileAttributes.ReparsePoint)!=0)return null;
            var f=new FileInfo(Path.Combine(pasta.FullName,chave+".txt"));
            if(!f.Exists||f.Length>160||(f.Attributes&FileAttributes.ReparsePoint)!=0)return null;
            return ContagemJoias(File.ReadAllText(f.FullName,Encoding.ASCII),chave,DateTime.UtcNow);
        }catch(IOException){return null;}
         catch(UnauthorizedAccessException){return null;}
    }
    static object JoiasConta(Sessao s) {
        if(s==null||String.IsNullOrWhiteSpace(s.User))throw new InvalidOperationException();
        if(TestMode)return new {teste=true,personagens=new object[0]};
        var dados=Rows(DonosProgresso+JoiasContaSql,s.User);
        var lista=dados.Select(r=>new {nome=r["nome"],mochila=UltimasJoias((string)r["conta"]+"-"+(string)r["personagem"])}).ToArray();
        return new {personagens=lista};
    }
}
