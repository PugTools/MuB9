#requires -Version 5.1
$ErrorActionPreference='Stop'
$cn=[Data.SqlClient.SqlConnection]::new('Data Source=lpc:(local);Initial Catalog=MuOnline;Integrated Security=SSPI;Connect Timeout=5')
try{
 $cn.Open()
 $cmd=$cn.CreateCommand()
 $cmd.CommandText=@"
 SELECT 'Reset' Tipo,c.Name Personagem,c.Class Classe,c.MapNumber Mapa,c.Money Zen,
 r.Modo,r.LimiteZen Teto,NULL ItemID,NULL ItemGUID
 FROM dbo.B9CentralReset r JOIN dbo.[Character] c ON c.CharacterIndex=r.Personagem AND c.Name=r.Nome
 JOIN dbo.MasterSkillTree m ON m.CharacterIndex=c.CharacterIndex AND m.Name=c.Name
 WHERE r.Modo IN ('manual','auto') AND c.cLevel=400 AND m.MasterLevel=1300
 UNION ALL
 SELECT 'Gremory',g.Name,NULL,NULL,NULL,NULL,NULL,g.ItemID,g.ItemGUID FROM dbo.GremoryCase g
 WHERE g.StorageType=2 AND g.ItemPeriodicTime=0 AND DATALENGTH(g.ItemInfo)=25 AND g.AuthCode>0
 AND NOT EXISTS(SELECT 1 FROM dbo.B9CentralLaudo l WHERE l.Tipo='item' AND l.Conta=g.AccountIndex
 AND l.Personagem=g.CharacterIndex AND l.Usado IS NULL AND l.Validade>SYSUTCDATETIME()
 AND l.Assinatura=HASHBYTES('SHA2_256',(SELECT g.AuthCode,g.ItemGUID,g.ItemID,g.ItemInfo,g.RewardSource,
 g.ReceiveDate,g.ExpireDate FOR JSON PATH,INCLUDE_NULL_VALUES)))
"@
 $tab=[Data.DataTable]::new()
 $tab.Load($cmd.ExecuteReader())
}finally{$cn.Dispose()}
if(!$tab.Rows.Count){'Nenhum reset no nível máximo ou item para conferir.';return}
$row=$tab | Out-GridView -Title 'MU B9 | Conferir no editor antes de validar. Cancelar para sair.' -OutputMode Single
if(!$row){return}
$op=@{Personagem=$row.Personagem;Evidencia=(Read-Host 'Referência da conferência técnica sem dados pessoais')}
if($row.Tipo -eq 'Reset'){
 $pts=Read-Host 'Pontos permanentes comprovados'
 if($pts -notmatch '^[0-9]+$'){throw 'Informe os pontos comprovados.'}
 $op.PontosPermanentes=[int]$pts
 $op.Acao='ValidarReset'
 $op.EstadoCompativel=$true
 $aviso='Conferiu classe, equipamentos, mapa, árvores e pontos para retorno ao nível 1? A fila pode executar em seguida.'
}else{
 $op.Acao='ValidarItem'
 $op.ItemGuid=$row.ItemGUID
 $op.ItemID=$row.ItemID
 $op.Atributos=Read-Host 'Atributos verificados'
 $op.UnidadePermanenteNegociavel=$true
 $aviso='Conferiu a unidade permanente, negociável e sem expiração?'
}
if((Read-Host "$aviso Digite VALIDAR para confirmar") -ceq 'VALIDAR'){
 & (Join-Path $PSScriptRoot 'Central-Hard.ps1') @op -Confirmar
}
