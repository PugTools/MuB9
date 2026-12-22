-- Núcleo de homologação, Lua 5.4. Nenhuma operação do jogo é registrada na carga.
-- A integração só pode ser liberada com controle de sessão e confirmação atômica pelo servidor.
local M={}
local I32=2147483647
local attributes={["/f"]=1,["/addstr"]=1,["/a"]=2,["/addagi"]=2,["/v"]=3,["/addvit"]=3,
                  ["/e"]=4,["/addene"]=4,["/c"]=5,["/addcmd"]=5}
local fields={"força","agilidade","vitalidade","energia","comando"}
local function valid(x,a,b)
    return math.type(x)=="integer" and x>=a and x<=b
end
local function amount(text,low,high)
    if type(text)~="string" or #text>10 or not text:match("^%d+$") then return nil end
    local n=tonumber(text,10)
    if valid(n,low,high) then return n end
end
local function total(p)
    if not (valid(p.normal,1,400) and valid(p.master,0,400) and valid(p.enhanced,0,900)) then return nil end
    if (p.master>0 and p.normal~=400) or (p.enhanced>0 and p.master~=400) then return nil end
    return p.normal+p.master+p.enhanced
end
M.total=total
function M.cost(cfg,count)
    if not valid(count,0,I32-1) then return nil,"Limite técnico do contador." end
    local n=count+1
    for _,b in ipairs(cfg.bands) do
        if n>=b[1] and n<=b[2] and valid(b[3],1,I32) then return b[3] end
    end
    return nil,"Custo indisponível."
