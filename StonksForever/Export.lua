-- StonksForever: guarda una "foto" legible de tu economía al salir del juego / hacer /reload,
-- para que el cliente de escritorio (StonksDesktop) la pueda mostrar sin abrir WoW.
local _, T = ...
local Tr = T.Tr

local function Plain(s)
    if type(s) ~= "string" then return s end
    return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function ItemEntry(id, old)
    local e = T.Analysis:Evaluate(id) or {}
    local name, _, quality = T.ItemInfo(id)
    local entry = {
        n = name or (old and old.n), q = quality or (old and old.q),
        market = e.market, min = e.min, last = e.last, vendor = e.vendor,
        raw = e.raw, best = e.best, src = e.rawSrc,
    }
    if e.path then
        entry.action = "craft"
        entry.gain = e.gain
        entry.final = T.Analysis:PathFinal(e.path)
        entry.path = Plain(T.Analysis:PathText(e.path))
    elseif not e.raw then
        entry.action = "none"
    elseif e.rawSrc == "vendedor" then
        entry.action = "vendor"
    else
        entry.action = "ah"
    end
    return entry
end

local function Snapshot()
    if not T.charDB or not T.realmDB then return end
    local ids = {}
    for _, d in pairs(T.charDB.days) do
        for id in pairs(d.loot or {}) do ids[id] = true end
    end
    local bags = T.Analysis:BagItems()
    T.charDB.bags = bags
    for id in pairs(bags) do ids[id] = true end
    for _, r in ipairs(T.Recipes.all) do
        ids[r.output] = true
        for id in pairs(r.reagents) do ids[id] = true end
    end

    local items = T.realmDB.items or {}
    for id in pairs(ids) do items[id] = ItemEntry(id, items[id]) end
    -- Nombres de objetos con precio que el cliente ya tenga en caché (para el buscador)
    for id in pairs(T.realmDB.prices) do
        if not items[id] then
            local name, _, quality = T.ItemInfo(id)
            if name then items[id] = { n = name, q = quality } end
        elseif not items[id].n then
            items[id].n = (T.ItemInfo(id))
        end
    end
    T.realmDB.items = items

    local craft = {}
    for _, c in ipairs(T.Analysis:AllRecipeProfits()) do
        craft[#craft + 1] = {
            name = c.recipe.name, output = c.recipe.output, yield = c.recipe.yield,
            reagents = c.recipe.reagents, profit = c.profit, value = c.value, cost = c.cost,
            known = c.known and true or false, prof = c.recipe.prof,
        }
    end
    T.realmDB.craft = craft

    T.charDB.realmKey = T.RealmKey()
    T.charDB.lastSave = time()
    -- (el oro no: al cerrar sesión GetMoney() devuelve 0)
    T.db.exportVersion = 1
    T.db.settingsCopy = { ahCut = T.settings.ahCut }
end

T:OnInit(function()
    T:On("PLAYER_LOGOUT", function()
        local ok, err = pcall(Snapshot)
        if not ok and T.db then T.db.lastExportError = tostring(err) end
    end)
end)
