-- StonksForever: libro de cuentas (de dónde entra y a dónde se va tu oro) + botín
local _, T = ...
local Tr = T.Tr

local L = {}
T.Ledger = L

L.INCOME = {
    loot     = "Botín (oro)",
    vendor   = "Ventas a vendedor",
    ahsale   = "Ventas en subasta",
    ahrefund = "Devoluciones de subasta",
    quest    = "Misiones",
    mail     = "Correo recibido",
    trade    = "Comercio",
    gbank    = "Banco de hermandad",
    other    = "Otros ingresos",
}
L.EXPENSE = {
    repair    = "Reparaciones",
    vendorbuy = "Compras a vendedor",
    ahbuy     = "Compras en subasta",
    ahdeposit = "Depósitos de subasta",
    ahcancel  = "Cancelaciones de subasta",
    trainer   = "Entrenamiento",
    flight    = "Vuelos",
    mail      = "Correo (envíos)",
    trade     = "Comercio",
    gbank     = "Banco de hermandad",
    barber    = "Barbería",
    other     = "Otros gastos",
}
L.INCOME_ORDER  = { "loot", "vendor", "ahsale", "ahrefund", "quest", "mail", "trade", "gbank", "other" }
L.EXPENSE_ORDER = { "repair", "vendorbuy", "ahbuy", "ahdeposit", "ahcancel", "trainer", "flight", "mail", "trade", "gbank", "barber", "other" }

local KEEP_DAYS = 120

----------------------------------------------------------------------
-- Contexto: qué ventana está abierta (o se cerró hace muy poco)
----------------------------------------------------------------------
local open, closedAt, marks = {}, {}, {}
local GRACE = 1.5

local function SetOpen(name, isOpen)
    open[name] = isOpen or nil
    if not isOpen then closedAt[name] = GetTime() end
end
local function Active(name)
    return open[name] or (closedAt[name] and GetTime() - closedAt[name] < GRACE)
end
local function Mark(name) marks[name] = GetTime() end
local function Recent(name, secs) return marks[name] and GetTime() - marks[name] < (secs or 3) end

local function Classify(delta)
    if delta > 0 then
        if Active("loot") or Recent("lootmoney", 2) then return "loot" end
        if Active("quest") or Recent("quest", 2) then return "quest" end
        if Active("mail") then
            if L.mailKind == "seller" then return "ahsale" end
            if L.mailKind == "buyer" or L.mailKind == "seller_temp_invoice" then return "ahrefund" end
            return "mail"
        end
        if Active("merchant") then return "vendor" end
        if Active("trade") then return "trade" end
        if Active("gbank") then return "gbank" end
        if Active("ah") then return "ahrefund" end
        return "other"
    else
        if Active("merchant") then
            if Recent("repair") or (InRepairMode and InRepairMode()) then return "repair" end
            return "vendorbuy"
        end
        if Active("ah") then
            if Recent("cancel", 5) then return "ahcancel" end
            if Recent("post", 5) then return "ahdeposit" end
            return "ahbuy"
        end
        if Active("trainer") then return "trainer" end
        if Active("taxi") then return "flight" end
        if Active("mail") then return "mail" end
        if Active("trade") then return "trade" end
        if Active("gbank") then return "gbank" end
        if Active("barber") then return "barber" end
        return "other"
    end
end

----------------------------------------------------------------------
-- Almacenamiento
----------------------------------------------------------------------
local function Day(key)
    local days = T.charDB.days
    key = key or T.Today()
    local d = days[key]
    if not d then
        d = { inc = {}, exp = {}, loot = {}, gather = {} }
        days[key] = d
    end
    return d
end

local function Prune()
    local cutoff = date("%Y-%m-%d", time() - KEEP_DAYS * 86400)
    for key in pairs(T.charDB.days) do
        if key < cutoff then T.charDB.days[key] = nil end
    end
    for key in pairs(T.charDB.gold or {}) do
        if key < cutoff then T.charDB.gold[key] = nil end
    end
end

-- Oro con el que acaba cada día (se actualiza con cada cambio)
local TrackGoldFn
local function SnapGold(money)
    T.charDB.gold = T.charDB.gold or {}
    T.charDB.gold[T.Today()] = money
    if TrackGoldFn then TrackGoldFn(money) end
end

function L:ResetSession()
    self.session = { start = time(), inc = {}, exp = {}, loot = {}, gather = {}, lootsold = {}, matsold = 0 }
    T:Fire("LEDGER_UPDATED")
end

local function Add(bucket, cat, amount)
    bucket[cat] = (bucket[cat] or 0) + amount
end

----------------------------------------------------------------------
-- Zonas: tiempo farmeando, oro despojado y objetos conseguidos en cada una
-- (para la sección Consejos: qué zona te da más oro por hora)
----------------------------------------------------------------------
local ZONE_TICK = 15

local function CurrentZone()
    local z = GetRealZoneText and GetRealZoneText()
    if not z or z == "" then return nil end
    return z
end

-- Capitales: ahí no se farmea (está la subasta, el banco...), así que no se miden
L.CAPITALS = {
    ["Ciudad de Ventormenta"] = true, ["Ventormenta"] = true, ["Orgrimmar"] = true, ["Forjaz"] = true,
    ["Darnassus"] = true, ["Cima del Trueno"] = true, ["Entrañas"] = true,
    ["Stormwind City"] = true, ["Stormwind"] = true, ["Ironforge"] = true, ["Thunder Bluff"] = true, ["Undercity"] = true,
}

local function ZoneEntry()
    local name = CurrentZone()
    if not name or L.CAPITALS[name] then return nil end
    T.charDB.zones = T.charDB.zones or {}
    local z = T.charDB.zones[name]
    if not z then
        z = { secs = 0, gold = 0, items = {} }
        T.charDB.zones[name] = z
    end
    -- ¿Mazmorra o banda? (lo dice el juego, sirva el nombre que sirva)
    if IsInInstance then
        local inside, kind = IsInInstance()
        if inside and (kind == "party" or kind == "raid") then z.kind = kind == "raid" and "raid" or "dungeon" end
    end
    z.last = time()
    return z
end

-- Solo cuenta el tiempo en que estás jugando de verdad: no ausente, ni en
-- ciudad/posada, ni muerto, ni volando
local function CountsAsFarming()
    if UnitIsAFK and UnitIsAFK("player") then return false end
    if IsResting and IsResting() then return false end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return false end
    if UnitOnTaxi and UnitOnTaxi("player") then return false end
    return true
