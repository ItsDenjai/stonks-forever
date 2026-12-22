-- StonksForever: valoración de objetos y análisis "¿vender o craftear?"
local _, T = ...
local Tr = T.Tr

local A = {}
T.Analysis = A

local cache, cacheVersion, cacheRecipes = {}, -1, -1
local function CheckCache()
    local v, r = T.Prices.version, #T.Recipes.all
    if v ~= cacheVersion or r ~= cacheRecipes then wipe(cache); cacheVersion, cacheRecipes = v, r end
end
T:Listen("RECIPES_UPDATED", function() cacheVersion = -1 end)
function A:Invalidate() cacheVersion = -1 end
-- Cuando el cliente carga datos de un objeto (nombre, precio de vendedor) solo invalidamos ese
-- objeto y los cálculos que quedaron a medias por falta de datos.
-- (En la subasta llegan cientos de estos eventos; tirar toda la caché hacía lentos los tooltips.)
local partial = {}
local function OnItemData(itemID)
    if not itemID then cacheVersion = -1; return end
    cache[itemID] = nil
    -- Si el objeto no existe, el dato no llega nunca: no avisamos (si no, sería un bucle)
    if not T.missingItems[itemID] or not T.ItemReady(itemID) then return end
    T.missingItems[itemID] = nil
    for id in pairs(partial) do cache[id] = nil end
    wipe(partial)
    T:Fire("ITEM_DATA_READY", itemID)
end
T:On("GET_ITEM_INFO_RECEIVED", OnItemData)
T:On("ITEM_DATA_LOAD_RESULT", OnItemData)

-- Precio de venta a vendedor (cobre por unidad)
function A:Vendor(itemID)
    local _, _, _, _, sellPrice = T.ItemInfo(itemID)
    return sellPrice
end

-- Lo que te queda en el bolsillo vendiendo en subasta (descontada la comisión)
function A:NetAH(itemID)
    local market = T.Prices:Get(itemID)
    if not market then return nil end
    return market * (1 - T.Prices:Cut())
end

-- Coste de conseguir un objeto (para reactivos que no tienes): precio de mercado bruto
function A:BuyCost(itemID)
    return (T.Prices:Get(itemID))
end

-- Valor "tal cual": lo mejor entre subasta (neto) y vendedor.
-- Si la subasta no supera al vendedor por el margen configurado (comisión, fianza,
-- esperar a que se venda...), no compensa y se vende al vendedor.
function A:RawValue(itemID)
    local ah = self:NetAH(itemID)
    local vendor = self:Vendor(itemID)
    if vendor and vendor <= 0 then vendor = nil end
    local margin = T.settings.vendorMargin or 0.15
    if ah and (not vendor or ah >= vendor * (1 + margin)) then return ah, "subasta" end
    if vendor then return vendor, "vendedor" end
    return nil, nil
end

----------------------------------------------------------------------
-- Mejor uso de un objeto CON LO QUE LLEVAS EN LAS BOLSAS, buscando cadenas de crafteo.
-- Solo cuentan los crafteos para los que tienes todos los materiales, en cada paso.
-- Si no llevas el objeto (lo miras en la subasta) se supone que lo tendrías, pero los
-- demás materiales sí hacen falta.
----------------------------------------------------------------------
-- Unidades de un objeto en las bolsas (sin banco)
function A:Stock(itemID)
    local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
    return fn and fn(itemID) or 0
end

local ASSUMED = 200   -- unidades supuestas de un objeto que no llevas

