-- Botão da Rota Certa.
-- Padrão: um botão solto na tela, que você arrasta para onde quiser e aumenta ou diminui com
-- Ctrl + roda do mouse (ou a barra "Tamanho do botão" nas Opções).
-- Opcional: botão de minimapa padrão (LibDBIcon), que o OneForAll junta na barra dele.
local _, ns = ...
local L = ns.L
local NOME = "Rota Certa" -- chave interna do botão (não muda com o idioma, para não perder a posição salva)
local IC = "Interface\\AddOns\\RotaCerta\\Icones\\"
local MIN, MAX = 22, 72
local solto

local function Config()
    local c = RotaCertaDB.botaoSolto
    if type(c) ~= "table" then c = { tam = 36 }; RotaCertaDB.botaoSolto = c end
    RotaCertaDB.botao = RotaCertaDB.botao or { hide = true }
    return c
end

------------------------------------------------------------------ minimapa / OneForAll
local function Icone()
    if not LibStub then return end
    local LDB, DBIcon = LibStub("LibDataBroker-1.1", true), LibStub("LibDBIcon-1.0", true)
    if not (LDB and DBIcon) then return end
    if not DBIcon:IsRegistered(NOME) then
        local obj = LDB:GetDataObjectByName(NOME) or LDB:NewDataObject(NOME, {
            type = "launcher", label = L.TITULO, text = L.TITULO, icon = IC .. "logo",
            OnClick = function() RotaCerta_Abrir() end,
            OnTooltipShow = function(tt) tt:AddLine("|cffffd777" .. L.TITULO .. "|r"); tt:AddLine(L.DICA_BOTAO, 1, 1, 1) end,
        })
        DBIcon:Register(NOME, obj, RotaCertaDB.botao)
    end
    return DBIcon
end

------------------------------------------------------------------ botão solto
local function Salvar(b)
    local x, y = b:GetCenter()
    local s, u = b:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local c = Config()
    c.x, c.y = x * s / u, y * s / u
end
local function Posicionar(b)
    local c = Config()
    b:ClearAllPoints()
    if c.x then b:SetPoint("CENTER", UIParent, "BOTTOMLEFT", c.x, c.y)
    elseif Minimap then b:SetPoint("TOPRIGHT", Minimap, "BOTTOMLEFT", 0, -6)
    else b:SetPoint("CENTER", UIParent, "CENTER", 0, 200) end
end
function ns.TamanhoBotao(v)
    local c = Config()
    c.tam = math.max(MIN, math.min(MAX, math.floor(v + 0.5)))
    if solto then
        -- cresce a partir do centro, sem sair do lugar
        if solto:GetCenter() and c.x == nil then Salvar(solto) end
        solto:SetSize(c.tam, c.tam)
        Posicionar(solto)
    end
end
function ns.TamanhoBotaoAtual() return Config().tam end

local function CriarSolto()
    local b = CreateFrame("Button", "RotaCertaBotao", UIParent)
    solto = b
    b:SetFrameStrata("MEDIUM")
    b:SetClampedToScreen(true)
    b:SetMovable(true)
    b:EnableMouse(true)
    b:EnableMouseWheel(true)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    local sombra = b:CreateTexture(nil, "BACKGROUND")
    sombra:SetPoint("TOPLEFT", -5, 5); sombra:SetPoint("BOTTOMRIGHT", 5, -5)
    sombra:SetTexture(IC .. "brilho", nil, nil, "TRILINEAR"); sombra:SetVertexColor(0, 0, 0, 0.6)
    b.ic = b:CreateTexture(nil, "ARTWORK")
    b.ic:SetAllPoints()
    b.ic:SetTexture(IC .. "logo", nil, nil, "TRILINEAR")
    b.luz = b:CreateTexture(nil, "OVERLAY")
    b.luz:SetPoint("TOPLEFT", -6, 6); b.luz:SetPoint("BOTTOMRIGHT", 6, -6)
    b.luz:SetTexture(IC .. "brilho", nil, nil, "TRILINEAR"); b.luz:SetVertexColor(1, 0.85, 0.4, 0.55)
    b.luz:SetBlendMode("ADD")
    b.luz:Hide()
    if ns.Suave then ns.Suave(b.ic); ns.Suave(b.luz); ns.Suave(sombra) end
    b:SetScript("OnEnter", function(s) s.luz:Show() end)
    b:SetScript("OnLeave", function(s) s.luz:Hide() end)
    b:SetScript("OnMouseDown", function(s) s.ic:SetPoint("TOPLEFT", 1.5, -1.5); s.ic:SetPoint("BOTTOMRIGHT", -1.5, 1.5) end)
    b:SetScript("OnMouseUp", function(s) s.ic:SetAllPoints() end)
    b:SetScript("OnDragStart", function(s) s.arrastou = true; s:StartMoving() end)
    b:SetScript("OnDragStop", function(s)
        s:StopMovingOrSizing()
        ns.Seguro(function() Salvar(s); Posicionar(s) end)
        s.ic:SetAllPoints()
    end)
    b:SetScript("OnClick", function(s, botao)
        if s.arrastou then s.arrastou = nil return end -- soltar depois de arrastar não abre a janela
        if botao == "RightButton" then ns.Seguro(ns.AbrirOpcoesDoBotao) else RotaCerta_Abrir() end
    end)
    -- Ctrl + roda do mouse: aumenta ou diminui
    b:SetScript("OnMouseWheel", function(_, d)
        if IsControlKeyDown() then ns.Seguro(ns.TamanhoBotao, Config().tam + d * 2) end
    end)
    local c = Config()
    b:SetSize(c.tam, c.tam)
    Posicionar(b)
end

-- Mostra o botão solto ou o do minimapa, conforme a opção
function ns.AplicarBotao()
    local c = Config()
    local DBIcon = Icone()
    if RotaCertaDB.botaoMinimapa then
        if solto then solto:Hide() end
        RotaCertaDB.botao.hide = false
        if DBIcon then DBIcon:Show(NOME) end
    else
        RotaCertaDB.botao.hide = true
        if DBIcon then DBIcon:Hide(NOME) end
        if not solto then CriarSolto() end
        solto:SetSize(c.tam, c.tam)
        if c.escondido then solto:Hide() else solto:Show() end
    end
end
function ns.CriarBotao()
    if ns.botaoPronto then return end
    ns.botaoPronto = true
    ns.AplicarBotao()
end

-- /rota botao: esconde ou mostra; se estiver fora da tela, volta para perto do minimapa
function ns.AlternarBotao()
    ns.CriarBotao()
    if RotaCertaDB.botaoMinimapa then
        RotaCertaDB.botaoMinimapa = false
        Config().escondido = false
    else
        local c = Config()
        c.escondido = not c.escondido
    end
    ns.AplicarBotao()
    local c = Config()
    print("|cffffd777" .. L.TITULO .. ":|r " .. (c.escondido and L.BOTAO_ESCONDIDO or L.BOTAO_MOSTRA))
end
function ns.ResetarBotao()
    local c = Config()
    c.x, c.y, c.tam, c.escondido = nil, nil, 36, false
    RotaCertaDB.botaoMinimapa = false
    ns.AplicarBotao()
    if solto then Posicionar(solto) end
end
