using System;
using System.Collections.Generic;
using System.IO;
using System.Globalization;
using System.Data;
using System.Data.SqlClient;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

internal static partial class Portal {
    // Chamado exclusivamente pelo fluxo local após validar o pedido e o pagamento com o provedor.
    // Não é uma rota HTTP. O navegador não decide o titular, a duração nem o plano.
    sealed class EstadoVipEntrega {
        internal int Id, Nivel;
        internal bool Ocupada;
        internal DateTime Fim, Agora;
        internal string Acao(int destino) {
            if(Nivel==1 || Nivel<0 || Nivel>3)throw new InvalidOperationException("Faixa reservada.");
            if(Nivel==0 || Agora>Fim)return "Ativação";
            if(Nivel>destino)throw new InvalidOperationException("Aguarde o vencimento do plano atual para descer de categoria.");
            return Nivel==destino?"Renovação":"Upgrade";
        }
        internal DateTime Calcular(int destino,int dias,out int segundos) {
            string acao=Acao(destino);
            DateTime fim=(acao=="Ativação"?Agora:Fim).AddDays(dias);
            if(fim>=new DateTime(2079,6,6,23,59,0))throw new InvalidOperationException("Validade fora da faixa do servidor.");
            segundos=(acao=="Upgrade")?checked((int)Math.Ceiling((fim-Agora).TotalSeconds)):checked(dias*86400);
            return fim;
        }
    }
    static bool PedidoVipPermitido(string usuario,int nivel,int dias){
        return !String.IsNullOrEmpty(usuario)&&Regex.IsMatch(usuario,@"\A[A-Za-z0-9]{4,10}\z")
            &&(nivel==2||nivel==3)&&(dias==1||dias==7||dias==30);
    }
    static readonly object TravaEntregaVip=new object();
    static int ConferirCompraVip(Sessao s,int nivel,int dias){
        lock(Sync){
            if(!SessaoDaContaVigente(s,DateTime.UtcNow)||!PedidoVipPermitido(s.User,nivel,dias))
                throw new InvalidOperationException("Conta ou oferta inválida.");
        }
        EstadoVipEntrega estado;
#if HOMOLOGACAO
        lock(TravaEntregaVip){estado=SimularTitularVip(s.User);}
#else
        VipLocal.Conferir(Root);
        using(var cn=Contas.Abrir())
        using(var cmd=cn.CreateCommand()){
            cmd.CommandTimeout=6;
            estado=LerTitularVip(cmd,s.User,false);
        }
        if(PendenteVip(PastaTitularVip(estado.Id)))throw new InvalidOperationException("Existe uma concessão pendente de revisão.");
#endif
        if(estado.Ocupada)throw new InvalidOperationException("Desconecte a conta e encerre a loja ou o ataque offline.");
        int segundos;
        estado.Calcular(nivel,dias,out segundos);
        return estado.Id;
    }

