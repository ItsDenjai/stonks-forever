-- StonksForever: qué sale de cada filón o hierba al pasar el ratón por encima,
-- con su precio en la subasta.
-- Filones: nombres y probabilidades de Wowhead (WoW Forever, ES y EN).
-- Hierbas: el nodo se llama igual que la hierba que da.
local _, T = ...
local Tr = T.Tr

local N = {}
T.Nodes = N

-- { objeto, tipo, % de probabilidad, cantidad }
--   tipo: main = casi siempre, some = a veces, rare = raro
--   % y cantidades: datos de Wowhead para WoW Forever (diciembre 2026).
-- Materiales nuevos de Forever: Pirita (249391), Bauxita (249425), Uraninita (249426).
local PYRITE, BAUXITE, URANINITE, VITRIOL = 249391, 249425, 249426, 9262
local COPPER  = { { 2770, "main", 96.4 }, { 2835, "some", 43.2, "1-2" }, { PYRITE, "rare", 2.7 },
                  { 1210, "rare", 1.1 }, { 818, "rare", 1.1 }, { 774, "rare", 1.0 } }
local TIN     = { { 2771, "main", 97.2 }, { 2836, "some", 38.4, "1-2" }, { PYRITE, "rare", 2.4 },
                  { 1206, "rare", 1.3 }, { 1210, "rare", 1.1 }, { 1705, "rare", 1.0 }, { 1529, "rare", 0.4 } }
local SILVER  = { { 2775, "main", 99.6 }, { PYRITE, "rare", 2.0 }, { 1206, "rare", 1.7 },
                  { 1210, "rare", 1.2 }, { 1705, "rare", 1.1 } }
local IRON    = { { 2772, "main", 97.1 }, { 2838, "some", 38.3, "1-3" }, { PYRITE, "rare", 1.7 },
                  { 1529, "rare", 1.3 }, { 1705, "rare", 1.1 }, { 3864, "rare", 0.8 } }
local GOLD    = { { 2776, "main", 99.4 }, { BAUXITE, "rare", 3.0 }, { 1529, "rare", 1.1 },
                  { 1705, "rare", 1.1 }, { 3864, "rare", 1.0 } }
local MITHRIL = { { 3858, "main", 96.6 }, { 7912, "some", 38.4, "1-4" }, { BAUXITE, "rare", 2.7 },
                  { VITRIOL, "rare", 1.1 }, { 7909, "rare", 0.8 }, { 3864, "rare", 0.8 }, { 7910, "rare", 0.8 } }
local TRUESIL = { { 7911, "main", 99.3 }, { URANINITE, "rare", 3.4 }, { 7909, "rare", 1.4 },
                  { 7910, "rare", 1.1 }, { 3864, "rare", 0.9 } }
local THORIUM = { { 10620, "main", 97.3 }, { 12365, "some", 38.6, "1-3" }, { URANINITE, "rare", 3.2 },
                  { VITRIOL, "rare", 1.1 }, { 12800, "rare", 0.8 }, { 12364, "rare", 0.8 }, { 12799, "rare", 0.8 },
                  { 7910, "rare", 0.8 }, { 12361, "rare", 0.8 } }
local RICHTHO = { { 10620, "main", 95.3 }, { 12365, "some", 37.6, "1-3" }, { URANINITE, "rare", 3.7 },
                  { 12363, "rare", 3.3 }, { 12364, "rare", 0.9 }, { 12799, "rare", 0.9 }, { 12800, "rare", 0.8 },
                  { 7910, "rare", 0.8 }, { 12361, "rare", 0.8 } }
local DARKIRON = { { 11370, "main", 99.2 }, { URANINITE, "rare", 4.2 }, { VITRIOL, "rare", 1.0 },
                   { 11382, "rare", 0.6 }, { 11754, "rare", 0.4 } }
local INCENDICITE = { { 3340, "main", 99.7 }, { PYRITE, "rare", 2.4 } }
local BLOODSTONE  = { { 4278, "main", 100 } }
local INDURIUM    = { { 5833, "main", 100 } }
local OBSID_S = { { 22202, "main", 90.0 }, { 7076, "rare", 4.0 }, { 22203, "rare", 3.7 },
                  { 12364, "rare", 1.1 }, { 12800, "rare", 0.9 }, { 12363, "rare", 0.3 } }
local OBSID_L = { { 22202, "main", 48.9, "2-3" }, { 22203, "main", 39.0 }, { 7076, "rare", 9.3 },
                  { 12800, "rare", 1.6 }, { 12363, "rare", 0.5 }, { 12364, "rare", 0.5 } }
local HAKKARI = { { 10620, "main", 99.6 }, { 12365, "some", 38.5, "1-3" }, { 19774, "some", 35.6 },
                  { 12363, "rare", 3.1 }, { 7910, "rare", 1.1 }, { 12364, "rare", 1.0 }, { 12800, "rare", 0.8 },
                  { 12799, "rare", 0.7 }, { 12361, "rare", 0.6 } }
-- Torio pesado (nuevo de Forever): Mena de torio pesado, Cristal vil y Torbernita también son nuevos
local HEAVYTHO = { { 10620, "main", 89.8 }, { 248815, "main", 84.0 }, { 12365, "some", 34.7, "1-3" },
                   { URANINITE, "rare", 3.7 }, { 248819, "rare", 2.8 }, { 248820, "rare", 2.3 },
                   { 12799, "rare", 0.5 }, { 12361, "rare", 0.5 }, { 12364, "rare", 0.4 } }

