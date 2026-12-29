-- Consultas de leitura. Os identificadores correspondem ao bloco Command em Lang/English.xml.
local comandos = {
    [72] = "/status",
    [73] = "/pontos",
    [74] = "/zen",
    [75] = "/resetinfo",
    [76] = "/vip",
    [77] = "/ajuda",
    [78] = "/rates",
    [79] = "/drop",
    [80] = "/chaos",
    [81] = "/eventos",
    [82] = "/boss",
    [83] = "/online",
    [89] = "/gp",
    [90] = "/ranking",
    [91] = "/treino",
    [92] = "/joias",
    [93] = "/banco",
    [94] = "/bau",
    [95] = "/mercado",
    [96] = "/recompensa",
    [97] = "/participar",
    [98] = "/autostat",
    [99] = "/autoreset",
}
-- A projecao do reset e de leitura. A distribuicao de atributos usa o objeto do GS.
-- Projecao gerada a partir de Hard/regras.json
local meta, pontosPorReset, custos = nil, nil, {}
local ultimo, distribuindo, ultimaAcao = {}, {}, {}
local pendencias,medidas={},{}
local custoBase, custoPonto = nil, nil
local valoresGP = {}
-- Gerado do Atlas. Cada grupo representa o centro aproximado de uma area.
local treinos = {}
local atributos = {"Strength","Dexterity","Vitality","Energy","Leadership"}
local curtos = {"/f","/a","/v","/e","/c"}
local anteriores = {"/addstr","/addagi","/addvit","/addene","/addcmd"}
local function enviar(index, texto)
    -- B9CMD: mensagem individual. Nunca transmitir saldo ou ficha ao mapa.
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
    GCNoticeSend(index,ok and 1 or 0,texto)
end
local function numero(n)
    if type(n) ~= "number" or n < 0 or n%1 ~= 0 then error("campo indisponivel") end
    return n
end
-- Dados conferidos nos dois perfis em Testar-Consultas.ps1.
-- As colunas seguem os nomes dos arquivos e nao presumem percentuais.
local campos = {
    [0] = {10,10,5,5,40,50,60,60,50,50,40,40},
    [1] = {10,20,5,5,40,50,60,60,50,50,40,40},
    [2] = {10,20,5,5,40,50,60,60,50,50,40,40},
    [3] = {10,20,5,5,40,50,60,60,50,50,40,40},
}
-- Inicio das faixas geradas
local faixas = {}
-- Fim das faixas geradas
-- Horarios extraidos da agenda nativa pelo gerador do perfil.
local horarios = {}
local avisosAgenda = {}
local grupos = {
    ["/eventos"] = {"bc","ds","cc","it"},
    ["/boss"] = {"red","golden","wizard","medusa"},
}
local presentes, registrados, silencioso = {}, {}, {}
-- Apenas nesta sessao. Sem premio, persistencia ou credito de missao.
local mapaArena, metaArena = nil, nil
local abates = {}
local total = 0
-- B9 MASTER INICIO
-- Arquivo compartilhado pelos dois mundos; uma ficha ativa por vez.
-- Confirma no disco se a build habilitou a biblioteca de arquivos.
local function confirmarPastaMaster()
    local f=assert(io.open("../../Hard/Dados/PontosMaster/inicio.log","ab"))
    assert(f:write("B9-MASTER-CLASSE\n"))
    assert(f:close())
end
if not pcall(confirmarPastaMaster) then
    pcall(LogAdd,1,"MU B9 - Falha na pasta PontosMaster")
end
local bonusVistos, bonusFalhas = {}, {}
-- Class e a familia Lua (0..14); DBClass inclui evolucoes.
local codigosMaster={[0]="DW","DK","FE","MG","DL","SU","RF","GL","RW","SL","GC","KM","LM","IK","AL"}
local taxasMaster
local function taxaMaster(classe)
    local codigo=assert(codigosMaster[classe])
    if not taxasMaster then
        local arq=assert(io.open("DATA/GameServerInfo - Common.dat","rb"))
        local texto=arq:read("*a")
        arq:close()
        local taxas={}
        for linha in assert(texto):gmatch("[^\r\n]+") do
            local sigla,valor=linha:match("^%s*(%u%u)LevelUpPoint%s*=%s*(%d+)%s*$")
            if sigla then
                assert(not taxas[sigla])
                taxas[sigla]=tonumber(valor)
            end
        end
        taxasMaster=taxas
    end
    local valor=taxasMaster[codigo]
    assert(valor and valor>0 and valor<=65000)
    return valor
