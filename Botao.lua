-- Botão da Rota Certa no minimapa (como o do Guia de Itens da Sodoma).
-- É um botão de minimapa padrão (LibDBIcon): arrasta em volta do minimapa, e o OneForAll e
-- outras barras de botões o reconhecem com o ícone e o nome certos.
local _, ns = ...
local NOME = "Rota Certa"

local function Dica(tt)
    tt:AddLine("|cffffd777Rota Certa|r")
    tt:AddLine("Clique: abrir ou fechar o mapa de rotas", 1, 1, 1)
    tt:AddLine("Arraste para mudar de lugar no minimapa", 0.7, 0.7, 0.7)
    tt:AddLine("/rota botao: esconder ou mostrar este botão", 0.7, 0.7, 0.7)
end

function ns.CriarBotao()
    if ns.botaoPronto or not LibStub then return end
    local LDB, Icone = LibStub("LibDataBroker-1.1", true), LibStub("LibDBIcon-1.0", true)
    if not (LDB and Icone) then return end
    ns.botaoPronto = true
    RotaCertaDB.botao = RotaCertaDB.botao or { hide = false }
    local obj = LDB:GetDataObjectByName(NOME) or LDB:NewDataObject(NOME, {
        type = "launcher",
        label = NOME,
        text = NOME,
        icon = "Interface\\AddOns\\RotaCerta\\Icones\\logo",
        OnClick = function() RotaCerta_Abrir() end,
        OnTooltipShow = function(tt) ns.Seguro(Dica, tt) end,
    })
    if not Icone:IsRegistered(NOME) then Icone:Register(NOME, obj, RotaCertaDB.botao) end
end

function ns.AlternarBotao()
    local Icone = LibStub and LibStub("LibDBIcon-1.0", true)
    if not Icone then return end
    ns.CriarBotao()
    local c = RotaCertaDB.botao
    c.hide = not c.hide
    if c.hide then Icone:Hide(NOME) else Icone:Show(NOME) end
    print("|cffffd777Rota Certa:|r botão do minimapa " .. (c.hide and "escondido. /rota botao mostra de novo." or "à mostra."))
end