end
local function parseWeights(arg,class)
    local w,sum={},0
    for part in arg:gmatch("%S+") do
        local n=amount(part,0,65000)
        if not n or #w==5 then return nil,"Use cinco pesos inteiros." end
        w[#w+1]=n
        sum=sum+n
    end
    if #w~=5 or sum<1 then return nil,"Use cinco pesos com soma positiva." end
    if w[5]>0 and class~=4 then return nil,"Comando é exclusivo do Dark Lord." end
    return w
end
-- Método dos maiores restos. Desempate pela ordem de exibição.
local function distribute(points,w)
    local sum=0
    for _,v in ipairs(w) do sum=sum+v end
    local values,order,rest={},{},points
    for i,v in ipairs(w) do
        values[i]=(points*v)//sum
        rest=rest-values[i]
        order[i]={i,(points*v)%sum}
    end
    table.sort(order,function(a,b) return a[2]>b[2] or (a[2]==b[2] and a[1]<b[1]) end)
    for i=1,rest do local id=order[i][1]; values[id]=values[id]+1 end
    return values
end
local function eligible(cfg,p)
    if not (type(p)=="table" and p.open==true and p.locked==false and valid(p.version,0,I32-1)
            and valid(p.class,0,14) and valid(p.points,0,I32) and valid(p.zen,0,I32)
            and valid(p.resets,0,I32) and total(p) and type(p.stats)=="table") then return false end
    for i=1,5 do if not valid(p.stats[i],0,cfg.maxStat) then return false end end
    return true
end
-- Um plano descreve deltas de jogo. O estado de entrada e os blobs do personagem ficam intactos.
function M.plan(cfg,p,line)
    if not eligible(cfg,p) then return nil,"Sessão ou estado inválido." end
    if type(line)~="string" or #line>96 or line:find("%c") then return nil,"Sintaxe inválida." end
    local cmd,arg=line:match("^(/%a+)%s*(.-)%s*$")
    if not cmd or (#arg>0 and line:sub(#cmd+1,#cmd+1)~=" ") then return nil,"Sintaxe inválida." end
    local idx=attributes[cmd]
    if idx then
        if idx==5 and p.class~=4 then return nil,"Comando é exclusivo do Dark Lord." end
        local n=amount(arg,1,cfg.maxStat)
        if not n then return nil,"Informe um número inteiro positivo." end
        if n>p.points then return nil,"Pontos insuficientes." end
        if n>cfg.maxStat-p.stats[idx] then return nil,"Atributo acima do limite." end
        local cost=cfg.baseCost+cfg.perPoint*n
        if not valid(cost,0,I32) or cost>p.zen then return nil,"Zen insuficiente." end
        local stats={table.unpack(p.stats,1,5)}
        stats[idx]=stats[idx]+n
        return {op="atributo",stats=stats,points=p.points-n,zen=p.zen-cost,cost=cost},
            string.format("%d em %s por %d Zen.",n,fields[idx],cost)
    end
    if cmd=="/resetinfo" and arg=="" then
        local cost,err=M.cost(cfg,p.resets)
        if not cost then return nil,err end
        return {op="consulta"},string.format("Próximo reset %d • nível %d • %d Zen • %d pontos.",p.resets+1,cfg.level,cost,cfg.points)
    end
    if cmd=="/status" and arg=="" then
        return {op="consulta"},string.format("Nível total %d • resets %d • %d Zen.",total(p),p.resets,p.zen)
    end
    if cmd=="/pontos" and arg=="" then return {op="consulta"},string.format("%d pontos disponíveis.",p.points) end
    if cmd=="/zen" and arg=="" then return {op="consulta"},string.format("%d Zen na bolsa.",p.zen) end
    if cmd=="/autoreset" or (cmd=="/reset" and arg=="auto") then
        if arg=="off" then return {op="auto",auto=false,weights=false},"Reset automático desativado." end
        if arg=="" or (cmd=="/reset" and arg=="auto") then
            return {op="auto",auto=true,weights=false},"Reset automático sem distribuição."
        end
        local w,err=parseWeights(arg,p.class)
        if not w then return nil,err end
        return {op="auto",auto=true,weights=w},"Pesos do reset automático salvos."
    end
    if cmd~="/reset" or arg~="" then return nil,"Comando indisponível ou sintaxe incorreta." end
    if total(p)~=cfg.level then return nil,"O reset exige nível total "..cfg.level.."." end
    if p.resetCompatible~=true or not valid(p.permanent,0,I32) then
        return nil,"Reset indisponível para esta combinação de classe, árvores, itens e mapa."
    end
    local cost,err=M.cost(cfg,p.resets)
    if not cost then return nil,err end
    if p.zen<cost then return nil,"Zen insuficiente." end
    local n=p.resets+1
    local points=n*cfg.points+p.permanent
    if not valid(points,1,I32) then return nil,"Limite técnico de pontos." end
    local stats={table.unpack(cfg.base[p.class],1,5)}
    local room=0
    for i=1,5 do
        if i~=5 or p.class==4 then room=room+cfg.maxStat-stats[i] end
    end
    if points>room then return nil,"Sem capacidade para distribuir todos os pontos." end
    if p.auto==true and p.weights then
        if type(p.weights)~="table" or #p.weights~=5 then return nil,"Pesos inconsistentes." end
        for i=1,5 do if not valid(p.weights[i],0,cfg.maxStat) then return nil,"Pesos inconsistentes." end end
        local w,msg=parseWeights(table.concat(p.weights," "),p.class)
        if not w then return nil,msg end
        local add=distribute(points,w)
        for i=1,5 do
            stats[i]=stats[i]+add[i]
            if stats[i]>cfg.maxStat then return nil,"Pesos ultrapassam o limite. Ajuste antes de repetir." end
        end
        points=0
    end
    return {op="reset",normal=1,master=0,enhanced=0,normalXP=0,masterXP=0,stats=stats,
        points=points,resets=n,zen=p.zen-cost,cost=cost},
        string.format("Reset %d concluído, custo de %d Zen.",n,cost)
end
-- Adaptador obrigatório. read devolve instantâneo imutável. commit deve comparar versão,
-- sessão e chave no servidor, persistir o plano inteiro e atualizar o cliente uma única vez.
function M.service(cfg,api)
    assert(type(api.read)=="function" and type(api.commit)=="function" and type(api.now)=="function")
    assert(valid(api.cooldown,1,60000))
    local busy,last={},{}
    local function run(id,key,text,automatic)
        if not valid(id,0,I32) or type(key)~="string" or #key<1 or #key>128 then return false,"Identificação inválida." end
        if busy[id] then return false,"Operação em andamento." end
        local now=api.now()
        if not valid(now,0,math.maxinteger) then return false,"Relógio indisponível." end
        if last[id] and now-last[id]<api.cooldown then return false,"Aguarde antes de repetir." end
        busy[id],last[id]=true,now
        local ok,accepted,message=pcall(function()
            local p=api.read(id)
            if automatic and (not eligible(cfg,p) or p.auto~=true) then return false,"Reset automático desativado." end
            local delta,msg=M.plan(cfg,p,text)
            if not delta then return false,msg end
            if delta.op=="consulta" then return true,msg end
            if api.commit(id,key,p.version,delta)~=true then return false,"Operação não confirmada. Consulte o saldo." end
            return true,msg
        end)
        busy[id]=nil
        if not ok then return false,"Não houve confirmação. Consulte o saldo antes de repetir." end
        return accepted,message
    end
    return {
        execute=function(id,key,text) return run(id,key,text,false) end,
        atCap=function(id,key) return run(id,key,"/reset",true) end,
        release=function(id) if not busy[id] then last[id]=nil end end
    }
end
-- Os códigos válidos devem vir do registro efetivo da build. Nenhum ID é reservado aqui.
function M.install(service,bindings,api)
    assert(api.testOnly==true and api.atomicVerified==true and api.dispatchVerified==true)
    assert(type(api.attach)=="function" and type(api.notify)=="function" and type(api.requestKey)=="function")
    assert(type(bindings)=="table" and next(bindings)~=nil)
    for id,name in pairs(bindings) do
        assert(valid(id,1,I32) and type(name)=="string" and name:match("^/%a+$"))
    end
    api.attach("OnCommandManager",function(id,code,arg)
        local name=bindings[code]
        if not name then return 0 end
        local ok,_,msg=pcall(function()
            local text=type(arg)=="string" and arg or ""
            return service.execute(id,api.requestKey(id),name.." "..text)
        end)
        pcall(api.notify,id,ok and msg or "Comando temporariamente indisponível.")
        return 1
    end)
end
return M