end
local function bonusMaster(index)
    if not gObjIsConnectedGP(index) or distribuindo[index] then return end
    local p=GetUser(index)
    if not p or p.Index~=index or p.Type~=1 or p.Level~=400 or p.LoadMasterLevel~=1 then return end
    local m=numero(p.MasterLevel)
    if m==0 or m>1300 then return end
    local a,c,r=numero(p.AccountIndex),numero(p.CharacterIndex),numero(p.Reset)
    if a<1 or c<1 or a>9007199254740991 or c>9007199254740991 then return end
    local id=string.format("%d-%d-%d",a,c,r)
    local visto=bonusVistos[index]
    if visto and visto.id==id and visto.nivel>=m then return end
    local livres=numero(p.LevelUpPoint)
    local taxa=taxaMaster(numero(p.Class))
    local f=assert(io.open("../../Hard/Dados/PontosMaster/"..id..".txt","a+b"))
    local ok,delta=pcall(function()
        local tamanho=assert(f:seek("end"))
        local ultimo=0
        if tamanho>0 then
            assert(tamanho%5==0 and tamanho<=6500)
            assert(f:seek("end",-5))
            ultimo=tonumber(assert(f:read(5)):match("^(%d%d%d%d)\n$"))
            assert(ultimo and ultimo>0 and ultimo<=1300)
        end
        if m<=ultimo then return 0 end
        local pontos=(m-ultimo)*taxa
        assert(livres<=2147483647-pontos)
        assert(f:seek("end")==tamanho)
        assert(f:write(string.format("%04d\n",m)))
        assert(f:flush())
        return pontos
    end)
    local fechado=f:close()
    assert(ok and fechado)
    bonusVistos[index]={id=id,nivel=m}
    if delta==0 then return end
    p.LevelUpPoint=livres+delta
    assert(p.LevelUpPoint==livres+delta)
    UserInfoSend(index)
    pcall(enviar,index,string.format("+%d pontos de atributos | Nivel %d | Livres: %d",delta,400+m,p.LevelUpPoint))
end
local function conferirBonus()
    for i in pairs(presentes) do
        if not pcall(bonusMaster,i) and not bonusFalhas[i] then
            bonusFalhas[i]=true
            pcall(LogAdd,1,"MU B9 - Conferir pontos Master, indice "..tostring(i))
        end
    end
end
-- B9 MASTER FIM
local function entrar(index)
    if index ~= nil and not presentes[index] then
        presentes[index] = true
        abates[index] = 0
        total = total + 1
    end
end
local function sair(index)
    if index == nil then return end
    ultimo[index], ultimaAcao[index], distribuindo[index], silencioso[index] = nil, nil, nil, nil
    abates[index] = nil
    pendencias[index],medidas[index]=nil,nil
    if presentes[index] then
        bonusVistos[index],bonusFalhas[index]=nil,nil
        presentes[index] = nil
        total = total - 1
    end
end
-- O exemplo da API inverte os dois argumentos em relacao a referencia.
-- Confirme os tipos para ignorar invocacoes, combate entre jogadores e NPCs.
local function contarArena(a,b)
    if not presentes[a] then a,b=b,a end
    if not presentes[a] or not OBJECT_USER_RANGE(a) or not OBJECT_MONSTER_RANGE(b) then return end
    if not gObjIsConnectedGP(a) then return end
    local p=GetUser(a)
    if not p or p.Type~=1 or p.Map~=mapaArena or p.Live~=1 or p.AttackCustomOffline~=0 or p.PShopCustomOffline~=0 then return end
    local alvo=GetUser(b)
    if not alvo or alvo.Type~=2 or alvo.Map~=mapaArena then return end
    abates[a]=abates[a]+1
    if abates[a]==metaArena then
        enviar(a,string.format("Arena | %d abates nesta sessao. Consulte /recompensa.",metaArena))
    end
end
local erroArena=false
local function aoAbater(a,b)
    if erroArena or total==0 or (not presentes[a] and not presentes[b]) then return end
    if not pcall(contarArena,a,b) then
        erroArena=true
        pcall(LogAdd,1,"MU B9 - Contagem da Arena indisponivel neste mundo.")
    end
end
-- Joias avulsas em Item/Item.xml. Pacotes e bau ficam fora da consulta.
-- Publicacao sob demanda. Nenhum valor do chat e usado como nome de arquivo.
-- O portal valida novamente os dois indices no SQL. Nenhum dado serve de credito.
local function publicarJoias(index,contagens)
    if not gObjIsConnectedGP(index) then return false end
    local p=GetUser(index)
    if not p or p.Type~=1 or p.AttackCustomOffline~=0 or p.PShopCustomOffline~=0 then return false end
    local a,c=numero(p.AccountIndex),numero(p.CharacterIndex)
    if a<=0 or c<=0 or a>9007199254740991 or c>9007199254740991 then return false end
    for _,q in ipairs(contagens) do if q>2147483647 then return false end end
    local chave=string.format("%d-%d",a,c)
    local linha="J1|"..chave.."|"..string.format("%d",os.time()).."|"..table.concat(contagens,"|").."|fim"
    local arq=io.open("../../Hard/Dados/Joias/"..chave..".txt","wb")
    if not arq then return false end
    local ok,result=pcall(arq.write,arq,linha)
    local fechou=arq:close()
    return ok and result and fechou
