-- O mapa: a arte do mapa-múndi do próprio jogo, com os pontos e a rota por cima.
local _, ns = ...
local Mp = {}
ns.Mapa = Mp

local IC = "Interface\\AddOns\\RotaCerta\\Icones\\"
ns.IC = IC
-- O fundo é o mapa-múndi do jogo (947), de 1002 x 668. Cada continente ocupa nele o retângulo que o próprio jogo usa.
-- u0, v0: canto do continente no mapa-múndi; s: pixels do mapa-múndi por jarda (x cresce para o norte, y para o oeste)
local LARG_M, ALT_M = 1002, 668
local REC = {
    [1] = { mapa = 1414, u0 = 39.98, v0 = 57.11, s = 0.022329, x1 = 12266.7, x0 = -12800, y1 = 6933.3, y0 = -9600,
        mx1 = 12799.9, mx0 = -11733.3, my1 = 17066.6, my0 = -19733.2, terra = { 78, 42, 410, 604 } },
    [0] = { mapa = 1415, u0 = 551.6, v0 = 66.4, s = 0.022421, x1 = 6933.3, x0 = -16000, y1 = 8000, y0 = -7466.7,
        mx1 = 7466.6, mx0 = -16000, my1 = 16000, my0 = -19199.9, terra = { 630, 26, 930, 590 } },
    [2991] = { mapa = 2521, u0 = 549, v0 = 65, s = 0.0152, x1 = 4956.2, x0 = 1247.9, y1 = 4231.2, y0 = -1331.2,
        mx1 = 4956.2, mx0 = 1247.9, my1 = 4231.2, my0 = -1331.2 },
}
Mp.REC = REC
local area, tela, linhas, marcas
local zoom, ox, oy = 1, 0, 0
local pinos, tiles, usadas, selos, fracas = {}, {}, {}, {}, {}
local ponta, camadaCont = {}, {}
local viajante, trilha, trilhaTotal
local COR = { voo = { 1, 0.8, 0.18 }, barco = { 0.3, 0.74, 1 }, zepelim = { 0.82, 0.55, 1 }, bonde = { 0.85, 0.85, 0.9 }, chao = { 0.42, 1, 0.38 }, pedra = { 0.35, 1, 0.9 } }
Mp.COR = COR

-- imagens sem "pular" de pixel em pixel ao mover e redimensionar: tudo fica mais liso
local function Suave(t)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
    return t
end
ns.Suave = Suave
local function Imagem(t, arquivo)
    t:SetTexture(IC .. arquivo, nil, nil, "TRILINEAR")
    return Suave(t)
end

local function ParaTela(cont, x, y)
    local r = REC[cont]
    return r.u0 + (r.y1 - y) * r.s, r.v0 + (r.x1 - x) * r.s
end
local function DaTela(u, v)
    for _, cont in ipairs({ 2991, 1, 0 }) do
        local r = REC[cont]
        local y, x = r.y1 - (u - r.u0) / r.s, r.x1 - (v - r.v0) / r.s
        if x >= r.x0 and x <= r.x1 and y >= r.y0 and y <= r.y1 then return cont, x, y end
    end
end
local function Escala() return area:GetWidth() / LARG_M * zoom end
-- posição em pixels a partir do centro da tela (a tela inteira anda quando o mapa é arrastado)
local function Pixel(cont, x, y, k)
    local u, v = ParaTela(cont, x, y)
    return (u - LARG_M / 2) * k, (ALT_M / 2 - v) * k
end

