-- StonksForever: consejos de farmeo
-- Dos fuentes:
--   1) Tus propias zonas: oro por hora medido mientras juegas (lo más fiable).
--   2) El mercado: qué material recolectable vale más para tu profesión,
--      tu habilidad y tu nivel.
local _, T = ...
local Tr = T.Tr

local Adv = {}
T.Advice = Adv

-- Mínimo de tiempo en una zona para dar su oro/hora como fiable
Adv.MIN_ZONE_SECS = 15 * 60
-- Con menos unidades a la venta, avisamos de que el mercado es pequeño
local THIN = 20

-- Líneas de profesión del juego
local MINING, HERBALISM, SKINNING = 186, 182, 393
Adv.PROF_NAMES = { [MINING] = "Minería", [HERBALISM] = "Herboristería", [SKINNING] = "Desuello" }

-- Materiales recolectables: { itemID, profesión, habilidad necesaria }
-- Para el desuello, la habilidad depende del nivel de los bichos (aprox.)
local GATHER = {
    -- Minería
    { 2770, MINING, 1 },     -- Mena de cobre
    { 2771, MINING, 65 },    -- Mena de estaño
    { 2775, MINING, 75 },    -- Mena de plata
    { 2772, MINING, 125 },   -- Mena de hierro
    { 2776, MINING, 155 },   -- Mena de oro
    { 3858, MINING, 175 },   -- Mena de mitril
    { 7911, MINING, 230 },   -- Mena de veraplata
    { 10620, MINING, 245 },  -- Mena de torio
    -- Herboristería
    { 2447, HERBALISM, 1 },    -- Flor de paz
    { 765, HERBALISM, 1 },     -- Hojaplata
    { 2449, HERBALISM, 15 },   -- Raíz de tierra
    { 785, HERBALISM, 50 },    -- Marregal
    { 2450, HERBALISM, 70 },   -- Brezospina
    { 3820, HERBALISM, 85 },   -- Alga estranguladora
    { 2453, HERBALISM, 100 },  -- Hierba cardenal
    { 3355, HERBALISM, 115 },  -- Acérita salvaje
    { 3369, HERBALISM, 120 },  -- Musgo de tumba
    { 3356, HERBALISM, 125 },  -- Sangrerregia
    { 3357, HERBALISM, 150 },  -- Raíz de vida
    { 3818, HERBALISM, 160 },  -- Hojamustia
    { 3821, HERBALISM, 170 },  -- Espina de oro
    { 3358, HERBALISM, 185 },  -- Mostacho de Khadgar
    { 3819, HERBALISM, 195 },  -- Ateria invernal
    { 4625, HERBALISM, 205 },  -- Flor de fuego
    { 8831, HERBALISM, 210 },  -- Loto cárdeno
    { 8836, HERBALISM, 220 },  -- Lágrimas de Arthas
    { 8838, HERBALISM, 230 },  -- Solea
    { 8839, HERBALISM, 235 },  -- Hierba ciega
    { 8845, HERBALISM, 245 },  -- Champiñón fantasma
    { 8846, HERBALISM, 250 },  -- Gromsangre
    { 13464, HERBALISM, 260 }, -- Sansam dorado
    { 13463, HERBALISM, 270 }, -- Hojasueño
    { 13465, HERBALISM, 280 }, -- Salvia de montaña
    { 13466, HERBALISM, 285 }, -- Flor de peste
    { 13467, HERBALISM, 290 }, -- Setelo
    { 13468, HERBALISM, 300 }, -- Loto negro
    -- Desuello
    { 2318, SKINNING, 1 },     -- Cuero ligero
    { 2319, SKINNING, 100 },   -- Cuero medio
    { 4234, SKINNING, 150 },   -- Cuero pesado
    { 4304, SKINNING, 200 },   -- Cuero grueso
    { 8170, SKINNING, 250 },   -- Cuero basto
}

-- Telas: las sueltan los humanoides según su nivel { itemID, nivelMin, nivelMax }
local CLOTH = {
    { 2589, 1, 20 },    -- Paño de lino
    { 2592, 15, 30 },   -- Paño de lana
    { 4306, 25, 45 },   -- Paño de seda
    { 4338, 35, 55 },   -- Paño de tejido mágico
    { 14047, 48, 60 },  -- Paño de runas
}

-- Tus profesiones de recolección: { [línea] = habilidad }
function Adv:Skills()
    local out = {}
    if not GetProfessions or not GetProfessionInfo then return out end
    local p1, p2 = GetProfessions()
    for _, idx in pairs({ p1, p2 }) do
        local ok, name, _, skill, _, _, _, line = pcall(GetProfessionInfo, idx)
        if ok and line and Adv.PROF_NAMES[line] then out[line] = skill or 0 end
    end
    return out
