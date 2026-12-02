-- StonksForever: resalta cada objeto de las bolsas con el color de su recomendación
--   verde    = craftear / refinar
--   azul     = vender en subasta tal cual
--   amarillo = vender al vendedor
--   morado   = desencantar (solo si eres encantador)
-- Funciona con las bolsas del juego y con las de EllesmereUI (no con Bagnon y similares).
local _, T = ...
local Tr = T.Tr

local BH = {}
T.BagHighlight = BH

local COLORS = {
    craft  = { 0.25, 1, 0.25 },
    ah     = { 0.25, 0.75, 1 },
    vendor = { 1, 0.82, 0 },
    de     = { 0.64, 0.21, 0.93 },
}

-- Tipo de recomendación de un objeto: "craft", "ah", "vendor" o nil
function T.Analysis:RecKind(itemID)
    local e = self:Evaluate(itemID)
    if not e then return nil end
    if e.path then return "craft" end
    if e.deRec then return "de" end
    if not e.raw or e.raw <= 0 then return nil end
    if e.rawSrc == "vendedor" then return "vendor" end
    return "ah"
end

local function Overlay(btn)
    local o = btn.stonksHL
    if o then return o end
    o = CreateFrame("Frame", nil, btn, "BackdropTemplate")
    o:SetAllPoints()
    o:SetFrameLevel(btn:GetFrameLevel() + 5)
    o:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
    o:EnableMouse(false)
    btn.stonksHL = o
    return o
end

local function Paint(btn, bag, slot)
    if not btn or not bag or not slot then return end
    local kind
    if T.settings and T.settings.bagHighlight then
        local id = C_Container.GetContainerItemID(bag, slot)
        if id then
            local info = C_Container.GetContainerItemInfo(bag, slot)
            -- Las cosas ligadas solo se pueden vender al vendedor: eso es lo que se marca
            if info and info.isBound then
                -- Ligado: o se desencanta o se vende al vendedor
                local e = T.Analysis:Evaluate(id)
                local v = T.Analysis:Vendor(id)
                if e and e.deRec then kind = "de"
                else kind = v and v > 0 and "vendor" or nil end
            else
                kind = T.Analysis:RecKind(id)
            end
        end
    end
    if not kind then
        if btn.stonksHL then btn.stonksHL:Hide() end
        return
    end
    local c = COLORS[kind]
    local o = Overlay(btn)
    o:SetBackdropColor(c[1], c[2], c[3], 0.12)
    o:SetBackdropBorderColor(c[1], c[2], c[3], 0.9)
    o:Show()
end

local function PaintFrame(frame)
    if not frame or not frame:IsShown() then return end
    if frame.EnumerateValidItems then
        for _, btn in frame:EnumerateValidItems() do
            local bag = btn.GetBagID and btn:GetBagID() or (btn:GetParent() and btn:GetParent():GetID())
            Paint(btn, bag, btn:GetID())
        end
    elseif frame.GetName and frame:GetName() then
        -- Bolsas al estilo antiguo: ContainerFrameNItemM
        local bag, name = frame:GetID(), frame:GetName()
        for i = 1, 40 do
            local btn = _G[name .. "Item" .. i]
            if not btn then break end
            Paint(btn, bag, btn:GetID())
        end
    end
end

local function Frames()
    local list = {}
    if ContainerFrameCombinedBags then list[#list + 1] = ContainerFrameCombinedBags end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f then list[#list + 1] = f end
    end
    return list
end

-- Bolsas de EllesmereUI: sus botones son ItemButton con la ranura en GetID()
-- y la bolsa en el GetID() del marco padre, como los del juego
local function IsItemButton(f)
    return (f.IsObjectType and f:IsObjectType("ItemButton")) or f.SetItemButtonTexture ~= nil
end

local function WalkItemButtons(root, depth)
    if depth > 3 then return end
    for _, child in ipairs({ root:GetChildren() }) do
        if child:IsShown() then
            if IsItemButton(child) then
                local p = child:GetParent()
                local bag, slot = p and p:GetID(), child:GetID()
                if bag and slot and slot > 0 then Paint(child, bag, slot) end
            else
                WalkItemButtons(child, depth + 1)
            end
        end
    end
end

local function EUIFrames()
    local list = {}
    if _G.EUI_Bags then list[#list + 1] = _G.EUI_Bags end
    if _G.EUI_BagsReagent then list[#list + 1] = _G.EUI_BagsReagent end
    return list
end

function BH:Refresh()
    for _, f in ipairs(Frames()) do PaintFrame(f) end
    for _, f in ipairs(EUIFrames()) do
        if f:IsShown() then WalkItemButtons(f, 0) end
    end
end

local queued = false
local function Queue()
    if queued then return end
    queued = true
    C_Timer.After(0.2, function() queued = false; BH:Refresh() end)
end

function BH:Toggle()
    T.settings.bagHighlight = not T.settings.bagHighlight
    T:Print(Tr["resaltar objetos en las bolsas: "] .. (T.settings.bagHighlight and ("|cff40ff40" .. Tr["activado"] .. "|r") or ("|cffff4040" .. Tr["desactivado"] .. "|r")))
    self:Refresh()
end

T:OnInit(function()
    if T.settings.bagHighlight == nil then T.settings.bagHighlight = true end
    for _, f in ipairs(Frames()) do
        f:HookScript("OnShow", Queue)
        if f.UpdateItems then hooksecurefunc(f, "UpdateItems", Queue) end
    end
    if ContainerFrame_Update then hooksecurefunc("ContainerFrame_Update", Queue) end
    -- EllesmereUI Bags: repintar cada vez que redibuja sus bolsas
    for _, f in ipairs(EUIFrames()) do
        f:HookScript("OnShow", Queue)
        if type(f.RefreshInventory) == "function" then hooksecurefunc(f, "RefreshInventory", Queue) end
    end
    T:On("BAG_UPDATE_DELAYED", Queue)
    T:On("GET_ITEM_INFO_RECEIVED", Queue)
    T:Listen("PRICES_UPDATED", Queue)
    T:Listen("RECIPES_UPDATED", Queue)
end)
