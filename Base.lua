-- Base da Rota Certa: posição do jogador, o que ele já tem de voo, tempos medidos e busca por nome.
local NOME, ns = ...

ns.CEL_NOME = { [14380] = "Rut'theran Village", [14440] = "Feathermoon" }
function ns.Zona(cel)
    local z = ns.ZONAS[cel]
    return z and z[1] or ns.CEL_NOME[cel] or "?"
end

local PADRAO = { vel = 100, pedra = true, soTenho = true, escala = 100, recentes = {} }
local erros = 0
function ns.Seguro(f, ...)
    local ok, e = pcall(f, ...)
    if not ok and RotaCertaDB then
        erros = erros + 1
        if erros <= 10 then
            RotaCertaDB.erros = RotaCertaDB.erros or {}
            RotaCertaDB.erros[(erros - 1) % 10 + 1] = date("%d/%m %H:%M ") .. tostring(e)
        end
    end
    return ok
end
local function Secreto(v) return issecretvalue and issecretvalue(v) end

function ns.Iniciar()
    if ns.pronto then return end
    ns.pronto = true
    RotaCertaDB = RotaCertaDB or {}
    RotaCertaChar = RotaCertaChar or {}
    for k, v in pairs(PADRAO) do
        if RotaCertaDB[k] == nil then RotaCertaDB[k] = type(v) == "table" and {} or v end
    end
    local c = RotaCertaChar
    c.voos = c.voos or {}
    if not c.vel then -- primeira vez: palpite pelo nível; depois aprende sozinho quando você monta
        local n = UnitLevel("player") or 1
        c.vel = n >= 40 and 160 or 100
    end
    ns.lado = UnitFactionGroup("player") == "Horde" and "H" or "A"
end

------------------------------------------------------------------ voos que o personagem tem
-- No mestre de voo o jogo diz quais destinos estão liberados: guardamos isso por personagem.
function ns.LerMestre()
    if not (GetTaxiMapID and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes) then return end
    local mapa = GetTaxiMapID()
    local lista = mapa and C_TaxiMap.GetAllTaxiNodes(mapa)
    if type(lista) ~= "table" or #lista == 0 then return end
    local E = Enum.FlightPathState
    local mudou = false
    for _, n in ipairs(lista) do
        if ns.MESTRES[n.nodeID] then
            local tem = n.state == E.Current or n.state == E.Reachable
            if RotaCertaChar.voos[n.nodeID] ~= tem then RotaCertaChar.voos[n.nodeID] = tem; mudou = true end
        end
    end
    RotaCertaChar.leuMestre = true
    if mudou then ns.sujo = true end
end