end

local function ZoneTick()
    if not CountsAsFarming() then return end
    local z = ZoneEntry()
    if z then z.secs = z.secs + ZONE_TICK end
end

-- Estadísticas por zona de los personajes seleccionados: { nombre = {secs, gold, items, last} }
function L:ZoneStats()
    local out = {}
    for _, c in pairs(self:SelectedChars()) do
        for name, z in pairs(c.zones or {}) do
            if not L.CAPITALS[name] then
            local o = out[name]
            if not o then o = { secs = 0, gold = 0, items = {}, last = 0 }; out[name] = o end
            o.kind = o.kind or z.kind
            o.secs = o.secs + (z.secs or 0)
            o.gold = o.gold + (z.gold or 0)
            o.last = math.max(o.last, z.last or 0)
            for id, n in pairs(z.items or {}) do o.items[id] = (o.items[id] or 0) + n end
            end
        end
    end
    return out
end

function L:ResetZones()
    for _, c in pairs(self:SelectedChars()) do c.zones = {} end
    T:Fire("LEDGER_UPDATED")
end

----------------------------------------------------------------------
-- Estadísticas: totales de siempre y récords
-- Los días se borran a los 120, así que los récords se guardan aparte
-- y no caducan. Los movimientos de correo y banco de hermandad no
-- cuentan (suelen ser oro que pasas entre tus personajes).
----------------------------------------------------------------------
local SKIP_STATS = { mail = true, gbank = true }

local function Rec(c)
    c = c or T.charDB
    c.records = c.records or {}
    return c.records
end

local function KeyTime(key)
    local y, m, d = key:match("^(%d+)-(%d+)-(%d+)$")
    if not y then return nil end
    return time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 })
end
L.KeyTime = KeyTime

local function TrackMoney(cat, delta)
    if SKIP_STATS[cat] then return end
    local r = Rec()
    if delta > 0 then
        r.lifeInc = (r.lifeInc or 0) + delta
        if not r.bigIn or delta > r.bigIn.v then r.bigIn = { v = delta, cat = cat, t = time() } end
    else
        r.lifeExp = (r.lifeExp or 0) - delta
        if not r.bigOut or -delta > r.bigOut.v then r.bigOut = { v = -delta, cat = cat, t = time() } end
    end
end

local function TrackGold(money)
    local r = Rec()
    if not r.maxGold or money > r.maxGold.v then r.maxGold = { v = money, t = time() } end
end

-- Primera vez: rellena los totales con los días que ya había guardados
local function SeedRecords()
    local r = Rec()
    if r.seeded then return end
    r.lifeInc, r.lifeExp = r.lifeInc or 0, r.lifeExp or 0
    for key, d in pairs(T.charDB.days or {}) do
        for cat, v in pairs(d.inc or {}) do if not SKIP_STATS[cat] then r.lifeInc = r.lifeInc + v end end
        for cat, v in pairs(d.exp or {}) do if not SKIP_STATS[cat] then r.lifeExp = r.lifeExp + v end end
        if not r.firstDay or key < r.firstDay then r.firstDay = key end
    end
    for key, g in pairs(T.charDB.gold or {}) do
        if not r.maxGold or g > r.maxGold.v then r.maxGold = { v = g, t = KeyTime(key) or time() } end
    end
    r.seeded = true
end