end

function Adv:ProfName(line)
    if GetProfessions and GetProfessionInfo then
        local p1, p2 = GetProfessions()
        for _, idx in pairs({ p1, p2 }) do
            local ok, name, _, _, _, _, _, l = pcall(GetProfessionInfo, idx)
            if ok and l == line and name then return name end
        end
    end
    return Tr[Adv.PROF_NAMES[line]]
end

local function Value(itemID)
    local v = T.Analysis:RawValue(itemID)
    local _, _, _, qty = T.Prices:Get(itemID)
    return v, qty
end

----------------------------------------------------------------------
-- Nivel de la zona en la que estás
-- 1) Los niveles de WoW Forever sacados de Wowhead (por nombre de zona).
-- 2) Lo que diga el juego (C_Map.GetMapLevels), si da un rango concreto.
-- 3) La tabla por id de mapa (niveles clásicos de cada zona).
-- 4) Si no se sabe, tu nivel ± 3.
-- Los addons no pueden conectarse a internet (ni a Wowhead), así que los
-- datos van dentro del addon.
----------------------------------------------------------------------
local ZONE_LEVELS = {
    -- Ids del cliente moderno
    [1] = { 1, 10 }, [7] = { 1, 10 }, [18] = { 1, 10 }, [27] = { 1, 10 }, [37] = { 1, 10 }, [57] = { 1, 10 },
    [94] = { 1, 10 }, [97] = { 1, 10 },
    [10] = { 10, 25 }, [52] = { 10, 20 }, [48] = { 10, 20 }, [21] = { 10, 20 }, [62] = { 10, 20 },
    [95] = { 10, 20 }, [106] = { 10, 20 },
    [49] = { 15, 25 }, [65] = { 15, 27 }, [63] = { 18, 30 }, [47] = { 18, 30 }, [56] = { 20, 30 },
    [25] = { 20, 30 }, [199] = { 20, 30 }, [64] = { 25, 35 }, [14] = { 30, 40 }, [66] = { 30, 40 },
    [50] = { 30, 40 }, [210] = { 35, 45 }, [70] = { 35, 45 }, [15] = { 35, 45 }, [51] = { 35, 45 },
    [69] = { 40, 50 }, [26] = { 40, 50 }, [71] = { 40, 50 }, [32] = { 43, 50 }, [76] = { 45, 55 },
    [17] = { 45, 55 }, [78] = { 48, 55 }, [77] = { 48, 55 }, [36] = { 50, 58 }, [22] = { 51, 58 },
    [23] = { 53, 60 }, [83] = { 53, 60 }, [81] = { 55, 60 }, [42] = { 55, 60 },
    -- Ids del cliente clásico
    [1411] = { 1, 10 }, [1412] = { 1, 10 }, [1420] = { 1, 10 }, [1426] = { 1, 10 }, [1429] = { 1, 10 }, [1438] = { 1, 10 },
    [1413] = { 10, 25 }, [1436] = { 10, 20 }, [1432] = { 10, 20 }, [1421] = { 10, 20 }, [1439] = { 10, 20 },
    [1433] = { 15, 25 }, [1442] = { 15, 27 }, [1440] = { 18, 30 }, [1431] = { 18, 30 }, [1437] = { 20, 30 },
    [1424] = { 20, 30 }, [1441] = { 25, 35 }, [1416] = { 30, 40 }, [1417] = { 30, 40 }, [1443] = { 30, 40 },
    [1434] = { 30, 45 }, [1445] = { 35, 45 }, [1418] = { 35, 45 }, [1435] = { 35, 45 }, [1444] = { 40, 50 },
    [1425] = { 40, 50 }, [1446] = { 40, 50 }, [1427] = { 43, 50 }, [1447] = { 45, 55 }, [1419] = { 45, 55 },
    [1449] = { 48, 55 }, [1448] = { 48, 55 }, [1428] = { 50, 58 }, [1422] = { 51, 58 }, [1423] = { 53, 60 },
    [1452] = { 53, 60 }, [1451] = { 55, 60 }, [1430] = { 55, 60 },
}