end
local function consultarJoias(index,painel)
    local function qtd(secao,id)
        return numero(InventoryGetItemCount(index,GET_ITEM(secao,id),-1))
    end
    local chaos,bless,soul,life=qtd(12,15),qtd(14,13),qtd(14,14),qtd(14,16)
    local creation,guardian,harmony=qtd(14,22),qtd(14,31),qtd(14,42)
    enviar(index,string.format("Joias avulsas na mochila | Chaos %d | Bless %d | Soul %d | Life %d",chaos,bless,soul,life))
    enviar(index,string.format("Creation %d | Guardian %d | Harmony %d",creation,guardian,harmony))
    if painel then
        local ok,salvo=pcall(publicarJoias,index,{chaos,bless,soul,life,creation,guardian,harmony})
        enviar(index,ok and salvo and "Contagem enviada ao portal por 10 min. Abra Minha conta > Joias e atualize." or
            "Painel indisponivel. A contagem acima e da mochila.")
    end
end
local function agenda(index, nome, arg)
    local chaves = grupos[nome]
    local opcao = string.lower((tostring(arg or ""):match("^%s*(.-)%s*$")))
    for _, chave in ipairs(chaves) do
        if opcao == chave then
            local titulo, horas = horarios[chave]:match("^([^|]+)|(.+)$")
            enviar(index, titulo .. " - horarios previstos (Brasilia)")
            enviar(index, horas)
            return
        end
    end
    enviar(index, "Use " .. nome .. " " .. chaves[1] .. " ou troque o codigo:")
    for i=1,#chaves,2 do
        local a,b = chaves[i],chaves[i+1]
        enviar(index, a .. " = " .. horarios[a]:match("^[^|]+") .. " | " .. b .. " = " .. horarios[b]:match("^[^|]+"))
    end
end
local dicas = {
    pontos = {"Use /pontos 1000 para calcular o custo antes de distribuir.",
        "Atributos: /f /a /v /e. Apenas Dark Lord usa /c. Exemplo: /a 1000.",
        "No portal, Atributos divide os pontos por pesos e mostra o custo total."},
    banco = {"Use /banco ou /bau para consultar o saldo. Guarde e retire Zen pelo bau do jogo.",
        "No portal, abra Baus e lojas para consultar os saldos salvos."},
    mercado = {"Portal MU > Mercado > Meus anuncios. Confira os precos na loja do jogo.",
        "Loja offline com /offstore. Para joias, abra Central Hard > Marketplace no portal."},
    joias = {"Use /joias para ver a mochila. /joias painel envia a contagem ao portal por 10 min.",
        "No portal, abra Central Hard > Banco de joias. Confira os lotes liberados."},
    recompensa = {"Use /recompensa para ver os abates na Arena nesta sessao.",
        "Veja o Gremory Case no jogo e Central Hard > Recompensas no portal."},
    participar = {"Use /participar bc, ds, cc ou it para consultar um evento.",
        "Use /participar desafio no mundo normal para o quiz, a conta ou a palavra da vez."},
    reset = {"Use /resetinfo para consultar o proximo custo e os niveis que faltam.",
        "Portal > Central Hard > Reset. Escolha manual ou automatico e confirme o custo."},
    treino = {"Use /treino auto ou /treino Lorencia. Use /treino Arena 2 para outro grupo.",
        "Use /treino iniciar e /treino medir para consultar XP, Zen e atividade na Arena."},
}
-- Usar o relogio do servidor somente quando estiver alinhado a Brasilia.
local function brasilia()
    if not os or type(os.date)~="function" or type(os.time)~="function" then return nil end
    local t=os.time()
    local localidade=os.date("*t",t)
    local sp=os.date("!*t",t-10800)
    if not localidade or not sp or localidade.hour~=sp.hour or localidade.yday~=sp.yday or localidade.min~=sp.min then return nil end
    return sp, math.floor(t/60)
