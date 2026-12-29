from pathlib import Path
import sys,zipfile
here=Path(__file__).resolve().parent
if (here/'Spots.zip').exists():raise SystemExit('Pacote já gerado. Use Aplicar.ps1 para verificar ou instalar.')
sys.path.insert(0,str(here.parent/'SpotsGeral28'))
from gerar import *
here=Path(__file__).resolve().parent
atlas=json.loads(atlasfile.read_bytes())
maps={m['id']:m for m in atlas['mapas']}
rows=collections.defaultdict(list)
for name in ['SpotsGeral28/spots.csv','TabIdioma/marcas.csv']:
    with (here.parent/name).open(encoding='utf-8-sig') as f:
        for r in csv.DictReader(f,delimiter=';'):
            i=int(r['Mapa'])
            if (i==6)==name.startswith('Tab'):rows[i].append(tuple(int(r[k]) for k in ['Classe','X','Y']))
assert set(rows)==set(target)|{6}
files={};report=[]
def count(d):return sum(int(g.get('Quantity',1)) for g in d.findall('SPOT/Config')+d.findall('MONSTER/Config'))

cs=set(map(int,re.findall(r'^20\s+0\s+(\d+)\s+19\b',(data/'MapServerInfo.dat').read_text('latin1'),re.M)))&set(rows)
print(cs)
assert cs=={31,34,41,42}
def key(g):
 a,b,c,d=rect(g)
 return int(g.get('Class')),(a+c)//2,(b+d)//2
groups={}
for i,points in sorted(rows.items()):
 p,=[f for f in base.glob(f'{i:03} - *.xml') if f.name!='124 - .xml']
 raw=p.read_bytes();doc=xml(raw)
 spots=doc.findall('SPOT/Config')
 sel=[g for g in spots if i==6 or (key(g) in points and g.get('Range')=='3')]
 assert i==6 or len(sel)==len(points)
 groups[i]=(p,raw,doc,sel)
q=lambda g:int(g.get('Quantity'))
arena=groups[6][-1]
assert sum(map(q,arena))==2029
new={g:max(1,q(g)//3) for g in arena}
while sum(new.values())<676:
 g=max(arena,key=lambda g:q(g)-3*new[g])
 new[g]+=1
gain=collections.Counter()
for i in cs:
 for g in groups[i][-1]:new[g]=12
for _ in range(1353+46):
 i=min((i for i in rows if i not in cs|{6} and any(new.get(g,q(g))<14 for g in groups[i][-1])),key=lambda i:(gain[i],i))
 g=min(groups[i][-1],key=lambda g:new.get(g,q(g)))
 new[g]=new.get(g,q(g))+1
 gain[i]+=1
for i,(p,raw,doc,sel) in groups.items():
 changes={tuple(g.attrib.items()):new[g] for g in sel if g in new and new[g]!=q(g)}
 assert changes
 n=len(changes)
 for g in sel:
  if g not in new:continue
  for spot in maps[i]['spots']:
   if (spot['id'],spot['x'],spot['y'],spot['quantidade'])==(*key(g),q(g)):
    spot['quantidade']=new[g];break
 def mod(m):
  node=ET.fromstring(m[0]);v=changes.pop(tuple(node.attrib.items()),None)
  return re.sub(rb'Quantity="\d+"',b'Quantity="%d"'%v,m[0]) if v else m[0]
 a,b=raw.split(b'<SPOT>');b,c=b.split(b'</SPOT>')
 files[p]=a+b'<SPOT>'+re.sub(rb'<Config\s[^>]*?/>',mod,b)+b'</SPOT>'+c
 after=xml(files[p])
 assert not changes and [q(g) for g in after.findall('SPOT/Config')]==[new.get(g,q(g)) for g in doc.findall('SPOT/Config')]
 report.append((i,maps[i]['nome'],n,count(doc),count(after),count(after)-count(doc)))
assert all(r[-1]>0 if r[0]!=6 else r[4]==676 for r in report)
print(sum(r[-1] for r in report if r[0] not in cs),sum(r[-1] for r in report if r[0] in cs))
atlas['atualizado']=dt.datetime.now(dt.timezone.utc).isoformat()
files[atlasfile]=json.dumps(atlas,separators=(',',':'),ensure_ascii=False).encode()
delta=sum(t[-1] for t in report)
assert delta<=700
with (here/'mapas.csv').open('w',encoding='utf-8-sig',newline='') as f:
    csv.writer(f,delimiter=';').writerows([('Mapa','Nome','Spots','Antes','Depois','Adicionais')]+report)
manifest=[dict(caminho=str(p.relative_to(root)),antes=sha(p.read_bytes()),depois=sha(b)) for p,b in files.items()]
with zipfile.ZipFile(here/'Spots.zip','w',zipfile.ZIP_DEFLATED) as z:
    z.writestr('manifesto.json',json.dumps(manifest))
    for p,b in files.items():z.writestr(p.relative_to(root).as_posix(),b)
ps=(here.parent/'Cidades29/Instalar.ps1').read_text('utf-8-sig').replace('Count -ne 6','Count -ne 63')
(here/'Aplicar.ps1').write_text(ps,encoding='utf-8-sig')
print(len(report),sum(t[2] for t in report),delta)
