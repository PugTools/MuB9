-- Homologação sem rede ou banco. cfg e core entram como argumentos carregados pelo validador.
local core,cfg=...
local checks=0
local function expect(test,label)
    assert(test,label)
    checks=checks+1
end
local function fake(id)
    return {class=id or 0,normal=400,master=400,enhanced=900,resetCompatible=true,
        permanent=0,points=1200,stats={41,20,21,40,id==4 and 25 or 0},zen=600000000,resets=0,
        open=true,locked=false,version=0,stage=5,gear="preservar",inventory="preservar",tree="preservar"}
end
local function test(id,line)
    return core.plan(cfg,fake(id),line)
end
for id=0,14 do
    local d=test(id,"/reset")
    expect(d and d.normal==1 and d.master==0 and d.enhanced==0,"nivel apos reset")
    expect(d.points==cfg.points and d.resets==1 and d.zen==600000000-cfg.bands[1][3],"reset inicial")
    expect(d.stats[1]==cfg.base[id][1] and d.stats[5]==cfg.base[id][5],"base preservada")
    for _,v in ipairs({"/f","/a","/v","/e","/c","/addstr","/addagi","/addvit","/addene","/addcmd"}) do
        local d2=test(id,v.." 1000")
        if (v=="/c" or v=="/addcmd") and id~=4 then expect(not d2,"lideranca restrita")
        else
            expect(d2 and d2.points==200 and d2.cost==cfg.baseCost+1000*cfg.perPoint,"comando de stat "..v)
        end
    end
end
local p=fake()
for _,line in ipairs({"/a -5","/a +1000","/a 0","/a 1.1","/a 1,0","/a 1e3","/a 0x10","/a 2147483648","/a 999999999999999999999","/a 1201","/a","/a1000","/a 1 2","/a 2\n","/f 1\t2","/mreset","/ereset","/reset 0","/autoreset 0 0 0 0 0","/autoreset 1 1 1 1 1","/autoreset -1 1 1 1 0","/autoreset 1.2 1 1 1 0","/autoreset 1 1 1","/autoreset 1 1 1 1 0 1"}) do
    expect(not core.plan(cfg,p,line),"aceitou "..line)
end
for _,line in ipairs({"/status","/zen","/resetinfo","/pontos"}) do
    expect(core.plan(cfg,p,line).op=="consulta","consulta paga")
end
for _,b in ipairs(cfg.bands) do
    expect(core.cost(cfg,b[1]-1)==b[3],"inicio da faixa")
    expect(core.cost(cfg,b[2]-1)==b[3],"fim da faixa")
    for _,n in ipairs({b[1],math.min(151,b[2])}) do
        p=fake();p.resets=n-1;p.zen=b[3]-1
        expect(not core.plan(cfg,p,"/reset"),"reset sem saldo")
        p.zen=b[3]
        local d=core.plan(cfg,p,"/reset")
        expect(d and d.zen==0 and d.resets==n and d.points==n*cfg.points,"saldo exato")
        expect(p.resets==n-1 and p.zen==b[3],"mutacao fora do commit")
    end
