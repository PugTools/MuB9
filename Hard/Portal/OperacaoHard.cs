using System;
using System.IO;
using System.Globalization;
using System.Net;
using System.Net.NetworkInformation;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Text.RegularExpressions;

// A rota que chama este método exige autorização administrativa em cada pedido.
// Dados agregados em memória. Sem retorno de nomes de usuários, endereços ou linhas de log.
internal static partial class Portal {
    static readonly object OpLock = new object();
    static DateTime OpAte;
    static object OpUltimo;

    static object OperacaoHard() {
        if(TestMode) return new { teste=true };
        lock(OpLock) {
            if(OpUltimo!=null && DateTime.UtcNow<OpAte) return OpUltimo;
            var inicio=DateTime.UtcNow;
            var avisos=new List<string>();
            var servicos=OpServicos(avisos);
            var patrimonio=OpLer(OpPatrimonio, "Distribuição de Zen indisponível.", avisos);
            var atividade=OpLer(OpAtividade, "Contadores de mercado, eventos e moedas indisponíveis.", avisos);
            var castelo=OpLer(OpCastelo, "Movimento da tesouraria do castelo indisponível.", avisos);
            var caca=OpLer(OpCaca, "Registros de caça indisponíveis.", avisos);
            if(patrimonio!=null && patrimonio.Any(p=>Convert.ToInt32(p["faixa"])<0))
                avisos.Add("Há cadastros repetidos, saldos inconsistentes ou valores sem conta. Confira as faixas de revisão.");
            if(atividade!=null && atividade.Count==1 && Convert.ToInt64(atividade[0]["moedasInvalidas"])>0)
                avisos.Add("Há saldos de moeda negativos ou ausentes. Confira a loja antes de usar os totais.");
            var registros=OpRegistros(avisos);
            var bancoZen=OpLer(@"SELECT CONVERT(char(10),CriadoUTC,23) dia,
                COUNT_BIG(*) movimentos,SUM(CASE WHEN Sentido=1 THEN CONVERT(bigint,Quantidade) ELSE 0 END) depositos,
                SUM(CASE WHEN Sentido=2 THEN CONVERT(bigint,Quantidade) ELSE 0 END) saques
                FROM dbo.B9ZenRecibo WHERE CriadoUTC>=DATEADD(day,-29,CONVERT(date,SYSUTCDATETIME()))
                AND CriadoUTC<=SYSUTCDATETIME() GROUP BY CONVERT(char(10),CriadoUTC,23) ORDER BY dia DESC",
                "Sem acesso aos recibos do operador de Zen.",avisos);
            var filaMundo=OpFila(inicio,avisos);
            OpUltimo=new {
                teste=false,utc=inicio.ToString("o",CultureInfo.InvariantCulture),
                servicos=servicos, patrimonio=patrimonio, atividade=atividade, castelo=castelo,
                caca=caca, registros=registros, avisos=avisos,bancoZen,filaMundo
            };
            OpAte=DateTime.UtcNow.AddSeconds(15);
            return OpUltimo;
        }
    }

    static List<Dictionary<string,object>> OpLer(string sql,string mensagem,List<string> avisos) {
        try { return Rows("SET DEADLOCK_PRIORITY LOW; SET LOCK_TIMEOUT 700; "+sql); }
        catch(System.Data.SqlClient.SqlException) { avisos.Add(mensagem); }
        catch(InvalidOperationException) { avisos.Add(mensagem); }
        return null;
    }

    // Concilie a partir de uma união de fontes. Juntar diretamente as linhas de
    // personagem e de baús repetiria o saldo de cada um pelo tamanho da outra tabela.
    const string OpPatrimonio=@"
    ;WITH fontes AS (
      SELECT memb___id AS loginId, 1 AS cadastro, CAST(0 AS bigint) AS saldo FROM dbo.MEMB_INFO
      UNION ALL SELECT AccountID,0,CONVERT(bigint,Money) FROM dbo.[Character]
      UNION ALL SELECT AccountID,0,CONVERT(bigint,Money) FROM dbo.warehouse
      UNION ALL SELECT AccountID,0,CONVERT(bigint,Money) FROM dbo.ExtWarehouse
    ), grupos AS (
      SELECT loginId,SUM(CONVERT(bigint,cadastro)) AS cadastros, SUM(saldo) AS zen,
          MAX(CASE WHEN saldo<0 OR saldo IS NULL THEN 1 ELSE 0 END) AS invalida
      FROM fontes GROUP BY loginId
    ), perfil AS (
      SELECT CASE WHEN cadastros=0 OR NULLIF(LTRIM(RTRIM(loginId)),'') IS NULL THEN -3
             WHEN cadastros>1 THEN -2 WHEN invalida=1 THEN -1
             WHEN zen=0 THEN 0 WHEN zen<1000000 THEN 1 WHEN zen<10000000 THEN 2
             WHEN zen<100000000 THEN 3 WHEN zen<500000000 THEN 4 ELSE 5 END AS faixa,
             CASE WHEN invalida=0 THEN zen END AS total
      FROM grupos
    )
    SELECT faixa,COUNT_BIG(*) AS grupos,
        CASE WHEN COUNT_BIG(total)=COUNT_BIG(*) THEN SUM(CONVERT(decimal(38,0),total)) END AS zen
    FROM perfil GROUP BY faixa ORDER BY faixa";

