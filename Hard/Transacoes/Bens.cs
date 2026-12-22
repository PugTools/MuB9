using System;
using System.Linq;

namespace B9.Laboratorio
{
    public sealed partial class Motor {
        // Exclusivo para criar dados sintéticos no laboratório.
        internal Evento SimularBem(string op,string conta,string nome,string atributos,string joia=null){
            return Executar(op,"bem-teste",conta,new object[]{nome,atributos,joia},(s,e)=>{
                Exigir(s.Contas,conta);
                Checar(joia==null || L.joias.Contains(joia),"Joia desconhecida");
                var b=new Bem{Nome=Rotulo(nome),Atributos=Rotulo(atributos),Serial=Uid(),Joia=joia,Local="origem"};
                s.Bens.Add(b.Serial,b);
                Mover(e,b,"origem","mochila/"+conta);
                e.Referencia=b.Serial;
            });
        }
        public Evento Joia(string op,string conta,string acao,string serial,string para=null){
            return Executar(op,"joia-"+acao,conta,new object[]{serial,para},(s,e)=>{
                Exigir(s.Contas,conta);
                var b=Exigir(s.Bens,serial);
                Checar(b.Joia!=null && (acao=="transferir" || para==null),"Operação inválida");
                switch(acao){
                    case "depositar":Mover(e,b,"mochila/"+conta,"banco/"+conta);break;
                    case "sacar":Mover(e,b,"banco/"+conta,"mochila/"+conta);break;
                    case "transferir":
                        var d=Exigir(s.Contas,para);
                        Mover(e,b,"banco/"+conta,"banco/"+d.Id);break;
                    default:throw new InvalidOperationException("Operação desconhecida");
                }
                e.Referencia=b.Serial;
            });
        }
        public Evento Agrupar(string op,string conta,string joia,int n){
            return Executar(op,"agrupar",conta,new object[]{joia,n},(s,e)=>{
                Exigir(s.Contas,conta);
                Checar(L.joias.Contains(joia) && L.tamanhos.Contains(n),"Pacote inválido");
                string banco="banco/"+conta;
                var unidades=s.Bens.Values.Where(b=>b.Local==banco && b.Joia==joia && b.Pacote==0)
                    .OrderBy(b=>b.Serial,StringComparer.Ordinal).Take(n).ToArray();
                Checar(unidades.Length==n,"Joias soltas insuficientes");
                string serial=Uid();
                var pack=new Bem{Serial=serial,Nome=joia,Atributos="Pacote x"+n,Local="origem",Joia=joia,Pacote=n};
                s.Bens.Add(serial,pack);
                Mover(e,pack,"origem",banco);
                foreach(var b in unidades)Mover(e,b,banco,"pacote/"+serial);
                e.Referencia=serial;
            });
        }
        public Evento Desfazer(string op,string conta,string serial){
            return Executar(op,"desfazer",conta,new object[]{serial},(s,e)=>{
                string banco="banco/"+conta;
                var pacote=Exigir(s.Bens,serial);
                Checar(pacote.Local==banco && pacote.Pacote>0,"Pacote indisponível");
                foreach(var b in s.Bens.Values.Where(x=>x.Local=="pacote/"+serial).ToArray())
                    Mover(e,b,"pacote/"+serial,banco);
                // Preserva o rótulo para consultar vendas antigas do pacote desfeito.
                Mover(e,pacote,banco,"arquivo/"+serial);
                e.Referencia=serial;
            });
        }
        public Evento Recolher(string op,string conta,string serial){
            return Executar(op,"recolher",conta,new object[]{serial},(s,e)=>{
                Exigir(s.Contas,conta);
                Mover(e,Exigir(s.Bens,serial),"entrega/"+conta,"mochila/"+conta);
                e.Referencia=serial;
            });
        }
        public Evento Anunciar(string op,string conta,string serial,long preco,int diasLeilao=0){
            return Executar(op,"anunciar",conta,new object[]{serial,preco,diasLeilao},(s,e)=>{
                Exigir(s.Contas,conta);
                var b=Exigir(s.Bens,serial);
                Checar(preco>0 && preco<=L.precoMaximo && diasLeilao>=0 && diasLeilao<=L.diasMaxLeilao,
                    "Preço ou prazo inválido");
                var a=new Anuncio{Id=op,Vendedor=conta,Serial=serial,Preco=preco,
                    Percentual=diasLeilao==0?R.servicos.mercadoPct:R.servicos.leilaoPct,
                    Fim=diasLeilao==0?0:checked(s.Agora+Dia*diasLeilao)};
                string de=b.Joia!=null && b.Local=="banco/"+conta ? b.Local : "mochila/"+conta;
                Mover(e,b,de,"mercado/"+op);
                s.Mercado.Add(op,a);e.Referencia=op;
            });
        }
        public Evento Cancelar(string op,string conta,string anuncio){
            return Executar(op,"cancelar",conta,new object[]{anuncio},(s,e)=>{
                var a=Exigir(s.Mercado,anuncio);
                Checar(a.Situacao=="aberto" && a.Vendedor==conta && a.Lance==0 &&
                    (a.Fim==0 || s.Agora<a.Fim),"Cancelamento indisponível");
                Devolver(s,e,a,"cancelado");
            });
        }
        static void Devolver(Estado s,Evento e,Anuncio a,string motivo){
            Mover(e,s.Bens[a.Serial],"mercado/"+a.Id,"entrega/"+a.Vendedor);
            a.Fechado=s.Agora;a.Situacao=motivo;e.Referencia=a.Id;
        }
        static long Taxa(long zen,int pct){
            return checked((long)Decimal.Ceiling(zen*(decimal)pct/100));
        }
        static void Liquidar(Estado s,Evento e,Anuncio a){
            a.Taxa=Taxa(a.Lance,a.Percentual);
            long liquido=a.Lance-a.Taxa;
            checked {
                s.Contas[a.Vendedor].Banco+=liquido;
                s.ZenConsumido+=a.Taxa;
            }
            Registrar(e,"Zen",liquido,"reserva/"+a.Id,"banco/"+a.Vendedor);
            Registrar(e,"Zen",a.Taxa,"reserva/"+a.Id,"taxas");
            Mover(e,s.Bens[a.Serial],"mercado/"+a.Id,"entrega/"+a.Comprador);
            a.Fechado=s.Agora;a.Situacao="vendido";e.Referencia=a.Id;
        }
        void Ofertar(Estado s,Evento e,Anuncio a,string conta,long valor){
            var c=Exigir(s.Contas,conta);
            Checar(a.Situacao=="aberto" && c.Pessoa!=s.Contas[a.Vendedor].Pessoa,"Venda indisponível");
            Checar(valor>=a.Preco && valor>a.Lance && valor<=L.precoMaximo,"Lance inválido");
            if(a.Comprador!=null){
                var anterior=s.Contas[a.Comprador];
                anterior.Banco=checked(anterior.Banco+a.Lance);
                Registrar(e,"Zen",a.Lance,"reserva/"+a.Id,"banco/"+anterior.Id);
            }
            Checar(c.Banco>=valor,"Saldo insuficiente");
            c.Banco-=valor;
            Registrar(e,"Zen",valor,"banco/"+conta,"reserva/"+a.Id);
            a.Comprador=conta;a.Lance=valor;e.Referencia=a.Id;
        }
        public Evento Comprar(string op,string conta,string anuncio,long precoEsperado){
            return Executar(op,"comprar",conta,new object[]{anuncio,precoEsperado},(s,e)=>{
                var a=Exigir(s.Mercado,anuncio);
                Checar(a.Fim==0 && precoEsperado==a.Preco,"Preço ou modalidade divergente");
                Ofertar(s,e,a,conta,precoEsperado);
                Liquidar(s,e,a);
            });
        }
        public Evento Lance(string op,string conta,string anuncio,long valor){
            return Executar(op,"lance",conta,new object[]{anuncio,valor},(s,e)=>{
                var a=Exigir(s.Mercado,anuncio);
                Checar(a.Fim>s.Agora,"Leilão indisponível");
                Ofertar(s,e,a,conta,valor);
            });
        }
        internal Evento EncerrarLeilao(string op,string anuncio){
            return Executar(op,"encerrar","sistema",new object[]{anuncio},(s,e)=>{
                var a=Exigir(s.Mercado,anuncio);
                Checar(a.Fim>0 && s.Agora>=a.Fim && a.Situacao=="aberto","Leilão indisponível");
                if(a.Lance==0) Devolver(s,e,a,"expirado");else Liquidar(s,e,a);
            });
        }
    }
}
