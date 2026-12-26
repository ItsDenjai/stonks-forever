-- StonksForever: en qué zonas sale cada filón o hierba.
-- Puntos de aparición conocidos por zona: Wowhead (WoW Forever), 26 de diciembre de 2026.
-- De los que no tienen números aún no hay datos generales: se usan solo tus recolectas.
local _, T = ...

local S = {}
T.Spawns = S

-- { tipo, nombre en español, nombre en inglés, "mapa:puntos,..." }   (mapa = uiMapID)
local DATA = {
    { "mine", "Filón pequeño de torio", "Small Thorium Vein", "1419:32,1422:44,1423:72,1425:24,1427:32,1428:53,1444:10,1446:20,1449:64,1451:54,1452:49" },
    { "herb", "Raíz de tierra", "Earthroot", "1411:63,1412:117,1413:28,1420:82,1421:34,1426:75,1429:66,1432:18,1433:119,1436:28,1438:73,1439:38,1456:5,2521:151" },
    { "herb", "Marregal", "Mageroyal", "1411:25,1413:4,1421:95,1424:27,1431:41,1432:83,1433:111,1436:79,1437:62,1438:46,1439:70,1440:55,1442:32,1453:7,2521:49" },
    { "herb", "Brezospina", "Briarthorn", "1413:6,1421:103,1424:88,1431:98,1432:70,1433:158,1436:90,1437:80,1439:58,1440:76,1442:58" },
    { "herb", "Hierba cardenal", "Bruiseweed", "1413:10,1416:23,1417:17,1421:32,1424:76,1431:77,1432:34,1433:116,1436:62,1437:72,1439:28,1440:83,1441:52,1442:103,1443:40,2652:20" },
    { "herb", "Acérita salvaje", "Wild Steelbloom", "1413:30,1416:3,1417:72,1418:26,1424:44,1431:31,1434:91,1437:50,1440:24,1441:49,1442:89,1443:23,2548:82" },
    { "herb", "Sangrerregia", "Kingsblood", "1413:46,1416:66,1417:63,1418:45,1424:91,1431:55,1434:121,1435:50,1437:104,1440:89,1441:54,1442:85,1443:39,1445:44,2548:162" },
    { "mine", "Filón de cobre", "Copper Vein", "1411:179,1412:271,1413:213,1416:2,1420:180,1421:106,1424:44,1426:197,1429:190,1431:58,1432:166,1433:183,1434:9,1436:131,1437:34,1439:133,1440:45,1441:51,1442:61,1443:17,1456:3,2521:364,2548:13" },
    { "mine", "Filón de estaño", "Tin Vein", "1413:104,1416:29,1417:52,1420:12,1421:77,1424:91,1426:6,1431:91,1432:97,1433:175,1434:20,1436:56,1437:93,1439:63,1440:115,1441:79,1442:72,1443:64,1445:16,1446:5,2548:29,2652:3" },
    { "mine", "Filón de plata", "Silver Vein", "1413:124,1416:66,1417:161,1418:60,1421:48,1424:103,1425:13,1427:4,1431:65,1432:55,1433:84,1434:99,1435:27,1436:46,1437:76,1439:51,1440:69,1441:154,1442:73,1443:89,1444:17,1445:19,1446:26,2548:62,2652:12" },
    { "mine", "Depósito de hierro", "Iron Deposit", "1416:112,1417:151,1418:106,1424:56,1425:13,1427:6,1431:49,1434:129,1435:56,1437:29,1440:76,1441:118,1442:19,1443:135,1444:19,1445:51,1446:35,2548:187,2652:11" },
    { "mine", "Depósito de mitril", "Mithril Deposit", "1416:36,1417:55,1418:89,1419:27,1422:36,1423:34,1424:12,1425:129,1427:73,1428:44,1434:65,1435:32,1441:13,1442:17,1443:89,1444:62,1445:30,1446:96,1447:89,1449:24,1451:31,1452:31,2548:17,2652:17" },
    { "herb", "Vidarraíz", "Liferoot", "1416:47,1417:32,1421:1,1424:19,1425:17,1434:89,1435:77,1437:73,1440:34,1443:38,1444:26,1445:85,2548:84" },
    { "herb", "Pálida", "Fadeleaf", "1416:47,1417:40,1418:22,1425:16,1434:43,1435:38,1445:57" },
    { "herb", "Invernalia", "Wintersbite", "1416:48" },
    { "herb", "Alga estranguladora", "Stranglekelp", "1413:51,1416:11,1417:2,1421:28,1424:33,1425:29,1434:115,1435:21,1436:85,1437:109,1439:64,1440:80,1443:68,1444:36,1445:29,1446:26,1447:32,2548:34" },
    { "herb", "Espina de oro", "Goldthorn", "1416:56,1417:79,1418:38,1425:44,1434:134,1435:65,1444:109,1445:77,1447:14,2548:141" },
    { "mine", "Depósito de veraplata", "Truesilver Deposit", "1416:24,1417:27,1418:58,1419:34,1422:67,1423:93,1424:11,1425:101,1427:50,1428:103,1434:41,1435:21,1441:12,1442:16,1443:34,1444:35,1445:22,1446:81,1447:85,1449:89,1451:36,1452:120,2548:15" },
    { "herb", "Flor de fuego", "Firebloom", "1418:29,1419:31,1427:124,1446:116" },
    { "herb", "Loto cárdeno", "Purple Lotus", "1418:8,1425:82,1434:38,1440:19,1444:84,1446:50,1447:92" },
    { "herb", "Lágrimas de Arthas", "Arthas' Tears", "1422:54,1423:110" },
    { "herb", "Solea", "Sungrass", "1419:25,1422:42,1423:66,1425:87,1428:19,1444:115,1447:90,1449:52,1451:21" },
    { "herb", "Carolina", "Blindweed", "1435:186,1449:24" },
    { "herb", "Champiñón fantasma", "Ghost Mushroom", "1425:45,1443:8" },
    { "herb", "Gromsanguina", "Gromsblood", "1419:44,1440:13,1443:23,1448:63" },
    { "mine", "Depósito de los Hierro Negro", "Dark Iron Deposit", "1427:89,1428:124" },
    { "mine", "Filón de torio enriquecido", "Rich Thorium Vein", "1422:17,1423:117,1428:42,1447:58,1449:24,1451:97,1452:68,2482:257" },
    { "herb", "Sansam dorado", "Golden Sansam", "1423:55,1425:23,1428:25,1444:18,1447:83,1449:71,1451:19" },
    { "herb", "Hojasueño", "Dreamfoil", "1422:37,1423:133,1428:42,1447:96,1449:65,1451:37,2482:154" },
    { "herb", "Salviargenta de montaña", "Mountain Silversage", "1422:20,1423:113,1428:47,1447:60,1449:53,1451:31,1452:88,2482:249" },
    { "herb", "Loto negro", "Black Lotus", "1423:33,1428:45,1451:43,1452:41" },
    { "mine", "Filón de torio pesado", "Heavy Thorium Vein", "2482:187" },
    { "herb", "Salvia demoníaca", "Demonsage", "2482:94" },
    { "herb", "Hojapesadilla", "Marefoil", "2482:37" },
    { "mine", "Filón de oro", "Gold Vein" },
    { "mine", "Filón de incendicita", "Incendicite Mineral Vein" },
    { "mine", "Depósito de Petrosangre inferior", "Lesser Bloodstone Deposit" },
    { "mine", "Filón de indurio", "Indurium Mineral Vein" },
    { "mine", "Trozo pequeño de obsidiano", "Small Obsidian Chunk" },
    { "mine", "Trozo de Obsidiano grande", "Large Obsidian Chunk" },
    { "herb", "Flor de paz", "Peacebloom" },
    { "herb", "Hojaplata", "Silverleaf" },
    { "herb", "Musgo de tumba", "Grave Moss" },
    { "herb", "Vibrisa de Khadgar", "Khadgar's Whisker" },
    { "herb", "Flor de peste", "Plaguebloom" },
    { "herb", "Setelo", "Icecap" },
}