end
-- @MODULO_DESAFIOS@
local function proximaHora(index,nome)
    local agora=brasilia()
    if not agora then return enviar(index,"Relogio indisponivel. Consulte a agenda no portal.") end
    local minutos=agora.hour*60+agora.min
    local ordem={}
    for _,chave in ipairs(grupos[nome]) do
        local titulo, horas=horarios[chave]:match("^([^|]+)|(.+)$")
        local proximos, hora=1441,nil
        for hh,mm in string.gmatch(horas,"(%d%d):(%d%d)") do
            local falta=(tonumber(hh)*60+tonumber(mm)-minutos)%1440
            if falta<proximos then proximos=falta; hora=hh..":"..mm end
        end
        if hora then ordem[#ordem+1]={proximos,titulo,hora} end
    end
    table.sort(ordem,function(a,b) return a[1]<b[1] or (a[1]==b[1] and a[2]<b[2]) end)
    for _,item in ipairs(ordem) do
        enviar(index, item[2].." previsto "..(minutos+item[1]>=1440 and "amanha " or "hoje ")..item[3].." (servidor)")
    end
end
local function sugerirTreino(index,busca)
    local nome, indice=busca:match("^(.-)%s+(%d+)$")
    local alvo=(nome or busca):gsub("%s+","")
    local pos=tonumber(indice or "1")
    if #busca>60 or not pos or pos<1 or pos>5000 then return enviar(index,"Exemplo: /treino Arena 2") end
    local escolhido,grupo,melhor
    local p=GetUser(index)
    if not p then return end
    local nivel=numero(p.Level)+numero(p.MasterLevel)
    local zen=numero(p.Money)
    for _,mapa in ipairs(treinos) do
        if alvo=="auto" then
            if mapa[2]<=nivel and mapa[3]<=zen then
                for j,spot in ipairs(mapa[4]) do
                    local diferenca=math.abs(nivel-spot[2])
                    if not melhor or diferenca<melhor or (melhor==diferenca and mapa[3]<escolhido[3]) then
                        escolhido,grupo,melhor=mapa,j,diferenca
                    end
                end
            end
        elseif alvo==mapa[1]:lower():gsub("%s+","") then
            escolhido,grupo=mapa,pos
            break
        end
    end
    if not escolhido then return enviar(index,"Sem grupo para a busca. Use /treino auto ou veja os mapas no Atlas.") end
    local pontos=escolhido[4]
    if not pontos[grupo] then return enviar(index,"Escolha um grupo entre 1 e "..#pontos..".") end
    local spot=pontos[grupo]
    enviar(index,string.format("/move %s | Nivel %d | %d Zen",escolhido[1],escolhido[2],escolhido[3]))
    enviar(index,string.format("Grupo %d/%d | %s nv. %d | X %d Y %d",grupo,#pontos,spot[1],spot[2],spot[3],spot[4]))
    if nivel<escolhido[2] or zen<escolhido[3] then
        enviar(index,string.format("Faltam %d niveis e %d Zen.",math.max(0,escolhido[2]-nivel),math.max(0,escolhido[3]-zen)))
    else
        enviar(index,"Centro aproximado. Verifique o acesso e a dificuldade antes de viajar.")
    end
end
-- @MODULO_ACOES@
-- Previa sem debito. A aplicacao exige confirmar o mesmo orcamento.
local function simularPesos(index,pedido)
    pendencias[index]=nil
    local instrucao="Use /autostat 2 3 1 4 0 para ver o preco e a divisao dos pontos por peso."
    if #pedido>35 then return enviar(index,instrucao) end
    local w, soma = {}, 0
    for parte in pedido:gmatch("%S+") do
        local peso=#parte<=5 and parte:match("^%d+$") and tonumber(parte)
        if not peso or peso>65000 or #w>=5 then return enviar(index,instrucao) end
        w[#w+1]=peso
        soma=soma+peso
    end
    if #w~=5 or soma==0 then return enviar(index,instrucao) end
    local p=GetUser(index)
    local classe=numero(p.Class)
    if classe>14 then return enviar(index,"Classe indisponivel.") end
    if classe~=4 and w[5]>0 then return enviar(index,"Use zero no ultimo peso. Comando e exclusivo do Dark Lord.") end
    local pontos=numero(p.LevelUpPoint)
    if pontos==0 then return enviar(index,"Sem pontos livres para simular.") end
    if pontos>65000*(classe==4 and 5 or 4) then return enviar(index,"Pontos acima da capacidade da classe.") end
    local qtd,ordem,restam={},{},pontos
    for i=1,5 do
        qtd[i]=math.floor(pontos*w[i]/soma)
        restam=restam-qtd[i]
        ordem[i]={i,(pontos*w[i])%soma}
    end
    table.sort(ordem,function(a,b) return a[2]>b[2] or (a[2]==b[2] and a[1]<b[1]) end)
    for j=1,restam do
        local i=ordem[j][1]
        qtd[i]=qtd[i]+1
    end
    local taxa,plano=0,{}
    for i=1,5 do
        if qtd[i]>0 then
            if qtd[i]+numero(p[atributos[i]])>65000 then
                return enviar(index,"Limite de 65000 excedido em "..curtos[i]..". Ajuste os pesos.")
            end
            taxa=taxa+custoBase+custoPonto*qtd[i]
            plano[#plano+1]=curtos[i].." "..qtd[i]
        end
    end
    enviar(index,"Simulacao: "..table.concat(plano," | "))
    enviar(index,string.format("Custo total %d Zen. Faltam %d Zen. Nada foi aplicado.",taxa,math.max(0,taxa-numero(p.Money))))
    local novo={LevelUpPoint=0}
    for i=1,5 do if qtd[i]>0 then novo[atributos[i]]=p[atributos[i]]+qtd[i] end end
    preparar(index,p,"/autostat",taxa,novo)
end
-- Delta do saldo observado. Inclui compras e gastos ocorridos durante a medicao.
-- Conta apenas chamadas que chegam ao evento Lua durante uma medicao.
-- O evento nao confirma dano. A decisao de uso continua com o jogo.
local function observarMagia(index,skill)
    local base=medidas[index]
    if base and base.mapa==mapaArena and type(skill)=="number" and skill>=0 and skill<=65535 and skill%1==0 then
        base.usos=base.usos+1
        base.ultima=skill
    end
    return true
end
local function medirTreino(index,pedido,agora)
    if pedido=="cancelar" then
        medidas[index]=nil
        return enviar(index,"Medicao encerrada.")
    end
    local p=GetUser(index)
    if not p or p.Live~=1 or p.AttackCustomOffline~=0 or p.PShopCustomOffline~=0 then
        medidas[index]=nil
        return enviar(index,"Medicao somente em uma sessao ativa.")
    end
    local atual={tick=agora,al=numero(p.AccountLevel),mapa=numero(p.Map),zen=numero(p.Money),nivel=numero(p.Level),
        mestre=numero(p.MasterLevel),xp=numero(p.Experience),xpM=numero(p.MasterExperience),reset=numero(p.Reset),
        abates=abates[index] or 0,usos=0}
    local base=medidas[index]
    if not base or pedido=="iniciar" then
        medidas[index]=atual
        return enviar(index,string.format("Medicao iniciada no mapa %d. Use /treino medir para consultar ou /treino cancelar.",atual.mapa))
    end
    local segundos=math.floor(((agora-base.tick)%4294967296)/1000)
    if segundos<1 then return end
    if segundos>86400 or base.al~=atual.al or base.mapa~=atual.mapa or base.reset~=atual.reset then
        medidas[index]=nil
        return enviar(index,"Faixa, mapa, reset ou prazo mudou. Reinicie com /treino iniciar.")
    end
    local saldo=atual.zen-base.zen
    enviar(index,string.format("Mapa %d | %d s | Zen liquido %+d | Projecao/h %+.0f",base.mapa,segundos,saldo,saldo*3600/segundos))
    if base.nivel~=atual.nivel or base.mestre~=atual.mestre or atual.xp<base.xp or atual.xpM<base.xpM then
        enviar(index,"Mudanca de nivel ou de base de XP. Reinicie com /treino iniciar para medir a XP.")
    else
        enviar(index,string.format("XP normal +%d | XP Master +%d | AL%d",atual.xp-base.xp,atual.xpM-base.xpM,atual.al))
    end
    if base.mapa==mapaArena then
        if not erroArena then enviar(index,string.format("Arena: %d abates no intervalo.",atual.abates-base.abates)) end
        if base.ultima then
            enviar(index,string.format("Habilidades observadas: %d | Ultimo ID: %d | Nao confirma dano.",base.usos,base.ultima))
        else
            enviar(index,"Sem registro de habilidades no Lua. O jogo pode nao enviar esse evento.")
        end
    end
    enviar(index,"Variacao da mochila inclui gastos e trocas. Use /treino iniciar para recomecar.")
end
local function consultar(index, nome, arg)
    local agora = GetTickCount()
    if ultimo[index] and (agora - ultimo[index]) % 4294967296 < 1000 then return end
    ultimo[index] = agora
    local pedido=string.lower((tostring(arg or ""):match("^%s*(.-)%s*$")))
    if nome=="/joias" and pedido=="espaco" then
        local vagas=numero(InventoryGetFreeSlotCount(index))
        local cabe=InventoryCheckSpaceByItem(index,GET_ITEM(14,13))
        if type(cabe)~="boolean" then error("espaco") end
        enviar(index,string.format("Mochila: %d casas livres. Espaco para uma Bless: %s.",vagas,cabe and "sim" or "nao"))
        return enviar(index,"Confira as pilhas no jogo. Para guardar ou retirar joias, use o bau nativo.")
    end
    if nome=="/joias" and pedido=="painel" then return consultarJoias(index,true) end
    if nome=="/autostat" then return simularPesos(index,pedido) end
    if nome=="/autoreset" then
        enviar(index,"Portal > Central Hard > Reset. Escolha automatico e confirme o custo em Zen.")
        return enviar(index,"Exige validacao e 2 min desconectado, sem loja ou ataque offline. Chat apenas orienta.")
    end
    if nome=="/eventos" and (pedido=="off" or pedido=="on") then
        silencioso[index]=pedido=="off" or nil
        return enviar(index,silencioso[index] and "Lembretes B9 pausados nesta sessao. Use /eventos on." or "Lembretes B9 ativos.")
    end
    if grupos[nome] and pedido=="agora" then return proximaHora(index,nome) end
    if grupos[nome] then return agenda(index,nome,arg) end
    if nome=="/participar" then
        if pedido=="desafio" or pedido=="resposta" or pedido:match("^resposta%s") then
            return desafios.comando(index,pedido)
        end
        if pedido=="" then
            for _,texto in ipairs(dicas.participar) do enviar(index,texto) end
        elseif pedido=="agora" then
            proximaHora(index,"/eventos")
        else
            agenda(index,"/eventos",pedido)
            enviar(index,"Entre pelo acesso do evento no jogo. A consulta nao faz inscricao.")
        end
        return
    end
    if nome=="/treino" and (pedido=="medir" or pedido=="iniciar" or pedido=="cancelar") then return medirTreino(index,pedido,agora) end
    if nome=="/treino" and pedido~="" then return sugerirTreino(index,pedido) end
    if nome=="/ajuda" and pedido~="" then
        local linhas=dicas[pedido]
        if linhas then
            for _,texto in ipairs(linhas) do enviar(index,texto) end
        else
            enviar(index,"/ajuda pontos, banco, mercado, joias, recompensa, participar, reset ou treino")
        end
        return
    end
    if nome=="/pontos" and pedido~="" then
        local qtd=#pedido<=5 and pedido:match("^%d+$") and tonumber(pedido)
        if not qtd or qtd<1 or qtd>65000 then return enviar(index,"Use /pontos ou /pontos 1000") end
        local p=GetUser(index)
        if not p then return end
        local valor=custoBase+custoPonto*qtd
        enviar(index,string.format("Previsao para um atributo: %d pontos por %d Zen.",qtd,valor))
        enviar(index,string.format("Faltam %d pontos e %d Zen. Limite por atributo: 65000.",
            math.max(0,qtd-numero(p.LevelUpPoint)),math.max(0,valor-numero(p.Money))))
        return
    end
    if arg ~= nil and tostring(arg):find("%S") then
        enviar(index, "Use apenas " .. nome)
        return
    end
    if nome == "/ajuda" then
        enviar(index, "Consultas: /status /pontos /zen /resetinfo /vip")
        enviar(index, "/online /rates /drop /chaos /eventos /boss")
        enviar(index, "/gp /ranking /treino auto | /ajuda pontos ou /ajuda temas")
        enviar(index, "/joias /banco /bau /mercado /recompensa /participar")
        enviar(index, "/autostat 2 3 1 4 0 e /pkclear mostram o preco antes de confirmar.")
        enviar(index, "/participar desafio | /joias espaco | /treino medir")
        return
    elseif nome == "/joias" then
        return consultarJoias(index)
    elseif nome == "/mercado" then
        for _,texto in ipairs(dicas.mercado) do enviar(index,texto) end
        return
    elseif nome == "/recompensa" then
        if erroArena or not presentes[index] then
            enviar(index,"Contagem da Arena indisponivel nesta sessao.")
        else
            enviar(index,string.format("Arena | %d abates nesta sessao | Meta de treino %d",abates[index],metaArena))
            enviar(index,"Contagem de treino sem premio. Zera ao sair ou trocar de mundo.")
        end
        enviar(index,dicas.recompensa[2])
        return
    elseif nome == "/ranking" then
        enviar(index, "No Portal MU, abra Rankings e escolha modalidade, periodo e classe.")
        return
    elseif nome == "/treino" then
        enviar(index, "Arena: nivel 50, 10000 Zen. Grupo de Ghost em X 67, Y 76.")
        enviar(index, "Use /move Arena. Para outro spot use /treino auto ou /treino Arena 2.")
        return
    elseif nome == "/online" then
        enviar(index, string.format("Personagens neste mundo desde a carga do modulo: %d", total))
        return
    end
    local p = GetUser(index)
    if not p then return end
    if nome == "/gp" then
        local al = numero(p.AccountLevel)
        local gp = valoresGP[al]
        if not gp then error("faixa ausente") end
        enviar(index, string.format("AL%d | %d GP por ciclo nativo. Sem GP no farm e loja offline.",al,gp))
        enviar(index, "Consulte o saldo em Minha conta no Portal MU.")
    elseif nome == "/rates" or nome == "/drop" or nome == "/chaos" then
        local al = numero(p.AccountLevel)
        local dados = campos[al]
        if not dados then error("faixa ausente") end
        if nome == "/rates" then
            enviar(index,string.format("AL%d | XP normal %d | Master %d | Evento %d | Quest %d",al,dados[1],dados[2],dados[3],dados[4]))
        elseif nome == "/drop" then
            enviar(index,string.format("AL%d | Indices de drop: itens %d, Zen %d. Nao sao porcentagens.",al,dados[5],dados[6]))
        else
            enviar(index,string.format("AL%d | Melhoria de item: bases 1 a 6, com ajuste da faixa",al))
            enviar(index,table.concat(dados," / ",7,12))
        end
    elseif nome == "/zen" then
        enviar(index, string.format("Mochila: %d Zen", numero(p.Money)))
    elseif nome == "/banco" or nome == "/bau" then
        enviar(index, string.format("Mochila: %d Zen | %d Ruud",numero(p.Money),numero(p.RuudMoney)))
        if p.LoadWarehouse==1 and p.WarehouseLock==0 then
            enviar(index,string.format("Bau %d carregado | %d Zen",numero(p.WarehouseNumber),numero(p.WarehouseMoney)))
        else
            enviar(index,"Abra e desbloqueie o bau no jogo ou consulte Baus e lojas no portal.")
        end
    elseif nome == "/pontos" then
        enviar(index, string.format("Pontos livres: %d", numero(p.LevelUpPoint)))
    elseif nome == "/vip" then
        local al = numero(p.AccountLevel)
        local plano = faixas[al]
        if not plano then error("faixa ausente") end
        enviar(index, string.format("Plano %s (AL%d) | Baus: %d | Farm offline: %d h",plano[1],al,plano[2],plano[3]))
        if al == 2 or al == 3 then
            local data = p.AccountExpireDate
            if type(data) == "string" and #data >= 8 and #data <= 24 and data:match("^[%d ./:%-]+$") then
                enviar(index,"Validade registrada: " .. data)
            else
                enviar(index,"Consulte o vencimento no painel da sua conta.")
            end
        end
    elseif nome == "/status" then
        local nivel, avancado = numero(p.Level), numero(p.MasterLevel)
        enviar(index, string.format("Nivel %d + %d = %d | Resets: %d", nivel, avancado, nivel+avancado, numero(p.Reset)))
    elseif nome == "/resetinfo" then
        local feitos = numero(p.Reset)
        if feitos >= 2147483647 then
            enviar(index, "Previsao indisponivel para este contador.")
            return
        end
        local prox = feitos+1
        local normal, avancado, saldo = numero(p.Level), numero(p.MasterLevel), numero(p.Money)
        if normal > meta or avancado > meta or saldo > 4294967295 then error("dados invalidos") end
        local faltam = math.max(0,meta-normal-avancado)
        for _, faixa in ipairs(custos) do
            if prox >= faixa[1] and prox <= faixa[2] then
                enviar(index, string.format("Previsao Hard: reset %d no nivel %d por %d Zen", prox, meta, faixa[3]))
                enviar(index, string.format("Faltam %d niveis e %d Zen da mochila.", faltam, math.max(0,faixa[3]-saldo)))
                if prox <= math.floor(2147483647/pontosPorReset) then
                    enviar(index, string.format("Pontos de reset projetados: %d (%d por reset).", prox*pontosPorReset, pontosPorReset))
                else
                    enviar(index, "Pontos projetados fora do limite de calculo.")
                end
                enviar(index, "Agende no portal em Central Hard > Reset. Exige validacao e 2 min desconectado.")
                return
            end
        end
        enviar(index, "Previsao indisponivel para este contador.")
    end
end
-- Duas grafias para cada atributo. O comando e consumido mesmo se houver falha.
-- Usa a mesma sessao do GS, sem conexao SQL, sem tocar em inventarios ou arvores.
local function registrarResultado(pos, motivo)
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
    end
    local agora = GetTickCount()
    if ultimaAcao[index] and (agora-ultimaAcao[index]) % 4294967296 < 1000 then return informar("intervalo","Aguarde 1 segundo para distribuir novamente.") end
    ultimaAcao[index] = agora
    local raw = type(arg)=="string" and #arg<=32 and arg:match("^%s*(%d+)%s*$")
    if not raw and type(arg)=="string" and #arg<=32 then
        local cmd,value=arg:match("^%s*(/%a+)%s+(%d+)%s*$")
        if cmd and (cmd:lower()==anteriores[pos] or cmd:lower()==curtos[pos]) then raw=value end
    end
    local n = raw and #raw<=5 and tonumber(raw)
    if not n or n<1 or n>65000 then
        return informar("formato","Use "..curtos[pos].." ou "..anteriores[pos].." e uma quantidade inteira de 1 a 65000.")
    end
    if not gObjIsConnectedGP(index) then return informar("conexao","Aguarde a conexao do personagem.") end
    local p = GetUser(index)
    if not p or p.Live~=1 or p.Teleport~=0 or p.DieRegen~=0 or p.MapServerMoveQuit~=0 or p.MapServerMoveRequest~=0 then
        return informar("movimento","Aguarde o personagem ficar ativo e terminar a troca de mapa.")
    end
    local classe, al = numero(p.Class), numero(p.AccountLevel)
    if classe>14 or not faixas[al] then return enviar(index,"Classe ou faixa indisponivel.") end
    if pos==5 and classe~=4 then return enviar(index,"Comando e exclusivo do Dark Lord.") end
    local campo = atributos[pos]
    local antes, livres, zen = numero(p[campo]), numero(p.LevelUpPoint), numero(p.Money)
    if n>livres then return informar("pontos",string.format("Pontos livres insuficientes. Voce tem %d e pediu %d.",livres,n)) end
    if n>65000-antes then return informar("limite","O limite por atributo e 65000.") end
    local taxa = custoBase + custoPonto*n
    if taxa<1 or taxa>2147483647 or zen>2147483647 then error("saldo fora do limite") end
    if taxa>zen then return informar("zen",string.format("Zen insuficiente. Custo: %d Zen. Saldo: %d.",taxa,zen)) end
    local function sincronizar()
        if UserCalcAttribute(index)~=true then error("recalculo") end
        if UserInfoSend(index)~=true then error("sincronizacao") end
    end
    -- Nenhum yield. Confirma os tres campos antes de liberar a chamada.
    local ok = pcall(function()
        p[campo]=antes+n
        p.LevelUpPoint=livres-n
        if p[campo]~=antes+n or p.LevelUpPoint~=livres-n then error("atributos") end
        if not gObjCharacterReduceZen(p,taxa) or p.Money~=zen-taxa then error("debito") end
        sincronizar()
        if p[campo]~=antes+n or p.LevelUpPoint~=livres-n or p.Money~=zen-taxa then error("divergencia") end
    end)
    if not ok then
        pcall(function() if p[campo]~=antes then p[campo]=antes end end)
        pcall(function() if p.LevelUpPoint~=livres then p.LevelUpPoint=livres end end)
        pcall(function() if p.Money~=zen then gObjCharacterSetZen(p,zen) end end)
        pcall(sincronizar)
        local restaurado = p[campo]==antes and p.LevelUpPoint==livres and p.Money==zen
        if not restaurado then
            distribuindo[index]="bloqueado"
            pcall(LogAdd,1,"MU B9 - Conferir recuperacao de atributos")
            return enviar(index,"Alteracao bloqueada. Avise o administrador para conferir seus pontos e Zen.")
        end
        return informar("revertido","Operacao cancelada. Seus pontos e Zen foram preservados.")
    end
    registrarResultado(pos,"aplicado")
    local labels={"Forca","Agilidade","Vitalidade","Energia","Comando"}
    pcall(enviar,index,string.format("%s +%d = %d | %d Zen | %d pontos livres",labels[pos],n,antes+n,taxa,livres-n))
end
local function onCommand(index, code, arg)
    if code==8 or (code==98 and type(arg)=="string" and string.lower(arg):match("^%s*confirmar%s*$")) then
        if not pcall(servico,index,code,arg) then pcall(enviar,index,"Servico indisponivel no momento.") end
        return 1
    end
    if code==12 or code==23 or code==65 then
        if code==12 and type(arg)=="string" and arg:lower():match("^%s*auto%s*$") then
            pcall(consultar,index,"/autoreset","")
            return 1
        end
        pcall(enviar,index,"Reset gratuito desligado. Agende em Central Hard > Reset no portal.")
        if code==12 then
            pcall(function()
                local ja=ultimo[index]
                consultar(index,"/resetinfo","")
                if ultimo[index]==ja then return end
                local p=GetUser(index)
                if p.LoadMasterLevel~=1 then return enviar(index,"Dados Master ainda sem confirmacao.") end
                if not ativoAgora(index,p) then return enviar(index,"Finalize a troca, a loja ou o modo offline antes de prosseguir.") end
                local m,e=CheckMasterLevel(p),CheckEnhanceLevel(p)
                if type(m)=="boolean" and type(e)=="boolean" then
                    enviar(index,"Etapas da ficha | Master: "..(m and "sim" or "nao").." | Enhance: "..(e and "sim" or "nao"))
                end
            end)
        end
        return 1
    end
    local pos
    if code>=3 and code<=7 then pos=code-2 elseif code>=84 and code<=88 then pos=code-83 end
    if pos then
        if distribuindo[index] then return 1 end
        registrarResultado(pos,"recebido")
        distribuindo[index]=true
        local ok=pcall(distribuir,index,pos,arg)
        if distribuindo[index]==true then distribuindo[index]=nil end
        if not ok then
            pcall(LogAdd,1,"MU B9 - Falha no comando de atributo "..curtos[pos])
            pcall(enviar,index,"Distribuicao indisponivel no momento.")
        end
        return 1
    end
    local nome = comandos[code]
    if not nome then return 0 end
    local ok = pcall(consultar, index, nome, arg)
    if not ok then pcall(enviar, index, "Consulta indisponivel no momento.") end
    -- Somente o codigo, sem nome, conta, parametros ou valores.
    local chave = (ok and "recebido" or "falha") .. " " .. nome
    if not registrados[chave] then
        registrados[chave] = true
        pcall(LogAdd,3,"MU B9 - Consulta " .. chave)
    end
    return 1
end
-- Um aviso por minuto e por personagem deste mundo. Sem disparar eventos ou premios.
local ultimoTick, ultimaJanela, falhaAgenda
local function avisar()
    local tick=GetTickCount()
    if ultimoTick and (tick-ultimoTick)%4294967296<3000 then return end
    ultimoTick=tick
    local agora, janela=brasilia()
    if not agora then
        if not falhaAgenda then
            falhaAgenda=true
            pcall(LogAdd,1,"MU B9 - Relogio local ou Lua indisponivel. Lembretes suspensos.")
        end
        return
    end
    -- Ignora o minuto de carga e deslocamentos regressivos do relogio.
    if not ultimaJanela then ultimaJanela=janela; return end
    if janela<=ultimaJanela then return end
    ultimaJanela=janela
    if total==0 then return end
    local minuto=agora.hour*60+agora.min
    local msg=avisosAgenda[(agora.wday-1)*1440+minuto]
    local desafio=desafios.aviso(agora)
    if not msg and not desafio then return end
    for index in pairs(presentes) do
        if not silencioso[index] then
            pcall(function()
                if gObjIsConnectedGP(index) then
                    if msg then enviar(index,msg) end
                    if desafio then enviar(index,desafio) end
                end
            end)
        end
    end
end
local function relogio()
    conferirBonus()
    local ok=pcall(avisar)
    if not ok and not falhaAgenda then
        falhaAgenda=true
        pcall(LogAdd,1,"MU B9 - Lembretes indisponiveis neste mundo.")
    end
end
BridgeFunctionAttach("OnTimerThread", relogio)
BridgeFunctionAttach("OnCommandManager", onCommand)
BridgeFunctionAttach("OnCharacterEntry", entrar)
BridgeFunctionAttach("OnCharacterClose", sair)
BridgeFunctionAttach("OnMonsterDie", aoAbater)
BridgeFunctionAttach("OnValidateSkillUse", observarMagia)
LogAdd(3, "MU B9 - Consultas de leitura registradas")