-- Niveles de las zonas de WoW Forever según Wowhead (wowhead.com/forever/zones),
-- por nombre en español y en inglés. Es lo primero que se mira: incluye las zonas
-- nuevas del servidor (Clarofluvial, Isla de Zephras...).
local ZONE_BY_NAME = {
    ["Clarofluvial"] = { 36, 44 },
    ["Riverglades"] = { 36, 44 },
    ["Monasterio Escarlata"] = { 26, 45 },
    ["Scarlet Monastery"] = { 26, 45 },
    ["Castillo de Colmillo Oscuro"] = { 22, 30 },
    ["Shadowfang Keep"] = { 22, 30 },
    ["Desolace"] = { 30, 39 },
    ["Vega de Tuercespina"] = { 30, 50 },
    ["Stranglethorn Vale"] = { 30, 50 },
    ["Las Minas de la Muerte"] = { 15, 25 },
    ["The Deadmines"] = { 15, 25 },
    ["Cumbre de Roca Negra"] = { 55, 60 },
    ["Blackrock Spire"] = { 55, 60 },
    ["Azshara"] = { 42, 55 },
    ["Horado Rajacieno"] = { 32, 42 },
    ["Razorfen Kraul"] = { 32, 42 },
    ["Cavernas de Brazanegra"] = { 22, 32 },
    ["Blackfathom Deeps"] = { 22, 32 },
    ["Marjal Revolcafango"] = { 36, 61 },
    ["Dustwallow Marsh"] = { 36, 61 },
    ["Tierras del Interior"] = { 41, 56 },
    ["The Hinterlands"] = { 41, 56 },
    ["Feralas"] = { 41, 60 },
    ["Zul'Farrak"] = { 46, 56 },
    ["Los Humedales"] = { 20, 30 },
    ["Wetlands"] = { 20, 30 },
    ["Vallefresno"] = { 19, 30 },
    ["Ashenvale"] = { 19, 30 },
    ["Uldaman"] = { 42, 52 },
    ["El Templo de Atal'Hakkar"] = { 50, 60 },
    ["The Temple of Atal'Hakkar"] = { 50, 60 },
    ["Frondavil"] = { 47, 54 },
    ["Felwood"] = { 47, 54 },
    ["Tierras Inhóspitas"] = { 36, 45 },
    ["Badlands"] = { 36, 45 },
    ["Cuevas de los Lamentos"] = { 17, 27 },
    ["Wailing Caverns"] = { 17, 27 },
    ["Tierras Altas de Arathi"] = { 30, 40 },
    ["Arathi Highlands"] = { 30, 40 },
    ["Tanaris"] = { 40, 50 },
    ["Laderas de Trabalomas"] = { 20, 31 },
    ["Hillsbrad Foothills"] = { 20, 31 },
    ["Maraudon"] = { 42, 52 },
    ["Sierra Espolón"] = { 15, 25 },
    ["Stonetalon Mountains"] = { 15, 25 },
    ["Isla de Zephras"] = { 1, 12 },
    ["Zephras Isle"] = { 1, 12 },
    ["La Masacre"] = { 44, 54 },
    ["Dire Maul"] = { 44, 54 },
    ["Profundidades de Roca Negra"] = { 52, 60 },
    ["Blackrock Depths"] = { 52, 60 },
    ["Zahúrda Rajacieno"] = { 37, 47 },
    ["Razorfen Downs"] = { 37, 47 },
    ["Cuna del Invierno"] = { 55, 60 },
    ["Winterspring"] = { 55, 60 },
    ["Tierras de la Peste del Oeste"] = { 46, 57 },
    ["Western Plaguelands"] = { 46, 57 },
    ["Pantano de las Penas"] = { 36, 43 },
    ["Swamp of Sorrows"] = { 36, 43 },
    ["Los Baldíos"] = { 10, 33 },
    ["The Barrens"] = { 10, 33 },
    ["Las Mazmorras"] = { 22, 32 },
    ["The Stockade"] = { 22, 32 },
    ["Gnomeregan"] = { 26, 36 },
    ["La Garganta de Fuego"] = { 43, 56 },
    ["Searing Gorge"] = { 43, 56 },
    ["Stratholme"] = { 48, 58 },
    ["Tierras de la Peste del Este"] = { 54, 59 },
    ["Eastern Plaguelands"] = { 54, 59 },
    ["Bosque del Ocaso"] = { 10, 30 },
    ["Duskwood"] = { 10, 30 },
    ["Scholomance"] = { 55, 60 },
    ["Las Mil Agujas"] = { 6, 35 },
    ["Thousand Needles"] = { 6, 35 },
    ["Páramos de Poniente"] = { 9, 18 },
    ["Westfall"] = { 9, 18 },
    ["Cráter de Un'Goro"] = { 48, 55 },
    ["Un'Goro Crater"] = { 48, 55 },
    ["Montañas Crestagrana"] = { 15, 25 },
    ["Redridge Mountains"] = { 15, 25 },
    ["Loch Modan"] = { 10, 18 },
    ["Montañas de Alterac"] = { 27, 39 },
    ["Alterac Mountains"] = { 27, 39 },
    ["Las Tierras Devastadas"] = { 46, 63 },
    ["Blasted Lands"] = { 46, 63 },
    ["Claro de la Luna"] = { 15, 15 },
    ["Moonglade"] = { 15, 15 },
    ["Las Estepas Ardientes"] = { 50, 59 },
    ["Burning Steppes"] = { 50, 59 },
    ["Bosque de Argénteos"] = { 10, 20 },
    ["Silverpine Forest"] = { 10, 20 },
    ["Sima Ígnea"] = { 15, 25 },
    ["Ragefire Chasm"] = { 15, 25 },
    ["Silithus"] = { 55, 59 },
    ["Costa Oscura"] = { 11, 19 },
    ["Darkshore"] = { 11, 19 },
    ["Paso de la Muerte"] = { 50, 60 },
    ["Deadwind Pass"] = { 50, 60 },
    ["Claros de Tirisfal"] = { 1, 12 },
    ["Tirisfal Glades"] = { 1, 12 },
    ["Bosque de Elwynn"] = { 1, 10 },
    ["Elwynn Forest"] = { 1, 10 },
    ["Mulgore"] = { 1, 10 },
    ["Dun Morogh"] = { 1, 12 },
    ["Teldrassil"] = { 1, 11 },
    ["Durotar"] = { 1, 10 },
    ["Núcleo de Magma"] = { 60, 60 },
    ["Molten Core"] = { 60, 60 },
    ["Zul'Gurub"] = { 60, 60 },
    ["Ahn'Qiraj"] = { 60, 60 },
    ["Naxxramas"] = { 60, 60 },
    ["Guarida de Alanegra"] = { 60, 60 },
    ["Blackwing Lair"] = { 60, 60 },
    ["Ruinas de Ahn'Qiraj"] = { 60, 60 },
    ["Ruins of Ahn'Qiraj"] = { 60, 60 },
    ["Templo Sumergido"] = { 50, 60 },
    ["Sunken Temple"] = { 50, 60 },
}

