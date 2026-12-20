-- Motor da Rota Certa: descobre o caminho de menor tempo entre dois pontos.
-- Só roda quando a janela pede. Nada aqui ouve eventos nem roda sozinho.
local _, ns = ...
local M = {}
ns.Motor = M

local VEL_VOO = 30          -- jardas por segundo do grifo (a mesma base do OneForAll)
local EMBARQUE = 8          -- falar com o mestre de voo, decolar e pousar
local PEDRA = 18            -- 10 s de uso da Hearthstone + tela de carregamento
local FOLGA = 4             -- segundos de sobra para considerar que deu para subir no barco
local DESVIO = 1.25         -- no chão ninguém anda em linha reta
local VOLTA = 4294967.296   -- o relógio dos barcos recomeça a cada 49,7 dias (2^32 ms)
local sqrt, floor, huge = math.sqrt, math.floor, math.huge
M.VEL_VOO, M.EMBARQUE = VEL_VOO, EMBARQUE

local nos, porCel, arestas, voo
local numFixos = 0

local function Dist(a, b)
    local dx, dy = a.x - b.x, a.y - b.y
    return sqrt(dx * dx + dy * dy)
end
M.Dist = Dist

local function Novo(n)
    nos[#nos + 1] = n
    n.i = #nos
    local c = porCel[n.cel]
    if not c then c = {}; porCel[n.cel] = c end
    c[#c + 1] = n.i
    arestas[n.i] = {}
    return n
end

-- Tempo entre todos os mestres de voo que o personagem conhece, com escalas sem pousar.
-- Usa o tempo medido pelo OneForAll quando existe; senão, o comprimento do voo.
local function MontarVoos(conhece, medido, fator)
    voo = {}
    local ids = {}
    for _, n in ipairs(nos) do
        if n.mestre and conhece(n.mestre) then ids[#ids + 1] = n end
    end
    local porId = {}
    for _, n in ipairs(ids) do porId[n.mestre] = n end
    for _, o in ipairs(ids) do
        local d, ant, feito = { [o.mestre] = 0 }, {}, {}
        while true do
            local u, du = nil, huge
            for id, v in pairs(d) do if not feito[id] and v < du then u, du = id, v end end
            if not u then break end
            feito[u] = true
            for v, jardas in pairs(ns.VOOS[u] or {}) do
                if porId[v] then
                    local t = du + jardas
                    if t < (d[v] or huge) then d[v] = t; ant[v] = u end
                end
            end
        end
        local saidas = {}
        for id, jardas in pairs(d) do
            if id ~= o.mestre then
                local via, p = {}, ant[id]
                while p and p ~= o.mestre do table.insert(via, 1, p); p = ant[p] end
                local real = medido and medido(o.mestre, id)
                saidas[#saidas + 1] = { para = porId[id].i, seg = (real or (jardas / VEL_VOO * fator)) + EMBARQUE, via = via, medido = real and true or nil }
            end
        end
        voo[o.i] = saidas
    end
end

-- lado: "A" ou "H"; conhece(id) diz se o voo está liberado; medido(de, para) devolve segundos ou nil
function M.Preparar(lado, conhece, medido, fator)
    nos, porCel, arestas = {}, {}, {}
    for id, m in pairs(ns.MESTRES) do
        if m[3]:find(lado, 1, true) then
            Novo({ nome = m[1], cont = m[4], x = m[5], y = m[6], cel = m[7], mapa = m[8], mestre = id })
        end
    end
    for rota, t in pairs(ns.TRANSPORTES) do
        if t.lado:find(lado, 1, true) then
            local paradas = {}
            for k, d in ipairs(t) do
                paradas[k] = Novo({ nome = d[1], cont = d[2], x = d[3], y = d[4], cel = d[5], mapa = d[6], rota = rota, parada = k })
            end
            for k, a in ipairs(paradas) do
                local b = paradas[k % #paradas + 1]
                arestas[a.i][1] = { para = b.i, rota = rota, grupo = t.tipo == "bonde" and "bonde" or rota, parte = t[k][8], viaja = (t[b.parada][7] - t[k][8]) % t.periodo,
                    parado = (t[k][8] - t[k][7]) % t.periodo, periodo = t.periodo }
            end
        end
    end
    for _, p in ipairs(ns.PASSAGENS) do
        local za, zb = ns.Zona(p[1]), ns.Zona(p[4])
        local a = Novo({ nome = zb, cont = p[7], x = p[2], y = p[3], cel = p[1], passagem = true })
        local b = Novo({ nome = za, cont = p[7], x = p[5], y = p[6], cel = p[4], passagem = true })
        local d = Dist(a, b)
        table.insert(arestas[a.i], { para = b.i, jardas = d, fixo = p[8], zona = zb })
        table.insert(arestas[b.i], { para = a.i, jardas = d, fixo = p[8], zona = za })
    end
    numFixos = #nos
    MontarVoos(conhece, medido, fator or 1)
end

-- fila de prioridade simples
local function Subir(f, n)
    local i = #f + 1
    f[i] = n
    while i > 1 do
        local p = floor(i / 2)
        if f[p][1] <= n[1] then break end
        f[i] = f[p]; i = p
    end
    f[i] = n
end
local function Tirar(f)
    local topo, n = f[1], #f
    local x = f[n]
    f[n] = nil
    n = n - 1
    if n > 0 then
        local i = 1
        while true do
            local c = i * 2
            if c > n then break end
            if c < n and f[c + 1][1] < f[c][1] then c = c + 1 end
            if f[c][1] >= x[1] then break end
            f[i] = f[c]; i = c
        end
        f[i] = x
    end
    return topo
end

-- Quanto falta para o barco sair de uma parada, se eu chegar lá no instante "quando" (relógio do servidor)
function M.Espera(e, quando)
    local s = quando - floor((quando - 1) / VOLTA) * VOLTA
    local falta = (e.parte - s % e.periodo) % e.periodo
    if falta < FOLGA then falta = falta + e.periodo end
    return falta
end

-- de, ate: { nome, cont, x, y, cel }
-- op: vel (jardas/s no chão), agora (relógio do servidor, ou nil = planejamento, usa a espera média),
--     semBarco, semVoo, proibe (uma rota de transporte), pedra ({ nome, cont, x, y, cel })
function M.Buscar(de, ate, op)
    local ini = { nome = de.nome, cont = de.cont, x = de.x, y = de.y, cel = de.cel, i = numFixos + 1 }
    local fim = { nome = ate.nome, cont = ate.cont, x = ate.x, y = ate.y, cel = ate.cel, mapa = ate.mapa, i = numFixos + 2 }
    local pedra = op.pedra and { nome = op.pedra.nome, cont = op.pedra.cont, x = op.pedra.x, y = op.pedra.y, cel = op.pedra.cel, i = numFixos + 3 }
    local extra = { [ini.i] = ini, [fim.i] = fim }
    if pedra then extra[pedra.i] = pedra end
    local vel = op.vel
    local t, ant, feito, fila = { [ini.i] = 0 }, {}, {}, {}
    Subir(fila, { 0, ini.i })

    while #fila > 0 do
        local item = Tirar(fila)
        local u = item[2]
        if u == fim.i then break end
        if not feito[u] then
            feito[u] = true
            local n = nos[u] or extra[u]
            local tu = t[u]
            local function Tentar(v, seg, modo, e, espera)
                local novo = tu + seg
                if novo < (t[v] or huge) then
                    t[v] = novo
                    ant[v] = { u, modo, seg, e, espera }
                    Subir(fila, { novo, v })
                end
            end
            -- a pé ou montado, dentro da mesma zona
            for _, v in ipairs(porCel[n.cel] or {}) do
                if not feito[v] and v ~= u then Tentar(v, Dist(n, nos[v]) * DESVIO / vel, "chao") end
            end
            if n.cel == fim.cel then Tentar(fim.i, Dist(n, fim) * DESVIO / vel, "chao") end
            if pedra and u == ini.i then Tentar(pedra.i, PEDRA, "pedra") end
            for _, e in ipairs(arestas[u] or {}) do
                if not e.rota then
                    Tentar(e.para, e.jardas * DESVIO / vel * (e.fixo and 0 or 1) + (e.fixo or 0), "chao", e)
                elseif not op.semBarco and e.grupo ~= op.proibe then
                    local a, espera = ant[u], nil
                    if a and a[4] and a[4].rota == e.rota then espera = e.parado -- continua a bordo
                    elseif op.agora then espera = M.Espera(e, op.agora + tu)
                    else espera = e.periodo / (e.grupo == "bonde" and 4 or 2) end -- o bonde tem dois trilhos
                    Tentar(e.para, espera + e.viaja, "transporte", e, espera)
                end
            end
            if not op.semVoo then
                for _, e in ipairs(voo[u] or {}) do Tentar(e.para, e.seg, "voo", e) end
            end
        end
    end
    if not t[fim.i] then return nil end

    -- refaz o caminho e junta trechos seguidos no chão
    local cru, u = {}, fim.i
    while u ~= ini.i do
        local a = ant[u]
        table.insert(cru, 1, { de = nos[a[1]] or extra[a[1]], ate = nos[u] or extra[u], modo = a[2], seg = a[3], e = a[4], espera = a[5] })
        u = a[1]
    end
    local passos, usou, assina = {}, {}, {}
    for _, c in ipairs(cru) do
        local p = passos[#passos]
        if c.modo == "chao" then
            if p and p.modo == "chao" then
                p.ate, p.seg = c.ate, p.seg + c.seg
                p.pontos[#p.pontos + 1] = c.ate
            else
                p = { modo = "chao", de = c.de, ate = c.ate, seg = c.seg, pontos = { c.de, c.ate }, por = {} }
                passos[#passos + 1] = p
            end
            if c.e and c.e.zona and c.e.zona ~= p.por[#p.por] then p.por[#p.por + 1] = c.e.zona end
        elseif c.modo == "voo" then
            local pts = { c.de }
            for _, id in ipairs(c.e.via) do local m = ns.MESTRES[id]; pts[#pts + 1] = { nome = m[1], cont = m[4], x = m[5], y = m[6] } end
            pts[#pts + 1] = c.ate
            passos[#passos + 1] = { modo = "voo", de = c.de, ate = c.ate, seg = c.seg, pontos = pts, medido = c.e.medido }
            usou.voo = true
        elseif c.modo == "transporte" then
            local tipo = ns.TRANSPORTES[c.e.rota].tipo
            if p and p.rota == c.e.rota then
                p.ate, p.seg = c.ate, p.seg + c.seg
                p.pontos[#p.pontos + 1] = c.ate
            else
                passos[#passos + 1] = { modo = tipo, rota = c.e.rota, e = c.e, de = c.de, ate = c.ate, seg = c.seg, espera = c.espera, pontos = { c.de, c.ate } }
                usou.rota = usou.rota or c.e.grupo
                usou.transporte = true
            end
        else
            passos[#passos + 1] = { modo = "pedra", de = c.de, ate = c.ate, seg = c.seg, pontos = { c.de, c.ate } }
            usou.pedra = true
        end
    end
    -- caminhadas de poucos passos (do mestre de voo até ele mesmo) não viram linha na lista
    for i = #passos, 1, -1 do
        if passos[i].modo == "chao" and passos[i].seg < 3 and #passos > 1 then table.remove(passos, i) end
    end
    local quando = 0
    for i, p in ipairs(passos) do
        p.inicio = quando
        quando = quando + p.seg
        assina[i] = p.modo .. (p.e and p.e.grupo or p.ate.nome or "")
    end
    return { total = t[fim.i], passos = passos, usou = usou, chave = table.concat(assina, ">") }
end

local NOME_MODO = { barco = "Barco", zepelim = "Zepelim", bonde = "Bonde" }
local function Rotulo(r)
    local partes, jaVoo = {}, false
    for _, p in ipairs(r.passos) do
        if p.modo == "voo" then
            if not jaVoo then partes[#partes + 1] = "grifo"; jaVoo = true end
        elseif p.modo == "pedra" then partes[#partes + 1] = "Hearthstone"
        elseif NOME_MODO[p.modo] then partes[#partes + 1] = p.modo .. (p.modo == "bonde" and "" or " p/ " .. p.ate.nome) end
    end
    if #partes == 0 then return "Só pelo chão" end
    local s = table.concat(partes, " + ")
    if s == "grifo" then return "Só grifo" end
    return s:sub(1, 1):upper() .. s:sub(2)
end

-- A mais rápida e as alternativas que fazem sentido comparar (outro barco, só grifo, sem grifo, sem Hearthstone)
function M.Opcoes(de, ate, op)
    local lista, visto = {}, {}
    local function Somar(mudar)
        local o = { vel = op.vel, agora = op.agora, pedra = op.pedra }
        for k, v in pairs(mudar) do
            if v == "nada" then o[k] = nil else o[k] = v end
        end
        local r = M.Buscar(de, ate, o)
        if r and not visto[r.chave] then
            visto[r.chave] = true
            r.rotulo = Rotulo(r)
            lista[#lista + 1] = r
        end
        return r
    end
    local boa = Somar({})
    if not boa then return lista end
    if boa.usou.pedra then
        local sem = Somar({ pedra = "nada" })
        if sem and sem.usou.rota then Somar({ pedra = "nada", proibe = sem.usou.rota }) end
        Somar({ pedra = "nada", semBarco = true })
    else
        if boa.usou.rota then Somar({ proibe = boa.usou.rota }); Somar({ semBarco = true })
        else Somar({ semVoo = true }) end
        if boa.usou.voo and boa.usou.rota then Somar({ semVoo = true }) end
    end
    table.sort(lista, function(a, b) return a.total < b.total end)
    while #lista > 4 do lista[#lista] = nil end
    return lista
end

function M.Nos() return nos, numFixos end
