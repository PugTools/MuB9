using System;
using System.Linq;

namespace B9.Laboratorio
{
    public sealed partial class Motor {
        static void Creditar(Estado s,Evento e,Conta c,long gp,string origem){
            Checar(gp>0,"GP inválido");
            checked {
                c.GP+=gp;s.GPEmitido+=gp;
            }
            Registrar(e,"GP",gp,origem,"conta/"+c.Id);
        }
        // Entradas de atividade e progressão devem vir de uma fonte confiável.
        // Só aceitamos a última hora UTC encerrada. A taxa é a do início da hora.
        internal Evento Atividade(string op,string conta,long horaUtc,int minutos,bool afk){
            return Executar(op,"hora",conta,new object[]{horaUtc,minutos,afk},(s,e)=>{
                var c=Exigir(s.Contas,conta);
                Checar(horaUtc>=0 && horaUtc==s.Agora/3600-1 && !afk && minutos>=L.minutosAtivos &&
                    minutos<=60,"Atividade insuficiente ou fora de prazo");
                string chave=c.Pessoa+"/"+horaUtc;
                Checar(!s.PessoasPorHora.Contains(chave),"Hora já remunerada");
                string dia=(horaUtc/24).ToString(System.Globalization.CultureInfo.InvariantCulture);
                int horas=s.Contas.Values.Where(x=>x.Pessoa==c.Pessoa && x.HorasPorDia.ContainsKey(dia))
                    .Sum(x=>x.HorasPorDia[dia]);
                Checar(horas<L.maxHorasDia,"Limite diário atingido");
                s.PessoasPorHora.Add(chave);
                int anterior;c.HorasPorDia.TryGetValue(dia,out anterior);
                c.HorasPorDia[dia]=anterior+1;c.Horas=checked(c.Horas+1);
                Creditar(s,e,c,Vigente(c,horaUtc*3600).gp,"atividade");
                e.Referencia=horaUtc.ToString(System.Globalization.CultureInfo.InvariantCulture);
            });
        }
        internal Evento SincronizarResets(string op,string conta,int total){
            return Executar(op,"sincronizar-resets",conta,new object[]{total},(s,e)=>{
                var c=Exigir(s.Contas,conta);
                Checar(total>c.Resets,"Contagem de reset inválida");c.Resets=total;
            });
        }
        public Evento Vincular(string op,string conta,string codigo){
            return Executar(op,"vincular",conta,new object[]{codigo},(s,e)=>{
                var c=Exigir(s.Contas,conta);
                var dono=s.Contas.Values.SingleOrDefault(x=>x.Codigo==codigo);
                Checar(dono!=null && dono.Pessoa!=c.Pessoa,"Código inválido");
                Checar(!s.Contas.Values.Any(x=>x.Pessoa==c.Pessoa &&
                    (x.Indicador!=null || x.Horas>0 || x.Resets>0)),"Pessoa já vinculada ou em progresso");
                // Verifica inclusive relações entre contas alternativas.
                var origem=dono;
                for(int n=0;origem!=null;n++){
                    Checar(n<s.Contas.Count && origem.Pessoa!=c.Pessoa,"Ciclo de indicação");
                    var vinculo=s.Contas.Values.FirstOrDefault(x=>x.Pessoa==origem.Pessoa && x.Indicador!=null);
                    origem=vinculo==null?null:s.Contas[vinculo.Indicador];
                }
                c.Indicador=dono.Id;e.Referencia=dono.Id;
            });
        }
        internal Evento PremiarIndicacao(string op,string convidado){
            return Executar(op,"premiar-indicacao","sistema",new object[]{convidado},(s,e)=>{
                var c=Exigir(s.Contas,convidado);
                Checar(c.Indicador!=null && !c.Premiada && !s.ConvidadosPremiados.Contains(c.Pessoa) &&
                    c.Horas>=L.horasIndicacao && c.Resets>=L.resetsIndicacao,"Indicação inelegível");
                var dono=s.Contas[c.Indicador];
                Checar(s.Contas.Values.Where(x=>x.Pessoa==dono.Pessoa).Sum(x=>x.Convites)<L.indicacoesMaximas,
                    "Limite de indicações atingido");
                dono.Convites++;c.Premiada=true;s.ConvidadosPremiados.Add(c.Pessoa);
                CriarPremio(s,e,dono.Id,"indicacao",convidado,L.gpIndicacao,null);
            });
        }
        void CriarPremio(Estado s,Evento e,string conta,string origem,string referencia,long gp,string item){
            var c=Exigir(s.Contas,conta);
            var chave=Id(origem)+"/"+Id(referencia)+"/"+c.Pessoa;
            Checar(!s.FontesPremiadas.Contains(chave) && gp>=0 && (gp>0 || item!=null),"Prêmio inválido ou repetido");
            var premio=new Premio{Id=e.Id,Conta=conta,GP=gp,Origem=origem+"/"+referencia,
                Validade=checked(s.Agora+L.diasPremio*Dia)};
            if(item!=null){
                var b=new Bem{Nome=Rotulo(item),Atributos="Prêmio de teste",Serial=Uid(),Local="origem"};
                s.Bens.Add(b.Serial,b);
                Mover(e,b,"origem","premio/"+e.Id);
                premio.Serial=b.Serial;
            }
            s.Premios.Add(e.Id,premio);s.FontesPremiadas.Add(chave);e.Referencia=e.Id;
        }
        internal Evento Premiar(string op,string conta,string origem,string referencia,long gp,string item=null){
            return Executar(op,"premiar","sistema",new object[]{conta,origem,referencia,gp,item},(s,e)=>{
                Checar(new[]{"evento","boss","ranking","missao","conquista","temporada","compensacao"}.Contains(origem),
                    "Origem não autorizada");
                CriarPremio(s,e,conta,origem,referencia,gp,item);
            });
        }
        public Evento Resgatar(string op,string conta,string premio){
            return Executar(op,"resgatar",conta,new object[]{premio},(s,e)=>{
                var p=Exigir(s.Premios,premio);
                Checar(p.Conta==conta && !p.Resgatado && s.Agora<p.Validade,"Prêmio indisponível");
                if(p.Serial!=null){
                    Espaco(s,conta,1);
                    Mover(e,s.Bens[p.Serial],"premio/"+p.Id,"mochila/"+conta);
                }
                if(p.GP>0)Creditar(s,e,s.Contas[conta],p.GP,"premio/"+p.Id);
                p.Resgatado=true;e.Referencia=p.Id;
            });
        }
    }
}
