"""Planeja spots para o pacote MU B9. Lê o projeto, grava só na pasta deste programa."""
import csv, hashlib, json, re, collections, datetime as dt, xml.etree.ElementTree as ET
from pathlib import Path

here = Path(__file__).resolve().parent
root = here.parent.parent
data = root/'Server season 20.2-3/Data'
base = data/'Monster/MonsterSetBase'
atlasfile = root/'Hard/Economia/atlas.json'
starters={0,2,3,51}
target={i:3 for i in [6,24,25,26,27,28,29,31,34,36,41,42,57,63,95,100,110,112,113,116,117,118,119,120,122,124,125,126,127,133,137,141,142,143]}
target.update({i:7 for i in (1,4,7,8,10,33,37,38,56,80,81,91,123,128,129,130,131,132,134,135,136,138,140,144)})
target.update({i:32 for i in starters})
sha = lambda raw: hashlib.sha256(raw).hexdigest().upper()

def xml(raw, monster=False):
    # Comentários aninhados e atributos repetidos na base. Tratamento só para ler,
    # equivalente ao de Hard/Economia/Catalogo.cs.
    parts, depth, last = [], 0, 0
    for match in re.finditer(rb'<!--|-->', raw):
        if not depth and match[0] == b'-->':
            continue
        if not depth:
            parts.append(raw[last:match.start()])
        depth += 1 if match[0]==b'<!--' else -1
        last=match.end()
    if depth:
        raise ValueError('Comentário não terminado')
    parts.append(raw[last:])
    body = b''.join(parts)
    if monster:
        body = re.sub(rb'( ExtraDefense="\d+")([^<>\r\n]*?)\1',rb'\1\2',body)
    try:
        text=body.decode('utf-8-sig')
    except UnicodeDecodeError:
        text=body.decode('cp1252')
    text=re.sub(r'&(?!amp;|quot;|lt;|gt;|apos;|#\d+;|#x[A-Fa-f0-9]+;)', '&amp;',text)
    return ET.fromstring(text)

def rect(n):
    if n.get('BeginPosX') is not None:
        names = ('BeginPosX','BeginPosY','EndPosX','EndPosY')
    elif n.get('PositionX') is not None:
        names = ('PositionX','PositionY')*2
    else:
        names = ('X','Y','TX','TY')
    x,y,a,b=(int(n.get(k)) for k in names)
    return min(x,a),min(y,b),max(x,a),max(y,b)

def distance(x,y,r):
    a,b,c,d=r
    return max(a-x,b-y,x-c,y-d,0)

def pathgrid(tiles, entrances):
    # Busca a pé com quatro vizinhos. Sem saltos entre linhas.
    steps=[-1]*65536
    queue=collections.deque()
    for g in entrances:
        x,y,a,b=rect(g)
        for j in range(y,b+1):
            for i in range(x,a+1):
                p=j*256+i
                if 0<=i<256 and 0<=j<256 and tiles[p] in (0,1) and steps[p]<0:
                    steps[p]=0
                    queue.append(p)
    while queue:
        n=queue.popleft()
        for v in (n-1,n+1,n-256,n+256):
            if (0<=v<65536 and abs(n%256-v%256)<=1 and steps[v]<0 and tiles[v] in (0,1)):
                steps[v]=steps[n]+1
                queue.append(v)
    return steps

def exclude(mask, r, distance_min):
    x,y,a,b=r
    margin=distance_min-1
    i=max(0,x-margin)
    j=min(256,a+margin+1)
    if j<=i: return
    for l in range(max(0,y-margin),min(256,b+margin+1)):
        mask[l*256+i:l*256+j]=b'\1'*(j-i)

def coords(x,y,r):
    return (y-r)*256+x-r,(y+r)*256+x+r+1

def area_ok(tiles,x,y,r):
    first,last=coords(x,y,r)
    return all(tiles[p:p+2*r+1]==bytes(2*r+1) for p in range(first,last,256))

