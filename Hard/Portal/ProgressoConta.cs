using System;
using System.Collections.Generic;
using System.Data.SqlClient;

internal static partial class Portal {
    // @u é sempre o usuário da sessão do portal. Não recebemos nomes do navegador.
    // Cada leitura refaz o vínculo, inclusive nas fontes antigas que só guardam o nome.
    const string DonosProgresso = @"
      ;WITH contaAtual AS (
        SELECT a.memb___id, a.memb_guid FROM dbo.MEMB_INFO a
        WHERE a.memb___id=@u AND a.bloc_code='0'
          AND NOT EXISTS (SELECT 1 FROM dbo.MEMB_INFO z
                          WHERE z.memb___id=@u AND z.memb_guid<>a.memb_guid)
      ), meus AS (
        SELECT c.Name,c.AccountID,c.CharacterIndex,c.Class,c.cLevel,
               c.ResetCount,c.MasterResetCount,c.EnhanceResetCount
        FROM dbo.[Character] c INNER JOIN contaAtual a ON a.memb___id=c.AccountID
        WHERE c.AccountID=@u AND NOT EXISTS (
          SELECT 1 FROM dbo.[Character] z WHERE z.Name=c.Name AND z.CharacterIndex<>c.CharacterIndex)
      )
    ";

    // Uma fonte opcional ausente tem representação distinta de uma lista vazia.
    static List<Dictionary<string,object>> SerieProgresso(Sessao s,string texto) {
        try { return Rows(DonosProgresso+texto,s.User); }
        catch(SqlException e) {
            if(e.Number==207 || e.Number==208 || e.Number==229)return null;
            throw;
        }
    }

    static object ProgressoConta(Sessao s) {
        if(s==null || String.IsNullOrWhiteSpace(s.User))throw new InvalidOperationException();
        if(TestMode)return new {teste=true};

