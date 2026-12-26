using System;
using System.IO;
using System.Linq;
using System.Text;
using System.Data;
using System.Data.SqlClient;
using System.Collections.Generic;
using System.Globalization;
using System.Text.RegularExpressions;
using System.Threading;

internal static partial class Portal {
    // O mesmo lote SQL é usado pelo agendador e pelos formulários. O navegador não escolhe a conta.
    static readonly string[] AcoesCentral={"programar","desativar","premiar","resgatar","depositar","sacar","transferir","agrupar","desfazer","anunciar","comprar","lance","cancelar"};
    static string ArquivoCentral(string nome){return File.ReadAllText(Path.Combine(Hard,"Transacoes","Central."+nome+".sql"),Encoding.UTF8);}
    static bool CentralAtiva(){
        if(TestMode)return false;
        var f=new FileInfo(Path.Combine(DataDir,"central-local.txt"));
        return f.Exists&&f.Length<=96&&(f.Attributes&FileAttributes.ReparsePoint)==0&&File.ReadAllText(f.FullName).Trim()=="MU-B9-CENTRAL-V1-LOCAL";
    }
    static void RegraCentral(SqlCommand cmd){
        cmd.CommandTimeout=9;
        cmd.Parameters.Add("@regras",SqlDbType.NVarChar,-1).Value=File.ReadAllText(Path.Combine(Hard,"regras.json"));
    }
    static Dictionary<string,object> LerCentral(SqlCommand cmd,string[] partes){
        var d=new Dictionary<string,object>();
        using(var r=cmd.ExecuteReader()){
            foreach(var nome in partes){
                var linhas=new List<Dictionary<string,object>>();
                while(r.Read()){
                    var linha=new Dictionary<string,object>();
                    for(int i=0;i<r.FieldCount;i++){
                        object v=r.GetValue(i);
                        if(v==DBNull.Value)v=null;
                        if(v is DateTime)v=DateTime.SpecifyKind((DateTime)v,DateTimeKind.Utc).ToString("o");
                        if(v is Guid)v=((Guid)v).ToString("N");
                        linha.Add(r.GetName(i),v);
                    }
                    linhas.Add(linha);
                }
                d.Add(nome,linhas);
                if(!r.NextResult()&&nome!=partes.Last())throw new InvalidDataException();
            }
        }
        return d;
    }
    static object ConsultaCentral(Sessao s){
        if(TestMode)return new{instalado=false,ativo=false,teste=true};
        using(var cn=Contas.Abrir())
        using(var cmd=cn.CreateCommand()){
            cmd.CommandText=@"SELECT COUNT(*) FROM sys.tables WHERE schema_id=SCHEMA_ID('dbo') AND name IN
              ('B9CentralPedido','B9CentralReset','B9CentralPremio','B9CentralLaudo','B9CentralLote','B9CentralBem','B9CentralOferta')";
            if((int)cmd.ExecuteScalar()!=7)return new{instalado=false,ativo=false};
            RegraCentral(cmd);
            cmd.Parameters.Add("@u",SqlDbType.VarChar,10).Value=s.User;
            cmd.CommandText="SELECT COUNT(*) FROM dbo.AccountCharacter WHERE Id=@u AND AccountIndex>0";
            if((int)cmd.ExecuteScalar()==0)return new{instalado=true,ativo=false,semFicha=true};
            cmd.CommandText=ArquivoCentral("Consulta");
            var d=LerCentral(cmd,new[]{"personagens","premios","banco","depositos","ofertas","extrato","vendas","saldo"});
            d.Add("instalado",true);d.Add("ativo",CentralAtiva());d.Add("processamento",ultimaCentral);
            return d;
        }
    }
    static string MoverCentral(string login,bool admin,bool interno,string acao,Guid chave,Guid? id,
      string nome,int valor,string tipo,int horas,string edicao){
        if(!CentralAtiva())throw new InvalidOperationException();
        using(var cn=Contas.Abrir())
        using(var cmd=cn.CreateCommand()){
            cmd.CommandText=ArquivoCentral("Movimento");
            RegraCentral(cmd);
            cmd.Parameters.Add("@classes",SqlDbType.NVarChar,-1).Value=File.ReadAllText(Path.Combine(Hard,"Nucleo","classes.json"));
            cmd.Parameters.Add("@limites",SqlDbType.NVarChar,-1).Value=File.ReadAllText(Path.Combine(Hard,"Transacoes","limites.json"));
            cmd.Parameters.Add("@u",SqlDbType.VarChar,10).Value=login;
            cmd.Parameters.Add("@admin",SqlDbType.Bit).Value=admin;
            cmd.Parameters.Add("@interno",SqlDbType.Bit).Value=interno;
            cmd.Parameters.Add("@acao",SqlDbType.VarChar,18).Value=acao;
            cmd.Parameters.Add("@chave",SqlDbType.UniqueIdentifier).Value=chave;
            cmd.Parameters.Add("@id",SqlDbType.UniqueIdentifier).Value=(object)id??DBNull.Value;
            cmd.Parameters.Add("@alvo",SqlDbType.VarChar,10).Value=nome;
            cmd.Parameters.Add("@num",SqlDbType.Int).Value=valor;
            cmd.Parameters.Add("@tipo",SqlDbType.NVarChar,100).Value=tipo;
            cmd.Parameters.Add("@horas",SqlDbType.Int).Value=horas;
            cmd.Parameters.Add("@rotulo",SqlDbType.NVarChar,120).Value=edicao;
            return (string)cmd.ExecuteScalar();
        }
    }
    static void PedidoCentral(Stream io,Sessao s,string[] v){
        Guid chave,id=Guid.Empty;
        int valor,horas;
        if(v.Length!=9||!AcoesCentral.Contains(v[0])||v[8]!="confirmo"||
           !Guid.TryParseExact(v[1],"N",out chave)||chave==Guid.Empty||
           (v[2]!=""&&!Guid.TryParseExact(v[2],"N",out id))||
           !Regex.IsMatch(v[3],@"\A[A-Za-z0-9_]{0,10}\z")||
           !int.TryParse(v[4],NumberStyles.None,CultureInfo.InvariantCulture,out valor)||
           !Regex.IsMatch(v[5],@"\A[a-z]{0,15}\z")||
           !int.TryParse(v[6],NumberStyles.None,CultureInfo.InvariantCulture,out horas)||
           !Regex.IsMatch(v[7],@"\A[A-Za-z0-9_.-]{0,48}\z")){
            Fail(io,400,"Revise os campos do pedido.");return;
        }
        if(v[0]=="premiar"&&!s.Admin){Fail(io,403,"Apenas o operador pode emitir prêmios.");return;}
        if(!Allow("central."+s.User,30,60)){Fail(io,429,"Espere um minuto.");return;}
        if(!CentralAtiva()){Fail(io,409,"A Central está em modo de consulta.");return;}
        lock(Sync){if(!SessaoDaContaVigente(s,DateTime.UtcNow)){Fail(io,401,"Entre novamente.");return;}}
        try{
            string msg=MoverCentral(s.User,s.Admin,false,v[0],chave,id==Guid.Empty?(Guid?)null:id,v[3],valor,v[5],horas,v[7]);
            Json(io,new{ok=true,mensagem=msg});
        }catch(SqlException ex){
            Fail(io,409,ex.Number>=52400&&ex.Number<=52457?ex.Message.Split('\r','\n')[0]:"Confira o extrato antes de repetir o pedido.");
        }
    }
    static Timer relogioCentral;
    static int processandoCentral;
    static volatile string ultimaCentral;
    static volatile bool manterCentral;
    static void IniciarCentral(){
        if(!TestMode)relogioCentral=new Timer(CicloCentral,null,3000,30000);
    }
    static void CicloCentral(object estado){
        if(Interlocked.Exchange(ref processandoCentral,1)!=0)return;
        try{
            manterCentral=CentralAtiva();
            if(!manterCentral||Exit)return;
            Dictionary<string,object> lotes;
            using(var cn=Contas.Abrir())
            using(var cmd=cn.CreateCommand()){
                cmd.CommandText=ArquivoCentral("Fila");cmd.CommandTimeout=6;
                lotes=LerCentral(cmd,new[]{"resets","ofertas"});
            }
            foreach(var lote in lotes.Values){
                foreach(var linha in (List<Dictionary<string,object>>)lote){
                    if(Exit)return;
                    try{
                        MoverCentral((string)linha["login"],false,true,(string)linha["acao"],Guid.NewGuid(),
                           Guid.Parse((string)linha["pedido"]),(string)linha["nome"],0,"",0,"");
                    }catch(SqlException ex){if(ex.Number<52400||ex.Number>52457)throw;}
                }
            }
            ultimaCentral=DateTime.UtcNow.ToString("o");
        }catch(Exception){ultimaCentral=null;}
        finally{Interlocked.Exchange(ref processandoCentral,0);}
    }
}
