using System;
using System.IO;
using System.Text;
using System.Net;
using System.Net.Sockets;
using System.Net.NetworkInformation;
using System.Diagnostics;
using System.Collections.Generic;
using System.Threading;
using System.Linq;
using System.Text.RegularExpressions;
using System.Security.Cryptography;

// Servidor HTTP de uso individual. Apenas loopback, sem HTTP.sys ou reserva de URL.
internal static partial class Portal
{
    private static readonly string Base = AppDomain.CurrentDomain.BaseDirectory;
    private static readonly string Root = Directory.GetParent(Base.TrimEnd(Path.DirectorySeparatorChar)).FullName;
    private static readonly string Client = Path.Combine(Root, @"Client S20.2-3\[MUDevs Emulator] Base Client S20.2-3");
    private static readonly string Server = Path.Combine(Root, "Server season 20.2-3");
    private static readonly string Nonce = Guid.NewGuid().ToString("N");
    private static readonly SemaphoreSlim Slots = new SemaphoreSlim(12);
    private static string Host, CookieName;
    private static volatile bool Exit;
    private static TcpListener Listener;
    private static long Last = DateTime.UtcNow.Ticks;
    private static readonly Dictionary<string, byte[]> Pictures = new Dictionary<string,byte[]>();
    private static readonly object Gate = new object();
    private static DateTime LastCreate = DateTime.MinValue;
    private static int ConnectPort, GamePort;
    private static int Port(string path,string name) {
        string line = File.ReadLines(Path.Combine(Server,path)).Single(s => Regex.IsMatch(s, @"^\s*"+name+@"\s*="));
        return int.Parse(line.Split('=')[1].Trim());
    }
    private static bool GameUp()
    {
        var listeners = IPGlobalProperties.GetIPGlobalProperties().GetActiveTcpListeners();
        bool ports = new int[]{ConnectPort, GamePort}.All(p => listeners.Any(s => s.Port == p &&
                    (s.Address.Equals(IPAddress.Loopback) || s.Address.Equals(IPAddress.Any))));
        bool game = ports && Running("ConnectServer", @"ConnectServer\ConnectServer.exe") &&
                             Running("GameServer", @"GameServer\GameServer.exe");
        return game;
    }
    private static string State(){
        bool db=Contas.Disponivel(),game=GameUp();
        return "{\"banco\":" + Bit(db) + ",\"conta\":" + Bit(db && Contas.TemConta()) +
               ",\"jogo\":" + Bit(game) + ",\"cliente\":" + Bit(File.Exists(Path.Combine(Client,"mu.devs"))) + "}";
    }
    // A porta abre antes do mapa. O título passa de 0 para a população carregada.
    private static bool MapaPronto(string titulo) {
        return Regex.IsMatch(titulo??"", @"MonsterCount\s*:\s*[1-9]\d*/[1-9]\d*");
    }
    // Na sessao 0 o Windows pode ocultar a janela principal do processo.
    private delegate bool VisitarJanela(IntPtr hwnd,IntPtr data);
    [System.Runtime.InteropServices.DllImport("user32.dll")]
    private static extern bool EnumThreadWindows(uint thread,VisitarJanela callback,IntPtr data);
    [System.Runtime.InteropServices.DllImport("user32.dll",CharSet=System.Runtime.InteropServices.CharSet.Unicode)]
    private static extern int GetWindowText(IntPtr hwnd,StringBuilder text,int size);
    private static string TituloMundo(Process process) {
        string title=process.MainWindowTitle;
        if(process.SessionId!=0 || title.Contains("MonsterCount")) return title;
        foreach(ProcessThread thread in process.Threads) {
            EnumThreadWindows((uint)thread.Id,delegate(IntPtr hwnd,IntPtr data){
                var b=new StringBuilder(512);
                if(GetWindowText(hwnd,b,b.Capacity)>0 && b.ToString().Contains("MonsterCount")){
                    title=b.ToString();return false;
                }
                return true;
            },IntPtr.Zero);
            if(title.Contains("MonsterCount"))break;
        }
        return title;
    }
    [System.Runtime.InteropServices.DllImport("iphlpapi.dll")]
    private static extern uint GetExtendedTcpTable([System.Runtime.InteropServices.Out] byte[] table,ref int size,bool sort,int family,int type,uint reserved);
    private static int TcpPort(byte[] table,int pos){return table[pos]*256+table[pos+1];}
    private static bool MundoAtivo(Process proc,string rel){
        string title=TituloMundo(proc);
        if(proc.SessionId!=0)return MapaPronto(title);
        if(title.Contains("MonsterCount") && !MapaPronto(title))return false;
        if((DateTime.UtcNow-proc.StartTime.ToUniversalTime()).TotalSeconds<15)return false;
        string ini=Path.Combine(Path.GetDirectoryName(rel),@"DATA\GameServerInfo - Common.dat");
        int listen=Port(ini,"ServerPort");
        var needed=new HashSet<int>(new[]{Port(ini,"JoinServerPort"),Port(ini,"DataServerPort"),Port(ini,"EXDataServerPort")});
        // AF_INET, TCP_TABLE_OWNER_PID_ALL. Cada MIB_TCPROW_OWNER_PID tem 24 bytes.
        int size=0;
        GetExtendedTcpTable(null,ref size,false,2,5,0);
        if(size<4 || size>16777216)return false;
        byte[] table=new byte[size];
        if(GetExtendedTcpTable(table,ref size,false,2,5,0)!=0)return false;
        int n=BitConverter.ToInt32(table,0);
        if(n<0 || n>(size-4)/24)return false;
        bool bound=false;
        for(int i=0;i<n;i++){
            int pos=4+24*i;
            if(BitConverter.ToInt32(table,pos+20)!=proc.Id)continue;
            int state=BitConverter.ToInt32(table,pos);
            if(state==2 && TcpPort(table,pos+8)==listen)bound=true;
            if(state==5 && BitConverter.ToUInt32(table,pos+12)==0x0100007f)
                needed.Remove(TcpPort(table,pos+16));
        }
        return bound && needed.Count==0 && !proc.HasExited;
    }
    private static bool Running(string exe,string rel) {
        foreach (var process in Process.GetProcessesByName(exe)) {
            using (process) {
                try { if (String.Equals(process.MainModule.FileName, Path.Combine(Server,rel),StringComparison.OrdinalIgnoreCase)
                      && (exe!="GameServer"||MundoAtivo(process,rel))) return true; }
                catch (Exception) {}
            }
        }
        return false;
    }
    private static string Bit(bool value) {return value ? "true" : "false";}
    private static void Reply(Stream stream,int code,string type,byte[] body,string extra="")
    {
        string msg = code == 200 ? "OK" : "Error";
        string head = "HTTP/1.1 "+code+" "+msg+"\r\nContent-Type: "+type+"\r\nContent-Length: "+body.Length+
            "\r\n"+extra+"Cache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nX-Frame-Options: DENY\r\n"+
            "Cross-Origin-Resource-Policy: same-origin\r\nReferrer-Policy: no-referrer\r\n"+
            "Content-Security-Policy: default-src 'none'; connect-src 'self'; img-src 'self' data:; style-src 'self'; "+
            "script-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'self'\r\nConnection: close\r\n\r\n";
        byte[] data = Encoding.ASCII.GetBytes(head);
        stream.Write(data,0,data.Length);
        stream.Write(body,0,body.Length);
    }
    private static void Text(Stream stream,string value,int code=200) {
        Reply(stream,code,"text/plain; charset=utf-8",Encoding.UTF8.GetBytes(value));
    }
    // Consome apenas corpos pequenos antes de fechar a conexão. Um corpo pendente
    // pode causar RST no Windows e impedir a leitura de uma resposta 403.
    private static void Drain(NetworkStream io,Dictionary<string,string> headers) {
        string size; int length;
        if(headers.ContainsKey("Transfer-Encoding") || !headers.TryGetValue("Content-Length",out size)
           || !int.TryParse(size,out length) || length<1 || length>12000)return;
        byte[] skip=new byte[512];
        try{
            while(length>0){int n=io.Read(skip,0,Math.Min(length,skip.Length));if(n<=0)break; length-=n;}
        } finally {Array.Clear(skip,0,skip.Length);}
    }
    private static void Handle(TcpClient client) {
        using(client) {
            if (!IPAddress.IsLoopback(((IPEndPoint)client.Client.RemoteEndPoint).Address)) return;
            client.ReceiveTimeout=5000;
            client.SendTimeout=6000;
            using(NetworkStream io=client.GetStream()) {
                byte[] raw = new byte[8192];
                int index=0;
                while (index<raw.Length) {
                    int next=io.ReadByte();
                    if(next<0) return;
                    raw[index++]=(byte)next;
                    if (index>=4 && raw[index-4]==13 && raw[index-3]==10 && raw[index-2]==13 && raw[index-1]==10) break;
                }
                if(index==raw.Length) {Text(io,"pedido",400);return;}
                var lines = Encoding.ASCII.GetString(raw,0,index).Split(new[]{"\r\n"},StringSplitOptions.None);
                var req = lines[0].Split(' ');
                if(req.Length!=3 || req[2]!="HTTP/1.1") {Text(io,"pedido",400);return;}
                var headers = new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
                foreach(string line in lines.Skip(1)) {
                    if(line.Length==0) break;
                    int colon=line.IndexOf(':');
                    if(colon<1) {Text(io,"pedido",400);return;}
                    string name=line.Substring(0,colon).Trim();
                    if(headers.ContainsKey(name)) {Text(io,"pedido",400);return;}
                    headers.Add(name,line.Substring(colon+1).Trim());
                }
                if(!headers.ContainsKey("Host") || headers["Host"]!=Host || headers.ContainsKey("Transfer-Encoding") ||
                   (headers.ContainsKey("Origin") && headers["Origin"]!="http://"+Host)) {
                    Drain(io,headers);Text(io,"local",403);return;
                }
                string path=req[1];
                if(req[0]=="GET") {
                    if (HardGet(io,path,headers)) { Interlocked.Exchange(ref Last,DateTime.UtcNow.Ticks); return; }
                    if(path=="/cadastro") {
                        string html=File.ReadAllText(Path.Combine(Base,"index.html"),Encoding.UTF8).Replace("{{NONCE}}",Nonce).Replace("class=\"bottom\">","class=\"bottom\"><a href=\"/\" class=\"link\">Portal</a>");
                        Reply(io,200,"text/html; charset=utf-8",Encoding.UTF8.GetBytes(html));
                    } else if (path=="/portal.css" || path=="/portal.js") {
                        Reply(io,200,path.EndsWith(".css")?"text/css; charset=utf-8":"text/javascript; charset=utf-8",
                              File.ReadAllBytes(Path.Combine(Base,path.Substring(1))));
                    } else if(Pictures.ContainsKey(path)) {
                        Reply(io,200,path=="/favicon.ico"?"image/x-icon":"image/jpeg",Pictures[path]);
                    } else if(path=="/estado") {
                        Reply(io,200,"application/json",Encoding.UTF8.GetBytes(State()));
                    } else { Text(io,"ausente",404);return; }
                    Interlocked.Exchange(ref Last,DateTime.UtcNow.Ticks);
                    return;
                }
                if(req[0]!="POST" || !headers.ContainsKey("Origin") ||
                    !headers.ContainsKey("X-Portal") || headers["X-Portal"]!=Nonce) {Drain(io,headers);Text(io,"local",403);return;}
                if(path.StartsWith("/api/",StringComparison.Ordinal)){
                    Interlocked.Exchange(ref Last,DateTime.UtcNow.Ticks); HardPost(io,path,headers);return;
                }
                if(path=="/encerrar") {
                    Drain(io,headers);Text(io,"ok");Exit=true;Listener.Stop();return;
                }
                if(path!="/cadastro") {Text(io,"ausente",404);return;}
                int length;
                if(!headers.ContainsKey("Content-Length") || !int.TryParse(headers["Content-Length"],out length) ||
                  length<1 || length>256 || !headers.ContainsKey("Content-Type") ||
                  headers["Content-Type"].Split(';')[0].Trim()!="text/plain") {Text(io,"invalido",400);return;}
                byte[] data=new byte[length];
                try {
                    for(int offset=0; offset<length;) {
                        int read=io.Read(data,offset,length-offset);
                        if(read==0) return;
                        offset+=read;
                    }
                    string[] input=Encoding.UTF8.GetString(data).Split('\n');
                    if(input.Length!=4 || input[1]!=input[2]) {Text(io,"invalido",400);return;}
                    string result;
                    lock(Gate) {
                        if(!Allow("cadastro",5,300) || (DateTime.UtcNow-LastCreate).TotalSeconds<2) {Text(io,"aguarde",429);return;}
                        LastCreate=DateTime.UtcNow;
                        #if HOMOLOGACAO
                        result=TestePortal.Registrar(input);
#else
                        result=Contas.Registrar(input[0],input[1],input[3]);
#endif
                    }
                    Text(io,result,result=="ok"?200:result=="duplicado"?409:result=="invalido"?400:503);
                } finally { Array.Clear(data,0,data.Length); }
            }
        }
    }
    private static void Worker(object item) {
        var client=(TcpClient)item;
        try {Handle(client);} catch(Exception) { client.Close(); } finally {Slots.Release();}
    }
    public static int Main() {
        try {
#if HOMOLOGACAO
            ConferirModulos();
#endif
            ConnectPort=Port(@"ConnectServer\ConnectServer.ini","ConnectServerPortTCP");
            GamePort=Port(@"GameServer\DATA\GameServerInfo - Common.dat","ServerPort");
            foreach(int number in new int[]{2,3}) {
                string path=Path.Combine(Client,@"Data\Interface\MuBattle_loading0"+number+".OZJ");
                // Cada arquivo possui um cabecalho de 24 bytes antes do JPEG do cliente.
                if(File.Exists(path)) {
                    var picture=File.ReadAllBytes(path);
                    if(picture.Length>28 && picture[24]==255 && picture[25]==216)
                        Pictures.Add("/arte"+number+".jpg",picture.Skip(24).ToArray());
                }
            }
            if(File.Exists(Path.Combine(Client,"favicon.ico"))) Pictures.Add("/favicon.ico",File.ReadAllBytes(Path.Combine(Client,"favicon.ico")));
            Listener=new TcpListener(IPAddress.Loopback,0);
            Listener.ExclusiveAddressUse=true;
            Listener.Start(12);
            IniciarVipPix();
            IniciarCentral();
            int port=((IPEndPoint)Listener.LocalEndpoint).Port;
            Host="127.0.0.1:"+port;
            CookieName="MU_"+port;
            File.WriteAllText(Path.Combine(Base,TestMode?"instancia-teste.txt":"instancia-hard.txt"),Process.GetCurrentProcess().Id+" "+port,Encoding.ASCII);
            while(!Exit && (manterPortalPix || manterCentral || DateTime.UtcNow.Ticks-Interlocked.Read(ref Last)<TimeSpan.FromMinutes(45).Ticks)) {
                if(!Listener.Pending()) { Thread.Sleep(30);continue; }
                var client=Listener.AcceptTcpClient();
                if(Slots.Wait(0)) ThreadPool.QueueUserWorkItem(Worker,client);
                else client.Close();
            }
            return 0;
        } catch(Exception) { return Exit?0:1; }
        finally {if(relogioPix!=null)relogioPix.Dispose();if(Listener!=null) Listener.Stop();}
    }
}