    const string OpAtividade=@"
    SELECT
      (SELECT COUNT_BIG(*) FROM dbo.PersonalShopRenewalList) AS lojas,
      (SELECT COUNT_BIG(*) FROM dbo.PShopItemValue) AS precos,
      (SELECT SUM(CONVERT(bigint,[Value])) FROM dbo.PShopItemValue) AS valor,
      (SELECT SUM(CONVERT(bigint,JoBValue)) FROM dbo.PShopItemValue) AS joB,
      (SELECT SUM(CONVERT(bigint,JoSValue)) FROM dbo.PShopItemValue) AS joS,
      (SELECT SUM(CONVERT(bigint,JoCValue)) FROM dbo.PShopItemValue) AS joC,
      (SELECT COUNT_BIG(*) FROM dbo.EventEntryCount) AS registrosEvento,
      (SELECT SUM(CONVERT(bigint,EntryCount)) FROM dbo.EventEntryCount) AS entradas,
      (SELECT COUNT_BIG(*) FROM dbo.CashShopData) AS registrosLoja,
      (SELECT SUM(CONVERT(bigint,GoblinPoint)) FROM dbo.CashShopData) AS gp,
      (SELECT SUM(CONVERT(bigint,WCoinC)) FROM dbo.CashShopData) AS wcoinC,
      (SELECT SUM(CONVERT(bigint,WCoinP)) FROM dbo.CashShopData) AS wcoinP,
      (SELECT COUNT_BIG(*) FROM dbo.CashShopData WHERE GoblinPoint<0 OR WCoinC<0 OR WCoinP<0
             OR GoblinPoint IS NULL OR WCoinC IS NULL OR WCoinP IS NULL) AS moedasInvalidas,
      (SELECT SUM(CONVERT(bigint,RuudMoney)) FROM dbo.[Character]) AS ruud,
      (SELECT SUM(CONVERT(bigint,ResetCount)) FROM dbo.[Character]) AS resets";

    const string OpCastelo=@"
    DECLARE @agora datetime=GETDATE();
    SELECT CONVERT(char(10),LOG_DATE,23) AS dia, COUNT_BIG(*) AS lancamentos,
           SUM(CASE WHEN MONEY_CHANGE>0 THEN CONVERT(decimal(30,4),MONEY_CHANGE) ELSE 0 END) AS entrada,
           SUM(CASE WHEN MONEY_CHANGE<0 THEN -CONVERT(decimal(30,4),MONEY_CHANGE) ELSE 0 END) AS saida,
           SUM(CONVERT(decimal(30,4),MONEY_CHANGE)) AS liquido
    FROM dbo.MuCastle_MONEY_STATISTICS
    WHERE LOG_DATE>=DATEADD(day,-29,CONVERT(date,@agora)) AND LOG_DATE<=@agora
    GROUP BY CONVERT(char(10),LOG_DATE,23) ORDER BY dia DESC";

    const string OpCaca=@"
    DECLARE @hoje date=CONVERT(date,GETDATE());
    ;WITH salvos AS (
      SELECT TRY_CONVERT(date, CONCAT(mYear,'-',mMonth,'-',mDay),23) AS dia,
             HuntingAccrueSecond,MonsterKillCount,AccrueExp
      FROM dbo.T_HuntingRecord WHERE mYear BETWEEN YEAR(DATEADD(day,-29,@hoje)) AND YEAR(@hoje)
    )
    SELECT CONVERT(char(10),dia,23) AS dia, COUNT_BIG(*) AS registros,
          SUM(CONVERT(bigint,HuntingAccrueSecond)) AS segundos,
          SUM(CONVERT(bigint,MonsterKillCount)) AS abates,
          SUM(CONVERT(decimal(38,0),AccrueExp)) AS experiencia
    FROM salvos WHERE dia BETWEEN DATEADD(day,-29,@hoje) AND @hoje
    GROUP BY dia ORDER BY dia DESC";

