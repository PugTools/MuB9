using System;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;

namespace B9.Laboratorio
{
    internal static class Testes
    {
        static string pasta;
        static readonly byte[] chave=new byte[32];
        const long dia=86400;
        static long agora;
        static Guid sessao;
        static Motor m;
        static int total;
        static Motor Reabrir(){return new Motor(pasta,sessao,()=>agora,chave);}
        static void Novo(){
            agora=20000*dia;sessao=Guid.NewGuid();m=Reabrir();
            Console.WriteLine("Sessão "+sessao.ToString("N"));
        }
        static void Ok(bool verdade,string teste){
            if(!verdade)throw new Exception("FALHOU "+teste);
            Console.WriteLine("OK  "+teste);total++;
        }
        static void Recusa(Action operacao,string teste){
            var inicial=m.Consultar().Revisao;
            try{operacao();}
            catch(InvalidOperationException){
                Ok(inicial==m.Consultar().Revisao,teste);return;
            }
            throw new Exception("Deveria recusar "+teste);
        }
        static int Disputar(int n,Action<Motor,int> operacao){
            int aceitas=0;
            using(var inicio=new ManualResetEventSlim(false)){
                var tarefas=Enumerable.Range(0,n).Select(i=>Task.Run(()=>{
                    var outro=Reabrir();inicio.Wait();
                    try{operacao(outro,i);Interlocked.Increment(ref aceitas);}
                    catch(InvalidOperationException){}
                })).ToArray();
                inicio.Set();Task.WaitAll(tarefas);
            }
            return aceitas;
        }
        static void Banco(){
            Novo();
            m.CriarConta("ca","ana","p1",2000000000);
            m.CriarConta("cb","bia","p2",2000000000);
            m.Zen("d","ana","depositar",100);
            m.Zen("d","ana","depositar",100);
            Ok(Reabrir().Consultar().Contas["ana"].Banco==100,"reenvio após reconexão só deposita uma vez");
            Recusa(()=>m.Zen("d","ana","depositar",99),"mesma chave e valor diferente");
            Recusa(()=>m.Zen("d","bia","depositar",100),"mesma chave e conta diferente");
            Recusa(()=>m.Zen("n","ana","sacar",-1),"saque negativo");
            Recusa(()=>m.Zen("zero","ana","depositar",0),"depósito zero");
            Recusa(()=>m.Zen("ex","ana","depositar",long.MaxValue),"valor extremo");
            Recusa(()=>m.Zen("bad","ana","transferir",10,"ana"),"autotransferência");
            Recusa(()=>m.Zen("bad","ana","transferir",10,"fantasma"),"destinatário ausente");
            Recusa(()=>m.Zen("bad","ana","transferir",101,"bia"),"saldo insuficiente");
            Recusa(()=>m.Zen("bad","a' --","transferir",10,"bia"),"identificador inválido");
            Ok(Disputar(6,(x,i)=>x.Zen("corrida"+i,"ana","transferir",60,"bia"))==1,"concorrência de débito");
            Recusa(()=>m.Zen("sem-espaco","bia","sacar",1),"limite da mochila em Zen");
            Ok(Disputar(5,(x,i)=>x.Zen("unico","ana","sacar",30))==5,"cinco reenvios idempotentes");
            var s=Reabrir().Consultar();
            Ok(s.Contas["ana"].Banco==10 && s.Contas["bia"].Banco==60 &&
                s.Circulacao()==4000000000L && s.Historico("bia").Count()==2,"saldo em 64 bits e histórico das duas partes");
            s.Contas["bia"].Banco=0;
            Ok(m.Consultar().Contas["bia"].Banco==60,"cópia da consulta independente");
            try{
                agora--;m.Zen("tempo","ana","sacar",10);throw new Exception("Relógio inválido aceito");
            }catch(InvalidOperationException){agora++;Ok(m.Consultar().Contas["ana"].Banco==10,"relógio regressivo");}
            try{
                new Motor(pasta,sessao,()=>agora,new byte[32]).Consultar();
                throw new Exception("Chave inválida aceita");
            }catch(InvalidOperationException){Ok(true,"autenticação do arquivo por HMAC");}
        }
        static void Mercado(){
            Novo();
            m.CriarConta("ca","ana","p1",0);m.CriarConta("cb","bia","p2",1000);
            m.CriarConta("cc","caio","p3",1000);m.CriarConta("cd","alt","p1",1000);
            foreach(var c in new[]{"bia","caio","alt"})m.Zen("d-"+c,c,"depositar",1000);
            string id=m.SimularBem("cajado","ana","Cajado","+15").Referencia;
            Recusa(()=>m.Anunciar("falso","bia",id,100),"propriedade do bem");
            Recusa(()=>m.Anunciar("caro","ana",id,2000000001),"preço acima do teto");
            Recusa(()=>m.Anunciar("gratis","ana",id,0),"preço nulo");
            m.Anunciar("venda","ana",id,100);
            Recusa(()=>m.Anunciar("duplo","ana",id,100),"custódia impede anúncio duplo");
            Recusa(()=>m.Cancelar("cancel","bia","venda"),"cancelamento por terceiro");
            Recusa(()=>m.Comprar("altcompra","alt","venda",100),"conta alternativa do vendedor");
            Recusa(()=>m.Comprar("preco","bia","venda",99),"preço adulterado");
            Ok(m.Consultar().Buscar("+15",100,false).Single().Serial==id &&
                !m.Consultar().Buscar("cajado",99,false).Any(),"busca de atributos e preço");
            Ok(Disputar(2,(x,i)=>x.Comprar("compra"+i,i==0?"bia":"caio","venda",100))==1,"compra simultânea");
            var s=Reabrir().Consultar();
            var venda=s.Buscar("CAJADO",100,true).Single();
            Ok(venda.Taxa==3 && s.Bens[id].Local=="entrega/"+venda.Comprador && s.Contas["ana"].Banco==97 &&
                s.Circulacao()==2997,"venda, taxa de 3% e entrega persistente");
            m.Recolher("obter",venda.Comprador,id);
            Recusa(()=>m.Recolher("obter2",venda.Comprador,id),"retirada duplicada");
            var segundo=m.SimularBem("amuleto","ana","Amuleto","+1").Referencia;
            m.Anunciar("leilao","ana",segundo,200,1);
            Recusa(()=>m.Comprar("fixo","bia","leilao",200),"compra fixa em leilão");
            m.Lance("l1","bia","leilao",200);
            Recusa(()=>m.Lance("l2","caio","leilao",200),"lance igual");
            Recusa(()=>m.Lance("l2","caio","leilao",1200),"lance sem saldo, estorno cancelado");
            Ok(m.Consultar().Escrow()==200,"caução preservada após falha");
            m.Lance("l2","caio","leilao",300);
            m.Lance("l3","caio","leilao",400);
            var antes=m.Consultar();
            Ok(antes.Escrow()==400 && antes.Circulacao()==2997 &&
                antes.Contas["bia"].Banco==(venda.Comprador=="bia"?900:1000),"devolução do primeiro lance e aumento do segundo");
            Recusa(()=>m.Cancelar("c","ana","leilao"),"leilão com lance não pode ser cancelado");
            Recusa(()=>m.EncerrarLeilao("fim","leilao"),"fechamento precoce");
            agora+=dia;
            Recusa(()=>m.Lance("l4","bia","leilao",450),"lance no vencimento");
            m.EncerrarLeilao("fim","leilao");
            Recusa(()=>m.EncerrarLeilao("fim2","leilao"),"fechamento repetido");
            s=Reabrir().Consultar();
            Ok(s.Mercado["leilao"].Taxa==20 && s.Escrow()==0 && s.Contas["ana"].Banco==477 &&
                s.Bens[segundo].Local=="entrega/caio","liquidação a 5% e liberação da caução");
            var terceiro=m.SimularBem("colar","ana","Colar","+1").Referencia;
            m.Anunciar("sem-lance","ana",terceiro,100,1);agora+=dia;
            m.EncerrarLeilao("encerrar","sem-lance");m.Recolher("volta","ana",terceiro);
            m.Anunciar("desistir","ana",terceiro,100);m.Cancelar("cancel","ana","desistir");
            Ok(m.Consultar().Bens[terceiro].Local=="entrega/ana","devolução sem lances e cancelamento");
        }
        static void Joias(){
            Novo();
            m.CriarConta("ca","ana","p1",0);m.CriarConta("cb","bia","p2",1000);
            m.Zen("d","bia","depositar",1000);
            foreach(var j in new[]{"Bless","Soul","Chaos","Life","Creation","Harmony","Guardian"}){
                var id=m.SimularBem("item"+j.ToLowerInvariant(),"ana",j,"unidade",j).Referencia;
                m.Joia("dep"+j.ToLowerInvariant(),"ana","depositar",id);
                Ok(m.Consultar().SaldoJoia("ana",j)==1,"depósito de "+j);
            }
            Recusa(()=>m.Agrupar("faltam","ana","Bless",10),"unidades insuficientes para pacote");
            Recusa(()=>m.Agrupar("tamanho","ana","Bless",1),"quantidade de pacote inválida");
            Recusa(()=>m.SimularBem("invalida","ana","Foo","unidade","Foo"),"joia desconhecida");
            for(int i=1;i<10;i++){
                var id=m.SimularBem("b"+i,"ana","Bless","unidade","Bless").Referencia;
                m.Joia("d"+i,"ana","depositar",id);
            }
            string pack=m.Agrupar("pack","ana","Bless",10).Referencia;
            var s=m.Consultar();
            string unidade=s.Bens.Values.First(b=>b.Local=="pacote/"+pack).Serial;
            Recusa(()=>m.Joia("interna","ana","sacar",unidade),"unidade em pacote bloqueada");
            Recusa(()=>m.Joia("negada","bia","sacar",pack),"titularidade do pacote");
            m.Joia("troca","ana","transferir",pack,"bia");
            Ok(m.Consultar().SaldoJoia("bia","Bless")==10 && m.Consultar().SaldoJoia("ana","Bless")==0,"transferência integral do pacote");
            m.Anunciar("venda","bia",pack,100);
            Recusa(()=>m.Desfazer("desmontar","bia",pack),"custódia impede desmontagem");
            m.Cancelar("cancel","bia","venda");
            m.Recolher("pegar","bia",pack);m.Joia("dep","bia","depositar",pack);
            m.Desfazer("desmontar","bia",pack);
            Recusa(()=>m.Desfazer("desmontar2","bia",pack),"pacote desfeito uma única vez");
            Ok(Disputar(3,(x,i)=>x.Joia("sacar"+i,"bia","sacar",unidade))==1 &&
                m.Consultar().SaldoJoia("bia","Bless")==9,"saques simultâneos preservam seriais");
        }
        static void Plano(string conta,string plano,string id,int centavos){
            m.Solicitar("pedido"+id,conta,plano);
            var assinatura=m.SimularRecibo("pedido"+id,"recibo"+id,centavos);
            m.Confirmar("pago"+id,"pedido"+id,"recibo"+id,centavos,assinatura);
        }
        static void Vip(){
            Novo();
            string[] planos={"Free","Bronze","Prata","Ouro","Platina","Diamante"};
            int[] valores={0,1990,3490,5990,9990,14990};
            int[] baus={1,2,4,6,8,10},loja={4,8,12,24,48,72};
            for(int i=0;i<6;i++){
                string conta="conta"+i;
                m.CriarConta("criar"+i,conta,"p"+i,0);
                if(i!=0)Plano(conta,planos[i],i.ToString(),valores[i]);
                var b=Reabrir().Beneficios(conta);var p=b.Plano;
                Ok(p.nome==planos[i] && p.xp==(10<<i) && p.drop==p.xp && p.zen==1m+i/10m &&
                    p.chaos==2*i && p.baus==baus[i] && p.loja==loja[i] && p.farm==4*(i+1) &&
                    p.gp==10*(i+1) && p.helper==(i>=2) && p.tag==(i>0) && p.mapas==(i>=3) &&
                    b.Validade==(i==0?0:agora+30*dia) && !b.Avisar,"benefícios de "+planos[i]);
            }
            agora+=3600;
            for(int i=0;i<6;i++){
                m.Atividade("hora"+i,"conta"+i,agora/3600-1,50,false);
                Ok(m.Consultar().Contas["conta"+i].GP==10*(i+1),"GP de "+planos[i]);
            }
            m.Beneficios("conta0").Plano.gp=999;
            Ok(m.Beneficios("conta0").Plano.gp==10,"consulta não altera os benefícios");
            var fim=m.Beneficios("conta1").Validade;
            Plano("conta1","Bronze","renovar",1990);
            Ok(m.Beneficios("conta1").Validade==fim+30*dia,"renovação soma prazo sem apagar o saldo");
            Plano("conta1","Diamante","up",14990);Plano("conta1","Ouro","down",5990);
            var b1=Reabrir().Beneficios("conta1");
            Ok(b1.Plano.nome=="Diamante" && b1.Validade==agora+30*dia,"upgrade imediato e downgrade agendado");
            agora=b1.Validade-3*dia;
            Ok(m.Beneficios("conta1").Avisar,"aviso três dias antes da troca");
            agora=b1.Validade;
            Ok(m.Beneficios("conta1").Plano.nome=="Ouro","downgrade no instante do vencimento");
            agora+=30*dia;
            Ok(m.Beneficios("conta1").Plano.nome=="Bronze" &&
                m.Beneficios("conta1").Validade==fim+90*dia,"retomada do tempo remanescente");
            agora=fim+90*dia;
            Ok(Reabrir().Beneficios("conta1").Plano.nome=="Free" && !m.Beneficios("conta1").Avisar,"retorno automático ao Free");
            Recusa(()=>m.Solicitar("fake","conta1","Free"),"pedido do plano gratuito");
            Recusa(()=>m.Solicitar("fake","conta1","Admin"),"plano inexistente");
            m.Solicitar("ordem","conta1","Bronze");
            string sig=m.SimularRecibo("ordem","pix",1990);
            Recusa(()=>m.Confirmar("x","ordem","pix",1990,"falsa"),"assinatura falsa");
            Recusa(()=>m.Confirmar("x","ordem","pix",1,m.SimularRecibo("ordem","pix",1)),"valor abaixo do pedido");
            Recusa(()=>m.Confirmar("x","ordem","pix",1990,m.SimularRecibo("ordem","pix",1990,"USD"),"USD"),"moeda divergente");
            Recusa(()=>m.Confirmar("x","ordem","pix",1990,m.SimularRecibo("ordem","pix",1990,"BRL","pendente"),
                "BRL","pendente"),"pedido pendente");
            Ok(Disputar(4,(x,i)=>x.Confirmar("web"+i,"ordem","pix",1990,sig))==1,"webhooks simultâneos");
            m.Solicitar("outra","conta1","Bronze");
            Recusa(()=>m.Confirmar("xx","outra","pix",1990,m.SimularRecibo("outra","pix",1990)),"recibo reaproveitado");
            agora+=3600;
            Recusa(()=>m.Confirmar("xx","outra","pix2",1990,m.SimularRecibo("outra","pix2",1990)),"pedido expirado");
        }
        static void Recompensas(){
            Novo();
            string codigo=m.CriarConta("ca","ana","p1",0).Referencia;
            string segundo=m.CriarConta("cb","bia","p2",0).Referencia;
            m.CriarConta("cc","alt","p2",0);
            Recusa(()=>m.Vincular("auto","alt",segundo),"autorreferência por outra conta");
            m.Vincular("v","bia",codigo);
            Recusa(()=>m.Vincular("ciclo","ana",segundo),"ciclo de indicações");
            Recusa(()=>m.Vincular("duplicada","alt",codigo),"segunda indicação da mesma pessoa");
            agora+=3600;
            Recusa(()=>m.Atividade("h","bia",agora/3600-1,60,true),"hora AFK");
            Recusa(()=>m.Atividade("h","bia",agora/3600-1,44,false),"tempo ativo insuficiente");
            Recusa(()=>m.Atividade("h","bia",agora/3600,60,false),"hora em andamento");
            m.Atividade("h","bia",agora/3600-1,45,false);
            Recusa(()=>m.Atividade("halt","alt",agora/3600-1,60,false),"contas alternativas na mesma hora");
            m.SincronizarResets("reset","bia",1);
            Recusa(()=>m.PremiarIndicacao("ind","bia"),"indicação prematura");
            agora+=3600;
            m.Atividade("hh","bia",agora/3600-1,45,false);
            m.PremiarIndicacao("ind","bia");
            Recusa(()=>m.PremiarIndicacao("ind2","bia"),"indicação repetida");
            Recusa(()=>m.Resgatar("inv","bia","ind"),"prêmio de outra pessoa");
            m.Resgatar("ri","ana","ind");
            Ok(m.Consultar().Contas["ana"].GP==100,"prêmio do indicador");
            for(int i=3;i<=16;i++){agora+=3600;m.Atividade("h"+i,"bia",agora/3600-1,60,false);}
            agora+=3600;
            Recusa(()=>m.Atividade("h17","alt",agora/3600-1,60,false),"limite diário compartilhado");
            Recusa(()=>m.LojaGP("g","ana","Bronze",1),"saldo GP insuficiente");
            Recusa(()=>m.LojaGP("g","ana","Diamante",9999),"oferta adulterada");
            foreach(var origem in new[]{"evento","boss","ranking","missao","conquista","temporada","compensacao"}){
                m.Premiar("p"+origem,"bia",origem,"edicao",10000);
                m.Resgatar("r"+origem,"bia","p"+origem);
            }
            Ok(m.Consultar().Contas["bia"].GP==70160,"GP de atividade e sete tipos de recompensa");
            Recusa(()=>m.Premiar("repetir","alt","evento","edicao",1),"mesma recompensa em outra conta");
            Recusa(()=>m.Resgatar("r2","bia","pevento"),"resgate repetido");
            m.Premiar("expira","ana","ranking","ano",99);
            var regras=new JavaScriptSerializer().Deserialize<Regras>(File.ReadAllText(Path.Combine(pasta,@"..\regras.json")));
            int n=0;
            foreach(var o in regras.lojaGP)m.LojaGP("oferta"+(++n),"bia",o.nome,o.dias);
            var s=m.Consultar();
            Ok(n==8 && s.GPConsumido==66000 && s.Contas["bia"].GP==4160 &&
                s.Bens.Values.Count(b=>b.Local=="entrega/bia")==2 &&
                m.Beneficios("bia").Plano.nome=="Diamante","oito ofertas, consumos e entregas da loja GP");
            agora+=7*dia;
            Recusa(()=>m.Resgatar("r-expirada","ana","expira"),"resgate no limite de vencimento");
            Novo();
            m.CriarConta("c","ana","p1",0);
            for(int i=0;i<64;i++)m.SimularBem("i"+i,"ana","Item","sintético");
            m.Premiar("item","ana","missao","unica",50,"Medalha");
            Recusa(()=>m.Resgatar("resgate","ana","item"),"mochila cheia não perde o prêmio");
            Ok(!m.Consultar().Premios["item"].Resgatado && m.Consultar().Contas["ana"].GP==0,"estorno integral de item e GP");
            m.Anunciar("liberar","ana",m.Consultar().Diario["i0"].Referencia,100);
            Ok(Disputar(3,(x,i)=>x.Resgatar("resgate"+i,"ana","item"))==1 &&
                Reabrir().Consultar().Contas["ana"].GP==50,"resgates simultâneos após liberar espaço");
        }
        static void Guildas(){
            Novo();
            foreach(var c in new[]{"ana","bia","caio","dani"}){
                m.CriarConta("criar-"+c,c,c,20000000);m.Zen("dep-"+c,c,"depositar",20000000);
            }
            m.Fundar("a","ana","orion");m.Fundar("c","caio","sol");
            Recusa(()=>m.Fundar("repetir","dani","orion"),"nome de guilda repetido");
            Recusa(()=>m.Entrar("invadir","bia","orion"),"entrada sem convite");
            m.Convidar("convidar","ana","bia");m.Entrar("entrar","bia","orion");
            var serial=m.SimularBem("bem","bia","Medalha","Teste").Referencia;
            m.BauGuilda("guardar","bia",serial,false);
            Recusa(()=>m.BauGuilda("sacar","bia",serial,true),"membro sem acesso de retirada");
            Recusa(()=>m.BauGuilda("sacar","caio",serial,true),"mestre de outra guilda");
            Recusa(()=>m.Cargo("promover","bia","bia","oficial"),"escalada de privilégio");
            m.Cargo("promover","ana","bia","oficial");
            Ok(Disputar(2,(x,i)=>x.BauGuilda("retirar"+i,i==0?"bia":"ana",serial,true))==1,"saque simultâneo do baú");
            m.Alianca("propor","ana","sol",false);
            Recusa(()=>m.Alianca("aceitar","ana","sol",true),"proponente não aceita a própria proposta");
            m.Alianca("aceitar","caio","orion",true);
            foreach(var modo in new[]{"castle","arca","guerra","missao","conquista"}){
                m.Resultado("a"+modo,"orion",modo,"rodada",1);
                m.Resultado("b"+modo,"sol",modo,"rodada",2);
            }
            Recusa(()=>m.Resultado("duplicado","orion","arca","rodada",10),"pontuação repetida");
            var s=Reabrir().Consultar();
            Ok(s.ZenConsumido==40000000 && s.Guildas["orion"].Aliados.Single()=="sol" &&
                s.Classificacao("arca").First().Nome=="sol" && s.Guildas["orion"].Objetivos.Count==5,
                "taxas de criação, aliança e classificação em cinco modalidades");
            m.Cargo("expulsar","ana","bia","expulsar");
            Recusa(()=>m.Convidar("proibido","bia","dani"),"permissões revogadas");
        }
        public static int Main(string[] args){
            try{
                Console.OutputEncoding=new System.Text.UTF8Encoding(false);
                pasta=args.Single();
                using(var rng=RandomNumberGenerator.Create())rng.GetBytes(chave);
                Banco();Mercado();Joias();Vip();Recompensas();Guildas();
                Console.WriteLine("TOTAL "+total+" verificações aprovadas.");
                return 0;
            }catch(Exception e){Console.Error.WriteLine(e);return 1;}
        }
    }
}
