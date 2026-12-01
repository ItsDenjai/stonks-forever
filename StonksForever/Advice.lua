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

-- Materiales con su estado para ti
-- status: "now" (puedes recogerlo ya), "next" (te falta habilidad/nivel), "noprof" (no tienes la profesión)
function Adv:Materials()
    local skills = self:Skills()
    local level = UnitLevel("player") or 1
    local list = {}
    for _, g in ipairs(GATHER) do
        local id, line, req = g[1], g[2], g[3]
        local v, qty = Value(id)
        local skill = skills[line]
        local status = not skill and "noprof" or (skill >= req and "now" or "next")
        list[#list + 1] = {
            itemID = id, value = v, qty = qty, line = line, req = req, skill = skill, status = status,
            source = self:ProfName(line) .. " " .. req,
        }
    end
    for _, c in ipairs(CLOTH) do
        local id, lo, hi = c[1], c[2], c[3]
        local v, qty = Value(id)
        local status = (level >= lo and level <= hi + 8) and "now" or (level < lo and "next" or "old")
        list[#list + 1] = {
            itemID = id, value = v, qty = qty, minLevel = lo, maxLevel = hi, status = status, cloth = true,
            source = (Tr["Humanoides nivel %d-%d"]):format(lo, hi),
        }
    end
    local order = { now = 1, next = 2, noprof = 3, old = 4 }
    table.sort(list, function(a, b)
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
                perHour = perHour, reliable = z.secs >= self.MIN_ZONE_SECS, last = z.last }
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

-- Objetos que da beneficio comprar al NPC y poner en la subasta
function Adv:Flips()
    local list = {}
    local cut = T.settings.ahCut or 0.05
    for id, v in pairs(T.realmDB and T.realmDB.vendor or {}) do
        local market, _, _, qty = T.Prices:Get(id)
        if market then
            local net = market * (1 - cut)
            local profit = net - v.price
            if profit > 0 then
                list[#list + 1] = { itemID = id, buy = v.price, market = market, net = net, profit = profit,
                    pct = profit / v.price, qty = qty or 0, npc = v.npc, zone = v.zone, limited = v.limited }
            end
        end
    end
    table.sort(list, function(a, b) return a.profit > b.profit end)
    return list
end

----------------------------------------------------------------------
-- Top del escaneo: lo más caro que hay en la subasta ("ojalá me cayera")
-- Solo precios vistos en la última semana y nada que vendan los NPC.
----------------------------------------------------------------------
local TOP_MAX_AGE = 7 * 86400

function Adv:TopItems(n)
    n = n or 50
    local list = {}
    local now = time()
    for id, p in pairs(T.realmDB and T.realmDB.prices or {}) do
        if p.market and p.market > 0 and p.last and now - p.last <= TOP_MAX_AGE and not self:VendorSource(id) then
            list[#list + 1] = { itemID = id, price = p.market, qty = p.qty or 0, last = p.last }
        end
    end
    table.sort(list, function(a, b) return a.price > b.price end)
    for i = #list, n + 1, -1 do list[i] = nil end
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
        add("good", (Tr["Tu mejor zona: %s, con %s por hora (oro y botín)."]):format(best.name, T.Money(best.perHour)))
        local second = zones[2]
        if second and second.reliable and second.perHour and second.perHour > 0 then
            add("muted", (Tr["Le sigue %s con %s por hora."]):format(second.name, T.Money(second.perHour)))
        end
    else
        add("muted", Tr["Juega un rato: mientras farmeas se mide cuánto oro por hora te da cada zona (mínimo 15 min por zona)."])
    end

    -- 2) Mejor material que puedes recoger ya, por profesión
    local mats = self:Materials()
    local bestNow = {}
    for _, m in ipairs(mats) do
        if m.status == "now" and m.value and not m.cloth and (m.qty or 0) >= THIN then
            if not bestNow[m.line] or m.value > bestNow[m.line].value then bestNow[m.line] = m end
        end
    end
    for line, m in pairs(bestNow) do
        add("good", (Tr["Con %s, lo que más vale recoger ahora es %s (%s/u)."]):format(self:ProfName(line), Fmt(m.itemID), T.Money(m.value)))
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
        if m.cloth and m.status == "now" and m.value and (not cloth or m.value > cloth.value) then cloth = m end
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
        if f.pct >= 0.2 and f.qty >= 5 then bestFlip = f; break end
    end
    if bestFlip then
        add("good", (Tr["Reventa: %s lo vende %s (%s) a %s y en la subasta sale a %s (+%s/u)."]):format(
            Fmt(bestFlip.itemID), bestFlip.npc, bestFlip.zone, T.Money(bestFlip.buy), T.Money(bestFlip.market), T.Money(bestFlip.profit)))
    elseif self:VendorCount() == 0 then
        add("muted", Tr["Abre la ventana de los vendedores que visites: el addon apunta lo que venden y te avisa si se puede revender en la subasta."])
    end

    -- 6) Para soñar: lo más caro de la subasta
    local top = self:TopItems(1)[1]
    if top then
        add("muted", (Tr["Lo más caro de la subasta ahora: %s, a %s. ¡Ojalá te caiga!"]):format(Fmt(top.itemID), T.Money(top.price)))
    end

    if not T.realmDB.lastFullScan then
        add("bad", Tr["Aún no hay precios: escanea la subasta para que los consejos tengan sentido."])
    end
    return tips
end