end
p=fake();p.enhanced=899
expect(core.total(p)==1699 and not core.plan(cfg,p,"/reset"),"reset antecipado")
p.enhanced=901; expect(not core.total(p),"limite enhanced")
p=fake();p.normal=399;expect(not core.total(p),"master sem nivel normal")
p=fake();p.master=399;expect(not core.total(p),"enhanced sem nivel master")
p=fake();p.normal=1;p.master=0;p.enhanced=0;expect(core.total(p)==1,"inicial")
p=fake();p.resetCompatible=false;expect(not core.plan(cfg,p,"/reset"),"estado incompativel")
p=fake();p.resets=2147483647;expect(not core.plan(cfg,p,"/reset"),"overflow reset")
p=fake();p.resets=2000;expect(not core.plan(cfg,p,"/reset"),"sem capacidade")
p=fake();p.zen=cfg.baseCost+cfg.perPoint-1;expect(not core.plan(cfg,p,"/a 1"),"sem zen")
p=fake();p.stats[2]=cfg.maxStat-1
expect(core.plan(cfg,p,"/a 1").stats[2]==cfg.maxStat and not core.plan(cfg,p,"/a 2"),"limite atributo")
p=fake();p.locked=true;expect(not core.plan(cfg,p,"/e 1"),"negocio em andamento")
p=fake();p.open=false;expect(not core.plan(cfg,p,"/e 1"),"sessao fechada")
p=fake();p.auto=true;p.weights={2,3,1,4,0};p.permanent=1
local d=core.plan(cfg,p,"/reset")
local sum=d.points
for i=1,5 do sum=sum+d.stats[i]-cfg.base[0][i] end
expect(sum==cfg.points+1 and d.points==0,"conservacao dos restos")
p.resets=150;p.weights={1,0,0,0,0};expect(not core.plan(cfg,p,"/reset"),"teto dos pesos")
p=fake();local ledger,clock,fail,stale,service={},0,false,false,nil
local function commit(id,key,version,delta)
    if ledger[key] or version~=p.version or stale then return false end
    if fail then error("falha induzida") end
    if key=="nested" then
        local ok,msg=service.execute(id,"race","/a 5")
        expect(not ok and msg=="Operação em andamento.","reentrada")
    end
    for k,v in pairs(delta) do if k~="op" and k~="cost" then p[k]=v end end
    p.version=p.version+1;ledger[key]=true
    return true
end
service=core.service(cfg,{read=function() return p end,commit=commit,now=function() return clock end,cooldown=1000})
local original=p.zen
expect(service.execute(5,"nested","/a 1000"),"primeira operacao")
expect(not service.execute(5,"spam","/a 1"),"spam")
clock=1000;expect(not service.execute(5,"nested","/a 1"),"idempotencia")
clock=2000;fail=true;expect(not service.execute(5,"fall","/a 1"),"fall")
clock=3000;fail=false;stale=true;expect(not service.execute(5,"conflict","/a 1"),"versao")
expect(p.version==1 and p.points==200 and p.zen==original-cfg.baseCost-1000*cfg.perPoint,"estado após falhas")
clock=4000;stale=false;expect(not service.atCap(5,"off"),"automatico inativo")
clock=5000;expect(service.execute(5,"on","/autoreset 2 3 1 4 0"),"ativacao")
clock=6000;fail=true;expect(not service.atCap(5,"failed"),"erro de persistencia")
expect(p.resets==0 and p.zen==original-cfg.baseCost-1000*cfg.perPoint,"reset nao confirmado")
clock=7000;fail=false;expect(service.atCap(5,"paid"),"reset automatico")
expect(p.resets==1 and p.normal==1 and p.points==0 and p.zen==original-cfg.baseCost-1000*cfg.perPoint-cfg.bands[1][3],"cobranca unica")
expect(p.gear=="preservar" and p.tree=="preservar" and p.inventory=="preservar" and p.stage==5,"deltas do reset")
clock=8000;expect(not service.atCap(5,"paid"),"novo reset no nivel 1")
clock=9000;expect(service.execute(5,"deactivate","/autoreset off") and not p.auto,"desativacao")
clock=10000;expect(service.execute(5,"activate","/reset auto") and p.auto,"alias automatico")
local handler,notice=nil,nil
expect(not pcall(core.install,service,{[3]="/addstr"},{}),"instalacao sem adaptador")
core.install(service,{[3]="/addstr"},{
    testOnly=true,atomicVerified=true,dispatchVerified=true,
    attach=function(name,fn) assert(name=="OnCommandManager");handler=fn end,
    notify=function(_,msg) notice=msg end,requestKey=function() return "bridge" end})
clock=11000
expect(handler(5,2,"9")==0 and handler(5,3,"3")==1 and notice=="Pontos insuficientes.","roteamento")
return tostring(checks)

