using System;
using System.Collections.Generic;
using System.Linq;

namespace B9.Laboratorio
{
    // Não há contrato com o jogo. Valores monetários inteiros, datas UTC em segundos.
    public sealed class Plano {
        public string nome; public int xp, drop, centavos, chaos, baus, gp, farm, loja;
        public decimal zen; public bool tag, mapas, helper;
    }
    public sealed class OfertaGP { public string nome; public int dias, gp; }
    public sealed class Servicos { public int mercadoPct, leilaoPct; public long criarGuild; }
    public sealed class Regras {
        public string ambiente; public bool pagamentos; public int diasVip;
        public List<Plano> vip; public Servicos servicos; public List<OfertaGP> lojaGP;
    }
    public sealed class Limites {
        public string ambiente; public long zenInventario,zenBanco,precoMaximo;
        public int espacos,minutosAtivos,maxHorasDia,horasIndicacao,resetsIndicacao,gpIndicacao,indicacoesMaximas,
                   avisoDias,horasPedido,diasPremio,diasMaxLeilao;
        public string[] joias; public int[] tamanhos;
    }
    public sealed class Conta {
        public string Id, Pessoa, Indicador, Codigo, Guilda;
        public long Zen, Banco, GP;
        public int Horas, Resets, Convites;
        public bool Premiada;
        public Dictionary<string,int> HorasPorDia = new Dictionary<string,int>();
        public List<Vigencia> Vigencias = new List<Vigencia>();
        public List<CreditoVip> CreditosVip = new List<CreditoVip>();
    }
    public sealed class Vigencia { public string Plano; public long Inicio,Fim; }
    public sealed class Beneficio { public Plano Plano; public long Validade; public bool Avisar; }
    // Histórico por conta. Não contém HMACs, identificadores de recibos ou dados de terceiros.
    public sealed class CreditoVip {
        public long Instante;
        public string Origem,Acao,Anterior,Plano;
        public int Dias,Centavos,GP;
    }
    public sealed class ExtratoVip {
        public long Agora;
        public Beneficio Atual;
        public List<Vigencia> Proximas = new List<Vigencia>();
        public List<Vigencia> Encerradas = new List<Vigencia>();
        public List<CreditoVip> Historico;
    }
    public sealed class Pedido {
        public string Conta,Plano,Confirmacao;
        public int Centavos,Dias;
        public long Validade;
    }
    public sealed class Bem {
        public string Serial,Nome,Atributos,Local,Joia;
        public int Pacote;
    }
    public sealed class Premio {
        public string Id,Conta,Origem,Serial;
        public long GP,Validade;
        public bool Resgatado;
    }
    public sealed class Anuncio {
        public string Id,Serial,Vendedor,Comprador;
        public long Preco,Lance,Fim,Taxa,Fechado;
        public int Percentual;
        public string Situacao = "aberto";
    }
    public sealed class Guilda {
        public string Nome,Mestre;
        public Dictionary<string,string> Papeis = new Dictionary<string,string>();
        public List<string> Convites = new List<string>();
        public List<string> Aliados = new List<string>();
        public List<string> Propostas = new List<string>();
        public Dictionary<string,long> Objetivos = new Dictionary<string,long>();
    }
    public sealed class Movimento {
        public string Moeda,De,Para; public long Quantidade;
    }
    public sealed class Evento {
        public string Id,Acao,Ator,Impressao,Referencia;
        public long Instante;
        public List<Movimento> Movimentos = new List<Movimento>();
    }
    public sealed class Estado {
        public string Ambiente="homologacao";
        public long Revisao,Agora,ZenEmitido,ZenConsumido,GPEmitido,GPConsumido;
        public Dictionary<string,Conta> Contas = new Dictionary<string,Conta>();
        public Dictionary<string,Bem> Bens = new Dictionary<string,Bem>();
        public Dictionary<string,Premio> Premios = new Dictionary<string,Premio>();
        public Dictionary<string,Anuncio> Mercado = new Dictionary<string,Anuncio>();
        public Dictionary<string,Guilda> Guildas = new Dictionary<string,Guilda>();
        public Dictionary<string,Pedido> Pedidos = new Dictionary<string,Pedido>();
        public Dictionary<string,Evento> Diario = new Dictionary<string,Evento>();
        public List<string> PessoasPorHora = new List<string>();
        public List<string> ConvidadosPremiados = new List<string>();
        public List<string> Confirmacoes = new List<string>();
        public List<string> FontesPremiadas = new List<string>();
        public List<string> ObjetivosRegistrados = new List<string>();
        public long SaldoJoia(string conta,string joia){
            return Bens.Values.Where(x=>x.Local=="banco/"+conta && x.Joia==joia).Sum(x=>(long)Math.Max(1,x.Pacote));
        }
        public IEnumerable<Anuncio> Buscar(string termo,long maximo,bool vendidos){
            string estado=vendidos?"vendido":"aberto";
            return Mercado.Values.Where(a=>a.Situacao==estado && Math.Max(a.Lance,a.Preco)<=maximo &&
                (vendidos || a.Fim==0 || a.Fim>Agora) &&
                (Bens[a.Serial].Nome+" "+Bens[a.Serial].Atributos).IndexOf(termo,StringComparison.OrdinalIgnoreCase)>=0)
                .OrderByDescending(a=>a.Fechado).ThenBy(a=>a.Preco).ThenBy(a=>a.Id);
        }
        public IEnumerable<Guilda> Classificacao(string objetivo){
            return Guildas.Values.Where(g=>g.Objetivos.ContainsKey(objetivo))
                .OrderByDescending(g=>g.Objetivos[objetivo]).ThenBy(g=>g.Nome,StringComparer.Ordinal);
        }
        public IEnumerable<Evento> Historico(string conta){
            return Diario.Values.Where(e=>e.Ator==conta || e.Movimentos.Any(m=>
                m.De.EndsWith("/"+conta,StringComparison.Ordinal) || m.Para.EndsWith("/"+conta,StringComparison.Ordinal)))
                .OrderByDescending(e=>e.Instante).ThenBy(e=>e.Id,StringComparer.Ordinal);
        }
        public long Escrow(){return Mercado.Values.Where(a=>a.Situacao=="aberto").Sum(a=>a.Lance);}
        public long Circulacao(){return checked(Contas.Values.Sum(c=>checked(c.Zen+c.Banco))+Escrow());}
    }
}