def make_map(i):
    f,doc=files[i]
    old=f.read_bytes()
    m=maps[i]
    public=bool(m['monstros'])
    qty=7 if i in starters else (5 if target[i]==7 else 4)
    separation=19 if i in starters else 22
    assert m['helper']
    tilefile=data/'Terrain'/terrain[i]
    raw=tilefile.read_bytes()
    assert len(raw)==65539 and raw[:3]==b'\0\xff\xff'
    tiles=raw[3:]
    gh=[g for g in gates.values() if int(g.get('Map'))==i and int(g.get('Index'))>0]
    # Somente chegada por /move público da distribuição na origem do caminho.
    ent=[g for g in gh if int(g.get('Index')) in move and g.get('Flag')!='1']
    if i not in starters:
        ent=[g for g in gh if g.get('Flag')!='1' and g.get('Index')!='590']
    if not ent: print('sem entradas',i);return
    steps=pathgrid(tiles,ent)
    mask=bytearray(65536)
    for g in gh: exclude(mask,rect(g),14)
    for g in doc.findall('NPC/Config'): exclude(mask,rect(g),15)
    groups=doc.findall('SPOT/Config')+doc.findall('MONSTER/Config')
    src=[]
    blocked=[]
    for g in groups:
        r=rect(g)
        a,b,c,d=r
        if min(r)<0: continue
        cl=int(g.get('Class'))
        q=int(g.get('Quantity',1))
        if max(c-a,d-b)<=20:
            spacing=4 if q==1 else 10
            exclude(mask,r,spacing)
            blocked.append((r,spacing))
        item=monsters.get(cl)
        if not public and cl in native:
            row=native[cl]
            item=dict(nome=row['Name'].strip(),elite=row.get('EliteMonster')=='1',respawn=int(row['RegenTime']),nivel=int(row['Level']))
            monsters.setdefault(cl,item)
        if ((public and cl not in m['monstros']) or not item or item['elite'] or item['respawn']>30 or
            re.search(r'\b(Trap|Boss|Event|Elite|Golden|Queen of Darkness|GM|NPC)\b',item['nome'],re.I)):
            continue
        if cl not in native or native[cl]['Name'].strip()!=item['nome'] or int(native[cl]['Type'])!=0:
            continue
        src.append((r,cl,int(g.get('Element'))))
    # Seleção de espaços pouco ocupados, dentro da distribuição natural da classe.
    candidates=[]
    for y in range(7,249,2):
        for x in range(7,249,2):
            at=y*256+x
            if mask[at] or steps[at]<0 or not area_ok(tiles,x,y,3): continue
            density=sum(1 for r,_ in blocked if distance(x,y,r)<=12)
            if density>10: continue
            choices=[]
            for rect0,cl,elem in src:
                dst=distance(x,y,rect0)
                if dst>23: continue
                px,py=min(max(x,rect0[0]),rect0[2]),min(max(y,rect0[1]),rect0[3])
                if steps[py*256+px]<0: continue
                if abs(steps[py*256+px]-steps[at])>36: continue
                choices.append((dst,cl,elem))
            if not choices: continue
            nearest=min(c[0] for c in choices)
            if nearest>19: continue
            for dist,cl,elem in sorted(choices):
                if dist>nearest+2: break
                clear=sum(area_ok(tiles,x,y,r) for r in [4,5,6])
                candidates.append((x,y,cl,elem,density,dist,steps[at],clear))
    chosen=[]
    counts=collections.Counter()
    while len(chosen)<target[i] and candidates:
        def score(point):
            x,y,cl,elem,density,dist,steps,total=point
            spacing=min([58]+[max(abs(x-a),abs(y-b)) for a,b,*_ in chosen])
            return (spacing-9*density-(max(0,steps-28)*0.75 if i in starters and len(chosen)<9 else 0)-29*counts[cl]-abs(steps-65)*0.09-abs(dist-10)*0.6+total*8,-steps,-x,-y)
        pick=max(candidates,key=score)
        chosen.append(pick)
        counts[pick[2]]+=1
        candidates=[c for c in candidates if max(abs(pick[0]-c[0]),abs(pick[1]-c[1]))>=separation]
    if not chosen:
        print('Sem candidato livre',i);return
    lines=[]
    entry_count=lambda x:sum(int(e.get('Quantity','1')) for e in x.findall('SPOT/Config')+x.findall('MONSTER/Config'))
    for idx,(x,y,cl,elem,density,dist,steps0,total) in enumerate(chosen):
        assert steps0>=0 and area_ok(tiles,x,y,3)
        assert all(distance(x,y,rect(g))>=14 for g in gh)
        assert all(distance(x,y,rect(n))>=15 for n in doc.findall('NPC/Config'))
        assert all(distance(x,y,r)>=spacing for r,spacing in blocked)
        assert all(max(abs(x-a),abs(y-b))>=separation for a,b,*_ in chosen[:idx])
        assert any(c==cl and el==elem and distance(x,y,rec)==dist for rec,c,el in src)
        mon=monsters[cl]
        lines.append(f'\t\t<Config Class="{cl}" Range="3" BeginPosX="{x-2}" BeginPosY="{y-2}" EndPosX="{x+2}" EndPosY="{y+2}" Direction="-1" Quantity="{qty}" Element="{elem}" />')
        if public: m['spots'].append(dict(id=cl,nome=mon['nome'],x=x,y=y,quantidade=qty))
        plan.append([i,m['nome'],x,y,cl,mon['nome'],mon['nivel'],elem,qty,steps0,density])
    eol=b'\r\n' if b'\r\n' in old else b'\n'
    key=b'\t</SPOT>'
    if old.count(key)!=1: key=b'</SPOT>'
    if old.count(key)!=1: raise ValueError((i,'seção SPOT não encontrada'))
    add=eol.join(line.encode('ascii') for line in lines)+eol
    new=old.replace(key,add+key)
    assert new.replace(add+key,key)==old
    result=xml(new)
    assert len(result.findall('SPOT/Config'))-len(doc.findall('SPOT/Config'))==len(chosen)
    assert entry_count(result)==entry_count(doc)+len(chosen)*qty
    delta(f,old,new)
    totals.append([i,m['nome'],len(doc.findall('SPOT/Config')),len(result.findall('SPOT/Config')),entry_count(doc),entry_count(result),len(chosen)*qty])
    print(i,m['nome'],len(chosen),len(counts))