-- Mazmorras de WoW Forever (wowhead.com/forever/guide/dungeons-overview-locations-details),
-- incluidas las 9 nuevas. Las que no estén aquí se reconocen igual al entrar (IsInInstance).
local DUNGEON_NAMES = {
    ["Monasterio Escarlata"] = true,
    ["Castillo de Colmillo Oscuro"] = true,
    ["Las Minas de la Muerte"] = true,
    ["Cumbre de Roca Negra"] = true,
    ["Horado Rajacieno"] = true,
    ["Cavernas de Brazanegra"] = true,
    ["Zul'Farrak"] = true,
    ["Uldaman"] = true,
    ["El Templo de Atal'Hakkar"] = true,
    ["Cuevas de los Lamentos"] = true,
    ["Maraudon"] = true,
    ["La Masacre"] = true,
    ["Profundidades de Roca Negra"] = true,
    ["Zahúrda Rajacieno"] = true,
    ["Las Mazmorras"] = true,
    ["Gnomeregan"] = true,
    ["Stratholme"] = true,
    ["Scholomance"] = true,
    ["Sima Ígnea"] = true,
    ["Templo Sumergido"] = true,
    ["Núcleo de Magma"] = true,
    ["Zul'Gurub"] = true,
    ["Ahn'Qiraj"] = true,
    ["Naxxramas"] = true,
    ["Guarida de Alanegra"] = true,
    ["Ruinas de Ahn'Qiraj"] = true,
    ["Ruinas de Lordaeron"] = true,
    ["Scarlet Monastery"] = true,
    ["Shadowfang Keep"] = true,
    ["The Deadmines"] = true,
    ["Blackrock Spire"] = true,
    ["Lower Blackrock Spire"] = true,
    ["Upper Blackrock Spire"] = true,
    ["Razorfen Kraul"] = true,
    ["Blackfathom Deeps"] = true,
    ["The Temple of Atal'Hakkar"] = true,
    ["Sunken Temple"] = true,
    ["Wailing Caverns"] = true,
    ["Dire Maul"] = true,
    ["Blackrock Depths"] = true,
    ["Razorfen Downs"] = true,
    ["The Stockade"] = true,
    ["Ragefire Chasm"] = true,
    ["Molten Core"] = true,
    ["Blackwing Lair"] = true,
    ["Ruins of Ahn'Qiraj"] = true,
    ["The Hall of Thanes"] = true,
    ["Hall of Thanes"] = true,
    ["Ruins of Lordaeron"] = true,
    ["Excavation Site"] = true,
    ["City of Dalaran"] = true,
    ["The Drowned City"] = true,
    ["Krol'dok Stronghold"] = true,
    ["Alcaz Prison"] = true,
    ["Blackmaw Hold"] = true,
    ["Shaper's Terrace"] = true,
}
-- Niveles de las mazmorras nuevas (la lista de zonas de Wowhead no las trae)
for name, r in pairs({
    ["Ruinas de Lordaeron"] = { 15, 20 },
    ["Ruins of Lordaeron"] = { 15, 20 },
    ["The Hall of Thanes"] = { 13, 18 },
    ["Hall of Thanes"] = { 13, 18 },
    ["Excavation Site"] = { 24, 29 },
    ["City of Dalaran"] = { 28, 33 },
    ["The Drowned City"] = { 35, 40 },
    ["Krol'dok Stronghold"] = { 40, 45 },
    ["Alcaz Prison"] = { 48, 53 },
    ["Blackmaw Hold"] = { 55, 60 },
    ["Shaper's Terrace"] = { 58, 60 },
    ["Lower Blackrock Spire"] = { 55, 60 },
    ["Upper Blackrock Spire"] = { 58, 60 },
}) do ZONE_BY_NAME[name] = ZONE_BY_NAME[name] or r end

