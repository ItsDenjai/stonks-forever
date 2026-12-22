-- StonksForever: información de valor en los tooltips de objetos
local _, T = ...
local Tr = T.Tr

local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local MAX_CONVERSIONS = 4

local function Gray(s) return "|cff888888" .. s .. "|r" end

local function AddLines(tt, itemID)
    if not T.settings or not T.settings.tooltip or not itemID then return end
    local A = T.Analysis
    local e = A:Details(itemID)
    if not e then return end
    local convs = e.convs   -- solo las recetas que conoce este personaje
    local craftCost, craftRecipe = e.craftCost, e.craftRecipe
    if not e.market and not e.vendor and #convs == 0 and not craftCost then return end

    tt:AddLine(" ")
    tt:AddLine("|cffffd100Stonks|r |cff40c0ffForever|r")
    if e.market or e.min then
        tt:AddDoubleLine(T.Prices.active == "neutral" and Tr["Subasta neutral (mínimo)"] or Tr["Subasta (mínimo)"],
            T.Money(e.min or e.market), 1, 1, 1, 1, 1, 1)
        local hi = T.Prices:RecentMax(itemID)
        if hi then
            tt:AddDoubleLine(Tr["  Máximo (última hora)"], T.Money(hi), 0.7, 0.7, 0.7, 1, 1, 1)
        end
        tt:AddLine(Tr["  Escaneo: "] .. T.Ago(e.last), 0.53, 0.53, 0.53)
    else
        tt:AddDoubleLine(Tr["Subasta"], Tr["sin datos"], 1, 1, 1, 0.5, 0.5, 0.5)
    end
    -- Las otras subastas (la otra facción, la neutral) para comparar
    for _, o in ipairs(T.Prices:OtherBooks()) do
        local mn, last = T.Prices:GetFrom(o.book, itemID)
        if mn then
            tt:AddDoubleLine("  " .. o.label .. Gray("  ·  " .. T.Ago(last)), T.Money(mn), 0.7, 0.7, 0.7, 1, 1, 1)
        end
    end
    if e.vendor and e.vendor > 0 then
        tt:AddDoubleLine(Tr["Vendedor"], T.Money(e.vendor), 1, 1, 1, 1, 1, 1)
    end
    -- Si un NPC lo vende: dónde y a cuánto (y si sale a cuenta revenderlo)
    local vs = T.Advice and T.Advice:VendorSource(itemID)
    if vs then
        tt:AddDoubleLine((Tr["Lo vende %s (%s)"]):format(vs.npc, vs.zone), T.Money(vs.price), 0.7, 0.7, 0.7, 1, 1, 1)
        if e.market then
            local profit = e.market * (1 - T.Prices:Cut()) - vs.price
            if profit > 0 then
                tt:AddDoubleLine(Tr["  Reventa en subasta"], T.Money(profit, true) .. Tr["/u"], 0.7, 0.7, 0.7, 1, 1, 1)
            end
        end
    end

    -- Desencantar: encantadores ven todo; el resto, solo si renta
    local D = T.Disenchant
    if e.de and D then
        local de = e.de
        if D:IsEnchanter() then
            local my, req = D:Skill() or 0, de.skill or 1
            local can = my >= req
            local head = Tr["Desencantar"] .. Gray((Tr[" (requiere %d)"]):format(req))
            local right = de.incomplete and Gray(Tr["faltan precios"]) or ("~" .. T.Money(de.value))
            if can then tt:AddDoubleLine(head, right, 0.64, 0.21, 0.93, 1, 1, 1)
            else tt:AddDoubleLine(head, right, 1, 0.35, 0.35, 1, 1, 1) end
            for _, d in ipairs(de.detail) do
                local qty = d.min == d.max and ("x%d"):format(d.min) or ("x%d-%d"):format(d.min, d.max)
                local pct = d.prob >= 0.995 and "" or Gray((" %g%%"):format(d.prob * 100))
                tt:AddDoubleLine("  " .. T.ItemName(d.itemID) .. " " .. qty .. pct,
                    d.price and (T.Money(d.price) .. Tr["/u"]) or Gray(Tr["sin precio"]), 0.8, 0.8, 0.8, 1, 1, 1)
            end
            if not de.incomplete and e.raw then
                tt:AddDoubleLine(Tr["  Frente a venderlo"], T.Money(de.value - e.raw, true), 0.7, 0.7, 0.7, 1, 1, 1)
            end
            if not can then tt:AddLine((Tr["  Te falta habilidad: tienes %d."]):format(my), 1, 0.35, 0.35) end
        elseif e.deWorth then
            tt:AddDoubleLine(Tr["Desencantado rentaría"], "~" .. T.Money(de.value), 0.64, 0.21, 0.93, 1, 1, 1)
            tt:AddLine("  " .. D:MatNames(de.detail) .. Gray(Tr["  ·  pídeselo a un encantador"]), 0.8, 0.8, 0.8)
        end
    end

    -- Refinar / convertir este material: valor por unidad comparado con venderlo tal cual
    if #convs > 0 then
        tt:AddLine(Tr["Si lo refinas (valor por unidad):"], 1, 0.82, 0)
        for i = 1, math.min(MAX_CONVERSIONS, #convs) do
            local c = convs[i]
            local name = c.recipe.name and Tr[c.recipe.name] or T.ItemName(c.output)
            if c.recipe.yield ~= 1 then name = name .. (" x%g"):format(c.recipe.yield) end
            if c.lack then name = Gray(name .. " · ") .. "|cffff6060" .. Tr["falta "] .. "|r" .. T.ItemName(c.lack) end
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
        if count > 1 and e.raw and bestConv.perUnit and not bestConv.lack then
            -- Solo las que se pueden refinar con lo que llevas; el resto, tal cual
            local units = math.min(count, bestConv.crafts * bestConv.recipe.reagents[itemID])
            tt:AddDoubleLine((Tr["  Tus %d: tal cual  /  refinadas"]):format(count),
                T.Money(e.raw * count) .. "  /  " .. T.Money(bestConv.perUnit * units + e.raw * (count - units)), 0.7, 0.7, 0.7, 1, 1, 1)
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
    -- Cuántos tienes en toda la cuenta (bolsas y banco de cada personaje)
    if T.Inventory then T.Inventory:TooltipLines(tt, itemID) end
    tt:AddLine(Tr["|cffffd100Recomendación:|r "] .. A:Recommendation(itemID), 1, 1, 1)
    tt:Show()
end

-- Lo último que dibujamos en cada tooltip: { id, bags, partial }
local drawn = setmetatable({}, { __mode = "k" })
local function BagCount(id)
    local inv = T.charDB and T.charDB.inv
    return inv and inv.bags and inv.bags[id] or 0
end
local function Draw(tt, id)
    local d = drawn[tt]
    if not d then d = {}; drawn[tt] = d end
    d.id = id
    if not id then return end
    local misses = T.itemMisses
    AddLines(tt, id)
    d.bags = BagCount(id)
    d.craft = T.Recipes.byReagent[id] ~= nil   -- depende también de los demás materiales
    -- Faltaba el nombre o el precio de vendedor de algún objeto
    d.partial = T.itemMisses ~= misses or T.Analysis:IsPartial(id)
end

local function OnTooltip(tt, data)
    if tt ~= GameTooltip and tt ~= ItemRefTooltip then return end
    local id = data and data.id
    if not id or T.IsSecret(id) then
        local _, link = tt:GetItem()
        id = T.ItemIDFromLink(link)
    end
    Draw(tt, id)
end

-- Redibuja el tooltip que tengas abierto en cuanto cambia algo de lo que enseña:
-- precios nuevos, datos de un objeto que faltaban o cuántos llevas en las bolsas.
-- (En el siguiente fotograma, y una sola vez aunque lleguen varios avisos juntos.)
local refreshQueued = false
local function RefreshOpenTooltips()
    refreshQueued = false
    for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
        if tt and tt:IsShown() and tt.RefreshData and tt:GetItem() then
            pcall(tt.RefreshData, tt)
        end
    end
end
local function QueueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0, RefreshOpenTooltips)
end
local function AnyOpen(test)
    for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
        local d = drawn[tt]
        if d and d.id and tt:IsShown() and test(d) then return true end
    end
    return false
end
T:Listen("PRICES_UPDATED", QueueRefresh)
T:Listen("ITEM_DATA_READY", function()
    if AnyOpen(function(d) return d.partial end) then QueueRefresh() end
end)
T:Listen("INVENTORY_UPDATED", function()
    if AnyOpen(function(d) return d.craft or d.bags ~= BagCount(d.id) end) then QueueRefresh() end
end)

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnTooltip)
else
    local function legacy(tt)
        local _, link = tt:GetItem()
        Draw(tt, T.ItemIDFromLink(link))
    end
    GameTooltip:HookScript("OnTooltipSetItem", legacy)
    ItemRefTooltip:HookScript("OnTooltipSetItem", legacy)
end
