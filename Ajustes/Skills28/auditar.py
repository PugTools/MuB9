"""Lê os dados do emulador sem iniciar o jogo ou alterar personagens."""
from pathlib import Path
from collections import Counter
import csv
import xml.etree.ElementTree as ET
out = Path(__file__).resolve().parent
root = out.parents[1] / "Server season 20.2-3" / "Data"
def xml(path):
    return ET.parse(root / path).getroot()
rows = [s.attrib for s in xml("Skill/Skill.xml").iter("Skill")]
skills = {s["Index"]: s for s in rows}
classes = "DW DK FE MG DL SU RF GL RW SL GC KM LM IK AL".split()
fields = "Damage Mana BP Range Radio Delay RequireLevel RequireEnergy RequireLeadership RequireKillCount RequireGuildStatus".split()
issues = []
def check(kind, ref, note):
    issues.append([kind,ref,note])
for i,n in Counter(s["Index"] for s in rows).items():
    if n>1: check("ID repetido",i,n)
for s in rows:
    for k in fields+classes:
        if not s.get(k,"").isdigit(): check("Valor ausente ou fora da faixa",s["Index"],k+"="+str(s.get(k)))
def write(name,header,records):
    with (out/name).open("w",encoding="utf-8-sig",newline="") as f:
        w=csv.writer(f,delimiter=";")
        w.writerow(header)
        w.writerows(records)
keys=["Index","Name","Type","SkillUseType"]+fields+classes
write("habilidades.csv",keys,([s.get(k) for k in keys] for s in rows))
items={(sec.get("Index"),item.get("Index")):item for sec in xml("Item/Item.xml").iter("Section") for item in sec.findall("Item")}
for i in range(16):
    a=items["15",str(i)]
    b=skills[str(i+1)]
    for k in ["Level","RequireEnergy"]+classes:
        if a.get(k)!=b.get("RequireLevel" if k=="Level" else k):check("Pergaminho",i+1,k+" "+str(a.get(k))+" / "+str(b.get("RequireLevel" if k=="Level" else k)))
for s in xml("Character/CharacterSkillInit.xml").iter("Skill"):
    if s.get("Index") not in skills:check("Inicial",s.get("Index"),s.get("Name"))
master=list(xml("Skill/MasterSkillTree.xml").iter("Skill"))
for s in master:
    for k in ["Skill","RelatedSkill","ReplaceSkill"]:
        if s.get(k) not in (None,"0","-1") and s.get(k) not in skills: check("Master",s.get("Skill"),k+"="+s.get(k))
for tree in ("EnhanceSkillTree","EnhanceSkillTreePassive"):
    nodes=list(xml(f"Skill/EnhanceSkillTree/{tree}.xml").iter("Skill"))
    print(tree,len(nodes))
    for s in nodes:
        for k in ["Skill","RelatedSkill","RequireSkill1","RequireSkill2","RequireSkill3"]:
            if s.get(k) not in (None,"0","-1") and s.get(k) not in skills: check(tree,s.get("Skill"),k+"="+s.get(k))
req=0
for l in (root/"Skill/SkillRequire.txt").read_text(encoding="latin1").splitlines():
    a=l.split("//")[0].split()
    if len(a)!=6:continue
    req+=1
    i,section,item,base,m,points=a
    if (section,item) not in items: check("Livro ausente",i,item)
    for v in (i,base,m):
        if v not in skills:check("Requisito",i,v)
write("revisao.csv",["Regra","ID","Detalhe"],issues)
print(len(rows),"registros,",len(skills),"IDs,",len(master),"entradas Master,",req,"regras")
print(Counter(i[0] for i in issues),issues[:8])
for i in ["5","378","483"]:
    print(i,skills[i]["Name"],{k:skills[i][k] for k in ["MG","RequireLevel","RequireEnergy","Mana","Range","Delay"]})