------------------------------------------------------------------ imagens do jogo
-- u, v, s: onde a imagem começa no mapa-múndi e quantos pixels dele valem um pixel dela
local function PorImagem(pai, mapa, u, v, su, sv, mascara)
    local ok, camadas = pcall(C_Map.GetMapArtLayers, mapa)
    local ok2, arq = pcall(C_Map.GetMapArtLayerTextures, mapa, 1)
    local c = ok and type(camadas) == "table" and camadas[1]
    if not (c and ok2 and type(arq) == "table") then return false end
    local colunas = math.ceil(c.layerWidth / c.tileWidth)
    su, sv = su / c.layerWidth, sv / c.layerHeight -- su, sv chegam como o tamanho total
    for i, id in ipairs(arq) do
        local t = pai:CreateTexture(nil, "BACKGROUND")
        t:SetTexture(id, nil, nil, "TRILINEAR")
        Suave(t)
        if mascara then t:AddMaskTexture(mascara) end
        tiles[#tiles + 1] = { t = t, u = u + (i - 1) % colunas * c.tileWidth * su, v = v + math.floor((i - 1) / colunas) * c.tileHeight * sv,
            w = c.tileWidth * su, h = c.tileHeight * sv }
    end
    return true
end
local function CriarFundo()
    local base = CreateFrame("Frame", nil, tela)
    base:SetAllPoints()
    base:SetFrameLevel(tela:GetFrameLevel() + 1)
    PorImagem(base, 947, 0, 0, LARG_M, ALT_M)
    -- arte de cada continente (zonas coloridas e com divisas): aparece ao aproximar, com a borda esfumada no mar
    for _, cont in ipairs({ 1, 0 }) do
        local r = REC[cont]
        local q = CreateFrame("Frame", nil, tela)
        q:SetAllPoints()
        q:SetFrameLevel(tela:GetFrameLevel() + 2)
        local m = q:CreateMaskTexture()
        m:SetTexture(IC .. "mascara", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        local t = r.terra
        tiles[#tiles + 1] = { t = m, u = t[1], v = t[2], w = t[3] - t[1], h = t[4] - t[2], exato = true }
        local u, v = ParaTela(cont, r.mx1, r.my1)
        PorImagem(q, r.mapa, u, v, (r.my1 - r.my0) * r.s, (r.mx1 - r.mx0) * r.s, m)
        q:SetAlpha(0)
        q:Hide()
        camadaCont[#camadaCont + 1] = q
    end
end
local function PorTiles(k)
    for _, t in ipairs(tiles) do
        local sobra = t.exato and 0 or 0.4
        t.t:SetSize(t.w * k + sobra, t.h * k + sobra)
        t.t:ClearAllPoints()
        t.t:SetPoint("TOPLEFT", tela, "CENTER", (t.u - LARG_M / 2) * k, (ALT_M / 2 - t.v) * k)
    end
    local a = math.max(0, math.min(1, (zoom - 1.12) / 0.35))
    for _, q in ipairs(camadaCont) do q:SetAlpha(a); q:SetShown(a > 0) end
end

------------------------------------------------------------------ pinos
local TAM = { voo = 18, barco = 20, zepelim = 20, bonde = 18 }
-- lugares com o nome sempre à mostra; os outros aparecem ao aproximar ou passar o mouse
local PRINCIPAL = { ["Stormwind"] = true, ["Ironforge"] = true, ["Auberdine"] = true, ["Theramore"] = true, ["Ratchet"] = true, ["Gadgetzan"] = true,
    ["Booty Bay"] = true, ["Everlook"] = true, ["Light's Hope Chapel"] = true, ["Feathermoon"] = true, ["Southshore"] = true, ["Farholde Keep"] = true,
    ["Orgrimmar"] = true, ["Thunder Bluff"] = true, ["Undercity"] = true, ["Crossroads"] = true, ["Kargath"] = true, ["Rog'mar"] = true, ["Grom'gol"] = true }
local function NomePino(p, sim)
    sim = sim or (p.d.tipo == "voo" and PRINCIPAL[p.d.nome]) or false
    if sim and not p.nome then
        p.nome = ns.Texto(p, 12, 1, 0.94, 0.76, true)
        p.nome:SetPoint("TOP", p, "BOTTOM", 0, 1)
        p.nome:SetText(p.d.nome)
    end
    if p.nome then p.nome:SetShown(sim) end
end
local function Focar(p, sim)
    p:SetFrameLevel(tela:GetFrameLevel() + (sim and 30 or 12))
    p.brilho:SetShown(sim)
    NomePino(p, sim or (zoom >= 1.9 and not p.viz))
    ns.Dica(sim and p.d or nil)
end
local function CriarPino(d)
    local p = CreateFrame("Button", nil, tela)
    p.d = d
    local t = TAM[d.tipo]
    p:SetSize(t, t)
    p:SetFrameLevel(tela:GetFrameLevel() + 12)
    p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    p.icone = p:CreateTexture(nil, "ARTWORK")
    p.icone:SetAllPoints()
    Imagem(p.icone, d.tipo)
    p.brilho = p:CreateTexture(nil, "OVERLAY")
    p.brilho:SetPoint("TOPLEFT", -4, 4)
    p.brilho:SetPoint("BOTTOMRIGHT", 4, -4)
    Imagem(p.brilho, "anel")
    p.brilho:Hide()
    p:SetScript("OnEnter", function(s) Focar(s, true) end)
    p:SetScript("OnLeave", function(s) Focar(s, false) end)
    p:SetScript("OnClick", function(s, b) ns.Escolher(s.d, b == "RightButton") end)
    pinos[#pinos + 1] = p
    return p
end
function Mp.CriarPinos()
    if #pinos > 0 then return end
    local voos, portos = {}, {}
    for _, d in ipairs(ns.Indice()) do
        if d.tipo == "voo" then voos[#voos + 1] = CriarPino(d)
        elseif d.tipo == "barco" or d.tipo == "zepelim" then portos[#portos + 1] = CriarPino(d) end
    end
    for _, p in ipairs(portos) do -- o porto colado no mestre de voo é afastado um pouco, para os dois aparecerem
        for _, v in ipairs(voos) do
            if v.d.cont == p.d.cont then
                local dist = ns.Motor.Dist(v.d, p.d)
                if dist < (p.perto or 1500) then p.perto, p.viz = dist, v end
            end
        end
    end
end
-- voo que falta descobrir fica apagado
function Mp.PintarPinos()
    for _, p in ipairs(pinos) do
        local falta = p.d.mestre and ns.TemVoo(p.d.mestre) == false
        p.icone:SetDesaturated(falta and true or false)
        p:SetAlpha(falta and 0.55 or 1)
    end
end
local function PorPinos(k)
    for _, p in ipairs(pinos) do
        local x, y = Pixel(p.d.cont, p.d.x, p.d.y, k)
        if p.viz then
            local vx, vy = Pixel(p.viz.d.cont, p.viz.d.x, p.viz.d.y, k)
            local dx, dy = x - vx, y - vy
            local d = math.sqrt(dx * dx + dy * dy)
            if d < 18 then
                if d < 0.5 then dx, dy, d = 1, 0, 1 end
                x, y = vx + dx / d * 18, vy + dy / d * 18
            end
        end
        p:ClearAllPoints()
        p:SetPoint("CENTER", tela, "CENTER", x, y)
        NomePino(p, zoom >= 1.9 and not p.viz)
    end
end

------------------------------------------------------------------ linhas da rota
local function NovaLinha(camada, sub, arquivo)
    local l = linhas:CreateLine(nil, camada, nil, sub)
    l:SetTexture(IC .. arquivo, nil, nil, "TRILINEAR")
    return Suave(l)
end
local function Linha(i)
    local l = usadas[i]
    if not l then
        l = { sombra = NovaLinha("BACKGROUND", 0, "sombra"), cor = NovaLinha("ARTWORK", 0, "traco") }
        usadas[i] = l
    end
    l.sombra:Show(); l.cor:Show()
    return l
end
-- cada pedaço passa um pouco do ponto, para as emendas da curva não aparecerem
local function Por(t, x1, y1, x2, y2, grossura, r, g, b, a, sobra)
    if sobra then
        local dx, dy = x2 - x1, y2 - y1
        local d = math.sqrt(dx * dx + dy * dy)
        if d > 0 then dx, dy = dx / d * sobra, dy / d * sobra; x1, y1, x2, y2 = x1 - dx, y1 - dy, x2 + dx, y2 + dy end
    end
    t:SetStartPoint("CENTER", tela, x1, y1)
    t:SetEndPoint("CENTER", tela, x2, y2)
    t:SetThickness(grossura)
    t:SetVertexColor(r, g, b, a)
end
-- curva suave entre dois pontos: f vai de 0 a 1
local ARCO = { voo = 0.1, barco = 0.13, zepelim = 0.13, bonde = 0.12, pedra = 0.16, chao = 0 }
local function Curva(x1, y1, x2, y2, arco, f)
    local dx, dy = x2 - x1, y2 - y1
    if dx < 0 then arco = -arco end -- a barriga da curva fica sempre para cima
    local cx, cy = (x1 + x2) / 2 - dy * arco * 2, (y1 + y2) / 2 + dx * arco * 2
    local g = 1 - f
    return g * g * x1 + 2 * g * f * cx + f * f * x2, g * g * y1 + 2 * g * f * cy + f * f * y2
end
local rota, de, ate, eu
local function PorRota(k)
    local n, m = 0, 0
    trilha, trilhaTotal = {}, 0
    for ip, p in ipairs(rota and rota.passos or {}) do
        local c, meio = COR[p.modo], math.floor(#p.pontos / 2)
        for i = 2, #p.pontos do
            local a, b = p.pontos[i - 1], p.pontos[i]
            local x1, y1 = Pixel(a.cont, a.x, a.y, k)
            local x2, y2 = Pixel(b.cont, b.x, b.y, k)
            local d = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
            if d > 1 then
                local arco = ARCO[p.modo]
                local partes = arco == 0 and 1 or math.max(6, math.min(48, math.floor(d / 6)))
                local px, py = x1, y1
                for j = 1, partes do
                    local x, y = Curva(x1, y1, x2, y2, arco, j / partes)
                    n = n + 1
                    local l = Linha(n)
                    Por(l.sombra, px, py, x, y, 13, 0.06, 0.03, 0.01, 0.9, 1.2)
                    Por(l.cor, px, py, x, y, 7, c[1], c[2], c[3], 1, 0.8)
                    local comp = math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
                    trilha[#trilha + 1] = { x1 = px, y1 = py, x2 = x, y2 = y, ini = trilhaTotal, comp = comp, modo = p.modo }
                    trilhaTotal = trilhaTotal + comp
                    px, py = x, y
                end
                -- número do trecho, no meio da linha
                if i - 1 == meio and d > 40 then
                    m = m + 1
                    local s = selos[m]
                    if not s then
                        s = CreateFrame("Frame", nil, tela)
                        s:SetSize(19, 19)
                        s:SetFrameLevel(tela:GetFrameLevel() + 20)
                        s.f = s:CreateTexture(nil, "ARTWORK"); s.f:SetAllPoints(); Imagem(s.f, "bola")
                        s.t = ns.Texto(s, 12, 0.05, 0.04, 0.02); s.t:SetPoint("CENTER", 0, 0); s.t:SetShadowColor(0, 0, 0, 0)
                        selos[m] = s
                    end
                    s.f:SetVertexColor(c[1], c[2], c[3])
                    s.t:SetText(ip)
                    s:ClearAllPoints()
                    s:SetPoint("CENTER", tela, "CENTER", Curva(x1, y1, x2, y2, arco, 0.5))
                    s:Show()
                end
            end
        end
    end
    for i = n + 1, #usadas do usadas[i].sombra:Hide(); usadas[i].cor:Hide() end
    for i = m + 1, #selos do selos[i]:Hide() end
    viajante:SetShown(trilhaTotal > 30)
    viajante.i, viajante.modo = 1, nil
end

-- um ícone percorre o caminho escolhido, mostrando a ordem dos trechos (só mexe uma imagem, 30 vezes por segundo)
local function Andar(v, passou)
    v.conta = (v.conta or 0) + passou
    if v.conta < 0.033 then return end
    v.onde = (v.onde or 0) + v.conta * 85
    v.conta = 0
    if v.onde > trilhaTotal + 60 then v.onde, v.i = 0, 1 end
    local t = trilha[v.i]
    if not t then return end
    if v.onde < t.ini then v.i = 1; t = trilha[1] end
    while trilha[v.i + 1] and v.onde > t.ini + t.comp do v.i = v.i + 1; t = trilha[v.i] end
    local f = math.max(0, math.min(1, (v.onde - t.ini) / math.max(t.comp, 0.01)))
    if t.modo ~= v.modo then v.modo = t.modo; Imagem(v.ic, t.modo) end
    v:SetPoint("CENTER", tela, "CENTER", t.x1 + (t.x2 - t.x1) * f, t.y1 + (t.y2 - t.y1) * f)
end
local function CriarViajante()
    viajante = CreateFrame("Frame", nil, tela)
    viajante:SetSize(26, 26)
    viajante:SetFrameLevel(tela:GetFrameLevel() + 28)
    viajante.luz = viajante:CreateTexture(nil, "BACKGROUND")
    viajante.luz:SetPoint("TOPLEFT", -9, 9); viajante.luz:SetPoint("BOTTOMRIGHT", 9, -9)
    Imagem(viajante.luz, "brilho"); viajante.luz:SetVertexColor(1, 0.9, 0.5, 0.9)
    viajante.ic = viajante:CreateTexture(nil, "ARTWORK"); viajante.ic:SetAllPoints()
    viajante.i = 1
    viajante:Hide()
    viajante:SetScript("OnUpdate", function(v, t)
        if not ns.Seguro(Andar, v, t) then v:Hide() end -- deu erro: some, em vez de repetir a cada quadro
    end)
end

-- tracejado a tinta: por onde passam barcos e zepelins
local function PorFracas(k)
    local n = 0
    for _, t in pairs(ns.TRANSPORTES) do
        if t.tipo ~= "bonde" and t.lado:find(ns.lado, 1, true) then
            for i, a in ipairs(t) do
                if #t > 2 or i == 1 then
                    local b = t[i % #t + 1]
                    local x1, y1 = Pixel(a[2], a[3], a[4], k)
                    local x2, y2 = Pixel(b[2], b[3], b[4], k)
                    local tracos = math.floor(math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) / zoom / 10)
                    for j = 0, tracos - 1 do
                        n = n + 1
                        local l = fracas[n]
                        if not l then l = NovaLinha("BACKGROUND", -5, "tracinho"); fracas[n] = l end
                        local ax, ay = Curva(x1, y1, x2, y2, ARCO.barco, (j + 0.15) / tracos)
                        local bx, by = Curva(x1, y1, x2, y2, ARCO.barco, (j + 0.8) / tracos)
                        if t.tipo == "barco" then Por(l, ax, ay, bx, by, 3.5, 0.06, 0.16, 0.32, 0.8)
                        else Por(l, ax, ay, bx, by, 3.5, 0.27, 0.09, 0.36, 0.8) end
                        l:Show()
                    end
                end
            end
        end
    end
    for i = n + 1, #fracas do fracas[i]:Hide() end
end
local function Ponta(chave, d, arquivo, tam, dy, k)
    local p = ponta[chave]
    if not d then if p then p:Hide() end return end
    if not p then
        p = CreateFrame("Frame", nil, tela)
        p:SetSize(tam, tam)
        p:SetFrameLevel(tela:GetFrameLevel() + 25)
        p.t = p:CreateTexture(nil, "OVERLAY"); p.t:SetAllPoints(); Imagem(p.t, arquivo)
        ponta[chave] = p
    end
    local x, y = Pixel(d.cont, d.x, d.y, k)
    p:ClearAllPoints()
    p:SetPoint("CENTER", tela, "CENTER", x, y + dy)
    p:Show()
end

local function Mover() -- arrastar só desloca a tela: nada é refeito
    local lx, ly = area:GetWidth() * (zoom - 1) / 2, area:GetHeight() * (zoom - 1) / 2
    ox, oy = math.max(-lx, math.min(lx, ox)), math.max(-ly, math.min(ly, oy))
    tela:ClearAllPoints()
    tela:SetPoint("CENTER", area, "CENTER", ox, oy)
end
function Mp.Posicionar()
    if not area then return end
    local k = Escala()
    Mover()
    PorTiles(k); PorPinos(k); PorFracas(k); PorRota(k)
    Ponta("eu", eu, "voce", 22, 0, k)
    Ponta("de", de and not de.eu and de or nil, "saida", 25, 0, k)
    Ponta("ate", ate, "alvo", 34, 15, k)
end
function Mp.Mostrar(r, saida, chegada, jogador)
    rota, de, ate, eu = r, saida, chegada, jogador
    if not area then return end
    local k = Escala()
    PorRota(k)
    Ponta("eu", eu, "voce", 22, 0, k)
    Ponta("de", de and not de.eu and de or nil, "saida", 25, 0, k)
    Ponta("ate", ate, "alvo", 34, 15, k)
end

------------------------------------------------------------------ criar
local function Cursor() -- cursor em pixels a partir do centro da área
    local x, y = GetCursorPosition()
    local s = area:GetEffectiveScale()
    local cx, cy = area:GetCenter()
    return x / s - cx, y / s - cy
end
function Mp.Criar(pai, larg, alt)
    area = CreateFrame("Frame", nil, pai, "BackdropTemplate")
    area:SetClipsChildren(true)
    local fundo = area:CreateTexture(nil, "BACKGROUND", nil, -8)
    fundo:SetAllPoints()
    fundo:SetColorTexture(0.22, 0.17, 0.1, 1)
    area:SetSize(larg, alt)
    tela = CreateFrame("Frame", nil, area)
    tela:SetSize(larg, alt)
    tela:SetPoint("CENTER", area, "CENTER", 0, 0)
    CriarFundo()
    linhas = CreateFrame("Frame", nil, tela)
    linhas:SetAllPoints()
    linhas:SetFrameLevel(tela:GetFrameLevel() + 8)
    CriarViajante()

    area:EnableMouse(true)
    area:EnableMouseWheel(true)
    area:SetScript("OnMouseWheel", function(_, d)
        local novo = math.max(1, math.min(5, zoom * (d > 0 and 1.25 or 0.8)))
        if novo < 1.05 then novo = 1 end
        local mx, my = Cursor()
        ox, oy = mx - (mx - ox) * novo / zoom, my - (my - oy) * novo / zoom
        zoom = novo
        if zoom == 1 then ox, oy = 0, 0 end
        Mp.Posicionar()
    end)
    local bx, by, ox0, oy0, andou, ultX, ultY
    local function Arrastar()
        local x, y = Cursor()
        if x == ultX and y == ultY then return end
        ultX, ultY = x, y
        if math.abs(x - bx) + math.abs(y - by) > 5 then andou = true end
        if andou and zoom > 1 then
            ox, oy = ox0 + x - bx, oy0 + y - by
            Mover()
        end
    end
    area:SetScript("OnMouseDown", function()
        bx, by = Cursor()
        ox0, oy0, andou = ox, oy, false
        area:SetScript("OnUpdate", Arrastar)
    end)
    area:SetScript("OnHide", function() area:SetScript("OnUpdate", nil) end)
    area:SetScript("OnMouseUp", function(_, botao)
        area:SetScript("OnUpdate", nil)
        if andou or not bx then return end
        local x, y = Cursor()
        local k = Escala()
        local cont, wx, wy = DaTela((x - ox) / k + LARG_M / 2, ALT_M / 2 - (y - oy) / k)
        if not cont then return end
        -- em qual zona foi o clique?
        local r = REC[cont]
        local mapa
        if cont == 2991 then mapa = 2521
        else
            local ok, info = pcall(C_Map.GetMapInfoAtPosition, r.mapa, (r.my1 - wy) / (r.my1 - r.my0), (r.mx1 - wx) / (r.mx1 - r.mx0))
            mapa = ok and info and ns.MapaConhecido(info.mapID)
            if mapa and ns.ZONAS[mapa][2] ~= cont then mapa = nil end
        end
        if not mapa then return end
        ns.Escolher({ nome = "Ponto em " .. ns.Zona(mapa), cont = cont, x = wx, y = wy, cel = ns.Celula(mapa, wx, wy), mapa = mapa, solto = true }, botao == "RightButton")
    end)
    return area
end
