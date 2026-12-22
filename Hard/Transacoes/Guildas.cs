using System;
using System.Linq;

namespace B9.Laboratorio
{
    public sealed partial class Motor {
        static Guilda Autorizar(Estado s,string conta,params string[] papeis){
            var membro=Exigir(s.Contas,conta);
            var g=Exigir(s.Guildas,membro.Guilda);
            Checar(papeis.Contains(g.Papeis[conta]),"Permissão insuficiente");
            return g;
        }
        public Evento Fundar(string op,string conta,string nome){
            return Executar(op,"fundar",conta,new object[]{nome},(s,e)=>{
                var c=Exigir(s.Contas,conta);
                Checar(Id(nome).Length<=8 && c.Guilda==null && !s.Guildas.ContainsKey(nome) &&
                    c.Banco>=R.servicos.criarGuild,"Nome, vínculo ou saldo inválido");
                c.Banco-=R.servicos.criarGuild;
                s.ZenConsumido=checked(s.ZenConsumido+R.servicos.criarGuild);
                Registrar(e,"Zen",R.servicos.criarGuild,"banco/"+conta,"taxas");
                var g=new Guilda{Nome=nome,Mestre=conta};
                g.Papeis.Add(conta,"mestre");c.Guilda=nome;
                s.Guildas.Add(nome,g);e.Referencia=nome;
            });
        }
        public Evento Convidar(string op,string conta,string alvo){
            return Executar(op,"convidar",conta,new object[]{alvo},(s,e)=>{
                var g=Autorizar(s,conta,"mestre","oficial");
                Checar(Exigir(s.Contas,alvo).Guilda==null && !g.Convites.Contains(alvo),"Convite indisponível");
                g.Convites.Add(alvo);e.Referencia=alvo;
            });
        }
        public Evento Entrar(string op,string conta,string nome){
            return Executar(op,"entrar",conta,new object[]{nome},(s,e)=>{
                var c=Exigir(s.Contas,conta);var g=Exigir(s.Guildas,nome);
                Checar(c.Guilda==null && g.Convites.Contains(conta),"Convite ausente");
                foreach(var outra in s.Guildas.Values)outra.Convites.Remove(conta);
                c.Guilda=nome;g.Papeis.Add(conta,"membro");e.Referencia=nome;
            });
        }
        public Evento Cargo(string op,string conta,string alvo,string papel){
            return Executar(op,"cargo",conta,new object[]{alvo,papel},(s,e)=>{
                var g=Autorizar(s,conta,"mestre");
                Checar(conta!=alvo && g.Papeis.ContainsKey(alvo) &&
                    new[]{"oficial","membro","expulsar"}.Contains(papel),"Cargo ou alvo inválido");
                if(papel=="expulsar"){g.Papeis.Remove(alvo);s.Contas[alvo].Guilda=null;}
                else g.Papeis[alvo]=papel;
                e.Referencia=alvo+"/"+papel;
            });
        }
        public Evento Alianca(string op,string conta,string outra,bool aceitar){
            return Executar(op,"alianca",conta,new object[]{outra,aceitar},(s,e)=>{
                var g=Autorizar(s,conta,"mestre");var destino=Exigir(s.Guildas,outra);
                Checar(destino!=g && !g.Aliados.Contains(outra),"Aliança inválida");
                if(aceitar){
                    Checar(g.Propostas.Remove(outra),"Proposta inexistente");
                    g.Aliados.Add(outra);destino.Aliados.Add(g.Nome);
                }else{
                    Checar(!destino.Propostas.Contains(g.Nome) && !g.Propostas.Contains(outra),"Proposta duplicada");
                    destino.Propostas.Add(g.Nome);
                }
                e.Referencia=outra;
            });
        }
        public Evento BauGuilda(string op,string conta,string serial,bool retirar){
            return Executar(op,"bau-guilda",conta,new object[]{serial,retirar},(s,e)=>{
                var g=retirar?Autorizar(s,conta,"mestre","oficial"):Autorizar(s,conta,"mestre","oficial","membro");
                var b=Exigir(s.Bens,serial);
                string bau="guilda/"+g.Nome,mochila="mochila/"+conta;
                if(retirar)Mover(e,b,bau,mochila);else Mover(e,b,mochila,bau);
                e.Referencia=g.Nome;
            });
        }
        internal Evento Resultado(string op,string guilda,string objetivo,string ocorrencia,long pontos){
            return Executar(op,"resultado","sistema",new object[]{guilda,objetivo,ocorrencia,pontos},(s,e)=>{
                var g=Exigir(s.Guildas,guilda);string chave=guilda+"/"+Id(objetivo)+"/"+Id(ocorrencia);
                Checar(new[]{"castle","arca","guerra","missao","conquista"}.Contains(objetivo)
                    && pontos>0 && !s.ObjetivosRegistrados.Contains(chave),"Resultado inválido ou repetido");
                long atual;g.Objetivos.TryGetValue(objetivo,out atual);
                g.Objetivos[objetivo]=checked(atual+pontos);
                s.ObjetivosRegistrados.Add(chave);e.Referencia=chave;
            });
        }
    }
}
