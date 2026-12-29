-- Servicos com orcamento individual. Apenas a confirmacao explicita altera a ficha.
local pkPorNivel=@PRECO_PK@
local function ativoAgora(index,p)
    return p and gObjIsConnectedGP(index) and p.Type==1 and p.Live==1 and p.Teleport==0 and p.DieRegen==0
        and p.MapServerMoveRequest==0 and p.MapServerMoveQuit==0 and p.Transaction==0
        and p.PShopOpen==0 and p.PShopTransaction==0 and p.AttackCustomOffline==0 and p.PShopCustomOffline==0
        and p.AccountIndex and numero(p.AccountIndex)>0 and p.CharacterIndex and numero(p.CharacterIndex)>0
        and p.Class and numero(p.Class)<15 and faixas[numero(p.AccountLevel)]~=nil
end
local function preparar(index,p,tipo,taxa,mudar)
    pendencias[index]=nil
    if not ativoAgora(index,p) then return enviar(index,"Feche a loja e as trocas e aguarde o fim do movimento.") end
    local saldo=numero(p.Money)
    if taxa<1 or taxa>2147483647 or saldo>2147483647 then error("valor") end
    if taxa>saldo then return enviar(index,"Zen insuficiente para confirmar.") end
    local base={}
    for k in pairs(mudar) do base[k]=numero(p[k]) end
    pendencias[index]={a=p.AccountIndex,c=p.CharacterIndex,classe=p.Class,quando=GetTickCount(),tipo=tipo,
        antes=base,novo=mudar,taxa=taxa}
    enviar(index,string.format("Para gastar %d Zen use %s confirmar em ate 30 s.",taxa,tipo))
end
local function pk(index,pedido)
    pendencias[index]=nil
    if pedido~="" then return enviar(index,"Use /pkclear para calcular a taxa de limpeza de PK.") end
    local p=GetUser(index)
    local nivel=numero(p.PKLevel)
    if nivel<=3 then return enviar(index,"Seu personagem nao tem PK para limpar.") end
    if nivel>6 or numero(p.PKCount)>2147483647 or numero(p.PKTime)>2147483647 then error("pk") end
    local taxa=(nivel-3)*pkPorNivel
    enviar(index,string.format("PK %d para 3 | %d Zen por nivel | Custo %d Zen",nivel,pkPorNivel,taxa))
    preparar(index,p,"/pkclear",taxa,{PKLevel=3,PKCount=0,PKTime=0})
end
local function confirmar(index,tipo)
    local acao=pendencias[index]
    pendencias[index]=nil
    local p=GetUser(index)
    if not acao or acao.tipo~=tipo or (GetTickCount()-acao.quando)%4294967296>30000 or
       not ativoAgora(index,p) or p.AccountIndex~=acao.a or p.CharacterIndex~=acao.c or p.Class~=acao.classe then
        return enviar(index,"Sem previsao valida. Consulte o preco novamente.")
    end
    local function igual(campos)
        for k,v in pairs(campos) do if p[k]~=v then return false end end
        return true
    end
    -- O cronometro cai enquanto o jogador digita. Preserve o valor real para uma eventual reversao.
    if tipo=="/pkclear" and numero(p.PKTime)<=acao.antes.PKTime then acao.antes.PKTime=p.PKTime end
    if not igual(acao.antes) then return enviar(index,"A ficha mudou. Consulte o preco novamente.") end
    local zen=numero(p.Money)
    if zen>2147483647 or zen<acao.taxa then return enviar(index,"Zen insuficiente ou saldo fora da faixa.") end
    local function sincronizar(campos)
        if tipo=="/pkclear" then
            if PKLevelSend(index,campos.PKLevel)~=true then error("pk") end
        elseif UserCalcAttribute(index)~=true then error("recalculo") end
        if UserInfoSend(index)~=true then error("cliente") end
    end
    local gravado=pcall(function()
        for k,v in pairs(acao.novo) do p[k]=v end
        if not igual(acao.novo) or not gObjCharacterReduceZen(p,acao.taxa) then error("execucao") end
        sincronizar(acao.novo)
        if not igual(acao.novo) or p.Money~=zen-acao.taxa then error("divergencia") end
    end)
    if not gravado then
        for k,v in pairs(acao.antes) do pcall(function() if p[k]~=v then p[k]=v end end) end
        pcall(function() if p.Money~=zen then gObjCharacterSetZen(p,zen) end end)
        pcall(sincronizar,acao.antes)
        if not igual(acao.antes) or p.Money~=zen then
            distribuindo[index]="bloqueado"
            pcall(LogAdd,1,"MU B9 - Conferir recuperacao de "..tipo)
            return enviar(index,"Operacao bloqueada. Avise o administrador.")
        end
        return enviar(index,"Operacao cancelada. Atributos, PK e Zen preservados.")
    end
    pcall(LogAdd,3,"MU B9 - Servico confirmado "..tipo)
    pcall(enviar,index,string.format("%s concluido. Custo de %d Zen.",tipo,acao.taxa))
end
local function servico(index,code,arg)
    if distribuindo[index] then return end
    local agora=GetTickCount()
    if ultimaAcao[index] and (agora-ultimaAcao[index])%4294967296<1000 then return enviar(index,"Aguarde 1 segundo e tente novamente.") end
    ultimaAcao[index]=agora
    distribuindo[index]=true
    local tipo=code==8 and "/pkclear" or "/autostat"
    local pedido=string.lower((tostring(arg or ""):match("^%s*(.-)%s*$")))
    local ok
    if pedido=="confirmar" then ok=pcall(confirmar,index,tipo)
    else ok=pcall(pk,index,pedido) end
    if distribuindo[index]==true then distribuindo[index]=nil end
    if not ok then pcall(enviar,index,"Servico indisponivel no momento.") end
end
