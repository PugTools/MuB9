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
for i,points in sorted(rows.items()):
    p,=[f for f in base.glob(f'{i:03} - *.xml') if f.name!='124 - .xml']
    raw=p.read_bytes();doc=xml(raw);new=raw
    add=1 if i in starters or i==6 else 2
    changed=0
    for cl,x,y in points:
        def same(g):
            a,b,c,d=rect(g)
            return int(g.get('Class'))==cl and (a+c)//2==x and (b+d)//2==y
        g=next(g for g in doc.findall('SPOT/Config') if same(g) and (i==6 or int(g.get('Range'))==3))
        q=int(g.get('Quantity'))
        if q>=12:continue
        assert q+add<=12,(i,x,y,q)
        key=b'Quantity="%d"'%q
        def match(m):
            node=ET.fromstring(m[0])
            return m[0].replace(key,b'Quantity="%d"'%(q+add)) if node.attrib==g.attrib else m[0]
        section=new.split(b'<SPOT>')[1].split(b'</SPOT>')[0]
        updated=re.sub(rb'<Config\s[^>]*?/>',match,section)
        assert updated!=section
        new=new.replace(section,updated,1)
        s=next((s for s in maps[i]['spots'] if (s['id'],s['x'],s['y'],s['quantidade'])==(cl,x,y,q)),None)
        assert s or not maps[i]['spots'],(i,x,y)
        if s:s['quantidade']+=add
        changed+=1
    n=count(xml(new));assert n-count(doc)==add*changed
    assert changed>0,i
    report.append((i,maps[i]['nome'],changed,count(doc),n,n-count(doc)))
    files[p]=new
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
