-- StonksForever: información de valor en los tooltips de objetos
local _, T = ...
local Tr = T.Tr

local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local MAX_CONVERSIONS = 4

local function Gray(s) return "|cff888888" .. s .. "|r" end

local function AddLines(tt, itemID)
    if not T.settings or not T.settings.tooltip or not itemID then return end
    local A = T.Analysis
    local e = A:Evaluate(itemID)
    if not e then return end
    -- Solo las recetas que conoce este personaje
    local convs = {}
    for _, c in ipairs(A:Conversions(itemID)) do
        if c.known then convs[#convs + 1] = c end
    end
    local craftCost, craftRecipe = A:CraftCost(itemID)
    if not e.market and not e.vendor and #convs == 0 and not craftCost then return end

    tt:AddLine(" ")
    tt:AddLine("|cffffd100Stonks|r |cff40c0ffForever|r")
    if e.market or e.min then
        tt:AddDoubleLine(Tr["Subasta (mínimo)"], T.Money(e.min or e.market), 1, 1, 1, 1, 1, 1)
        local hi = T.Prices:RecentMax(itemID)
        if hi then
            tt:AddDoubleLine(Tr["  Máximo (última hora)"], T.Money(hi), 0.7, 0.7, 0.7, 1, 1, 1)
        end
        tt:AddLine(Tr["  Escaneo: "] .. T.Ago(e.last), 0.53, 0.53, 0.53)
    else
        tt:AddDoubleLine(Tr["Subasta"], Tr["sin datos"], 1, 1, 1, 0.5, 0.5, 0.5)
    end
    if e.vendor and e.vendor > 0 then
        tt:AddDoubleLine(Tr["Vendedor"], T.Money(e.vendor), 1, 1, 1, 1, 1, 1)
    end
    -- Si un NPC lo vende: dónde y a cuánto (y si sale a cuenta revenderlo)
    local vs = T.Advice and T.Advice:VendorSource(itemID)
    if vs then
        tt:AddDoubleLine((Tr["Lo vende %s (%s)"]):format(vs.npc, vs.zone), T.Money(vs.price), 0.7, 0.7, 0.7, 1, 1, 1)
        if e.market then
            local profit = e.market * (1 - (T.settings.ahCut or 0.05)) - vs.price
            if profit > 0 then
                tt:AddDoubleLine(Tr["  Reventa en subasta"], T.Money(profit, true) .. Tr["/u"], 0.7, 0.7, 0.7, 1, 1, 1)
            end
        end
    end

    -- Refinar / convertir este material: valor por unidad comparado con venderlo tal cual
    if #convs > 0 then
        tt:AddLine(Tr["Si lo refinas (valor por unidad):"], 1, 0.82, 0)
        for i = 1, math.min(MAX_CONVERSIONS, #convs) do
            local c = convs[i]
            local name = c.recipe.name and Tr[c.recipe.name] or T.ItemName(c.output)
            if c.recipe.yield ~= 1 then name = name .. (" x%g"):format(c.recipe.yield) end
            local right
            if c.perUnit then
                right = T.Money(c.perUnit) .. Tr["/u"]
                if e.raw then right = right .. "  " .. T.Money(c.perUnit - e.raw, true) end
            else
                right = Gray(Tr["sin precio de "]) .. T.ItemName(c.missing)
            end
            tt:AddDoubleLine("  " .. name, right, 1, 1, 1, 1, 1, 1)
        end

        -- Lo que llevas encima: tal cual vs. refinado con la mejor opción
        local count = GetCount and GetCount(itemID) or 0
        local bestConv = convs[1]
        if count > 1 and e.raw and bestConv.perUnit then
            tt:AddDoubleLine((Tr["  Tus %d: tal cual  /  refinadas"]):format(count),
                T.Money(e.raw * count) .. "  /  " .. T.Money(bestConv.perUnit * count), 0.7, 0.7, 0.7, 1, 1, 1)
        end
    end

    -- Productos: ¿sale más a cuenta fabricarlo o comprarlo?
    if craftCost then
        local label = Tr["Coste de fabricarlo"] .. Gray(" (" .. (craftRecipe.name and Tr[craftRecipe.name] or Tr["receta"]) .. ")")
        tt:AddDoubleLine(label, T.Money(craftCost), 1, 1, 1, 1, 1, 1)
        if e.market then
            local diff = e.market - craftCost
            if diff > 0 then
                tt:AddDoubleLine(Tr["  Fabricarlo te ahorra"], T.Money(diff, true), 0.7, 0.7, 0.7, 1, 1, 1)
            else
                tt:AddDoubleLine(Tr["  Sale más barato comprarlo"], T.Money(-diff), 0.7, 0.7, 0.7, 1, 1, 1)
            end
        end
    end

    if e.path and e.path.next then
        -- Cadenas de más de un paso (p. ej. mena -> barra -> aleación)
        tt:AddLine(Tr["  Mejor cadena: "] .. A:PathText(e.path) .. " = " .. T.Money(e.best) .. Tr["/u"], 0.8, 0.8, 0.8, true)
    end
    tt:AddLine(Tr["|cffffd100Recomendación:|r "] .. A:Recommendation(itemID), 1, 1, 1)
    tt:Show()
end

local function OnTooltip(tt, data)
    if tt ~= GameTooltip and tt ~= ItemRefTooltip then return end
    local id = data and data.id
    if not id or T.IsSecret(id) then
        local _, link = tt:GetItem()
        id = T.ItemIDFromLink(link)
    end
    AddLines(tt, id)
end

-- Cuando llegan precios nuevos, redibuja el tooltip que tengas abierto
-- (antes había que mover el ratón para ver el precio actualizado)
local refreshQueued = false
local function RefreshOpenTooltips()
    refreshQueued = false
    for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
        if tt and tt:IsShown() and tt.RefreshData and tt:GetItem() then
            pcall(tt.RefreshData, tt)
        end
    end
end
T:Listen("PRICES_UPDATED", function()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.05, RefreshOpenTooltips)
end)

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnTooltip)
else
    local function legacy(tt)
        local _, link = tt:GetItem()
        AddLines(tt, T.ItemIDFromLink(link))
    end
    GameTooltip:HookScript("OnTooltipSetItem", legacy)
    ItemRefTooltip:HookScript("OnTooltipSetItem", legacy)
end
