from locais import *
import zipfile
mini=data/'MiniMap.txt'
files={}
marks=mini.read_bytes().decode('latin1')
assert not (dest/'Spots.zip').exists()
def mid(g):
    a,b,c,d=rect(g)
    return (a+c)//2,(b+d)//2
def key(g):return (int(g.get('Class')),*mid(g))
csvrows=[]
for i in sorted(starters):
    f=next(base.glob(f'{i:03}*.xml'))
    raw=f.read_bytes()
    d=xml(raw)
    tiles=(data/'Terrain'/terrain[i]).read_bytes()[3:]
    steps=pathgrid(tiles,[g for g in gates if int(g.get('Map'))==i and int(g.get('Index')) in move and g.get('Flag')!='1'])
    def dist(g):
        x,y=mid(g)
        return steps[y*256+x]
    def close(g):return g.get('Range')=='3' and 0<=dist(g)<=60
    def nearby(doc):return sum(int(g.get('Quantity')) for g in doc.findall('SPOT/Config') if close(g))
    spots=d.findall('SPOT/Config')
    old={(s['id'],s['x'],s['y']):s for s in maps[i]['spots']}
    assert len(old)==len(spots) and all(old[key(g)]['quantidade']==int(g.get('Quantity')) for g in spots)
    choices=[p for p in locais(i) if p[-1]<=60]
    chosen=[]
    for _ in range({0:9,2:14,3:12,51:13}[i]):
        def score(p):
            x,y,cl,e,s=p
            return min([40]+[max(abs(x-a),abs(y-b)) for a,b,*_ in chosen])-s*.45-4*sum(c==cl for _,_,c,*_ in chosen)
        p=max(choices,key=score)
        choices.remove(p);chosen.append(p)
    # Preserve nearby groups and a minimum density in every donor spot.
    donors=[g for g in spots if not close(g) and int(g.get('Quantity'))>=8]
    spent=collections.Counter()
    for _ in range(len(chosen)*8):
        g=max(donors,key=lambda g:(int(g.get('Quantity'))/(spent[g]+1),dist(g)))
        spent[g]+=1
        if spent[g]>=int(g.get('Quantity'))//2:donors.remove(g)
    diff={}
    for g,n in spent.items():
        diff[tuple(g.attrib.items())]=n
        old[key(g)]['quantidade']-=n
    def mod(m):
        node=ET.fromstring(m[0]);n=diff.pop(tuple(node.attrib.items()),0)
        if not n:return m[0]
        return re.sub(rb'Quantity="\d+"',b'Quantity="%d"'%(int(node.get('Quantity'))-n),m[0])
    a,b=raw.split(b'<SPOT>');b,c=b.split(b'</SPOT>')
    b=re.sub(rb'<Config\s[^>]*?/>',mod,b)
    assert not diff
    extra=[]
    for x,y,cl,e,s in chosen:
        assert area_ok(tiles,x,y,3) and s<=60
        extra.append(f'\t\t<Config Class="{cl}" Range="3" BeginPosX="{x-2}" BeginPosY="{y-2}" EndPosX="{x+2}" EndPosY="{y+2}" Direction="-1" Quantity="8" Element="{e}" />')
        maps[i]['spots'].append(dict(id=cl,nome=mons[cl]['nome'],x=x,y=y,quantidade=8))
        csvrows.append([i,maps[i]['nome'],x,y,mons[cl]['nome'],s,8])
    nl=b'\r\n' if b'\r\n' in raw else b'\n'
    files[f]=a+b'<SPOT>'+b.rstrip(b'\t ')+nl.join(line.encode() for line in extra)+nl+b'\t</SPOT>'+c
    new=xml(files[f])
    total=lambda doc:sum(int(g.get('Quantity',1)) for g in doc.findall('SPOT/Config')+doc.findall('MONSTER/Config'))
    assert total(new)==total(d) and nearby(new)>nearby(d)*2
    assert sorted((*key(g),int(g.get('Quantity'))) for g in new.findall('SPOT/Config'))==sorted((s['id'],s['x'],s['y'],s['quantidade']) for s in maps[i]['spots'])
    lines=marks.splitlines(keepends=True)
    labels=[j for j,l in enumerate(lines) if l.startswith(str(i)+' ') and '"Spot Nv ' in l]
    def xy(j):return tuple(map(int,lines[j].split()[3:5]))
    distant=[j for j in labels if steps[xy(j)[1]*256+xy(j)[0]]>60]
    keep=[xy(j) for j,l in enumerate(lines) if j not in distant and l.startswith(str(i)+' ') and len(l.split())>5]
    changed=0
    for x,y,cl,e,s in chosen:
        if not distant or changed==4:break
        if any(max(abs(x-u),abs(y-v))<12 for u,v in keep):continue
        j=distant.pop()
        lines[j]=f'{i:<10}0       0      {x:<7}{y:<5}"Spot Nv {mons[cl]["nivel"]}"\r\n'
        keep.append((x,y));changed+=1
    marks=''.join(lines)
    print(i,nearby(d),nearby(new),total(new),changed)
files[mini]=marks.encode('latin1')
atlas['atualizado']=dt.datetime.now(dt.timezone.utc).isoformat()
files[atlasfile]=json.dumps(atlas,separators=(',',':'),ensure_ascii=False).encode()
with (dest/'saidas.csv').open('w',encoding='utf-8-sig',newline='') as fp:
    csv.writer(fp,delimiter=';').writerows([['Mapa','Cidade','X','Y','Monstro','Passos','Mobs']]+csvrows)
with zipfile.ZipFile(dest/'Spots.zip','x',zipfile.ZIP_DEFLATED) as z:
    manifest=[]
    for f,b in files.items():
        rel=f.relative_to(root)
        manifest.append(dict(caminho=str(rel),antes=sha(f.read_bytes()),depois=sha(b)))
        z.writestr(rel.as_posix(),b)
    z.writestr('manifesto.json',json.dumps(manifest))
ps=(dest.parent/'TabIdioma/Aplicar.ps1').read_text('utf-8-sig').replace('Count -ne 64','Count -ne 6')
(dest/'Instalar.ps1').write_text(ps,encoding='utf-8-sig')
