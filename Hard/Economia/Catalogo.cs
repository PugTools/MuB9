// Leitura da distribuição instalada. Não inicializa serviços nem abre bancos.
using System;
using System.IO;
using System.Text;
using System.Xml;
using System.Xml.Linq;
using System.Collections.Generic;
using System.Linq;
using System.Web.Script.Serialization;
using System.Text.RegularExpressions;
using System.Globalization;
using System.Security.Cryptography;
using D = System.Collections.Generic.Dictionary<string,object>;
using K = System.Collections.Generic.Dictionary<string,int>;

public sealed class CatalogoHard {
    readonly string servidor, dados, destino;
    readonly string atualizado = DateTimeOffset.UtcNow.ToString("o");
    readonly JavaScriptSerializer json = new JavaScriptSerializer {MaxJsonLength=32000000};
    readonly List<string> avisos = new List<string>();
    readonly List<object> taxas = new List<object>();
    readonly Dictionary<string,string> arquivos = new Dictionary<string,string>();
    readonly List<D> receitas = new List<D>();
    readonly Dictionary<int,string> itens = new Dictionary<int,string>();
    readonly HashSet<string> ids = new HashSet<string>();
    readonly Dictionary<int,int> dropPorMapa = new Dictionary<int,int>();
    readonly Dictionary<int,List<KeyValuePair<string,int>>> pesos = new Dictionary<int,List<KeyValuePair<string,int>>>();
    readonly Dictionary<int,string[]> rates = new Dictionary<int,string[]>();
    readonly Dictionary<string,K> configs = new Dictionary<string,K>();
    readonly Dictionary<string,string[]> originais = new Dictionary<string,string[]>();
    static int I(string s){return Int32.Parse(s,CultureInfo.InvariantCulture);}
    static int N(XElement n,string field,int missing=-1){return n.Attribute(field)==null?missing:I(n.Attribute(field).Value);}
    static string S(XElement n,string field){return n==null ? "" : ((string)n.Attribute(field)??"").Trim();}
    static string[] Parts(string s){return Regex.Split(s.Trim(),@"\s+");}
    static string SemComentario(string s){return s.Split(new[]{"//"},2,StringSplitOptions.None)[0].Trim();}
    static bool Digits(string s){return Regex.IsMatch(s,@"^\d+");}
    public CatalogoHard(string server,string output){
        servidor=server; dados=Path.Combine(servidor,"Data"); destino=output;
    }
    string Read(string f) {
        var path=Path.IsPathRooted(f)?f:Path.Combine(dados,f);
        var bytes=File.ReadAllBytes(path);
        using(var sha=SHA256.Create()) arquivos[path.Substring(servidor.Length+1)]=BitConverter.ToString(sha.ComputeHash(bytes)).Replace("-","");
        try {return new UTF8Encoding(false,true).GetString(bytes).TrimStart('\uFEFF');}
        catch (DecoderFallbackException) {return Encoding.GetEncoding(1252).GetString(bytes);}
    }
    static string NoComments(string source){
        // A distribuição contém comentários aninhados e linhas de "--".
        // Descarta o bloco completo, inclusive comentários internos, exclusivamente em memória.
        var b=new StringBuilder(source.Length);int pos=0,depth=0;
        foreach(Match m in Regex.Matches(source,@"<!--|-->")){
            if(depth==0 && m.Value=="-->") continue;
            if(depth==0) b.Append(source,pos,m.Index-pos);
            if(m.Value=="<!--") depth++; else depth--;
            pos=m.Index+m.Length;
        }
        if(depth!=0)throw new FormatException("Comentário não finalizado.");
        b.Append(source,pos,source.Length-pos);return b.ToString();
    }
    XElement Xml(string path) {
        var text=Read(path);
        if(path==@"Monster\Monster.xml"){
            var duplicated=new Regex(@"( ExtraDefense=""\d+"")([^<>\r\n]*?)\1");
            int duplicates=duplicated.Matches(text).Count;
            if(duplicates>0){avisos.Add("Monster.xml · "+duplicates+" atributos ExtraDefense repetidos, valores idênticos removidos em memória.");text=duplicated.Replace(text,"$1$2");}
        }
        if(path.EndsWith("ElementalUpgrade.xml",StringComparison.Ordinal) && text.Contains("Level0=\"0\" Level0=\"0\"")){
            avisos.Add("ElementalUpgrade.xml contém Level0 repetido com valor idêntico. A leitura eliminou a repetição em memória.");
            text=text.Replace("Level0=\"0\" Level0=\"0\"","Level0=\"0\"");
        }
        text=Regex.Replace(text,@"&(?!amp;|quot;|lt;|gt;|apos;|#\d+;|#x[A-Fa-f0-9]+;)","&amp;");
        try {
            using(var reader=XmlReader.Create(new StringReader(NoComments(text).Trim()),new XmlReaderSettings{XmlResolver=null,DtdProcessing=DtdProcessing.Prohibit}))
                return XElement.Load(reader);
        } catch(Exception e){throw new Exception(Path.GetFileName(path)+" · "+e.Message,e);}
    }
    void Publish(string file,object value){
        string text=json.Serialize(value);
        string path=Path.Combine(destino,file);
        if(File.Exists(path) && File.ReadAllText(path)==text)return;
        string tmp=path+"."+Guid.NewGuid().ToString("N")+".tmp";
        File.WriteAllText(tmp,text,new UTF8Encoding(false));
        if(File.Exists(path)) File.Replace(tmp,path,null);else File.Move(tmp,path);
    }
    static string[] Lines(string raw){return Regex.Split(raw,@"\r?\n");}
    K Dat(string module,string name){
        string key=module+":"+name;
        if(configs.ContainsKey(key))return configs[key];
        var lines=Lines(Read(Path.Combine(servidor,module,"DATA","GameServerInfo - "+name+".dat")));
        var found=new K(StringComparer.OrdinalIgnoreCase);
        foreach(string line in lines){
            var m=Regex.Match(line,@"^\s*([A-Za-z0-9_]+)\s*=\s*(-?\d+)\s*(?:$|[;/])");
            if(!m.Success)continue;
            string k=m.Groups[1].Value;
            if(found.ContainsKey(k))avisos.Add("Parâmetro repetido em "+key+" · "+k);
            found[k]=I(m.Groups[2].Value);
        }
        originais[key]=lines; return configs[key]=found;
    }
    object Taxas(string module) {
        var common=Dat(module,"Common");var custom=Dat(module,"Custom");var command=Dat(module,"Command");
        var tiers=new List<object>();
        foreach(int id in Enumerable.Range(0,4)){
            string suffix="_AL"+id;
            tiers.Add(new { al=id, xp=common["AddExperienceRate"+suffix],master=common["AddMasterExperienceRate"+suffix],
                evento=common["AddEventExperienceRate"+suffix],quest=common["AddQuestExperienceRate"+suffix],
                itemDrop=common["ItemDropRate"+suffix],zen=common["MoneyAmountDropRate"+suffix],
                gpValor=common["CashShopGoblinPointValue"+suffix],gpIntervalo=common["CashShopGoblinPointDelay"],
                armazens=command["CommandWareNumber"+suffix],pkZen=command["CommandPKClearMoney"+suffix],
                resetLigado=command["CommandResetSwitch"],resetHabilitado=command["CommandResetEnable"+suffix],
                resetNivel=command["CommandResetLevel"+suffix],resetPontos=command["CommandResetPoint"+suffix],
                resetZen=command["CommandResetMoney"+suffix],resetAuto=command["CommandResetAutoEnable"+suffix],
                resetMaster=command["CommandMasterResetSwitch"],resetAvancado=command["CommandEnhanceResetSwitch"],
                gerarZen=command["CommandMoneySwitch"],evolucaoPorComando=command["CommandChangeSwitch"],
                farmLigado=custom["CustomAttackOfflineSwitch"],farmHabilitado=custom["CustomAttackOfflineEnable"+suffix],
                farmZen=custom["CustomAttackOfflineRequireMoney"+suffix],farmLimite=custom["CustomAttackOfflineMaxUsingTime"+suffix],
                gpFarm=custom["CustomAttackOfflineGPGain"],gpLoja=custom["CustomStoreOfflineGPGain"]});
        }
        if(common.Keys.Any(k=>Regex.IsMatch(k,@"_AL[4-9]$"))) throw new InvalidDataException("Revisar número de tipos de conta.");
        return tiers;
    }
    class Mapa {
        public int id; public string nome; public int? zen,nivel; public string[] terreno;
        public bool? helper,loja,troca; public int? xpMapa,zenMapa,dropMapa;
        public readonly List<Destino> destinos=new List<Destino>();
        public readonly List<object> npcs=new List<object>(),spots=new List<object>();
        public readonly HashSet<int> monstros=new HashSet<int>();
    }
    class Destino {public int id,nivel,zen,al; public string nome; public int? nivelMax,resetMin,resetMax;}
    class Bicho {
        public int id,nivel,danoMin,danoMax,defesa,respawn,expNivel;public long hp;
        public string nome; public bool elite;
        public readonly SortedSet<int> mapas=new SortedSet<int>();
        public readonly SortedSet<string> drops=new SortedSet<string>(StringComparer.OrdinalIgnoreCase);
    }
    readonly SortedDictionary<int,Mapa> atlas=new SortedDictionary<int,Mapa>();
    readonly SortedDictionary<int,Bicho> bestiario=new SortedDictionary<int,Bicho>();
    readonly HashSet<int> destinosPublicos=new HashSet<int>();
    static int? Req(string s){return s=="*"||s=="-1"?(int?)null:I(s);}
    void Portais(){
        var names=Xml(@"Move\MapAttribute.xml").Elements("Map").GroupBy(m=>N(m,"MapNumber")).ToDictionary(g=>g.Key,g=>S(g.First(),"Name"));
        foreach(string text in Lines(Read(@"MapManager.txt"))){
            string row=SemComentario(text);if(!Digits(row))continue;
            var a=Parts(row);
            if(a.Length!=16)throw new FormatException("MapManager · número de colunas inesperado em "+a[0]);
            int id=I(a[0]);rates.Add(id,a);
            string nome=names.ContainsKey(id)?names[id]:text.Split(new[]{"//"},StringSplitOptions.None).Last().Trim();
            if(String.IsNullOrWhiteSpace(nome)) continue;
            atlas.Add(id,new Mapa{id=id,nome=nome,helper=a[10]=="1",troca=a[11]=="1",loja=a[12]=="1",xpMapa=I(a[3]),dropMapa=I(a[4]),zenMapa=I(a[8])});
        }
        var gates=Xml(@"Move\Gate.xml").Elements("Gate").GroupBy(n=>N(n,"Index")).ToDictionary(g=>g.Key,g=>g.First());
        foreach(string text in Lines(Read(@"Move\Move.txt"))){
            string row=SemComentario(text);if(!Digits(row))continue;
            var parts=row.Split('"');if(parts.Length!=3)throw new InvalidDataException("Nome de destino inválido.");
            var a=Parts(parts[2]);int idx=I(a[6]);
            if(!gates.ContainsKey(idx)){avisos.Add("Gate ausente para "+parts[1]); continue;}
            var gate=gates[idx];
            int map=N(gate,"Map");
            if(!atlas.ContainsKey(map)){avisos.Add("Destino sem linha em MapManager · "+parts[1]+" mapa "+map);continue;}
            Mapa m=atlas[map];
            var dst=new Destino {id=I(parts[0].Trim()),nome=parts[1],nivel=Math.Max(I(a[1]),N(gate,"MinLevel")),zen=I(a[0]),al=Math.Max(I(a[5]),N(gate,"AccountLevel")),nivelMax=Req(a[2]),resetMin=Req(a[3]),resetMax=Req(a[4])};
            m.destinos.Add(dst);
            if(m.nivel==null||dst.nivel<m.nivel || (dst.nivel==m.nivel&&dst.zen<m.zen)){m.nivel=dst.nivel;m.zen=dst.zen;}
            // Somente teletransportes públicos e fixos, sem salas de competição.
            if(dst.al==0 && (map==6 || !Regex.IsMatch(dst.nome,@"Event|Siege|Arena|LorenDeep|Crywolf|Raklion|Vulcanus|Ferea|Nixies|Swamp of Darkness",RegexOptions.IgnoreCase)))
                destinosPublicos.Add(map);
        }
    }
    static int MapFile(string file){return I(Path.GetFileName(file).Split(' ')[0]);}
    void TerrenoArena(){
        var entry=Xml(@"Move\MapAttribute.xml").Elements("Map").Single(m=>N(m,"MapNumber")==6);
        if(S(entry,"FileName")!="Terrain7.att")throw new InvalidDataException("Revisar terreno da Arena.");
        var t=File.ReadAllBytes(Path.Combine(dados,@"Terrain\Terrain7.att"));
        if(t.Length!=65539||t[0]!=0||t[1]!=255||t[2]!=255)throw new InvalidDataException("Formato do terreno mudou.");
        var walk=new bool[65536];
        var q=new Queue<int>();
        int p=62+117*256;walk[p]=true;q.Enqueue(p);
        while(q.Count>0){
            int n=q.Dequeue();
            foreach(int v in new[]{n-1,n+1,n-256,n+256}){
                if(v>=0&&v<65536&&Math.Abs(v%256-n%256)<=1&&!walk[v]&&t[v+3]<2){walk[v]=true;q.Enqueue(v);}
            }
        }
        var cells=new string[187];
        for(int y=0;y<cells.Length;y++){
            var line=new char[102];
            for(int x=0;x<line.Length;x++){
                int j=x+256*y;line[x]=!walk[j]?'0':t[j+3]==0?'1':'2';
            }
            cells[y]=new string(line);
        }
        atlas[6].terreno=cells;
    }
    void Criaturas(){
        var ms=Xml(@"Monster\Monster.xml").Elements("Monster").GroupBy(n=>N(n,"Index")).ToDictionary(g=>g.Key,g=>g.First());
        foreach(string file in Directory.GetFiles(Path.Combine(dados,@"Monster\MonsterSetBase"),"*.xml").OrderBy(s=>s)){
            int map=MapFile(file);
            if(!destinosPublicos.Contains(map))continue;
            var spawn=Xml(file);var area=atlas[map];
            foreach(var entry in spawn.Elements().Where(n=>new[]{"NPC","SPOT","MONSTER"}.Contains(n.Name.LocalName)).Elements("Config")){
                if(map==6 && (entry.Parent.Name!="SPOT" || N(entry,"Quantity")<2))continue;
                int id=N(entry,"Class");if(!ms.ContainsKey(id)){avisos.Add("Classe sem definição "+id+" no mapa "+map);continue;}
                var n=ms[id];string nome=S(n,"Name");
                if(nome.Length==0||Regex.IsMatch(nome,@"\b(GM|Event|Secret|Invasion|Boss|Christmas|Halloween|Santa|Easter|Cherry Blossom|New Year|Golden|Happy Hour)\b",RegexOptions.IgnoreCase))continue;
                if(entry.Parent.Name=="NPC"){
                    if(N(n,"Type")==1 && N(entry,"PositionX")>=0 && N(entry,"PositionY")>=0)
                        area.npcs.Add(new{id,nome,x=N(entry,"PositionX"),y=N(entry,"PositionY")});
                    continue;
                }
                if(N(n,"Type")!=0 || N(entry,"Quantity",1)<=0)continue;
                if(!bestiario.ContainsKey(id))
                    bestiario.Add(id,new Bicho{id=id,nome=nome,nivel=N(n,"Level"),hp=Int64.Parse(S(n,"MaxLife")),danoMin=N(n,"DamageMin"),danoMax=N(n,"DamageMax"),defesa=N(n,"Defense"),respawn=N(n,"RegenTime"),expNivel=N(n,"MonsterExpLevel"),elite=N(n,"EliteMonster",0)==1});
                var mon=bestiario[id];mon.mapas.Add(map);area.monstros.Add(id);
                if(entry.Parent.Name=="SPOT" && N(entry,"Quantity")>=2 && N(entry,"BeginPosX")>=0 && N(entry,"BeginPosY")>=0 && N(entry,"EndPosX")>=0 && N(entry,"EndPosY")>=0)
                    area.spots.Add(new{id,nome,x=(N(entry,"BeginPosX")+N(entry,"EndPosX"))/2,y=(N(entry,"BeginPosY")+N(entry,"EndPosY"))/2,quantidade=N(entry,"Quantity")});
            }
        }
    }
    int totalDrops=0, semTaxa=0, tabelas=0;
    void Drop(){
        foreach(string file in Directory.GetFiles(Path.Combine(dados,@"Item\MonsterDropManager"),"*.xml").OrderBy(s=>s)){
            int map=MapFile(file);int count=0;tabelas++;
            foreach(var n in Xml(file).Elements("MonsterDrop")){
                totalDrops++;int id=N(n,"MonsterClass");int peso=N(n,"DropRate");
                if(peso<=0){semTaxa++;continue;}count++;
                if(!bestiario.ContainsKey(id)||!bestiario[id].mapas.Contains(map))continue;
                string nome=S(n,"Name");
                if(nome.Length==0 || Regex.IsMatch(nome,@"\b(Secret|Event|GM|Quest|Lucky Box)\b",RegexOptions.IgnoreCase))continue;
                bestiario[id].drops.Add(nome);
                if(map==0 && id==3){
                    if(!pesos.ContainsKey(id))pesos[id]=new List<KeyValuePair<string,int>>();
                    pesos[id].Add(new KeyValuePair<string,int>(nome,peso));
                }
            }
            dropPorMapa[map]=count;
        }
    }