function Adv:IsDungeon(name, kind)
    return kind == "dungeon" or kind == "raid" or DUNGEON_NAMES[name] or false
end

-- Sube por el mapa hasta llegar a la zona (no la subzona ni el continente)
local function ZoneMapID()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local id = C_Map.GetBestMapForUnit("player")
    local ZONE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
    for _ = 1, 6 do
        if not id then return nil end
        local info = C_Map.GetMapInfo(id)
        if not info then return id end
        if info.mapType == ZONE or ZONE_LEVELS[id] then return id end
        if not info.parentMapID or info.parentMapID == 0 then return id end
        id = info.parentMapID
    end
    return id
end

-- Zona actual: nombre, nivel mínimo, nivel máximo y de dónde sale el dato
function Adv:CurrentZone()
    local name = GetRealZoneText and GetRealZoneText() or "?"
    local w = ZONE_BY_NAME[name]
    if w then return name, w[1], w[2], "wowhead" end
    local mapID = ZoneMapID()
    if mapID and C_Map.GetMapLevels then
        local ok, lo, hi = pcall(C_Map.GetMapLevels, mapID)
        if ok and lo and hi and lo > 0 and hi >= lo and hi - lo <= 25 then
            return name, lo, hi, "game"
        end
    end
    local t = mapID and ZONE_LEVELS[mapID]
    if t then return name, t[1], t[2], "table" end
    local lvl = UnitLevel("player") or 1
    return name, math.max(1, lvl - 3), lvl + 3, "player"
end

-- Niveles de zona donde se encuentra cada material recolectable (aprox. clásico)
local MAT_ZONE = {
    [2770] = { 1, 25 }, [2771] = { 10, 35 }, [2775] = { 15, 40 }, [2772] = { 25, 45 }, [2776] = { 30, 50 },
    [3858] = { 35, 55 }, [7911] = { 40, 60 }, [10620] = { 45, 60 },
    [2447] = { 1, 15 }, [765] = { 1, 15 }, [2449] = { 5, 20 }, [785] = { 10, 25 }, [2450] = { 15, 30 },
    [3820] = { 15, 40 }, [2453] = { 18, 30 }, [3355] = { 25, 40 }, [3369] = { 25, 40 }, [3356] = { 25, 40 },
    [3357] = { 30, 45 }, [3818] = { 30, 45 }, [3821] = { 35, 50 }, [3358] = { 35, 50 }, [3819] = { 35, 45 },
    [4625] = { 40, 55 }, [8831] = { 40, 55 }, [8836] = { 45, 55 }, [8838] = { 45, 58 }, [8839] = { 45, 55 },
    [8845] = { 45, 55 }, [8846] = { 45, 60 }, [13464] = { 48, 60 }, [13463] = { 50, 60 }, [13465] = { 52, 60 },
    [13466] = { 52, 60 }, [13467] = { 55, 60 }, [13468] = { 58, 60 },
    [2318] = { 1, 20 }, [2319] = { 20, 30 }, [4234] = { 30, 40 }, [4304] = { 40, 50 }, [8170] = { 50, 60 },
}

local function Overlap(a1, a2, b1, b2) return a1 <= b2 and b1 <= a2 end

