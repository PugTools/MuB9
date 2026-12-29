from pathlib import Path
import zipfile, hashlib
r=Path(__file__).resolve().parents[2]
base=next((r/'Ajustes'/'BaseLimpa').iterdir())
client=next((r/'Client S20.2-3').iterdir())
def digest(f):
    return hashlib.file_digest(f,'sha256').digest()
n=0
bad=[]
with zipfile.ZipFile(r/'Distribuicao'/'MU-B9-S20.2-3-PTBR-Brasil.zip') as z:
    names={a.replace('\\','/').lower():a for a in z.namelist()}
    for f in (base/'Data').rglob('*'):
        s=f.relative_to(base).as_posix()
        if not f.is_file() or not (s.lower().startswith(('data/skill/','data/effect/')) or any(k in f.name.lower() for k in ('skill','flame','fire'))):continue
        n+=1
        try:
            with f.open('rb') as a,(client/s).open('rb') as b,z.open(names['mu b9/'+s.lower()]) as c:
                if not digest(a)==digest(b)==digest(c):bad.append(s)
        except (FileNotFoundError,KeyError):bad.append(s)
print(n,'arquivos de efeitos e habilidades;',len(bad),'divergencias',bad[:12])
