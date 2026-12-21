-- Janela da Rota Certa. Nada é criado antes de abrir; fechada, o addon não roda nada.
local _, ns = ...
local Mp, M = ns.Mapa, ns.Motor
local MAPA_L, MAPA_A, PAINEL = 900, 600, 300
local LARG, ALT = MAPA_L + PAINEL + 46, MAPA_A + 84
local f, painel, rolagem, conteudo, busca, sugestoes, opcoes, avisoT
local caixas, abas, linhas, itens = {}, {}, {}, {}
local saida, chegada, campo, lista, escolhida, marcador = nil, nil, "chegada", {}, nil, nil
local batida, contagem = nil, 0

------------------------------------------------------------------ peças visuais
function ns.Texto(pai, tam, r, g, b, contorno)
    local t = pai:CreateFontString(nil, "OVERLAY")
    t:SetFont(STANDARD_TEXT_FONT, tam, contorno and "OUTLINE" or "")
    t:SetTextColor(r or 1, g or 1, b or 1)
    t:SetShadowOffset(1, -1)
    t:SetShadowColor(0, 0, 0, 0.9)
    return t
end
local FUNDO = {
    bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local function Caixa(q, forte)
    q:SetBackdrop(FUNDO)
    if forte then q:SetBackdropColor(0.2, 0.16, 0.06, 1); q:SetBackdropBorderColor(0.88, 0.69, 0.29, 1)
    else q:SetBackdropColor(0.12, 0.1, 0.075, 1); q:SetBackdropBorderColor(0.35, 0.29, 0.17, 1) end
end
local function Realce(b)
    b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
    local h = b:GetHighlightTexture()
    h:ClearAllPoints(); h:SetPoint("TOPLEFT", 3, -3); h:SetPoint("BOTTOMRIGHT", -3, 3)
    h:SetVertexColor(1, 0.85, 0.5, 0.08)
end
local function Botao(pai, texto, w, h, clique)
    local b = CreateFrame("Button", nil, pai, "BackdropTemplate")
    b:SetSize(w, h)
    Caixa(b, false)
    b.t = ns.Texto(b, 12, 1, 0.84, 0.47)
    b.t:SetPoint("CENTER")
    b.t:SetText(texto)
    Realce(b)
    b:SetScript("OnClick", function(...) ns.Seguro(clique, ...) end)
    return b
end
local function Tempo(s)
    s = math.max(0, math.floor(s + 0.5))
    if s >= 3600 then return ("%d:%02d:%02d"):format(math.floor(s / 3600), math.floor(s % 3600 / 60), s % 60) end
    return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end

------------------------------------------------------------------ cálculo
local function Avisar(t, r, g, b)
    avisoT:SetText(t or "")
    avisoT:SetTextColor(r or 0.76, g or 0.71, b or 0.59)
end
local function NoTaxi() return UnitOnTaxi and UnitOnTaxi("player") end
local Desenhar

local function Calcular(mantem)
    if ns.sujo ~= false then ns.Remontar(); Mp.PintarPinos() end
    local eu, porque = ns.OndeEstou()
    local de = saida or eu
    local antes = mantem and escolhida and escolhida.chave
    lista, escolhida = {}, nil
    if not de then
        Avisar(porque, 1, 0.6, 0.4)
    elseif chegada then
        local pedra, onde, falta, naoSei
        if not saida then pedra, onde, falta, naoSei = ns.Pedra() end
        lista = M.Opcoes(de, chegada, {
            vel = 7 * RotaCertaChar.vel / 100,
            agora = not saida and GetServerTime and GetServerTime() or nil,
            pedra = pedra,
        })
        if #lista == 0 then Avisar("Não achei caminho até lá com os voos que você tem.", 1, 0.6, 0.4)
        elseif saida then Avisar("Saindo de outro lugar: a espera do barco é a média.")
        elseif naoSei and onde then Avisar("Hearthstone em " .. onde .. ": ainda não sei onde fica.")
        elseif falta then Avisar("Hearthstone volta em " .. Tempo(falta) .. ".")
        else Avisar("") end
        for _, r in ipairs(lista) do if r.chave == antes then escolhida = r end end
        escolhida = escolhida or lista[1]
    else
        Avisar("")
    end
    marcador = eu
    contagem = 0
    Desenhar()
end
ns.Calcular = Calcular

------------------------------------------------------------------ escolher pontos
local function Lembrar(d)
    if d.solto or d.eu then return end
    local r = RotaCertaDB.recentes
    for i = #r, 1, -1 do if r[i] == d.nome then table.remove(r, i) end end
    table.insert(r, 1, d.nome)
    while #r > 6 do r[#r] = nil end
end
local function Campo(c)
    campo = c
    for k, b in pairs(caixas) do Caixa(b, k == c) end
end
-- clique esquerdo preenche o campo marcado; clique direito sempre define a saída
function ns.Escolher(d, direito)
    ns.Seguro(function()
        if direito or campo == "saida" then saida = d; Campo("chegada")
        else chegada = d end
        Lembrar(d)
        busca:SetText(""); busca:ClearFocus(); sugestoes:Hide()
        Calcular()
    end)
end

------------------------------------------------------------------ busca
local function Sugerir()
    local q = busca:GetText() or ""
    local r
    if q == "" then
        r = {}
        for _, nome in ipairs(RotaCertaDB.recentes) do
            for _, d in ipairs(ns.Indice()) do if d.nome == nome then r[#r + 1] = d; break end end
        end
    else r = ns.Procurar(q, 8) end
    busca.dica:SetShown(q == "")
    if #r == 0 or not busca:HasFocus() then sugestoes:Hide() return end
    sugestoes.lista = r
    for i = 1, 8 do
        local b = itens[i]
        local d = r[i]
        if d then
            if not b then
                b = CreateFrame("Button", nil, sugestoes)
                b:SetSize(PAINEL - 8, 32)
                b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 32)
                Realce(b)
                b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(20, 20); b.ic:SetPoint("LEFT", 6, 0)
                b.n = ns.Texto(b, 13, 1, 0.92, 0.75); b.n:SetPoint("TOPLEFT", 34, -3)
                b.s = ns.Texto(b, 10, 0.66, 0.61, 0.5); b.s:SetPoint("TOPLEFT", b.n, "BOTTOMLEFT", 0, -1)
                b.s:SetWidth(PAINEL - 50); b.s:SetJustifyH("LEFT"); b.s:SetWordWrap(false)
                b:SetScript("OnClick", function(s) ns.Escolher(s.d) end)
                itens[i] = b
            end
            b.d = d
            b.ic:SetTexture(ns.IC .. (d.tipo == "zona" and "saida" or d.tipo == "masmorra" and "masmorra" or d.tipo), nil, nil, "TRILINEAR")
            b.n:SetText(d.nome)
            b.s:SetText(d.sub or "")
            b:Show()
        elseif b then b:Hide() end
    end
    sugestoes:SetHeight(#r * 32 + 8)
    sugestoes:Show()
end

------------------------------------------------------------------ lista de passos
local VERBO = { voo = "Grifo até %s", barco = "Barco até %s", zepelim = "Zepelim até %s", bonde = "Deeprun Tram até %s", pedra = "Hearthstone para %s" }
local function Cor(p) local c = Mp.COR[p.modo]; return c[1], c[2], c[3] end
local function Detalhe(p)
    if p.modo == "chao" then
        if #p.por > 0 then return "por " .. table.concat(p.por, ", ") end
        return RotaCertaChar.vel > 100 and "montado" or "correndo"
    elseif p.modo == "voo" then
        local v = {}
        for i = 2, #p.pontos - 1 do v[#v + 1] = p.pontos[i].nome end
        local s = "de " .. p.de.nome .. (#v > 0 and ", passando por " .. table.concat(v, ", ") or "")
        return s
    elseif p.modo == "pedra" then return "10 s de uso e a tela de carregamento"
    end
    local real = not saida
    return (real and "espera " or "espera média ") .. Tempo(p.espera) .. ", viagem " .. Tempo(p.seg - p.espera)
end
local function LinhaPasso(i)
    local l = linhas[i]
    if l then return l end
    l = CreateFrame("Frame", nil, conteudo)
    l:SetSize(PAINEL - 6, 46)
    l.ic = l:CreateTexture(nil, "ARTWORK"); l.ic:SetSize(26, 26); l.ic:SetPoint("LEFT", 6, 0)
    l.bola = l:CreateTexture(nil, "OVERLAY"); l.bola:SetSize(14, 14); l.bola:SetPoint("TOPLEFT", l.ic, "TOPLEFT", -6, 5)
    l.bola:SetTexture(ns.IC .. "bola", nil, nil, "TRILINEAR")
    l.num = ns.Texto(l, 10, 0.05, 0.04, 0.02); l.num:SetShadowColor(0, 0, 0, 0)
    l.num:SetPoint("CENTER", l.bola, "CENTER", 0, 0); l.num:SetDrawLayer("OVERLAY", 7)
    l.n = ns.Texto(l, 13, 1, 0.95, 0.85); l.n:SetPoint("TOPLEFT", 40, -5); l.n:SetWidth(PAINEL - 98)
    l.n:SetJustifyH("LEFT"); l.n:SetWordWrap(false)
    l.d = ns.Texto(l, 11, 0.7, 0.65, 0.54); l.d:SetPoint("TOPLEFT", l.n, "BOTTOMLEFT", 0, -2); l.d:SetWidth(PAINEL - 52)
    l.d:SetJustifyH("LEFT"); l.d:SetMaxLines(2)
    l.t = ns.Texto(l, 13, 1, 0.84, 0.47); l.t:SetPoint("TOPRIGHT", -6, -5)
    l.risco = l:CreateTexture(nil, "BACKGROUND"); l.risco:SetHeight(1)
    l.risco:SetPoint("BOTTOMLEFT", 4, 0); l.risco:SetPoint("BOTTOMRIGHT", -4, 0); l.risco:SetColorTexture(0.35, 0.29, 0.17, 0.6)
    linhas[i] = l
    return l
end

local function DesenharTotal(topo)
    local q = painel.total
    q:SetShown(escolhida ~= nil)
    if not escolhida then return end
    q:ClearAllPoints()
    q:SetPoint("TOPLEFT", 0, -topo)
    q.t:SetText(Tempo(escolhida.total))
    q.h:SetText(not saida and time and "você chega às " .. date("%H:%M", time() + math.floor(escolhida.total)) or "tempo de viagem")
    local x, larg = 1, PAINEL - 6
    for i, p in ipairs(escolhida.passos) do
        local t = q.partes[i]
        if not t then t = q:CreateTexture(nil, "ARTWORK"); q.partes[i] = t end
        local w = math.max(2, p.seg / escolhida.total * larg)
        if x + w > larg + 1 then w = math.max(1, larg + 1 - x) end
        t:ClearAllPoints()
        t:SetPoint("LEFT", q.fundo, "LEFT", x, 0)
        t:SetSize(math.max(1, w - 1), 10)
        local c = Mp.COR[p.modo]
        t:SetColorTexture(c[1], c[2], c[3], 0.95)
        t:Show()
        x = x + w
    end
    for i = #escolhida.passos + 1, #q.partes do q.partes[i]:Hide() end
end

function Desenhar()
    caixas.saida.t:SetText(saida and saida.nome or marcador and marcador.nome or "Escolha a saída")
    caixas.chegada.t:SetText(chegada and chegada.nome or "Escolha no mapa ou busque")
    caixas.chegada.t:SetTextColor(1, chegada and 0.95 or 0.8, chegada and 0.85 or 0.5)
    painel.voltar:SetShown(saida ~= nil)
    for i = 1, 4 do
        local b, r = abas[i], lista[i]
        if r then
            b.r = r
            Caixa(b, r == escolhida)
            b.n:SetText(r.rotulo)
            b.t:SetText(Tempo(r.total))
            b.t:SetTextColor(i == 1 and 0.56 or 1, i == 1 and 0.9 or 0.84, i == 1 and 0.48 or 0.47)
        end
        b:SetShown(r ~= nil)
    end
    painel.vazio:SetShown(#lista == 0)
    local topo = (avisoT:GetText() or "") ~= "" and 150 or 126
    DesenharTotal(topo)
    for i = 1, 4 do
        abas[i]:ClearAllPoints()
        abas[i]:SetPoint("TOPLEFT", 0, -(topo + 60) - (i - 1) * 29)
    end
    rolagem:ClearAllPoints()
    rolagem:SetPoint("TOPLEFT", 0, -(topo + 60 + #lista * 29 + 6))
    rolagem:SetPoint("BOTTOMRIGHT", 0, 36)
    local y, n = 0, escolhida and #escolhida.passos or 0
    for i = 1, n do
        local p, l = escolhida.passos[i], LinhaPasso(i)
        l.p = p
        local r, g, b = Cor(p)
        l.ic:SetTexture(ns.IC .. p.modo, nil, nil, "TRILINEAR")
        l.bola:SetVertexColor(r, g, b)
        l.num:SetText(i)
        local alvo = p.ate.nome
        if p.modo == "chao" then
            local q = escolhida.passos[i + 1]
            if q and q.modo == "voo" then l.n:SetText("Mestre de voo de " .. alvo)
            elseif q and q.rota then l.n:SetText((q.modo == "barco" and "Porto de " or q.modo == "bonde" and "Deeprun Tram em " or "Torre do zepelim: ") .. alvo)
            else l.n:SetText("Vá até " .. alvo) end
        else l.n:SetText(VERBO[p.modo]:format(alvo)) end
        l.d:SetText(Detalhe(p))
        l.t:SetText((p.modo == "chao" and "~" or "") .. Tempo(p.seg))
        local h = 24 + math.max(13, l.d:GetStringHeight() or 13) + 8
        l:SetHeight(h)
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", 0, -y)
        l:Show()
        y = y + h
    end
    for i = n + 1, #linhas do linhas[i]:Hide() end
    conteudo:SetHeight(math.max(1, y))
    local sobra = math.max(0, y - (rolagem:GetHeight() or 0))
    if rolagem:GetVerticalScroll() > sobra then rolagem:SetVerticalScroll(sobra) end
    painel.marcar:SetShown(n > 0)
    Mp.Mostrar(escolhida, saida or marcador, chegada, marcador)
end

------------------------------------------------------------------ mapa do jogo
local function Marcar()
    local p = escolhida and escolhida.passos[1]
    if not p then return end
    if p.modo == "pedra" then return Avisar("O 1º passo é usar a Hearthstone.") end
    if InCombatLockdown() then return Avisar("Saia do combate para marcar no mapa.", 1, 0.6, 0.4) end
    if WorldMapFrame and WorldMapFrame:IsShown() then return Avisar("Feche o mapa do jogo antes de marcar.", 1, 0.6, 0.4) end
    local d = p.modo == "chao" and p.ate or p.de
    local mapa = d.mapa or (chegada and d.nome == chegada.nome and chegada.mapa)
    local z = mapa and ns.ZONAS[mapa]
    if not z or not C_Map.CanSetUserWaypointOnMap(mapa) then return Avisar("O jogo não deixa marcar esse ponto.", 1, 0.6, 0.4) end
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapa, (z[6] - d.y) / (z[6] - z[4]), (z[5] - d.x) / (z[5] - z[3])))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    Avisar("Marcado no mapa: " .. d.nome .. ".", 0.56, 0.86, 0.48)
end

------------------------------------------------------------------ opções
local function Barra(pai, y, titulo, min, max, passo, ler, gravar)
    local t = ns.Texto(pai, 12, 0.9, 0.85, 0.7); t:SetPoint("TOPLEFT", 14, y)
    local s = CreateFrame("Slider", nil, pai, "BackdropTemplate")
    s:SetOrientation("HORIZONTAL")
    s:SetSize(PAINEL - 34, 14)
    s:SetPoint("TOPLEFT", 14, y - 18)
    s:SetBackdrop({ bgFile = "Interface\\Buttons\\UI-SliderBar-Background", edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8, insets = { left = 3, right = 3, top = 6, bottom = 6 } })
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:SetMinMaxValues(min, max)
    s:SetValueStep(passo)
    s:SetObeyStepOnDrag(true)
    function s:Atualizar() self.quieto = true; self:SetValue(ler()); self.quieto = false; t:SetText(titulo:format(ler())) end
    s:SetScript("OnValueChanged", function(self, v)
        if self.quieto then return end
        v = math.floor(v / passo + 0.5) * passo
        if v == ler() then return end
        gravar(v)
        t:SetText(titulo:format(v))
    end)
    return s
end
local function Marca(pai, y, texto, chave, depois)
    local b = CreateFrame("CheckButton", nil, pai, "UICheckButtonTemplate")
    b:SetSize(24, 24)
    b:SetPoint("TOPLEFT", 10, y)
    local t = ns.Texto(pai, 12, 0.9, 0.85, 0.7); t:SetPoint("LEFT", b, "RIGHT", 4, 0); t:SetText(texto)
    b:SetScript("OnClick", function(s) RotaCertaDB[chave] = s:GetChecked() and true or false; ns.Seguro(depois) end)
    function b:Atualizar() self:SetChecked(RotaCertaDB[chave]) end
    return b
end
local function CriarOpcoes()
    opcoes = CreateFrame("Frame", nil, painel, "BackdropTemplate")
    opcoes:SetPoint("BOTTOMLEFT", 0, 32)
    opcoes:SetSize(PAINEL, 286)
    opcoes:SetFrameLevel(painel:GetFrameLevel() + 40)
    opcoes:EnableMouse(true)
    Caixa(opcoes, true)
    local espera
    opcoes.itens = {
        Barra(opcoes, -14, "Velocidade no chão: %d%%", 100, 220, 5, function() return RotaCertaChar.vel end, function(v)
            RotaCertaChar.vel, RotaCertaChar.velFixa = v, true
            if not espera then espera = true; C_Timer.After(0.2, function() espera = nil; ns.Seguro(Calcular, true) end) end
        end),
        Barra(opcoes, -58, "Tamanho da janela: %d%%", 60, 130, 5, function() return RotaCertaDB.escala end, function(v)
            RotaCertaDB.escala = v
            if not IsMouseButtonDown or not IsMouseButtonDown("LeftButton") then f:SetScale(v / 100) end
        end),
        Barra(opcoes, -102, "Tamanho do botão: %d", 22, 72, 2, function() return ns.TamanhoBotaoAtual() end, function(v)
            ns.TamanhoBotao(v)
        end),
        Marca(opcoes, -146, "Usar só os voos que eu já tenho", "soTenho", function() ns.sujo = true; Calcular(true) end),
        Marca(opcoes, -172, "Considerar a Hearthstone", "pedra", function() Calcular(true) end),
        Marca(opcoes, -198, "Botão no minimapa (o OneForAll junta na barra)", "botaoMinimapa", function() ns.AplicarBotao() end),
    }
    -- a janela só muda de tamanho ao soltar a barra, senão ela foge do cursor
    opcoes.itens[2]:SetScript("OnMouseUp", function() f:SetScale(RotaCertaDB.escala / 100) end)
    opcoes.nota = ns.Texto(opcoes, 11, 0.7, 0.65, 0.54)
    opcoes.nota:SetPoint("TOPLEFT", 14, -230); opcoes.nota:SetWidth(PAINEL - 28); opcoes.nota:SetJustifyH("LEFT")
    opcoes:Hide()
end
local function AbrirOpcoes()
    if not opcoes then CriarOpcoes() end
    if opcoes:IsShown() then opcoes:Hide() return end
    for _, o in ipairs(opcoes.itens) do o:Atualizar() end
    opcoes.nota:SetText(RotaCertaChar.leuMestre and "Seus voos são lidos no mestre de voo de cada continente."
        or "Fale uma vez com um mestre de voo em cada continente para eu saber quais voos você tem.")
    opcoes:Show()
end
-- clique direito no botão: abre a janela já com as opções à mostra
function ns.AbrirOpcoesDoBotao()
    if not f or not f:IsShown() then RotaCerta_Abrir() end
    if f and f:IsShown() and not (opcoes and opcoes:IsShown()) then AbrirOpcoes() end
end

------------------------------------------------------------------ janela
function ns.Dica(d)
    if not f then return end
    if not d then f.dica:SetText("Clique: chegada  ·  Botão direito: saída  ·  Roda: zoom  ·  Arrastar: mover") return end
    local s = "|cffffd777" .. d.nome .. "|r  ·  "
    if d.tipo == "voo" then
        s = s .. "Mestre de voo, " .. d.sub
        if ns.TemVoo(d.mestre) == false then s = s .. "  ·  |cffff9966você ainda não tem este voo|r" end
    else s = s .. d.sub end
    f.dica:SetText(s)
end
local function CaixaPonto(chave, y, rotulo)
    local b = CreateFrame("Button", nil, painel, "BackdropTemplate")
    b:SetSize(PAINEL, 40)
    b:SetPoint("TOPLEFT", 0, y)
    Realce(b)
    b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(22, 22); b.ic:SetPoint("LEFT", 9, 0)
    b.ic:SetTexture(ns.IC .. (chave == "saida" and "saida" or "alvo"), nil, nil, "TRILINEAR")
    b.r = ns.Texto(b, 10, 0.7, 0.65, 0.54); b.r:SetPoint("TOPLEFT", 40, -6); b.r:SetText(rotulo)
    b.t = ns.Texto(b, 13, 1, 0.95, 0.85); b.t:SetPoint("TOPLEFT", 40, -19); b.t:SetWidth(PAINEL - 50)
    b.t:SetJustifyH("LEFT"); b.t:SetWordWrap(false)
    b:SetScript("OnClick", function() Campo(chave); busca:SetFocus() end)
    caixas[chave] = b
end

local function Bater()
    if not f:IsShown() then return end
    contagem = contagem + 1
    if UnitAffectingCombat and UnitAffectingCombat("player") then return end
    if ns.LerVelocidade() then contagem = 99 end
    -- de onde estou: refaz a conta a cada 5 s (cerca de 1 ms); voando, mantém a rota que já estava
    if not saida and chegada and contagem >= 5 and not NoTaxi() then Calcular(true)
    elseif ns.sujo then Calcular(true) end
end

local function Criar()
    f = CreateFrame("Frame", "RotaCertaJanela", UIParent, "BackdropTemplate")
    f:SetSize(LARG, ALT)
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    if RotaCertaDB.visual ~= 2 then -- 1ª vez com o mapa grande: cabe na tela de quem usa a interface maior
        RotaCertaDB.visual, RotaCertaDB.pos = 2, nil
        local cabe = math.min(UIParent:GetWidth() / LARG, UIParent:GetHeight() / ALT) * 0.96
        RotaCertaDB.escala = math.max(60, math.min(100, math.floor(cabe * 20) * 5))
    end
    f:SetScale(RotaCertaDB.escala / 100)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
        tile = false, edgeSize = 28, insets = { left = 7, right = 7, top = 7, bottom = 7 } })
    f:SetBackdropColor(0.085, 0.068, 0.05, 0.985)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
        local p, _, rp, x, y = s:GetPoint()
        RotaCertaDB.pos = { p, rp, x, y }
    end)
    local s = RotaCertaDB.pos
    if s then f:SetPoint(s[1], UIParent, s[2], s[3], s[4]) else f:SetPoint("CENTER") end
    table.insert(UISpecialFrames, "RotaCertaJanela")
    f:Hide()
    local t = ns.Texto(f, 17, 1, 0.84, 0.47)
    t:SetPoint("TOPLEFT", 48, -15)
    t:SetText("Rota Certa")
    local logo = f:CreateTexture(nil, "ARTWORK"); logo:SetSize(24, 24); logo:SetPoint("TOPLEFT", 18, -11); logo:SetTexture(ns.IC .. "logo", nil, nil, "TRILINEAR")
    local x = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    x:SetPoint("TOPRIGHT", -6, -6)
    x:SetScript("OnClick", function() f:Hide() end)

    local mapa = Mp.Criar(f, MAPA_L, MAPA_A)
    mapa:SetPoint("TOPLEFT", 17, -44)
    local moldura = CreateFrame("Frame", nil, f, "BackdropTemplate")
    moldura:SetPoint("TOPLEFT", mapa, "TOPLEFT", -6, 6)
    moldura:SetPoint("BOTTOMRIGHT", mapa, "BOTTOMRIGHT", 6, -6)
    moldura:SetFrameLevel(mapa:GetFrameLevel() + 60)
    moldura:SetBackdrop({ edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", edgeSize = 22 })
    f.dica = ns.Texto(f, 12, 0.76, 0.71, 0.59)
    f.dica:SetPoint("BOTTOMLEFT", 20, 14)

    painel = CreateFrame("Frame", nil, f)
    painel:SetPoint("TOPRIGHT", -14, -40)
    painel:SetSize(PAINEL, ALT - 54)
    CaixaPonto("saida", 0, "SAÍDA")
    CaixaPonto("chegada", -44, "CHEGADA")
    painel.voltar = Botao(painel, "Onde estou", 84, 22, function() saida = nil; Calcular() end)
    painel.voltar:SetPoint("RIGHT", caixas.saida, "RIGHT", -8, 0)
    painel.voltar:SetFrameLevel(caixas.saida:GetFrameLevel() + 3)

    busca = CreateFrame("EditBox", nil, painel, "BackdropTemplate")
    busca:SetSize(PAINEL, 28)
    busca:SetPoint("TOPLEFT", 0, -90)
    Caixa(busca, false)
    busca:SetFont(STANDARD_TEXT_FONT, 13, "")
    busca:SetTextColor(1, 0.95, 0.85)
    busca:SetTextInsets(12, 8, 0, 0)
    busca:SetAutoFocus(false)
    busca.dica = ns.Texto(busca, 12, 0.55, 0.5, 0.41)
    busca.dica:SetPoint("LEFT", 12, 0)
    busca.dica:SetText("Buscar cidade, zona ou masmorra")
    busca:SetScript("OnTextChanged", function() ns.Seguro(Sugerir) end)
    busca:SetScript("OnEditFocusGained", function() ns.Seguro(Sugerir) end)
    busca:SetScript("OnEditFocusLost", function() C_Timer.After(0.15, function() if not busca:HasFocus() then sugestoes:Hide() end end) end)
    busca:SetScript("OnEscapePressed", function(q) q:SetText(""); q:ClearFocus() end)
    busca:SetScript("OnEnterPressed", function()
        local l = sugestoes:IsShown() and sugestoes.lista
        if l and l[1] then ns.Escolher(l[1]) end
    end)
    sugestoes = CreateFrame("Frame", nil, painel, "BackdropTemplate")
    sugestoes:SetPoint("TOPLEFT", busca, "BOTTOMLEFT", 0, 2)
    sugestoes:SetSize(PAINEL, 40)
    sugestoes:SetFrameLevel(painel:GetFrameLevel() + 50)
    sugestoes:EnableMouse(true)
    Caixa(sugestoes, true)
    sugestoes:Hide()

    avisoT = ns.Texto(painel, 11)
    avisoT:SetPoint("TOPLEFT", 4, -122)
    avisoT:SetWidth(PAINEL - 8); avisoT:SetHeight(26); avisoT:SetJustifyH("LEFT"); avisoT:SetJustifyV("MIDDLE")
    -- tempo total, hora de chegada e a linha do tempo com a cor de cada trecho
    painel.total = CreateFrame("Frame", nil, painel)
    painel.total:SetSize(PAINEL, 52)
    painel.total.t = ns.Texto(painel.total, 28, 1, 0.84, 0.47)
    painel.total.t:SetPoint("TOPLEFT", 4, -2)
    painel.total.h = ns.Texto(painel.total, 12, 0.76, 0.71, 0.59)
    painel.total.h:SetPoint("TOPRIGHT", -4, -14)
    painel.total.fundo = painel.total:CreateTexture(nil, "BACKGROUND")
    painel.total.fundo:SetPoint("BOTTOMLEFT", 2, 0); painel.total.fundo:SetSize(PAINEL - 4, 12)
    painel.total.fundo:SetColorTexture(0, 0, 0, 0.7)
    painel.total.partes = {}
    for i = 1, 4 do
        local b = CreateFrame("Button", nil, painel, "BackdropTemplate")
        b:SetSize(PAINEL, 28)
                Realce(b)
        b.n = ns.Texto(b, 12, 0.95, 0.9, 0.78); b.n:SetPoint("LEFT", 10, 0); b.n:SetWidth(PAINEL - 72)
        b.n:SetJustifyH("LEFT"); b.n:SetWordWrap(false)
        b.t = ns.Texto(b, 14); b.t:SetPoint("RIGHT", -10, 0)
        b:SetScript("OnClick", function(q) escolhida = q.r; rolagem:SetVerticalScroll(0); ns.Seguro(Desenhar) end)
        b:Hide()
        abas[i] = b
    end
    painel.vazio = ns.Texto(painel, 13, 0.76, 0.71, 0.59)
    painel.vazio:SetPoint("TOPLEFT", 6, -160); painel.vazio:SetWidth(PAINEL - 12); painel.vazio:SetJustifyH("LEFT")
    painel.vazio:SetText("Clique num ponto do mapa para escolher aonde você quer chegar. A saída é sempre onde você está, até você escolher outra.")

    rolagem = CreateFrame("ScrollFrame", nil, painel)
    conteudo = CreateFrame("Frame", nil, rolagem)
    conteudo:SetSize(PAINEL, 10)
    rolagem:SetScrollChild(conteudo)
    rolagem:EnableMouseWheel(true)
    rolagem:SetScript("OnMouseWheel", function(q, d)
        local max = math.max(0, conteudo:GetHeight() - q:GetHeight())
        q:SetVerticalScroll(math.max(0, math.min(max, q:GetVerticalScroll() - d * 40)))
    end)
    painel.marcar = Botao(painel, "Marcar o 1º passo no mapa", 200, 28, Marcar)
    painel.marcar:SetPoint("BOTTOMLEFT", 0, 0)
    local op = Botao(painel, "Opções", 92, 28, AbrirOpcoes)
    op:SetPoint("BOTTOMRIGHT", 0, 0)

    f:SetScript("OnShow", function()
        ns.Seguro(function()
            ns.Dica(nil)
            ns.sujo = true -- os tempos medidos e os voos podem ter mudado desde a última vez
            Mp.CriarPinos()
            Mp.Posicionar()
            Calcular(true)
        end)
        if batida then batida:Cancel() end
        batida = C_Timer.NewTicker(1, function() ns.Seguro(Bater) end)
    end)
    f:SetScript("OnHide", function()
        if batida then batida:Cancel(); batida = nil end
        sugestoes:Hide()
        if opcoes then opcoes:Hide() end
    end)
    Campo("chegada")
end

local function Alternar()
    ns.Seguro(function()
        ns.Iniciar()
        if not f then Criar() end
        f:SetShown(not f:IsShown())
        if f:IsShown() then f:Raise() end
    end)
end
function RotaCerta_Abrir() Alternar() end

SLASH_ROTACERTA1, SLASH_ROTACERTA2 = "/rota", "/rotacerta"
SlashCmdList.ROTACERTA = function(texto)
    texto = (texto or ""):match("^%s*(.-)%s*$")
    if texto == "botao" or texto == "botão" then ns.Iniciar(); ns.AlternarBotao() return end
    if texto == "botao reset" or texto == "botão reset" then ns.Iniciar(); ns.CriarBotao(); ns.ResetarBotao() return end
    if texto == "info" then
        ns.Iniciar()
        local tem, nao = 0, 0
        for _, v in pairs(RotaCertaChar.voos) do if v then tem = tem + 1 else nao = nao + 1 end end
        local med = 0
        for _ in pairs(type(OneForAllDB) == "table" and OneForAllDB.flightTimes or {}) do med = med + 1 end
        print("|cffffd777Rota Certa:|r voos que você tem: " .. tem .. ", que faltam: " .. nao .. ", tempos medidos pelo OneForAll: " .. med
            .. ", velocidade: " .. RotaCertaChar.vel .. "%, erros: " .. #(RotaCertaDB.erros or {}))
        for _, e in ipairs(RotaCertaDB.erros or {}) do print("  " .. e) end
        return
    end
    if texto ~= "" then -- /rota gadgetzan
        ns.Iniciar()
        local d = ns.Procurar(texto, 1)[1]
        if not d then print("|cffffd777Rota Certa:|r não achei \"" .. texto .. "\".") return end
        if not f then ns.Seguro(Criar) end
        if not f:IsShown() then f:Show() end
        Campo("chegada")
        ns.Escolher(d)
        return
    end
    Alternar()
end