def delta(file,old,new):
    rel=file.relative_to(root)
    out=here/'Pronto'/rel
    out.parent.mkdir(parents=True,exist_ok=True)
    out.write_bytes(new)
    manifest.append(dict(caminho=str(rel),antes=sha(old),depois=sha(new)))

def write_csv(file,rows):
    with (here/file).open('w',encoding='utf-8-sig',newline='') as out:
        csv.writer(out,delimiter=';').writerows(rows)

if __name__=='__main__':
    if not __debug__: raise RuntimeError('Execute sem -O')
    # Uma aplicação concluída, parcial ou uma entrega diferente jamais deve
    # servir de base para acrescentar uma segunda leva de grupos.
    existing=here/'manifesto.json'
    if existing.exists():
        previous=json.loads(existing.read_text('ascii'))
        for entry in previous:
            relative=Path(entry['caminho'])
            if relative.is_absolute() or '..' in relative.parts: raise RuntimeError('Caminho inválido')
            if sha((here/'Pronto'/relative).read_bytes())!=entry['depois']:
                raise RuntimeError('A entrega existente diverge do manifesto. Verifique os arquivos.')
        hashes=[sha((root/v['caminho']).read_bytes()) for v in previous]
        if hashes==[v['depois'] for v in previous]:
            print('Este lote já foi aplicado localmente.')
        elif hashes==[v['antes'] for v in previous]:
            print('Entrega já gerada e íntegra. Nenhum arquivo ativo alterado.')
        else:
            raise RuntimeError('Estado parcial ou fonte atualizada. Não repetir a aplicação.')
        raise SystemExit(0)
    if (here/'Pronto').exists(): raise RuntimeError('Pasta de saída existente sem manifesto.')
    plan,totals,manifest=[],[],[]
    oldatlas=atlasfile.read_bytes()
    atlas=json.loads(oldatlas)
    maps={m['id']:m for m in atlas['mapas']}
    monsters={m['id']:m for m in atlas['monstros']}
    native={}
    for m in xml((data/'Monster/Monster.xml').read_bytes(),True).iter('Monster'):
        native.setdefault(int(m.get('Index')),m.attrib)
    terrain={int(n.get('MapNumber')):n.get('FileName') for n in xml((data/'Move/MapAttribute.xml').read_bytes()).iter('Map')}
    gates={}
    for g in xml((data/'Move/Gate.xml').read_bytes()).iter('Gate'):
        gates.setdefault(int(g.get('Index')),g)
    move=set()
    for line in (data/'Move/Move.txt').read_text('latin-1').splitlines():
        line=line.partition('//')[0].strip()
        if not line or not line[0].isdigit(): continue
        a=line.split('"')[2].split()
        if a[5]=='0': move.add(int(a[6]))
    files={}
    qty=0
    for f in sorted(base.glob('*.xml')):
        i=int(f.name[:3])
        doc=xml(f.read_bytes())
        qty+=sum(int(n.get('Quantity','1')) for n in doc.findall('SPOT/Config')+doc.findall('MONSTER/Config')+doc.findall('NPC/Config'))
        if i in target and f.name!='124 - .xml':
            assert i not in files
            files[i]=f,doc
    assert files.keys()==target.keys()
    for i in sorted(target): make_map(i)
    assert sum(t[-1] for t in totals)+qty <= 19300
    atlas['atualizado']=dt.datetime.now(dt.timezone.utc).isoformat()
    delta(atlasfile,oldatlas,json.dumps(atlas,separators=(',',':'),ensure_ascii=False).encode('utf8'))
    write_csv('spots.csv',[['Mapa','Nome','X','Y','Classe','Monstro','Nível','Elemento','Quantidade','Passos','Posições próximas']]+plan)
    write_csv('mapas.csv',[['Mapa','Nome','Grupos antes','Grupos depois','Monstros antes','Monstros depois','Adicionais']]+totals)
    (here/'manifesto.json').write_text(json.dumps(manifest,indent=2),encoding='ascii')
    print(f'{len(totals)} mapas, {len(plan)} spots, +{sum(t[-1] for t in totals)} monstros. Soma conservadora de todas as listas {qty} -> {qty+sum(t[-1] for t in totals)}')

