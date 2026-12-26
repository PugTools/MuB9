using System;
using System.Collections.Generic;
using System.IO;
using System.Data.SqlClient;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

internal static partial class Portal {
    // Só há SELECT no emulador. Não interpretar bytes de inventário ou chaves de itens.
    static List<Dictionary<string,object>> LerCarteira(string sql,string usuario){
        try{return Rows(sql,usuario);}
        catch(SqlException e){
            if(e.Number==207||e.Number==208||e.Number==229)return null;
            throw;
        }
    }
    static object CarteiraConta(Sessao s) {
        if(TestMode)return new {indisponivel=true};
        var owner=Rows(@"SELECT a.memb_guid FROM dbo.MEMB_INFO a WHERE a.memb___id=@u AND a.bloc_code='0'
          AND (SELECT COUNT(*) FROM dbo.MEMB_INFO WHERE memb___id=@u)=1",s.User);
        if(owner.Count!=1)throw new InvalidOperationException();
        var baus=LerCarteira(@"SELECT 'Principal' tipo, NULL numero,w.Money zen FROM dbo.warehouse w WHERE w.AccountID=@u
          UNION ALL SELECT 'Adicional',w.[Number],w.Money FROM dbo.ExtWarehouse w WHERE w.AccountID=@u
          ORDER BY numero",s.User);
        var lojas=LerCarteira(@"SELECT TOP 40 c.Name personagem,p.ShopName loja,p.Status estado,p.SellType tipo
          FROM dbo.PersonalShopRenewalList p JOIN dbo.[Character] c ON c.CharacterIndex=p.CharacterIndex
          AND c.Name=p.Name AND c.AccountID=p.Account WHERE c.AccountID=@u ORDER BY c.Name",s.User);
        var precos=LerCarteira(@"SELECT TOP 200 c.Name personagem,p.Slot posicao,p.[Value] valor,
           p.JoBValue bless,p.JoSValue soul,p.JoCValue chaos
           FROM dbo.PShopItemValue p JOIN dbo.[Character] c ON c.Name=p.Name
           WHERE c.AccountID=@u AND NOT EXISTS(SELECT 1 FROM dbo.[Character] x WHERE x.Name=c.Name AND x.CharacterIndex<>c.CharacterIndex)
           ORDER BY c.Name,p.Slot",s.User);
        var produtos=LerCarteira(@"SELECT TOP 50 ProductMainIndex produto,ProductType tipo,PackageMainIndex pacote,CoinValue valor
           FROM dbo.CashShopInventory WHERE AccountID=@u ORDER BY BaseItemCode DESC",s.User);
        var itens=LerCarteira(@"SELECT TOP 50 i.Name personagem,i.iName item,i.iLvl nivel,i.SentDate dataRegistro
           FROM dbo.ItemLog i JOIN dbo.[Character] c ON i.Name=c.Name AND i.Acc=c.AccountID
           WHERE c.AccountID=@u AND i.iName IS NOT NULL ORDER BY i.SentDate DESC,i.SEQ DESC",s.User);
        return new {baus,lojas,precos,produtos,itens,instante=DateTime.UtcNow.ToString("o")};
    }

    sealed class Convite {
        public Convite() {}
        public int Dono {get;set;}
        public string Codigo {get;set;}
        public string Criado {get;set;}
        public int Origem {get;set;}
        public string Vinculo {get;set;}
        public int? ResetBase {get;set;}
        public string DiaBase {get;set;}
    }
    sealed class LimitesConvite {
        public LimitesConvite() {}
        public int horasIndicacao {get;set;}
        public int resetsIndicacao {get;set;}
        public int indicacoesMaximas {get;set;}
    }
    static readonly object ConviteSync=new object();
    static string ArquivoConvite {get{return Path.Combine(DataDir,"convites.bin");}}
    static LimitesConvite LimiteConvite(){
        var cfg=new JavaScriptSerializer().Deserialize<LimitesConvite>(File.ReadAllText(Path.Combine(Hard,@"Transacoes\limites.json")));
        if(cfg.indicacoesMaximas<1 || cfg.horasIndicacao<1 || cfg.resetsIndicacao<1)throw new InvalidDataException();
        return cfg;
    }
    static List<Convite> LerConvites(){
        string f=ArquivoConvite;
        if(!File.Exists(f))return new List<Convite>();
        if(new FileInfo(f).Length>4000000 || (File.GetAttributes(f)&FileAttributes.ReparsePoint)!=0)throw new InvalidDataException();
        var clear=ProtectedData.Unprotect(File.ReadAllBytes(f),null,DataProtectionScope.CurrentUser);
        var rows=new JavaScriptSerializer(){MaxJsonLength=4000000}.Deserialize<List<Convite>>(Encoding.UTF8.GetString(clear));
        if(rows==null || rows.Any(x=>x.Dono<1||x.Origem<0||x.Origem==x.Dono||!Regex.IsMatch(x.Codigo,@"\A[A-F0-9]{16}\z"))
           || rows.Select(x=>x.Dono).Distinct().Count()!=rows.Count || rows.Select(x=>x.Codigo).Distinct().Count()!=rows.Count)throw new InvalidDataException();
        return rows;
    }
    static void GravarConvites(List<Convite> rows){
        var text=new JavaScriptSerializer(){MaxJsonLength=3500000}.Serialize(rows);
        var bytes=ProtectedData.Protect(Encoding.UTF8.GetBytes(text),null,DataProtectionScope.CurrentUser);
        if(bytes.Length>4000000)throw new InvalidDataException();
        var path=ArquivoConvite;
        var tmp=path+"."+Guid.NewGuid().ToString("N")+".tmp";
        using(var fs=new FileStream(tmp,FileMode.CreateNew,FileAccess.Write,FileShare.None)){
            fs.Write(bytes,0,bytes.Length);fs.Flush(true);
        }
        if(File.Exists(path))File.Replace(tmp,path,null);
        else File.Move(tmp,path);
    }
    static int DonoConvite(Sessao s){
        var rows=Rows(@"SELECT a.memb_guid id FROM dbo.MEMB_INFO a WHERE a.memb___id=@u AND a.bloc_code='0' AND a.ctl1_code='0'
          AND (SELECT COUNT(*) FROM dbo.MEMB_INFO WHERE memb___id=@u)=1",s.User);
        return rows.Count==1?Convert.ToInt32(rows[0]["id"]):0;
    }
    // Apenas dias inteiros posteriores ao vínculo. Caça e presença física não são equivalentes.
    static object MarcoConvite(string user,Convite me){
        if(me==null||me.Origem<=0||!me.ResetBase.HasValue||me.ResetBase<0||String.IsNullOrEmpty(me.DiaBase))return null;
        DateTime dia;
        if(!DateTime.TryParseExact(me.DiaBase,"yyyy-MM-dd",System.Globalization.CultureInfo.InvariantCulture,
            System.Globalization.DateTimeStyles.None,out dia))return null;
        using(var cn=Contas.Abrir())
        using(var cmd=cn.CreateCommand()){
            cmd.CommandTimeout=5;
            cmd.CommandText=@";WITH periodos AS (
                SELECT d.dia, SUM(CONVERT(bigint,h.HuntingAccrueSecond)) segundos
                FROM dbo.T_HuntingRecord h JOIN dbo.[Character] c
                  ON c.Name=h.Name AND c.AccountID=h.AccountID AND c.CharacterIndex=h.CharacterIndex
                CROSS APPLY(VALUES(TRY_CONVERT(date,CONVERT(varchar(20),CONVERT(bigint,h.mYear)*10000+
                    CONVERT(bigint,h.mMonth)*100+h.mDay),112)))d(dia)
                WHERE c.AccountID=@u AND c.CtlCode=0 AND h.mDay BETWEEN 1 AND 31 AND h.mMonth BETWEEN 1 AND 12
                  AND h.MapIndex>=0 AND h.HuntingAccrueSecond>0 AND h.MonsterKillCount>0
                  AND d.dia>@base AND d.dia<=CONVERT(date,GETDATE())
                GROUP BY d.dia
              ) SELECT COALESCE(SUM(CASE WHEN segundos BETWEEN 1 AND 86400 THEN segundos ELSE 0 END),0)
                FROM periodos";
            cmd.Parameters.Add("@u",System.Data.SqlDbType.VarChar,10).Value=user;
            cmd.Parameters.Add("@base",System.Data.SqlDbType.Date).Value=dia;
            var segundos=Convert.ToInt64(cmd.ExecuteScalar());
            return new {desde=me.DiaBase,resets=me.ResetBase,segundos};
        }
    }
    static object IndicacaoConta(Sessao s){
        if(TestMode)return new {indisponivel=true};
        int id=DonoConvite(s);
        if(id<=0)return new {indisponivel=true};
        var cfg=LimiteConvite();
        var conta=LerCarteira(@"SELECT (SELECT ISNULL(MAX(ResetCount),0) FROM dbo.[Character] WHERE AccountID=@u AND CtlCode=0) resets,
          (SELECT SUM(CONVERT(bigint,h.HuntingAccrueSecond)) FROM dbo.T_HuntingRecord h
           JOIN dbo.[Character] c ON c.CharacterIndex=h.CharacterIndex AND c.AccountID=h.AccountID
           WHERE c.AccountID=@u AND h.Name=c.Name AND h.HuntingAccrueSecond>0) segundos",s.User);
        var progresso=conta==null?null:conta.Single();
        lock(ConviteSync) {
            var rows=LerConvites();
            var me=rows.SingleOrDefault(r=>r.Dono==id);
            return new {codigo=me==null?null:me.Codigo,vinculo=me==null?null:me.Vinculo,
                aceitos=rows.Count(r=>r.Origem==id),limite=cfg.indicacoesMaximas,horas=cfg.horasIndicacao,
                resets=cfg.resetsIndicacao,conta=progresso,marco=MarcoConvite(s.User,me)};
        }
    }
    static void RegistrarConvite(Stream io,Sessao s,string[] v){
        if(TestMode||!Allow("convite."+s.User,5,600)){Fail(io,429,"Tente mais tarde.");return;}
        if(v.Length!=2 || (v[0]!="gerar"&&v[0]!="vincular") ||
            (v[0]=="gerar"?v[1]!="confirmo":!Regex.IsMatch(v[1],@"\A[A-F0-9]{16}\z"))){
            Fail(io,400,"Confira o código de indicação.");return;
        }
        int id=DonoConvite(s);
        if(id<=0){Fail(io,403,"Conta indisponível para indicação.");return;}
        var cfg=LimiteConvite();
        lock(ConviteSync){
            Directory.CreateDirectory(DataDir);
            using(var guard=new FileStream(ArquivoConvite+".lock",FileMode.OpenOrCreate,FileAccess.ReadWrite,FileShare.None)){
                var rows=LerConvites();
                var me=rows.SingleOrDefault(r=>r.Dono==id);
                if(me==null){
                    string code;
                    do{code=Token().Substring(0,16).ToUpperInvariant();}while(rows.Any(r=>r.Codigo==code));
                    me=new Convite{Dono=id,Codigo=code,Criado=DateTime.UtcNow.ToString("o")};rows.Add(me);
                }
                if(v[0]=="vincular"){
                    var origem=rows.SingleOrDefault(r=>r.Codigo==v[1]);
                    if(origem==null || origem.Dono==id || me.Origem!=0 || rows.Count(r=>r.Origem==origem.Dono)>=cfg.indicacoesMaximas){
                        Fail(io,409,"Código indisponível ou indicação já registrada.");return;}
                    var visited=new HashSet<int>{id};
                    var index=rows.ToDictionary(r=>r.Dono);
                    for(int next=origem.Dono;next!=0;next=index[next].Origem){
                        if(!visited.Add(next)||!index.ContainsKey(next)){Fail(io,409,"Esse vínculo não é permitido.");return;}
                    }
                    // O identificador é interno, numérico e restrito ao titular de um código já emitido.
                    var elegivel=Rows(@"SELECT TOP 1 1 ok FROM dbo.MEMB_INFO a JOIN dbo.MEMB_INFO b ON b.memb_guid=@inviter WHERE a.memb___id=@u AND b.bloc_code='0' AND b.ctl1_code='0'
                        AND b.memb___id<>a.memb___id AND (NULLIF(LTRIM(RTRIM(a.mail_addr)),'') IS NULL OR
                        b.mail_addr IS NULL OR LOWER(LTRIM(RTRIM(a.mail_addr)))<>LOWER(LTRIM(RTRIM(b.mail_addr))))",s.User,null,origem.Dono);
                    if(elegivel.Count!=1){Fail(io,409,"Esse vínculo não é permitido.");return;}
                    var marco=Rows(@"SELECT CONVERT(char(10),GETDATE(),23) dia,
                        ISNULL(MAX(ResetCount),0) resets FROM dbo.[Character] WHERE AccountID=@u AND CtlCode=0",s.User).Single();
                    me.ResetBase=Convert.ToInt32(marco["resets"]);
                    me.DiaBase=(string)marco["dia"];
                    if(me.ResetBase<0){Fail(io,409,"O progresso salvo precisa de revisão.");return;}
                    me.Origem=origem.Dono;
                    me.Vinculo=DateTime.UtcNow.ToString("o");
                }
                lock(Sync){
                    if(!SessaoDaContaVigente(s,DateTime.UtcNow)){Fail(io,401,"Entre novamente.");return;}
                    GravarConvites(rows);
                }
            }
        }
        Json(io,new {ok=true});
    }
}