-- Materiales con su estado para ti
-- status: "now" (puedes recogerlo ya), "next" (te falta habilidad/nivel), "noprof" (no tienes la profesión)
function Adv:Materials()
    local skills = self:Skills()
    local level = UnitLevel("player") or 1
    local list = {}
    -- Zona actual: qué materiales salen aquí (por nivel de zona o porque ya los recogiste)
    local zname, zlo, zhi = self:CurrentZone()
    local seen = {}
    for _, c in pairs({ T.charDB }) do
        local z = c.zones and c.zones[zname]
        if z then for id in pairs(z.items or {}) do seen[id] = true end end
    end
    for _, g in ipairs(GATHER) do
        local id, line, req = g[1], g[2], g[3]
        local v, qty = Value(id)
        local skill = skills[line]
        local status = not skill and "noprof" or (skill >= req and "now" or "next")
        local r = MAT_ZONE[id]
        list[#list + 1] = {
            itemID = id, value = v, qty = qty, line = line, req = req, skill = skill, status = status,
            source = self:ProfName(line) .. " " .. req,
            seenHere = seen[id], inZone = seen[id] or (r and Overlap(r[1], r[2], zlo, zhi)) or false,
        }
    end
    for _, c in ipairs(CLOTH) do
        local id, lo, hi = c[1], c[2], c[3]
        local v, qty = Value(id)
        local status = (level >= lo and level <= hi + 8) and "now" or (level < lo and "next" or "old")
        list[#list + 1] = {
            itemID = id, value = v, qty = qty, minLevel = lo, maxLevel = hi, status = status, cloth = true,
            source = (Tr["Humanoides nivel %d-%d"]):format(lo, hi),
            seenHere = seen[id], inZone = seen[id] or Overlap(lo, hi, zlo, zhi),
        }
    end
    local order = { now = 1, next = 2, noprof = 3, old = 4 }
    table.sort(list, function(a, b)
        if a.inZone ~= b.inZone then return a.inZone end
        if order[a.status] ~= order[b.status] then return order[a.status] < order[b.status] end
        if a.status == "next" and not a.cloth and not b.cloth and a.req ~= b.req then return a.req < b.req end
        return (a.value or 0) > (b.value or 0)
    end)
    return list
end

-- Valor total de una zona: oro despojado + objetos a precio de hoy
function Adv:ZoneValue(z)
    local items = 0
    for id, n in pairs(z.items) do
        local v = T.Analysis:RawValue(id)
        if v then items = items + v * n end
    end
    return z.gold + items, items
end

function Adv:Zones()
    local list = {}
    for name, z in pairs(T.Ledger:ZoneStats()) do
        if z.secs > 0 or z.gold > 0 or next(z.items) then
            local total, items = self:ZoneValue(z)
            local perHour = z.secs >= 60 and total / (z.secs / 3600) or nil
            list[#list + 1] = { name = name, secs = z.secs, gold = z.gold, items = items, total = total,
                perHour = perHour, reliable = z.secs >= self.MIN_ZONE_SECS, last = z.last,
                dungeon = self:IsDungeon(name, z.kind) }
        end
    end
    table.sort(list, function(a, b)
        if a.reliable ~= b.reliable then return a.reliable end
        return (a.perHour or 0) > (b.perHour or 0)
    end)
    return list
end

local function Fmt(id) return T.ItemName(id) end

----------------------------------------------------------------------
-- Reventa: objetos que venden los NPC y en la subasta se pagan más caros
-- El addon aprende qué vende cada vendedor (y a qué precio) cuando abres
-- su ventana. Solo cuenta lo que se compra con oro.
----------------------------------------------------------------------
local function VendorDB()
    T.realmDB.vendor = T.realmDB.vendor or {}
    return T.realmDB.vendor
end

local function MerchantItem(i)
    local price, qty, avail, ext
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local info = C_MerchantFrame.GetItemInfo(i)
        if info then price, qty, avail, ext = info.price, info.stackCount, info.numAvailable, info.hasExtendedCost end
    elseif GetMerchantItemInfo then
        local _
        _, _, price, qty, avail, _, _, ext = GetMerchantItemInfo(i)
    end
    local id = GetMerchantItemID and GetMerchantItemID(i)
    if not id and GetMerchantItemLink then id = T.ItemIDFromLink(GetMerchantItemLink(i)) end
    return id, price, qty, avail, ext
end

