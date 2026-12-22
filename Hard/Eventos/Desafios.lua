-- B9DESAFIOS @DIGEST@
-- Inserido em B9Consultas pelo gerador. Nenhum acesso ao inventario ou a moedas.
local desafios = (function()
    local inicio,duracao,codigo,ativo=@MINUTO@,@DURACAO@,@GS@,@ATIVO@
    local titulos={"Quiz","Calculo","Palavra embaralhada"}
    local banco={
        {"Qual o nivel total maximo do Hard?","1700"},
        {"Qual mapa de neve comeca com D?","devias"},
        {"Qual joia da maquina de Noria comeca com C e termina com S?","chaos"},
        {"Qual a moeda usada no comando /move?","zen"},
        {"Qual cidade inicial comeca com L e termina com a letra A?","lorencia"},
        {"Qual e o numero do mapa da Arena?","6"},
        {"Qual plano acima de Ouro da 320x de XP?","diamante"},
        {"Que mapa aquatico comeca com A e termina com S?","atlans"},
        {"Qual joia em ingles comeca com S, termina com L e tem quatro letras?","soul"},
        {"Complete o nome do evento Blood ...","castle"},
        {"Que cidade das elfas comeca com N?","noria"},
        {"Quanto vale o multiplicador de XP Free? Envie apenas o numero.","10"},
        {"Complete o nome do evento Devil ...","square"}
    }
    local palavras={"lorencia","devias","noria","atlans","icarus","tarkan","arena","chaos","kundun","diamante","kalima","dungeon","medusa","gremory","devil","soul","bless"}
    local function enunciado(tipo,semente)
        if tipo==1 then
            local dados=banco[semente%#banco+1]
            return dados[1],dados[2]
        elseif tipo==2 then
            local a=2+semente%13
            local b=2+math.floor(semente/7)%16
            local c=1+math.floor(semente/17)%40
            return string.format("(%d x %d) + %d = ?",a,b,c),tostring(a*b+c)
        end
        local palavra=palavras[semente%#palavras+1]
        local letras={}
        for i=1,#palavra do letras[i]=palavra:sub(i,i) end
        local v=semente
        for i=#letras,2,-1 do
            v=(v*197+31)%65521
            local j=1+v%i
            letras[i],letras[j]=letras[j],letras[i]
        end
        if table.concat(letras)==palavra then letras[1],letras[2]=letras[2],letras[1] end
        return "Ordene as letras: "..string.upper(table.concat(letras," ")),palavra
    end
    local function mundoCorreto()
        if not ativo then return false end
        local f=io.open("DATA/GameServerInfo - Common.dat","rb")
        if not f then return false end
        local texto=f:read("*a")
        f:close()
        return texto and tonumber(("\n"..texto):match("\n[ \t]*ServerCode[ \t]*=[ \t]*(%d+)[ \t]*[\r\n]"))==codigo
    end
    local ok,normal=pcall(mundoCorreto)
    normal=ok and normal
    local function rodada(t)
        if not normal or not t or t.min<inicio or t.min>=inicio+duracao then return nil end
        local tipo=t.hour%3+1
        local chave=string.format("%04d%02d%02d%02d",t.year,t.month,t.day,t.hour)
        local pergunta,resposta=enunciado(tipo,(t.year*366+t.yday)*24+t.hour)
        return {id=chave,pergunta=pergunta,resposta=resposta,nome=titulos[tipo],
            caminho="../../Hard/Dados/Desafios/"..chave..".txt"}
    end
    local function ler(f,r)
        local tamanho=f:seek("end")
        if not tamanho or tamanho>65536 or not f:seek("set",0) then return nil end
        local txt=f:read("*a")
        if not txt or #txt~=tamanho or (#txt>0 and txt:sub(-1)~="\n") then return nil end
        local respostas,ganhou={},false
        for linha in txt:gmatch("([^\n]*)\n") do
            local hora,a,c,s=linha:match("^R1|(%d+)|([1-9]%d*)|([1-9]%d*)|([01])|fim$")
            if hora~=r.id or #a>16 or #c>16 or respostas[a] or ganhou then return nil end
            respostas[a]=s
            ganhou=s=="1"
        end
        return respostas,ganhou
    end
    local function registrar(r,a,c,resultado)
        local f=io.open(r.caminho,"a+b")
        if not f then return "falha" end
        local salvo,estado=pcall(function()
            local respostas,encerrado=ler(f,r)
            if not respostas then return "falha" end
            if respostas[a] then return respostas[a]=="1" and "venceu" or "repetido" end
            if encerrado then return "encerrado" end
            if not resultado then return "aberto" end
            local linha="R1|"..r.id.."|"..a.."|"..c.."|"..resultado.."|fim\n"
            local finais=f:seek("end")
            if not finais or finais+#linha>65536 or not f:write(linha) or not f:flush() then return "falha" end
            local conferido=ler(f,r)
            if not conferido or conferido[a]~=resultado then return "falha" end
            return resultado=="1" and "campeao" or "errou"
        end)
        if not f:close() or not salvo then return "falha" end
        return estado
    end
    local mensagens={
        falha="Registro indisponivel. Confira seu historico no portal.",
        repetido="Sua conta ja respondeu nesta rodada. Aguarde a proxima hora.",
        venceu="Sua conta venceu esta rodada. Confira sua medalha no portal.",
        encerrado="Ja temos um vencedor. A proxima rodada comeca na hora seguinte.",
        campeao="Resposta correta! Sua conta ganhou uma medalha. Veja Desafios no portal.",
        errou="Resposta incorreta. Uma tentativa por conta. Tente na proxima hora."
    }
    local function comando(index,pedido)
        if not normal then return enviar(index,"Desafios disponiveis apenas no mundo normal com o modulo ativo.") end
        local t=brasilia()
        if not t then return enviar(index,"Relogio indisponivel. Confira a agenda no portal.") end
        local r=rodada(t)
        if not r then
            local hora=(t.hour+(t.min<inicio and 0 or 1))%24
            return enviar(index,string.format("%s as %02d:%02d. Use /participar desafio nesse horario.",titulos[hora%3+1],hora,inicio))
        end
        local p=GetUser(index)
        if not p or not gObjIsConnectedGP(index) or p.Type~=1 or p.Live~=1 or p.AttackCustomOffline~=0 or p.PShopCustomOffline~=0 then
            return enviar(index,"Participe com um personagem conectado e vivo.")
        end
        local a,c=numero(p.AccountIndex),numero(p.CharacterIndex)
        if a<1 or c<1 or a>9007199254740991 or c>9007199254740991 then return enviar(index,mensagens.falha) end
        local resp=pedido:match("^resposta%s+([a-z0-9]+)$")
        if pedido~="desafio" and (not resp or #resp>16) then return enviar(index,"Use /participar resposta seguido de uma palavra ou numero.") end
        local estado=registrar(r,string.format("%d",a),string.format("%d",c),resp and (resp==r.resposta and "1" or "0"))
        if estado=="aberto" then
            enviar(index,r.nome.." | "..r.pergunta)
            return enviar(index,"Use /participar resposta SEUVALOR. Uma tentativa por conta. Premio: medalha no portal.")
        end
        enviar(index,mensagens[estado])
        if estado=="campeao" then
            pcall(LogAdd,3,"MU B9 - Desafio concluido "..r.id)
            for outro in pairs(presentes) do
                if outro~=index and not silencioso[outro] then
                    pcall(function() if gObjIsConnectedGP(outro) then enviar(outro,r.nome.." encerrado com um vencedor!") end end)
                end
            end
        end
    end
    local function aviso(t)
        local r=rodada(t)
        if r and t.min==inicio then
            pcall(LogAdd,3,"MU B9 - Desafio aberto "..r.id)
            return r.nome.." | "..r.pergunta.." /participar resposta VALOR"
        end
    end
    if normal then pcall(LogAdd,3,"MU B9 - Desafios ativos no mundo normal") end
    return {comando=comando,aviso=aviso}
end)()
