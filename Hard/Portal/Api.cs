using System;
using System.Data;
using System.Data.SqlClient;
using System.Collections.Generic;
using System.Text;
using System.Text.RegularExpressions;
using System.IO;
using System.Web.Script.Serialization;
using System.Security.Cryptography;
using System.Linq;
using System.Threading;
using System.Diagnostics;
using System.Net.NetworkInformation;
using System.Globalization;
using System.Xml.Serialization;

internal static partial class Portal {
#if HOMOLOGACAO
    static readonly bool TestMode=true;
#else
    static readonly bool TestMode=false;
#endif
    static readonly string Hard=Path.Combine(Root,"Hard");
    static readonly string Web=Path.Combine(Hard,"Portal");
    static readonly string DataDir=Path.Combine(Hard,TestMode?"laboratorio-dados":"Dados");
    static readonly string DbFile=Path.Combine(DataDir,"conteudo.xml");
    static readonly DateTime Started=DateTime.UtcNow;
    static readonly object Sync=new object();
    static readonly Dictionary<string,Queue<DateTime>> Limits=new Dictionary<string,Queue<DateTime>>();
    static readonly Dictionary<string,Sessao> Sessions=new Dictionary<string,Sessao>();
    static readonly Dictionary<string,string> Sources=new Dictionary<string,string>{
        {"missoes",@"Nucleo\missoes.json"},{"classes",@"Nucleo\classes.json"},{"comandos",@"Nucleo\comandos.json"},
        {"atlas",@"Economia\atlas.json"},{"chaos",@"Economia\chaos.json"},{"taxas",@"Economia\taxas.json"},
        {"agenda",@"Eventos\agenda.json"}
    };
    static readonly Dictionary<string,string> Downloads=new Dictionary<string,string>{
        {"cliente","MU-B9-S20.2-3-PTBR-Rede-local.zip"},{"patch","Patch-PTBR-S20.2-3.zip"}
    };
    static readonly Dictionary<string,string> Rankings=new Dictionary<string,string>{
        {"nivel","c.cLevel+ISNULL(m.MasterLevel,0)"},{"resets","c.ResetCount"},{"xp","CONVERT(decimal(30),c.Experience)+ISNULL(m.MasterExperience,0)"},
        {"pk","c.TotalPKCount"},{"gens","(SELECT SUM(CONVERT(bigint,g.Contribution)) FROM dbo.Gens_Rank g WHERE g.CharacterIndex=c.CharacterIndex AND g.Name=c.Name)"},
        {"duelo","(SELECT SUM(CONVERT(bigint,d.WinScore)) FROM RankingDuel d WHERE d.Name=c.Name)"},
        {"castelo","(SELECT SUM(CONVERT(bigint,d.KillScore)) FROM RankingCastleSiege d WHERE d.Name=c.Name)"},
        {"blood","(SELECT SUM(CONVERT(bigint,d.Score)) FROM RankingBloodCastle d WHERE d.Name=c.Name)"},
        {"devil","(SELECT SUM(CONVERT(bigint,d.Score)) FROM RankingDevilSquare d WHERE d.Name=c.Name)"},
        {"chaos","(SELECT SUM(CONVERT(bigint,d.Score)) FROM RankingChaosCastle d WHERE d.Name=c.Name)"},
        {"illusion","(SELECT SUM(CONVERT(bigint,d.Score)) FROM RankingIllusionTemple d WHERE d.Name=c.Name)"}
    };
    // Sem credenciais no frontend. Sessões expiram por inatividade, idade ou revogação.
    class Sessao {public string User,Token;public DateTime Last,Born;public bool Admin;}
    static string Token(){
        byte[] b=new byte[32];using(var rng=RandomNumberGenerator.Create())rng.GetBytes(b);
        return BitConverter.ToString(b).Replace("-","").ToLowerInvariant();
    }
    static bool Allow(string key,int n,int seconds){
        lock(Sync){
            Queue<DateTime> q;
            if(!Limits.TryGetValue(key,out q)){q=new Queue<DateTime>();Limits.Add(key,q);}
            DateTime now=DateTime.UtcNow;
            while(q.Count>0&&(now-q.Peek()).TotalSeconds>=seconds)q.Dequeue();
            if(q.Count>=n)return false;
            q.Enqueue(now);return true;
        }
    }
    static void Json(Stream io,object obj,int code=200,string cookie=null){
        var json=new JavaScriptSerializer(){MaxJsonLength=16777216};
        Reply(io,code,"application/json; charset=utf-8",Encoding.UTF8.GetBytes(json.Serialize(obj)),
           cookie==null?"":"Set-Cookie: "+CookieName+"="+cookie+"; Path=/; HttpOnly; SameSite=Strict"+(cookie.Length==0?"; Max-Age=0":"")+"\r\n");
    }
    static void Fail(Stream io,int status,string why){Json(io,new {erro=why},status);}
    static Sessao Session(Dictionary<string,string> hdr){
        lock(Sync){
            DateTime now=DateTime.UtcNow;
            foreach(var s in Sessions.Values.Where(x=>now>=ExpiraSessao(x)).ToList())Sessions.Remove(s.Token);
            if(!hdr.ContainsKey("Cookie"))return null;
            foreach(string part in hdr["Cookie"].Split(';')){
                var pair=part.Trim().Split('=');
                Sessao s;
                if(pair.Length==2&&pair[0]==CookieName&&Sessions.TryGetValue(pair[1],out s)){s.Last=now;return s;}
            }
            return null;
        }
    }
    static bool Elevate(string user,string code){
        if(!Regex.IsMatch(code,@"\A[0-9a-fA-F]{32}\z"))return false;
        string path=Path.Combine(DataDir,"autorizacao.bin");
        if(!File.Exists(path))return false;
        try{
            string[] permit=Encoding.UTF8.GetString(ProtectedData.Unprotect(File.ReadAllBytes(path),null,DataProtectionScope.CurrentUser)).Split('|');
            if(permit.Length!=3||!String.Equals(permit[0],user,StringComparison.OrdinalIgnoreCase)||long.Parse(permit[1])<=DateTime.UtcNow.Ticks)return false;
            string hash;
            using(var sha=SHA256.Create())hash=BitConverter.ToString(sha.ComputeHash(Encoding.ASCII.GetBytes(code.ToLowerInvariant())));
            if(hash!=permit[2])return false;
            File.Move(path,Path.Combine(DataDir,"usado-"+Guid.NewGuid().ToString("N")+".bin"));return true;
        }catch{return false;}
    }
    static List<Dictionary<string,object>> Rows(string sql,string user=null,string pwd=null,int? inviter=null,string placar=null){
#if HOMOLOGACAO
        if(user!=null)return TestePortal.Rows(sql,user,pwd);
#endif
        using(var c=Contas.Abrir())
        using(var cmd=new SqlCommand(sql,c)){
            cmd.CommandTimeout=7;
            if(user!=null)cmd.Parameters.Add("@u",SqlDbType.VarChar,10).Value=user;
            if(pwd!=null)cmd.Parameters.Add("@p",SqlDbType.VarChar,10).Value=pwd;
            if(placar!=null)cmd.Parameters.Add("@placar",SqlDbType.Xml).Value=placar;
            if(inviter.HasValue)cmd.Parameters.Add("@inviter",SqlDbType.Int).Value=inviter.Value;
            using(var r=cmd.ExecuteReader()){
                var rows=new List<Dictionary<string,object>>();
                while(r.Read()){
                    var row=new Dictionary<string,object>();
                    for(int i=0;i<r.FieldCount;i++){
                        object v=r.GetValue(i);
                        if(v==DBNull.Value)v=null;
                        else if(v is DateTime)v=((DateTime)v).ToString("yyyy-MM-dd HH:mm:ss");
                        else if(v is decimal||v is long)v=Convert.ToString(v,CultureInfo.InvariantCulture);
                        else if(v is string)v=((string)v).TrimEnd();
                        row.Add(r.GetName(i),v);
                    }
                    rows.Add(row);
                }
                return rows;
            }
        }
    }
    // Os blocos de 16 códigos correspondem às 15 classes de Nucleo/classes.json.
    static readonly string[] RankFamilies={"DW","DK","FE","MG","DL","SU","RF","GL","RW","SL","GC","KM","LM","IK","AL"};
    static readonly Dictionary<string,string> RankPeriods=new Dictionary<string,string>{
        {"geral","NULL"},{"dia","@hoje"},
        {"semana","DATEADD(day,-(DATEDIFF(day,CONVERT(date,'19000101',112),@hoje)%7),@hoje)"},
        {"mes","DATEADD(day,1-DAY(@hoje),@hoje)"}
    };
    const string Eligible=@" FROM dbo.[Character] c JOIN dbo.MEMB_INFO a ON a.memb___id=c.AccountID
      LEFT JOIN dbo.MasterSkillTree m ON m.CharacterIndex=c.CharacterIndex
      WHERE ISNULL(c.CtlCode,0)=0 AND a.ctl1_code='0' AND a.bloc_code='0'
        AND NOT EXISTS (SELECT 1 FROM dbo.MEMB_INFO b WHERE b.memb___id=c.AccountID AND b.memb_guid<>a.memb_guid)
        AND NOT EXISTS (SELECT 1 FROM dbo.[Character] b WHERE b.Name=c.Name AND b.CharacterIndex<>c.CharacterIndex)
        AND NOT EXISTS (SELECT 1 FROM dbo.[Character] z WHERE z.AccountID=c.AccountID AND ISNULL(z.CtlCode,0)<>0) ";
    static object Rank(string path){
        // Formato antigo ou modalidade/período/família. O SQL usa somente expressões da lista local.
        var parts=path.Split('/');
        if(parts.Length>3)return null;
        string name=parts[0],period=parts.Length>1?parts[1]:"geral",family=parts.Length>2?parts[2]:"todas";
        string start,rule;
        if(!RankPeriods.TryGetValue(period,out start))return null;
        if(name=="guild"){
            if(period!="geral"||family!="todas")return null;
            return Rows("SELECT TOP 100 g.G_Name nome,g.G_Score valor,g.MemberCount membros FROM dbo.Guild g WHERE g.G_Master IN (SELECT c.Name "+Eligible+") ORDER BY valor DESC,nome");
        }
        string scope="",prefix="";
        if(family!="todas"){
            int index=Array.IndexOf(RankFamilies,family);
            if(index<0)return null;
            scope=" AND c.Class BETWEEN "+(index*16).ToString(CultureInfo.InvariantCulture)+" AND "+(index*16+15).ToString(CultureInfo.InvariantCulture);
        }
        if(name=="desafios")return PlacarDesafios(period,scope);
        if(Rankings.TryGetValue(name,out rule)){
            if(period!="geral")return null;
        }else{
            prefix="DECLARE @agora datetime=GETDATE(); DECLARE @hoje date=CONVERT(date,@agora); DECLARE @inicio date="+start+"; ";
            const string eventScope=" d WHERE d.AccountID=c.AccountID AND d.Name=c.Name AND d.mDate<=@agora AND (@inicio IS NULL OR d.mDate>=@inicio))";
            if(name=="labirinto")rule="(SELECT MAX(d.mDimensionLevel) FROM dbo.T_LabyrinthClearLog"+eventScope;
            else if(name=="bombas")rule="(SELECT MAX(d.mScore) FROM dbo.T_BombHuntLog"+eventScope;
            else if(name=="pve"||name=="xpcaca"){
                // mDate marca o último salvamento. O dia da caça pertence à chave da linha.
                string field=name=="pve"?"h.MonsterKillCount":"h.AccrueExp";
                rule="(SELECT SUM(CONVERT(decimal(38,0),"+field+@")) FROM dbo.T_HuntingRecord h
                  JOIN dbo.T_HuntingRecordOption o ON o.CharacterIndex=h.CharacterIndex AND o.UserOpen=1
                    AND o.AccountID=h.AccountID AND o.Name=h.Name
                  CROSS APPLY (VALUES (TRY_CONVERT(date,CONVERT(varchar(20),CONVERT(bigint,h.mYear)*10000+CONVERT(bigint,h.mMonth)*100+h.mDay),112))) t(dia)
                  WHERE h.CharacterIndex=c.CharacterIndex AND h.AccountID=c.AccountID AND h.Name=c.Name
                    AND h.mMonth BETWEEN 1 AND 12 AND h.mDay BETWEEN 1 AND 31 AND t.dia<=@hoje
                    AND (@inicio IS NULL OR t.dia>=@inicio))";
            }else return null;
        }
        return Rows(prefix+"SELECT TOP 100 nome,classe,valor FROM (SELECT c.Name nome,c.Class classe,("+rule+") valor "+Eligible+scope+") r WHERE valor IS NOT NULL AND valor>0 ORDER BY valor DESC,nome");
    }
    static object Account(Sessao s){
        var a=Rows(@"SELECT a.memb_guid codigo,a.AccountLevel plano,a.AccountExpireDate validade,
            CONVERT(varchar(19),GETDATE(),120) horarioServidor,
            ISNULL(d.GoblinPoint,0) gp,ISNULL(d.WCoinC,0) wcoinC,ISNULL(d.WCoinP,0) wcoinP,
            ISNULL(w.Money,0) zenBau, ISNULL(ms.ConnectStat,0) sessao
            FROM dbo.MEMB_INFO a LEFT JOIN dbo.CashShopData d ON d.AccountID=a.memb___id
            LEFT JOIN dbo.warehouse w ON w.AccountID=a.memb___id LEFT JOIN dbo.MEMB_STAT ms ON ms.memb___id=a.memb___id
            WHERE a.memb___id=@u AND a.bloc_code='0'",s.User);
        if(a.Count!=1)throw new InvalidOperationException();
        var chars=Rows(@"SELECT CONVERT(varchar(20),c.CharacterIndex) ficha,c.Name nome,c.Class classe,c.cLevel nivel,ISNULL(m.MasterLevel,0) master,
           c.Strength forca,c.Dexterity agilidade,c.Vitality vitalidade,c.Energy energia,c.Leadership comando,
           c.LevelUpPoint pontos,c.ResetCount resets,c.Money zen,c.RuudMoney ruud,g.G_Name guilda,
           (SELECT COUNT(*) FROM dbo.GremoryCase b JOIN dbo.AccountCharacter ac
              ON ac.Id=b.Account AND ac.AccountIndex=b.AccountIndex AND ac.AccountIndex>0
              WHERE b.Name=c.Name AND b.Account=@u AND b.CharacterIndex=c.CharacterIndex
              AND b.StorageType IN (2,3,4) AND NOT EXISTS(SELECT 1 FROM dbo.AccountCharacter z
                WHERE z.Id=ac.Id AND z.AccountIndex<>ac.AccountIndex)) gremory
           FROM dbo.[Character] c LEFT JOIN dbo.MasterSkillTree m ON m.CharacterIndex=c.CharacterIndex
           LEFT JOIN dbo.GuildMember g ON g.Name=c.Name WHERE c.AccountID=@u ORDER BY c.Name",s.User);
        var resumo=VipLocal.Resumo(VipLocal.Nomes(Root),Convert.ToInt32(a[0]["plano"]),(string)a[0]["validade"],(string)a[0]["horarioServidor"]);
        int id=Convert.ToInt32(a[0]["codigo"]);
        a[0].Remove("codigo");a[0].Remove("horarioServidor");
        a[0]["validade"]=resumo["validade"];
        List<VipLocal.Linha> historico;
        try{historico=VipLocal.Historico(Path.Combine(DataDir,"Vip"),id);}catch{historico=null;}
        return new {login=s.User,admin=s.Admin,vip=resumo,historicoVip=historico,conta=a[0],personagens=chars,chamados=Content().Tickets.Where(t=>t.Dono==s.User).OrderByDescending(t=>t.Atualizado??t.Data).Take(50)};
    }
    static object Status(){
        bool game=GameUp();bool sql=false;object numbers=null;
        try{
            numbers=Rows(@"SELECT (SELECT COUNT(*) FROM dbo.MEMB_INFO) contas,(SELECT COUNT(*) FROM dbo.[Character]) personagens,
             (SELECT COUNT(DISTINCT memb___id) FROM dbo.MEMB_STAT WHERE ConnectStat=1) sessoes,(SELECT COUNT(*) FROM dbo.Guild) guildas")[0];sql=true;
        }catch{}
        return new {jogo=game,mundoCS=MundoCS(),desafios=GradeDesafios(),castelo=sql?Castelo():null,sql=sql,dados=numbers,teste=TestMode,utc=DateTime.UtcNow.ToString("o")};
    }
    static object Admin(){
        var content=Content();
        var totals=Rows(@"SELECT (SELECT ISNULL(SUM(CAST(Money AS bigint)),0) FROM dbo.[Character]) personagens,
           (SELECT ISNULL(SUM(CAST(Money AS bigint)),0) FROM warehouse) baus,
           (SELECT ISNULL(SUM(CAST(Money AS bigint)),0) FROM ExtWarehouse) extras,
           (SELECT COUNT(*) FROM dbo.MEMB_STAT WHERE ConnectStat=1) sessoes,
           (SELECT COUNT(*) FROM dbo.GremoryCase) registrosGremory");
        string[] apps={@"DataServer\DataServer.exe",@"EXDataServer\EXDataServer.exe",@"JoinServer\JoinServer.exe",@"ConnectServer\ConnectServer.exe",@"ChatServer\ChatServer.exe",@"GameServer\GameServer.exe",@"GameServerCS\GameServer.exe"};
        string backups=Path.Combine(Root,@"Backup\Hard");
        var faixas=VipLocal.Nomes(Root);
        var vigencias=Rows(@"DECLARE @agora datetime=GETDATE();
           SELECT v.al, COUNT(*) contas,SUM(v.vencido) expirados,SUM(v.aviso) avisos
           FROM (SELECT CASE WHEN AccountLevel<>0 AND AccountExpireDate<@agora THEN 0 ELSE AccountLevel END al,
           CASE WHEN AccountLevel<>0 AND AccountExpireDate<@agora THEN 1 ELSE 0 END vencido,
           CASE WHEN AccountLevel<>0 AND AccountExpireDate BETWEEN @agora AND DATEADD(day,3,@agora) THEN 1 ELSE 0 END aviso
           FROM dbo.MEMB_INFO) v GROUP BY v.al ORDER BY v.al");
        return new{faixasVip=faixas,vigencias=vigencias,economia=totals[0],saldos=HistoricoZen.Ler(Path.Combine(Root,"Monitoramento","Economia")),servicos=apps.Select(x=>new{nome=Path.GetDirectoryName(x),ativo=Running(Path.GetFileNameWithoutExtension(x),x)}),
        posts=content.Posts,tickets=content.Tickets.OrderByDescending(t=>t.Atualizado??t.Data).Take(150),historico=content.Audit.AsEnumerable().Reverse().Take(100),
        backups=Directory.Exists(backups)?Directory.GetDirectories(backups).Where(x=>File.Exists(Path.Combine(x,"confirmado.json"))).Select(x=>Path.GetFileName(x)).OrderByDescending(x=>x).Take(10).ToArray():new string[0],
        livreGB=(new DriveInfo(Path.GetPathRoot(Root))).AvailableFreeSpace/1073741824};
    }
    static object Packages(){
        var items=new List<object>();
        foreach(var pair in Downloads){
            string path=Path.Combine(Root,"Distribuicao",pair.Value);
            if(!File.Exists(path)||!File.Exists(path+".sha256"))continue;
            var f=new FileInfo(path);
            string hash=File.ReadAllText(path+".sha256").Trim().Split(' ')[0];
            if(Regex.IsMatch(hash,@"\A[0-9A-Fa-f]{64}\z"))items.Add(new{id=pair.Key,nome=pair.Value,bytes=f.Length,hash=hash});
        }
        return items;
    }
    static void Download(Stream io,string key){
        string name=null;
        if(TestMode||!Downloads.TryGetValue(key,out name)){Text(io,"ausente",404);return;}
        string path=Path.Combine(Root,"Distribuicao",name);
        if(!File.Exists(path)||!File.Exists(path+".sha256")||(File.GetAttributes(path)&FileAttributes.ReparsePoint)!=0){Text(io,"ausente",404);return;}
        using(var f=File.OpenRead(path)){
            var head=Encoding.ASCII.GetBytes("HTTP/1.1 200 OK\r\nContent-Type: application/zip\r\nContent-Length: "+f.Length+
            "\r\nContent-Disposition: attachment; filename=\""+name+"\"\r\nX-Content-Type-Options: nosniff\r\nCross-Origin-Resource-Policy: same-origin\r\nConnection: close\r\n\r\n");
            io.Write(head,0,head.Length); f.CopyTo(io,131072);
        }
    }

    static PortalData Content(){
        lock(Sync) {
            if(!File.Exists(DbFile))return new PortalData();
            using(var f=File.OpenRead(DbFile)){
                var xs=new XmlSerializer(typeof(PortalData));
                using(var reader=System.Xml.XmlReader.Create(f,new System.Xml.XmlReaderSettings{XmlResolver=null,DtdProcessing=System.Xml.DtdProcessing.Prohibit,MaxCharactersInDocument=16000000})){
                    return (PortalData)xs.Deserialize(reader);
                }
            }
        }
    }
    static void Save(PortalData data) {
        Directory.CreateDirectory(DataDir);
        string tmp=DbFile+"."+Guid.NewGuid().ToString("N")+".tmp";
        using(var fs=new FileStream(tmp,FileMode.CreateNew,FileAccess.Write,FileShare.None)){
            new XmlSerializer(typeof(PortalData)).Serialize(fs,data); fs.Flush(true);
        }
        if(new FileInfo(tmp).Length>15000000)throw new InvalidDataException();
        if(File.Exists(DbFile))File.Replace(tmp,DbFile,TestMode?null:DbFile+".anterior");
        else File.Move(tmp,DbFile);
    }
    static bool HardGet(Stream io,string path,Dictionary<string,string> headers){
        try{
            if(path=="/"||path=="/hard.css"||path=="/hard.js"){
                string name=path=="/"?"home.html":path.Substring(1);
                string mime=path=="/"?"text/html":path=="/hard.css"?"text/css":"text/javascript";
                string doc=File.ReadAllText(Path.Combine(Web,name)).Replace("{{NONCE}}",Nonce);
                if(path=="/hard.js"){
                    var extras=new[]{"campanhas.js","progresso-conta.js","operacao-hard.js","carteira.js","seguranca-conta.js","atividades.js","planejar.js","itens.js","mercado.js","senha-conta.js","reset-conta.js","metas-conta.js","joias-conta.js","desafios.js","extrato-zen.js","vip-pix.js","central.js"};
                    doc=doc.Replace("/* MODULOS_DO_PORTAL */",String.Join("\n",extras.Select(f=>File.ReadAllText(Path.Combine(Web,f)))));
                }
                Reply(io,200,mime+"; charset=utf-8",Encoding.UTF8.GetBytes(doc));return true;
            }
            if(path.StartsWith("/baixar/",StringComparison.Ordinal)){Download(io,path.Substring(8));return true;}
            if(!path.StartsWith("/api/",StringComparison.Ordinal))return false;
            string key=path.Substring(5);
            if(key=="mercado"){Json(io,Mercado());return true;}
            if(key=="itens"){Reply(io,200,"application/json; charset=utf-8",CatalogoItens());return true;}
            if(key=="campanhas"){Json(io,Campanhas());return true;}
            if(key=="regras"){Json(io,VipLocal.RegrasPublicas(Root));return true;}
            if(Sources.ContainsKey(key)){
                string f=Path.Combine(Hard,Sources[key]);
                if(!File.Exists(f)){Fail(io,503,"Fonte ainda indisponível.");return true;}
                Reply(io,200,"application/json; charset=utf-8",File.ReadAllBytes(f));return true;
            }
            if(key=="status"){Json(io,Status());return true;}
            if(key=="downloads"){Json(io,Packages());return true;}
            if(key=="publicacoes"){Json(io,Content().Posts.Where(x=>x.Visivel).OrderByDescending(x=>x.Data));return true;}
            if(key.StartsWith("ranking/",StringComparison.Ordinal)){
                var items=Rank(key.Substring(8));
                if(items==null)Fail(io,404,"Classificação indisponível.");else Json(io,items);return true;
            }
            if(!new[]{"painel","admin","progresso","operacao","indicacoes","carteira","seguranca","ofertas","senha","resetconta","metasconta","joiasconta","medalhas","extratozen","vippix","pedidospix","gestaopix","central"}.Contains(key)){Fail(io,404,"Página não encontrada.");return true;}
            var s=Session(headers);
            if(s==null){Fail(io,401,"Entre na sua conta.");return true;}
            if((key=="admin"||key=="operacao"||key=="gestaopix")&&!s.Admin){Fail(io,403,"Requer permissão administrativa.");return true;}
            if(key=="progresso"){Json(io,ProgressoConta(s));return true;}
            if(key=="operacao"){Json(io,OperacaoHard());return true;}
            if(key=="vippix"){Json(io,EstadoVipPix(s));return true;}
            if(key=="pedidospix"||key=="gestaopix"){
                if(!Allow("extrato-pix."+s.User,18,60)){Fail(io,429,"Aguarde antes de consultar novamente.");return true;}
                Json(io,ExtratoPix(s,key=="gestaopix"));return true;
            }
            if(key=="senha"){Json(io,SenhaDisponivel(s));return true;}
            if(key=="ofertas"){Json(io,OfertasConta(s));return true;}
            if(key=="central"){Json(io,ConsultaCentral(s));return true;}
            if(key=="resetconta"){Json(io,ResetConta(s));return true;}
            if(key=="metasconta"){Json(io,MetasConta(s));return true;}
            if(key=="joiasconta"){Json(io,JoiasConta(s));return true;}
            if(key=="medalhas"){Json(io,Medalhas(s));return true;}
            if(key=="extratozen"){Json(io,ExtratoZen(s));return true;}
            if(key=="seguranca"){Json(io,SegurancaConta(s));return true;}
            if(key=="carteira"){Json(io,CarteiraConta(s));return true;}
            if(key=="indicacoes"){Json(io,IndicacaoConta(s));return true;}
            Json(io,key=="admin"?Admin():Account(s));return true;
        }catch{Fail(io,503,"Consulta indisponível. Confira o serviço local.");return true;}
    }
    // O saldo e a ficha anteriores impedem debito duplicado por reenvio.
    const string DistribuirSql=@"
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET LOCK_TIMEOUT 4000;
BEGIN TRAN;
DECLARE @a bigint;
SELECT @a=a.AccountIndex FROM dbo.AccountCharacter a WITH(UPDLOCK,HOLDLOCK)
 JOIN dbo.MEMB_INFO m WITH(HOLDLOCK) ON m.memb___id=a.Id
 WHERE a.Id=@u AND m.bloc_code='0' AND m.AccountLevel IN(0,2,3)
 AND @id IN(a.CharacterIndex_1,a.CharacterIndex_2,a.CharacterIndex_3,a.CharacterIndex_4,a.CharacterIndex_5,
 a.CharacterIndex_6,a.CharacterIndex_7,a.CharacterIndex_8,a.CharacterIndex_9,a.CharacterIndex_10);
IF @@ROWCOUNT<>1 OR ISNULL(@a,0)<=0 THROW 52901,'Ficha indisponivel',1;
IF (SELECT COUNT(*) FROM dbo.MEMB_STAT WITH(UPDLOCK,HOLDLOCK) WHERE memb___id=@u)<>1
 OR NOT EXISTS(SELECT 1 FROM dbo.MEMB_STAT WITH(UPDLOCK,HOLDLOCK) WHERE memb___id=@u AND ConnectStat=0
 AND DisConnectTM<=DATEADD(minute,-2,GETDATE()))
 OR EXISTS(SELECT 1 FROM dbo.RestoreOffline WITH(UPDLOCK,HOLDLOCK) WHERE Account=@u)
 OR EXISTS(SELECT 1 FROM dbo.PersonalShopRenewalList WITH(UPDLOCK,HOLDLOCK)
 WHERE (Account=@u OR AccountIndex=@a) AND ISNULL(Status,1)<>0)
 THROW 52902,'Sessao ativa',1;
UPDATE dbo.[Character] SET Strength=Strength+@f,Dexterity=Dexterity+@d,Vitality=Vitality+@v,
 Energy=Energy+@e,Leadership=Leadership+@l,LevelUpPoint=LevelUpPoint-@total,Money=Money-@custo
 WHERE AccountID=@u AND CharacterIndex=@id AND CtlCode=0 AND Class=@classe AND Class<240
 AND (@l=0 OR Class BETWEEN 64 AND 79)
 AND LevelUpPoint=@livres AND Money=@zen AND LevelUpPoint>=@total AND Money>=@custo
 AND Strength=@f0 AND Dexterity=@d0 AND Vitality=@v0 AND Energy=@e0 AND Leadership=@l0
 AND Strength<=65000-@f AND Dexterity<=65000-@d AND Vitality<=65000-@v AND Energy<=65000-@e AND Leadership<=65000-@l;
IF @@ROWCOUNT<>1 THROW 52903,'Atualize a ficha',1;
COMMIT;";
    static void AplicarAtributos(Stream io,Sessao s,string[] vals){
        if(TestMode){Fail(io,403,"Alterações desativadas no laboratório.");return;}
        if(!Allow("atributos."+s.User,8,60)){Fail(io,429,"Aguarde um minuto.");return;}
        long id;
        int[] v=new int[13];
        if(vals.Length!=14||!long.TryParse(vals[0],NumberStyles.None,CultureInfo.InvariantCulture,out id)||id<=0){
            Fail(io,400,"Ficha inválida.");return;
        }
        string[] keys={"classe","livres","zen","f0","d0","v0","e0","l0","f","d","v","e","l"};
        for(int i=0;i<v.Length;i++){
            if(!int.TryParse(vals[i+1],NumberStyles.None,CultureInfo.InvariantCulture,out v[i])||v[i]<0||(i>=3&&v[i]>65000)){
                Fail(io,400,"Valor inválido.");return;
            }
        }
        var regras=(Dictionary<string,object>)VipLocal.RegrasPublicas(Root);
        var custos=(Dictionary<string,object>)regras["servicos"];
        if(!Convert.ToBoolean(regras["custosAtributosAtivos"])||
           Convert.ToInt32(custos["atributoBase"])!=10000||Convert.ToInt32(custos["atributoPonto"])!=10){
            Fail(io,409,"Custos não confirmados. Consulte a administração.");return;
        }
        int total=v.Skip(8).Sum(),custo=10000*v.Skip(8).Count(n=>n>0)+10*total;
        if(total<1||total>v[1]||custo>v[2]||v[0]>239||(v[12]>0&&v[0]/16!=4)){
            Fail(io,400,"Confira a classe, os pontos e o saldo de Zen.");return;
        }
        try{
            using(var db=Contas.Abrir())
            using(var cmd=new SqlCommand(DistribuirSql,db)){
                cmd.CommandTimeout=7;
                cmd.Parameters.Add("@u",SqlDbType.VarChar,10).Value=s.User;
                cmd.Parameters.Add("@id",SqlDbType.BigInt).Value=id;
                for(int i=0;i<v.Length;i++)cmd.Parameters.Add("@"+keys[i],SqlDbType.Int).Value=v[i];
                cmd.Parameters.Add("@total",SqlDbType.Int).Value=total;
                cmd.Parameters.Add("@custo",SqlDbType.Int).Value=custo;
                cmd.ExecuteNonQuery();
            }
        }catch(SqlException ex){
            Fail(io,409,ex.Number==52902?"Saia do jogo, feche loja e ataque offline e aguarde dois minutos.":
                "Atualize o painel e confira os saldos antes de tentar novamente.");return;
        }
        Json(io,new{ok=true,pontos=v[1]-total,zen=v[2]-custo});
    }
    static void HardPost(Stream io,string path,Dictionary<string,string> hdr){
        int length;
        if(!hdr.ContainsKey("Content-Length")||!int.TryParse(hdr["Content-Length"],out length)||length<1||length>12000||
            !hdr.ContainsKey("Content-Type")||hdr["Content-Type"].Split(';')[0]!="text/plain"){Fail(io,400,"Formato inválido.");return;}
        byte[] data=new byte[length];
        try{
            for(int i=0;i<length;){int n=io.Read(data,i,length-i);if(n<=0)return;i+=n;}
            var vals=new UTF8Encoding(false,true).GetString(data).Split('\n');
            var s=Session(hdr);
            if(path=="/api/entrar"){
                if(vals.Length!=3||!Regex.IsMatch(vals[0],@"\A[a-zA-Z0-9]{4,10}\z")||!Regex.IsMatch(vals[1],@"\A[a-zA-Z0-9]{6,10}\z")){Fail(io,400,"Confira os campos.");return;}
                if(!Allow("login",15,120)||!Allow("user."+vals[0].ToLowerInvariant(),5,60)){
                    Fail(io,429,"Muitas tentativas. Aguarde dois minutos.");return;
                }
                Sessao session;
                lock(CredenciaisSync){
                    var rows=Rows(@"SELECT TOP 2 memb___id usuario FROM dbo.MEMB_INFO WHERE memb___id=@u
                        AND memb__pwd COLLATE Latin1_General_BIN2=@p AND DATALENGTH(memb__pwd)=DATALENGTH(@p) AND bloc_code='0'",vals[0],vals[1]);
                    if(rows.Count!=1){Fail(io,401,"Não foi possível entrar.");return;}
                    session=new Sessao{User=(string)rows[0]["usuario"],Born=DateTime.UtcNow,Last=DateTime.UtcNow,Token=Token()};
                    lock(Sync){
                        if(vals[2].Length>0){
                            if(!Allow("elevacao",4,120)||!Elevate(session.User,vals[2])){Fail(io,403,"Autorização inválida ou vencida.");return;}
                            session.Admin=true;
                        }
                        if(s!=null)Sessions.Remove(s.Token);
                        Sessions.Add(session.Token,session);
                    }
                }
                Json(io,new{ok=true},200,session.Token);return;
            }
            if(path=="/api/sair"){
                if(s!=null)lock(Sync)Sessions.Remove(s.Token);
                Json(io,new{ok=true},200,"");return;
            }
            if(s==null){Fail(io,401,"Faça login novamente.");return;}
            if(path=="/api/atributos"){AplicarAtributos(io,s,vals);return;}
            if(path=="/api/central"){PedidoCentral(io,s,vals);return;}
            if(path=="/api/vippix"){VipPix(io,s,vals);return;}
            if(path=="/api/senha"){TrocarSenha(io,s,vals);return;}
            if(path=="/api/oferta"){Oferta(io,s,vals);return;}
            if(path=="/api/revogar"){RevogarOutras(io,s,vals);return;}
            if(path=="/api/convite"){RegistrarConvite(io,s,vals);return;}
            if(path!="/api/chamado"&&path!="/api/comentar"&&!s.Admin){Fail(io,403,"Restrito à administração.");return;}
            if(!Allow("form."+s.User,s.Admin?40:6,300)){Fail(io,429,"Aguarde antes de enviar de novo.");return;}
            if(vals.Any(x=>x.Any(char.IsControl))||vals.Length<3||vals.Length>5||vals.Any(x=>x.Length>3500)){Fail(io,400,"Verifique tamanho e formato.");return;}
            lock(Sync){
                if(!SessaoDaContaVigente(s,DateTime.UtcNow)){Fail(io,401,"Sessão encerrada.");return;}
                var db=Content();
                string date=DateTime.UtcNow.ToString("o"),before="",after="",id=vals[0];
                string text=vals[2].Trim();
                if(text.Length<3||vals[1].Length>100||vals[1].Trim().Length<2){Fail(io,400,"Preencha título e mensagem.");return;}
                if(path=="/api/chamado"){
                    if(!new[]{"Suporte","Bug","Denúncia","Financeiro"}.Contains(id)||vals.Length!=3){Fail(io,400,"Categoria inválida.");return;}
                    if(db.Tickets.Any(x=>x.Dono==s.User&&x.Texto==text&&x.Estado!="Encerrado")){Fail(io,409,"Esse chamado já existe.");return;}
                    db.Tickets.Add(new Ticket{Id=Guid.NewGuid().ToString("N"),Tipo=id,Data=date,Dono=s.User,Titulo=vals[1],Texto=text,Estado="Aberto"});
                    Save(db);Json(io,new{ok=true});return;
                }
                if((path=="/api/resposta"&&(vals.Length==3||vals.Length==4))||(path=="/api/comentar"&&vals.Length==4)){
                    bool equipe=path=="/api/resposta";
                    var t=db.Tickets.FirstOrDefault(x=>x.Id==id&&(equipe||x.Dono==s.User));
                    if(t==null){Fail(io,404,"Chamado indisponível.");return;}
                    if(t.Estado=="Encerrado"){Fail(io,409,"Chamado encerrado. Abra um novo se precisar.");return;}
                    if(equipe?!new[]{"Respondido","Encerrado"}.Contains(vals[1]):vals[1]!="mensagem"){
                        Fail(io,400,"Estado inválido.");return;
                    }
                    string versao=vals.Length==4?vals[3]:"0";
                    if(versao!=t.Mensagens.Count.ToString(CultureInfo.InvariantCulture)){
                        Fail(io,409,"Há outra mensagem no chamado. Atualize antes de responder.");return;
                    }
                    if(t.Mensagens.Count>=60&&!equipe){Fail(io,409,"Limite de mensagens atingido. Aguarde a equipe.");return;}
                    if(!equipe&&t.Mensagens.Any(m=>!m.Equipe&&m.Texto==text)){
                        Fail(io,409,"Essa mensagem já consta no chamado.");return;
                    }
                    if(t.Mensagens.Count==0&&!String.IsNullOrWhiteSpace(t.Resposta))
                        t.Mensagens.Add(new MensagemSuporte{Equipe=true,Data=t.Atualizado??t.Data,Texto=t.Resposta});
                    t.Mensagens.Add(new MensagemSuporte{Equipe=equipe,Data=date,Texto=text});
                    t.Atualizado=date;
                    if(!equipe){
                        t.Estado="Aberto";
                        Save(db);Json(io,new{ok=true});return;
                    }
                    before=t.Estado+" "+t.Resposta;
                    t.Estado=vals[1];t.Resposta=text;after=t.Estado+" "+text;
                }else if(path=="/api/publicar"&&vals.Length==5){
                    if(!new[]{"Wiki","Notícia","Manutenção","Atualização","Destaque","Comunicado","Perguntas frequentes"}.Contains(vals[3])||!new[]{"sim","nao"}.Contains(vals[4])){Fail(io,400,"Categoria inválida.");return;}
                    if(vals[3]=="Destaque"&&(vals[1].Length>70||text.Length>215)){
                        Fail(io,400,"O destaque aceita um título de até 70 caracteres e texto de até 215.");return;}
                    var post=db.Posts.FirstOrDefault(x=>x.Id==id);
                    if(id=="novo"){id=Guid.NewGuid().ToString("N");post=new Post{Id=id};db.Posts.Add(post);}
                    else if(post==null){Fail(io,404,"Publicação ausente.");return;}
                    else before=new JavaScriptSerializer().Serialize(post);
                    post.Data=date;post.Tipo=vals[3];post.Titulo=vals[1];post.Texto=text;post.Visivel=vals[4]=="sim";
                    after=new JavaScriptSerializer().Serialize(post);
                }else{Fail(io,400,"Ação indisponível.");return;}
                db.Audit.Add(new Alteracao{Quando=date,Operador=s.User,Acao=path,Id=id,Antes=before,Depois=after});
                Save(db);Json(io,new{ok=true});
            }
        }catch{Fail(io,503,"Operação não confirmada. Recarregue a página.");}finally{Array.Clear(data,0,data.Length);}
    }
}
public class Post {public string Id,Tipo,Data,Titulo,Texto;public bool Visivel;}
public class MensagemSuporte {public bool Equipe;public string Data,Texto;}
public class Ticket {
    public string Id,Tipo,Data,Dono,Titulo,Texto,Estado,Resposta,Atualizado;
    public List<MensagemSuporte> Mensagens=new List<MensagemSuporte>();
}
public class Alteracao {public string Quando,Operador,Acao,Id,Antes,Depois;}
public class PortalData {
    public List<Post> Posts=new List<Post>();
    public List<Ticket> Tickets=new List<Ticket>();
    public List<Alteracao> Audit=new List<Alteracao>();
}