local function ScanMerchant()
    if not T.realmDB or not GetMerchantNumItems then return end
    local n = GetMerchantNumItems() or 0
    if n == 0 then return end
    local db = VendorDB()
    local npc = UnitName("npc") or "?"
    local zone = GetRealZoneText and GetRealZoneText() or "?"
    for i = 1, n do
        local ok, id, price, qty, avail, ext = pcall(MerchantItem, i)
        if ok and id and price and price > 0 and not ext and not T.IsSecret(price) then
            local unit = price / math.max(1, qty or 1)
            local v = db[id]
            -- Nos quedamos con el vendedor más barato (o actualizamos el mismo)
            if not v or unit < v.price or v.npc == npc then
                db[id] = { price = unit, npc = npc, zone = zone, limited = (avail or -1) >= 0 or nil, seen = time() }
            end
        end
    end
end
T:On("MERCHANT_SHOW", function() C_Timer.After(0.3, ScanMerchant) end)
T:On("MERCHANT_UPDATE", ScanMerchant)

-- Lo que sabemos de quién vende un objeto: { price, npc, zone, limited } o nil
function Adv:VendorSource(itemID)
    return T.realmDB and T.realmDB.vendor and T.realmDB.vendor[itemID]
end

function Adv:VendorCount()
    local n = 0
    for _ in pairs(T.realmDB and T.realmDB.vendor or {}) do n = n + 1 end
    return n
end

-- Armas (2) y armaduras (4) de vendedor no se revenden: su precio en subasta
-- es engañoso (piezas sueltas, nadie las compra), así que no las contamos
local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local SKIP_CLASSES = { [2] = true, [4] = true }
local function IsGear(itemID)
    if not GetInstant then return false end
    local _, _, _, _, _, classID = GetInstant(itemID)
    return SKIP_CLASSES[classID] or false
end

-- Objetos que da beneficio comprar al NPC y poner en la subasta
function Adv:Flips()
    local list = {}
    local cut = T.Prices:Cut()
    for id, v in pairs(T.realmDB and T.realmDB.vendor or {}) do
        local market, _, _, qty = T.Prices:Get(id)
        if market and not IsGear(id) then
            local net = market * (1 - cut)
            local profit = net - v.price
            local pct = profit / v.price
            -- Merece la pena: gana al menos un 15 % (y 10 cobres) y hay algo de mercado (3+ a la venta)
            local worth = profit >= 10 and pct >= 0.15 and (qty or 0) >= 3
            list[#list + 1] = { itemID = id, buy = v.price, market = market, net = net, profit = profit,
                pct = pct, qty = qty or 0, npc = v.npc, zone = v.zone, limited = v.limited, worth = worth }
        end
    end
    table.sort(list, function(a, b)
        if a.worth ~= b.worth then return a.worth end
        return a.profit > b.profit
    end)
    return list
end

----------------------------------------------------------------------
-- Top del escaneo: lo más caro que hay en la subasta ("ojalá me cayera")
-- Solo precios vistos en la última semana y nada que vendan los NPC.
----------------------------------------------------------------------
local TOP_MAX_AGE = 7 * 86400

