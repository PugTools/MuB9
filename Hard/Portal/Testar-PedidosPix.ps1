#requires -Version 5.1
# Exercita o caminho de persistência real com dados fictícios em uma pasta temporária.
$ErrorActionPreference='Stop'
$origem=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'VipPix.cs'))
function Get-FragmentoPix([string]$Inicio,[string]$Fim){
    $a=$origem.IndexOf($Inicio,[StringComparison]::Ordinal)
    $b=$origem.IndexOf($Fim,[StringComparison]::Ordinal)
    if($a -lt 0 -or $b -le $a){throw "Fragmento ausente em VipPix.cs ($Inicio)"}
    $origem.Substring($a,$b-$a)
}
$fonte=@'
using System;
using System.IO;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;
using System.Security.Cryptography;
public static class EnsaioPedidos {
    static readonly string DataDir=Path.Combine(Path.GetTempPath(),"MU-B9-ensaio-"+Guid.NewGuid().ToString("N"));
    static bool TestMode=true;
    sealed class Sessao {public string User;public int Id;public bool Admin;}
    static int IdentidadePix(Sessao s){return s.Id;}

'@
$fonte+=[Environment]::NewLine
$entrega=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'VipEntrega.cs'))
$inicio=$entrega.IndexOf('    static bool PedidoVipPermitido(', [StringComparison]::Ordinal)
$fim=$entrega.IndexOf('    static readonly object TravaEntregaVip', [StringComparison]::Ordinal)
if($inicio -lt 0 -or $fim -le $inicio){throw 'Revise a regra de elegibilidade do VIP.'}
$fonte+=$entrega.Substring($inicio,$fim-$inicio)
$fonte+=Get-FragmentoPix '    sealed class ConfigPix' '    sealed class OfertaPix'
$fonte+=Get-FragmentoPix '    static readonly object[] travasPix' '    static PoliticaPix RegrasPix'
$fonte+=Get-FragmentoPix '    static T LerPix<T>' '    static bool CpfPix'
$fonte+=Get-FragmentoPix '    static PedidoPix PedidoDaConta' '    static object EstadoVipPix'
$fonte+=@'
    static PedidoPix Pedido(Sessao s,string estado){
        return new PedidoPix{usuario=s.User,titular=s.Id,plano="Ouro",nivel=2,dias=30,centavos=5990,
          recebedor="12345678",pagamento=null,referencia="b9-"+Guid.NewGuid().ToString("N"),criado=DateTime.UtcNow.ToString("o"),
          expira=DateTime.UtcNow.AddMinutes(45).ToString("o"),estado=estado,qr="imagem-privada",copia="texto-privado"};
    }
    static void Verificar(bool ok,string etapa){if(!ok)throw new InvalidDataException("Inconsistência no teste de pedidos em "+etapa);}
    static void Conferir(Sessao s,bool geral,int total,int entregues,int erros){
        var texto=JsonPix().Serialize(ExtratoPix(s,geral));
        var d=JsonPix().DeserializeObject(texto) as Dictionary<string,object>;
        Verificar(((object[])d["pedidos"]).Length==total,"quantidade");
        Verificar(Convert.ToInt32(d["entregues"])==entregues&&Convert.ToInt32(d["valorEntregue"])==5990*entregues,"totais");
        Verificar(Convert.ToInt32(d["erros"])==erros&&!texto.Contains("privad")&&!texto.Contains("contaLab"),"privacidade e alertas");
    }
    public static void Executar(){
        if(Directory.Exists(DataDir))throw new IOException();
        Directory.CreateDirectory(DataDir);
        try{
            var a=new Sessao{User="contaLabA",Id=101};
            var b=new Sessao{User="contaLabB",Id=102};
            var admin=new Sessao{User="operador",Id=103,Admin=true};
            var pedido=Pedido(a,"pendente");GuardarPix(pedido);
            var chave=ChavePix(a.User);
            var lido=PedidoDaConta(a,chave);
            Verificar(lido.referencia==pedido.referencia&&lido.qr==null&&lido.copia==null,"leitura protegida");
            bool recusado=false;
            try{GuardarPix(Pedido(a,"pendente"));}catch(InvalidOperationException){recusado=true;}
            Verificar(recusado,"duplicidade");
            lido.estado="entregue";GuardarPix(lido);
            // Simula interrupção entre o arquivamento e a substituição do pedido atual.
            File.Copy(Path.Combine(pastaPix,chave+".pedido"),Path.Combine(pastaPix,chave+"-"+lido.referencia+".encerrado"));
            Conferir(a,false,1,1,0);
            GuardarPix(Pedido(a,"cancelado"));
            GuardarPix(Pedido(b,"entregue"));
            Conferir(a,false,2,1,0);Conferir(b,false,1,1,0);Conferir(admin,true,3,2,0);
            recusado=false;
            try{ExtratoPix(a,true);}catch(InvalidOperationException){recusado=true;}
            Verificar(recusado,"acesso de operador");
            a.Id=999;Conferir(a,false,0,0,0);
            recusado=false;
            try{PedidoDaConta(a,chave);}catch(InvalidOperationException){recusado=true;}
            Verificar(recusado,"titular");
            recusado=false;
            try{GuardarPix(Pedido(a,"pendente"));}catch(InvalidOperationException){recusado=true;}
            Verificar(recusado&&Directory.GetFiles(pastaPix,"*.tmp").Length==0,"recusa sem temporários");
            a.Id=101;File.WriteAllBytes(Path.Combine(pastaPix,chave+".pedido"),new byte[40]);
            Conferir(a,false,1,1,1);Conferir(b,false,1,1,0);
        }finally{
            if(Directory.Exists(pastaPix)){
                foreach(var f in Directory.GetFiles(pastaPix))File.Delete(f);
                Directory.Delete(pastaPix);
            }
            Directory.Delete(DataDir);
        }
    }
}
'@
if($fonte -match 'HttpClient|SqlConnection|System.Net|Root,|api.mercadopago'){throw 'Revise o isolamento do ensaio.'}
Add-Type -TypeDefinition $fonte -ReferencedAssemblies 'System','System.Core','System.Web.Extensions','System.Security'
[EnsaioPedidos]::Executar()
'Pedidos Pix em pasta temporária conferidos. Sem SQL, acesso externo ou credenciais reais.'
