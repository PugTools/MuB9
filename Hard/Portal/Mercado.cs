using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

internal static partial class Portal {
    // Mural local de preços. Todas as autorizações terminam com o processo do portal.
    const int MinutosMural=30, MaxPorConta=10, MaxNoMural=150;
    sealed class LinhaLoja {
        public string Nome,Titulo;
        public long Personagem,Conta;
        public int Dono,Posicao,Serial,Estado,Tipo,Valor,Bless,Soul,Chaos;
        public bool MesmaPosicao(LinhaLoja p) {
            return Personagem==p.Personagem && Posicao==p.Posicao;
        }
        public bool Confere(LinhaLoja p) {
            return MesmaPosicao(p) && Conta==p.Conta && Dono==p.Dono && Nome==p.Nome &&
              Titulo==p.Titulo && Serial==p.Serial && Tipo==p.Tipo && Estado==p.Estado &&
              Valor==p.Valor && Bless==p.Bless && Soul==p.Soul && Chaos==p.Chaos;
        }
        public object Publica() {
            return new {personagem=Nome,posicao=Posicao,estado=Estado,tipo=Tipo,
              valor=Valor,bless=Bless,soul=Soul,chaos=Chaos};
        }
    }
    sealed class AvisoLoja {
        public LinhaLoja Linha;
        public DateTime Ate;
        public string Usuario,Id,Item;
    }
    sealed class SelecaoLoja {
        public Sessao Sessao;
        public DateTime Ate;
        public Dictionary<string,LinhaLoja> Linhas=new Dictionary<string,LinhaLoja>();
    }
    // Modificações sob Sync. Nenhuma chamada ao banco nem ao cliente dentro desse bloqueio.
    static readonly List<AvisoLoja> Mural=new List<AvisoLoja>();
    static readonly List<SelecaoLoja> SelecoesLoja=new List<SelecaoLoja>();
    static void LimparMural(DateTime agora) {
        Mural.RemoveAll(x=>x.Ate<=agora);
        SelecoesLoja.RemoveAll(x=>x.Ate<=agora||!SessaoDaContaVigente(x.Sessao,agora));
    }
    // O identificador da loja é o de AccountCharacter. O GUID de membro é independente.
    // A tabela de preços usa somente o nome e a posição como chave. Recusar ambiguidades.
    const string LerLojaSql=@"SELECT TOP (300) m.memb_guid,p.AccountIndex,p.CharacterIndex,c.Name,
        p.ShopName,p.[Status],p.SellType,v.Slot,v.Serial,v.[Value],v.JoBValue,v.JoSValue,v.JoCValue
        FROM dbo.PersonalShopRenewalList p
        JOIN dbo.AccountCharacter a ON p.AccountIndex=a.AccountIndex AND p.Account=a.Id
        JOIN dbo.MEMB_INFO m ON a.Id=m.memb___id
        JOIN dbo.[Character] c ON c.CharacterIndex=p.CharacterIndex AND c.AccountID=a.Id AND c.Name=p.Name
        JOIN dbo.PShopItemValue v ON v.Name=c.Name
        WHERE m.bloc_code='0' AND m.ctl1_code='0' AND c.CtlCode=0 AND m.memb_guid>0
        AND p.AccountIndex>0 AND p.CharacterIndex>0 AND p.[Status]>=0 AND p.SellType>=0
        AND c.Name COLLATE Latin1_General_CI_AI <> m.memb___id COLLATE Latin1_General_CI_AI
        AND NOT EXISTS(SELECT 1 FROM dbo.MEMB_INFO b WHERE b.memb___id=m.memb___id AND b.memb_guid<>m.memb_guid)
        AND NOT EXISTS(SELECT 1 FROM dbo.AccountCharacter b WHERE b.Id=a.Id AND b.AccountIndex<>a.AccountIndex)
        AND NOT EXISTS(SELECT 1 FROM dbo.[Character] b WHERE b.Name=c.Name AND b.CharacterIndex<>c.CharacterIndex)
        AND v.Serial>0 AND v.Slot>=0 AND v.[Value]>=0 AND v.JoBValue>=0 AND v.JoSValue>=0 AND v.JoCValue>=0
        AND (v.[Value]>0 OR v.JoBValue>0 OR v.JoSValue>0 OR v.JoCValue>0)
        AND NOT EXISTS(SELECT 1 FROM dbo.PShopItemValue b WHERE b.Serial=v.Serial AND (b.Name<>v.Name OR b.Slot<>v.Slot))
        AND ";
    static List<LinhaLoja> LerPrecosLoja(string usuario,AvisoLoja[] autorizados=null) {
        var rows=new List<LinhaLoja>();
        if(TestMode || (usuario==null && (autorizados==null||autorizados.Length==0)))return rows;
        using(var c=Contas.Abrir())
        using(var cmd=c.CreateCommand()){
            cmd.CommandTimeout=7;
            if(usuario!=null){
                cmd.CommandText=LerLojaSql+"m.memb___id=@u";
                cmd.Parameters.Add("@u",SqlDbType.VarChar,10).Value=usuario;
            }else{
                // Filtro restrito aos pares personagem e posição explicitamente autorizados.
                var termos=new List<string>();
                for(int i=0;i<autorizados.Length;i++){
                    var row=autorizados[i].Linha;
                    cmd.Parameters.Add("@c"+i,SqlDbType.BigInt).Value=row.Personagem;
                    cmd.Parameters.Add("@s"+i,SqlDbType.Int).Value=row.Posicao;
                    termos.Add("(p.CharacterIndex=@c"+i+" AND v.Slot=@s"+i+")");
                }
                cmd.CommandText=LerLojaSql+"("+String.Join(" OR ",termos)+")";
            }
            cmd.CommandText+=" ORDER BY c.Name,v.Slot";
            using(var r=cmd.ExecuteReader()){
                while(r.Read()){
                    rows.Add(new LinhaLoja{Dono=r.GetInt32(0),Conta=r.GetInt64(1),Personagem=r.GetInt64(2),
                        Nome=r.GetString(3).TrimEnd(),Titulo=r.IsDBNull(4)?null:r.GetString(4),
                        Estado=r.GetInt32(5),Tipo=r.GetInt32(6),Posicao=r.GetInt32(7),Serial=r.GetInt32(8),
                        Valor=r.GetInt32(9),Bless=r.GetInt32(10),Soul=r.GetInt32(11),Chaos=r.GetInt32(12)});
                }
            }
        }
        return rows.Where(p=>p.Nome.Length>0 && !p.Nome.Any(char.IsControl)).ToList();
    }
    // Só os campos desta projeção entram no histórico opcional. Sem nome,
    // conta, posição da loja, serial, horário exato ou identificador do anúncio.
    const int DiasHistoricoLoja=30, MaxHistoricoLoja=2000;
    static readonly object PrecosSync=new object();
    sealed class PrecoDia {
        public PrecoDia() {}
        public string dia {get;set;}
        public string item {get;set;}
        public bool registro {get;set;}
        public int tipo {get;set;}
        public int valor {get;set;}
        public int bless {get;set;}
        public int soul {get;set;}
        public int chaos {get;set;}
        public bool Igual(PrecoDia q) {
            return dia==q.dia && item==q.item && tipo==q.tipo && valor==q.valor &&
                bless==q.bless && soul==q.soul && chaos==q.chaos;
        }
    }
    static DateTime DiaLoja(DateTime utc) {
        return TimeZoneInfo.ConvertTimeFromUtc(utc,
            TimeZoneInfo.FindSystemTimeZoneById("E. South America Standard Time")).Date;
    }
    static PrecoDia RegistrarDia(LinhaLoja linha,string chave,bool registro,DateTime dia) {
        return new PrecoDia{dia=dia.ToString("yyyy-MM-dd",CultureInfo.InvariantCulture),
            item=chave,registro=registro,tipo=linha.Tipo,valor=linha.Valor,
            bless=linha.Bless,soul=linha.Soul,chaos=linha.Chaos};
    }
    static PrecoDia[] AtualizarPrecos(PrecoDia[] salvos,DateTime hoje,PrecoDia novo) {
        if(salvos==null || salvos.Length>MaxHistoricoLoja)throw new InvalidDataException();
        var lista=new List<PrecoDia>();
        foreach(var p in salvos) {
            DateTime dia;
            if(p==null || !DateTime.TryParseExact(p.dia,"yyyy-MM-dd",CultureInfo.InvariantCulture,
                DateTimeStyles.None,out dia) || dia>hoje || !Regex.IsMatch(p.item??"",@"\A[0-9]{1,3}-[0-9]{1,5}\z")
                || p.tipo<0 || p.valor<0 || p.bless<0 || p.soul<0 || p.chaos<0
                || (p.valor==0 && p.bless==0 && p.soul==0 && p.chaos==0))throw new InvalidDataException();
            if(dia>hoje.AddDays(-DiasHistoricoLoja))lista.Add(p);
        }
        if(novo!=null) {
            var anterior=lista.FirstOrDefault(p=>p.Igual(novo));
            if(anterior==null)lista.Insert(0,novo);
            else if(novo.registro)anterior.registro=true;
        }
        // A ordem de inserção só desempata o limite de armazenamento no mesmo dia.
        return lista.OrderByDescending(p=>p.dia,StringComparer.Ordinal).Take(MaxHistoricoLoja).ToArray();
    }
    static PrecoDia[] HistoricoLoja(PrecoDia novo=null) {
        if(TestMode)return new PrecoDia[0];
        try {
            lock(PrecosSync) {
                if(!Directory.Exists(DataDir)) {
                    if(novo==null)return new PrecoDia[0];
                    Directory.CreateDirectory(DataDir);
                }
                if((File.GetAttributes(DataDir)&FileAttributes.ReparsePoint)!=0)return null;
                string path=Path.Combine(DataDir,"precos-loja-v1.bin");
                var json=new JavaScriptSerializer{MaxJsonLength=1048576,RecursionLimit=5};
                var utf=new UTF8Encoding(false,true);
                var contexto=utf.GetBytes("B9.PrecoDia.v1");
                var escopo=DataProtectionScope.CurrentUser;
                PrecoDia[] salvos=new PrecoDia[0];
                if(File.Exists(path)) {
                    var f=new FileInfo(path);
                    if(f.Length>1048576 || (f.Attributes&FileAttributes.ReparsePoint)!=0)return null;
                    byte[] clear=ProtectedData.Unprotect(File.ReadAllBytes(path),contexto,escopo);
                    try { salvos=json.Deserialize<PrecoDia[]>(utf.GetString(clear)); }
                    finally { Array.Clear(clear,0,clear.Length); }
                }
                var lista=AtualizarPrecos(salvos,DiaLoja(DateTime.UtcNow),novo);
                if(novo!=null) {
                    var bytes=ProtectedData.Protect(utf.GetBytes(json.Serialize(lista)),contexto,escopo);
                    if(bytes.Length>1048576)return null;
                    var tmp=path+"."+Guid.NewGuid().ToString("N")+".tmp";
                    using(var fs=new FileStream(tmp,FileMode.CreateNew,FileAccess.Write,FileShare.None)){
                        fs.Write(bytes,0,bytes.Length);
                        fs.Flush(true);
                    }
                    if(File.Exists(path))File.Replace(tmp,path,null);
                    else File.Move(tmp,path);
                }
                // Sem ordem cronológica de anúncios dentro de um mesmo dia.
                return lista.OrderByDescending(p=>p.dia,StringComparer.Ordinal).ThenBy(p=>p.item,StringComparer.Ordinal)
                    .ThenBy(p=>p.tipo).ThenBy(p=>p.valor).ThenBy(p=>p.bless).ThenBy(p=>p.soul).ThenBy(p=>p.chaos).ToArray();
            }
        } catch(IOException) {} catch(InvalidDataException) {} catch(UnauthorizedAccessException) {}
          catch(CryptographicException) {} catch(ArgumentException) {} catch(InvalidOperationException) {}
          catch(FormatException) {} catch(OverflowException) {} catch(TimeZoneNotFoundException) {}
          catch(InvalidTimeZoneException) {}
        // Um arquivo inválido ou de outro usuário não pode ser sobrescrito.
        return null;
    }
    // Um nome exato e único no catálogo e no registro é só uma evidência
    // adicional. O registro não comprova que o item permaneça na loja.
    static bool NomeNoRegistroLoja(string usuario,LinhaLoja linha,string nomeUnico) {
        if(String.IsNullOrEmpty(nomeUnico)||TestMode)return false;
        try {
            using(var c=Contas.Abrir())
            using(var cmd=c.CreateCommand()) {
                cmd.CommandTimeout=4;
                cmd.CommandText=@"SELECT i.iName FROM dbo.ItemLog i
                    WHERE i.SN=@sn AND i.Acc=@u AND i.Name=@nome AND i.SentDate<=GETDATE()
                    AND (SELECT COUNT_BIG(*) FROM dbo.ItemLog x WHERE x.SN=@sn)=1";
                cmd.Parameters.Add("@sn",SqlDbType.Int).Value=linha.Serial;
                cmd.Parameters.Add("@u",SqlDbType.VarChar,10).Value=usuario;
                cmd.Parameters.Add("@nome",SqlDbType.VarChar,10).Value=linha.Nome;
                string registrado=cmd.ExecuteScalar() as string;
                return registrado!=null && registrado.Trim()==nomeUnico;
            }
        } catch(SqlException) {return false;}
    }
#if HOMOLOGACAO
    static bool TestarPrecosLoja() {
        var dia=new DateTime(2026,2,1);
        var linha=new LinhaLoja{Nome="Privado",Dono=99,Serial=123,Valor=120,Bless=2,Tipo=1};
        var p=RegistrarDia(linha,"5-151",false,dia);
        var salvos=new[]{RegistrarDia(linha,p.item,false,dia.AddDays(-30)),RegistrarDia(linha,p.item,false,dia.AddDays(-29))};
        var lista=AtualizarPrecos(salvos,dia,p);
        if(lista.Length!=2 || lista[0].dia!="2026-02-01" || lista[1].dia!="2026-01-03")return false;
        lista=AtualizarPrecos(lista,dia,RegistrarDia(linha,p.item,true,dia));
        if(lista.Length!=2 || !lista[0].registro)return false;
        linha.Tipo=2;
        lista=AtualizarPrecos(lista,dia,RegistrarDia(linha,p.item,false,dia));
        linha.Bless=3;
        lista=AtualizarPrecos(lista,dia,RegistrarDia(linha,p.item,false,dia));
        var json=new JavaScriptSerializer();
        var obj=json.Deserialize<Dictionary<string,object>>(json.Serialize(lista[0]));
        return lista.Length==4 && obj.Count==8 && new[]{"dia","item","tipo","valor","bless","soul","chaos","registro"}.All(k=>obj.ContainsKey(k));
    }
#endif
    static object Mercado(){
#if HOMOLOGACAO
        if(TestMode)return new {indisponivel=true,historico=new object[0],historicoIsolado=TestarPrecosLoja()};
#endif
        AvisoLoja[] autorizados;
        lock(Sync){
            LimparMural(DateTime.UtcNow);
            autorizados=Mural.ToArray();
        }
        var historico=HistoricoLoja();
        List<LinhaLoja> precos;
        try{precos=LerPrecosLoja(null,autorizados);}
        catch(SqlException){precos=null;}
        lock(Sync){
            var agora=DateTime.UtcNow;
            LimparMural(agora);
            // Uma alteração observada encerra a autorização, mesmo se o preço voltar depois.
            if(precos!=null)foreach(var a in autorizados) if(!precos.Any(x=>x.Confere(a.Linha)))Mural.Remove(a);
            return new {instante=agora.ToString("o"),minutos=MinutosMural,
                leitura=precos!=null,historico,diasHistorico=DiasHistoricoLoja,maxHistorico=MaxHistoricoLoja,
                ofertas=autorizados.Where(a=>precos!=null&&Mural.Contains(a)).OrderByDescending(a=>a.Ate)
                .Select(a=>new {preco=a.Linha.Publica(),item=a.Item,expira=a.Ate.ToString("o")}).ToArray()};
        }
    }
    static object OfertasConta(Sessao s){
        if(TestMode)return new {indisponivel=true};
        List<LinhaLoja> candidatas;
        bool leitura=true;
        try{candidatas=LerPrecosLoja(s.User);}
        catch(SqlException){candidatas=new List<LinhaLoja>();leitura=false;}
        lock(Sync){
            var agora=DateTime.UtcNow;
            LimparMural(agora);
            if(!SessaoDaContaVigente(s,agora))return new {expirada=true};
            var minhas=Mural.Where(x=>x.Usuario==s.User).ToArray();
            if(leitura)foreach(var a in minhas.Where(a=>!candidatas.Any(p=>p.Confere(a.Linha))))Mural.Remove(a);
            var selecao=new SelecaoLoja{Sessao=s,Ate=agora.AddMinutes(5)};
            SelecoesLoja.RemoveAll(x=>x.Sessao==s);
            foreach(var p in candidatas.Where(p=>!Mural.Any(a=>a.Linha.MesmaPosicao(p)||a.Linha.Serial==p.Serial)))
                selecao.Linhas.Add(Token(),p);
            SelecoesLoja.Add(selecao);
            return new {instante=agora.ToString("o"),minutos=MinutosMural,limite=MaxPorConta,
                leitura,validoAte=selecao.Ate.ToString("o"),diasHistorico=DiasHistoricoLoja,
                disponiveis=selecao.Linhas.Select(p=>new {id=p.Key,preco=p.Value.Publica()}).ToArray(),
                publicados=minhas.Where(a=>Mural.Contains(a)).Select(a=>new {id=a.Id,preco=a.Linha.Publica(),item=a.Item,expira=a.Ate.ToString("o")}).ToArray()};
        }
    }
    static bool ItemNoCatalogoLoja(string chave,out string nomeUnico){
        nomeUnico=null;
        if(!Regex.IsMatch(chave,@"\A[0-9]{1,3}-[0-9]{1,5}\z"))return false;
        var valores=chave.Split('-');
        var secao=InteiroItem(valores[0]);var indice=InteiroItem(valores[1]);
        if(!secao.HasValue||!indice.HasValue||chave!=ChaveItem(secao.Value,indice.Value))return false;
        var xml=DocumentoItens(Path.Combine(Server,@"Data\Item\Item.xml"));
        var nomes=xml.Elements("Section").Where(x=>NumeroItem(x,"Index")==secao).SelectMany(x=>x.Elements("Item"))
          .Where(x=>NumeroItem(x,"Index")==indice).Select(x=>((string)x.Attribute("Name")??"").Trim()).ToArray();
        if(nomes.Length!=1||nomes[0].Length==0)return false;
        if(nomes[0].Length<50 && xml.Elements("Section").SelectMany(x=>x.Elements("Item"))
          .Count(x=>String.Equals(((string)x.Attribute("Name")??"").Trim(),nomes[0],StringComparison.OrdinalIgnoreCase))==1)
            nomeUnico=nomes[0];
        return true;
    }
    static void Oferta(Stream io,Sessao s,string[] vals){
        if(TestMode){Fail(io,403,"Divulgação indisponível.");return;}
        bool revogar=vals.Length==2&&vals[0]=="revogar";
        bool guardar=vals.Length==5 && vals[4]=="historico";
        if((!revogar && ((!guardar&&vals.Length!=4)||vals[0]!="publicar"||vals[3]!="autorizo"))||
           !Regex.IsMatch(vals[1],@"\A[0-9a-f]{64}\z")){
            Fail(io,400,"Seleção inválida.");return;
        }
        if(!Allow((revogar?"retirar.":"anunciar.")+s.User,20,60)){Fail(io,429,"Aguarde um minuto antes de repetir.");return;}
        bool ok=false;
        if(revogar){
            lock(Sync){
                LimparMural(DateTime.UtcNow);
                if(SessaoDaContaVigente(s,DateTime.UtcNow)){
                    ok=Mural.RemoveAll(a=>a.Usuario==s.User&&a.Id==vals[1])==1;
                }
            }
            if(!ok){Fail(io,409,"O anúncio não está mais disponível para esta sessão.");return;}
            Json(io,new {ok=true});return;
        }
        LinhaLoja linha=null;
        lock(Sync){
            LimparMural(DateTime.UtcNow);
            var selecao=SelecoesLoja.SingleOrDefault(x=>x.Sessao==s);
            if(selecao!=null && selecao.Linhas.TryGetValue(vals[1],out linha))selecao.Linhas.Remove(vals[1]);
        }
        if(linha==null){Fail(io,409,"Seleção vencida ou já usada. Atualize a lista.");return;}
        string nomeUnico;
        if(!ItemNoCatalogoLoja(vals[2],out nomeUnico)){Fail(io,400,"O item precisa constar uma vez no catálogo. Atualize a lista.");return;}
        bool conferido=guardar && NomeNoRegistroLoja(s.User,linha,nomeUnico);
        DateTime dia=DateTime.MinValue;
        if(!LerPrecosLoja(s.User).Any(p=>p.Confere(linha))){
            Fail(io,409,"A posição ou o preço mudou. Atualize a lista.");return;
        }
        lock(Sync){
            var agora=DateTime.UtcNow;
            LimparMural(agora);
            if(SessaoDaContaVigente(s,agora)&&Mural.Count<MaxNoMural&&Mural.Count(a=>a.Usuario==s.User)<MaxPorConta
               && !Mural.Any(a=>a.Linha.MesmaPosicao(linha)||a.Linha.Serial==linha.Serial)){
                if(guardar)dia=DiaLoja(agora);
                Mural.Add(new AvisoLoja{Linha=linha,Usuario=s.User,Id=Token(),Ate=agora.AddMinutes(MinutosMural),Item=vals[2]});
                ok=true;
            }
        }
        if(!ok){Fail(io,409,"Sessão encerrada, posição já anunciada ou limite de anúncios atingido. Atualize a lista.");return;}
        bool gravado=guardar && HistoricoLoja(RegistrarDia(linha,vals[2],conferido,dia))!=null;
        Json(io,new {ok=true,historico=gravado});
    }
}