-- Los cubiertos de moco cuentan como el filón normal
local function Base(name)
    return (name:gsub(" cubiert[oa] de moco$", ""):gsub("^Ooze Covered ", ""):lower())
end

local entries, byName
local function Load()
    if entries then return end
    entries, byName = {}, {}
    for _, d in ipairs(DATA) do
        local e = { kind = d[1], es = d[2], en = d[3], points = {}, total = 0 }
        for map, n in (d[4] or ""):gmatch("(%d+):(%d+)") do
            e.points[tonumber(map)] = tonumber(n)
            e.total = e.total + tonumber(n)
        end
        entries[#entries + 1] = e
        byName[Base(e.es)] = e; byName[Base(e.en)] = e
    end
end

function S:Name(e) return T.lang == "en" and e.en or e.es end

-- Lo que has recolectado: { [nodo] = { [mapa] = veces } }. Lo que no esté en la lista se añade.
local function Mine()
    Load()
    local out = {}
    for map, list in pairs(T.db.nodes or {}) do
        for _, n in ipairs(list) do
            local key = Base(n.name)
            local e = byName[key]
            if not e then
                e = { kind = n.kind, es = n.name, en = n.name, points = {}, total = 0 }
                byName[key] = e; entries[#entries + 1] = e
            end
            out[e] = out[e] or {}
            out[e][map] = (out[e][map] or 0) + (n.count or 1)
        end
    end
    return out
end

-- Nodos que encajan con el texto (nombre del nodo en español o inglés, o lo que da), los mejores primero
function S:Search(text)
    text = T.Fold(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return {} end
    local mine, out = Mine(), {}
    for _, e in ipairs(entries) do
        local drops = T.Nodes:Drops(e.es) or T.Nodes:Drops(e.en)
        local item = drops and T.ItemName(drops[1][1]) or ""
        local hay = " " .. T.Fold(e.es .. " | " .. e.en .. " | " .. item) .. " "
        local all = true
        for word in text:gmatch("%S+") do if not hay:find(word, 1, true) then all = false; break end end
        if all then
            out[#out + 1] = { e = e, whole = hay:find(" " .. text .. " ", 1, true) and 1 or 0,
                data = (e.total > 0 or mine[e]) and 1 or 0, len = #T.Fold(self:Name(e)) }
        end
    end
    table.sort(out, function(a, b)
        if a.whole ~= b.whole then return a.whole > b.whole end
        if a.data ~= b.data then return a.data > b.data end
        if a.len ~= b.len then return a.len < b.len end
        return a.e.es < b.e.es
    end)
    for i, o in ipairs(out) do out[i] = o.e end
    return out
end

-- Zonas de un nodo, donde más sale primero: { map, name, points, share (0..1), times (tus recolectas) }
-- Sin datos generales, el reparto es el de tus recolectas (segundo valor = true).
function S:Zones(e)
    local mine = Mine()[e] or {}
    local out, seen, times = {}, {}, 0
    for _, n in pairs(mine) do times = times + n end
    local own = e.total == 0
    local function Add(map)
        if seen[map] then return end
        seen[map] = true
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
        local p, m = e.points[map] or 0, mine[map] or 0
        out[#out + 1] = { map = map, name = info and info.name or ("#" .. map), points = p, times = m,
            share = own and m / times or not own and p / e.total or 0 }
    end
    for map in pairs(e.points) do Add(map) end
    for map in pairs(mine) do Add(map) end
    table.sort(out, function(a, b)
        if a.share ~= b.share then return a.share > b.share end
        if a.times ~= b.times then return a.times > b.times end
        return a.name < b.name
    end)
    return out, own
end