function L:Stats()
    local chars = self:SelectedChars()
    local filter = self:GetFilter()
    T.db.statRecords = T.db.statRecords or {}
    local scope = filter or "account"
    local sr = T.db.statRecords[scope] or {}
    T.db.statRecords[scope] = sr

    local s = { lifeInc = 0, lifeExp = 0, catInc = {}, catExp = {}, salesCount = 0, salesSum = 0, soldBy = {}, farmSecs = 0 }
    local byKey = {}
    for ck, c in pairs(chars) do
        local r = c.records or {}
        s.lifeInc = s.lifeInc + (r.lifeInc or 0)
        s.lifeExp = s.lifeExp + (r.lifeExp or 0)
        if r.firstDay and (not s.firstDay or r.firstDay < s.firstDay) then s.firstDay = r.firstDay end
        if r.bigIn and (not s.bigIn or r.bigIn.v > s.bigIn.v) then s.bigIn = { v = r.bigIn.v, cat = r.bigIn.cat, t = r.bigIn.t, char = ck } end
        if r.bigOut and (not s.bigOut or r.bigOut.v > s.bigOut.v) then s.bigOut = { v = r.bigOut.v, cat = r.bigOut.cat, t = r.bigOut.t, char = ck } end
        if filter and r.maxGold then s.maxGold = { v = r.maxGold.v, t = r.maxGold.t } end

        for key, d in pairs(c.days or {}) do
            local e = byKey[key] or { inc = 0, exp = 0 }
            byKey[key] = e
            for cat, v in pairs(d.inc or {}) do if not SKIP_STATS[cat] then e.inc = e.inc + v; s.catInc[cat] = (s.catInc[cat] or 0) + v end end
            for cat, v in pairs(d.exp or {}) do if not SKIP_STATS[cat] then e.exp = e.exp + v; s.catExp[cat] = (s.catExp[cat] or 0) + v end end
        end

        for _, e in ipairs(c.ahlog or {}) do
            if e.kind == "sale" and e.total then
                s.salesCount = s.salesCount + 1
                s.salesSum = s.salesSum + e.total
                local k = e.item or e.name or "?"
                s.soldBy[k] = (s.soldBy[k] or 0) + e.total
                if not s.bestSale or e.total > s.bestSale.total then s.bestSale = e end
            elseif e.kind == "buy" and e.total then
                if not s.bigBuy or e.total > s.bigBuy.total then s.bigBuy = e end
            end
        end

        for _, f in ipairs(c.farms or {}) do
            s.farmSecs = s.farmSecs + (f.secs or 0)
            if (f.secs or 0) >= 600 and T.Farm then
                local v = T.Farm:Value(f)
                if v.perHour and (not s.bestFarm or v.perHour > s.bestFarm.perHour) then
                    s.bestFarm = { perHour = v.perHour, total = v.total, secs = f.secs, zone = f.zone, t = f.start }
                end
            end
        end
    end

    -- Días: mejor, peor y rachas de días en positivo (solo días jugados)
    local keys = {}
    for key in pairs(byKey) do keys[#keys + 1] = key end
    table.sort(keys)
    s.days = #keys
    if keys[1] and (not s.firstDay or keys[1] < s.firstDay) then s.firstDay = keys[1] end
    local run, best = 0, 0
    for _, key in ipairs(keys) do
        local e = byKey[key]
        local net = e.inc - e.exp
        if e.inc > 0 or e.exp > 0 then
            if not sr.bestDay or net > sr.bestDay.v then sr.bestDay = { v = net, key = key } end
            if net < 0 and (not sr.worstDay or net < sr.worstDay.v) then sr.worstDay = { v = net, key = key } end
            if net > 0 then run = run + 1; if run > best then best = run end else run = 0 end
        end
    end
    s.streak = run
    if not sr.bestStreak or best > sr.bestStreak then sr.bestStreak = best end
    s.bestStreak = sr.bestStreak
    s.bestDay, s.worstDay = sr.bestDay, sr.worstDay

    -- Mayor cantidad de oro: de la cuenta (todos) o del personaje elegido
    if not filter then
        local total = self:AllCharsMoney()
        if not sr.maxGold or total > sr.maxGold.v then sr.maxGold = { v = total, t = time() } end
        for _, d in ipairs(self:DailyGold(KEEP_DAYS)) do
            if d.gold > sr.maxGold.v then sr.maxGold = { v = d.gold, t = KeyTime(d.key) } end
        end
        s.maxGold = sr.maxGold
    end

    -- Lo que más vendes (por oro sacado)
    for k, v in pairs(s.soldBy) do
        if not s.topSold or v > s.topSold.v then s.topSold = { key = k, v = v } end
    end
    -- Categoría con más ingresos y con más gastos
    for k, v in pairs(s.catInc) do if not s.topInc or v > s.topInc.v then s.topInc = { cat = k, v = v } end end
    for k, v in pairs(s.catExp) do if not s.topExp or v > s.topExp.v then s.topExp = { cat = k, v = v } end end
    return s
end

local function RecordMoney(delta, retried)
    local cat = Classify(delta)
    if cat == "other" and not retried and C_Timer then
        -- El evento que explica el dinero (botín, misión...) puede llegar justo después
        C_Timer.After(0.6, function() RecordMoney(delta, true) end)
        return
    end
    local d = Day()
    if delta > 0 and cat == "loot" then
        local z = ZoneEntry()
        if z then z.gold = z.gold + delta end
    end
    if delta > 0 then
        Add(d.inc, cat, delta); Add(L.session.inc, cat, delta)
    else
        Add(d.exp, cat, -delta); Add(L.session.exp, cat, -delta)
    end
    L:OnAHMoney(cat, math.abs(delta))
    TrackMoney(cat, delta)
    if T.Farm then T.Farm:OnMoney(cat, delta) end
    T:Fire("LEDGER_UPDATED")
end

-- kind = "mob" (despojado de enemigos) o "gather" (minería, hierbas, desuello, pesca...)
-- Oro obtenido vendiendo materiales recolectados (subasta o vendedor)
function L:AddMaterialSale(itemID, amount)
    if not itemID or not amount or amount <= 0 or not T.charDB.gathered[itemID] then return end
    local d = Day()
    d.matsold = (d.matsold or 0) + amount
    self.session.matsold = (self.session.matsold or 0) + amount
end

-- Objetos despojados que luego vendes: ya cuentan como ingreso, así que dejan de contar como botín
function L:AddLootSale(itemID, count)
    if not itemID or not count or count <= 0 or not T.charDB.looted[itemID] then return end
    local d = Day()
    d.lootsold = d.lootsold or {}
    Add(d.lootsold, itemID, count)
    self.session.lootsold = self.session.lootsold or {}
    Add(self.session.lootsold, itemID, count)
end

function L:RecordLoot(itemID, count, kind)
    local d = Day()
    local z = ZoneEntry()
    if z then Add(z.items, itemID, count) end
    if T.Farm then T.Farm:OnLoot(itemID, count, kind) end
    if kind == "gather" then
        d.gather = d.gather or {}
        Add(d.gather, itemID, count)
        Add(self.session.gather, itemID, count)
        T.charDB.gathered[itemID] = true
    else
        Add(d.loot, itemID, count)
        Add(self.session.loot, itemID, count)
        T.charDB.looted[itemID] = true
    end
    T:Fire("LOOT_RECORDED", itemID, count)
    T:Fire("LEDGER_UPDATED")
end

----------------------------------------------------------------------
-- Consultas para el panel
-- period: "session", "today", "7", "30", "all"
----------------------------------------------------------------------
local function Merge(dst, src)
    for k, v in pairs(src or {}) do dst[k] = (dst[k] or 0) + v end
end

----------------------------------------------------------------------
-- Filtro de personaje: nil = todos, o la clave "Nombre-Reino"
----------------------------------------------------------------------
function L:GetFilter()
    local f = T.settings.charFilter
    if f and not T.db.chars[f] then f = nil end
    return f
end

function L:SetFilter(key)
    T.settings.charFilter = key
    T:Fire("LEDGER_UPDATED")
end

-- Personajes incluidos en el filtro actual: { [clave] = charDB }
function L:SelectedChars()
    local f = self:GetFilter()
    if f then return { [f] = T.db.chars[f] } end
    return T.db.chars
end

function L:IncludesMe()
    local f = self:GetFilter()
    return not f or f == T.CharKey()
end

-- Nombre corto para mostrar (sin el reino si es el tuyo)
function L:CharLabel(key)
    if not key then return Tr["Todos"] end
    local name, realm = key:match("^(.-)%-(.*)$")
    if not name then return key end
    if realm == "" or realm == GetRealmName() then return name end
    return name .. Tr[" |cff888888("] .. realm .. Tr[")|r"]
end

-- Lista de personajes guardados, ordenada por nombre
function L:CharList()
    local list = {}
    for ck, c in pairs(T.db.chars) do
        list[#list + 1] = { key = ck, class = c.class, money = c.money or 0 }
    end
    table.sort(list, function(a, b) return a.key < b.key end)
    return list
end

-- Número de días distintos con datos (para la media de "Todo")
function L:DayCount()
    local seen, n = {}, 0
    for _, c in pairs(self:SelectedChars()) do
        for key in pairs(c.days or {}) do
            if not seen[key] then seen[key] = true; n = n + 1 end
        end
    end
    return n
end

function L:Totals(period)
    local res = { inc = {}, exp = {}, loot = {}, gather = {}, lootsold = {}, matsold = 0, incTotal = 0, expTotal = 0 }
    if period == "session" then
        -- La sesión sólo existe para el personaje conectado
        if self:IncludesMe() then
            Merge(res.inc, self.session.inc); Merge(res.exp, self.session.exp); Merge(res.loot, self.session.loot)
            Merge(res.gather, self.session.gather); res.matsold = self.session.matsold or 0
            Merge(res.lootsold, self.session.lootsold)
        end
        res.seconds = time() - self.session.start
    else
        local cutoff
        if period == "today" then cutoff = T.Today()
        elseif period == "7" then cutoff = date("%Y-%m-%d", time() - 6 * 86400)
        elseif period == "30" then cutoff = date("%Y-%m-%d", time() - 29 * 86400)
        else cutoff = "0000" end
        for _, c in pairs(self:SelectedChars()) do
            for key, d in pairs(c.days or {}) do
                if key >= cutoff then
                    Merge(res.inc, d.inc); Merge(res.exp, d.exp); Merge(res.loot, d.loot)
                    Merge(res.gather, d.gather); res.matsold = res.matsold + (d.matsold or 0)
                    Merge(res.lootsold, d.lootsold)
                end
            end
        end
    end
    for _, v in pairs(res.inc) do res.incTotal = res.incTotal + v end
    for _, v in pairs(res.exp) do res.expTotal = res.expTotal + v end
    res.net = res.incTotal - res.expTotal
    return res
end

-- Balance neto de los últimos n días (para la gráfica)
function L:DailyNet(n)
    local out = {}
    local chars = self:SelectedChars()
    for i = n - 1, 0, -1 do
        local key = date("%Y-%m-%d", time() - i * 86400)
        local inc, exp = 0, 0
        for _, c in pairs(chars) do
            local d = c.days and c.days[key]
            if d then
                for _, v in pairs(d.inc) do inc = inc + v end
                for _, v in pairs(d.exp) do exp = exp + v end
            end
        end
        out[#out + 1] = { key = key, inc = inc, exp = exp, net = inc - exp }
    end
    return out
end

-- Oro de un personaje al final de cada día de "keys" (ascendentes).
-- Usa las fotos diarias; los días sin foto mantienen el último valor y los
-- anteriores a la primera foto se reconstruyen restando el neto de cada día.
local function CharGoldSeries(c, keys, isMe)
    local snaps = c.gold or {}
    local anchorKey, anchorVal
    for k, v in pairs(snaps) do
        if not anchorKey or k < anchorKey then anchorKey, anchorVal = k, v end
    end
    if not anchorKey then anchorKey, anchorVal = T.Today(), (isMe and GetMoney() or c.money or 0) end

    local function NetBetween(fromKey, toKey) -- neto de los días (fromKey, toKey]
        local net = 0
        for k, d in pairs(c.days or {}) do
            if k > fromKey and k <= toKey then
                for _, v in pairs(d.inc) do net = net + v end
                for _, v in pairs(d.exp) do net = net - v end
            end
        end
        return net
    end

    local last
    for k, v in pairs(snaps) do
        if k < keys[1] and (not last or k > last.k) then last = { k = k, v = v } end
    end
    last = last and last.v
    local out = {}
    for i, key in ipairs(keys) do
        local v
        if snaps[key] then v = snaps[key]; last = v
        elseif key > anchorKey then v = last or anchorVal
        else v = anchorVal - NetBetween(key, anchorKey) end
        if isMe and key == T.Today() then v = GetMoney() end
        out[i] = math.max(0, v)
    end
    return out
end

-- Oro total por día (de los personajes seleccionados), últimos n días
function L:DailyGold(n)
    local keys = {}
    for i = n - 1, 0, -1 do keys[#keys + 1] = date("%Y-%m-%d", time() - i * 86400) end
    local out = {}
    for i, key in ipairs(keys) do out[i] = { key = key, gold = 0 } end
    for ck, c in pairs(self:SelectedChars()) do
        local series = CharGoldSeries(c, keys, ck == T.CharKey())
        for i, v in ipairs(series) do out[i].gold = out[i].gold + v end
    end
    return out
end

-- Oro de los personajes seleccionados (todos o uno)
-- Neto (ingresos - gastos) de un personaje desde el día "cutoff" (YYYY-MM-DD)
function L:CharNet(c, cutoff)
    local net = 0
    for key, d in pairs(c.days or {}) do
        if key >= cutoff then
            for _, v in pairs(d.inc or {}) do net = net + v end
            for _, v in pairs(d.exp or {}) do net = net - v end
        end
    end
    return net
end

-- Resumen de todos tus personajes (sin filtro)
function L:AllChars()
    local today = T.Today()
    local week = date("%Y-%m-%d", time() - 6 * 86400)
    local list = {}
    for ck, c in pairs(T.db.chars) do
        local me = ck == T.CharKey()
        list[#list + 1] = {
            key = ck, class = c.class, level = me and UnitLevel("player") or c.level,
            money = me and GetMoney() or (c.money or 0),
            today = self:CharNet(c, today), week = self:CharNet(c, week),
            lastSeen = me and time() or c.lastSeen or c.lastSave, me = me,
        }
    end
    table.sort(list, function(a, b) return a.money > b.money end)
    return list
end

function L:AllCharsMoney()
    local total, list = 0, {}
    for ck, c in pairs(self:SelectedChars()) do
        local money = (ck == T.CharKey()) and GetMoney() or (c.money or 0)
        total = total + money
        list[#list + 1] = { name = ck, money = money, class = c.class }
    end
    table.sort(list, function(a, b) return a.money > b.money end)
    return total, list
end

-- Bolsas de los personajes seleccionados (las del conectado, en vivo)
function L:Bags()
    local items = {}
    for ck, c in pairs(self:SelectedChars()) do
        if ck == T.CharKey() then Merge(items, T.Analysis:BagItems())
        else Merge(items, c.bags) end
    end
    return items
end

----------------------------------------------------------------------
-- Botín de objetos: mensajes de chat de botín
----------------------------------------------------------------------
local function ToPattern(fmt)
    if not fmt then return nil end
    fmt = fmt:gsub("%%%d%$", "%%")                       -- %1$s -> %s
    fmt = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")  -- escapar caracteres mágicos
    fmt = fmt:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    return "^" .. fmt .. "$"
end

local lootPatterns = {}
local function BuildLootPatterns()
    local function add(fmt, multi, pushed)
        local p = ToPattern(fmt)
        if p then table.insert(lootPatterns, { p = p, multi = multi, pushed = pushed }) end
    end
    add(LOOT_ITEM_SELF_MULTIPLE, true)
    add(LOOT_ITEM_PUSHED_SELF_MULTIPLE, true, true)
    add(LOOT_ITEM_SELF, false)
    add(LOOT_ITEM_PUSHED_SELF, false, true)
end

-- Origen de cada objeto de la ventana de botín: enemigo o recolección
local lootKinds, lootKindsAt, lootedCorpses, corpseCount = {}, 0, {}, 0
local TRADEGOODS = (Enum and Enum.ItemClass and Enum.ItemClass.Tradegoods) or 7

local function GuidKind(guid)
    if not guid or T.IsSecret(guid) then return nil end
    return guid:match("^(%a+)%-")
end

local function ClassOf(itemID)
    local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not get then return nil end
    local ok, _, _, _, _, _, classID = pcall(get, itemID)
    return ok and classID or nil
end

local function OnLootOpened()
    wipe(lootKinds); lootKindsAt = GetTime()
    if not GetNumLootItems then return end
    local fishing = IsFishingLoot and IsFishingLoot()
    local corpses = {}
    for slot = 1, GetNumLootItems() do
        local link = GetLootSlotLink(slot)
        local id = link and T.ItemIDFromLink(link)
        if id then
            local guid = GetLootSourceInfo and GetLootSourceInfo(slot)
            local gk = GuidKind(guid)
            local kind = "mob"
            if fishing then
                kind = "gather"
            elseif gk == "GameObject" then
                -- Vetas, hierbas... (los cofres con equipo siguen contando como botín)
                if ClassOf(id) == TRADEGOODS then kind = "gather" end
            elseif gk == "Creature" and lootedCorpses[guid] and not lootedCorpses[guid][id]
                and ClassOf(id) == TRADEGOODS then
                kind = "gather" -- objeto nuevo al volver a saquear el mismo cadáver: desuello
            end
            lootKinds[id] = kind
            if gk == "Creature" then
                corpses[guid] = corpses[guid] or {}
                corpses[guid][id] = true
            end
        end
    end
    -- Solo hace falta recordar los cadáveres recientes (para el desuello)
    if corpseCount > 300 then wipe(lootedCorpses); corpseCount = 0 end
    for guid, ids in pairs(corpses) do
        local seen = lootedCorpses[guid]
        if not seen then seen = {}; lootedCorpses[guid] = seen; corpseCount = corpseCount + 1 end
        for id in pairs(ids) do seen[id] = true end
    end
end

local function OnLootMsg(msg)
    if type(msg) ~= "string" or T.IsSecret(msg) then return end
    for _, lp in ipairs(lootPatterns) do
        local link, count = msg:match(lp.p)
        if link then
            -- Los objetos "recibidos" (no saqueados) mientras compras/comercias no son botín
            if lp.pushed and (Active("merchant") or Active("ah") or Active("mail") or Active("trade")) then return end
            local id = T.ItemIDFromLink(link)
            if id then
                local kind = (GetTime() - lootKindsAt < 10 and lootKinds[id]) or "mob"
                L:RecordLoot(id, tonumber(count) or 1, kind)
            end
            return
        end
    end
end

----------------------------------------------------------------------
-- Registro de operaciones de subasta (charDB.ahlog)
-- entrada = { t, kind = "sale"|"buy"|"post"|"cancel"|"expired", item, name,
--             qty, total, unit, cut, deposit, fee }
----------------------------------------------------------------------
local MAX_LOG = 1000
local pendingBuy, lastSearchKey

local function Log(e)
    local log = T.charDB.ahlog
    e.t = e.t or time()
    log[#log + 1] = e
    while #log > MAX_LOG do table.remove(log, 1) end
    T:Fire("LEDGER_UPDATED")
    return e
end

local function LastEntry(kind, secs)
    local log = T.charDB.ahlog
    for i = #log, math.max(1, #log - 10), -1 do
        local e = log[i]
        if e.kind == kind and time() - e.t <= secs then return e end
    end
end

local function IDFromName(name)
    if not name or T.IsSecret(name) then return nil end
    local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not get then return nil end
    local ok, id = pcall(get, name)
    return ok and id or nil
end

local function IDFromLocation(loc)
    if not loc or not C_Item or not C_Item.GetItemID then return nil end
    local ok, id = pcall(C_Item.GetItemID, loc)
    return ok and id or nil
end

-- Lo llama RecordMoney con cada movimiento de oro ya clasificado
function L:OnAHMoney(cat, amount)
    if cat == "ahdeposit" then
        local e = LastEntry("post", 15)
        if e and not e.deposit then e.deposit = amount
        else Log({ kind = "post", deposit = amount }) end
    elseif cat == "ahbuy" then
        local p = pendingBuy
        if p and GetTime() - p.at < 60 then
            pendingBuy = nil
            Log({ kind = "buy", item = p.item, qty = p.qty, total = amount, unit = amount / math.max(1, p.qty or 1) })
        else
            Log({ kind = "buy", total = amount })
        end
    elseif cat == "ahcancel" then
        local e = LastEntry("cancel", 15)
        if e then e.fee = (e.fee or 0) + amount else Log({ kind = "cancel", fee = amount }) end
    end
end

-- Registro combinado de los personajes seleccionados, del más reciente al más antiguo
function L:AHLog()
    local out = {}
    for ck, c in pairs(self:SelectedChars()) do
        for _, e in ipairs(c.ahlog or {}) do out[#out + 1] = { e = e, char = ck } end
    end
    table.sort(out, function(a, b) return a.e.t > b.e.t end)
    return out
end

-- Pérdidas en la subasta: la fianza de lo que caduca o cancelas no se
-- devuelve, y cancelar además cuesta. Emparejamos cada caducada/cancelada
-- con la publicación más antigua de ese objeto aún sin cerrar (las ventas
-- cierran publicaciones también, porque esas fianzas sí se devuelven).
-- Devuelve: { total, deposits, fees, unsold, byEntry = { [entrada] = perdido } }
function L:AHLosses()
    local res = { total = 0, deposits = 0, fees = 0, unsold = 0, byEntry = {} }
    for _, c in pairs(self:SelectedChars()) do
        local open = {}
        for _, e in ipairs(c.ahlog or {}) do
            local key = e.item or e.name
            if e.kind == "post" and key then
                open[key] = open[key] or {}
                table.insert(open[key], e)
            elseif e.kind == "sale" and key and open[key] and open[key][1] then
                table.remove(open[key], 1)
            elseif e.kind == "expired" or e.kind == "cancel" then
                local post = key and open[key] and table.remove(open[key], 1)
                local dep = post and post.deposit or 0
                local fee = e.fee or 0
                res.unsold = res.unsold + 1
                res.deposits = res.deposits + dep
                res.fees = res.fees + fee
                res.total = res.total + dep + fee
                res.byEntry[e] = { deposit = dep, fee = fee, known = post ~= nil }
            end
        end
    end
    return res
end

local function HookAH()
    local AH = C_AuctionHouse
    if not AH then return end
    local function hook(name, fn) if AH[name] then hooksecurefunc(AH, name, fn) end end

    hook("PostCommodity", function(loc, _, qty, unit)
        Log({ kind = "post", item = IDFromLocation(loc), qty = qty, unit = unit, total = (unit or 0) * (qty or 1) })
    end)
    hook("PostItem", function(loc, _, qty, bid, buyout)
        local unit = buyout or bid
        Log({ kind = "post", item = IDFromLocation(loc), qty = qty, unit = unit, total = (unit or 0) * (qty or 1) })
    end)

    -- Compras: recordamos qué y cuánto, y lo apuntamos cuando sale el oro
    hook("ConfirmCommoditiesPurchase", function(itemID, qty)
        pendingBuy = { item = itemID, qty = qty, at = GetTime() }
    end)
    hook("PlaceBid", function(auctionID)
        local item, qty = lastSearchKey and lastSearchKey.itemID, 1
        if lastSearchKey and AH.GetNumItemSearchResults then
            pcall(function()
                for i = 1, AH.GetNumItemSearchResults(lastSearchKey) do
                    local r = AH.GetItemSearchResultInfo(lastSearchKey, i)
                    if r and r.auctionID == auctionID then qty = r.quantity or 1; break end
                end
            end)
        end
        pendingBuy = { item = item, qty = qty, at = GetTime() }
    end)

    -- Cancelaciones: buscamos la subasta entre las tuyas para saber qué era
    hook("CancelAuction", function(auctionID)
        Mark("cancel")
        local e = { kind = "cancel" }
        pcall(function()
            for i = 1, AH.GetNumOwnedAuctions() do
                local a = AH.GetOwnedAuctionInfo(i)
                if a and a.auctionID == auctionID then
                    e.item = a.itemKey and a.itemKey.itemID
                    e.qty = a.quantity
                    e.unit = a.buyoutAmount or a.bidAmount
                    break
                end
            end
        end)
        Log(e)
    end)

    T:On("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey) if type(itemKey) == "table" then lastSearchKey = itemKey end end)
    T:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(itemID) lastSearchKey = { itemID = itemID } end)
end

-- Cantidad de una venta cuando la factura no la trae (este servidor manda 0):
-- buscamos la última vez que publicaste ese objeto y dividimos por su precio
local function InferSaleQty(sale, log)
    if not sale.item or not sale.total then return nil end
    local post
    for _, e in ipairs(log) do
        if e.kind == "post" and e.item == sale.item and e.unit and e.unit > 0
            and (e.t or 0) <= (sale.t or time()) then post = e end
    end
    if not post then return nil end
    local q = sale.total / post.unit
    local r = math.floor(q + 0.5)
    if r >= 1 and math.abs(q - r) <= 0.02 * q + 0.01 then return r end
    return nil
end

-- Ventas: el correo de la subasta trae la factura (precio, comisión, fianza)
local seenInvoices = {}
local function LogSale(index)
    if not GetInboxInvoiceInfo or not index then return end
    local invoiceType, itemName, buyer, bid, _, deposit, consignment, _, _, count = GetInboxInvoiceInfo(index)
    if invoiceType ~= "seller" or not bid or T.IsSecret(bid) then return end
    local key = table.concat({ tostring(itemName), tostring(bid), tostring(count), tostring(buyer) }, "|")
    if seenInvoices[key] and GetTime() - seenInvoices[key] < 10 then return end
    seenInvoices[key] = GetTime()
    local saleID = IDFromName(itemName)
    -- Cantidad: de la factura, del asunto del correo ("... (5)") o deducida de tu publicación
    if not count or count < 1 then
        count = nil
        local ok, _, _, _, subject = pcall(GetInboxHeaderInfo, index)
        local n = ok and type(subject) == "string" and not T.IsSecret(subject) and tonumber(subject:match("%((%d+)%)%s*$"))
        if n and n > 0 then count = n end
    end
    local e = { kind = "sale", name = itemName, item = saleID, qty = count, total = bid,
                cut = consignment, deposit = deposit, t = time() }
    e.qty = e.qty or InferSaleQty(e, T.charDB.ahlog)
    e.unit = e.qty and bid / e.qty or nil
    L:AddMaterialSale(saleID, bid - (consignment or 0))
    L:AddLootSale(saleID, e.qty or 1)
    -- Para la sesión de farmeo: lo cobrado de verdad (con la fianza que te devuelven)
    if T.Farm and saleID then T.Farm:OnItemSold(saleID, e.qty or 1, bid - (consignment or 0) + (deposit or 0)) end
    Log(e)
end

local expiredPattern
local function OnSystemMsg(msg)
    if type(msg) ~= "string" or T.IsSecret(msg) or not expiredPattern then return end
    local name = msg:match(expiredPattern)
    if name then
        local id = T.ItemIDFromLink(name)
        if not id then
            name = name:gsub("|c%x+|H.-|h%[(.-)%]|h|r", "%1")
            id = IDFromName(name)
        end
        Log({ kind = "expired", name = name, item = id })
    end
end

----------------------------------------------------------------------
-- Inicialización y eventos
----------------------------------------------------------------------
local lastMoney

T:OnInit(function()
    L:ResetSession()
    TrackGoldFn = TrackGold
    SeedRecords()
    -- Ventas antiguas guardadas con cantidad 0: la deducimos si se puede
    -- (solo una vez por venta: si no se pudo deducir, no lo intentamos en cada inicio)
    for _, e in ipairs(T.charDB.ahlog or {}) do
        if e.kind == "sale" and (e.qty or 0) < 1 and not e.qtyTried then
            e.qty = InferSaleQty(e, T.charDB.ahlog)
            e.unit = e.qty and e.total and e.total / e.qty or nil
            if not e.qty then e.qtyTried = true end
        end
    end
    Prune()
    -- Objetos despojados en días anteriores (datos de versiones previas)
    for _, d in pairs(T.charDB.days) do
        for id in pairs(d.loot or {}) do T.charDB.looted[id] = true end
    end
    BuildLootPatterns()

    -- Personajes guardados con 0 de oro por el fallo del cierre de sesión:
    -- su última foto diaria del oro es el dato bueno
    for _, c in pairs(T.db.chars) do
        local lastDay, val
        for day, v in pairs(c.gold or {}) do
            if not lastDay or day > lastDay then lastDay, val = day, v end
        end
        if val and val > 0 and (c.money or 0) == 0 then c.money = val end
    end

    T:On("PLAYER_ENTERING_WORLD", function()
        lastMoney = GetMoney()
        T.charDB.money = lastMoney
        SnapGold(lastMoney)
    end)
    T:On("PLAYER_MONEY", function()
        local cur = GetMoney()
        if lastMoney then
            local delta = cur - lastMoney
            if delta ~= 0 then RecordMoney(delta) end
        end
        lastMoney = cur
        T.charDB.money = cur
        SnapGold(cur)
    end)

    -- Ventanas (eventos clásicos)
    local pairsEv = {
        { "LOOT_OPENED", "LOOT_CLOSED", "loot" },
        { "MERCHANT_SHOW", "MERCHANT_CLOSED", "merchant" },
        { "MAIL_SHOW", "MAIL_CLOSED", "mail" },
        { "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "ah" },
        { "TRAINER_SHOW", "TRAINER_CLOSED", "trainer" },
        { "TAXIMAP_OPENED", "TAXIMAP_CLOSED", "taxi" },
        { "TRADE_SHOW", "TRADE_CLOSED", "trade" },
        { "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED", "gbank" },
        { "BARBER_SHOP_OPEN", "BARBER_SHOP_CLOSE", "barber" },
    }
    for _, e in ipairs(pairsEv) do
        local name = e[3]
        T:On(e[1], function() SetOpen(name, true) end)
        T:On(e[2], function() SetOpen(name, false) end)
    end

    -- Ventanas (gestor de interacciones moderno)
    local PIT = Enum and Enum.PlayerInteractionType
    if PIT then
        local map = {}
        local function m(key, name) if PIT[key] then map[PIT[key]] = name end end
        m("Merchant", "merchant"); m("MailInfo", "mail"); m("Auctioneer", "ah")
        m("Trainer", "trainer"); m("TaxiNode", "taxi"); m("TradePartner", "trade")
        m("GuildBanker", "gbank"); m("Barber", "barber")
        T:On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(t) if map[t] then SetOpen(map[t], true) end end)
        T:On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(t) if map[t] then SetOpen(map[t], false) end end)
    end

    T:On("QUEST_TURNED_IN", function() Mark("quest") end)
    T:On("QUEST_COMPLETE", function() Mark("quest"); SetOpen("quest", true) end)
    T:On("QUEST_FINISHED", function() SetOpen("quest", false) end)
    -- Con despojo automático el dinero puede llegar sin ventana de botín abierta
    T:On("LOOT_READY", function() SetOpen("loot", true) end)
    T:On("CHAT_MSG_MONEY", function() Mark("lootmoney") end)

    if RepairAllItems then hooksecurefunc("RepairAllItems", function() Mark("repair") end) end
    if C_AuctionHouse then
        if C_AuctionHouse.PostItem then hooksecurefunc(C_AuctionHouse, "PostItem", function() Mark("post") end) end
        if C_AuctionHouse.PostCommodity then hooksecurefunc(C_AuctionHouse, "PostCommodity", function() Mark("post") end) end
    end
    if PostAuction then hooksecurefunc("PostAuction", function() Mark("post") end) end
    if StartAuction then hooksecurefunc("StartAuction", function() Mark("post") end) end

    -- Correo: identificamos si el dinero viene de una venta en subasta
    local function OnTakeMail(index)
        L.mailKind = nil
        if GetInboxInvoiceInfo and index then
            local invoiceType = GetInboxInvoiceInfo(index)
            L.mailKind = invoiceType
            LogSale(index)
        end
    end
    if TakeInboxMoney then hooksecurefunc("TakeInboxMoney", OnTakeMail) end
    if AutoLootMailItem then hooksecurefunc("AutoLootMailItem", OnTakeMail) end

    T:On("CHAT_MSG_LOOT", OnLootMsg)
    T:Listen("LOOT_CONTENTS", OnLootOpened)
    C_Timer.NewTicker(ZONE_TICK, ZoneTick)

    -- Ventas al vendedor: qué objeto vendes (para saber si era un material recolectado)
    local function OnUseItem(bag, slot)
        if not Active("merchant") or not C_Container or not bag or not slot then return end
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if not info or not info.itemID then return end
        local _, _, _, _, sellPrice = T.ItemInfo(info.itemID)
        if sellPrice and sellPrice > 0 then
            L:AddMaterialSale(info.itemID, sellPrice * (info.stackCount or 1))
            L:AddLootSale(info.itemID, info.stackCount or 1)
            if T.Farm then T.Farm:OnItemSold(info.itemID, info.stackCount or 1, sellPrice * (info.stackCount or 1)) end
        end
    end
    if C_Container and C_Container.UseContainerItem then hooksecurefunc(C_Container, "UseContainerItem", OnUseItem)
    elseif UseContainerItem then hooksecurefunc("UseContainerItem", OnUseItem) end

    HookAH()
    expiredPattern = ToPattern(ERR_AUCTION_EXPIRED_S)
    T:On("CHAT_MSG_SYSTEM", OnSystemMsg)

    -- Caducadas y canceladas también por el correo ("Subasta caducada: X"),
    -- que llega siempre aunque el servidor no mande el aviso del chat
    local mailPatterns = {}
    if AUCTION_EXPIRED_MAIL_SUBJECT then mailPatterns[#mailPatterns + 1] = { ToPattern(AUCTION_EXPIRED_MAIL_SUBJECT), "expired" } end
    if AUCTION_REMOVED_MAIL_SUBJECT then mailPatterns[#mailPatterns + 1] = { ToPattern(AUCTION_REMOVED_MAIL_SUBJECT), "cancel" } end
    local function ScanMail()
        if #mailPatterns == 0 or not GetInboxNumItems then return end
        T.charDB.ahMailSeen = T.charDB.ahMailSeen or {}
        local seenMail = T.charDB.ahMailSeen
        for i = 1, GetInboxNumItems() or 0 do
            local ok, _, _, _, subject, _, _, daysLeft = pcall(GetInboxHeaderInfo, i)
            if ok and type(subject) == "string" and not T.IsSecret(subject) and daysLeft then
                for _, mp in ipairs(mailPatterns) do
                    local name = subject:match(mp[1])
                    if name then
                        -- La fecha en que caduca el correo identifica cada carta
                        local key = subject .. "@" .. math.floor((time() + daysLeft * 86400) / 3600)
                        if not seenMail[key] then
                            seenMail[key] = time()
                            local id = IDFromName(name)
                            local dup = LastEntry(mp[2], 3600)
                            if not (dup and (dup.name == name or (id and dup.item == id))) then
                                Log({ kind = mp[2], name = name, item = id })
                            end
                        end
                        break
                    end
                end
            end
        end
        -- Olvidamos cartas de hace más de 40 días
        for k, t in pairs(seenMail) do if time() - t > 40 * 86400 then seenMail[k] = nil end end
    end
    T:On("MAIL_INBOX_UPDATE", ScanMail)
end)

----------------------------------------------------------------------
-- Datos de antes de la 0.3.30: se guardaban solo con el nombre, así que los personajes que se
-- llaman igual los compartían. No se puede saber de quién es cada cosa: se le pregunta al jugador.
----------------------------------------------------------------------
-- Une src en dst: suma los números y junta las tablas
local function Sum(dst, src)
    for k, v in pairs(src or {}) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            Sum(dst[k], v)
        elseif type(v) == "number" and type(dst[k]) == "number" then dst[k] = dst[k] + v
        elseif dst[k] == nil then dst[k] = v end
    end
end

local function Fill(dst, src)
    for k, v in pairs(src or {}) do if dst[k] == nil then dst[k] = v end end
end

-- Los datos antiguos con el nombre de este personaje, si quedan
function L:OldData()
    local old = T.OldCharKey()
    if old == T.CharKey() then return nil end
    return T.db.chars[old], old
end

-- Pasa los datos antiguos a este personaje, sin perder lo que ya lleve apuntado con su apellido
function L:ClaimOldData()
    local o, oldKey = self:OldData()
    if not o then return false end
    local c, ck = T.charDB, T.CharKey()
    for _, k in ipairs({ "days", "gold", "learned", "gathered", "looted", "ahMailSeen", "zones", "records", "farms", "ahlog" }) do
        c[k] = c[k] or {}
    end
    Sum(c.days, o.days)
    for name, z in pairs(o.zones or {}) do
        local mine = c.zones[name]
        if mine then
            local last = math.max(mine.last or 0, z.last or 0)
            Sum(mine, z); mine.last = last
        else c.zones[name] = z end
    end
    for _, k in ipairs({ "gold", "learned", "gathered", "looted", "ahMailSeen" }) do Fill(c[k], o[k]) end

    local r, q = c.records, o.records or {}
    r.lifeInc, r.lifeExp = (r.lifeInc or 0) + (q.lifeInc or 0), (r.lifeExp or 0) + (q.lifeExp or 0)
    for _, k in ipairs({ "bigIn", "bigOut", "maxGold" }) do
        if q[k] and (not r[k] or q[k].v > r[k].v) then r[k] = q[k] end
    end
    if q.firstDay and (not r.firstDay or q.firstDay < r.firstDay) then r.firstDay = q.firstDay end

    -- La subasta va de lo antiguo a lo nuevo; las sesiones de farmeo, al revés
    local log = {}
    for _, e in ipairs(o.ahlog or {}) do log[#log + 1] = e end
    for _, e in ipairs(c.ahlog) do log[#log + 1] = e end
    while #log > MAX_LOG do table.remove(log, 1) end
    c.ahlog = log
    for _, f in ipairs(o.farms or {}) do c.farms[#c.farms + 1] = f end
    if not c.farm then c.farm = o.farm end

    -- El oro, las bolsas, el nivel y la clase son los de ahora. El banco, hasta que lo abra.
    if o.inv and o.inv.bank and not (c.inv and c.inv.bank) then
        c.inv = c.inv or {}
        c.inv.bank, c.inv.bankAt = o.inv.bank, o.inv.bankAt
    end

    local sr = T.db.statRecords
    if sr and sr[oldKey] then sr[ck], sr[oldKey] = sr[oldKey], nil end
    T.db.chars[oldKey] = nil
    if T.settings.charFilter == oldKey then T.settings.charFilter = ck end
    T.Recipes:Rebuild()
    T:Fire("LEDGER_UPDATED")
    return true
end

-- Pregunta una vez por personaje; con /sf personaje vuelve a preguntar
function L:AskOldData(again)
    local o, oldKey = self:OldData()
    if not o or (not again and o.notMine and o.notMine[T.CharKey()]) then return false end
    StaticPopupDialogs["STONKS_OLD_DATA"] = StaticPopupDialogs["STONKS_OLD_DATA"] or {
        text = Tr["Stonks Forever ya distingue a los personajes por su apellido.\n\nHay datos guardados solo como «%s». ¿Los paso a %s?\n\nSi tienes varios personajes con ese nombre, están mezclados: pásalos al que más uses."],
        button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function()
            if L:ClaimOldData() then T:Print((Tr["datos antiguos pasados a %s."]):format(L:CharLabel(T.CharKey()))) end
        end,
        OnCancel = function(_, _, reason)
            local d = L:OldData()
            if d and reason == "clicked" then
                d.notMine = d.notMine or {}
                d.notMine[T.CharKey()] = true
                T:Print(Tr["este personaje empieza de cero. Si te has equivocado, escribe |cffffd100/sf personaje|r."])
            end
        end,
    }
    StaticPopup_Show("STONKS_OLD_DATA", self:CharLabel(oldKey), self:CharLabel(T.CharKey()))
    return true
end

T:OnInit(function()
    if L:OldData() then C_Timer.After(5, function() L:AskOldData() end) end
end)
