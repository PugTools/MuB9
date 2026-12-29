from pathlib import Path
import zipfile,hashlib,json,re
here=Path(__file__).resolve().parent
root=here.parents[1]
game=root/'Server season 20.2-3/Data/Scripts/LuaScript/B9Consultas.lua'
def update(text):
    if 'B9CMD' in text:return text
    def change(a,b):
        nonlocal text
        assert text.count(a)==1,a
        text=text.replace(a,b)
    change('    GCNoticeSend(index, 1, texto)', '''    -- B9CMD: mensagem individual. Nunca transmitir saldo ou ficha ao mapa.
    local ok=false
    if type(GCChatTargetSend)=="function" then
        ok=pcall(function()
            local user=GetUser(index)
            if not user or user.Index~=index then error("destino") end
            local msg=tostring(texto)
            repeat
                local part=msg:sub(1,70)
                if GCChatTargetSend(user,index,"B9 | "..part)==false then error("chat") end
                msg=msg:sub(71)
            until #msg==0
        end)
    end
    GCNoticeSend(index,ok and 1 or 0,texto)''')
    change('local function distribuir(index, pos, arg)','''local function registrarResultado(pos, motivo)
    local key="B9CMD "..anteriores[pos].." "..motivo
    if not registrados[key] then
        registrados[key]=true
        pcall(LogAdd,3,key)
    end
end
local function distribuir(index, pos, arg)
    local function informar(motivo,txt)
        registrarResultado(pos,motivo)
        return enviar(index,txt)
    end''')
    change('if ultimaAcao[index] and (agora-ultimaAcao[index]) % 4294967296 < 1000 then return end','if ultimaAcao[index] and (agora-ultimaAcao[index]) % 4294967296 < 1000 then return informar("intervalo","Aguarde 1 segundo para distribuir novamente.") end')
    change('local raw = type(arg)=="string" and #arg<=16 and arg:match("^ *(%d+) *$")','''local raw = type(arg)=="string" and #arg<=32 and arg:match("^%s*(%d+)%s*$")
    if not raw and type(arg)=="string" and #arg<=32 then
        local cmd,value=arg:match("^%s*(/%a+)%s+(%d+)%s*$")
        if cmd and (cmd:lower()==anteriores[pos] or cmd:lower()==curtos[pos]) then raw=value end
    end''')
    change('return enviar(index,"Use "..curtos[pos]', 'return informar("formato","Use "..curtos[pos]')
    change('if not gObjIsConnectedGP(index) then return end\n    local p = GetUser(index)','if not gObjIsConnectedGP(index) then return informar("conexao","Aguarde a conexao do personagem.") end\n    local p = GetUser(index)')
    change('return enviar(index,"Aguarde o personagem ficar ativo e terminar a troca de mapa.")','return informar("movimento","Aguarde o personagem ficar ativo e terminar a troca de mapa.")')
    change('if n>livres then return enviar(index,"Pontos livres insuficientes.") end','if n>livres then return informar("pontos",string.format("Pontos livres insuficientes. Voce tem %d e pediu %d.",livres,n)) end')
    change('if n>65000-antes then return enviar(index,"O limite por atributo e 65000.") end','if n>65000-antes then return informar("limite","O limite por atributo e 65000.") end')
    change('if taxa>zen then return enviar(index,string.format("Zen insuficiente. Custo: %d Zen.",taxa)) end','if taxa>zen then return informar("zen",string.format("Zen insuficiente. Custo: %d Zen. Saldo: %d.",taxa,zen)) end')
    change('return enviar(index,"Operacao cancelada. Seus pontos e Zen foram preservados.")','return informar("revertido","Operacao cancelada. Seus pontos e Zen foram preservados.")')
    change('pcall(enviar,index,string.format("%s +%d | %d Zen | %d pontos livres",curtos[pos],n,taxa,livres-n))','''registrarResultado(pos,"aplicado")
    local labels={"Forca","Agilidade","Vitalidade","Energia","Comando"}
    pcall(enviar,index,string.format("%s +%d = %d | %d Zen | %d pontos livres",labels[pos],n,antes+n,taxa,livres-n))''')
    change('if distribuindo[index] then return 1 end','if distribuindo[index] then return 1 end\n        registrarResultado(pos,"recebido")')
    change('        pcall(servico,index,code,arg)','        if not pcall(servico,index,code,arg) then pcall(enviar,index,"Servico indisponivel no momento.") end')
    text=text.replace('if ultimaAcao[index] and (agora-ultimaAcao[index])%4294967296<1000 then return end','if ultimaAcao[index] and (agora-ultimaAcao[index])%4294967296<1000 then return enviar(index,"Aguarde 1 segundo e tente novamente.") end')
    return text
def digest(b):return hashlib.sha256(b).hexdigest().upper()
orig=game.read_bytes()
assert digest(orig)=='A80389B2ADFA656F8A7317D24F8B61EC0F166511C2F1525EA5CEDF765721569F'
for f in [game,root/'Hard/Vip/Consultas.base.lua',root/'Hard/Nucleo/Consultas/B9Consultas.lua']:
    old=f.read_bytes()
    out=update(old.decode('utf8').replace('\r\n','\n')).encode()
    if b'\r\n' in old:out=out.replace(b'\n',b'\r\n')
    if f==game:new=out
    (here/f.relative_to(root)).parent.mkdir(exist_ok=True,parents=True)
    (here/f.relative_to(root)).write_bytes(out)
rel=game.relative_to(root)
with zipfile.ZipFile(here/'Spots.zip','w',zipfile.ZIP_DEFLATED) as z:
    z.writestr('manifesto.json',json.dumps([dict(caminho=str(rel),antes=digest(orig),depois=digest(new))]))
    z.writestr(rel.as_posix(),new)
ps=(here.parent/'XpFinal28/Aplicar.ps1').read_text('utf-8-sig').replace('$list.Count -ne 2','@($list).Count -ne 1')
old=next(l for l in ps.splitlines() if '$rel -notin' in l)
ps=ps.replace(old,"  if($rel -ne '"+str(rel)+"'){throw 'Caminho'}")
(here/'Aplicar.ps1').write_text(ps,encoding='utf-8-sig')