    // Processos com o mesmo nome podem pertencer a mundos diferentes.
    static List<object> OpServicos(List<string> avisos) {
        var lista=new List<object>();
        IPEndPoint[] tcp=null,udp=null;
        try {
            var rede=IPGlobalProperties.GetIPGlobalProperties();
            tcp=rede.GetActiveTcpListeners();
            udp=rede.GetActiveUdpListeners();
        } catch(NetworkInformationException) { avisos.Add("A leitura das portas ficou incompleta."); }
        foreach(var nome in new[]{"DataServer","EXDataServer","JoinServer","ConnectServer","ChatServer","GameServer","GameServerCS"}){
            bool mundo=nome=="GameServer" || nome=="GameServerCS";
            string proc=mundo?"GameServer":nome;
            string arq=Path.Combine(Server,nome,proc+".exe");
            string ini=Path.Combine(nome,mundo?@"DATA\GameServerInfo - Common.dat":nome+".ini");
            string campo=mundo?"ServerPort":nome+(nome=="ConnectServer"||nome=="ChatServer"?"PortTCP":"Port");
            int? porta=null,portaUdp=null;
            int quantidade=0;
            string desde=null;
            long? memoria=null;
            int? jogadores=null,ataques=null,lojas=null,criaturas=null,limite=null,fila=null;
            bool parcial=false;
            try {
                porta=Port(ini,campo);
                if(nome=="ConnectServer")portaUdp=Port(ini,"ConnectServerPortUDP");
                foreach(var p in Process.GetProcessesByName(proc))using(p){
                    try{
                        if(!String.Equals(p.MainModule.FileName,arq,StringComparison.OrdinalIgnoreCase))continue;
                        quantidade++;
                        desde=p.StartTime.ToUniversalTime().ToString("o",CultureInfo.InvariantCulture);
                        memoria=p.WorkingSet64/1048576;
                        if(mundo){
                            var titulo=TituloMundo(p);
                            var q=Regex.Match(titulo,@"QSize\s*:\s*(\d+)");
                            if(q.Success)fila=Int32.Parse(q.Groups[1].Value);
                            Match m=Regex.Match(titulo,@"PlayerCount\s*:\s*(\d+)/\d+\)\s*\(OffAttack:\s*(\d+)\s*-\s*OffStore:\s*(\d+)\)\s*\(MonsterCount\s*:\s*(\d+)/(\d+)\)");
                            if(m.Success){
                                jogadores=Int32.Parse(m.Groups[1].Value);
                                ataques=Int32.Parse(m.Groups[2].Value);
                                lojas=Int32.Parse(m.Groups[3].Value);
                                criaturas=Int32.Parse(m.Groups[4].Value);
                                limite=Int32.Parse(m.Groups[5].Value);
                            }
                        }
                    } catch (InvalidOperationException) { parcial=true; }
                      catch (System.ComponentModel.Win32Exception) { parcial=true; }
                }
            } catch(Exception) { parcial=true; }
            bool? escuta=OpEscuta(tcp,porta), datagrama=OpEscuta(udp,portaUdp);
            if(parcial) avisos.Add(nome+" com leitura incompleta.");
            else if(quantidade!=1)avisos.Add(nome+(quantidade==0?" sem processo identificado.":" com processos duplicados."));
            else if(escuta==false || datagrama==false)avisos.Add(nome+" sem uma das portas locais esperadas.");
            if(mundo && quantidade==1 && !jogadores.HasValue)avisos.Add(nome+" sem contadores de jogadores disponíveis.");
            if(mundo && limite.HasValue && criaturas>=limite)avisos.Add(nome+" no limite de monstros.");
            bool unico=quantidade==1 && !parcial;
            lista.Add(new {nome=nome, mundo=mundo, instancias=parcial?(int?)null:quantidade,porta=porta,udp=portaUdp,
                tcpAtivo=escuta,udpAtivo=datagrama,desde=unico?desde:null,memoria=unico?memoria:null,
                jogadores=unico?jogadores:null,ataques=unico?ataques:null,lojas=unico?lojas:null,
                fila=unico?fila:null,criaturas=unico?criaturas:null,limite=unico?limite:null});
        }
        return lista;
    }

