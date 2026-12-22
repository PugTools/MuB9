using System;
using System.Collections.Generic;
using System.Linq;

namespace B9.Laboratorio
{
    public sealed partial class Motor {
        Plano PlanoDe(string nome){
            var plano=R.vip.SingleOrDefault(p=>p.nome==nome);
            Checar(plano!=null,"Plano inválido");return plano;
        }
        Plano Vigente(Conta c,long agora){
            var v=c.Vigencias.SingleOrDefault(x=>x.Inicio<=agora && agora<x.Fim);
            return v==null?R.vip[0]:PlanoDe(v.Plano);
        }
        // Guarda no estado autenticado apenas a passagem de um marco VIP.
        // Uma leitura comum não grava. A revisão conta só operações do diário.
        void ObservarVip(Estado s,long agora){
            if(agora<=s.Agora)return;
            long aviso=L.avisoDias*Dia;
            if(s.Pedidos.Values.Any(p=>p.Confirmacao==null && s.Agora<p.Validade && p.Validade<=agora) ||
               s.Contas.Values.Any(c=>c.Vigencias.Any(v=>(s.Agora<v.Fim && v.Fim<=agora) ||
                   (s.Agora<v.Fim-aviso && v.Fim-aviso<=agora)))){
                s.Agora=agora;
                Persistir(s);
            }
        }
        public Beneficio Beneficios(string conta){return ResumoVip(conta).Atual;}
        public ExtratoVip ResumoVip(string conta){
            var s=Consultar();var c=Exigir(s.Contas,conta);
            var p=Vigente(c,s.Agora);
            var resumo=new ExtratoVip{Agora=s.Agora,Historico=c.CreditosVip.AsEnumerable().Reverse().ToList()};
            // Renovação seguida soma o tempo. Uma interrupção por upgrade permanece visível.
            var periodos=new List<Vigencia>();
            foreach(var v in c.Vigencias){
                var anterior=periodos.LastOrDefault();
                if(anterior!=null && anterior.Plano==v.Plano && anterior.Fim==v.Inicio)anterior.Fim=v.Fim;
                else periodos.Add(new Vigencia{Plano=v.Plano,Inicio=v.Inicio,Fim=v.Fim});
            }
            long fim=0;
            foreach(var v in periodos){
                if(v.Fim<=s.Agora)resumo.Encerradas.Add(v);
                else if(v.Inicio>s.Agora)resumo.Proximas.Add(v);
                else fim=v.Fim;
            }
            resumo.Atual=new Beneficio{Plano=Json().Deserialize<Plano>(Json().Serialize(p)),
                Validade=fim,Avisar=fim>0 && fim-s.Agora<=L.avisoDias*Dia};
            return resumo;
        }
        // Prioridade do plano mais alto. Preserva cada segundo do plano anterior.
        void Ativar(Conta c,string nome,int dias,long agora,int centavos,int gp){
            int rank=R.vip.IndexOf(PlanoDe(nome));
            Checar(rank>0 && dias>0 && ((centavos>0 && gp==0) || (gp>0 && centavos==0)),
                "Prazo, origem ou plano inválido");
            var anterior=Vigente(c,agora);
            int ativo=R.vip.IndexOf(anterior);
            long duracao=checked(dias*Dia);
            var fila=c.Vigencias;
            int i=fila.FindIndex(v=>v.Fim>agora && R.vip.IndexOf(PlanoDe(v.Plano))<rank);
            if(i<0)i=fila.Count;
            if(i<fila.Count && fila[i].Inicio<agora){
                var atual=fila[i];var restante=new Vigencia{Plano=atual.Plano,Inicio=agora,Fim=atual.Fim};
                atual.Fim=agora;fila.Insert(++i,restante);
            }
            var inicio=i==0?agora:Math.Max(agora,fila[i-1].Fim);
            checked {
                for(int n=i;n<fila.Count;n++){fila[n].Inicio+=duracao;fila[n].Fim+=duracao;}
                fila.Insert(i,new Vigencia{Plano=nome,Inicio=inicio,Fim=inicio+duracao});
            }
            c.CreditosVip.Add(new CreditoVip{
                Instante=agora,Origem=gp>0?"GP":"sandbox",Anterior=anterior.nome,Plano=nome,
                Acao=ativo==0?"ativacao":ativo==rank?"renovacao":ativo<rank?"upgrade":"downgrade-agendado",
                Dias=dias,Centavos=centavos,GP=gp
            });
        }
        public Evento Solicitar(string op,string conta,string plano){
            return Executar(op,"pedido-sandbox",conta,new object[]{plano},(s,e)=>{
                Exigir(s.Contas,conta);var p=PlanoDe(plano);
                Checar(p.centavos>0,"Plano gratuito");
                s.Pedidos.Add(op,new Pedido{Plano=plano,Conta=conta,Centavos=p.centavos,Dias=R.diasVip,
                    Validade=checked(s.Agora+3600L*L.horasPedido)});
                e.Referencia=op;
            });
        }
        string Assinatura(string pedido,string recibo,int centavos,string moeda,string estado){
            string texto=Json().Serialize(new object[]{pedido,recibo,centavos,moeda,estado});
            return Assinar("confirmacao-simulada",texto);
        }
        // Somente o simulador de gateway no mesmo assembly emite assinaturas.
        internal string SimularRecibo(string pedido,string recibo,int centavos,string moeda="BRL",string estado="pago"){
            return Assinatura(pedido,recibo,centavos,moeda,estado);
        }
        internal Evento Confirmar(string op,string pedido,string recibo,int centavos,string assinatura,
                                string moeda="BRL",string estado="pago"){
            Checar(Confere(Assinatura(pedido,recibo,centavos,moeda,estado),assinatura),"Assinatura inválida");
            return Executar(op,"confirmar-sandbox","gateway",new object[]{pedido,recibo,centavos,moeda,estado},(s,e)=>{
                var p=Exigir(s.Pedidos,pedido);
                Checar(estado=="pago" && moeda=="BRL" && p.Centavos==centavos,"Dados divergentes");
                Checar(p.Confirmacao==null && !s.Confirmacoes.Contains(Id(recibo)),"Confirmação repetida");
                Checar(s.Agora<p.Validade,"Pedido vencido");
                p.Confirmacao=recibo;s.Confirmacoes.Add(recibo);
                Ativar(s.Contas[p.Conta],p.Plano,p.Dias,s.Agora,p.Centavos,0);
                e.Referencia=pedido;
            });
        }
        public Evento LojaGP(string op,string conta,string nome,int dias){
            return Executar(op,"loja-gp",conta,new object[]{nome,dias},(s,e)=>{
                var c=Exigir(s.Contas,conta);
                var oferta=R.lojaGP.SingleOrDefault(x=>x.nome==nome && x.dias==dias);
                Checar(oferta!=null && c.GP>=oferta.gp,"Oferta ou saldo inválido");
                c.GP-=oferta.gp;s.GPConsumido=checked(s.GPConsumido+oferta.gp);
                Registrar(e,"GP",oferta.gp,"conta/"+conta,"loja");
                if(dias>0){
                    Ativar(c,nome,dias,s.Agora,0,oferta.gp);e.Referencia=nome;
                }else{
                    var b=new Bem{Serial=Uid(),Nome=nome,Atributos="Cosmético de teste",Local="origem"};
                    s.Bens.Add(b.Serial,b);Mover(e,b,"origem","entrega/"+conta);e.Referencia=b.Serial;
                }
            });
        }
    }
}
