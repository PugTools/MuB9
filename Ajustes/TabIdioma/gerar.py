from pathlib import Path
import sys, csv, re, json, zipfile, os, collections, hashlib, xml.etree.ElementTree as ET
here=Path(__file__).resolve().parent
root=here.parents[1]
src=here.parent/'SpotsGeral28'
sys.path.insert(0,str(src))
from gerar import xml,rect,pathgrid,base,data,sha,target
manifest=json.loads((src/'manifesto.json').read_bytes())
for e in manifest:
    if sha((root/e['caminho']).read_bytes())!=e['depois']: raise ValueError(e['caminho'])
mini=data/'MiniMap.txt'
original=mini.read_bytes()
head,tail=original.decode('latin1').split('\r\nend',1)
head=head.split('// MU B9 TAB')[0].rstrip('\r\n')
seen=collections.defaultdict(list)
for line in head.splitlines():
    a=line.split()
    if len(a)>5 and a[0].isdecimal():seen[int(a[0])].append(tuple(map(int,a[3:5])))
terrain={int(n.get('MapNumber')):n.get('FileName') for n in xml((data/'Move/MapAttribute.xml').read_bytes()).iter('Map')}
gates=list(xml((data/'Move/Gate.xml').read_bytes()).iter('Gate'))
mon={m['id']:m for m in json.loads((root/'Hard/Economia/atlas.json').read_bytes())['monstros']}
with (src/'spots.csv').open(encoding='utf-8-sig') as f:
    for row in csv.DictReader(f,delimiter=';'):
        mon.setdefault(int(row['Classe']),dict(nome=row['Monstro'],nivel=int(row['Nível'])))
marks=[]
for i in sorted(set(target)|{6}):
    file,=[p for p in base.glob(f'{i:03} - *.xml') if p.name!='124 - .xml']
    doc=xml(file.read_bytes())
    tiles=(data/'Terrain'/terrain[i]).read_bytes()[3:]
    assert len(tiles)==65536
    steps=pathgrid(tiles,[g for g in gates if int(g.get('Map'))==i and g.get('Flag')!='1' and int(g.get('Index'))>0])
    rows=[]
    for node in doc.findall('SPOT/Config'):
        a,b,c,d=rect(node)
        cl=int(node.get('Class'))
        if cl not in mon or mon[cl].get('elite') or mon[cl].get('respawn',0)>30 or max(c-a,d-b)>16:continue
        x,y=(a+c)//2,(b+d)//2
        if steps[y*256+x]<0 or tiles[y*256+x]!=0:continue
        rows.append((x,y,cl,int(node.get('Quantity','1'))))
    used=set()
    for j in range(min(12 if i in (0,2,3,6,51) else 7,32-len(seen[i]))):
        def score(row):
            x,y,cl,q=row
            dist=min(((x-u)**2+(y-v)**2 for u,v in seen[i]),default=65536)
            if dist<15**2:return -1
            return (8000 if cl not in used else 0)+min(dist,3600)+min(q,10)*100-min(steps[y*256+x],500)
        if not rows:break
        r=max(rows,key=score)
        if score(r)<0:break
        x,y,cl,q=r
        seen[i].append((x,y))
        used.add(cl)
        label=f"Spot Nv {mon[cl]['nivel']}"
        marks.append([i,x,y,cl,mon[cl]['nome'],label])
counts=collections.Counter(r[0] for r in marks)
print(len(marks),len(counts),{i:counts[i] for i in [0,2,3,6,51]},'sem marca',sorted(set(target)-counts.keys()))
assert all(counts[i] for i in (0,2,3,6,51))
with (here/'marcas.csv').open('w',encoding='utf-8-sig',newline='') as f:
    w=csv.writer(f,delimiter=';')
    w.writerow(['Mapa','X','Y','Classe','Monstro','Texto'])
    w.writerows(marks)
head=re.sub(r'Entrance to ([^"]+)',r'Entrada de \1',head).replace('"Storage"','"Bau"').replace('"Trainer"','"Treinador"').replace('"Dungeon Entrance"','"Entrada da Dungeon"')
out=head+'\r\n// MU B9 TAB\r\n'+''.join(f'{i:<10}0       0      {x:<7}{y:<5}"{label}"\r\n' for i,x,y,cl,name,label in marks)+'end'+tail
def enable(raw,alias=False):
    r,n=re.subn(rb'(<Lang ID="2" FileName="Portuguese.xml"[^>]* Enable=")0"',rb'\g<1>1"',raw)
    if alias:r=r.replace(b'FileName="Portuguese.xml"',b'FileName="English.xml"')
    links={item.get('ID'):item.get('FileName') for item in ET.fromstring(r) if item.get('Enable')=='1'}
    assert links=={'0':'English.xml','2':'English.xml' if alias else 'Portuguese.xml'}
    return r
files={mini:out.encode('latin1'),data/'LangManager.xml':enable((data/'LangManager.xml').read_bytes(),True)}
for p,b in files.items():
    rel=str(p.relative_to(root))
    old=sha(p.read_bytes())
    if old==sha(b):
        old=next(e['antes'] for e in json.loads((here/'manifesto.json').read_bytes()) if e['caminho']==rel)
    manifest.append(dict(caminho=rel,antes=old,depois=sha(b)))
(here/'manifesto.json').write_text(json.dumps(manifest,indent=2),encoding='ascii')
with zipfile.ZipFile(here/'Spots.zip','w',zipfile.ZIP_DEFLATED) as z:
    z.write(here/'manifesto.json','manifesto.json')
    for e in manifest:
        p=root/e['caminho']
        z.writestr(p.relative_to(root).as_posix(),files[p] if p in files else p.read_bytes())
ps=(src/'Aplicar.ps1').read_text('utf-8-sig').replace('-ne 62','-ne 64').replace("if($rel -notmatch",r"if($rel -notin @('Server season 20.2-3\Data\MiniMap.txt','Server season 20.2-3\Data\LangManager.xml') -and $rel -notmatch")
(here/'Aplicar.ps1').write_text(ps,encoding='utf-8-sig')
