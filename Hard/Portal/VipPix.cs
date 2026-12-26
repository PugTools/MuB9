using System;
using System.Data;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text;
using System.Threading;
using System.Globalization;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

internal static partial class Portal {
    // Um pedido aberto por conta. O servidor só entrega a partir do GET autenticado do pagamento.
    sealed class ConfigPix {
        public string token {get;set;}
        public string recebedor {get;set;}
        public bool habilitado {get;set;}
    }
    sealed class PedidoPix {
        public string usuario, referencia, recebedor, pagamento, estado, criado, expira, plano;
        public int titular,nivel,dias,centavos;
        [ScriptIgnore] public string qr,copia;
    }
    sealed class OfertaPix { public string nome {get;set;} public int centavos {get;set;} }
    sealed class PoliticaPix {
        public OfertaPix[] vip {get;set;}
        public int diasVip {get;set;}
    }
    sealed class PagamentoMp {
        public long id {get;set;}
        public long collector_id {get;set;}
        public string status {get;set;}
        public string status_detail {get;set;}
        public string external_reference {get;set;}
        public string currency_id {get;set;}
        public string payment_method_id {get;set;}
        public decimal transaction_amount {get;set;}
        public decimal? transaction_amount_refunded {get;set;}
        public bool live_mode {get;set;}
        public string date_approved {get;set;}
        public PontoPix point_of_interaction {get;set;}
    }
    sealed class PontoPix {public DadosQr transaction_data {get;set;}}
    sealed class DadosQr { public string qr_code {get;set;} public string qr_code_base64 {get;set;} }
    sealed class PesquisaMp {public PagamentoMp[] results {get;set;}}
    static readonly object[] travasPix=Enumerable.Range(0,67).Select(i=>new object()).ToArray();
    static readonly string pastaPix=Path.Combine(DataDir,"Pix");
    static readonly CultureInfo invPix=CultureInfo.InvariantCulture;
    static readonly string[] emCursoPix={"criando","pendente","conferindo","aguardando","revisao"};
    static JavaScriptSerializer JsonPix(){return new JavaScriptSerializer{MaxJsonLength=1800000};}
    static string ChavePix(string usuario){
        using(var h=SHA256.Create())return BitConverter.ToString(h.ComputeHash(Encoding.ASCII.GetBytes(usuario.ToUpperInvariant()))).Replace("-","");
    }
    static object TravaPix(string chave){return travasPix[Convert.ToInt32(chave.Substring(0,4),16)%travasPix.Length];}
    static DateTime UtcPix(string valor){
        return DateTimeOffset.Parse(valor,invPix,DateTimeStyles.AssumeUniversal).UtcDateTime;
    }
    static PoliticaPix RegrasPix(){
        var r=JsonPix().Deserialize<PoliticaPix>(File.ReadAllText(Path.Combine(Hard,"regras.json")));
        if(r==null||r.diasVip!=30||r.vip==null||r.vip.Count(x=>x.nome=="Ouro"||x.nome=="Diamante")!=2||
          r.vip.Single(x=>x.nome=="Ouro").centavos!=5990||r.vip.Single(x=>x.nome=="Diamante").centavos!=14990)
            throw new InvalidDataException("Revisar preços autorizados.");
        return r;
    }
    static T LerPix<T>(string path) where T:class {
        var f=new FileInfo(path);
        if(!f.Exists)return null;
        if(f.Length<16||f.Length>32768||(f.Attributes&FileAttributes.ReparsePoint)!=0)throw new InvalidDataException();
        byte[] b=ProtectedData.Unprotect(File.ReadAllBytes(path),null,DataProtectionScope.CurrentUser);
        try{return JsonPix().Deserialize<T>(Encoding.UTF8.GetString(b));}
        finally{Array.Clear(b,0,b.Length);}
    }
    static ConfigPix ConfiguracaoPix(){
#if HOMOLOGACAO
        return new ConfigPix{recebedor="12345678",habilitado=true};
#else
        var c=LerPix<ConfigPix>(Path.Combine(DataDir,"mercadopago.dpapi"));
        if(c!=null&&(!Regex.IsMatch(c.token??"",@"\AAPP_USR-[A-Za-z0-9_-]{16,490}\z")||
            !Regex.IsMatch(c.recebedor??"",@"\A[1-9][0-9]{0,17}\z")))throw new InvalidDataException();
        return c;
#endif
    }
#if HOMOLOGACAO
    static readonly Dictionary<string,PedidoPix> pixFicticios=new Dictionary<string,PedidoPix>();
    static readonly Dictionary<string,PedidoPix> arquivoTestePix=new Dictionary<string,PedidoPix>();
    static long numeroTeste=100000;
#endif
    static PedidoPix ObterPix(string chave){
#if HOMOLOGACAO
        lock(pixFicticios){PedidoPix p;return pixFicticios.TryGetValue(chave,out p)?p:null;}
#else
        var p=LerPix<PedidoPix>(Path.Combine(pastaPix,chave+".pedido"));
        if(p!=null&&(!RegistroPixValido(p)||chave!=ChavePix(p.usuario)))throw new InvalidDataException();
        return p;
#endif
    }
    static void GuardarPix(PedidoPix p){
        if(!RegistroPixValido(p))throw new InvalidDataException();
        string chave=ChavePix(p.usuario);
#if HOMOLOGACAO
        lock(pixFicticios){
            PedidoPix anterior;
            if(pixFicticios.TryGetValue(chave,out anterior)&&anterior.referencia!=p.referencia){
                if(anterior.titular!=p.titular||emCursoPix.Contains(anterior.estado))throw new InvalidOperationException();
                arquivoTestePix[anterior.referencia]=anterior;
            }
            pixFicticios[chave]=p;
        }
#else
        Directory.CreateDirectory(pastaPix);
        if((File.GetAttributes(pastaPix)&FileAttributes.ReparsePoint)!=0)throw new InvalidDataException();
        var arquivo=Path.Combine(pastaPix,chave+".pedido");
        bool existe=File.Exists(arquivo);
        if(existe){
            var anterior=ObterPix(chave);
            if(anterior.titular!=p.titular)throw new InvalidOperationException();
            if(anterior.referencia!=p.referencia){
                if(emCursoPix.Contains(anterior.estado))throw new InvalidOperationException();
                string destino=Path.Combine(pastaPix,chave+"-"+anterior.referencia+".encerrado");
                if(File.Exists(destino)){
                    var salvo=LerPix<PedidoPix>(destino);
                    if(!RegistroPixValido(salvo)||JsonPix().Serialize(salvo)!=JsonPix().Serialize(anterior))throw new InvalidDataException();
                }else File.Copy(arquivo,destino,false);
            }
        }
        string tmp=arquivo+"."+Guid.NewGuid().ToString("N")+".tmp";
        var b=ProtectedData.Protect(Encoding.UTF8.GetBytes(JsonPix().Serialize(p)),null,DataProtectionScope.CurrentUser);
        bool criado=false;
        try{
            using(var f=new FileStream(tmp,FileMode.CreateNew,FileAccess.Write,FileShare.None)){
                criado=true;
                f.Write(b,0,b.Length);f.Flush(true);
            }
            if(existe)File.Replace(tmp,arquivo,null);else File.Move(tmp,arquivo);
            criado=false;
        }finally{
            if(criado)File.Delete(tmp);
        }
#endif
    }
    static bool CpfPix(string cpf){
        if(!Regex.IsMatch(cpf,@"\A[0-9]{11}\z")||cpf.Distinct().Count()<2)return false;
        for(int i=9;i<11;i++){
            int soma=0;
            for(int j=0;j<i;j++)soma+=(cpf[j]-'0')*(i+1-j);
            int digito=(soma*10)%11;
            if(cpf[i]-'0'!=digito%10)return false;
        }
        return true;
    }
#if !HOMOLOGACAO
    static readonly HttpClient clienteMp=new HttpClient(new HttpClientHandler{
        AllowAutoRedirect=false, UseCookies=false,UseDefaultCredentials=false
    }){Timeout=TimeSpan.FromSeconds(12),MaxResponseContentBufferSize=1600000};
    static T EnviarMp<T>(ConfigPix c,string caminho,PedidoPix p=null,string email=null,string cpf=null){
        using(var req=new HttpRequestMessage(p==null?HttpMethod.Get:HttpMethod.Post,"https://api.mercadopago.com/v1/payments"+caminho)){
            req.Headers.Authorization=new AuthenticationHeaderValue("Bearer",c.token);
            if(p!=null){
                req.Headers.Add("X-Idempotency-Key",p.referencia);
                var conteudo=new {
                    transaction_amount=p.centavos/100m,description="MU B9 VIP "+p.plano+" 30 dias",
                    payment_method_id="pix",external_reference=p.referencia,date_of_expiration=p.expira,
                    payer=new {email=email,identification=new {type="CPF",number=cpf}}
                };
                req.Content=new StringContent(JsonPix().Serialize(conteudo),Encoding.UTF8,"application/json");
            }
            using(var resp=clienteMp.SendAsync(req).GetAwaiter().GetResult()){
                if(!resp.IsSuccessStatusCode)throw new IOException("Consulta MP indisponível");
                return JsonPix().Deserialize<T>(resp.Content.ReadAsStringAsync().GetAwaiter().GetResult());
            }
        }
    }
#endif
    static string EstadoPagamento(PedidoPix p,PagamentoMp m) {
        if(m==null||!m.live_mode||m.id<=0||m.collector_id.ToString(invPix)!=p.recebedor||
           m.id.ToString(invPix)!=p.pagamento||m.external_reference!=p.referencia||m.currency_id!="BRL"||
           m.transaction_amount!=p.centavos/100m||m.payment_method_id!="pix"||m.transaction_amount_refunded!=0)
            return "revisao";
        if(m.status=="cancelled"||m.status=="rejected")return "cancelado";
        if(m.status=="in_process"||m.status=="authorized")return "conferindo";
        if(m.status=="pending")return DateTime.UtcNow>=UtcPix(p.expira)?"conferindo":"pendente";
        if(m.status!="approved"||m.status_detail!="accredited"||String.IsNullOrEmpty(m.date_approved))return "revisao";
        var res=EntregarCompraVip(p.usuario,p.titular,p.nivel,p.dias,p.pagamento,UtcPix(p.criado),UtcPix(p.expira),UtcPix(m.date_approved));
        return res=="ocupada"?"aguardando":res=="entregue"?res:"revisao";
    }
    static void AtualizarPix(PedidoPix p,ConfigPix c,bool novo,string email,string cpf){
        if(c==null||c.recebedor!=p.recebedor||!emCursoPix.Contains(p.estado)||p.estado=="revisao")return;
        PagamentoMp m;
#if HOMOLOGACAO
        if(novo)p.pagamento=Interlocked.Increment(ref numeroTeste).ToString(invPix);
        m=new PagamentoMp{live_mode=true,id=long.Parse(p.pagamento),collector_id=12345678,
          currency_id="BRL",transaction_amount=p.centavos/100m,payment_method_id="pix",transaction_amount_refunded=0m,
          external_reference=p.referencia,status=novo?"pending":"approved",status_detail="accredited",date_approved=DateTime.UtcNow.ToString("o")};
        var vencido=JsonPix().Deserialize<PedidoPix>(JsonPix().Serialize(p));
        vencido.expira=DateTime.UtcNow.AddMinutes(-1).ToString("o");
        var espera=JsonPix().Deserialize<PagamentoMp>(JsonPix().Serialize(m));
        espera.status="pending";
        if(EstadoPagamento(vencido,espera)!="conferindo"||!emCursoPix.Contains("conferindo"))throw new InvalidDataException();
        espera.status="in_process";
        if(EstadoPagamento(p,espera)!="conferindo")throw new InvalidDataException();
        espera.status="cancelled";
        if(EstadoPagamento(vencido,espera)!="cancelado")throw new InvalidDataException();
        foreach(string campo in new[]{"valor","moeda","conta","estorno","referencia","teste"}){
            var falha=JsonPix().Deserialize<PagamentoMp>(JsonPix().Serialize(m));
            if(campo=="valor")falha.transaction_amount++;
            if(campo=="moeda")falha.currency_id="USD";
            if(campo=="conta")falha.collector_id++;
            if(campo=="estorno")falha.transaction_amount_refunded=0.01m;
            if(campo=="referencia")falha.external_reference="outra";
            if(campo=="teste")falha.live_mode=false;
            if(EstadoPagamento(p,falha)!="revisao")throw new InvalidDataException();
        }
#else
        if(novo){
            var registro=EnviarMp<PagamentoMp>(c,"",p,email,cpf);
            if(registro==null||registro.id<=0)return;
            p.pagamento=registro.id.ToString(invPix);
            GuardarPix(p);
        }
        if(String.IsNullOrEmpty(p.pagamento)){
            var busca=EnviarMp<PesquisaMp>(c,"/search?external_reference="+Uri.EscapeDataString(p.referencia));
            if(busca==null||busca.results==null)return;
            if(busca.results.Length==0){
                if(DateTime.UtcNow>UtcPix(p.expira).AddMinutes(10)){p.estado="expirado";GuardarPix(p);}
                return;
            }
            if(busca.results.Length!=1||busca.results[0].id<=0){
                p.estado="revisao";GuardarPix(p);return;
            }
            p.pagamento=busca.results[0].id.ToString(invPix);
            GuardarPix(p);
        }
        m=EnviarMp<PagamentoMp>(c,"/"+p.pagamento);
#endif
        string anterior=p.estado;
        p.estado=EstadoPagamento(p,m);
        if(p.estado!=anterior)GuardarPix(p);
        if(p.estado=="pendente"&&m.point_of_interaction!=null){
            var d=m.point_of_interaction.transaction_data;
            if(d!=null&&!String.IsNullOrEmpty(d.qr_code)&&d.qr_code.Length<4096&&!d.qr_code.Any(char.IsControl)){
                p.copia=d.qr_code;
                if(!String.IsNullOrEmpty(d.qr_code_base64)&&d.qr_code_base64.Length<900000&&
                    (d.qr_code_base64.StartsWith("iVBORw0KGgo",StringComparison.Ordinal)||d.qr_code_base64.StartsWith("/9j/",StringComparison.Ordinal)))
                    p.qr=d.qr_code_base64;
            }
        }
    }
    static object DescreverPix(ConfigPix c,PedidoPix p,string aviso=null){
        var r=RegrasPix();
        var ativo=c!=null&&c.habilitado;
        return new {ativo,teste=TestMode,dias=r.diasVip,
            planos=r.vip.Where(x=>x.nome=="Ouro"||x.nome=="Diamante").Select(x=>new{x.nome,x.centavos}).ToArray(),
            chave=p==null?"inicio":p.referencia,mensagem=aviso,
            pedido=p==null?null:new{p.plano,p.referencia,p.centavos,p.estado,p.expira,p.qr,p.copia}};
    }
    static int IdentidadePix(Sessao s){
#if HOMOLOGACAO
        lock(TravaEntregaVip)return SimularTitularVip(s.User).Id;
#else
        var pessoas=Rows("SELECT TOP 2 memb_guid codigo FROM dbo.MEMB_INFO WHERE memb___id=@u AND bloc_code='0'",s.User);
        if(pessoas.Count!=1)throw new InvalidOperationException("Conta indisponível.");
        int id=Convert.ToInt32(pessoas[0]["codigo"]);
        if(id<=0)throw new InvalidDataException();
        return id;
#endif
    }
    static PedidoPix PedidoDaConta(Sessao s,string chave){
        var p=ObterPix(chave);
        if(p!=null&&(p.titular!=IdentidadePix(s)||!String.Equals(s.User,p.usuario,StringComparison.OrdinalIgnoreCase)))
            throw new InvalidOperationException("Revisar o vínculo do pedido.");
        return p;
    }
    static bool RegistroPixValido(PedidoPix p){
        return p!=null&&PedidoVipPermitido(p.usuario,p.nivel,p.dias)&&p.dias==30&&p.titular>0&&
            ((p.plano=="Ouro"&&p.nivel==2&&p.centavos==5990)||(p.plano=="Diamante"&&p.nivel==3&&p.centavos==14990))&&
            Regex.IsMatch(p.referencia??"",@"\Ab9-[a-f0-9]{32}\z")&&
            Regex.IsMatch(p.recebedor??"",@"\A[1-9][0-9]{0,17}\z")&&
            (String.IsNullOrEmpty(p.pagamento)||Regex.IsMatch(p.pagamento,@"\A[1-9][0-9]{0,18}\z"))&&
            (emCursoPix.Contains(p.estado)||p.estado=="entregue"||p.estado=="cancelado"||p.estado=="expirado")&&
            UtcPix(p.expira)>UtcPix(p.criado);
    }
    // A tela consulta o registro local. Não há POST de reprocessamento nem concessão manual.
    static object ExtratoPix(Sessao s,bool geral){
        if(geral&&!s.Admin)throw new InvalidOperationException();
        int id=geral?0:IdentidadePix(s), limite=geral?200:50;
        string k=geral?null:ChavePix(s.User);
        var itens=new List<PedidoPix>();
        int erros=0;
        bool mais=false;
#if HOMOLOGACAO
        lock(pixFicticios){
            foreach(var p in pixFicticios.Values.Concat(arquivoTestePix.Values)){
                if(!RegistroPixValido(p)){erros++;continue;}
                if(geral||(p.titular==id&&ChavePix(p.usuario)==k))
                    itens.Add(JsonPix().Deserialize<PedidoPix>(JsonPix().Serialize(p)));
            }
        }
#else
        if(Directory.Exists(pastaPix)){
            var dir=new DirectoryInfo(pastaPix);
            if((dir.Attributes&FileAttributes.ReparsePoint)!=0)throw new InvalidDataException();
            var arquivos=dir.EnumerateFiles(geral?"*.pedido":k+".pedido")
               .Concat(dir.EnumerateFiles(geral?"*.encerrado":k+"-*.encerrado"))
               .OrderByDescending(f=>f.LastWriteTimeUtc).Take(limite+1).ToArray();
            mais=arquivos.Length>limite;
            foreach(var f in arquivos){
                try{
                    var p=LerPix<PedidoPix>(f.FullName);
                    if(!RegistroPixValido(p)){erros++;continue;}
                    var prefixo=ChavePix(p.usuario);
                    if(f.Name!=prefixo+".pedido"&&f.Name!=prefixo+"-"+p.referencia+".encerrado"&&f.Name!=p.referencia+".encerrado"){
                        erros++;continue;
                    }
                    if(geral||(p.titular==id&&prefixo==k&&String.Equals(s.User,p.usuario,StringComparison.OrdinalIgnoreCase)))itens.Add(p);
                }catch(Exception){erros++;}
            }
        }
#endif
        var lista=itens.GroupBy(p=>p.referencia).Select(g=>g.First()).OrderByDescending(p=>UtcPix(p.criado)).ToList();
        mais=mais||lista.Count>limite;
        var recorte=lista.Take(limite).ToArray();
        bool? ativo=null;
        try{var c=ConfiguracaoPix();ativo=c!=null&&c.habilitado;}catch(Exception){erros++;}
        return new {teste=TestMode,ativo,limite,mais,erros,
            data=DateTime.UtcNow.ToString("o"),entregues=recorte.Count(p=>p.estado=="entregue"),
            valorEntregue=recorte.Where(p=>p.estado=="entregue").Sum(p=>(long)p.centavos),
            pendentes=recorte.Count(p=>emCursoPix.Contains(p.estado)&&p.estado!="revisao"),
            revisoes=recorte.Count(p=>p.estado=="revisao"),
            pedidos=recorte.Select(p=>new {p.referencia,p.criado,p.expira,p.plano,p.dias,p.centavos,p.estado}).ToArray()};
    }
    static object EstadoVipPix(Sessao s){
        string k=ChavePix(s.User);
        lock(TravaPix(k))return DescreverPix(ConfiguracaoPix(),PedidoDaConta(s,k));
    }
    static void VipPix(Stream io,Sessao s,string[] v){
        if(v.Any(x=>x.Length>254||x.Any(char.IsControl))||!(v.Length==1&&v[0]=="consultar"||v.Length==6&&v[0]=="criar")){
            Fail(io,400,"Formato inválido.");return;
        }
        bool novo=v[0]=="criar";
        string k=ChavePix(s.User);
        if(!Allow("pix"+k+(novo?"novo":"ler"),novo?6:18,60)){Fail(io,429,"Aguarde antes de atualizar.");return;}
        lock(TravaPix(k)){
            var p=PedidoDaConta(s,k);
            var c=ConfiguracaoPix();
            if(novo){
                if(c==null||!c.habilitado){Fail(io,403,"O Pix ainda não foi habilitado.");return;}
                if(v[5]!=(p==null?"inicio":p.referencia)||p!=null&&emCursoPix.Contains(p.estado)){
                    Fail(io,409,"Existe um pedido mais recente. Atualize antes de continuar.");return;
                }
                var r=RegrasPix();
                var oferta=r.vip.SingleOrDefault(x=>x.nome==v[1]&&(x.nome=="Ouro"||x.nome=="Diamante"));
                if(oferta==null||oferta.centavos.ToString(invPix)!=v[4]){Fail(io,400,"Confira o valor do plano.");return;}
                bool dados=TestMode?v[2]=="simulacao@example.invalid"&&v[3]=="SIMULACAO":
                  Regex.IsMatch(v[2],@"\A[^\s@]+@[^\s@]+\.[^\s@]+\z")&&CpfPix(v[3]);
                if(!dados){Fail(io,400,"Confira o e-mail e o CPF.");return;}
                int nivel=oferta.nome=="Ouro"?2:3,titular;
                try{titular=ConferirCompraVip(s,nivel,r.diasVip);}
                catch(InvalidOperationException){Fail(io,409,"Saia do jogo e encerre loja e ataque offline. Confira também se o plano atual permite essa troca.");return;}
                var agora=DateTime.UtcNow;
                p=new PedidoPix{referencia="b9-"+Guid.NewGuid().ToString("N"),usuario=s.User,titular=titular,recebedor=c.recebedor,
                  plano=oferta.nome,nivel=nivel,dias=r.diasVip,centavos=oferta.centavos,criado=agora.ToString("o"),
                  expira=agora.AddMinutes(45).ToString("yyyy-MM-dd'T'HH:mm:ss.fff'+00:00'",invPix),estado="criando"};
                GuardarPix(p);
            }
            if(p!=null&&c==null){Fail(io,503,"Recebedor indisponível. Contate o administrador.");return;}
            try{
                if(p!=null)AtualizarPix(p,c,novo,novo?v[2]:null,novo?v[3]:null);
            }catch{
                if(TestMode)throw;
                Json(io,DescreverPix(c,ObterPix(k),"A confirmação está pendente. Atualize o pedido antes de pagar ou gerar outro código."));return;
            }
            Json(io,DescreverPix(c,p));
        }
    }
    static Timer relogioPix;
    static int reconciliando;
    static volatile bool manterPortalPix;
    static void IniciarVipPix(){
        if(TestMode)return;
        ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
        relogioPix=new Timer(ConferirPendenciasPix,null,5000,45000);
    }
    static void ConferirPendenciasPix(object ignorado){
        if(Interlocked.Exchange(ref reconciliando,1)!=0)return;
        try{
            var c=ConfiguracaoPix();
            if(c==null){manterPortalPix=false;return;}
            bool manter=c.habilitado;
            if(!Directory.Exists(pastaPix)){manterPortalPix=manter;return;}
            foreach(string caminho in Directory.EnumerateFiles(pastaPix,"*.pedido")){
                if(Exit)return;
                string k=Path.GetFileNameWithoutExtension(caminho);
                if(!Regex.IsMatch(k,@"\A[0-9A-F]{64}\z"))continue;
                object trava=TravaPix(k);
                if(!Monitor.TryEnter(trava)){manter=true;continue;}
                try{
                    var p=ObterPix(k);
                    if(p!=null&&emCursoPix.Contains(p.estado)&&p.estado!="revisao"&&c.recebedor==p.recebedor){
                        manter=true;
                        AtualizarPix(p,c,false,null,null);
                    }
                }catch(Exception){/* O pedido persiste para consulta posterior. */}
                finally{Monitor.Exit(trava);}
            }
            manterPortalPix=manter;
        }catch(Exception){/* Não registrar dados do pagador nem respostas da API. */}
        finally{Interlocked.Exchange(ref reconciliando,0);}
    }
}
