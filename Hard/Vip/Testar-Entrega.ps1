#requires -Version 5.1
# Sem rede de pagamentos, sem cadastro e sem tabela permanente. Nada é publicado.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$raiz=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$teste=Join-Path $raiz ('Hard\Transacoes\Execucoes\VipEntrega-'+[guid]::NewGuid().ToString('N'))
$portal=[IO.File]::ReadAllText("$raiz\Hard\Portal\VipEntrega.cs")
$perfil=[IO.File]::ReadAllText("$PSScriptRoot\Perfil.cs")
$lotes=[IO.File]::ReadAllText("$PSScriptRoot\Laboratorio.sql") -split '(?m)^GO\s*$'
if($lotes.Count -ne 3 -or $lotes -match '(?i)\bdbo\.'){throw 'Revise as tabelas de laboratório'}
# Compilar uma cópia transitória cuja única conexão permitida usa tempdb.
$locais='const string RotinasVip=@"SELECT COUNT(*) FROM tempdb.sys.procedures WHERE object_id IN (OBJECT_ID(''tempdb..#WZ_GetAccountLevel''),OBJECT_ID(''tempdb..#WZ_SetAccountLevel''))";'
$portal=($portal -replace '(?m)const string RotinasVip=.*;',$locais).Replace('dbo.','#')
if($portal -match '\bdbo\.|MuOnline|Data Source=|sys\.procedures WHERE \(object_id|EXEC (?!#)'){throw 'Revisar isolamento dos procedimentos'}
$prova=@'
using System;
using System.Data.SqlClient;
using System.IO;
using System.Linq;
using System.Collections.Generic;
internal static class Contas {
    public static string[] Lotes;
    public static string Estado;
    public static int Conexoes;
    internal static SqlConnection Abrir(){
        var cn=new SqlConnection(@"Data Source=lpc:(local);Initial Catalog=tempdb;Integrated Security=SSPI;Pooling=False;Connect Timeout=5;Application Name=VIP portal isolado");
        cn.Open();
        if(cn.Database!="tempdb")throw new InvalidOperationException();
        foreach(var lote in Lotes.Concat(new[]{Estado})){
            if(String.IsNullOrEmpty(lote))continue;
            using(var q=new SqlCommand(lote,cn))q.ExecuteNonQuery();
        }
        Conexoes++;
        return cn;
    }
}
internal static partial class Portal{
    static readonly object Sync=new object();
    static string Root,DataDir;
    sealed class Sessao{public string User;}
    static bool SessaoDaContaVigente(Sessao s,DateTime agora){return s!=null;}
    static int n;
    static void Exigir(bool ok,string id){if(!ok)throw new Exception(id);n++;}
    internal static int Provar(string root,string pasta,string[] lotes){
        Root=root;DataDir=pasta;
        Contas.Lotes=lotes;
        var s=new Sessao{User="amostra"};
        var agora=DateTime.UtcNow;
        var inicio=agora.AddMinutes(-20);
        var fim=agora.AddMinutes(25);
        int id=ConferirCompraVip(s,2,7);
        Exigir(id==1,"titular");
        Func<string,int,int,string> entrega=delegate(string p,int nivel,int titular){
            return EntregarCompraVip(s.User,titular,nivel,7,p,inicio,fim,agora);
        };
        Exigir(entrega("765001",1,id)=="invalida","reserva");
        Exigir(entrega("765001",2,id+1)=="invalida","outra identidade");
        Exigir(entrega("../765001",2,id)=="invalida","identificador");
        Exigir(EntregarCompraVip(s.User,id,2,7,"765001",inicio,agora.AddMinutes(-1),agora)=="invalida","fora do prazo");
        foreach(string e in new[]{"INSERT #MEMB_STAT VALUES ('amostra',1)","INSERT #RestoreOffline VALUES ('amostra')","INSERT #PersonalShopRenewalList VALUES ('amostra',1)"}){
            Contas.Estado=e;
            Exigir(entrega("765001",2,id)=="ocupada","ocupada");
            Exigir(!Directory.Exists(Path.Combine(DataDir,"Vip")),"reserva prematura");
        }
        Contas.Estado=null;
        Exigir(entrega("765001",2,id)=="entregue","entrega");
        int total=Contas.Conexoes;
        Exigir(entrega("765001",2,id)=="entregue"&&total==Contas.Conexoes,"repetição de Pix");
        Exigir(entrega("765001",2,id+1)=="invalida","troca de identidade");
        Exigir(entrega("765001",3,id)=="invalida","troca de oferta");
        string baseVip=Path.Combine(DataDir,"Vip");
        var historico=VipLocal.Historico(baseVip,id);
        Exigir(historico.Count==1&&historico[0].plano=="Ouro","histórico");
        Contas.Estado="UPDATE #MEMB_INFO SET AccountLevel=2,AccountExpireDate=DATEADD(day,3,GETDATE())";
        Exigir(entrega("765002",2,id)=="entregue","renovação");
        Exigir(entrega("765003",3,id)=="entregue","upgrade");
        historico=VipLocal.Historico(baseVip,id);
        Exigir(historico.Count==3&&historico.Any(v=>v.acao=="Upgrade")&&historico.Any(v=>v.acao=="Renovação"),"recibos");
        Contas.Estado="UPDATE #MEMB_INFO SET AccountLevel=3,AccountExpireDate=DATEADD(day,3,GETDATE())";
        Exigir(entrega("765004",2,id)=="revisao","recusar downgrade");
        // Simular falha após o commit em recibos exclusivos desta prova.
        var marca=Path.Combine(baseVip,"1","op-mp-765003.reserva.ok");
        File.Move(marca,marca+".interrompida");
        Exigir(entrega("765003",3,id)=="revisao","repetição após interrupção");
        Exigir(entrega("765005",3,id)=="revisao","sem nova entrega pendente");
        Exigir(VipLocal.Historico(baseVip,id).Count==3,"sem repetição");
        return n;
    }
}
public static class TesteEntrega{
    public static int Rodar(string raiz,string pasta,string[] lotes){return Portal.Provar(raiz,pasta,lotes);}
}
'@
$codigo="namespace B9Isolado { $perfil }"+[char]10+"namespace B9Isolado { $portal }"+[char]10+"namespace B9Isolado { $prova }"
Add-Type -TypeDefinition $codigo -ReferencedAssemblies System,System.Core,System.Data,System.Xml,System.Web.Extensions,System.Security
$total=[B9Isolado.TesteEntrega]::Rodar($raiz,$teste,$lotes)
"Entrega de VIP em tempdb. $total verificações isoladas. Nenhum pagamento ou concessão no jogo."