local VEINS = {
    ["Filón de cobre"] = COPPER, ["Copper Vein"] = COPPER,
    ["Filón de cobre pobre"] = COPPER, ["Poor Copper Vein"] = COPPER,
    ["Filón de estaño"] = TIN, ["Tin Vein"] = TIN,
    ["Filón de plata"] = SILVER, ["Silver Vein"] = SILVER,
    ["Filón de incendicita"] = INCENDICITE, ["Incendicite Mineral Vein"] = INCENDICITE,
    ["Depósito de Petrosangre inferior"] = BLOODSTONE, ["Lesser Bloodstone Deposit"] = BLOODSTONE,
    ["Depósito de hierro"] = IRON, ["Iron Deposit"] = IRON,
    ["Filón de indurio"] = INDURIUM, ["Indurium Mineral Vein"] = INDURIUM,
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
    ["Filon de torio de Hakkari"] = HAKKARI, ["Filón de torio de Hakkari"] = HAKKARI, ["Hakkari Thorium Vein"] = HAKKARI,
    ["Heavy Thorium Vein"] = HEAVYTHO, ["Filón de torio pesado"] = HEAVYTHO,
    ["Trozo pequeño de obsidiano"] = OBSID_S, ["Small Obsidian Chunk"] = OBSID_S,
    ["Trozo de Obsidiano grande"] = OBSID_L, ["Large Obsidian Chunk"] = OBSID_L,
}

