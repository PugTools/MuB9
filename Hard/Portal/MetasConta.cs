using System;
using System.IO;
using System.Linq;
using System.Web.Script.Serialization;

internal static partial class Portal {
    // Mesmos filtros de titularidade e datas da apuração de GP. Consulta durante a
    // partida, sem exigir o desligamento necessário para o recibo de manutenção.
    const string MetasContaSql=@"
;WITH conta AS (
 SELECT a.memb_guid,a.memb___id,CONVERT(date,GETDATE()) dia
 FROM dbo.MEMB_INFO a
 WHERE a.memb___id=@u AND a.bloc_code='0' AND a.ctl1_code='0'
   AND (SELECT COUNT_BIG(*) FROM dbo.MEMB_INFO x WHERE x.memb___id=a.memb___id)=1
   AND (SELECT COUNT_BIG(*) FROM dbo.MEMB_INFO x WHERE x.memb_guid=a.memb_guid)=1
), personagens AS (
 SELECT c.AccountID,c.CharacterIndex,c.Name,c.cLevel,c.ResetCount,a.dia
 FROM conta a JOIN dbo.[Character] c ON c.AccountID=a.memb___id AND c.CtlCode=0
 WHERE (SELECT COUNT_BIG(*) FROM dbo.[Character] d WHERE d.Name=c.Name)=1
   AND (SELECT COUNT_BIG(*) FROM dbo.[Character] d WHERE d.CharacterIndex=c.CharacterIndex)=1
), caca AS (
 SELECT c.CharacterIndex, SUM(CONVERT(bigint,h.MonsterKillCount)) abates,
   SUM(CASE WHEN h.MapIndex=6 AND t.dia=c.dia THEN CONVERT(bigint,h.MonsterKillCount) ELSE 0 END) arena
 FROM personagens c JOIN dbo.T_HuntingRecord h
  ON h.CharacterIndex=c.CharacterIndex AND h.Name=c.Name AND h.AccountID=c.AccountID
 CROSS APPLY (VALUES(TRY_CONVERT(date,CONVERT(varchar(20),
   CONVERT(bigint,h.mYear)*10000+CONVERT(bigint,h.mMonth)*100+h.mDay),112))) t(dia)
 WHERE h.MonsterKillCount>=0 AND h.mMonth BETWEEN 1 AND 12 AND h.mDay BETWEEN 1 AND 31
   AND h.mYear BETWEEN 1 AND 9999 AND t.dia<=c.dia AND h.MapIndex>=0
 GROUP BY c.CharacterIndex
)
SELECT CONVERT(char(10),a.dia,23) dia,c.Name nome,
       CASE WHEN c.cLevel BETWEEN 1 AND 400 THEN c.cLevel END nivel,
       CASE WHEN c.ResetCount>=0 THEN c.ResetCount END resets,h.abates,h.arena
FROM conta a LEFT JOIN personagens c ON c.AccountID=a.memb___id
LEFT JOIN caca h ON h.CharacterIndex=c.CharacterIndex ORDER BY c.Name";
    static object MetasConta(Sessao s) {
        if(s==null||String.IsNullOrWhiteSpace(s.User))throw new InvalidOperationException();
        var dados=new JavaScriptSerializer().Deserialize<MetasCampanha>(
            LerCampanha(Path.Combine(Hard,"Eventos","metas.json")));
        if(dados==null||dados.ambiente!="homologacao"||dados.metas==null)throw new InvalidDataException();
        var fontes=new []{
            new {id="nivel-400",evento="nivel",campo="nivel"},
            new {id="primeiro-reset",evento="reset",campo="resets"},
            new {id="cem-abates",evento="abate",campo="abates"},
            new {id="arena",evento="abate",campo="arena"}
        };
        var metas=fontes.Select(f=>{
            var m=dados.metas.Single(x=>x.id==f.id);
            bool arena=f.campo=="arena";
            if(m.evento!=f.evento || m.alvo<1 || m.ciclo!=(arena?"diaria":"unica") ||
                (arena?m.mapa!=6:m.mapa.HasValue))throw new InvalidDataException();
            return new {campo=f.campo,alvo=m.alvo};
        }).ToArray();
        if(TestMode)return new {teste=true,metas=metas,credito=false,personagens=new object[0]};
        var linhas=Rows(MetasContaSql,s.User);
        return new {credito=false,metas=metas,dia=linhas.Count==0?null:linhas[0]["dia"],
            personagens=linhas.Where(c=>c["nome"]!=null).ToArray()};
    }
}