    // Um pedido pode ser reconsultado depois de expirar, desde que tenha sido aprovado na janela.
    // O login canônico e o identificador vêm do registro protegido criado antes de abrir o Pix.
    static string EntregarCompraVip(string usuario,int titular,int nivel,int dias,string pagamento,
            DateTime criadaUtc,DateTime venceUtc,DateTime aprovadaUtc) {
        if(!PedidoVipPermitido(usuario,nivel,dias)||titular<=0||String.IsNullOrEmpty(pagamento)
                ||!Regex.IsMatch(pagamento,@"\A[1-9][0-9]{0,23}\z")
                ||criadaUtc.Kind!=DateTimeKind.Utc||venceUtc.Kind!=DateTimeKind.Utc||aprovadaUtc.Kind!=DateTimeKind.Utc
                ||criadaUtc.Year<2020||venceUtc<=criadaUtc||venceUtc-criadaUtc>TimeSpan.FromDays(1)
                ||aprovadaUtc<criadaUtc.AddMinutes(-2)||aprovadaUtc>venceUtc||aprovadaUtc>DateTime.UtcNow.AddMinutes(2))
            return "invalida";
        lock(TravaEntregaVip){
            try{
#if HOMOLOGACAO
                return SimularEntregaVip(usuario,titular,nivel,dias,pagamento);
#else
                return GravarEntregaVip(usuario,titular,nivel,dias,pagamento,aprovadaUtc);
#endif
            }catch(Exception){return "revisao";}
        }
    }
#if HOMOLOGACAO
    // Sem SQL, recibos em disco, cobranças ou integração externa.
    static readonly Dictionary<string,EstadoVipEntrega> titularTesteVip=new Dictionary<string,EstadoVipEntrega>(StringComparer.OrdinalIgnoreCase);
    static readonly Dictionary<string,string> pagamentosTesteVip=new Dictionary<string,string>();
    static EstadoVipEntrega SimularTitularVip(string login) {
        EstadoVipEntrega e;
        if(!titularTesteVip.TryGetValue(login,out e)){
            int id;
            using(var h=SHA256.Create()) id=BitConverter.ToInt32(h.ComputeHash(Encoding.ASCII.GetBytes(login.ToUpperInvariant())),0)&Int32.MaxValue;
            e=new EstadoVipEntrega{Id=id==0?1:id,Nivel=0,Fim=DateTime.MinValue,Ocupada=false};
            titularTesteVip.Add(login,e);
        }
        e.Agora=DateTime.UtcNow;
        return e;
    }
    static string SimularEntregaVip(string usuario,int titular,int nivel,int dias,string pagamento) {
        EstadoVipEntrega e=SimularTitularVip(usuario);
        if(titular!=e.Id)return "invalida";
        string vinculo=usuario.ToUpperInvariant()+"|"+titular+"|"+nivel+"|"+dias,anterior;
        if(pagamentosTesteVip.TryGetValue(pagamento,out anterior))return anterior==vinculo?"entregue":"invalida";
        if(e.Ocupada)return "ocupada";
        int segundos;
        e.Fim=e.Calcular(nivel,dias,out segundos);
        e.Nivel=nivel;
        pagamentosTesteVip.Add(pagamento,vinculo);
        return "entregue";
    }
#else
    const string RotinasVip=@"SELECT COUNT(*) FROM sys.procedures WHERE (object_id=OBJECT_ID('dbo.WZ_GetAccountLevel') AND HASHBYTES('SHA2_256',OBJECT_DEFINITION(object_id))=0x3381059613F55FBA093CAB95D7D7E4E72AD0BC77EBE4EABBDA5BF3691379509A) OR (object_id=OBJECT_ID('dbo.WZ_SetAccountLevel') AND HASHBYTES('SHA2_256',OBJECT_DEFINITION(object_id))=0xDF29EE37D18CE054767CADF6B775A6849EF6C525F0D161F4A0891D4D18D592B0)";
    static EstadoVipEntrega LerTitularVip(SqlCommand cmd,string usuario,bool bloquear) {
        cmd.Parameters.Clear();
        cmd.CommandText=RotinasVip;
        if((int)cmd.ExecuteScalar()!=2)throw new InvalidOperationException("Procedimentos de VIP não reconhecidos.");
        cmd.Parameters.Add("@conta",SqlDbType.VarChar,10).Value=usuario;
        string trava=bloquear?"WITH (UPDLOCK,HOLDLOCK)":"";
        cmd.CommandText=@"SELECT a.memb_guid,a.AccountLevel,a.AccountExpireDate,GETDATE(),
            CASE WHEN EXISTS(SELECT 1 FROM dbo.MEMB_STAT m "+trava+@" WHERE m.memb___id=@conta AND (m.ConnectStat IS NULL OR m.ConnectStat<>0))
             OR EXISTS(SELECT 1 FROM dbo.RestoreOffline o "+trava+@" WHERE o.[Account]=@conta)
             OR EXISTS(SELECT 1 FROM dbo.PersonalShopRenewalList l "+trava+@" WHERE l.[Account]=@conta AND (l.[Status] IS NULL OR l.[Status]<>0))
            THEN 1 ELSE 0 END,
            CASE WHEN a.bloc_code='0' AND a.ctl1_code='0' THEN 1 ELSE 0 END
            FROM dbo.MEMB_INFO a "+trava+" WHERE a.memb___id=@conta";
        using(var r=cmd.ExecuteReader()){
            if(!r.Read()||r.GetInt32(5)!=1)throw new InvalidOperationException("Conta comum ativa não localizada.");
            var e=new EstadoVipEntrega{Id=r.GetInt32(0),Nivel=r.GetInt32(1),Fim=r.GetDateTime(2),Agora=r.GetDateTime(3),Ocupada=r.GetInt32(4)!=0};
            if(r.Read()||e.Id<=0)throw new InvalidOperationException("Login ambíguo.");
            return e;
        }
    }

