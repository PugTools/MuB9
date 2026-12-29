"""Aplica o perfil 2 aos clientes B9 conhecidos e gera um ZIP só com os recursos de idioma."""
from pathlib import Path
from hashlib import sha256
import os,re,zipfile,xml.etree.ElementTree as ET
root=Path(__file__).resolve().parents[2]
aws=Path(os.environ['LOCALAPPDATA'])/'MuB9/AWS/Cliente-3.136.153.127/MU B9'
targets=[aws,next((root/'Client S20.2-3').glob('*/Data')).parent,Path.home()/'Downloads/MU-B9-S20.2-3-PTBR-Brasil/MU B9']
def get(f):return (aws/f).read_bytes()
manager='Data/Custom/LangManager.xml'
eng='Data/Custom/Lang/English.xml'
por='Data/Custom/Lang/Portuguese.xml'
de=ET.fromstring(get(eng))
assert de.find('Lang').get('Split')=='Eng' and 'Reconectando...' in get(eng).decode('utf8')
cfg=re.sub(rb'(<Lang ID="2" FileName="Portuguese.xml"[^>]* Enable=")0"',rb'\g<1>1"',get(manager))
assert ET.fromstring(cfg).find("Lang[@ID='2']").get('Enable')=='1'
# Só há a seção de textos Eng validada no Lang.mpr desta distribuição.
patch={por:get(eng).replace(b'Local\\Eng\\',b'Local\\Por\\')}
for f in (aws/'Data/Local/Eng').iterdir():
    if f.suffix.lower()=='.bmd':
        patch['Data/Local/Por/'+f.name]=f.read_bytes()
for ref in de.findall('Local/File'):
    assert 'data/local/por/'+ref.get('Text').lower() in {k.lower() for k in patch}
patch[manager]=cfg
plans=[]
for dest in targets:
    if not dest.is_dir():continue
    for f in [eng,'Data/Lang.mpr','Data/Local/Eng/Item.bmd']:
        if (dest/f).read_bytes()!=get(f):raise RuntimeError(dest/f)
    opts=dest/'LauncherOption.if'
    lang,n=re.subn(rb'(?m)^Language:[02](?=\r?$)',b'Language:2',opts.read_bytes())
    assert n==1
    for f,b in {**patch,opts.name:lang}.items():
        p=dest/f
        if p.exists():
            old=p.read_bytes()
            if old==b:continue
            if f!=opts.name and not (f==manager and re.sub(rb'(<Lang ID="2" FileName="Portuguese.xml"[^>]* Enable=")0"',rb'\g<1>1"',old)==cfg):raise RuntimeError(p)
        plans.append((p,b))
for p,b in plans:
    p.parent.mkdir(exist_ok=True,parents=True)
    t=p.with_name(p.name+'.b9tmp')
    with t.open('xb') as f:f.write(b)
    t.replace(p)
    assert p.read_bytes()==b
out=root/'Distribuicao/Patch-Idioma-B9-S20.2-3.zip'
with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED) as z:
    for f,b in patch.items():z.writestr('MU B9/'+f,b)
    z.writestr('LEIA-ME.txt',('Feche o jogo. Copie a pasta Data de MU B9 para a pasta que contém main.exe e confirme a mesclagem e substituição dos arquivos do patch.\r\nAbra 2 - Resolution Changer.exe, escolha Portuguese, clique em Change e abra 1 - StartGame.exe.\r\nTradução parcial. Textos nativos sem tradução permanecem em inglês.\r\n').encode('utf-8-sig'))
with zipfile.ZipFile(out) as z:
    assert z.testzip() is None and all(z.read('MU B9/'+f)==b for f,b in patch.items())
out.with_suffix('.zip.sha256').write_text(sha256(out.read_bytes()).hexdigest()+'  '+out.name+'\n',encoding='ascii')
print('Arquivos gravados:',len(plans),'Recursos no patch:',len(patch),'Bytes:',out.stat().st_size)