-- Lo mejor que se puede hacer con qty unidades: valor total y ruta (nil = venderlo tal cual)
-- ruta = { recipe, crafts, units (las que gasta), perUnit, next, made (unidades del producto final) }
local function Chain(itemID, qty, depth, visited, used)
    local raw = A:RawValue(itemID)
    local bestV, bestPath = raw and raw * qty, nil
    if depth <= 0 then return bestV, nil end
    visited[itemID] = true
    for _, r in ipairs(T.Recipes.byReagent[itemID] or {}) do
        -- Solo recomendamos refinar con recetas que conoce este personaje
        if not visited[r.output] and T.Recipes:IsKnown(r) then
            local crafts, other, ok = math.floor(qty / r.reagents[itemID]), 0, true
            for rid, q in pairs(r.reagents) do
                if rid ~= itemID then
                    local c = A:BuyCost(rid) or A:Vendor(rid)
                    if not c then ok = false; break end
                    other = other + c * q
                    crafts = math.min(crafts, math.floor((A:Stock(rid) - (used[rid] or 0)) / q))
                    if crafts < 1 then break end
                end
            end
            if ok and crafts >= 1 then
                -- Lo que gasta este paso ya no está para los siguientes
                for rid, q in pairs(r.reagents) do
                    if rid ~= itemID then used[rid] = (used[rid] or 0) + q * crafts end
                end
                local made = crafts * r.yield
                local outV, outPath = Chain(r.output, made, depth - 1, visited, used)
                for rid, q in pairs(r.reagents) do
                    if rid ~= itemID then used[rid] = used[rid] - q * crafts end
                end
                if outV and outV > 0 then
                    local units = crafts * r.reagents[itemID]
                    local gross = outV - other * crafts
                    local total = gross + (raw or 0) * (qty - units)
                    if gross > 0 and (not bestV or total > bestV) then
                        bestV = total
                        bestPath = { recipe = r, crafts = crafts, units = units, perUnit = gross / units,
                                     next = outPath, made = outPath and outPath.made or made }
                    end
                end
            end
        end
    end
    visited[itemID] = nil
    return bestV, bestPath
end

-- Informe completo de un objeto (cacheado)
function A:Evaluate(itemID)
    if not itemID then return nil end
    CheckCache()
    local e = cache[itemID]
    if e then return e end

    local misses = T.itemMisses
    local market, minPrice, last, qty = T.Prices:Get(itemID)
    local raw, rawSrc = self:RawValue(itemID)
    local have = self:Stock(itemID)
    local start = have > 0 and have or ASSUMED
    local _, path = Chain(itemID, start, T.settings.depth, {}, { [itemID] = start })
    local best = path and path.perUnit or raw
    e = {
        itemID = itemID,
        market = market, min = minPrice, last = last, qty = qty,
        vendor = self:Vendor(itemID),
        raw = raw, rawSrc = rawSrc,
        best = best, path = nil,
        have = have,
    }
    -- Sólo recomendamos craftear si la ganancia supera el umbral
    if path and raw and best and best > raw * (1 + T.settings.minGain) then
        e.path = path
        e.gain = best - raw
    elseif path and not raw then
        e.path = path
        e.gain = best
    else
        e.best = raw
    end
    -- Cuántas de las que llevas se aprovechan (el resto se vende tal cual)
    if e.path and have > 0 then e.units = e.path.units end
    -- Desencantar: ¿dan más los materiales que el objeto tal cual?
    local D = T.Disenchant
    if D and not e.path then
        local dv, detail, skill, incomplete = D:Value(itemID)
        if dv then
            e.de = { value = dv, detail = detail, skill = skill, incomplete = incomplete }
            local base = raw or 0
            e.deWorth = not incomplete and dv > 0 and dv > base * (1 + T.settings.minGain)
            -- Solo se recomienda si este personaje puede desencantarlo
            local my = D:Skill()
            if e.deWorth and my and my >= (skill or 0) then
                e.deRec = true
                e.best = dv
            end
        end
    end
    cache[itemID] = e
    if T.itemMisses ~= misses then partial[itemID] = true end
    return e
end

