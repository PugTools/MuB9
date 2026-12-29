using System;
using System.IO;
using System.Linq;
using System.Net;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.ServiceProcess;
using System.Collections.Generic;
using System.Security.Cryptography;
using System.Diagnostics;

// Fronteira publica do portal. Somente Caddy e PortalHard sao vizinhos deste processo.
// Nenhuma credencial SQL nem token da administracao entra na interface de jogadores.
sealed class Jogadores : ServiceBase {
    const string Origin="https://3.136.153.127";
    const string Cookie="__Host-B9";
    static readonly string Dir=AppDomain.CurrentDomain.BaseDirectory;
    static readonly string Instance=@"C:\MuB9\PortalLocal\instancia-hard.txt";
    static readonly UTF8Encoding Utf=new UTF8Encoding(false,true);
    static readonly HashSet<string> Public=new HashSet<string>(
       "status publicacoes mercado itens campanhas regras missoes classes comandos atlas chaos taxas agenda".Split(' '));
    static readonly HashSet<string> Private=new HashSet<string>(
       "painel progresso indicacoes carteira seguranca ofertas senha resetconta metasconta joiasconta medalhas extratozen central vippix pedidospix".Split(' '));
    static readonly HashSet<string> Post=new HashSet<string>(
       "entrar sair senha atributos central oferta revogar convite chamado comentar".Split(' '));
    static readonly Regex Ranking=new Regex(@"\Aranking/(nivel|resets|xp|pk|gens|duelo|castelo|blood|devil|chaos|illusion|labirinto|bombas|desafios|guild|pve|xpcaca)(/(geral|dia|semana|mes)(/[A-Z]{2})?)?\z");
    static readonly object Gate=new object();
    static readonly SemaphoreSlim Slots=new SemaphoreSlim(10);
    sealed class Session { public string Inner,InstanceId; public DateTime End; }
    static readonly Dictionary<string,Session> Tokens=new Dictionary<string,Session>();
    static readonly Dictionary<string,Queue<long>> Rates=new Dictionary<string,Queue<long>>();
    HttpListener Server;
    string Secret;
    static bool Rate(string key,int max,int seconds){
        long now=DateTime.UtcNow.Ticks;
        lock(Gate){
            Queue<long> q;
            if(!Rates.TryGetValue(key,out q)){
                if(Rates.Count>=4096){
                    foreach(var k in Rates.Where(p=>p.Value.Count==0||now-p.Value.Last()>TimeSpan.FromMinutes(6).Ticks).Select(p=>p.Key).ToList())Rates.Remove(k);
                    if(Rates.Count>=4096)return false;
                }
                Rates.Add(key,q=new Queue<long>());
            }
            while(q.Count>0&&now-q.Peek()>TimeSpan.FromSeconds(seconds).Ticks)q.Dequeue();
            if(q.Count>=max)return false;
            q.Enqueue(now);return true;
        }
    }
    static string NewId(){
        var buf=new byte[32];using(var rng=RandomNumberGenerator.Create())rng.GetBytes(buf);
        return BitConverter.ToString(buf).Replace("-","").ToLowerInvariant();
    }
    static void Reply(HttpListenerResponse output,int status,byte[] data,bool plain=false){
        output.StatusCode=status;output.ContentType=(plain?"text/plain":"application/json")+"; charset=utf-8";
        output.ContentLength64=data.Length;
        output.OutputStream.Write(data,0,data.Length);
    }
    static void Fail(HttpListenerResponse output,int code){
        string why=code==401?"Entre na sua conta.":code==429?"Muitas solicitações. Aguarde um pouco.":code==503?"O painel está temporariamente indisponível.":"Pedido indisponível.";
        Reply(output,code,Utf.GetBytes("{\"erro\":\""+why+"\"}"));
    }
    static HttpWebResponse Call(string host,string path,string session,string nonce,byte[] body){
        var req=(HttpWebRequest)WebRequest.Create("http://"+host+path);
        req.Proxy=null; req.AllowAutoRedirect=false;req.KeepAlive=false;req.Timeout=16000;
        req.ReadWriteTimeout=15000; req.UseDefaultCredentials=false;
        req.ServicePoint.Expect100Continue=false;
        if(session!=null)req.Headers[HttpRequestHeader.Cookie]=session;
        if(body!=null){
            req.Method="POST"; req.ContentType="text/plain; charset=utf-8";
            req.Headers["Origin"]="http://"+host;req.Headers["X-Portal"]=nonce;
            req.ContentLength=body.Length;
            using(var s=req.GetRequestStream())s.Write(body,0,body.Length);
        }
        try{return (HttpWebResponse)req.GetResponse();}
        catch(WebException e){if(e.Response!=null)return (HttpWebResponse)e.Response;throw;}
    }
    static byte[] ReadBody(Stream s,long size,int limit){
        if(size<0||size>limit)throw new InvalidDataException();
        var data=new byte[(int)size];int count;
        for(int n=0;n<data.Length;n+=count){
            count=s.Read(data,n,data.Length-n);if(count==0)throw new EndOfStreamException();
        }
        return data;
    }
    static string GetNonce(string host){
        using(var res=Call(host,"/",null,null,null)){
            var doc=Utf.GetString(ReadBody(res.GetResponseStream(),res.ContentLength,32000));
            var m=Regex.Match(doc,"<meta name=\"portal\" content=\"([a-f0-9]{32})\">");
            if(!m.Success)throw new InvalidDataException();
            return m.Groups[1].Value;
        }
    }
    static void SetCookie(HttpListenerResponse output,string id){
        output.AppendHeader("Set-Cookie",Cookie+"="+id+"; Secure; HttpOnly; Path=/; SameSite=Strict"+(id==""?"; Max-Age=0":""));
    }
    internal static bool Route(string key,bool write,bool register){
        return register?write:write?Post.Contains(key):Public.Contains(key)||Private.Contains(key)||Ranking.IsMatch(key);
    }
    internal static bool ValidBody(string key,string data){
        if(data.Contains("\r")||data.Contains("\0"))return false;
        if(key=="entrar")return Regex.IsMatch(data,@"\A[A-Za-z0-9]{4,10}\n[A-Za-z0-9]{6,10}\n\z");
        if(key=="cadastro")return Regex.IsMatch(data,@"\A[A-Za-z0-9]{4,10}\n[A-Za-z0-9]{6,10}\n[A-Za-z0-9]{6,10}\n[0-9]{7}\z");
        if(key=="atributos")return Regex.IsMatch(data,@"\A[1-9][0-9]{0,18}(\n[0-9]{1,10}){13}\z");
        if(key=="central")return Regex.IsMatch(data,@"\A(programar|desativar|resgatar|depositar|sacar|transferir|agrupar|desfazer|anunciar|comprar|lance|cancelar)\n");
        return true;
    }
    void Handle(HttpListenerContext c){
        var r=c.Request; var o=c.Response;
        o.Headers["Cache-Control"]="no-store";
        var path=r.RawUrl; var write=r.HttpMethod=="POST";var register=path=="/cadastro";
        string ip=r.Headers["X-B9-IP"];IPAddress remote;
        if(!IPAddress.IsLoopback(r.RemoteEndPoint.Address)||r.Headers["X-B9-Proxy"]!=Secret||!IPAddress.TryParse(ip,out remote)){Fail(o,403);return;}
        if(!register&&!path.StartsWith("/api/",StringComparison.Ordinal)){Fail(o,404);return;}
        string key=register?"cadastro":path.Substring(5);
        if((!write&&r.HttpMethod!="GET")||!Route(key,write,register)){Fail(o,404);return;}
        if((write||r.Headers["Origin"]!=null)&&r.Headers["Origin"]!=Origin){Fail(o,403);return;}
        if(!Rate(ip,140,60)||write&&!Rate("submit:"+ip,24,60)||key=="entrar"&&!Rate("login:"+ip,6,120)||register&&!Rate("register:"+ip,3,300)){Fail(o,429);return;}
        if(write&&(r.Headers["X-Portal"]!="b9-jogador"||r.ContentType==null||r.ContentType.Split(';')[0]!="text/plain"||r.ContentLength64<1||r.ContentLength64>(register?256:12000))){Fail(o,400);return;}
        if(!write&&r.HasEntityBody){Fail(o,400);return;}
        var meta=File.ReadAllText(Instance).Trim();
        if(!Regex.IsMatch(meta,@"\A[1-9][0-9]* [1-9][0-9]{0,4}\z"))throw new InvalidDataException();
        var fields=meta.Split(' ');
        using(var proc=Process.GetProcessById(int.Parse(fields[0]))){
            if(!String.Equals(proc.ProcessName,"PortalHard",StringComparison.OrdinalIgnoreCase))throw new InvalidDataException();
        }
        string host="127.0.0.1:"+fields[1];
        string id=r.Cookies[Cookie]==null?"":r.Cookies[Cookie].Value;
        string inner=null;
        lock(Gate){
            Session s;
            if(Tokens.TryGetValue(id,out s)&&s.InstanceId==meta&&s.End>DateTime.UtcNow)inner=s.Inner;
        }
        if(key=="sair"){lock(Gate)Tokens.Remove(id);SetCookie(o,"");if(inner==null){Reply(o,200,Utf.GetBytes("{\"ok\":true}"));return;}}
        if(inner==null&&(Private.Contains(key)||write&&!register&&key!="entrar")){Fail(o,401);return;}
        byte[] body=null;
        try{
            if(write){
                body=ReadBody(r.InputStream,r.ContentLength64,12000);
                if(!ValidBody(key,Utf.GetString(body))){Fail(o,400);return;}
            }
            using(var res=Call(host,path,inner,write?GetNonce(host):null,body)){
                int status=(int)res.StatusCode;
                if(status>=500||status>=300&&status<400){Fail(o,503);return;}
                var bytes=ReadBody(res.GetResponseStream(),res.ContentLength,16777216);
                if(key=="entrar"&&status==200){
                    var token=Regex.Match(res.Headers["Set-Cookie"]??"",@"\AMU_"+fields[1]+@"=[a-f0-9]{64}(?=;)");
                    if(!token.Success)throw new InvalidDataException();
                    var fresh=NewId();
                    lock(Gate){
                        Tokens.Remove(id);
                        foreach(var k in Tokens.Where(p=>p.Value.End<DateTime.UtcNow||p.Value.InstanceId!=meta).Select(p=>p.Key).ToList())Tokens.Remove(k);
                        if(Tokens.Count>=2048){Fail(o,503);return;}
                        Tokens.Add(fresh,new Session{Inner=token.Value,End=DateTime.UtcNow.AddHours(6),InstanceId=meta});
                    }
                    SetCookie(o,fresh);
                }
                if(status==401&&key!="entrar"){lock(Gate)Tokens.Remove(id);SetCookie(o,"");}
                if(!register&&!res.ContentType.StartsWith("application/json")){Fail(o,503);return;}
                Reply(o,status,bytes,register);
            }
        }finally{if(body!=null)Array.Clear(body,0,body.Length);}
    }
    void Loop(){
        while(Server.IsListening){
            HttpListenerContext c;
            try{c=Server.GetContext();}catch{return;}
            if(!Slots.Wait(0)){try{Fail(c.Response,429);c.Response.Close();}catch{}continue;}
            ThreadPool.QueueUserWorkItem(delegate{
                try{Handle(c);}catch{try{Fail(c.Response,503);}catch{}}
                finally{try{c.Response.Close();}catch{}Slots.Release();}
            });
        }
    }
    protected override void OnStart(string[] args){
        var conf=File.ReadAllLines(Path.Combine(Dir,"gateway.txt"));
        if(conf.Length!=2||!Regex.IsMatch(conf[1],@"\A[a-f0-9]{64}\z"))throw new InvalidDataException();
        Secret=conf[1];ServicePointManager.DefaultConnectionLimit=12;
        Server=new HttpListener();Server.Prefixes.Add("http://127.0.0.1:"+int.Parse(conf[0])+"/");
        Server.Start();new Thread(Loop){IsBackground=true}.Start();
    }
    protected override void OnStop(){Server.Close();}
    static void Main(){Run(new Jogadores{ServiceName="B9Jogadores",AutoLog=false});}
}
