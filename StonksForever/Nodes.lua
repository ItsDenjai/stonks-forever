-- StonksForever: qué sale de cada filón o hierba al pasar el ratón por encima,
-- con su precio en la subasta.
-- Filones: nombres de Wowhead (WoW Forever, ES y EN) y lo que da cada uno según
-- la tabla clásica. Hierbas: el nodo se llama igual que la hierba que da.
local _, T = ...
local Tr = T.Tr

local N = {}
T.Nodes = N

-- Tipos de resultado: main = siempre, some = a veces, rare = raro
local COPPER  = { { 2770, "main" }, { 2835, "some" }, { 774, "rare" }, { 818, "rare" }, { 1210, "rare" } }
local TIN     = { { 2771, "main" }, { 2836, "some" }, { 1210, "rare" }, { 1206, "rare" }, { 1705, "rare" }, { 1529, "rare" } }
local SILVER  = { { 2775, "main" }, { 1210, "rare" }, { 1206, "rare" }, { 1705, "rare" } }
local IRON    = { { 2772, "main" }, { 2838, "some" }, { 1529, "rare" }, { 1705, "rare" }, { 3864, "rare" }, { 7909, "rare" } }
local GOLD    = { { 2776, "main" }, { 1529, "rare" }, { 1705, "rare" }, { 3864, "rare" } }
local MITHRIL = { { 3858, "main" }, { 7912, "some" }, { 3864, "rare" }, { 7909, "rare" }, { 7910, "rare" } }
local TRUESIL = { { 7911, "main" }, { 3864, "rare" }, { 7909, "rare" }, { 7910, "rare" } }
local THORIUM = { { 10620, "main" }, { 12365, "some" }, { 7910, "rare" }, { 12361, "rare" }, { 12799, "rare" }, { 12364, "rare" }, { 12800, "rare" } }
local RICHTHO = { { 10620, "main" }, { 12365, "some" }, { 12361, "rare" }, { 12799, "rare" }, { 12364, "rare" }, { 12800, "rare" }, { 12363, "rare" } }
local DARKIRON = { { 11370, "main" }, { 11382, "rare" }, { 11754, "rare" } }

local VEINS = {
    ["Filón de cobre"] = COPPER, ["Copper Vein"] = COPPER,
    ["Filón de cobre pobre"] = COPPER, ["Poor Copper Vein"] = COPPER,
    ["Filón de estaño"] = TIN, ["Tin Vein"] = TIN,
    ["Filón de plata"] = SILVER, ["Silver Vein"] = SILVER,
    ["Filón de incendicita"] = { { 3340, "main" } }, ["Incendicite Mineral Vein"] = { { 3340, "main" } },
    ["Depósito de Petrosangre inferior"] = { { 4278, "main" } }, ["Lesser Bloodstone Deposit"] = { { 4278, "main" } },
    ["Depósito de hierro"] = IRON, ["Iron Deposit"] = IRON,
    ["Filón de indurio"] = { { 5833, "main" } }, ["Indurium Mineral Vein"] = { { 5833, "main" } },
    ["Filón de oro"] = GOLD, ["Gold Vein"] = GOLD,
    ["Filón de oro cubierto de moco"] = GOLD, ["Ooze Covered Gold Vein"] = GOLD,
    ["Depósito de mitril"] = MITHRIL, ["Mithril Deposit"] = MITHRIL,
    ["Depósito de mitril cubierto de moco"] = MITHRIL, ["Ooze Covered Mithril Deposit"] = MITHRIL,
    ["Depósito de veraplata"] = TRUESIL, ["Truesilver Deposit"] = TRUESIL,
    ["Depósito de veraplata cubierta de moco"] = TRUESIL, ["Ooze Covered Truesilver Deposit"] = TRUESIL,
    ["Depósito de los Hierro Negro"] = DARKIRON, ["Dark Iron Deposit"] = DARKIRON,
    ["Filón pequeño de torio"] = THORIUM, ["Small Thorium Vein"] = THORIUM,
    ["Filón de torio cubierto de moco"] = THORIUM, ["Ooze Covered Thorium Vein"] = THORIUM,
    ["Filón de torio enriquecido"] = RICHTHO, ["Rich Thorium Vein"] = RICHTHO,
    ["Filón de torio enriquecido cubierto de moco"] = RICHTHO, ["Ooze Covered Rich Thorium Vein"] = RICHTHO,
    ["Filon de torio de Hakkari"] = RICHTHO, ["Filón de torio de Hakkari"] = RICHTHO, ["Hakkari Thorium Vein"] = RICHTHO,
    ["Heavy Thorium Vein"] = RICHTHO,
    ["Trozo pequeño de obsidiano"] = { { 22202, "main" } }, ["Small Obsidian Chunk"] = { { 22202, "main" } },
    ["Trozo de Obsidiano grande"] = { { 22203, "main" }, { 22202, "some" } }, ["Large Obsidian Chunk"] = { { 22203, "main" }, { 22202, "some" } },
}

