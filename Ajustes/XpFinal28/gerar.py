from pathlib import Path
import json,re,hashlib,zipfile,datetime
out=Path(__file__).resolve().parent
root=out.parents[1]
cfg=root/'Server season 20.2-3/Data/MapManager.txt'
atlas=root/'Hard/Economia/atlas.json'
a=json.loads(atlas.read_bytes())
rates={}
for m in a['mapas']:
    i=m['id']
    if i not in [128,129,130,131,132,133,134,136,137,138,140,141,142,143,144]:continue
    lv=m['nivel']
    assert lv>=900 and m['xpMapa']==100 and m['helper']
    rates[i]=m['xpMapa']=max(rate for start,rate in [(900,105),(1000,110),(1150,115),(1300,120),(1400,125),(1500,130),(1550,135)] if lv>=start)
    print(i,m['nome'],lv,rates[i])
assert len(rates)==15
a['atualizado']=datetime.datetime.now(datetime.timezone.utc).isoformat()
b=cfg.read_bytes()
for i,r in rates.items():
    b,n=re.subn(rb'(?m)^('+str(i).encode()+rb'[ \t]+\S+[ \t]+\d+[ \t]+)100(?=[ \t])',lambda m:m[1]+str(r).encode(),b)
    assert n==1
assert len(b)==len(cfg.read_bytes())
digest=lambda x:hashlib.sha256(x).hexdigest().upper()
manifest=[]
with zipfile.ZipFile(out/'Spots.zip','x',zipfile.ZIP_DEFLATED) as z:
    for p,new in [(cfg,b),(atlas,json.dumps(a,separators=(',',':'),ensure_ascii=False).encode())]:
        rel=p.relative_to(root)
        manifest.append(dict(caminho=str(rel),antes=digest(p.read_bytes()),depois=digest(new)))
        z.writestr(rel.as_posix(),new)
    z.writestr('manifesto.json',json.dumps(manifest))
ps=(out.parent/'Densidade28/Aplicar.ps1').read_text('utf-8-sig').replace('Count -ne 63','Count -ne 2')
old=next(l for l in ps.splitlines() if '$rel -notmatch' in l)
ps=ps.replace(old,r"""  if($rel -notin @('Server season 20.2-3\Data\MapManager.txt','Hard\Economia\atlas.json')){throw "Caminho $rel"}""")
(out/'Aplicar.ps1').write_text(ps,encoding='utf-8-sig')