    // Os mesmos recibos protegidos do gerenciador permitem consultar o histórico no portal.
    sealed class ReciboVipPix {
        public ReciboVipPix(){}
        public int id, nivel, dias;
        public string usuario, referencia, acao, estado, quando, antes, anterior, plano, validade, aprovacao;
    }
    static string PastaTitularVip(int id){
        return Path.Combine(DataDir,"Vip",id.ToString(CultureInfo.InvariantCulture));
    }
    static bool PendenteVip(string dir){
        if(!Directory.Exists(dir))return false;
        if((File.GetAttributes(dir)&FileAttributes.ReparsePoint)!=0)throw new InvalidDataException();
        foreach(string f in Directory.EnumerateFiles(dir,"*.reserva"))
            if(!File.Exists(f+".ok"))return true;
        return false;
    }
    static void SalvarVipPix(string caminho,ReciboVipPix dados) {
        var texto=new JavaScriptSerializer().Serialize(dados);
        byte[] buf=ProtectedData.Protect(Encoding.UTF8.GetBytes(texto),null,DataProtectionScope.CurrentUser);
        using(var s=new FileStream(caminho,FileMode.CreateNew,FileAccess.Write,FileShare.None)){
            s.Write(buf,0,buf.Length);
            s.Flush(true);
        }
    }
    static ReciboVipPix AbrirReciboVipPix(string caminho) {
        var f=new FileInfo(caminho);
        if(f.Length<1||f.Length>32768||(f.Attributes&FileAttributes.ReparsePoint)!=0)throw new InvalidDataException();
        byte[] buf=ProtectedData.Unprotect(File.ReadAllBytes(caminho),null,DataProtectionScope.CurrentUser);
        return new JavaScriptSerializer().Deserialize<ReciboVipPix>(Encoding.UTF8.GetString(buf));
    }
    static bool MesmoPagamentoVip(ReciboVipPix r,string usuario,int titular,int nivel,int dias,string referencia){
        return r!=null&&r.id==titular&&r.nivel==nivel&&r.dias==dias&&r.referencia==referencia&&
            String.Equals(r.usuario,usuario,StringComparison.OrdinalIgnoreCase);
    }
    static string GravarEntregaVip(string usuario,int titular,int nivel,int dias,string pagamento,DateTime aprovada) {
        string referencia="mp-"+pagamento;
        string global=Path.Combine(DataDir,"Vip","Pagamentos",referencia+".reserva");
        string dir=PastaTitularVip(titular);
        string op=Path.Combine(dir,"op-"+referencia+".reserva");
        // Uma reserva global impede usar o mesmo pagamento em outra conta, inclusive entre processos.
        // Se a confirmação local faltar após uma queda, não reaplicar por tentativa.
        if(File.Exists(global)){
            if(!MesmoPagamentoVip(AbrirReciboVipPix(global),usuario,titular,nivel,dias,referencia))return "invalida";
            if(!File.Exists(op+".ok"))return "revisao";
            var final=AbrirReciboVipPix(op+".ok");
            return MesmoPagamentoVip(final,usuario,titular,nivel,dias,referencia)&&final.estado=="confirmado"?"entregue":"revisao";
        }
        string[] nomes=VipLocal.Conferir(Root);
        using(var cn=Contas.Abrir())
        using(var tr=cn.BeginTransaction(IsolationLevel.Serializable))
        using(var cmd=new SqlCommand("",cn,tr)){
            cmd.CommandTimeout=6;
            var a=LerTitularVip(cmd,usuario,true);
            if(a.Id!=titular)return "invalida";
            if(a.Ocupada)return "ocupada";
            if(PendenteVip(dir)||File.Exists(op)||File.Exists(op+".ok"))return "revisao";
            int seg;
            DateTime alvo=a.Calcular(nivel,dias,out seg);
            var r=new ReciboVipPix{id=titular,usuario=usuario,referencia=referencia,acao=a.Acao(nivel),
                estado="reservado",quando=a.Agora.ToString("s"),antes=nomes[a.Nivel],anterior=a.Fim.ToString("s"),
                plano=nomes[nivel],nivel=nivel,dias=dias,validade=alvo.ToString("s"),aprovacao=aprovada.ToString("o")};
            Directory.CreateDirectory(dir);
            Directory.CreateDirectory(Path.GetDirectoryName(global));
            SalvarVipPix(global,r);
            SalvarVipPix(op,r);
            cmd.Parameters.Add("@nivel",SqlDbType.Int).Value=nivel;
            cmd.Parameters.Add("@seg",SqlDbType.Int).Value=seg;
            cmd.CommandText="EXEC dbo.WZ_GetAccountLevel @account=@conta; EXEC dbo.WZ_SetAccountLevel @Account=@conta,@AccountLevel=@nivel,@AccountExpireTime=@seg;";
            cmd.ExecuteNonQuery();
            var b=LerTitularVip(cmd,usuario,true);
            if(b.Id!=a.Id||b.Nivel!=nivel||b.Ocupada||Math.Abs((b.Fim-alvo).TotalSeconds)>40)
                throw new InvalidDataException();
            tr.Commit();
            r.validade=b.Fim.ToString("s");
            r.estado="confirmado";
            SalvarVipPix(Path.Combine(dir,a.Agora.ToString("yyyyMMddHHmmssfff")+"-"+referencia+".confirmado"),r);
            SalvarVipPix(op+".ok",r);
            return "entregue";
        }
    }
#endif
}