        var origem=Rows(DonosProgresso+@"
          SELECT CONVERT(varchar(19),GETDATE(),120) consulta FROM contaAtual",s.User);
        if(origem.Count!=1)throw new InvalidOperationException();

        var personagens=Rows(DonosProgresso+@"
          SELECT c.Name nome,c.Class classe,c.cLevel nivel,ISNULL(m.MasterLevel,0) mestre,
                 c.ResetCount resets,c.MasterResetCount resetsMestre,c.EnhanceResetCount resetsAvancados
          FROM meus c LEFT JOIN dbo.MasterSkillTree m ON m.CharacterIndex=c.CharacterIndex AND m.Name=c.Name
          ORDER BY c.Name",s.User);

        var missoes=SerieProgresso(s,@"
          SELECT c.Name nome,q.QuestChapter capitulo,q.QuestIndex missao,q.QuestState estado,
                 q.QuestObjective objetivo,q.QuestRepeatCycleCount ciclos
          FROM meus c JOIN dbo.MuQuestInfo q ON q.CharacterIndex=c.CharacterIndex
            AND q.Name=c.Name AND q.Account=@u
          ORDER BY c.Name,q.QuestChapter,q.QuestIndex");
        var alvos=SerieProgresso(s,@"
          SELECT c.Name nome,q.QuestIndex tarefa,t.monstro,t.abates
          FROM meus c JOIN dbo.QuestKillCount q ON q.CharacterIndex=c.CharacterIndex AND q.Name=c.Name
          CROSS APPLY (VALUES(q.MonsterClass1,q.KillCount1),(q.MonsterClass2,q.KillCount2),
                        (q.MonsterClass3,q.KillCount3),(q.MonsterClass4,q.KillCount4),
                        (q.MonsterClass5,q.KillCount5)) t(monstro,abates)
          WHERE t.monstro>=0 AND t.abates>0 ORDER BY c.Name,q.QuestIndex,t.monstro");

        // O saldo de caça da própria conta inclui registros privados e nunca alimenta o ranking.
        const string CacaConta=@", caca AS (
            SELECT c.Name nome,h.MapIndex mapa,t.dia,h.MonsterKillCount abates,h.AccrueExp xp
            FROM meus c JOIN dbo.T_HuntingRecord h ON h.CharacterIndex=c.CharacterIndex
              AND h.Name=c.Name AND h.AccountID=@u
            CROSS APPLY (VALUES(TRY_CONVERT(date,CONVERT(varchar(20),
              CONVERT(bigint,h.mYear)*10000+CONVERT(bigint,h.mMonth)*100+h.mDay),112))) t(dia)
            WHERE h.mMonth BETWEEN 1 AND 12 AND h.mDay BETWEEN 1 AND 31
              AND t.dia<=CONVERT(date,GETDATE())
        ) ";
        var caca=SerieProgresso(s,CacaConta+@"
          SELECT nome,SUM(CONVERT(bigint,abates)) abates,SUM(CONVERT(decimal(38,0),xp)) xp,
                 COUNT(DISTINCT dia) dias,COUNT(DISTINCT mapa) mapas
          FROM caca GROUP BY nome ORDER BY nome");
        var dias=SerieProgresso(s,CacaConta+@"
          , resumo AS (
              SELECT nome,dia,COUNT(DISTINCT mapa) mapas,SUM(CONVERT(bigint,abates)) abates,
                     SUM(CONVERT(decimal(38,0),xp)) xp,
                     ROW_NUMBER() OVER(PARTITION BY nome ORDER BY dia DESC) pos
              FROM caca GROUP BY nome,dia
          )
          SELECT nome,CONVERT(char(10),dia,103) dia,mapas,abates,xp FROM resumo
          WHERE pos<=30 ORDER BY nome,pos");
        // A semana começa na segunda-feira mesmo em sessões com DATEFIRST diferente.
        // Não usar o recorte dos últimos 30 dias para somar um mês com 31 dias.
        var ciclos=SerieProgresso(s,CacaConta+@"
          , inicio AS (SELECT CONVERT(date,GETDATE()) hoje)
          SELECT nome,mapa,CONVERT(char(10),hoje,23) referencia,
            SUM(CASE WHEN dia=hoje THEN CONVERT(bigint,abates) ELSE 0 END) diaAtual,
            SUM(CASE WHEN dia>=DATEADD(day,-(DATEDIFF(day,CONVERT(date,'19000101',112),hoje)%7),hoje)
              THEN CONVERT(bigint,abates) ELSE 0 END) semanaAtual,
            SUM(CASE WHEN dia>=DATEADD(day,1-DAY(hoje),hoje) THEN CONVERT(bigint,abates) ELSE 0 END) mesAtual
          FROM caca CROSS JOIN inicio WHERE dia>=DATEADD(day,-30,hoje) AND abates>=0
          GROUP BY nome,mapa,hoje ORDER BY nome,mesAtual DESC,mapa");
        var mapas=SerieProgresso(s,CacaConta+@"
          SELECT nome,mapa,SUM(CONVERT(bigint,abates)) abates,SUM(CONVERT(decimal(38,0),xp)) xp
          FROM caca GROUP BY nome,mapa ORDER BY nome,abates DESC,mapa");

        var passe=SerieProgresso(s,@"
          SELECT c.Name nome,p.ID temporada,p.StartDate inicio,p.cLevel nivel,
                 p.Experience xp,p.PassTicketCount bilhetes
          FROM meus c JOIN dbo.BattlePassInfo p ON p.CharacterIndex=c.CharacterIndex
            AND p.Name=c.Name AND p.Account=@u
          ORDER BY c.Name,p.StartDate DESC,p.ID DESC");
        var diarias=SerieProgresso(s,@"
          , historico AS (
            SELECT c.Name nome,p.ID temporada,p.StartDate inicio,p.MissionIndex missao,
                   p.MissionStatus estado,p.MissionRequiereCount contador,p.MissionRepeatCount repeticoes,
                   ROW_NUMBER() OVER(PARTITION BY c.CharacterIndex ORDER BY p.StartDate DESC,
                                     p.ID DESC,p.MissionIndex) pos
            FROM meus c JOIN dbo.BattlePassDailyMissionInfo p ON p.CharacterIndex=c.CharacterIndex
              AND p.Name=c.Name AND p.Account=@u
          )
          SELECT nome,temporada,inicio,missao,estado,contador,repeticoes FROM historico
          WHERE pos<=50 ORDER BY nome,pos");

        // GremoryCaseGetItemList recebe AccountIndex (bigint), independente de memb_guid.
        // O depósito 1 é compartilhado. Exigir o próprio personagem nos depósitos 2 a 4.
        var gremory=SerieProgresso(s,@"
          SELECT CASE WHEN b.StorageType=1 THEN NULL ELSE c.Name END nome,
                 b.StorageType deposito,b.RewardSource origem,b.ItemID item,COUNT_BIG(*) registros
          FROM contaAtual a JOIN dbo.AccountCharacter ac ON ac.Id=a.memb___id
            AND ac.AccountIndex>0 AND NOT EXISTS (
              SELECT 1 FROM dbo.AccountCharacter z WHERE z.Id=ac.Id AND z.AccountIndex<>ac.AccountIndex)
          JOIN dbo.GremoryCase b ON b.Account=ac.Id AND b.AccountIndex=ac.AccountIndex
          LEFT JOIN meus c ON c.CharacterIndex=b.CharacterIndex AND b.Name=c.Name
          WHERE b.Account=@u AND (b.StorageType=1 OR
            (b.StorageType IN (2,3,4) AND c.CharacterIndex IS NOT NULL))
          GROUP BY CASE WHEN b.StorageType=1 THEN NULL ELSE c.Name END,
                   b.StorageType,b.RewardSource,b.ItemID
          ORDER BY nome,deposito,origem,item");

        var guildas=SerieProgresso(s,@"
          SELECT c.Name nome,g.G_Name guilda,g.G_Score pontos,g.MemberCount membros,
                 CASE WHEN g.G_Master=c.Name THEN 1 ELSE 0 END lider
          FROM meus c JOIN dbo.GuildMember m ON m.Name=c.Name
          JOIN dbo.Guild g ON g.G_Name=m.G_Name ORDER BY c.Name");
        var arca=SerieProgresso(s,@"
          , vitorias AS (
             SELECT G_Name,G_Number,WinDate,ObeliskGroup FROM dbo.ARCA_BATTLE_WIN_GUILD_INFO
             UNION
             SELECT G_Name,G_Number,WinDate,ObeliskGroup FROM dbo.T_ARCA_BATTLE_WIN_GUILD_INFO
          )
          SELECT c.Name nome,g.G_Name guilda,v.WinDate dataVitoria,v.ObeliskGroup grupo
          FROM meus c JOIN dbo.GuildMember m ON m.Name=c.Name
          JOIN dbo.Guild g ON g.G_Name=m.G_Name
          JOIN vitorias v ON v.G_Number=g.Number AND v.G_Name=g.G_Name
          ORDER BY c.Name,v.WinDate DESC,v.ObeliskGroup");

        // Pontuações públicas acumuladas. Os nomes históricos não são usados como comprovantes.
        var competicoes=SerieProgresso(s,@"
          SELECT c.Name nome,d.WinScore duelos,b.Score blood,v.Score devil,h.Score chaos,
                 i.Score illusion,z.KillScore cerco,r.Contribution gens
          FROM meus c LEFT JOIN dbo.RankingDuel d ON d.Name=c.Name
            LEFT JOIN dbo.RankingBloodCastle b ON b.Name=c.Name
            LEFT JOIN dbo.RankingDevilSquare v ON v.Name=c.Name
            LEFT JOIN dbo.RankingChaosCastle h ON h.Name=c.Name
            LEFT JOIN dbo.RankingIllusionTemple i ON i.Name=c.Name
            LEFT JOIN dbo.RankingCastleSiege z ON z.Name=c.Name
            LEFT JOIN dbo.Gens_Rank r ON r.Name=c.Name AND r.CharacterIndex=c.CharacterIndex
          ORDER BY c.Name");
        var eventos=SerieProgresso(s,@"
          , entradas AS (
            SELECT c.Name nome,t.mDate momento,'bombas' tipo,t.mScore valor
            FROM meus c JOIN dbo.T_BombHuntLog t ON t.Name=c.Name AND t.AccountID=@u
            UNION ALL
            SELECT c.Name,t.mDate,'labirinto',t.mDimensionLevel
            FROM meus c JOIN dbo.T_LabyrinthClearLog t ON t.Name=c.Name AND t.AccountID=@u
          ), recentes AS (
            SELECT nome,momento,tipo,valor,
                   ROW_NUMBER() OVER(PARTITION BY nome ORDER BY momento DESC,tipo,valor DESC) pos
            FROM entradas WHERE momento<=GETDATE()
          )
          SELECT nome,momento,tipo,valor FROM recentes WHERE pos<=30 ORDER BY nome,pos");
        return new {
            teste=false,consulta=origem[0]["consulta"],personagens,missoes,alvos,
            caca,dias,mapas,ciclos,passe,diarias,gremory,guildas,arca,competicoes,eventos
        };
    }
}
