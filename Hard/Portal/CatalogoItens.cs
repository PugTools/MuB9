using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Globalization;
using System.Text;
using System.Xml;
using System.Xml.Linq;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

internal static partial class Portal {
    static readonly object CatalogoSync=new object();
    static byte[] CatalogoEmMemoria;
    static string VersaoDosItens;

    static XElement DocumentoItens(string arquivo) {
        var opt=new XmlReaderSettings {XmlResolver=null,DtdProcessing=DtdProcessing.Prohibit,
            MaxCharactersInDocument=16000000,IgnoreComments=true};
        using(var f=XmlReader.Create(arquivo,opt))return XElement.Load(f);
    }
    static int? InteiroItem(string valor) {
        int v;
        return Int32.TryParse(valor,NumberStyles.Integer,CultureInfo.InvariantCulture,out v)?(int?)v:null;
    }
    static int? NumeroItem(XElement linha,string chave) {
        return InteiroItem((string)linha.Attribute(chave));
    }
    static string ChaveItem(int secao,int indice) {
        return secao.ToString(CultureInfo.InvariantCulture)+"-"+indice.ToString(CultureInfo.InvariantCulture);
    }
    static byte[] CatalogoItens() {
        // Os caminhos são fixos e só o conteúdo dos campos públicos é serializado.
        lock(CatalogoSync) {
            string data=Path.Combine(Server,"Data"), file=Path.Combine(data,@"Item\Item.xml");
            string manager=Path.Combine(data,"ShopManager.txt"), ruudFile=Path.Combine(data,@"ShopRuud\RuudShop.txt");
            string nomes=Path.Combine(Root,@"Ajustes\PT-BR\Ferramentas\Nomes-NPCs.csv");
            string glos=Path.Combine(Root,@"Ajustes\PT-BR\Ferramentas\Nomes-itens.tsv");
            var arquivos=Directory.GetFiles(Path.Combine(data,"Shop"),"*.xml").OrderBy(f=>f,StringComparer.OrdinalIgnoreCase).ToArray();
            string versao=String.Join("|",arquivos.Concat(new[]{file,manager,ruudFile,nomes,glos}).Select(f=>{
                var info=new FileInfo(f);
                if(!info.Exists)return "-";
                if((info.Attributes&FileAttributes.ReparsePoint)!=0||info.Length>16000000)throw new InvalidDataException();
                return info.Name+"/"+info.LastWriteTimeUtc.Ticks+"/"+info.Length;
            }));
            if(CatalogoEmMemoria!=null&&versao==VersaoDosItens)return CatalogoEmMemoria;

            var nomesNpc=new Dictionary<int,string>();
            if(File.Exists(nomes))foreach(string linha in File.ReadLines(nomes)){
                Match m=Regex.Match(linha,"^\"([0-9]+)\";\"[^\"]*\";\"([^\"]+)\"$");
                if(m.Success)nomesNpc[Int32.Parse(m.Groups[1].Value)]=m.Groups[2].Value;
            }
            var ptItens=new Dictionary<string,string>(StringComparer.Ordinal);
            if(File.Exists(glos))foreach(string row in File.ReadLines(glos).Skip(1)){
                var fields=row.Split('\t');
                if(fields.Length!=3)continue;
                string original=fields[1].Trim().Normalize(), traducao=fields[2].Trim();
                if(original.Length==0||traducao.Length==0)continue;
                string anterior;
                // Uma grafia com traduções conflitantes conserva apenas o nome original.
                ptItens[original]=ptItens.TryGetValue(original,out anterior)&&anterior!=traducao?null:traducao;
            }
            var itens=new List<object>();
            var chaves=new HashSet<string>(StringComparer.Ordinal);
            foreach(var sec in DocumentoItens(file).Elements("Section")){
                int? secao=NumeroItem(sec,"Index");
                if(!secao.HasValue)continue;
                foreach(var r in sec.Elements("Item")){
                    int? indice=NumeroItem(r,"Index");
                    string nome=((string)r.Attribute("Name")??"").Trim();
                    if(!indice.HasValue||nome.Length==0)continue;
                    string chave=ChaveItem(secao.Value,indice.Value);
                    if(!chaves.Add(chave))continue;
                    string pt;
                    ptItens.TryGetValue(nome.Normalize(),out pt);
                    itens.Add(new {chave,nome,pt,secao,indice,grupo=(string)sec.Attribute("Name"),
                        nivel=NumeroItem(r,"RequireLevel"),forca=NumeroItem(r,"RequireStrength"),
                        agilidade=NumeroItem(r,"RequireDexterity"),vitalidade=NumeroItem(r,"RequireVitality"),
                        energia=NumeroItem(r,"RequireEnergy"),comando=NumeroItem(r,"RequireLeadership"),
                        largura=NumeroItem(r,"Width"),altura=NumeroItem(r,"Height"),
                        durabilidade=NumeroItem(r,"Durability"),durabilidadeMagica=NumeroItem(r,"MagicDurability"),
                        danoMin=NumeroItem(r,"DamageMin"),danoMax=NumeroItem(r,"DamageMax"),defesa=NumeroItem(r,"Defense"),
                        classes=RankFamilies.Where(c=>r.Attribute(c)!=null).ToDictionary(c=>c,c=>NumeroItem(r,c))});
                }
            }

            var lojas=new List<object>();
            int lojasIndisponiveis=0;
            foreach(var linha in File.ReadLines(manager)){
                var partes=linha.Split(new[]{"//"},2,StringSplitOptions.None);
                var campos=Regex.Split(partes[0].Trim(),@"\s+");
                if(campos.Length!=5)continue;
                int? loja=InteiroItem(campos[0]),monstro=InteiroItem(campos[1]);
                if(!loja.HasValue||!monstro.HasValue)continue;
                int id=loja.Value,npc=monstro.Value;
                string prefixo=id.ToString("000",CultureInfo.InvariantCulture)+" - ";
                var xml=arquivos.Where(f=>Path.GetFileName(f).StartsWith(prefixo,StringComparison.Ordinal)).ToArray();
                if(xml.Length!=1){lojasIndisponiveis++;continue;}
                string pt;
                nomesNpc.TryGetValue(npc,out pt);
                string nome=partes.Length==2?partes[1].Trim():"NPC "+npc;
                var ofertas=new List<object>();
                XElement lojaAtual;
                try{lojaAtual=DocumentoItens(xml[0]);}
                catch(XmlException){lojasIndisponiveis++;continue;}
                catch(IOException){lojasIndisponiveis++;continue;}
                foreach(var r in lojaAtual.Descendants("Item")){
                    int? sec=NumeroItem(r,"Section"),idx=NumeroItem(r,"Type");
                    if(!sec.HasValue||!idx.HasValue)continue;
                    var chave=ChaveItem(sec.Value,idx.Value);
                    if(!chaves.Contains(chave))continue;
                    ofertas.Add(new {chave,aba=NumeroItem(r.Parent,"Index"),nivel=NumeroItem(r,"Level"),
                        sorte=NumeroItem(r,"Luck"),skill=NumeroItem(r,"Skill"),opcao=NumeroItem(r,"Option")});
                }
                lojas.Add(new{id,npc,nome,pt,mapa=InteiroItem(campos[2]),x=InteiroItem(campos[3]),y=InteiroItem(campos[4]),ofertas});
            }
            var ruud=new List<object>();
            int? bloco=null;
            foreach(string linha in File.ReadLines(ruudFile)){
                var limpa=linha.Split(new[]{"//"},2,StringSplitOptions.None)[0].Trim();
                if(limpa.Length==0)continue;
                if(limpa.Equals("end",StringComparison.OrdinalIgnoreCase)){bloco=null;continue;}
                if(!bloco.HasValue){bloco=InteiroItem(limpa);continue;}
                if(bloco.Value<1||bloco.Value>RankFamilies.Length+1)continue;
                var v=Regex.Split(limpa,@"\s+").Select(InteiroItem).ToArray();
                if(v.Length!=4||v.Any(k=>!k.HasValue||k.Value<0))continue;
                var chave=ChaveItem(v[0].Value,v[1].Value);
                if(!chaves.Contains(chave))continue;
                ruud.Add(new {chave,classe=bloco.Value==1?null:RankFamilies[bloco.Value-2],preco=v[3],quantidade=v[2]});
            }
            var json=new JavaScriptSerializer{MaxJsonLength=16000000};
            CatalogoEmMemoria=Encoding.UTF8.GetBytes(json.Serialize(new {itens,lojas,ruud,lojasIndisponiveis}));
            VersaoDosItens=versao;
            return CatalogoEmMemoria;
        }
    }
}