    string Item(int cat,int idx){
        int id=cat*512+idx;
        return itens.ContainsKey(id) ? itens[id]+" ["+cat+"/"+idx+"]" : "["+cat+"/"+idx+"]";
    }
    string RawItem(int code){return Item(code/512,code%512);}
    D Recipe(string key,string nome,string grupo,decimal? chance=null,int? money=null,string mat=null,string result=null,string fail=null,int? cap=null,int[] al=null){
        if(chance<0||chance>100 ||cap>100 ||cap<0||money<0)throw new InvalidDataException("Taxa ou custo inválido em "+key);
        var id=key;int k=1;while(!ids.Add(id)){k++;id=key+"."+k;}
        D r=new D{{"id",id},{"nome",String.IsNullOrWhiteSpace(nome)?key:nome},{"grupo",grupo},{"base",chance},{"limite",cap},{"al",al??new int[0]},{"zen",money},{"materiais",mat},{"sucesso",result},{"falha",fail}};
        receitas.Add(r);return r;
    }
    void ChaosDat(){
        var game=Dat("GameServer","ChaosMix");var cs=Dat("GameServerCS","ChaosMix");
        string section="Chaos";var namedRates=new Dictionary<string,string>{
            {"ChaosItemMixRate","Item Chaos"},{"Wing1MixRate","Asas de 1ª geração"},{"Wing2MixRate","Asas de 2ª geração"},{"Wing3MixRate","Asas de 3ª geração"},{"Wing4MixRate","Asas de 4ª geração"},
            {"HornOfFenrirMixRate","Chifre de Fenrir"},{"HornOfFenrirUpgradeMixRate","Melhoria do Chifre de Fenrir"},{"PetMixRate","Pet"},{"DinorantMixRate","Dinorant"},{"FruitMixRate","Fruta"},
            {"LegendaryEnhancemetStage","Aprimoramento Legendary"},{"LegendaryEnhancemetStageElite","Aprimoramento Legendary Elite"}};
        foreach(string line in originais["GameServer:ChaosMix"]){
            var header=Regex.Match(line,@"^;\s+(.+?) Mix Settings");
            if(header.Success)section=header.Groups[1].Value;
            var found=Regex.Match(line,@"^\s*(\w+?)_AL0\s*=");
            if(!found.Success)continue;
            string key=found.Groups[1].Value;
            if(key=="CustomMaxChaosMixLevelAllowed"||key=="TrophiesOfBattleMixRateAdd")continue;
            var tiers=Enumerable.Range(0,4).Select(t=>game[key+"_AL"+t]).ToArray();
            var alt=cs.ContainsKey(key+"_AL0")?Enumerable.Range(0,4).Select(t=>cs[key+"_AL"+t]).ToArray():new int[0];
            string capKey=key.Replace("MixRate","MaxRate");
            int? cap=game.ContainsKey(capKey)?(int?)game[capKey]:null;
            string title=namedRates.ContainsKey(key)?namedRates[key]:Regex.Replace(key,@"(?<=[a-z])(?=[A-Z0-9])"," ").Replace(" Mix Rate","").Trim();
            if(key.StartsWith("PlusItemLevelMixRate"))title="Equipamento +"+(9+I(key.Substring("PlusItemLevelMixRate".Length)))+" (faixa "+key.Last()+")";
            var rec=Recipe("GS."+key,title,"Chaos · "+section,tiers[0]<0?(decimal?)null:tiers[0],null,null,null,null,cap,tiers);
            if(!tiers.SequenceEqual(alt)){rec["alCS"]=alt;avisos.Add("Taxas de combinação diferentes no CS em "+key);}
        }
        foreach(var key in cs.Keys.Where(k=>k.EndsWith("MixRate_AL0")&&!game.ContainsKey(k))){
            string id=key.Substring(0,key.Length-4);
            var r=Recipe("CS."+id,id,"Chaos · apenas GameServerCS",cs[key],cs.ContainsKey(id.Replace("MixRate","MixMoney")+"_AL0")?(int?)cs[id.Replace("MixRate","MixMoney")+"_AL0"]:null);
            r["alCS"]=Enumerable.Range(0,4).Select(t=>cs[id+"_AL"+t]).ToArray();
            if(cs.ContainsKey(id.Replace("MixRate","MixAddLevelMoney")+"_AL0")) r["acrescimoNivel"]=cs[id.Replace("MixRate","MixAddLevelMoney")+"_AL0"];
        }
    }
    void Mastery(string path,string prefix,string group){
        var doc=Xml(path);
        var materials=doc.Descendants("Material").GroupBy(v=>N(v,"ID")).ToDictionary(g=>g.Key,g=>g.First());
        var random=doc.Descendants("Result").GroupBy(v=>N(v,"ID")).ToDictionary(g=>g.Key,g=>g.First().Elements("Item").Select(e=>S(e,"Name")).ToArray());
        var combinations=doc.Descendants("Mix");
        var repeated=combinations.GroupBy(v=>N(v,"ID")).Where(g=>g.Count()>1).ToList();
        if(repeated.Count>0)avisos.Add(Path.GetFileName(path)+" · "+repeated.Count+" IDs de combinação repetidos, variações identificadas pelo sufixo sequencial.");
        int missing=0;
        foreach(var mix in combinations){
            string key=prefix+"."+S(mix,"ID");
            var mats=new List<string>();var list=mix.Element("MaterialList");
            for(int i=0;i<8;i++){
                int mid=N(list,"MID"+i);
                if(mid<0)continue;
                string label=S(list,"M"+i+"Name");
                if(materials.ContainsKey(mid)){
                    var m=materials[mid];if(label.Length==0)label=S(m,"Name");
                    int l=N(m,"LevelMin"),u=N(m,"LevelMax"),lo=N(m,"CountMin"),hi=N(m,"CountMax");
                    string quant=lo>=1?lo+(lo==hi?"":"–"+hi)+"× ":"";
                    string req=(l>0?" +"+l:"")+(u>=0&&u<15&&u!=l?" até +"+u:"");
                    mats.Add(quant+(label.Length>0?label:"material "+mid)+req);
                }else{mats.Add(label.Length>0?label:"material "+mid);missing++;}
            }
            var res=mix.Element("ResultItem");
            string output=S(res,"Name");
            int rnd=N(mix,"RandomID");
            if(rnd>=0&&random.ContainsKey(rnd))output="Sorteio entre "+string.Join(", ",random[rnd]);
            else if(N(mix,"ItemBagIndex")>=0)output="Bolsa de recompensa "+S(mix,"ItemBagIndex");
            int price=N(mix,"Money");
            var r=Recipe(key,S(mix,"Name").TrimStart('-',' ',':'),group,N(mix,"SuccessRate")>=0?(decimal?)N(mix,"SuccessRate"):null,
                price==0?(int?)0:null,mats.Count>0?String.Join(" · ",mats):null,String.IsNullOrEmpty(output)?null:output);
            if(price>0){r["valor"]=price;r["tipoMoeda"]=S(mix,"MoneyType");}
            r["nivel"]=N(mix,"RequiereLevel");
        }
        if(missing>0)avisos.Add(group+" · "+missing+" referências a materiais sem definição.");
    }
    void Sockets(){
        var doc=Xml(@"Item\SocketSystemCombination - Settings\SocketSystemCombinationMix.xml");
        foreach(var e in doc.Elements().Where(x=>x.Attribute("MixRate")!=null))
            Recipe("Soquete."+e.Name.LocalName,e.Name.LocalName,"Soquetes",N(e,"MixRate"),N(e,"MixMoney"));
        foreach(var e in doc.Descendants("Level"))Recipe("Esfera."+S(e,"ID"),"Esfera de semente · faixa "+S(e,"ID"),"Soquetes",N(e,"Rate"),N(e,"Money"),"Runas × "+S(e,"RuneCnt"));
        var up=Xml(@"Item\SocketSystemCombination - Settings\SocketSystemCombinationMixUpgrade.xml");
        var suc=up.Element("CombinationResult").Elements().ToDictionary(e=>N(e,"ID"));
        var fail=up.Element("CombinationFail").Elements().ToDictionary(e=>N(e,"ID"));
        foreach(var e in up.Element("CombinationMaterials").Elements()){
            int id=N(e,"ID");string nome=Item(N(e,"ItemCat"),N(e,"ItemIndex"));
            var m=new List<string>{nome+" +"+S(e,"ItemMinLevel")+" a +"+S(e,"ItemMaxLevel")+" · mínimo de "+S(e,"MinSocketCount")+" soquetes"};
            foreach(var q in up.Element("CombinationRequirements").Elements().Where(y=>N(y,"StartID")<=id&&N(y,"EndID")>=id))
                m.Add(S(q,"ItemCount")+"× "+Item(N(q,"ItemCat"),N(q,"ItemIndex")));
            var result=suc[id];var loss=fail[id];
            string desc="FailType "+S(loss,"FailType")+" · "+Item(N(loss,"ItemCat"),N(loss,"ItemIndex"))+" · ClearSockets "+S(loss,"ClearSockets");
            Recipe("Soquete.Upgrade."+id,"Evoluir "+nome,"Soquetes",N(result,"SuccessRate")/100m,N(e,"ReqMoney"),String.Join(" · ",m),Item(N(result,"ItemCat"),N(result,"ItemIndex")),desc);
        }
    }
    void Guardian(){
        string[] titles={"Ressuscitar espírito","Ressuscitar guardião","Aprimorar guardião","Trocar opção","Evoluir guardião","Guardião raro","Espírito divino","Variação de espírito divino"};
        int mode=-1;
        foreach(string line in Lines(Read(@"Item\Guardian - Settings\GuardianMix.txt"))){
            string text=SemComentario(line);if(!Digits(text))continue;
            var a=Parts(text);
            if(a.Length==1){mode=I(a[0]);continue;}
            string key="Guardian."+mode+"."+a[0],title=titles[mode]+" · "+a[0];
            if(mode==3){Recipe(key,title,"Guardiões",null,null,Item(I(a[1]),I(a[2]))+" × "+a[3]);continue;}
            if(mode==5||mode==7){Recipe(key,title,"Guardiões",I(a[3])/10000m,null,null,Item(I(a[1]),I(a[2])));continue;}
            int offset=mode==2?1:5;
            var mats=new List<string>();
            if(mode!=2)mats.Add(Item(I(a[1]),I(a[2]))+" +"+a[3]);
            for(int j=offset;j<offset+15;j+=3)if(Digits(a[j]))mats.Add(Item(I(a[j]),I(a[j+1]))+" × "+a[j+2]);
            string result=mode!=2&&Digits(a[22])?Item(I(a[22]),I(a[23])):null;
            var rec=Recipe(key,title,"Guardiões",null,I(a[offset+15]),String.Join(" · ",mats),result,mode==2?"FailType "+a[18]:null);
            rec["taxaBruta"]=I(a[offset+16]);
        }
    }
    void Elemental(){
        var ele=Xml(@"Item\ElementalItemRefinemen - Settings\ElementalItemRefinemenMixRate.xml");
        foreach(var r in ele.Element("RankUpgrade").Elements("Info").Where(v=>N(v,"Rank")<=N(ele.Element("RankUpgrade"),"MaxRank")))
            Recipe("Elemental.Rank."+S(r,"Rank"),"Errtel · rank "+S(r,"Rank"),"Elemental",null,N(r,"Money"));
        foreach(var e in ele.Elements().Where(v=>v.Name=="LevelUp"||v.Name=="SpecialLevelUp")){
            foreach(var r in e.Elements("Info"))for(int i=0;i<5;i++){
                int rate=N(r,"Rate"+i),price=N(r,"Money"),runes=N(r,"ElementalRune"+i);
                if(rate<0)continue;
                Recipe("Elemental."+e.Name+"."+S(r,"Level")+"."+i,e.Name+" · nível "+S(r,"Level")+" · opção "+i,"Elemental",rate,price<0?(int?)null:price,runes<0?null:"Runas elementais × "+runes);
            }
        }
        foreach(var r in ele.Element("ErrtelRate").Elements("Info")){
            var rec=Recipe("Elemental.Resultado."+S(r,"Index"),S(r,"Name"),"Elemental · pesos de resultado",null,null,null,S(r,"Name"));
            rec["taxaBruta"]=N(r,"Rate");
        }
        var up=Xml(@"Item\ElementalItemRefinemen - Settings\ElementalUpgrade.xml");
        foreach(var r in up.Descendants("Mix")){
            string item=Item(N(r,"MainType"),N(r,"MainIndex"));
            var extra=Enumerable.Range(0,4).Select(i=>Item(N(r,"MType"+i),N(r,"MIndex"+i))+" · dur. "+S(r,"MDur"+i));
            Recipe("Pentagrama."+S(r,"MainIndex"),"Melhoria de "+item,"Elemental",null,null,item+" · "+String.Join(" · ",extra),Item(N(r,"RType"),N(r,"RIndex")));
        }
        foreach(var r in up.Descendants("LevelUpInfo")){
            for(int i=0;i<=10;i++)if(N(r,"Level"+i)>=0)
                Recipe("Elemental."+r.Parent.Name+"."+i,r.Parent.Name+" · "+i,"Elemental",N(r,"Level"+i),null,"Runas × "+S(r,"ElementalRune"+i));
        }
        foreach(var r in up.Descendants("ErrtelInfo"))for(int i=0;i<=10;i++)if(N(r,"Level"+i)>=0)
            Recipe("Errtel."+S(r,"MasteryGrade")+"."+S(r,"Rank")+"."+i,"Errtel · grau "+S(r,"MasteryGrade")+" · rank "+S(r,"Rank")+" · nível "+i,"Elemental",N(r,"Level"+i));
        foreach(string line in Lines(Read(@"Item\Pentagram - Settings\PentagramJewelMixRate.txt"))){
            var a=Parts(SemComentario(line));if(a.Length!=6||!Digits(a[0]))continue;
            for(int i=1;i<=5;i++){
                var rec=Recipe("Desmonte."+a[0]+"."+(i-1),"Desmonte de Errtel · índice "+a[0]+" · rank "+(i-1),"Elemental");
                rec["taxaBruta"]=I(a[i]);
            }
        }
        foreach(var r in Xml(@"Item\ArchangelUpgrade - Setting\ArchangelUpgradeMix.xml").Elements("Item"))
            Recipe("Archangel."+S(r,"Index"),"Arcanjo · "+RawItem(N(r,"Index")),"Arcanjo",null,null,RawItem(N(r,"Index")),RawItem(N(r,"IndexResult")));
    }
    void Chaos(){
        foreach(var n in Xml(@"Item\Item.xml").Descendants("Item")){
            var id=N(n.Parent,"Index")*512+N(n,"Index");
            itens.Add(id,S(n,"Name"));
        }
        ChaosDat();
        Sockets();
        Guardian();
        Elemental();
        Mastery(@"Item\GoblinCombination - Settings\GoblinCombination.xml","Goblin","Goblin");
        Mastery(@"Item\Mastery - Settings\MasteryItemMix.xml","Mastery","Mastery");
        Console.WriteLine("Chaos · {0} registros, {1} com taxa e {2} com Zen",receitas.Count,receitas.Count(r=>r["base"]!=null),receitas.Count(r=>r["zen"]!=null));
        Publish("chaos.json",receitas);
    }

    public void Execute(){
        Chaos();Portais();TerrenoArena();Criaturas();Drop();
        Publish("taxas.json",new {atualizado,game=Taxas("GameServer"),cs=Taxas("GameServerCS")});
        Publish("atlas.json",new {atualizado,mapas=atlas.Values.ToList(),monstros=bestiario.Values.ToList()});
        Console.WriteLine("{0} mapas, {1} criaturas, {2} spots, {3} NPCs, {4} drops, {5} inativos",atlas.Count,bestiario.Count,atlas.Values.Sum(m=>m.spots.Count),atlas.Values.Sum(m=>m.npcs.Count),totalDrops,semTaxa);
        foreach(var s in avisos.Take(10))Console.WriteLine(s);
    }
}