local topCache, topVersion, topN, topBook
function Adv:TopItems(n)
    n = n or 50
    local book = T.Prices:Book()
    -- Recorrer y ordenar ~7.000 precios cuesta: solo se rehace si cambian los precios
    if topCache and topVersion == T.Prices.version and topBook == book and topN >= n then
        if #topCache <= n then return topCache end
        local out = {}
        for i = 1, n do out[i] = topCache[i] end
        return out
    end
    n = math.max(n, 50)
    local list = {}
    local now = time()
    for id, p in pairs(T.Prices:Book().prices) do
        if p.market and p.market > 0 and p.last and now - p.last <= TOP_MAX_AGE and not self:VendorSource(id) then
            list[#list + 1] = { itemID = id, price = p.market, qty = p.qty or 0, last = p.last }
        end
    end
    table.sort(list, function(a, b) return a.price > b.price end)
    for i = #list, n + 1, -1 do list[i] = nil end
    topCache, topVersion, topN, topBook = list, T.Prices.version, n, book
    return list
end

-- Frases de consejo, de más a menos importante: { color, texto }
function Adv:Tips()
    local tips = {}
    local function add(c, t) tips[#tips + 1] = { c, t } end

    -- 1) Tu mejor zona medida
    local zones = self:Zones()
    local best = zones[1]
    if best and best.reliable and best.perHour then
        add("good", (Tr["Tu mejor zona: %s, con %s por hora (oro y botín)."]):format(
            best.name .. (best.dungeon and Tr[" (mazmorra)"] or ""), T.Money(best.perHour)))
        local second = zones[2]
        if second and second.reliable and second.perHour and second.perHour > 0 then
            add("muted", (Tr["Le sigue %s con %s por hora."]):format(
                second.name .. (second.dungeon and Tr[" (mazmorra)"] or ""), T.Money(second.perHour)))
        end
    else
        add("muted", Tr["Juega un rato: mientras farmeas se mide cuánto oro por hora te da cada zona (mínimo 15 min por zona)."])
    end

    -- 2) Mejor material que puedes recoger ya, por profesión
    local mats = self:Materials()
    local bestNow = {}
    local zname = self:CurrentZone()
    for _, m in ipairs(mats) do
        if m.status == "now" and m.value and not m.cloth and (m.qty or 0) >= THIN and m.inZone then
            if not bestNow[m.line] or m.value > bestNow[m.line].value then bestNow[m.line] = m end
        end
    end
    for line, m in pairs(bestNow) do
        add("good", (Tr["En %s, con %s, lo que más vale recoger es %s (%s/u)."]):format(zname, self:ProfName(line), Fmt(m.itemID), T.Money(m.value)))
        -- Siguiente desbloqueo que valga más
        local nextUp
        for _, n in ipairs(mats) do
            if n.status == "next" and n.line == line and n.value and n.value > m.value * 1.2 and (n.qty or 0) >= THIN then
                if not nextUp or n.req < nextUp.req then nextUp = n end
            end
        end
        if nextUp then
            add("info", (Tr["Al llegar a %d de %s podrás recoger %s (%s/u, ×%.1f)."]):format(
                nextUp.req, self:ProfName(line), Fmt(nextUp.itemID), T.Money(nextUp.value), nextUp.value / m.value))
        end
    end

    -- 3) Tela de tu nivel
    local cloth
    for _, m in ipairs(mats) do
        if m.cloth and m.status == "now" and m.inZone and m.value and (not cloth or m.value > cloth.value) then cloth = m end
    end
    if cloth then
        add("info", (Tr["A tu nivel, los humanoides sueltan %s (%s/u): guárdala para la subasta si vale más que en el vendedor."]):format(
            Fmt(cloth.itemID), T.Money(cloth.value)))
    end

    -- 4) Si no tienes profesiones de recolección, sugerir la que más vale
    if not next(self:Skills()) then
        local bestLine, bestV
        for _, m in ipairs(mats) do
            if not m.cloth and m.req == 1 and m.value and (not bestV or m.value > bestV) then bestLine, bestV = m.line, m.value end
        end
        if bestLine then
            add("info", (Tr["No tienes profesiones de recolección. Para empezar, %s es la que más paga ahora mismo."]):format(Tr[Adv.PROF_NAMES[bestLine]]))
        end
    end

    -- 5) Reventa de objetos de vendedor
    local flips = self:Flips()
    local bestFlip
    for _, f in ipairs(flips) do
        if f.worth and f.pct >= 0.2 and f.qty >= 5 then bestFlip = f; break end
    end
    if bestFlip then
        add("good", (Tr["Reventa: %s lo vende %s (%s) a %s y en la subasta sale a %s (+%s/u)."]):format(
            Fmt(bestFlip.itemID), bestFlip.npc, bestFlip.zone, T.Money(bestFlip.buy), T.Money(bestFlip.market), T.Money(bestFlip.profit)))
    elseif self:VendorCount() == 0 then
        add("muted", Tr["Abre la ventana de los vendedores que visites: el addon apunta lo que venden y te avisa si se puede revender en la subasta."])
    end

    -- 6) Objetos de las bolsas que valen más desencantados
    local deN, deGain = 0, 0
    local numBags = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, numBags do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local id = C_Container.GetContainerItemID(bag, slot)
            local e = id and T.Analysis:Evaluate(id)
            if e and e.deWorth then
                deN = deN + 1
                deGain = deGain + e.de.value - (e.raw or 0)
            end
        end
    end
    if deN > 0 then
        if T.Disenchant:IsEnchanter() then
            add("good", (Tr["Tienes %d objetos que rinden más desencantados (+%s en total). Van marcados en morado en las bolsas."]):format(deN, T.Money(deGain)))
        else
            add("info", (Tr["%d objetos de tus bolsas valen más desencantados (+%s). Un encantador te los puede desencantar."]):format(deN, T.Money(deGain)))
        end
    end

    -- 7) Para soñar: lo más caro de la subasta
    local top = self:TopItems(1)[1]
    if top then
        add("muted", (Tr["Lo más caro de la subasta ahora: %s, a %s. ¡Ojalá te caiga!"]):format(Fmt(top.itemID), T.Money(top.price)))
    end

    if (T.Prices:Book().lastFullScan or 0) == 0 then
        add("bad", Tr["Aún no hay precios: escanea la subasta para que los consejos tengan sentido."])
    end
    return tips
end
