using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;

namespace B9.Laboratorio
{
    public sealed partial class Motor {
        const long Dia=86400;
        readonly Func<long> Relogio;
        readonly byte[] ChaveSandbox;
        readonly string Sessao;
        readonly string Arquivo;
        readonly Regras R;
        readonly Limites L;
        static JavaScriptSerializer Json(){return new JavaScriptSerializer{MaxJsonLength=16000000};}
        static string Hex(byte[] bytes){return BitConverter.ToString(bytes).Replace("-","");}
        static string Hash(string texto){
            using(var h=SHA256.Create())return Hex(h.ComputeHash(Encoding.UTF8.GetBytes(texto)));
        }
        static string Uid(){return Guid.NewGuid().ToString("N");}
        string Assinar(string uso,string dados){
            using(var mac=new HMACSHA256(ChaveSandbox))
                return Hex(mac.ComputeHash(Encoding.UTF8.GetBytes(Sessao+"\n"+uso+"\n"+dados)));
        }
        static bool Confere(string esperado,string recebido){
            if(recebido==null || esperado.Length!=recebido.Length)return false;
            int delta=0;
            for(int i=0;i<esperado.Length;i++)delta|=esperado[i]^recebido[i];
            return delta==0;
        }
        static void Checar(bool ok,string falha){if(!ok)throw new InvalidOperationException(falha);}
        static string Id(string texto){
            Checar(texto!=null && Regex.IsMatch(texto,@"\A[a-z0-9][a-z0-9_-]{0,79}\z"),"Identificador inválido");
            return texto;
        }
        static string Rotulo(string nome){
            Checar(!String.IsNullOrWhiteSpace(nome) && nome.Length<=180 && !nome.Any(Char.IsControl),"Texto inválido");return nome;
        }
        static T Exigir<T>(Dictionary<string,T> origem,string id){
            T dado; Checar(origem.TryGetValue(Id(id),out dado),"Registro inexistente");return dado;
        }
        public Motor(string pasta,Guid laboratorio,Func<long> agora,byte[] chaveSandbox){
            pasta=Path.GetFullPath(pasta).TrimEnd('\\');
            Checar(pasta.EndsWith(@"\Hard\Transacoes",StringComparison.OrdinalIgnoreCase),"Diretório fora do laboratório");
            R=Json().Deserialize<Regras>(File.ReadAllText(Path.Combine(pasta,@"..\regras.json")));
            L=Json().Deserialize<Limites>(File.ReadAllText(Path.Combine(pasta,"limites.json")));
            Checar(R.ambiente=="homologacao" && L.ambiente==R.ambiente && !R.pagamentos,"Somente homologação");
            Checar(R.vip!=null && R.vip.All(x=>x!=null) &&
                   R.vip.Select(x=>x.nome).SequenceEqual(new[]{"Free","Bronze","Prata","Ouro","Platina","Diamante"}) &&
                   R.vip.All(x=>x.zen>=1 && x.zen<=1.5m && x.gp>0 && x.xp>0 && x.drop>0 && x.centavos>=0 &&
                       x.chaos>=0 && x.chaos<=100 && x.baus>0 && x.farm>0 && x.loja>0)
                   && R.vip[0].centavos==0 && R.vip.Skip(1).All(x=>x.centavos>0) && R.diasVip>0 &&
                   R.lojaGP!=null && R.lojaGP.All(x=>x!=null && !String.IsNullOrWhiteSpace(x.nome) &&
                       x.gp>0 && x.dias>=0 && (x.dias==0 ? R.vip.All(v=>v.nome!=x.nome) : R.vip.Skip(1).Any(v=>v.nome==x.nome))) &&
                   R.lojaGP.GroupBy(x=>new{x.nome,x.dias}).All(g=>g.Count()==1),
                   "Planos inválidos");
            Checar(R.servicos.mercadoPct>=0 && R.servicos.leilaoPct>=0 && R.servicos.mercadoPct<=100 &&
                   R.servicos.leilaoPct<=100 && R.servicos.criarGuild>0,"Tarifas inválidas");
            Checar(L.zenInventario>0 && L.zenInventario<=int.MaxValue && L.zenBanco>0 && L.zenBanco<=long.MaxValue/2 &&
                   L.precoMaximo>0 && L.precoMaximo<=L.zenBanco && L.espacos>0 && L.tamanhos.All(x=>x>1 && x<=L.espacos)
                   && L.minutosAtivos>0 && L.minutosAtivos<=60 && L.maxHorasDia>0 && L.maxHorasDia<=24 &&
                   L.horasIndicacao>0 && L.resetsIndicacao>0 && L.gpIndicacao>0 && L.indicacoesMaximas>0 &&
                   L.horasPedido>0 && L.avisoDias>=0 && L.diasPremio>0 && L.diasMaxLeilao>0 &&
                   L.joias.Length>0 && L.joias.All(j=>!String.IsNullOrWhiteSpace(j)),"Limites inválidos");
            Checar(chaveSandbox!=null && chaveSandbox.Length==32 && agora!=null && laboratorio!=Guid.Empty,"Sessão inválida");
            Relogio=agora;ChaveSandbox=(byte[])chaveSandbox.Clone();Sessao=laboratorio.ToString("N");
            string dir=Path.Combine(pasta,"Execucoes",laboratorio.ToString("N"));
            Directory.CreateDirectory(dir);
            Arquivo=Path.Combine(dir,"estado.json");
        }
        FileStream Trava(){
            for(int i=0;;i++) {
                try {return new FileStream(Arquivo+".lock",FileMode.OpenOrCreate,FileAccess.ReadWrite,FileShare.None);}
                catch(IOException){if(i>=400)throw;Thread.Sleep(15);}
            }
        }
        Estado Ler() {
            if(!File.Exists(Arquivo)){
                Checar(!File.Exists(Arquivo+".anterior") && !File.Exists(Arquivo+".iniciado"),"Estado ausente, restaure a cópia");
                return new Estado();
            }
            var envelope=Json().Deserialize<string[]>(File.ReadAllText(Arquivo,Encoding.UTF8));
            Checar(envelope!=null && envelope.Length==2 &&
                Confere(Assinar("estado",envelope[1]),envelope[0]),"Integridade do estado inválida");
            var estado=Json().Deserialize<Estado>(envelope[1]);
            Validar(estado);return estado;
        }
        // A leitura devolve uma cópia independente. Nenhuma mutação externa chega ao arquivo.
        public Estado Consultar(){using(Trava()){
            Estado s=Ler();long agora=Relogio();
            Checar(agora>=s.Agora,"Relógio retrocedeu");ObservarVip(s,agora);s.Agora=agora;
            return s;
        }}
        void Persistir(Estado s) {
            Validar(s);
            var dados=Json().Serialize(s);
            byte[] bytes=Encoding.UTF8.GetBytes(Json().Serialize(new[]{Assinar("estado",dados),dados}));
            Checar(bytes.Length<15000000,"Limite de homologação atingido");
            string tmp=Arquivo+"."+Uid()+".tmp";
            using(var f=new FileStream(tmp,FileMode.CreateNew,FileAccess.Write,FileShare.None)){
                f.Write(bytes,0,bytes.Length);
                f.Flush(true);
            }
            if(File.Exists(Arquivo))File.Replace(tmp,Arquivo,Arquivo+".anterior");
            else {
                File.Move(tmp,Arquivo);
                using(File.Create(Arquivo+".iniciado")){}
            }
        }
        Evento Executar(string id,string acao,string ator,object[] args,Action<Estado,Evento> operacao){
            string hash=Hash(Json().Serialize(new object[]{acao,Id(ator),args}));
            using(Trava()){
                var s=Ler();
                Evento e;
                if(s.Diario.TryGetValue(Id(id),out e)){
                    Checar(e.Impressao==hash,"Chave já usada com outra operação");return e;
                }
                long agora=Relogio(); Checar(agora>0 && agora>=s.Agora,"Relógio retrocedeu");
                ObservarVip(s,agora);s.Agora=agora;
                e=new Evento{Id=id,Ator=ator,Acao=acao,Instante=agora,Impressao=hash};
                operacao(s,e);
                s.Diario.Add(id,e);s.Revisao=checked(s.Revisao+1);
                Persistir(s);return e;
            }
        }
        static void Registrar(Evento e,string moeda,long quantidade,string de,string para){
            if(quantidade>0)e.Movimentos.Add(new Movimento{Moeda=moeda,Quantidade=quantidade,De=de,Para=para});
        }
        void Espaco(Estado s,string dono,int quantidade){
            Checar(s.Bens.Values.Count(b=>b.Local=="mochila/"+dono)+quantidade<=L.espacos,"Mochila cheia");
        }
        void Validar(Estado s){
            Checar(s.Ambiente=="homologacao" && s.Diario.Count==s.Revisao,"Estado inconsistente");
            Checar(s.Contas.Values.All(a=>a.Zen>=0 && a.Zen<=L.zenInventario && a.Banco>=0 && a.Banco<=L.zenBanco && a.GP>=0),"Saldo inválido");
            Checar(s.Circulacao()==checked(s.ZenEmitido-s.ZenConsumido) &&
                s.Contas.Values.Sum(c=>c.GP)==checked(s.GPEmitido-s.GPConsumido),"Falha de conservação");
            foreach(var a in s.Contas.Values){
                Espaco(s,a.Id,0);
                long fim=0;
                foreach(var v in a.Vigencias){
                    Checar(v.Inicio>=fim && v.Fim>v.Inicio && R.vip.Skip(1).Any(p=>p.nome==v.Plano),"Vigência inválida");
                    fim=v.Fim;
                }
                if(a.Guilda!=null)Checar(s.Guildas[a.Guilda].Papeis.ContainsKey(a.Id),"Membro inválido");
                long reserva=s.Mercado.Values.Where(x=>x.Situacao=="aberto" && x.Comprador==a.Id).Sum(x=>x.Lance);
                long receber=s.Mercado.Values.Where(x=>x.Situacao=="aberto" && x.Vendedor==a.Id && x.Lance>0)
                    .Sum(x=>x.Lance-Taxa(x.Lance,x.Percentual));
                Checar(checked(a.Banco+reserva+receber)<=L.zenBanco,"Saldo excede o limite incluindo caução e vendas");
            }
            foreach(var g in s.Guildas.Values){
                Checar(g.Papeis.Count(x=>x.Value=="mestre")==1 && g.Papeis[g.Mestre]=="mestre" &&
                    g.Papeis.Keys.All(x=>s.Contas[x].Guilda==g.Nome) &&
                    g.Aliados.All(x=>s.Guildas[x].Aliados.Contains(g.Nome)),"Guilda inconsistente");
            }
            foreach(var a in s.Mercado.Values.Where(x=>x.Situacao=="aberto"))
                Checar(s.Bens[a.Serial].Local=="mercado/"+a.Id && (a.Comprador==null?a.Lance==0:a.Lance>=a.Preco),"Custódia inválida");
            foreach(var pair in s.Bens){
                var b=pair.Value;var t=b.Local.Split('/');
                Checar(pair.Key==b.Serial && t.Length==2,"Bem inválido");
                switch(t[0]){
                    case "mochila": case "banco": case "entrega":
                        Checar(s.Contas.ContainsKey(t[1]),"Proprietário ausente");break;
                    case "guilda":Checar(s.Guildas.ContainsKey(t[1]),"Guilda ausente");break;
                    case "premio":Checar(s.Premios[t[1]].Serial==b.Serial&&!s.Premios[t[1]].Resgatado,"Prêmio inconsistente");break;
                    case "mercado":Checar(s.Mercado[t[1]].Serial==b.Serial&&s.Mercado[t[1]].Situacao=="aberto","Anúncio inconsistente");break;
                    case "arquivo":Checar(t[1]==b.Serial && b.Pacote>0,"Arquivo inválido");break;
                    case "pacote":Checar(b.Pacote==0 && s.Bens[t[1]].Pacote>0 && s.Bens[t[1]].Joia==b.Joia,"Unidade órfã");break;
                    default:throw new InvalidOperationException("Local inválido");
                }
                if(b.Pacote>0) Checar(L.tamanhos.Contains(b.Pacote) &&
                    s.Bens.Values.Count(x=>x.Local=="pacote/"+b.Serial)==(t[0]=="arquivo"?0:b.Pacote),"Pacote inconsistente");
            }
        }
        // Entradas sintéticas exclusivas do simulador. Jamais recebem inventário nativo.
        internal Evento CriarConta(string op,string conta,string pessoa,long zenInicial){
            return Executar(op,"conta",conta,new object[]{pessoa,zenInicial},(s,e)=>{
                Checar(!s.Contas.ContainsKey(conta)&&zenInicial>=0&&zenInicial<=L.zenInventario,"Conta ou valor inválido");
                var c=new Conta{Id=conta,Pessoa=Id(pessoa),Zen=zenInicial,Codigo=Uid()};s.Contas.Add(conta,c);
                s.ZenEmitido=checked(s.ZenEmitido+zenInicial);
                Registrar(e,"Zen",zenInicial,"origem","mochila/"+conta);e.Referencia=c.Codigo;
            });
        }
        public Evento Zen(string op,string conta,string acao,long valor,string para=null){
            return Executar(op,"zen-"+acao,conta,new object[]{valor,para},(s,e)=>{
                var c=Exigir(s.Contas,conta);Checar(valor>0,"Valor inválido");
                checked {
                    switch(acao){
                        case "depositar":
                            Checar(para==null && c.Zen>=valor,"Zen insuficiente");
                            c.Zen-=valor;c.Banco+=valor;Registrar(e,"Zen",valor,"mochila/"+conta,"banco/"+conta);break;
                        case "sacar":
                            Checar(para==null && c.Banco>=valor,"Saldo insuficiente");
                            c.Banco-=valor;c.Zen+=valor;Registrar(e,"Zen",valor,"banco/"+conta,"mochila/"+conta);break;
                        case "transferir":
                            var d=Exigir(s.Contas,para);Checar(para!=conta && c.Banco>=valor,"Destino ou saldo inválido");
                            c.Banco-=valor;d.Banco+=valor;Registrar(e,"Zen",valor,"banco/"+conta,"banco/"+para);break;
                        default: throw new InvalidOperationException("Operação desconhecida");
                    }
                }
            });
        }
        static void Mover(Evento e,Bem b,string de,string para){
            Checar(b.Local==de && de!=para,"Bem não disponível");
            Registrar(e,b.Serial,1,de,para);b.Local=para;
        }
    }
}