-- O mapa do mundo também informa os pontos não descobertos (usado só enquanto o mestre de voo não disse nada)
local function LerMapa()
    local achou, nao = {}, 0
    if not (C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return end
    local descobertos = 0
    for _, m in ipairs({ 1414, 1415 }) do
        local ok, l = pcall(C_TaxiMap.GetTaxiNodesForMap, m)
        if ok and type(l) == "table" then
            for _, n in ipairs(l) do
                if ns.MESTRES[n.nodeID] then
                    achou[n.nodeID] = not n.isUndiscovered
                    if n.isUndiscovered then nao = nao + 1 else descobertos = descobertos + 1 end
                end
            end
        end
    end
    if descobertos > 0 and nao > 0 then return achou end -- tudo igual = informação que não serve
end

function ns.TemVoo(id)
    local v = RotaCertaChar.voos[id]
    if v ~= nil then return v end
    if ns.doMapa and ns.doMapa[id] ~= nil then return ns.doMapa[id] end
    return nil -- não sei
end

-- Tempos que o OneForAll mediu nos seus voos ("Nome de saída>Nome de chegada")
local function Medido(de, para)
    local t = type(OneForAllDB) == "table" and OneForAllDB.flightTimes
    if type(t) ~= "table" then return nil end
    local v = t[ns.MESTRES[de][2] .. ">" .. ns.MESTRES[para][2]]
    if type(v) == "number" and v > 5 and v < 3600 then return v end
end
local function Fator()
    local f = type(OneForAllDB) == "table" and OneForAllDB.flightFactor
    if type(f) == "number" and f > 0.6 and f < 1.6 then return f end
    return 1
end

function ns.Remontar()
    ns.doMapa = LerMapa()
    local so = RotaCertaDB.soTenho
    ns.Motor.Preparar(ns.lado, function(id) return not so or ns.TemVoo(id) ~= false end, Medido, Fator())
    ns.sujo = false
end

------------------------------------------------------------------ onde estou
local APELIDO = { [2665] = 2521 }
function ns.Celula(mapa, x, y)
    if mapa == 1438 and x < 8950 then return 14380 end
    if mapa == 1444 and y > 2950 and x > -4700 then return 14440 end
    return mapa
end
function ns.MapaConhecido(mapa)
    for _ = 1, 8 do
        if not mapa or mapa == 0 then return nil end
        mapa = APELIDO[mapa] or mapa
        if ns.ZONAS[mapa] then return mapa end
        local info = C_Map.GetMapInfo(mapa)
        mapa = info and info.parentMapID
    end
end
-- zona pelo retângulo do mapa, quando o jogo não responde
function ns.ZonaDoPonto(cont, x, y)
    local melhor, area
    for id, z in pairs(ns.ZONAS) do
        if z[2] == cont and x >= z[3] and x <= z[5] and y >= z[4] and y <= z[6] then
            local a = (z[5] - z[3]) * (z[6] - z[4])
            if not area or a < area then melhor, area = id, a end
        end
    end
    return melhor
end
function ns.OndeEstou()
    if IsInInstance and IsInInstance() then return nil, "Você está dentro de uma masmorra. Escolha a saída no mapa." end
    local mapa = ns.MapaConhecido(C_Map.GetBestMapForUnit("player"))
    local x, y, _, cont = UnitPosition("player")
    if (not x or Secreto(x) or Secreto(cont)) and mapa then -- reserva: a posição dentro do mapa da zona
        local z, p = ns.ZONAS[mapa], C_Map.GetPlayerMapPosition(mapa, "player")
        x = nil
        if p and not Secreto(p.x) then cont, x, y = z[2], z[5] - p.y * (z[5] - z[3]), z[6] - p.x * (z[6] - z[4]) end
    end
    if not x or Secreto(x) or Secreto(cont) then return nil, "O jogo não informou onde você está. Escolha a saída no mapa." end
    mapa = mapa or ns.ZonaDoPonto(cont, x, y)
    if not mapa or ns.ZONAS[mapa][2] ~= cont then return nil, "Este lugar não está no mapa. Escolha a saída no mapa." end
    return { nome = "Onde estou (" .. ns.Zona(mapa) .. ")", cont = cont, x = x, y = y, cel = ns.Celula(mapa, x, y), mapa = mapa, eu = true }
end

-- velocidade no chão: aprende com a montaria (só é lida com a janela aberta)
function ns.LerVelocidade()
    if not (IsMounted and IsMounted()) or (UnitOnTaxi and UnitOnTaxi("player")) then return end
    local _, corre = GetUnitSpeed("player")
    if type(corre) ~= "number" or Secreto(corre) then return end
    local v = math.floor(corre / 7 * 100 + 0.5)
    if v >= 120 and v <= 260 and v ~= RotaCertaChar.vel and not RotaCertaChar.velFixa then
        RotaCertaChar.vel = v
        return true
    end
end

------------------------------------------------------------------ Hearthstone
function ns.Pedra()
    if not RotaCertaDB.pedra then return nil end
    local onde = GetBindLocation and GetBindLocation()
    if type(onde) ~= "string" or onde == "" then return nil end
    if C_Item.GetItemCount(6948) < 1 then return nil end
    local ini, dura = C_Item.GetItemCooldown(6948)
    if Secreto(ini) then return nil end
    if ini and dura and dura > 2 and ini + dura - GetTime() > 0 then return nil, onde, ini + dura - GetTime() end
    local e = ns.ESTALAGENS[onde]
    if e then return { nome = onde, cont = e[1], x = e[2], y = e[3], cel = e[4] }, onde end
    local g = RotaCertaChar.casa
    if g and g.nome == onde then return g, onde end
    return nil, onde, nil, true -- não sei onde fica
end
-- ao prender a Hearthstone numa estalagem, guarda o lugar exato
function ns.GuardarCasa()
    local onde = GetBindLocation and GetBindLocation()
    local eu = ns.OndeEstou()
    if onde and eu then RotaCertaChar.casa = { nome = onde, cont = eu.cont, x = eu.x, y = eu.y, cel = eu.cel } end
end

------------------------------------------------------------------ busca por nome
local TROCA = { ["á"] = "a", ["à"] = "a", ["ã"] = "a", ["â"] = "a", ["é"] = "e", ["ê"] = "e", ["í"] = "i", ["ó"] = "o", ["ô"] = "o", ["õ"] = "o", ["ú"] = "u", ["ç"] = "c" }
local function Limpar(s)
    s = s:lower():gsub("[\195][\128-\191]", TROCA)
    return (s:gsub("['’%-%.,:]", ""))
end
ns.Limpar = Limpar
local OUTROS = { -- nomes em português
    ["Stormwind"] = "ventobravo", ["Ironforge"] = "altaforja", ["Undercity"] = "cidade baixa", ["Thunder Bluff"] = "penhasco do trovao",
    ["Booty Bay"] = "angra do butim", ["Ratchet"] = "vila catraca", ["Stranglethorn Vale"] = "selva do espinhaco",
}
local indice
function ns.Indice()
    if indice then return indice end
    indice = {}
    local function Por(nome, tipo, d)
        d.nome, d.tipo = nome, tipo
        d.busca = Limpar(nome) .. " " .. (OUTROS[nome] or "")
        indice[#indice + 1] = d
        return d
    end
    local porZona = {}
    for id, m in pairs(ns.MESTRES) do
        if m[3]:find(ns.lado, 1, true) then
            local d = Por(m[1], "voo", { cont = m[4], x = m[5], y = m[6], cel = m[7], mapa = m[8], sub = ns.ZONAS[m[8]][1] })
            d.busca = d.busca .. " " .. Limpar(m[2])
            d.mestre = id
            porZona[m[8]] = porZona[m[8]] or d
        end
    end
    local docas = {}
    for rota, t in pairs(ns.TRANSPORTES) do
        if t.tipo ~= "bonde" and t.lado:find(ns.lado, 1, true) then
            for k, p in ipairs(t) do
                local prox = t[k % #t + 1][1]
                local d = docas[p[1]]
                if not d then
                    d = Por(p[1], t.tipo, { cont = p[2], x = p[3], y = p[4], cel = p[5], mapa = p[6], destinos = {} })
                    docas[p[1]] = d
                end
                d.destinos[#d.destinos + 1] = prox
            end
        end
    end
    for _, d in pairs(docas) do d.sub = (d.tipo == "barco" and "Porto: barco p/ " or "Zepelim p/ ") .. table.concat(d.destinos, ", ") end
    for _, m in ipairs(ns.MASMORRAS) do
        Por(m[1], "masmorra", { cont = m[2], x = m[3], y = m[4], cel = m[5], mapa = m[6], sub = "Masmorra, " .. ns.ZONAS[m[6]][1] })
    end
    for id, z in pairs(ns.ZONAS) do
        if z[2] == 0 or z[2] == 1 or z[2] == 2991 then
            local v = porZona[id]
            if v then Por(z[1], "zona", { cont = v.cont, x = v.x, y = v.y, cel = v.cel, mapa = id, sub = "Zona, chegando em " .. v.nome })
            else
                local x, y = (z[3] + z[5]) / 2, (z[4] + z[6]) / 2
                Por(z[1], "zona", { cont = z[2], x = x, y = y, cel = ns.Celula(id, x, y), mapa = id, sub = "Zona, até o meio dela" })
            end
        end
    end
    local peso = { voo = 1, barco = 2, zepelim = 2, zona = 3, masmorra = 4 }
    table.sort(indice, function(a, b)
        if peso[a.tipo] ~= peso[b.tipo] then return peso[a.tipo] < peso[b.tipo] end
        return a.nome < b.nome
    end)
    return indice
end
function ns.Procurar(texto, max)
    local q = Limpar(texto)
    local r, meio = {}, {}
    if q == "" then return r end
    for _, d in ipairs(ns.Indice()) do
        local p = d.busca:find(q, 1, true)
        if p == 1 then r[#r + 1] = d elseif p then meio[#meio + 1] = d end
    end
    for _, d in ipairs(meio) do r[#r + 1] = d end
    while #r > max do r[#r] = nil end
    return r
end

------------------------------------------------------------------ eventos (poucos e raros)
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "TAXIMAP_OPENED", "HEARTHSTONE_BOUND" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
    ns.Seguro(function()
        if e == "PLAYER_LOGIN" then ns.Iniciar(); ns.CriarBotao()
        elseif e == "TAXIMAP_OPENED" then ns.Iniciar(); C_Timer.After(0.3, function() ns.Seguro(ns.LerMestre) end)
        elseif e == "HEARTHSTONE_BOUND" then ns.Iniciar(); C_Timer.After(1, function() ns.Seguro(ns.GuardarCasa) end) end
    end)
end)