    sealed class JanelaFila {
        public JanelaFila(){}
        public string inicio {get;set;}
        public string fim {get;set;}
        public string picoEm {get;set;}
        public int amostras {get;set;}
        public int cliente {get;set;}
        public int comFila {get;set;}
        public int pico {get;set;}
        public double media {get;set;}
    }
    static object OpFila(DateTime agora,List<string> avisos){
        var janelas=new List<JanelaFila>();
        try{
            var dir=new DirectoryInfo(Path.Combine(Root,"Monitoramento"));
            if(!dir.Exists)return janelas;
            if((dir.Attributes&FileAttributes.ReparsePoint)!=0)throw new InvalidDataException();
            var leitor=new System.Web.Script.Serialization.JavaScriptSerializer{MaxJsonLength=2048};
            foreach(var dia in new[]{agora.ToLocalTime().AddDays(-1),agora.ToLocalTime()}){
                var f=new FileInfo(Path.Combine(dir.FullName,dia.ToString("yyyyMMdd",CultureInfo.InvariantCulture)+"-fila.jsonl"));
                if(!f.Exists)continue;
                if((f.Attributes&FileAttributes.ReparsePoint)!=0)throw new InvalidDataException();
                using(var stream=new FileStream(f.FullName,FileMode.Open,FileAccess.Read,FileShare.ReadWrite)){
                    long tamanho=stream.Length;
                    if(tamanho>131072)stream.Seek(tamanho-131072,SeekOrigin.Begin);
                    using(var sr=new StreamReader(stream)){
                        if(tamanho>131072)sr.ReadLine();
                        string linha;
                        while((linha=sr.ReadLine())!=null){
                            if(linha.Length>2048||!linha.EndsWith("}"))continue;
                            var j=leitor.Deserialize<JanelaFila>(linha);
                            DateTimeOffset fim,ini,pico;
                            if(j==null||!DateTimeOffset.TryParseExact(j.fim,"o",CultureInfo.InvariantCulture,DateTimeStyles.None,out fim)||
                               !DateTimeOffset.TryParseExact(j.inicio,"o",CultureInfo.InvariantCulture,DateTimeStyles.None,out ini)||
                               !DateTimeOffset.TryParseExact(j.picoEm,"o",CultureInfo.InvariantCulture,DateTimeStyles.None,out pico)||
                               ini>pico||pico>fim||fim.UtcDateTime>agora||fim.UtcDateTime<agora.AddMinutes(-15)||
                               j.amostras<=0||j.cliente<0||j.comFila<0||j.comFila>j.amostras||j.cliente>j.amostras||
                               j.pico<0||j.media<0||j.media>j.pico)continue;
                            janelas.Add(j);
                        }
                    }
                }
            }
        }catch(Exception){avisos.Add("Leitura parcial das amostras da fila.");}
        janelas.Reverse();
        return janelas.Take(60).ToArray();
    }
    static bool? OpEscuta(IPEndPoint[] rede,int? porta){
        if(rede==null || !porta.HasValue)return null;
        return rede.Any(p=>p.Port==porta.Value && (p.Address.Equals(IPAddress.Loopback) || p.Address.Equals(IPAddress.Any)));
    }

    // Só conta linhas completas. Sem decodificar conteúdo de mensagens ou enviar dados brutos.
    static List<object> OpRegistros(List<string> avisos) {
        const int teto=2*1024*1024;
        var result=new List<object>();
        var hoje=DateTime.Now.ToString("yyyy-MM-dd",CultureInfo.InvariantCulture);
        byte[] buffer=new byte[32768];
        foreach(string mundo in new[]{"GameServer","GameServerCS"}){
            foreach(string area in new[]{"TRADE","CHAOS_MIX","CASH_SHOP","COMMAND","HACK"}){
                int? linhas=null;
                bool parcial=false;
                try {
                    string dir=Path.Combine(Server,mundo,area+"_LOG");
                    string file=Path.Combine(dir,hoje+".txt");
                    if((File.GetAttributes(dir)&FileAttributes.ReparsePoint)!=0 ||
                       (File.GetAttributes(file)&FileAttributes.ReparsePoint)!=0)throw new IOException();
                    using(var f=new FileStream(file,FileMode.Open,FileAccess.Read,FileShare.ReadWrite|FileShare.Delete)){
                        long tam=f.Length;
                        parcial=tam>teto;
                        if(parcial)f.Position=tam-teto;
                        int total=0;
                        while(f.Position<tam){
                            int l=f.Read(buffer,0,(int)Math.Min(buffer.Length,tam-f.Position));
                            if(l==0){parcial=true;break;}
                            for(int i=0;i<l;i++)if(buffer[i]==10)total++;
                        }
                        linhas=total;
                    }
                } catch(IOException) {} catch(UnauthorizedAccessException) {}
                if(area=="HACK" && linhas>0)avisos.Add(mundo+" possui linhas de segurança hoje. Examine o arquivo local antes de interpretar o sinal.");
                result.Add(new {mundo=mundo,area=area,linhas=linhas,parcial=parcial,dia=hoje});
            }
        }
        return result;
    }
}
