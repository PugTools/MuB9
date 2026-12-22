using System;
using System.Data;
using System.Data.SqlClient;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;

internal static partial class Portal {
    // A autenticação em Api.cs usa a mesma trava desde a leitura da senha até a
    // abertura da sessão. Nunca entrar aqui enquanto Sync estiver retido.
    static readonly object CredenciaisSync=new object();

    static bool ManutencaoSenha() {
        if(TestMode || Exit) return false;
        var nomes=new[]{"JoinServer","ConnectServer","EXDataServer","DataServer","ChatServer",
            "GameServer","GameServerCS","Server Manager - StartUp","server-manager",
            "Server Manager Modern","MuEditor"};
        foreach(var nome in nomes){
            var processos=Process.GetProcessesByName(nome);
            try { if(processos.Length!=0)return false; }
            finally { foreach(var item in processos)item.Dispose(); }
        }
        // A revogação de sessões deste portal é local à instância.
        using(var atual=Process.GetCurrentProcess()){
            var portais=Process.GetProcessesByName(atual.ProcessName);
            try {return portais.Length==1 && portais[0].Id==atual.Id;}
            finally {foreach(var item in portais)item.Dispose();}
        }
    }

    // Contas.Abrir também exige memória compartilhada, a base local do cadastro
    // e as configurações JoinServerODBC e MD5Encryption previstas no pacote.
    const string SqlPermitirSenha=@"
        SELECT CASE WHEN
            HAS_PERMS_BY_NAME('dbo.MEMB_INFO','OBJECT','UPDATE')=1
            AND HAS_PERMS_BY_NAME('dbo.MEMB_INFO','OBJECT','VIEW DEFINITION')=1
            AND NOT EXISTS(SELECT 1 FROM sys.triggers WHERE parent_id=OBJECT_ID('dbo.MEMB_INFO') AND is_disabled=0)
            AND (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('dbo.MEMB_INFO')
                AND name IN ('memb___id','memb__pwd') AND user_type_id=TYPE_ID('varchar')
                AND max_length=10 AND is_nullable=0 AND is_computed=0)=2
            AND (SELECT COUNT_BIG(*) FROM dbo.MEMB_INFO WITH (HOLDLOCK) WHERE memb___id=@u)=1
            AND EXISTS(SELECT 1 FROM dbo.MEMB_INFO WITH (HOLDLOCK) WHERE memb___id=@u
                AND memb___id COLLATE Latin1_General_BIN2=@u AND DATALENGTH(memb___id)=DATALENGTH(@u)
                AND memb_guid>0 AND bloc_code='0' AND ctl1_code='0')
            AND NOT EXISTS(SELECT 1 FROM dbo.MEMB_STAT WITH (HOLDLOCK) WHERE ConnectStat IS NULL OR ConnectStat<>0)
            AND NOT EXISTS(SELECT 1 FROM dbo.[Character] WITH (HOLDLOCK) WHERE AccountID=@u
                AND (CtlCode IS NULL OR CtlCode<>0))
            AND NOT EXISTS(SELECT 1 FROM dbo.AccountLockout WITH (HOLDLOCK) WHERE [Account]=@u
                AND ([State] IS NULL OR [State]<>0))
            AND NOT EXISTS(SELECT 1 FROM dbo.RestoreOffline WITH (HOLDLOCK) WHERE [Account]=@u
                OR [Name] IN (SELECT Name FROM dbo.[Character] WITH (HOLDLOCK) WHERE AccountID=@u))
            AND NOT EXISTS(SELECT 1 FROM dbo.PersonalShopRenewalList WITH (HOLDLOCK)
                WHERE ([Account]=@u OR [Name] IN (SELECT Name FROM dbo.[Character] WITH (HOLDLOCK) WHERE AccountID=@u))
                AND ([Status] IS NULL OR [Status]<>0))
        THEN 1 ELSE 0 END;";

    static bool PermitirSenha(SqlConnection c,SqlTransaction tx,string login){
        using(var cmd=new SqlCommand(SqlPermitirSenha,c,tx)){
            cmd.CommandTimeout=5;
            cmd.Parameters.Add("@u",SqlDbType.VarChar,10).Value=login;
            return (int)cmd.ExecuteScalar()==1;
        }
    }

