-- B9: amostras de combate, sem escrever em objetos ou pacotes.
-- No maximo 60 intervalos por sessao de teste. Mana e saldo liquido.
do
    local ativo, pronto, seq, limite = {}, {}, 0, 180
    local function iniciar(i)
        local t=GetTickCount()
        seq=seq+1
        ativo[i]={id=seq, inicio=t, janela=t, n=0, abates=0, maior=0}
        pronto[i]=nil
    end
    local function limpar(i)
        ativo[i]=nil
        pronto[i]=nil
    end
    BridgeFunctionAttach("OnCharacterClose",limpar)
    BridgeFunctionAttach("OnCharacterEntry",function(i)
        limpar(i)
        if limite>0 then pronto[i]=true end
    end)
    BridgeFunctionAttach("OnCommandManager",function(i,code,arg)
        if code==91 and type(arg)=="string" then
            local s=arg:lower():match("^%s*(.-)%s*$")
            if s=="cancelar" then limpar(i)
            elseif s=="iniciar" and limite>0 then pcall(iniciar,i) end
        end
        return 0
    end)
    local function observar(i,skill)
        if pronto[i] and limite>0 then iniciar(i) end
        local a=ativo[i]
        if not a or type(skill)~="number" then return end
        local t=GetTickCount()
        if a.ultimo then a.maior=math.max(a.maior,(t-a.ultimo)%4294967296) end
        a.ultimo=t
        a.n=a.n+1
        a.skill=skill
    end
    BridgeFunctionAttach("OnValidateSkillUse",function(i,skill)
        if ativo[i] or pronto[i] then pcall(observar,i,skill) end
        return true
    end)
    local function morte(i,b)
        if ativo[b] then i,b=b,i end
        if ativo[i] and OBJECT_MONSTER_RANGE(b) then
            ativo[i].abates=ativo[i].abates+1
        end
    end
    BridgeFunctionAttach("OnMonsterDie",function(i,b)
        if ativo[i] or ativo[b] then pcall(morte,i,b) end
    end)
    local function amostra(i,a,t)
        if limite<=0 or not gObjIsConnectedGP(i) then limpar(i) return end
        local p=GetUser(i)
        if not p or p.Live~=1 or p.AttackCustomOffline~=0 or p.PShopCustomOffline~=0 then limpar(i) return end
        local agora=math.floor(p.Mana)
        a.mp=a.mp or agora
        local dt=(t-a.janela)%4294967296
        if dt<5000 then return end
        local desde=(t-a.inicio)%4294967296
        local pausa=a.ultimo and ((t-a.ultimo)%4294967296) or -1
        if a.n>0 or a.abates>0 or agora~=a.mp or (pausa>=0 and pausa<20000) or desde<11000 then
            limite=limite-1
            LogAdd(3,string.format("B9CAST s=%d ms=%d dt=%d map=%d skill=%d n=%d gap=%d idle=%d mp=%d delta=%d kills=%d speed=%d",
                a.id,desde,dt,p.Map,a.skill or -1,a.n,a.maior,pausa,agora,agora-a.mp,a.abates,tonumber(p.MagicSpeed) or -1))
        end
        a.n,a.maior,a.abates,a.mp,a.janela=0,0,0,agora,t
        if desde>=300000 then limpar(i) end
    end
    BridgeFunctionAttach("OnTimerThread",function()
        if not next(ativo) then return end
        local ok,t=pcall(GetTickCount)
        if not ok then return end
        for i,a in pairs(ativo) do
            if not pcall(amostra,i,a,t) then
                limpar(i)
                pcall(LogAdd,1,"B9CAST leitura indisponivel")
            end
        end
    end)
    pcall(LogAdd,3,"B9CAST pronto")
end
