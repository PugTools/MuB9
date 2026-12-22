using System;
using System.IO;
using System.Linq;

internal static partial class Portal {
    // A atividade pode adiar a expiração por inatividade até o limite da sessão.
    static DateTime LimiteSessao(Sessao s) {
        return s.Admin ? s.Born.AddMinutes(15) : s.Born.AddHours(4);
    }
    static DateTime ExpiraSessao(Sessao s) {
        var limite=LimiteSessao(s);
        var inativa=s.Last.AddMinutes(20);
        return inativa<limite ? inativa : limite;
    }
    // Chamado sob Sync. A referência pode ter sido revogada após a leitura do cookie.
    static bool SessaoDaContaVigente(Sessao s,DateTime agora) {
        Sessao atual;
        return s!=null && Sessions.TryGetValue(s.Token,out atual)
            && Object.ReferenceEquals(atual,s) && agora<ExpiraSessao(s);
    }
    static object SegurancaConta(Sessao s) {
        lock(Sync) {
            var agora=DateTime.UtcNow;
            if(!SessaoDaContaVigente(s,agora))return new {expirada=true};
            // O nome vem do login canônico do SQL. O navegador não informa uma conta.
            var linhas=Sessions.Values.Where(x=>x.User==s.User && agora<ExpiraSessao(x))
                .OrderByDescending(x=>Object.ReferenceEquals(x,s)).ThenByDescending(x=>x.Last)
                .Select(x=>new {
                    atual=Object.ReferenceEquals(x,s),administrativa=x.Admin,
                    inicio=x.Born.ToString("o"),ultima=x.Last.ToString("o"),
                    expira=ExpiraSessao(x).ToString("o"),limite=LimiteSessao(x).ToString("o")
                }).ToArray();
            return new {login=s.User,instante=agora.ToString("o"),sessoes=linhas};
        }
    }
    static void RevogarOutras(Stream io,Sessao s,string[] vals) {
        if(vals==null || vals.Length!=1 || vals[0]!="outras"){
            Fail(io,400,"Ação inválida.");return;
        }
        int encerradas=0;
        bool vigente,permitida;
        lock(Sync) {
            var agora=DateTime.UtcNow;
            vigente=SessaoDaContaVigente(s,agora);
            permitida=vigente && Allow("revogar."+s.User,3,60);
            if(permitida){
                // Seleção e remoção no mesmo bloqueio para preservar a sessão atual.
                var outras=Sessions.Values.Where(x=>x.User==s.User && !Object.ReferenceEquals(x,s)
                    && agora<ExpiraSessao(x)).ToArray();
                foreach(var outra in outras)if(Sessions.Remove(outra.Token))encerradas++;
            }
        }
        if(!vigente){Fail(io,401,"Sua sessão expirou. Entre de novo.");return;}
        if(!permitida){Fail(io,429,"Aguarde um minuto antes de repetir.");return;}
        Json(io,new {ok=true,encerradas});
    }
}