-- Hierbas: el nodo se llama como la hierba. Algunas dan además otra planta.
local HERBS = {
    2447, 765, 2449, 785, 2450, 3820, 2453, 3355, 3369, 3356, 3357, 3818, 3821, 3358, 3819,
    4625, 8831, 8836, 8838, 8839, 8845, 8846, 13464, 13463, 13465, 13466, 13467, 13468,
}
local HERB_EXTRA = {
    [785]  = { 2452 },   -- Marregal: a veces Cardo veloz
    [2450] = { 2452 },   -- Brezospina: a veces Cardo veloz
    [8831] = { 8153 },   -- Loto cárdeno: a veces Vid salvaje
}

local herbByName
local function HerbByName(name)
    if not herbByName then
        local map, complete = {}, true
        for _, id in ipairs(HERBS) do
            local n = C_Item.GetItemInfo(id)
            if n then map[n:lower()] = id else complete = false end
        end
        if not complete then return map[name:lower()] end   -- aún cargando: no lo guardamos
        herbByName = map
    end
    return herbByName[name:lower()]
end

-- Lista de lo que da un nodo por su nombre, o nil si no es un nodo conocido
function N:Drops(name)
    if not name or name == "" then return nil end
    local v = VEINS[name]
    if v then return v end
    local herb = HerbByName(name)
    if herb then
        local out = { { herb, "main" } }
        for _, x in ipairs(HERB_EXTRA[herb] or {}) do out[#out + 1] = { x, "some" } end
        return out
    end
    return nil
end

local KIND_LABEL = { some = "a veces", rare = "raro" }

local function AddNodeLines(tt)
    if not T.settings or not T.settings.tooltip or tt.stonksNode then return end
    local line = _G[tt:GetName() .. "TextLeft1"]
    local text = line and line:GetText()
    if not text or (issecretvalue and issecretvalue(text)) then return end
    if tt.GetUnit and tt:GetUnit() then return end
    if tt.GetItem and tt:GetItem() then return end
    local drops = N:Drops(text)
    if not drops then return end
    tt.stonksNode = true
    tt:AddLine(" ")
    tt:AddLine("|cffffd100Stonks|r |cff40c0ffForever|r  |cff888888" .. Tr["puede dar:"] .. "|r")
    for _, d in ipairs(drops) do
        local id, kind = d[1], d[2]
        local _, minPrice = T.Prices:Get(id)
        local name = T.ItemName(id)
        local tag = KIND_LABEL[kind] and ("  |cff888888(" .. Tr[KIND_LABEL[kind]] .. ")|r") or ""
        local right = minPrice and T.Money(minPrice) or ("|cff888888" .. Tr["sin precio"] .. "|r")
        if kind == "main" then
            tt:AddDoubleLine("  " .. name .. tag, right, 1, 1, 1, 1, 1, 1)
        else
            tt:AddDoubleLine("  " .. name .. tag, right, 0.75, 0.75, 0.75, 1, 1, 1)
        end
    end
    tt:Show()
end

local function SafeAdd(tt) pcall(AddNodeLines, tt) end

T:OnInit(function()
    -- Precargar nombres de las hierbas y de lo que dan los filones
    if C_Item and C_Item.RequestLoadItemDataByID then
        local seen = {}
        for _, id in ipairs(HERBS) do seen[id] = true end
        for _, list in pairs(VEINS) do for _, d in ipairs(list) do seen[d[1]] = true end end
        for _, list in pairs(HERB_EXTRA) do for _, id in ipairs(list) do seen[id] = true end end
        for id in pairs(seen) do C_Item.RequestLoadItemDataByID(id) end
    end
    GameTooltip:HookScript("OnShow", SafeAdd)
    GameTooltip:HookScript("OnTooltipCleared", function(tt) tt.stonksNode = nil end)
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and TooltipDataProcessor.AllTypes then
        TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes, function(tt)
            if tt == GameTooltip then SafeAdd(tt) end
        end)
    end
end)