    static object SenhaDisponivel(Sessao s) {
        bool liberada=false;
        try{
            if(!s.Admin && ManutencaoSenha()){
                using(var c=Contas.Abrir())liberada=PermitirSenha(c,null,s.User);
            }
        }catch { liberada=false; }
        lock(Sync){
            if(!SessaoDaContaVigente(s,DateTime.UtcNow))return new {disponivel=false};
            return new {disponivel=liberada,login=s.User,inicio=s.Born.ToString("o")};
        }
    }

    // Nenhuma coluna de senha é devolvida ao navegador ou lida na aplicação.
    const string SqlAtualizarSenha=@"
        UPDATE dbo.MEMB_INFO WITH (UPDLOCK,HOLDLOCK)
            SET memb__pwd=@nova
            WHERE memb___id=@u AND memb___id COLLATE Latin1_General_BIN2=@u
              AND DATALENGTH(memb___id)=DATALENGTH(@u)
              AND bloc_code='0' AND ctl1_code='0'
              AND memb__pwd COLLATE Latin1_General_BIN2=@atual AND DATALENGTH(memb__pwd)=DATALENGTH(@atual);
        SELECT @@ROWCOUNT;";

    static bool GravarSenha(Sessao s,string atual,string nova) {
        lock(CredenciaisSync){
            lock(Sync)if(!SessaoDaContaVigente(s,DateTime.UtcNow))return false;
            if(!ManutencaoSenha())return false;
            using(var ini=new FileStream(Path.Combine(Server,@"JoinServer\JoinServer.ini"),FileMode.Open,FileAccess.Read,FileShare.Read))
            using(var c=Contas.Abrir())
            using(var tx=c.BeginTransaction(IsolationLevel.Serializable)){
                // A disposição de uma transação ainda aberta desfaz toda a alteração.
                if(!PermitirSenha(c,tx,s.User))return false;
                using(var cmd=new SqlCommand(SqlAtualizarSenha,c,tx)){
                    cmd.CommandTimeout=5;
                    cmd.Parameters.Add("@u",SqlDbType.VarChar,10).Value=s.User;
                    cmd.Parameters.Add("@atual",SqlDbType.VarChar,10).Value=atual;
                    cmd.Parameters.Add("@nova",SqlDbType.VarChar,10).Value=nova;
                    if((int)cmd.ExecuteScalar()!=1)return false;
                }
                if(!ManutencaoSenha())return false;
                lock(Sync) {
                    if(!SessaoDaContaVigente(s,DateTime.UtcNow)||Exit)return false;
                    var chaves=Sessions.Values.Where(x=>x.User==s.User).Select(x=>x.Token).ToArray();
                    // Se o resultado do commit for indeterminado, exigir novo login mesmo assim.
                    try{tx.Commit();}
                    finally{foreach(var chave in chaves)Sessions.Remove(chave);}
                }
                return true;
            }
        }
    }

    static void TrocarSenha(Stream io,Sessao s,string[] vals) {
        bool ok=false;
        try{
            if(TestMode || s==null || s.Admin){Fail(io,403,"Use uma sessão comum durante a manutenção local.");return;}
            if(vals==null || vals.Length!=5 || vals[0]!=s.User || vals[1]!=s.Born.ToString("o")){
                Fail(io,409,"A sessão mudou. Atualize a página.");return;
            }
            if(!Allow("senha."+s.User.ToLowerInvariant(),3,300)
              || !Allow("user."+s.User.ToLowerInvariant(),5,60) || !Allow("login",15,120)){
                Fail(io,429,"Limite de tentativas atingido. Aguarde cinco minutos.");return;
            }
            if(!Regex.IsMatch(vals[2],@"\A[A-Za-z0-9]{6,10}\z")
              || !Regex.IsMatch(vals[3],@"\A[A-Za-z0-9]{6,10}\z")
              || vals[3]!=vals[4] || String.Equals(vals[2],vals[3],StringComparison.OrdinalIgnoreCase)
              || String.Equals(s.User,vals[3],StringComparison.OrdinalIgnoreCase)){
                Fail(io,400,"Confira o formato, a confirmação e a escolha da nova senha.");return;
            }
            ok=GravarSenha(s,vals[2],vals[3]);
        } catch {
            Fail(io,503,"Não foi possível confirmar a alteração. Confira o acesso antes de repetir.");return;
        } finally { if(vals!=null)Array.Clear(vals,0,vals.Length); }
        if(!ok){Fail(io,409,"Troca recusada. Confira a senha atual, a sessão e o estado de manutenção.");return;}
        Json(io,new {ok=true},200,"");
    }
}