-- Hierbas: el nodo se llama como la hierba. Algunas dan además otra planta.
local HERBS = {
    2447, 765, 2449, 785, 2450, 3820, 2453, 3355, 3369, 3356, 3357, 3818, 3821, 3358, 3819,
    4625, 8831, 8836, 8838, 8839, 8845, 8846, 13464, 13463, 13465, 13466, 13467, 13468,
}
-- Hierbas con datos de Wowhead para WoW Forever (diciembre 2026): { hierba, %, { extra, % [, cantidad] }... }
-- Materiales nuevos de Forever que salen de las hierbas:
local SEED1, SEED2, SEED2B, SEED3 = 268415, 268416, 268417, 268418   -- Semillas de hierba común / inusual / inusuales / escasas
local LICHEN, ROSECAP, STRANGLER, DEATHLOTUS = 249399, 249424, 249274, 248822 -- Liquen con volantes, Sombrerrosa, Estranguladora, Loto mortal
local function H(herb, pct, ...)
    local out = { { herb, pct >= 90 and "main" or "some", pct, herb == 13468 and nil or "1-3" } }
    for _, x in ipairs({ ... }) do
        local p = x[2]
        out[#out + 1] = { x[1], p >= 90 and "main" or p >= 20 and "some" or "rare", p, x[3] }
    end
    return out
end
local HERB_DATA = {
    { { "Flor de paz", "Peacebloom" }, H(2447, 99.9, { SEED1, 1.1 }) },
    { { "Hojaplata", "Silverleaf" }, H(765, 99.9, { SEED1, 1.2 }) },
    { { "Raíz de tierra", "Earthroot" }, H(2449, 99.4, { LICHEN, 8.4 }, { SEED1, 1.1 }) },
    { { "Marregal", "Mageroyal" }, H(785, 97.6, { 2452, 21.6, "1-3" }, { LICHEN, 7.9 }, { SEED2, 1.1 }) },
    { { "Brezospina", "Briarthorn" }, H(2450, 96.1, { 2452, 41.5, "1-3" }, { LICHEN, 7.7 }, { SEED2, 1.1 }) },
    { { "Hierba cardenal", "Bruiseweed" }, H(2453, 99.6, { LICHEN, 7.8 }, { SEED2, 1.1 }) },
    { { "Acérita salvaje", "Wild Steelbloom" }, H(3355, 99.7, { LICHEN, 6.5 }, { SEED2, 1.1 }) },
    { { "Sangrerregia", "Kingsblood" }, H(3356, 99.6, { LICHEN, 6.4 }, { SEED2, 1.1 }) },
    { { "Musgo de tumba", "Grave Moss" }, H(3369, 99.6, { LICHEN, 5.9 }, { SEED2, 1.2 }) },
    { { "Alga estranguladora", "Stranglekelp" }, H(3820, 99.5, { LICHEN, 7.3 }, { SEED2, 1.1 }) },
    { { "Vidarraíz", "Liferoot" }, H(3357, 99.4, { ROSECAP, 9.5 }, { SEED2B, 1.1 }) },
    { { "Pálida", "Fadeleaf" }, H(3818, 99.5, { ROSECAP, 9.7 }, { SEED2B, 1.2 }) },
    { { "Espina de oro", "Goldthorn" }, H(3821, 99.5, { ROSECAP, 9.4 }, { SEED3, 1.1 }) },
    { { "Vibrisa de Khadgar", "Mostacho de Khadgar", "Khadgar's Whisker" }, H(3358, 99.5, { ROSECAP, 9.2 }, { SEED2B, 1.0 }) },
    { { "Invernalia", "Wintersbite" }, H(3819, 99.3, { ROSECAP, 11.1 }, { SEED2B, 1.0 }) },
    { { "Flor de fuego", "Firebloom" }, H(4625, 99.4, { ROSECAP, 8.1 }, { SEED3, 0.9 }) },
    { { "Loto cárdeno", "Loto morado", "Purple Lotus" }, H(8831, 98.9, { 8153, 10.7, "1-3" }, { ROSECAP, 8.6 }, { SEED3, 1.2 }) },
    { { "Lágrimas de Arthas", "Arthas' Tears" }, H(8836, 99.2, { ROSECAP, 6.1 }, { SEED3, 1.1 }) },
    { { "Solea", "Sungrass" }, H(8838, 99.2, { STRANGLER, 11.0 }, { SEED3, 1.0 }) },
    { { "Carolina", "Blindweed" }, H(8839, 99.1, { STRANGLER, 11.3 }, { SEED3, 1.3 }) },
    { { "Champiñón fantasma", "Ghost Mushroom" }, H(8845, 98.2, { STRANGLER, 11.6 }, { SEED3, 1.1 }) },
    { { "Gromsanguina", "Gromsblood" }, H(8846, 98.1, { STRANGLER, 12.5 }, { SEED3, 1.0 }) },
    { { "Sansam dorado", "Golden Sansam" }, H(13464, 99.3, { STRANGLER, 11.4 }, { SEED3, 0.9 }) },
    { { "Hojasueño", "Dreamfoil" }, H(13463, 99.0, { STRANGLER, 11.4 }, { SEED3, 1.1 }) },
    { { "Salviargenta de montaña", "Mountain Silversage" }, H(13465, 99.1, { STRANGLER, 11.7 }, { SEED3, 1.2 }, { DEATHLOTUS, 0.4 }) },
    { { "Flor de peste", "Plaguebloom" }, H(13466, 98.7, { STRANGLER, 12.1 }, { SEED3, 1.3 }) },
    { { "Setelo", "Icecap" }, H(13467, 98.9, { STRANGLER, 11.9 }, { SEED3, 1.1 }) },
    { { "Loto negro", "Black Lotus" }, H(13468, 99.4, { STRANGLER, 12.4 }) },
    -- Hierbas nuevas de Forever (en español aún no sé cómo se llama el nodo: pruebo el nombre de la hierba)
    { { "Demonsage", "Salvia demoníaca" }, H(13465, 93.8, { 248821, 88.4, "1-3" }, { STRANGLER, 12.4 }, { DEATHLOTUS, 7.2 }) },
    { { "Marefoil", "Hojapesadilla" }, H(13463, 92.2, { 248823, 89.5, "1-3" }, { STRANGLER, 11.6 }, { DEATHLOTUS, 6.9 }, { 13468, 0.4 }) },
}
local HERB_NODES = {}   -- nombre del nodo en minúsculas -> lista
for _, e in ipairs(HERB_DATA) do
    for _, name in ipairs(e[1]) do HERB_NODES[name:lower()] = e[2] end
end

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
    v = HERB_NODES[name:lower()]
    if v then return v end
    -- Hierba sin datos: el nodo se llama como la hierba
    local herb = HerbByName(name)
    if herb then return { { herb, "main" } } end
    return nil
end

local KIND_LABEL = { some = "a veces", rare = "raro" }

----------------------------------------------------------------------
-- Probabilidades aprendidas de tus propias recolectas
-- T.db.nodeStats[nombre del nodo] = { n = recolectas, items = { [id] = { hits, qty } } }
----------------------------------------------------------------------
local LEARN_MIN = 5   -- con menos recolectas no damos porcentajes propios

local function Stats(name)
    T.db.nodeStats = T.db.nodeStats or {}
    return T.db.nodeStats[name]
end

-- Apunta lo que hay en la ventana de botín como resultado de recolectar "name"
function N:Learn(name)
    if not name or not GetNumLootItems then return end
    local got = {}
    for i = 1, GetNumLootItems() do
        local ok, id, qty = pcall(function()
            local link = GetLootSlotLink(i)
            local itemID = link and T.ItemIDFromLink(link)
            local _, _, q = GetLootSlotInfo(i)
            return itemID, q
        end)
        if ok and id then got[id] = (got[id] or 0) + ((type(qty) == "number" and qty > 0) and qty or 1) end
    end
    if not next(got) then return end
    T.db.nodeStats = T.db.nodeStats or {}
    local s = T.db.nodeStats[name]
    if not s then s = { n = 0, items = {} }; T.db.nodeStats[name] = s end
    s.n = s.n + 1
    for id, q in pairs(got) do
        local e = s.items[id]
        if not e then e = { hits = 0, qty = 0 }; s.items[id] = e end
        e.hits = e.hits + 1
        e.qty = e.qty + q
    end
end

-- Lo que da un nodo: los datos fijos (Wowhead) completados con lo aprendido.
-- Devuelve la lista y cuántas veces lo has recolectado.
function N:FullDrops(name)
    local base = self:Drops(name)
    if not base then return nil, 0 end
    local s = Stats(name)
    local n = s and s.n or 0
    local learned = n >= LEARN_MIN
    local out, seen = {}, {}
    for _, d in ipairs(base) do
        local id, kind, pct, stack = d[1], d[2], d[3], d[4]
        seen[id] = true
        local mine = false
        if not pct and learned and s.items[id] then
            pct = s.items[id].hits / n * 100
            mine = true
        end
        out[#out + 1] = { id, kind, pct, stack, mine }
    end
    -- Cosas que te han salido y no estaban en la lista (materiales nuevos de Forever...)
    if learned then
        local extra = {}
        for id, e in pairs(s.items) do
            if not seen[id] then
                local pct = e.hits / n * 100
                extra[#extra + 1] = { id, pct >= 20 and "some" or "rare", pct, nil, true }
            end
        end
        table.sort(extra, function(a, b) return a[3] > b[3] end)
        for _, d in ipairs(extra) do out[#out + 1] = d end
    end
    return out, n
end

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
    N.lastHover = { name = text, t = GetTime() }
    pcall(N.SpotWorld, N, text)
    tt:AddLine(" ")
    tt:AddLine("|cffffd100Stonks|r |cff40c0ffForever|r  |cff888888" .. Tr["puede dar:"] .. "|r")
    local full, n = N:FullDrops(text)
    N:AddDropLines(tt, full or drops, n)
    tt:Show()
end

-- "96 %" o "2,7 %" (con decimal solo por debajo del 10 %)
local function Pct(p)
    local s = p >= 10 and ("%d"):format(math.floor(p + 0.5)) or ("%.1f"):format(p)
    if T.lang ~= "en" then s = s:gsub("%.", ",") end
    return s .. "%"
end

-- Líneas "objeto x1-2 (38%) ... precio" de lo que da un nodo
function N:AddDropLines(tt, drops, gathered)
    local anyMine = false
    for _, d in ipairs(drops) do
        local id, kind, pct, stack, mine = d[1], d[2], d[3], d[4], d[5]
        if mine then anyMine = true end
        local _, minPrice = T.Prices:Get(id)
        local name = T.ItemName(id) .. (stack and (" |cffaaaaaax" .. stack .. "|r") or "")
        local tag
        if pct then tag = "  " .. (mine and "|cff40c0ff" or "|cff888888") .. Pct(pct) .. "|r"
        else tag = KIND_LABEL[kind] and ("  |cff888888(" .. Tr[KIND_LABEL[kind]] .. ")|r") or "" end
        local right = minPrice and T.Money(minPrice) or ("|cff888888" .. Tr["sin precio"] .. "|r")
        if kind == "main" then
            tt:AddDoubleLine("  " .. name .. tag, right, 1, 1, 1, 1, 1, 1)
        else
            tt:AddDoubleLine("  " .. name .. tag, right, 0.75, 0.75, 0.75, 1, 1, 1)
        end
    end
    if gathered and gathered > 0 then
        local txt = (Tr["Has recolectado este nodo %d veces"]):format(gathered)
        if gathered < LEARN_MIN then txt = txt .. (Tr[" (con %d calculo tus %%)"]):format(LEARN_MIN)
        elseif anyMine then txt = txt .. Tr["  ·  |cff40c0ffazul|r = tus datos"] end
        tt:AddLine("  " .. txt, 0.55, 0.55, 0.55)
    end
end

local function SafeAdd(tt) pcall(AddNodeLines, tt) end

----------------------------------------------------------------------
-- Nodos recolectados: se apuntan con su posición y se marcan en el mapa
-- T.db.nodes[mapID] = { { x, y, name, kind, count, last }, ... }  (toda la cuenta)
----------------------------------------------------------------------
local SAME_NODE = 60       -- segundos: antes de esto son más golpes al mismo nodo, no otra recolección
local MERGE_DIST = 0.006   -- mismo nodo si está a menos de esto (coordenadas de mapa 0..1)
local recent = {}          -- evita apuntar el mismo nodo dos veces seguidas

function N:Kind(name)
    return VEINS[name] and "mine" or "herb"
end

local function DB()
    T.db.nodes = T.db.nodes or {}
    return T.db.nodes
end

function N:Record(name)
    if not name or not self:Drops(name) then return end
    if recent[name] and GetTime() - recent[name] < 4 then return end
    recent[name] = GetTime()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID then return end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if not ok or not pos then return end
    local x, y = pos:GetXY()
    if not x or not y or (x == 0 and y == 0) then return end
    local list = DB()[mapID] or {}
    DB()[mapID] = list
    for _, n in ipairs(list) do
        if n.name == name and math.abs(n.x - x) < MERGE_DIST and math.abs(n.y - y) < MERGE_DIST then
            if time() - (n.last or 0) >= SAME_NODE then n.count = (n.count or 1) + 1 end
            n.last = time()
            N:RefreshMap()
            T:Fire("NODE_GATHERED", mapID, x, y, n.kind, name)
            return
        end
    end
    list[#list + 1] = { x = x, y = y, name = name, kind = self:Kind(name), count = 1, last = time() }
    N:RefreshMap()
    T:Fire("NODE_GATHERED", mapID, x, y, self:Kind(name), name)
end

function N:Count()
    local n = 0
    for _, list in pairs(DB()) do n = n + #list end
    return n
end

function N:Clear()
    T.db.nodes = {}
    N:RefreshMap()
end

----------------------------------------------------------------------
-- Iconos en el mapa del mundo
----------------------------------------------------------------------
local pins, pinPool = {}, {}
local PIN_SIZE = 16
-- Anillo con el centro hueco: marca el sitio sin tapar el nodo que aparezca
-- (un archivo por grosor, del 1 al 5: los crea tools/make_rings.py)
local RING = "Interface\\AddOns\\StonksForever\\Media\\ring%d.tga"
local RING_COLOR = { mine = { 1, 0.55, 0.1 }, herb = { 0.3, 1, 0.35 } }
local RING_WIDTH = 2
local MINI_SIZE = 20   -- tamaño en el minimapa, aparte del mapa del mundo
N.RING_MAX, N.MINI_MIN, N.MINI_MAX = 5, 14, 32
local look = 0   -- cambia con cada ajuste, para repintar los anillos que ya existen

function N:RingWidth()
    local w = tonumber(T.settings and T.settings.ringWidth) or RING_WIDTH
    return math.max(1, math.min(N.RING_MAX, math.floor(w)))
end

function N:MiniSize()
    local s = tonumber(T.settings and T.settings.miniRingSize) or MINI_SIZE
    return math.max(N.MINI_MIN, math.min(N.MINI_MAX, s))
end

function N:RingColor(kind)
    if not RING_COLOR[kind] then kind = "mine" end
    local c = T.settings and T.settings.ringColor and T.settings.ringColor[kind] or RING_COLOR[kind]
    return c[1], c[2], c[3]
end

function N:PaintRing(tex, kind)
    local r, g, b = N:RingColor(kind)
    tex:SetTexture(RING:format(N:RingWidth()))
    tex:SetVertexColor(r, g, b, 0.95)
end

local function RingChanged()
    look = look + 1
    N:RefreshMap()
    if N.RefreshMinimap then N:RefreshMinimap() end
end

function N:SetRingWidth(w)
    T.settings.ringWidth = math.max(1, math.min(N.RING_MAX, w))
    RingChanged()
end

function N:SetMiniSize(s)
    T.settings.miniRingSize = math.max(N.MINI_MIN, math.min(N.MINI_MAX, s))
    RingChanged()
end

-- Sin color, vuelve al de siempre
function N:SetRingColor(kind, r, g, b)
    T.settings.ringColor = T.settings.ringColor or {}
    T.settings.ringColor[kind] = r and { r, g, b } or nil
    RingChanged()
end

local function PaintRing(pin, n)
    pin.look = look
    N:PaintRing(pin.icon, n.kind)
end

local function NodeIcon(n)
    local d = N:Drops(n.name)
    local id = d and d[1] and d[1][1]
    local icon = id and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    return icon or (n.kind == "mine" and 134708 or 134187)
end

-- Junta en un solo círculo los nodos de un mismo sitio (en un punto pueden salir filones distintos) y los
-- que se pisarían en pantalla. w y h son el tamaño del mapa y dist la distancia, en la misma unidad.
-- Solo afecta al dibujo: lo apuntado sigue por separado.
-- Grupo = { x, y, kind, count, names = { { name, count, last }, ... } }, en el sitio del más recolectado.
function N:Groups(list, w, h, dist)
    local order = {}
    for i, n in ipairs(list) do order[i] = n end
    table.sort(order, function(a, b)
        local ca, cb = a.count or 1, b.count or 1
        if ca ~= cb then return ca > cb end
        if a.x ~= b.x then return a.x < b.x end
        if a.y ~= b.y then return a.y < b.y end
        return a.name < b.name
    end)
    local out, d2 = {}, dist * dist
    for _, n in ipairs(order) do
        local best, bestD
        for _, g in ipairs(out) do
            if g.kind == n.kind then
                local dx, dy = (g.x - n.x) * w, (g.y - n.y) * h
                local d = dx * dx + dy * dy
                if d <= d2 and (not bestD or d < bestD) then best, bestD = g, d end
            end
        end
        if not best then
            best = { x = n.x, y = n.y, kind = n.kind, count = 0, names = {} }
            out[#out + 1] = best
        end
        best.count = best.count + (n.count or 1)
        local e
        for _, o in ipairs(best.names) do if o.name == n.name then e = o; break end end
        if not e then e = { name = n.name, count = 0, last = 0 }; best.names[#best.names + 1] = e end
        e.count, e.last = e.count + (n.count or 1), math.max(e.last, n.last or 0)
    end
    for _, g in ipairs(out) do
        table.sort(g.names, function(a, b)
            if a.count ~= b.count then return a.count > b.count end
            return a.name < b.name
        end)
    end
    return out
end

local function PinTooltip(pin)
    local g = pin.node
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip.stonksNode = true   -- la lista la ponemos aquí: que no la repita AddNodeLines
    for _, n in ipairs(g.names) do
        GameTooltip:AddLine(n.name, 1, 0.82, 0)
        GameTooltip:AddLine((Tr["Recolectado %d veces  ·  última %s"]):format(n.count, T.Ago(n.last)), 0.8, 0.8, 0.8)
    end
    if #g.names > 1 then GameTooltip:AddLine((Tr["Total en este sitio: %d veces"]):format(g.count), 1, 1, 1) end
    -- Lo que puede dar, del que más sale
    local drops, gathered = N:FullDrops(g.names[1].name)
    if drops then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cffffd100Stonks|r |cff40c0ffForever|r  |cff888888" .. (#g.names > 1 and (g.names[1].name .. " ") or "") .. Tr["puede dar:"] .. "|r")
        N:AddDropLines(GameTooltip, drops, gathered)
    end
    GameTooltip:Show()
end

local function GetPin(canvas)
    local pin = table.remove(pinPool)
    if not pin then
        pin = CreateFrame("Frame", nil, canvas)
        pin:SetSize(PIN_SIZE, PIN_SIZE)
        pin.icon = pin:CreateTexture(nil, "ARTWORK")
        pin.icon:SetAllPoints()
        pin:EnableMouse(true)
        pin:SetScript("OnEnter", PinTooltip)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    pin:SetParent(canvas)
    return pin
end

-- Altura a la que se dibuja lo nuestro: por encima de las zonas exploradas, que son otra capa del mapa
function N:PinLevel(map, canvas)
    local level = canvas:GetFrameLevel() + 2000
    local mgr = map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
    if mgr and mgr.GetValidFrameLevel then
        -- La de resaltado va encima de todo el terreno, también del que añade OpenMap
        for _, key in ipairs({ "PIN_FRAME_LEVEL_MAP_EXPLORATION", "PIN_FRAME_LEVEL_MAP_HIGHLIGHT" }) do
            local ok, l = pcall(mgr.GetValidFrameLevel, mgr, key)
            if ok and type(l) == "number" and l > level then level = l end
        end
    end
    return math.min(level + 10, 9000)
end

function N:RefreshMap()
    N.dataVersion = (N.dataVersion or 0) + 1   -- el minimapa se recoloca también
    for _, pin in ipairs(pins) do pin:Hide(); pinPool[#pinPool + 1] = pin end
    wipe(pins)
    local map = WorldMapFrame
    if not map or not map:IsShown() or not T.settings or not N:Shown() then return end
    local canvas = map.GetCanvas and map:GetCanvas()
    local mapID = map.GetMapID and map:GetMapID()
    if not canvas or not mapID then return end
    local list = DB()[mapID]
    if not list then return end
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    local scale = map.GetCanvasScale and map:GetCanvasScale() or 1
    local level = N:PinLevel(map, canvas)
    for _, n in ipairs(N:Groups(list, w * scale, h * scale, PIN_SIZE * 0.8)) do
        local pin = GetPin(canvas)
        pin.node = n
        PaintRing(pin, n)
        pin:SetScale(1 / math.max(scale, 0.01))
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", canvas, "TOPLEFT", n.x * w * scale, -n.y * h * scale)
        pin:SetFrameLevel(level)
        pin:Show()
        pins[#pins + 1] = pin
    end
end

-- Con Herboristería o Minería manda la opción de siempre, común a tus personajes. Sin ninguna
-- de las dos los nodos empiezan apagados, y si los enciendes vale solo para ese personaje.
local gathers = true
function N:Shown()
    if gathers then return T.settings.mapNodes and true or false end
    return T.charDB.mapNodes == true
end

local function NodesChanged()
    if N.mapCheck then N.mapCheck:SetChecked(N:Shown()) end
    N:RefreshMap()
    if N.RefreshMinimap then N:RefreshMinimap() end
    T:Fire("QOL_UPDATED")
end

function N:SetMapNodes(on)
    on = on and true or false
    if gathers then T.settings.mapNodes = on else T.charDB.mapNodes = on end
    NodesChanged()
end

function N:CheckProfessions()
    local now = true   -- si el juego no lo dice, como siempre
    if GetProfessions and GetProfessionInfo then
        local skills = T.Advice:Skills()
        now = (skills[182] or skills[186]) ~= nil   -- Herboristería, Minería
    end
    if now ~= gathers then gathers = now; NodesChanged() end
end
T:On("SKILL_LINES_CHANGED", function() if T.charDB then N:CheckProfessions() end end)

----------------------------------------------------------------------
-- Iconos en el minimapa: se colocan según tu posición, el zoom y el giro
----------------------------------------------------------------------
-- Diámetro en yardas que abarca el minimapa en cada nivel de zoom (0..5)
local MINI_OUTDOOR = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local MINI_INDOOR  = { [0] = 300, 240, 180, 120, 80, 50 }
local DIM = 0.4   -- con una ruta en marcha, lo que no te queda por visitar se ve apagado
local miniPins, miniPool = {}, {}

local function GetMiniPin()
    local pin = table.remove(miniPool)
    if not pin then
        pin = CreateFrame("Frame", nil, Minimap)
        pin.icon = pin:CreateTexture(nil, "ARTWORK")
        pin.icon:SetAllPoints()
        -- Sin ratón: el ratón pasa al minimapa y se ve el tooltip del nodo del juego
        pin:EnableMouse(false)
        pin:SetScript("OnEnter", PinTooltip)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    return pin
end

-- Círculos que se ven ahora en el minimapa (cada uno con su node)
function N:MiniPins() return miniPins end

local function HideMiniPins()
    N.dataVersion = (N.dataVersion or 0) + 1   -- la próxima vez se vuelven a colocar
    for _, pin in ipairs(miniPins) do pin:Hide(); miniPool[#miniPool + 1] = pin end
    wipe(miniPins)
end

-- Cómo se ve ahora el minimapa: escala, giro y forma
local view = {}
function N:MiniView()
    local zoom = Minimap:GetZoom() or 0
    local diam = (IsIndoors and IsIndoors() and MINI_INDOOR or MINI_OUTDOOR)[zoom] or MINI_OUTDOOR[0]
    local radius = diam / 2
    local pxPerYard = Minimap:GetWidth() / diam
    local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
    local facing = 0
    if rotate and GetPlayerFacing then
        local okF, f = pcall(GetPlayerFacing)
        if okF and type(f) == "number" then facing = f else rotate = false end
    end
    view.cosF, view.sinF = math.cos(facing), math.sin(facing)
    view.square = GetMinimapShape and GetMinimapShape() == "SQUARE"
    view.indoors = IsIndoors and IsIndoors() or false
    view.zoom, view.radius, view.pxPerYard, view.rotate, view.facing = zoom, radius, pxPerYard, rotate, facing
    return view
end

local MINI_SAME = 30   -- yardas: más cerca que esto es siempre el mismo sitio
local last, groups = {}, {}
function N:RefreshMinimap()
    N.miniActive = false
    if not Minimap or not Minimap:IsVisible() then return HideMiniPins() end
    if not T.settings or not N:Shown() or T.settings.minimapNodes == false then return HideMiniPins() end
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition and C_Map.GetMapWorldSize) then return HideMiniPins() end
    local mapID = C_Map.GetBestMapForUnit("player")
    local list = mapID and DB()[mapID]
    if not list or #list == 0 then return HideMiniPins() end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if not ok or not pos then return HideMiniPins() end
    local px, py = pos:GetXY()
    if not px or (px == 0 and py == 0) then return HideMiniPins() end
    local mw, mh = C_Map.GetMapWorldSize(mapID)
    if not mw or mw == 0 or not mh or mh == 0 then return HideMiniPins() end
    N.miniActive = true

    local v = N:MiniView()
    local zoom, radius, pxPerYard, rotate, facing = v.zoom, v.radius, v.pxPerYard, v.rotate, v.facing
    local cosF, sinF, square, indoors = v.cosF, v.sinF, v.square, v.indoors
    local w = Minimap:GetWidth()
    -- Si no te has movido ni has cambiado nada, los iconos ya están bien
    if last.map == mapID and last.x == px and last.y == py and last.zoom == zoom and last.f == facing
        and last.n == #list and last.w == w and last.sq == square and last.inside == indoors
        and last.v == N.dataVersion and last.rot == rotate and last.look == look and last.route == N.routeVersion and last.spots == N.spotVersion then return end
    last.map, last.x, last.y, last.zoom, last.f = mapID, px, py, zoom, facing
    last.n, last.w, last.sq, last.inside, last.v, last.rot = #list, w, square, indoors, N.dataVersion, rotate
    last.look, last.route, last.spots = look, N.routeVersion, N.spotVersion
    local size = N:MiniSize()

    -- Los grupos solo cambian con los nodos, el mapa o el zoom, no al moverte
    if groups.map ~= mapID or groups.v ~= N.dataVersion or groups.n ~= #list or groups.scale ~= pxPerYard or groups.size ~= size then
        groups.size = size
        groups.map, groups.v, groups.n, groups.scale = mapID, N.dataVersion, #list, pxPerYard
        groups.list = N:Groups(list, mw, mh, math.max(MINI_SAME, size * 0.8 / pxPerYard))
    end

    local used = 0
    for _, n in ipairs(groups.list) do
        -- Distancia en yardas (x hacia el este, y hacia el norte)
        local dx = (n.x - px) * mw
        local dy = (py - n.y) * mh
        if rotate then
            -- El minimapa gira para que mires hacia arriba: giramos -orientación
            dx, dy = dx * cosF + dy * sinF, -dx * sinF + dy * cosF
        end
        local inside
        if square then inside = math.abs(dx) <= radius and math.abs(dy) <= radius
        else inside = dx * dx + dy * dy <= radius * radius end
        if inside then
            -- Reutilizamos los iconos que ya están (sin esconderlos) para que el tooltip no parpadee
            used = used + 1
            local pin = miniPins[used]
            if not pin then pin = GetMiniPin(); miniPins[used] = pin end
            local spot = N:IsSpotted(mapID, n, mw, mh)
            if pin.node ~= n or pin.look ~= look or pin.spot ~= spot then
                pin.node, pin.spot = n, spot
                PaintRing(pin, n)
                if spot then
                    pin.icon:SetTexture(RING:format(math.min(N.RING_MAX, N:RingWidth() + 1)))
                    pin.icon:SetVertexColor(0.1, 1, 0.1, 1)
                end
                pin.px = spot and size * 1.3 or size
                pin:SetSize(pin.px, pin.px)
            end
            pin.sx, pin.sy = dx * pxPerYard, dy * pxPerYard
            pin:SetAlpha(not spot and T.Route and T.Route:Pending(mapID, n) == false and DIM or 1)
            pin:ClearAllPoints()
            pin:SetPoint("CENTER", Minimap, "CENTER", dx * pxPerYard, dy * pxPerYard)
            pin:SetFrameLevel(Minimap:GetFrameLevel() + 5)
            pin:Show()
        end
    end
    for i = #miniPins, used + 1, -1 do
        local pin = table.remove(miniPins, i)
        pin:Hide(); pin.node = nil
        miniPool[#miniPool + 1] = pin
    end
end

----------------------------------------------------------------------
-- Nodos vistos: el juego no dice a los addons qué puntos hay en el minimapa, pero sí enseña su nombre
-- al pasar el ratón. El círculo de ese sitio se pone verde hasta que lo recolectas o pasas de largo.
----------------------------------------------------------------------
local SPOT_SAME, SPOT_PASS, SPOT_AWAY, SPOT_TIME = 30, 60, 25, 600   -- yardas, yardas, yardas y segundos
local spots = {}   -- { map, x, y, t, close }

local function SpotsChanged() N.spotVersion = (N.spotVersion or 0) + 1 end

local function Yards(s, x, y, w, h)
    local dx, dy = (s.x - x) * w, (s.y - y) * h
    return math.sqrt(dx * dx + dy * dy)
end

function N:IsSpotted(mapID, n, w, h)
    for _, s in ipairs(spots) do
        if s.map == mapID and Yards(s, n.x, n.y, w, h) <= SPOT_SAME then return true end
    end
    return false
end

local function Spot(pin)
    local mapID, n = last.map, pin.node
    for _, s in ipairs(spots) do
        if s.map == mapID and s.x == n.x and s.y == n.y then s.t = GetTime(); return end
    end
    spots[#spots + 1] = { map = mapID, x = n.x, y = n.y, t = GetTime() }
    SpotsChanged()
end

-- Nombre de nodo que enseña el tooltip (en el minimapa puede haber varios, uno por línea), o nil
local function TooltipNode()
    local tt = GameTooltip
    if not tt or not tt:IsShown() then return nil end
    local owner = tt.GetOwner and tt:GetOwner()
    if type(owner) == "table" and owner.node then return nil end   -- es uno de nuestros círculos
    if (tt.GetUnit and tt:GetUnit()) or (tt.GetItem and tt:GetItem()) then return nil end
    local line = _G.GameTooltipTextLeft1
    local text = line and line:GetText()
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return nil end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    for name in text:gmatch("[^\r\n]+") do
        name = name:match("^%s*(.-)%s*$")
        if N:Drops(name) then return name end
    end
end

-- Ratón sobre un punto del minimapa: el círculo que tenga debajo
function N:SpotMinimap()
    if #miniPins == 0 or not (Minimap.IsMouseOver and Minimap:IsMouseOver()) then return end
    local name = TooltipNode()
    if not name then return end
    local cx, cy = Minimap:GetCenter()
    local mx, my = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    mx, my = mx / scale - cx, my / scale - cy
    local kind, best, bestD = N:Kind(name), nil, N:MiniSize() / 2 + 6
    for _, pin in ipairs(miniPins) do
        if pin.node.kind == kind then
            local d = math.sqrt((pin.sx - mx) ^ 2 + (pin.sy - my) ^ 2)
            if d <= bestD then best, bestD = pin, d end
        end
    end
    if best then Spot(best) end
end

-- Ratón sobre un filón o hierba en el mundo: el círculo cercano donde ya has recolectado eso mismo
function N:SpotWorld(name)
    if #miniPins == 0 or (Minimap.IsMouseOver and Minimap:IsMouseOver()) then return end
    local best, bestD = nil, SPOT_PASS * Minimap:GetWidth() / (2 * N:MiniView().radius)
    for _, pin in ipairs(miniPins) do
        for _, e in ipairs(pin.node.names) do
            local d = math.sqrt(pin.sx ^ 2 + pin.sy ^ 2)
            if e.name == name and d <= bestD then best, bestD = pin, d end
        end
    end
    if best then Spot(best) end
end

-- Quita los que has dejado atrás o llevan demasiado tiempo
function N:CheckSpots()
    if #spots == 0 then return end
    local mapID = C_Map.GetBestMapForUnit("player")
    local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    local w, h
    if pos then w, h = C_Map.GetMapWorldSize(mapID) end
    for i = #spots, 1, -1 do
        local s, gone = spots[i], false
        if GetTime() - s.t > SPOT_TIME then gone = true
        elseif s.map == mapID and w and w > 0 then
            local x, y = pos:GetXY()
            local d = x and Yards(s, x, y, w, h)
            if d and d <= SPOT_PASS and d < (s.close or math.huge) then s.close = d end
            gone = d and s.close and d > s.close + SPOT_AWAY
        end
        if gone then table.remove(spots, i); SpotsChanged() end
    end
end

T:Listen("NODE_GATHERED", function(mapID, x, y)
    if #spots == 0 then return end
    local w, h = C_Map.GetMapWorldSize(mapID)
    if not w then return end
    for i = #spots, 1, -1 do
        if spots[i].map == mapID and Yards(spots[i], x, y, w, h) <= SPOT_SAME + 15 then table.remove(spots, i); SpotsChanged() end
    end
end)

-- Casilla en el propio mapa para encender o apagar los nodos
local function BuildMapToggle()
    local map = WorldMapFrame
    if not map or N.mapCheck then return end
    local anchor = map.ScrollContainer or map
    local cb = CreateFrame("CheckButton", nil, map, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    cb:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", -120, -2)
    cb:SetFrameLevel((anchor:GetFrameLevel() or 1) + 50)
    local label = cb.Text or cb.text or cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if not cb.Text and not cb.text then label:SetPoint("LEFT", cb, "RIGHT", 2, 0) end
    label:SetText(Tr["Nodos Stonks"])
    cb:SetChecked(N:Shown())
    cb:SetScript("OnClick", function(self) N:SetMapNodes(self:GetChecked()) end)
    cb:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(Tr["Nodos Stonks"])
        GameTooltip:AddLine((Tr["Muestra los filones y hierbas que has recolectado (%d apuntados)."]):format(N:Count()), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    N.mapCheck = cb
end

T:OnInit(function()
    -- Precargar nombres de las hierbas y de lo que dan los filones (un rato después
    -- de entrar, para no sumarse a la carga del juego)
    if C_Item and C_Item.RequestLoadItemDataByID then C_Timer.After(20, function()
        local seen = {}
        for _, id in ipairs(HERBS) do seen[id] = true end
        for _, list in pairs(VEINS) do for _, d in ipairs(list) do seen[d[1]] = true end end
        for _, list in pairs(HERB_NODES) do for _, d in ipairs(list) do seen[d[1]] = true end end
        for id in pairs(seen) do C_Item.RequestLoadItemDataByID(id) end
    end) end
    GameTooltip:HookScript("OnShow", SafeAdd)
    GameTooltip:HookScript("OnTooltipCleared", function(tt) tt.stonksNode = nil end)
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and TooltipDataProcessor.AllTypes then
        TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes, function(tt)
            if tt == GameTooltip then SafeAdd(tt) end
        end)
    end

    -- Apuntar el nodo al recolectarlo
    if T.settings.mapNodes == nil then T.settings.mapNodes = true end
    N:CheckProfessions()
    C_Timer.After(5, function() N:CheckProfessions() end)   -- al entrar, el juego puede tardar en tenerlas
    local sentName, sentGUID
    T:OnUnit("UNIT_SPELLCAST_SENT", "player", function(unit, target, castGUID)
        if unit ~= "player" then return end
        sentName, sentGUID = nil, nil
        local ok, known = pcall(function()
            return type(target) == "string" and not (issecretvalue and issecretvalue(target)) and N:Drops(target) ~= nil
        end)
        if ok and known then sentName, sentGUID = target, castGUID end
    end)
    T:OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", function(unit, castGUID)
        if unit ~= "player" or not sentName then return end
        if sentGUID and castGUID and castGUID ~= sentGUID then return end
        local name = sentName
        sentName, sentGUID = nil, nil
        N:Record(name)
        N.pendingGather = { name = name, t = GetTime() }
    end)
    -- Por si el cliente no avisa del lanzamiento: el último nodo que miraste, al abrirse el botín
    T:Listen("LOOT_CONTENTS", function()
        -- Recolecta detectada por el hechizo: aprendemos del botín
        local pg = N.pendingGather
        N.pendingGather = nil
        if pg and GetTime() - pg.t < 6 then N:Learn(pg.name); return end
        local h = N.lastHover
        if not h or GetTime() - h.t > 6 then return end
        -- Solo si el botín viene de un objeto del mundo (no de un bicho)
        local fromObject = false
        if GetLootSourceInfo and GetNumLootItems then
            for i = 1, GetNumLootItems() do
                local ok, isObj = pcall(function()
                    local guid = GetLootSourceInfo(i)
                    return type(guid) == "string" and guid:find("^GameObject") ~= nil
                end)
                if ok and isObj then fromObject = true; break end
            end
        end
        if fromObject then N:Record(h.name); N:Learn(h.name) end
    end)

    -- Minimapa: se recoloca a menudo mientras te mueves o giras
    if T.settings.minimapNodes == nil then T.settings.minimapNodes = true end
    if Minimap then
        local acc = 0
        local ticker = CreateFrame("Frame")
        ticker:SetScript("OnUpdate", function(_, elapsed)
            acc = acc + elapsed
            if acc < (N.miniActive and 0.1 or 1) then return end
            acc = 0
            if N.miniActive then pcall(N.SpotMinimap, N); pcall(N.CheckSpots, N) end
            local ok = pcall(N.RefreshMinimap, N)
            if not ok then HideMiniPins() end
        end)
    end

    -- Mapa del mundo
    if WorldMapFrame then
        BuildMapToggle()
        WorldMapFrame:HookScript("OnShow", function() N:RefreshMap() end)
        if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", function() N:RefreshMap() end) end
        if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function() N:RefreshMap() end) end
        if WorldMapFrame.OnCanvasSizeChanged then hooksecurefunc(WorldMapFrame, "OnCanvasSizeChanged", function() N:RefreshMap() end) end
    end
end)
