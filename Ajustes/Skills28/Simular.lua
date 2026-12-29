local t=4294967000
local p={Live=1,Map=2,Mana=500,MagicSpeed=23,AttackCustomOffline=0,PShopCustomOffline=0}
function GetTickCount() return t%4294967296 end
function gObjIsConnectedGP(i) return i==42 end
function GetUser(i) assert(i==42) return p end
function OBJECT_MONSTER_RANGE(i) return i==8 end
local logs={}
function LogAdd(_,msg) logs[#logs+1]=msg end
-- TESTE
local function avancar(ms)
    t=t+ms
    BridgeFunction_OnTimerThread()
end
BridgeFunction_OnCharacterEntry(42)
assert(BridgeFunction_OnValidateSkillUse(42,5,8))
avancar(1000)
for n=1,8 do
    assert(BridgeFunction_OnValidateSkillUse(42,5,8))
    p.Mana=p.Mana-50
    avancar(500)
end
assert(logs[2]:find("skill=5 n=9 gap=1000 idle=500 mp=100 delta=-400",1,true),logs[2])
BridgeFunction_OnMonsterDie(8,42)
p.Mana=50
avancar(5000)
assert(logs[3]:find("n=0 gap=0 idle=5500 mp=50 delta=-50 kills=1",1,true))
BridgeFunction_OnCharacterClose(42)
avancar(6000)
assert(#logs==3)
assert(BridgeFunction_OnCommandManager(42,91," iniciar ")==0)
assert(BridgeFunction_OnValidateSkillUse(42,9,8))
avancar(5000)
assert(logs[4]:find("skill=9 n=1"))
assert(BridgeFunction_OnCommandManager(42,91,"cancelar")==0)
avancar(5000)
assert(#logs==4)
BridgeFunction_OnCharacterEntry(42)
for n=1,70 do
    for k=1,50 do
        assert(BridgeFunction_OnValidateSkillUse(42,9,8))
        t=t+100
    end
    avancar(0)
end
assert(#logs==64,#logs)
BridgeFunctionAttach("OnValidateSkillUse",function() return false end)
assert(not BridgeFunction_OnValidateSkillUse(42,9,8))
return "OK 5 min, 3500 eventos, pausa, mana, abates, comando, saida e veto nativo"
