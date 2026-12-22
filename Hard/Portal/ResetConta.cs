using System;
using System.Linq;

internal static partial class Portal {
    // A sessão fornece a única chave de busca. O navegador escolhe uma linha da
    // resposta localmente. Não transferir os binários de itens e habilidades.
    static object ResetConta(Sessao s) {
        if(s==null || String.IsNullOrWhiteSpace(s.User))throw new InvalidOperationException();
        if(TestMode)return new {teste=true,execucao=false};

        // DonosProgresso exclui contas bloqueadas, identidades e nomes ambíguos.
        // Uma conta sem personagens ainda retorna a linha com a hora do SQL.
        var linhas=Rows(DonosProgresso+@"
          SELECT CONVERT(varchar(19),GETDATE(),120) consulta, st.ConnectStat sessao,
                 c.Name nome,c.Class classe,c.cLevel nivel,c.ResetCount resets,
                 c.Money zen,c.MapNumber mapa,c.LevelUpPoint pontos,
                 c.Strength forca,c.Dexterity agilidade,c.Energy energia,
                 c.Vitality vitalidade,c.Leadership comando,
                 c.FruitAddPoint frutosAdicionados,c.FruitSubPoint frutosRetirados,
                 CASE WHEN DATALENGTH(c.Inventory)>0 THEN 1 ELSE 0 END inventario,
                 CASE WHEN m.CharacterIndex IS NULL THEN 0 ELSE 1 END registroMaster,
                 CASE WHEN m.CharacterIndex IS NULL THEN 0 ELSE m.MasterLevel END master,
                 m.MasterPoint pontosMaster,
                 CASE WHEN e.CharacterIndex IS NULL THEN 0 ELSE 1 END registroAvancado,
                 e.EnhancePoint pontosAvancados,
                 CASE WHEN EXISTS (SELECT 1 FROM dbo.RestoreOffline o
                     WHERE o.Account=@u AND o.Name=c.Name) THEN 1 ELSE 0 END registroOffline,
                 CASE WHEN ac.AccountIndex IS NULL THEN NULL
                      WHEN p.CharacterIndex IS NULL THEN 0 ELSE 1 END registroLoja,
                 p.[Status] estadoLoja
          FROM contaAtual a
          LEFT JOIN dbo.MEMB_STAT st ON st.memb___id=a.memb___id
          LEFT JOIN meus me ON me.AccountID=a.memb___id
          LEFT JOIN dbo.[Character] c ON c.CharacterIndex=me.CharacterIndex
            AND c.Name=me.Name AND c.AccountID=@u
          LEFT JOIN dbo.MasterSkillTree m ON m.CharacterIndex=c.CharacterIndex AND m.Name=c.Name
          LEFT JOIN dbo.EnhanceSkillTree e ON e.CharacterIndex=c.CharacterIndex AND e.Name=c.Name
          LEFT JOIN dbo.AccountCharacter ac ON ac.Id=c.AccountID AND ac.Id=@u AND ac.AccountIndex>0
            AND NOT EXISTS (SELECT 1 FROM dbo.AccountCharacter b
                            WHERE b.Id=ac.Id AND b.AccountIndex<>ac.AccountIndex)
          LEFT JOIN dbo.PersonalShopRenewalList p ON p.CharacterIndex=c.CharacterIndex
            AND p.Name=c.Name AND p.AccountIndex=ac.AccountIndex AND p.Account=ac.Id
          ORDER BY c.Name",s.User);
        if(linhas.Count==0)throw new InvalidOperationException();
        var consulta=linhas[0]["consulta"];
        var sessao=linhas[0]["sessao"];
        var personagens=linhas.Where(l=>l["nome"]!=null).ToArray();
        foreach(var l in personagens){l.Remove("consulta");l.Remove("sessao");}
        return new {teste=false,execucao=false,consulta,sessao,personagens};
    }
}
