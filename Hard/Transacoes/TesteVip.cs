using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;

namespace B9.Laboratorio {
    // Somente dados sintéticos. Cada fase roda em outro processo, na mesma pasta isolada.
    internal static class TesteVip {
        const long Dia=86400L, Inicio=20000L*Dia;
        static long agora;
        static Motor m;
        static string pasta,dir;
        static Guid sessao;
        static readonly List<string> testes=new List<string>();
        static readonly JavaScriptSerializer json=new JavaScriptSerializer();
        static void Ok(bool b,string nome){
            if(!b)throw new InvalidOperationException("Falha em "+nome);
            testes.Add(nome);
        }
        static void Recusar(Action comando,string motivo){
            long n=m.Consultar().Revisao;
            try{comando();}
            catch(InvalidOperationException e){
                Ok(e.Message==motivo && m.Consultar().Revisao==n,"Recusa sem crédito: "+motivo);return;
            }
            throw new Exception("Recusa esperada: "+motivo);
        }
        static void Comprar(string nome,int preco,string id){
            m.Solicitar("p-"+id,"ana",nome);
            string recibo="r-"+id;
            var a=m.SimularRecibo("p-"+id,recibo,preco);
            m.Confirmar("c-"+id,"p-"+id,recibo,preco,a);
        }
        static void Iniciar(){
            m.CriarConta("a","ana","p1",987);
            m.CriarConta("b","bia","p2",0);
            var r=m.ResumoVip("ana");
            Ok(r.Atual.Plano.nome=="Free" && r.Atual.Validade==0 && !r.Atual.Avisar,"Free inicial");
            Ok(r.Historico.Count==0 && r.Proximas.Count==0,"Sem entregas no início");
            Comprar("Bronze",1990,"b1");
            Ok(m.Beneficios("ana").Validade==Inicio+30*Dia,"Ativação Bronze por trinta dias");
            agora=Inicio+Dia;
            Comprar("Bronze",1990,"b2");
            r=m.ResumoVip("ana");
            Ok(r.Atual.Validade==Inicio+60*Dia && r.Proximas.Count==0,"Renovação sem perda do dia inicial");
            Ok(r.Historico[0].Acao=="renovacao" && r.Historico[1].Acao=="ativacao","Ações em ordem de confirmação");
            Ok(r.Historico.All(x=>x.Centavos==1990 && x.GP==0 && x.Dias==30),"Preço e prazo registrados");
            m.Solicitar("upgrade","ana","Diamante");
            m.Solicitar("outro","bia","Diamante");
            m.Premiar("premio","bia","evento","testevip",1000);
            m.Resgatar("coleta","bia","premio");
        }
        static void Falhas(){
            var r=m.ResumoVip("ana");
            Ok(r.Atual.Plano.nome=="Bronze" && r.Atual.Validade==Inicio+60*Dia,"Releitura de renovação em novo processo");
            string sig=m.SimularRecibo("upgrade","rec",14990);
            Recusar(()=>m.Confirmar("f1","outro","rec",14990,sig),"Assinatura inválida");
            Recusar(()=>m.Confirmar("f2","upgrade","rec",14990,sig,"USD"),"Assinatura inválida");
            Recusar(()=>m.Confirmar("f3","upgrade","rec",100,m.SimularRecibo("upgrade","rec",100)),"Dados divergentes");
            Recusar(()=>m.Confirmar("f4","upgrade","rec",14990,
                m.SimularRecibo("upgrade","rec",14990,"BRL","estornado"),"BRL","estornado"),"Dados divergentes");
            Recusar(()=>m.Confirmar("f5","upgrade","",14990,m.SimularRecibo("upgrade","",14990)),"Identificador inválido");
            Recusar(()=>m.Solicitar("upgrade","bia","Diamante"),"Chave já usada com outra operação");
            Recusar(()=>m.LojaGP("saldo","bia","Prata",1),"Oferta ou saldo inválido");
            Recusar(()=>new Motor(pasta,sessao,()=>agora,new byte[32]).Consultar(),"Integridade do estado inválida");
            Ok(m.ResumoVip("ana").Historico.Count==2 && m.Consultar().Contas["bia"].GP==1000,"Falhas preservam histórico e GP");
        }
        static void Corrida(string fase){
            var assinatura=m.SimularRecibo("upgrade","rec",14990);
            File.WriteAllText(Path.Combine(dir,fase+".pronto"),"1");
            var relogio=Stopwatch.StartNew();
            while(Directory.GetFiles(dir,"corrida-*.pronto").Length!=3){
                if(relogio.Elapsed.TotalSeconds>30)throw new TimeoutException("Faltou um participante");
                Thread.Sleep(10);
            }
            try{
                var e=m.Confirmar(fase,"upgrade","rec",14990,assinatura);
                Ok(e.Id==fase && e.Referencia=="upgrade","Confirmado uma vez");
            }catch(InvalidOperationException e){Ok(e.Message=="Confirmação repetida","Confirmação simultânea recusada");}
            try{
                m.LojaGP("gp-"+fase,"bia","Bronze",1);
                Ok(m.Consultar().Contas["bia"].GP==0,"Aplicado saldo único de GP");
            }catch(InvalidOperationException e){Ok(e.Message=="Oferta ou saldo inválido","Débito concorrente de GP recusado");}
        }
        static void Retomar(){
            var s=m.Consultar();
            var unica=s.Diario.Values.Single(x=>x.Acao=="confirmar-sandbox" && x.Referencia=="upgrade");
            var sig=m.SimularRecibo("upgrade","rec",14990);
            m.Confirmar(unica.Id,"upgrade","rec",14990,sig);
            Ok(s.Revisao==m.Consultar().Revisao && s.Confirmacoes.Count(x=>x=="rec")==1,"Reenvio idempotente após reinício");
            Recusar(()=>m.Confirmar("duplo","outro","rec",14990,m.SimularRecibo("outro","rec",14990)),"Confirmação repetida");
            var r=m.ResumoVip("ana");
            Ok(r.Atual.Plano.nome=="Diamante" && r.Atual.Validade==Inicio+31*Dia,"Upgrade imediato e único");
            Ok(r.Proximas.Single().Plano=="Bronze" && r.Proximas.Single().Fim==Inicio+90*Dia,"Restante do Bronze preservado");
            Ok(s.GPConsumido==1000 && s.Contas["bia"].GP==0 && m.Beneficios("bia").Validade==Inicio+2*Dia,"Um débito GP e uma vigência");
            Ok(m.ResumoVip("bia").Historico.Single().Origem=="GP" && m.ResumoVip("bia").Historico.Single().GP==1000,"Histórico de GP separado");
            Comprar("Ouro",5990,"ou");
            Comprar("Prata",3490,"pr");
            r=m.ResumoVip("ana");
            Ok(r.Proximas.Select(x=>x.Plano).SequenceEqual(new[]{"Ouro","Prata","Bronze"}),"Ordem de retorno por prioridade");
            Ok(r.Historico[0].Acao=="downgrade-agendado" && r.Historico[1].Acao=="downgrade-agendado" &&
                r.Historico[2].Acao=="upgrade","Registro dos dois agendamentos");
            Ok(!r.Historico.Any(x=>x.Origem=="GP") && r.Historico.All(x=>x.Origem=="sandbox"),"Separação entre contas");
            Ok(!json.Serialize(r).Contains("Confirmacao") && !json.Serialize(r).Contains("recibo"),"Extrato sem recibos");
            r.Proximas[0].Fim=0;r.Historico.Clear();r.Atual.Plano.xp=1;
            r=m.ResumoVip("ana");
            Ok(r.Proximas[0].Fim==Inicio+61*Dia && r.Historico.Count==5 && r.Atual.Plano.xp==320,"Cópia isolada de extrato");
            agora+=3600;
            Recusar(()=>m.Confirmar("expirado","outro","rec2",14990,m.SimularRecibo("outro","rec2",14990)),"Pedido vencido");
            m.Atividade("hora","ana",agora/3600-1,60,false);
            Ok(m.Consultar().Contas["ana"].GP==60,"Taxa de atividade do Diamante");
        }
        static void Aviso(){
            agora=Inicio+28*Dia-1;
            Ok(!m.Beneficios("ana").Avisar,"Sem aviso antes da janela configurada");
            agora++;
            var r=m.ResumoVip("ana");
            Ok(r.Atual.Avisar && r.Atual.Validade==agora+3*Dia,"Aviso no limite de três dias");
            Ok(m.Beneficios("bia").Plano.nome=="Free","VIP de um dia expirou na conta correta");
            agora=Inicio+31*Dia-1;
            Ok(m.Beneficios("ana").Plano.nome=="Diamante" && m.Beneficios("ana").Avisar,"Último segundo do Diamante");
            agora++;
            r=m.ResumoVip("ana");
            Ok(r.Atual.Plano.nome=="Ouro" && r.Atual.Plano.xp==80 && !r.Atual.Avisar,"Downgrade na fronteira exata");
            Ok(r.Atual.Plano.baus==6 && r.Atual.Plano.zen==1.3m && r.Atual.Plano.gp==40,"Troca atômica dos benefícios");
        }
        static void Expirar(){
            agora=Inicio+61*Dia;
            var r=m.ResumoVip("ana");
            Ok(r.Atual.Plano.nome=="Prata" && !r.Atual.Plano.mapas && r.Atual.Plano.helper,"Retorno a Prata sem acesso a mapas VIP");
            agora=Inicio+91*Dia;
            r=m.ResumoVip("ana");
            Ok(r.Atual.Plano.nome=="Bronze" && r.Atual.Validade==Inicio+150*Dia && r.Proximas.Count==0,"Retorno aos 59 dias de Bronze");
            agora=Inicio+150*Dia;
            r=m.ResumoVip("ana");
            Ok(r.Atual.Plano.nome=="Free" && r.Atual.Validade==0 && !r.Atual.Avisar,"Free no segundo exato de expiração");
            Ok(r.Encerradas.Count==5 && r.Encerradas.Sum(x=>x.Fim-x.Inicio)==150*Dia,"Nenhum segundo comprado perdido ou duplicado");
            Ok(r.Encerradas.Zip(r.Encerradas.Skip(1),(a,b)=>a.Fim==b.Inicio).All(x=>x),"Intervalos contíguos sem sobreposição");
            Ok(r.Historico.Count==5 && r.Historico.Sum(x=>x.Dias)==150,"Créditos e duração conciliados");
        }
        static void Regressao(){
            agora=Inicio+150*Dia-1;
            try{m.ResumoVip("ana");throw new Exception("Plano expirado reativado");}
            catch(InvalidOperationException e){Ok(e.Message=="Relógio retrocedeu","Reinício não reativa plano expirado por regressão do relógio");}
            agora++;
            Ok(m.Beneficios("ana").Plano.nome=="Free","Expiração persistente mesmo sem nova compra");
            agora+=3600;
            m.Atividade("hora-livre","ana",agora/3600-1,60,false);
            var s=m.Consultar();
            Ok(s.Contas["ana"].GP==70 && s.Contas["ana"].Zen==987,"Taxa Free retomada sem alterar Zen");
        }
        static int Main(string[] args){
            try{
                string fase=args[0];
                sessao=Guid.ParseExact(args[1],"N");
                pasta=Environment.CurrentDirectory;
                dir=Path.Combine(pasta,"Execucoes",sessao.ToString("N"));
                var chavePath=Path.Combine(dir,"chave-laboratorio.bin");
                var chave=new byte[32];
                if(fase=="inicio"){
                    using(var rng=RandomNumberGenerator.Create())rng.GetBytes(chave);
                    var enc=ProtectedData.Protect(chave,sessao.ToByteArray(),DataProtectionScope.CurrentUser);
                    using(var fs=File.Open(chavePath,FileMode.CreateNew,FileAccess.Write,FileShare.None))fs.Write(enc,0,enc.Length);
                }else chave=ProtectedData.Unprotect(File.ReadAllBytes(chavePath),sessao.ToByteArray(),DataProtectionScope.CurrentUser);
                agora=fase=="inicio"?Inicio:Inicio+Dia;
                m=new Motor(pasta,sessao,()=>agora,chave);
                Array.Clear(chave,0,chave.Length);
                switch(fase){
                    case "inicio":Iniciar();break;
                    case "falhas":Falhas();break;
                    case "corrida-1":case "corrida-2":case "corrida-3":Corrida(fase);break;
                    case "retomar":Retomar();break;
                    case "aviso":Aviso();break;
                    case "expirar":Expirar();break;
                    case "regressao":Regressao();break;
                    default:throw new ArgumentException("Fase inválida");
                }
                var relatorio=new{fase=fase,processo=Process.GetCurrentProcess().Id,testes=testes.Count,verificacoes=testes};
                using(var f=new StreamWriter(File.Open(Path.Combine(dir,fase+".json"),FileMode.CreateNew,FileAccess.Write),new UTF8Encoding(false)))
                    f.Write(json.Serialize(relatorio));
                return 0;
            }catch(Exception e){Console.Error.WriteLine(e);return 1;}
        }
    }
}
