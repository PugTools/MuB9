using System;
using System.Collections.Generic;
using System.Data.SqlClient;
using System.Linq;

internal static partial class Portal {
    // Manter os saldos independentes da instalação opcional do registro.
    const string ConsultaSaldosZen=@"
      SELECT CONVERT(varchar(23),SYSUTCDATETIME(),126)+'Z' instante,
        CASE WHEN ac.AccountIndex IS NULL THEN 0 ELSE 1 END vinculo,
        CASE WHEN OBJECT_ID(N'dbo.B9ZenRecibo',N'U') IS NOT NULL THEN 1
             WHEN HAS_PERMS_BY_NAME(DB_NAME(),'DATABASE','VIEW DEFINITION')=1 THEN 0
             ELSE NULL END fonte,
        CASE WHEN w.Money>=0 THEN w.Money END bau,
        c.Name personagem,CASE WHEN c.Money>=0 THEN c.Money END mochila
      FROM contaAtual a
      LEFT JOIN dbo.AccountCharacter ac ON ac.Id=a.memb___id AND ac.AccountIndex>0
        AND NOT EXISTS (SELECT 1 FROM dbo.AccountCharacter z
                        WHERE z.Id=ac.Id AND z.AccountIndex<>ac.AccountIndex)
      LEFT JOIN dbo.warehouse w ON w.AccountID=ac.Id AND w.AccountIndex=ac.AccountIndex
        AND NOT EXISTS (SELECT 1 FROM dbo.warehouse z
                        WHERE z.AccountID=w.AccountID AND z.AccountIndex<>w.AccountIndex)
      LEFT JOIN meus m ON m.AccountID=a.memb___id
      LEFT JOIN dbo.[Character] c ON c.Name=m.Name AND c.CharacterIndex=m.CharacterIndex AND c.AccountID=@u
      ORDER BY c.Name";

    // Sem referências, login, operador Windows ou índices de cadastro na resposta.
    const string ConsultaRecibosZen=@"
      SELECT TOP (100) CONVERT(varchar(23),r.CriadoUTC,126)+'Z' instante,
        m.Name personagem,r.Sentido sentido,r.Quantidade quantidade,
        r.MochilaAntes mochilaAntes,r.MochilaDepois mochilaDepois,
        r.BauAntes bauAntes,r.BauDepois bauDepois
      FROM contaAtual a
      JOIN dbo.AccountCharacter ac ON ac.Id=a.memb___id AND ac.AccountIndex>0
        AND NOT EXISTS (SELECT 1 FROM dbo.AccountCharacter z
                        WHERE z.Id=ac.Id AND z.AccountIndex<>ac.AccountIndex)
      JOIN dbo.B9ZenRecibo r ON r.Conta=ac.Id AND r.Membro=a.memb_guid AND r.AccountIndex=ac.AccountIndex
      JOIN meus m ON m.AccountID=r.Conta AND m.Name=r.Personagem AND m.CharacterIndex=r.CharacterIndex
      WHERE r.Conta=@u
      ORDER BY r.CriadoUTC DESC,r.Referencia";

    static object ExtratoZen(Sessao s) {
        if(s==null || String.IsNullOrWhiteSpace(s.User))throw new InvalidOperationException();
        if(TestMode)return new {teste=true,estado="homologacao",personagens=new object[0],movimentos=new object[0]};
        var saldos=Rows(DonosProgresso+ConsultaSaldosZen,s.User);
        if(saldos.Count==0)throw new InvalidOperationException();
        var cab=saldos[0];
        var personagens=saldos.Where(r=>r["personagem"]!=null)
            .Select(r=>new {personagem=r["personagem"],mochila=r["mochila"]}).ToArray();
        string estado="indisponivel";
        List<Dictionary<string,object>> movimentos=null;
        if(Object.Equals(cab["fonte"],0))estado="ausente";
        else if(!Object.Equals(cab["vinculo"],1))estado="vinculo";
        else if(Object.Equals(cab["fonte"],1)){
            try{
                movimentos=Rows(DonosProgresso+ConsultaRecibosZen,s.User);
                estado="disponivel";
            }catch(SqlException){
                // A tabela pode ter sido removida ou estar sem permissão de leitura.
                estado="indisponivel";
            }
        }
        return new {teste=false,instante=cab["instante"],bau=cab["bau"],personagens,estado,movimentos};
    }
}
