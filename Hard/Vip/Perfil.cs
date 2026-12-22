using System;
using System.Collections.Generic;
using System.Linq;
using System.IO;
using System.Text;
using System.Security.Cryptography;
using System.Web.Script.Serialization;
using System.Globalization;

public static class VipLocal {
    public class Valor {
        public int al {get;set;}
        public string nome {get;set;}
        public int xp {get;set;}
        public int baus {get;set;}
        public int farm {get;set;}
        public int chaos {get;set;}
        public decimal zen {get;set;}
        public int gp {get;set;}
        public int zenIndice {get;set;}
        public int gpIntervaloValor {get;set;}
    }
    public class Politica {
        public Valor[] vip {get;set;}
        public bool pagamentos {get;set;}
    }
    public class Perfil {
        public Valor[] valores {get;set;}
        public string lua {get;set;}
        public string[] faixas {get;set;}
        public int reserva {get;set;}
        public Dictionary<string,string> arquivos {get;set;}
    }
    public static readonly string[] Oferta={"Free","Ouro","Diamante"};
    public static string[] Conferir(string root){
        var json=new JavaScriptSerializer();
        string hard=Path.Combine(root,"Hard");
        var p=json.Deserialize<Perfil>(File.ReadAllText(Path.Combine(hard,@"Vip\perfil.json")));
        if(p.reserva!=1 || !p.faixas.SequenceEqual(new[]{"Free","Reservada","Ouro","Diamante"}))
            throw new InvalidDataException("Categorias incorretas");
        var policy=json.Deserialize<Politica>(File.ReadAllText(Path.Combine(hard,"regras.json")));
        const string lua=@"Data\Scripts\LuaScript\B9Consultas.lua";
        if(policy.pagamentos || p.valores.Length!=4 || p.lua!=p.arquivos[lua])
            throw new InvalidDataException("Verificar política e versão do perfil");
        var script=File.ReadAllText(Path.Combine(root,"Server season 20.2-3",lua));
        for(int al=0;al<4;al++){
            var v=p.valores[al];
            var cfg=policy.vip.Single(x=>x.nome==(al==p.reserva?"Free":p.faixas[al]));
            if(v.al!=al || v.nome!=p.faixas[al] || v.xp!=cfg.xp || v.baus!=cfg.baus || v.farm!=cfg.farm ||
               v.chaos!=cfg.chaos || v.zenIndice!=50*cfg.zen || v.gpIntervaloValor*policy.vip[0].gp!=cfg.gp ||
               !script.Contains("["+al+"] = {\""+v.nome+"\","+v.baus+","+v.farm+"},") ||
               !script.Contains("["+al+"] = {"+v.xp+","+v.xp+","))
                throw new InvalidDataException("Benefícios divergentes da faixa do jogo");
        }
        var arquivos=new List<string>{@"Data\Lang\English.xml",@"Data\Scripts\LuaScript\B9Consultas.lua"};
        foreach(var mundo in new[]{"GameServer","GameServerCS"})
            foreach(var arq in new[]{"Common","Custom","Command","ChaosMix"})
                arquivos.Add(mundo+@"\DATA\GameServerInfo - "+arq+".dat");
        using(var sha=SHA256.Create()){
            foreach(string rel in arquivos){
                var path=Path.Combine(root,"Server season 20.2-3",rel);
                using(var f=new FileStream(path,FileMode.Open,FileAccess.Read,FileShare.ReadWrite)){
                    if(BitConverter.ToString(sha.ComputeHash(f)).Replace("-","")!=p.arquivos[rel])
                        throw new InvalidDataException("Perfil divergente");
                }
            }
        }
        return p.faixas;
    }
    public static string[] Nomes(string root){
        try{return Conferir(root);}catch{return new string[0];}
    }
    public static object RegrasPublicas(string root){
        var j=new JavaScriptSerializer();
        var dados=j.Deserialize<Dictionary<string,object>>(File.ReadAllText(Path.Combine(root,@"Hard\regras.json")));
        foreach(var k in new[]{"vip","lojaGP"}){
            var rows=((System.Collections.IEnumerable)dados[k]).Cast<Dictionary<string,object>>();
            dados[k]=rows.Where(r=>Oferta.Contains((string)r["nome"]) ||
                (k=="lojaGP"&&Convert.ToInt32(r["dias"])==0)).ToArray();
        }
        dados["pagamentos"]=false;
        var faixas=Nomes(root);
        dados["faixasJogo"]=faixas;
        dados["custosAtributosAtivos"]=false;
        if(faixas.Length==4){
            var custos=(Dictionary<string,object>)dados["servicos"];
            string linha=String.Format(CultureInfo.InvariantCulture,"local custoBase, custoPonto = {0}, {1}",custos["atributoBase"],custos["atributoPonto"]);
            var lua=Path.Combine(root,@"Server season 20.2-3\Data\Scripts\LuaScript\B9Consultas.lua");
            dados["custosAtributosAtivos"]=File.ReadLines(lua).Count(s=>s.Trim()==linha)==1;
        }
        return dados;
    }
    public static Dictionary<string,object> Resumo(string[] faixa,int al,string validade,string hora) {
        if(al<0||al>3)throw new ArgumentOutOfRangeException();
        var i=CultureInfo.InvariantCulture;
        var agora=DateTime.ParseExact(hora,"yyyy-MM-dd HH:mm:ss",i);
        var fim=DateTime.ParseExact(validade,"yyyy-MM-dd HH:mm:ss",i);
        // Mesma fronteira de WZ_GetAccountLevel, sem executar a rotina que grava a expiração.
        bool expirou=al>0 && agora>fim;
        int efetivo=expirou?0:al;
        bool aviso=efetivo>0 && (fim-agora).TotalDays<=3;
        return new Dictionary<string,object>{
           {"al",efetivo},{"nome",faixa.Length==4?faixa[efetivo]:null},
           {"estado",expirou?"Vencido":(al==0?"Gratuito":"Vigente")},
           {"validade",al==0?null:validade},{"aviso",aviso},
           {"dias",efetivo>0?(int)Math.Ceiling((fim-agora).TotalDays):0},
           {"referencia",hora}
        };
    }
    public class Linha {
        public string acao {get;set;}
        public string plano {get;set;}
        public string quando {get;set;}
        public string validade {get;set;}
        public int dias {get;set;}
    }
    public static List<Linha> Historico(string pasta,int id) {
        var ret=new List<Linha>();
        if(id<=0)return ret;
        string dir=Path.Combine(pasta,id.ToString(CultureInfo.InvariantCulture));
        if(!Directory.Exists(dir))return ret;
        var j=new JavaScriptSerializer();
        foreach(var f in Directory.GetFiles(dir,"*.confirmado").OrderByDescending(x=>x).Take(30)){
            var info=new FileInfo(f);
            if(info.Length>32768 || (info.Attributes&FileAttributes.ReparsePoint)!=0)throw new InvalidDataException();
            var raw=ProtectedData.Unprotect(File.ReadAllBytes(f),null,DataProtectionScope.CurrentUser);
            var texto=Encoding.UTF8.GetString(raw);
            var obj=j.Deserialize<Dictionary<string,object>>(texto);
            if(Convert.ToInt32(obj["id"])!=id || (string)obj["estado"]!="confirmado")throw new InvalidDataException();
            ret.Add(j.Deserialize<Linha>(texto));
        }
        return ret;
    }
}