-- Lo que añade el tooltip al informe: refinados que conoces y coste de fabricarlo.
-- Se guarda con el informe porque el juego redibuja el tooltip varias veces por segundo.
function A:Details(itemID)
    local e = self:Evaluate(itemID)
    if not e or e.convs then return e end
    local misses = T.itemMisses
    local convs = {}
    for _, c in ipairs(self:Conversions(itemID)) do
        if c.known then convs[#convs + 1] = c end
    end
    e.convs = convs
    e.craftCost, e.craftRecipe = self:CraftCost(itemID)
    if T.itemMisses ~= misses then partial[itemID] = true end
    return e
end
function A:IsPartial(itemID) return partial[itemID] or false end

-- Lo recomendado depende de lo que llevas: si cambian las bolsas, se recalcula
T:On("BAG_UPDATE_DELAYED", function() cacheVersion = -1 end)

-- Texto de la cadena: "Fundir cobre > Fundir bronce"
function A:PathText(path)
    local parts = {}
    local p = path
    while p do
        local name = p.recipe.name and Tr[p.recipe.name] or T.ItemName(p.recipe.output)
        if not T.Recipes:IsKnown(p.recipe) then name = name .. Tr[" |cffff8040(no la conoces)|r"] end
        parts[#parts + 1] = name
        p = p.next
    end
    return table.concat(parts, " > ")
end

-- Producto final de la cadena
function A:PathFinal(path)
    local p = path
    while p.next do p = p.next end
    return p.recipe.output
end

-- Recomendación corta en una línea
function A:Recommendation(itemID)
    local e = self:Evaluate(itemID)
    if not e then return "" end
    if e.path then
        local pct = e.raw and e.raw > 0 and (" (+%d%%)"):format(math.floor(e.gain / e.raw * 100 + 0.5)) or ""
        local made = ""
        if e.units then made = " |cff888888" .. (Tr["· te da para %d"]):format(math.floor(e.path.made)) .. "|r" end
        return (Tr["|cff40ff40Craftear|r > %s: +%s/u%s"]):format(T.ItemName(self:PathFinal(e.path)), T.Money(e.gain), pct) .. made
    end
    if e.deRec then
        return (Tr["|cffa335eeDesencantar|r > %s: ~%s"]):format(T.ItemName(T.Disenchant:MainMat(e.de.detail)), T.Money(e.de.value))
    end
    if not e.raw then return Tr["|cff888888Sin datos: escanea la subasta|r"] end
    if e.rawSrc == "vendedor" then
        local ah = self:NetAH(itemID)
        local why
        if not ah then why = Tr["sin datos de subasta"]
        elseif ah < e.raw then why = Tr["en subasta solo sacarías "] .. T.Money(ah)
        else why = Tr["la subasta no compensa: "] .. T.Money(ah) end
        return Tr["|cffffd100Vender al vendedor|r |cff888888("] .. why .. Tr[")|r"]
    end
    return Tr["|cff40c0ffVender en subasta tal cual|r"]
end

----------------------------------------------------------------------
-- Todas las conversiones directas de un material (para el tooltip)
-- perUnit = lo que te da CADA unidad de este material si lo refinas y
-- vendes el producto (descontando comisión y el resto de reactivos).
-- perUnit = nil si el producto (o otro reactivo) no tiene precio.
-- crafts = cuántas veces puedes hacerlo con lo que llevas; lack = material que falta.
----------------------------------------------------------------------
function A:Conversions(itemID)
    local out = {}
    for _, r in ipairs(T.Recipes.byReagent[itemID] or {}) do
        local e = { recipe = r, output = r.output, known = T.Recipes:IsKnown(r) }
        local outV = self:RawValue(r.output)
        local other, ok = 0, true
        for rid, q in pairs(r.reagents) do
            local n = self:Stock(rid)
            if rid == itemID and n == 0 then n = ASSUMED end
            n = math.floor(n / q)
            if n < (e.crafts or math.huge) then e.crafts = n end
            if n < 1 and not e.lack then e.lack = rid end
        end
        for rid, q in pairs(r.reagents) do
            if rid ~= itemID then
                local c = self:BuyCost(rid) or self:Vendor(rid)
                if not c then ok = false; e.missing = rid; break end
                other = other + c * q
            end
        end
        if outV and ok then
            e.perUnit = (outV * r.yield - other) / r.reagents[itemID]
            e.outValue = outV
        elseif not outV then
            e.missing = r.output
        end
        out[#out + 1] = e
    end
    -- Primero lo que puedes hacer ahora, y dentro de eso lo que más da
    table.sort(out, function(a, b)
        if (a.lack == nil) ~= (b.lack == nil) then return a.lack == nil end
        if a.perUnit and b.perUnit then return a.perUnit > b.perUnit end
        return a.perUnit ~= nil and b.perUnit == nil
    end)
    return out
end

-- Coste de fabricar 1 unidad de un producto comprando los reactivos en la subasta
function A:CraftCost(itemID)
    local best, bestRecipe
    for _, r in ipairs(T.Recipes.byOutput[itemID] or {}) do
        local cost, ok = 0, true
        for rid, q in pairs(r.reagents) do
            local c = self:BuyCost(rid) or self:Vendor(rid)
            if not c then ok = false; break end
            cost = cost + c * q
        end
        if ok then
            cost = cost / r.yield
            if not best or cost < best then best, bestRecipe = cost, r end
        end
    end
    return best, bestRecipe
end

----------------------------------------------------------------------
-- Rentabilidad de cada receta (pestaña Conversiones)
----------------------------------------------------------------------
function A:RecipeProfit(r)
    local outValue = self:RawValue(r.output)
    if not outValue then return nil end
    local cost = 0
    for rid, q in pairs(r.reagents) do
        -- Coste de oportunidad: lo que obtendrías vendiendo el reactivo
        local c = self:RawValue(rid) or self:BuyCost(rid)
        if not c then return nil end
        cost = cost + c * q
    end
    local value = outValue * r.yield
    return value - cost, value, cost
end

function A:AllRecipeProfits()
    local out = {}
    for _, r in ipairs(T.Recipes.all) do
        local profit, value, cost = self:RecipeProfit(r)
        if profit then
            out[#out + 1] = { recipe = r, profit = profit, value = value, cost = cost, known = T.Recipes:IsKnown(r) }
        end
    end
    table.sort(out, function(a, b)
        if a.profit ~= b.profit then return a.profit > b.profit end
        return a.known and not b.known
    end)
    return out
end

----------------------------------------------------------------------
-- Valor de las bolsas
----------------------------------------------------------------------
function A:BagItems()
    local items = {}
    local numBags = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, numBags do
        local slots = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, slots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not info.isBound then
                items[info.itemID] = (items[info.itemID] or 0) + (info.stackCount or 1)
            end
        end
    end
    return items
end

-- items = { [itemID] = cantidad } -> lista ordenada por valor total
function A:BuildList(items)
    local list, total, totalBest = {}, 0, 0
    for itemID, count in pairs(items) do
        local e = self:Evaluate(itemID)
        local unit = e and e.raw or 0
        local best = e and e.best or unit
        -- Si los materiales no dan para todas, las que sobran cuentan a su precio normal
        if e and e.units and e.units < count then best = (best * e.units + unit * (count - e.units)) / count end
        list[#list + 1] = { itemID = itemID, count = count, unit = unit, best = best, eval = e }
        total = total + unit * count
        totalBest = totalBest + (best or 0) * count
    end
    table.sort(list, function(a, b) return (a.best or 0) * a.count > (b.best or 0) * b.count end)
    return list, total, totalBest
end

function A:PrintReport(itemID)
    local e = self:Evaluate(itemID)
    if not e then return end
    T:Print(T.ItemName(itemID))
    print(Tr["  Mercado:"], T.Money(e.market), Tr[" Mínimo:"], T.Money(e.min), Tr[" Visto:"], T.Ago(e.last))
    print(Tr["  Vendedor:"], T.Money(e.vendor), Tr[" Neto subasta:"], T.Money(self:NetAH(itemID)))
    if e.path then
        print(Tr["  Mejor uso:"], self:PathText(e.path), "=", T.Money(e.best), Tr["por unidad"])
    end
    print("  " .. self:Recommendation(itemID))
end
