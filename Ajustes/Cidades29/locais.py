import sys
from pathlib import Path
dest=Path(__file__).resolve().parent
sys.path.insert(0,str(dest.parent/'SpotsGeral28'))
from gerar import *
atlas=json.loads(atlasfile.read_bytes())
maps={m['id']:m for m in atlas['mapas']}
mons={m['id']:m for m in atlas['monstros']}
terrain={int(n.get('MapNumber')):n.get('FileName') for n in xml((data/'Move/MapAttribute.xml').read_bytes()).iter('Map')}
gates=list(xml((data/'Move/Gate.xml').read_bytes()).iter('Gate'))
move=set()
for line in (data/'Move/Move.txt').read_text('latin-1').splitlines():
    line=line.partition('//')[0].strip()
    if not line or not line[0].isdigit():continue
    a=line.split('"')[2].split()
    if a[5]=='0':move.add(int(a[6]))
def locais(i):
    d=xml(next(base.glob(f'{i:03}*.xml')).read_bytes())
    tiles=(data/'Terrain'/terrain[i]).read_bytes()[3:]
    gh=[g for g in gates if int(g.get('Map'))==i and int(g.get('Index'))>0]
    steps=pathgrid(tiles,[g for g in gh if int(g.get('Index')) in move and g.get('Flag')!='1'])
    mask=bytearray(65536)
    for g in gh:exclude(mask,rect(g),10)
    for g in d.findall('NPC/Config'):exclude(mask,rect(g),12)
    src=[]
    for g in d.findall('SPOT/Config')+d.findall('MONSTER/Config'):
        r=rect(g)
        cl=int(g.get('Class'))
        if g.get('BeginPosX') and int(g.get('Range'))==3:exclude(mask,r,9)
        if not g.get('BeginPosX'):exclude(mask,r,4)
        if cl in maps[i]['monstros'] and not mons[cl]['elite'] and mons[cl]['respawn']<=30:
            src.append((r,cl,int(g.get('Element'))))
    candidates=[]
    for y in range(5,251):
        for x in range(5,251):
            p=y*256+x
            if mask[p] or not 0<steps[p]<=175 or not area_ok(tiles,x,y,3):continue
            near=[]
            for r,cl,e in src:
                dist=distance(x,y,r)
                if dist>22:continue
                t=steps[min(max(y,r[1]),r[3])*256+min(max(x,r[0]),r[2])]
                if t>=0 and abs(t-steps[p])<=34:near.append((dist,mons[cl]['nivel'],cl,e))
            if near:
                dist,lv,cl,e=min(near)
                candidates.append((steps[p]+dist/3+lv/4,x,y,cl,e,steps[p]))
    used=[]
    while candidates and len(used)<80:
        _,x,y,cl,e,st=min(candidates)
        used.append((x,y,cl,e,st))
        candidates=[a for a in candidates if max(abs(x-a[1]),abs(y-a[2]))>=12]
    return used
if __name__=='__main__':
    for i in sorted(starters):
        a=locais(i)
        print(i,len(a),[sum(p[-1]<=s for p in a) for s in [65,85,120]],a[:3])
