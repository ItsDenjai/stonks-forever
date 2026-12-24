-- StonksForever: escaneo de la casa de subastas y base de datos de precios
local _, T = ...
local Tr = T.Tr

local P = {}
T.Prices = P
P.version = 0          -- sube cada vez que cambian los precios (invalida cachés)
P.scanning = false

local FULL_SCAN_COOLDOWN = 15 * 60
local CHUNK = 2500

----------------------------------------------------------------------
-- Libros de precios: uno por casa de subastas
--   "faction" = la de tu facción (Horda o Alianza, cada una la suya)
--   "neutral" = la de los goblins (Bahía del Botín, Gadgetzan, Vista Eterna),
--               compartida por las dos facciones y con su propia comisión
----------------------------------------------------------------------
P.active = "faction"

local function Realm() return GetRealmName() or "?" end
local function KeyOf(kind)
    if kind == "neutral" then return Realm() .. "-Neutral" end
    if kind == "Horde" or kind == "Alliance" then return Realm() .. "-" .. kind end
    return T.RealmKey()
end

function P:Book(kind)
    kind = kind or self.active
    if kind == "faction" then return T.realmDB end
    local key = KeyOf(kind)
    local b = StonksForeverDB.realms[key]
    if not b then
        b = { prices = {}, lastFullScan = 0, scanCount = 0 }
        StonksForeverDB.realms[key] = b
    end
    b.prices = b.prices or {}
    return b
end

local function DB() return P:Book().prices end

local FACTION_LABEL = { Horde = FACTION_HORDE or "Horda", Alliance = FACTION_ALLIANCE or "Alianza" }
function P:Label(kind)
    kind = kind or self.active
    if kind == "neutral" then return Tr["Neutral"] end
    if kind == "faction" then kind = UnitFactionGroup("player") end
    return FACTION_LABEL[kind] or Tr["Tu facción"]
end

-- Comisión de la subasta activa (la neutral cobra más)
function P:Cut(kind)
    kind = kind or self.active
    if kind == "neutral" then return T.settings.neutralCut or 0.15 end
    return T.settings.ahCut or 0.05
end

-- Las otras subastas con datos (para comparar en el tooltip): { { label, book } }
function P:OtherBooks()
    local out = {}
    local mine = UnitFactionGroup("player")
    local other = mine == "Horde" and "Alliance" or mine == "Alliance" and "Horde" or nil
    local list = {}
    if self.active == "neutral" then list[#list + 1] = "faction" end
    if other then list[#list + 1] = other end
    if self.active ~= "neutral" then list[#list + 1] = "neutral" end
    for _, kind in ipairs(list) do
        local b = kind == "faction" and T.realmDB or StonksForeverDB.realms[KeyOf(kind)]
        if b and b.prices and next(b.prices) then out[#out + 1] = { label = self:Label(kind), book = b } end
    end
    return out
end

-- Mínimo y fecha de un objeto en otro libro
function P:GetFrom(book, itemID)
    local p = book and book.prices and book.prices[itemID]
    if not p then return nil end
    return p.min or p.market, p.last
end

-- ¿Es neutral la subasta que acabas de abrir?
local NEUTRAL_TOWNS = {
    ["Bahía del Botín"] = true, ["Booty Bay"] = true,
    ["Gadgetzan"] = true,
    ["Vista Eterna"] = true, ["Everlook"] = true,
}
function P:DetectNeutral()
    local sub = GetSubZoneText and GetSubZoneText() or ""
    local zone = GetRealZoneText and GetRealZoneText() or ""
    if NEUTRAL_TOWNS[sub] or NEUTRAL_TOWNS[zone] then return true end
    -- Los subastadores goblin no son de ninguna facción
    if UnitExists("npc") then
        local f = UnitFactionGroup("npc")
        if f ~= "Horde" and f ~= "Alliance" then return true end
    end
    return false
end

----------------------------------------------------------------------
-- Cálculo del valor de mercado de un lote de subastas
-- list = { {precioUnidad, cantidad}, ... }
-- Toma el ~15 % más barato del volumen, descartando saltos de precio
-- (subastas trampa), y hace una media ponderada.
----------------------------------------------------------------------
local function ComputeMarket(list)
    if #list == 0 then return nil end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local total = 0
    for i = 1, #list do total = total + list[i][2] end
    local target = math.max(1, total * T.settings.marketPct)

    local sum, qty, prev = 0, 0, nil
    for i = 1, #list do
        local price, count = list[i][1], list[i][2]
        if prev and qty >= target then break end
        if prev and price > prev * 1.3 and qty > 0 then break end
        sum = sum + price * count
        qty = qty + count
        prev = price
    end
    return math.floor(sum / qty + 0.5), list[1][1], total
end

local function Median(t)
    if #t == 0 then return nil end
    table.sort(t)
    local m = math.floor((#t + 1) / 2)
    if #t % 2 == 1 then return t[m] end
    return (t[m] + t[m + 1]) / 2
end

-- direct = true cuando viene de buscar el objeto en la subasta (lista completa y al momento):
-- es el dato más fiable, así que manda sobre el historial.
local THIN_MARKET = 20 -- con menos unidades a la venta, un precio disparado se considera sospechoso
local RECENT_WINDOW = 3600
-- Máximo reciente por entrada de precio (solo en memoria; claves débiles)
local recentHi = setmetatable({}, { __mode = "k" })
local recentT = setmetatable({}, { __mode = "k" })

function P:Record(itemID, market, minPrice, qty, direct)
    local db = DB()
    local p = db[itemID]
    if not p then p = { hist = {} }; db[itemID] = p end
    local today = T.DayNumber()
    p.min = minPrice
    p.qty = qty
    local now = time()
    p.last = now
    T.Hours:Add(self:Book(), itemID, minPrice, qty)
    -- Máximo al que ha estado el mínimo en la última hora (para el tooltip).
    -- Solo vale una hora, así que vive en memoria y no se guarda en el archivo.
    if minPrice and minPrice > 0 then
        local t = recentT[p]
        if not t or now - t >= RECENT_WINDOW then
            recentHi[p], recentT[p] = minPrice, now
        elseif minPrice > (recentHi[p] or 0) then
            recentHi[p] = minPrice
        end
    end
    p.obs, p.hi, p.hiT = nil, nil, nil   -- formatos antiguos

    if direct then
        -- Búsqueda directa: el precio actual es el bueno
        p.hist[today] = market
        p.market = market
        return
    end

    -- Filtro de precios absurdos solo en mercados con pocas unidades
    -- (p. ej. quedan 4 Hierros a 11 oro cuando valen 10 platas)
    if (qty or 0) < THIN_MARKET then
        local prev = p.hist[today]
        if prev and prev > 0 and (market > prev * 3 or market < prev / 3) then
            market = math.min(market, prev)
        end
        local older = {}
        for day, v in pairs(p.hist) do
            if day ~= today and today - day < T.settings.histDays then older[#older + 1] = v end
        end
        local olderMed = Median(older)
        if olderMed and market > olderMed * 3 then market = olderMed end
    end
    p.hist[today] = market

    local vals = {}
    for day, v in pairs(p.hist) do
        if today - day >= T.settings.histDays then
            p.hist[day] = nil
        else
            vals[#vals + 1] = v
        end
    end
    -- Valor de mercado = mediana del historial, pero pesando también el precio de hoy
    local med = Median(vals) or market
    p.market = math.floor((med + market) / 2 + 0.5)
end

-- Valor al que venderías ahora. p.market pesa el historial y tarda días en seguir al precio;
-- el mínimo que se acaba de ver manda, con límites para no tragarse una subasta trampa
-- (muy barata) ni un precio inflado (pocas unidades y carísimas).
local LIVE_AGE = 24 * 3600
local LIVE_LOW, LIVE_HIGH = 0.5, 1.5
local function LiveMarket(p)
    local market, mn = p.market, p.min
    if not market or not mn or mn <= 0 then return market end
    if mn > market and (p.qty or 0) >= THIN_MARKET then return mn end   -- mucho volumen: es el precio
    if not p.last or time() - p.last > LIVE_AGE then return market end
    return math.floor(math.max(market * LIVE_LOW, math.min(market * LIVE_HIGH, mn)) + 0.5)
end

-- market, min, lastSeen, qty  (en cobre por unidad)
function P:Get(itemID)
    local p = itemID and DB()[itemID]
    if not p then return nil end
    return LiveMarket(p), p.min, p.last, p.qty
end

-- Precio más alto al que ha estado el mínimo de la subasta en la última hora
function P:RecentMax(itemID)
    local p = itemID and DB()[itemID]
    local t = p and recentT[p]
    if not t or time() - t >= RECENT_WINDOW then return nil end
    return recentHi[p]
end

-- Número de objetos con precio (cacheado: contar 7.000 entradas cada segundo no sale gratis)
local countCache, countVersion, countBook
function P:Count()
    local db = DB()
    if countCache and countVersion == self.version and countBook == db then return countCache end
    local n = 0
    for _ in pairs(db) do n = n + 1 end
    countCache, countVersion, countBook = n, self.version, db
    return n
end

local function Changed()
    P.version = P.version + 1
    T:Fire("PRICES_UPDATED")
end

-- Igual que Changed, pero como mucho una vez por segundo (páginas del escaneo)
local changedQueued = false
local function ChangedSoon()
    P.version = P.version + 1          -- las cachés se invalidan ya
    if changedQueued then return end
    changedQueued = true
    C_Timer.After(1, function() changedQueued = false; T:Fire("PRICES_UPDATED") end)
end

-- Cambia la subasta cuyos precios se usan (tooltips, recomendaciones, Venta rápida...)
local function SetActive(kind)
    if P.active == kind then return end
    P.active = kind
    Changed()
    T:Fire("MARKET_CHANGED", kind)
end


----------------------------------------------------------------------
-- Estado del escaneo
-- Modo 1 "replicate": escaneo completo del servidor (ReplicateItems).
-- Modo 2 "browse": si el servidor no lo manda, recorremos la subasta
--   página a página con búsquedas normales (precio mínimo por objeto).
----------------------------------------------------------------------
local REPLICATE_WAIT = 20      -- segundos esperando el escaneo completo
local BROWSE_IDLE = 30         -- segundos sin respuesta en modo páginas
local token = 0                -- invalida temporizadores de escaneos anteriores

-- Registro de lo que va haciendo el escaneo (se ve en el panel junto a la subasta)
P.log = {}
local MAX_LOG = 8
function P:Log(text, kind)
    table.insert(self.log, 1, { t = time(), text = text, kind = kind })
    while #self.log > MAX_LOG do table.remove(self.log) end
    T:Fire("SCAN_LOG")
end

local function SetStatus(text)
    P.progressText = text
    T:Fire("SCAN_PROGRESS", P.progress)
end

local function EndScan()
    P.scanning = false
    P.mode = nil
    P.progress = nil
    P.progressText = nil
    P.browseFrac = nil
    token = token + 1
    T:Fire("SCAN_PROGRESS", nil)
end

local function Abort(msg)
    EndScan()
    -- Evita reintentos automáticos en bucle: esperamos al siguiente ciclo de 15 min
    P:Book().lastAttempt = time()
    if msg then T:Print(msg); P:Log(msg, "bad") end
end

local FINISH_CHUNK = 600   -- objetos por fotograma al guardar el escaneo

local function Finish(acc, n, label)
    -- Mientras se guarda, cerrar la subasta ya no cancela el escaneo
    P.progress = 1
    local book = P:Book()
    local ids = {}
    for itemID in pairs(acc) do ids[#ids + 1] = itemID end
    local items, i = 0, 0
    local myToken = token
    local function done()
        book.lastFullScan = time()
        book.lastAttempt = time()
        book.scanCount = (book.scanCount or 0) + 1
        EndScan()
        Changed()
        T:Print((Tr["%s: %d subastas, %d objetos con precio."]):format(label or Tr["escaneo completo"], n, items))
        P:Log((Tr["Escaneo listo: %d subastas, %d objetos con precio."]):format(n, items), "good")
        T:Fire("SCAN_FINISHED")
    end
    local function step()
        if myToken ~= token then return end
        local stop = math.min(i + FINISH_CHUNK, #ids)
        for k = i + 1, stop do
            local itemID = ids[k]
            local market, minPrice, qty = ComputeMarket(acc[itemID])
            if market then
                P:Record(itemID, market, minPrice, qty)
                items = items + 1
            end
        end
        i = stop
        if i >= #ids then done() else C_Timer.After(0, step) end
    end
    step()
end

----------------------------------------------------------------------
-- Modo 1: escaneo completo del servidor
----------------------------------------------------------------------
local function ProcessReplicate()
    if P.mode ~= "replicate" or P.progress then return end
    local n = C_AuctionHouse.GetNumReplicateItems() or 0
    if n == 0 then return end
    P.progress = 0
    P:Log((Tr["Recibidas %d subastas, calculando precios..."]):format(n))
    local acc, i, myToken = {}, 0, token
    local function step()
        if myToken ~= token then return end
        local stop = math.min(i + CHUNK, n)
        for idx = i, stop - 1 do
            local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = C_AuctionHouse.GetReplicateItemInfo(idx)
            if itemID and buyout and buyout > 0 and count and count > 0 then
                local a = acc[itemID]
                if not a then a = {}; acc[itemID] = a end
                a[#a + 1] = { buyout / count, count }
            end
        end
        i = stop
        P.progress = i / n
        T:Fire("SCAN_PROGRESS", P.progress)
        if i >= n then Finish(acc, n, Tr["escaneo completo"]) else C_Timer.After(0, step) end
    end
    step()
end

----------------------------------------------------------------------
-- Modo 2: recorrer la subasta por páginas
----------------------------------------------------------------------
-- Guarda los precios de las páginas que van llegando (tooltips al día durante el escaneo)
local function RecordBrowsePartial(results)
    results = results or C_AuctionHouse.GetBrowseResults() or {}
    local from = (P.browseDone or 0) + 1
    if from > #results then return end
    local acc = {}
    for i = from, #results do
        local r = results[i]
        local id = r.itemKey and r.itemKey.itemID
        if id and r.minPrice and r.minPrice > 0 then
            acc[id] = acc[id] or {}
            table.insert(acc[id], { r.minPrice, math.max(1, r.totalQuantity or 1) })
        end
    end
    P.browseDone = #results
    for itemID, list in pairs(acc) do
        local market, minPrice, qty = ComputeMarket(list)
        if market then P:Record(itemID, market, minPrice, qty) end
    end
    ChangedSoon()
end

local function FinishBrowse(results)
    results = results or C_AuctionHouse.GetBrowseResults() or {}
    local acc = {}
    for _, r in ipairs(results) do
        local id = r.itemKey and r.itemKey.itemID
        if id and r.minPrice and r.minPrice > 0 then
            acc[id] = acc[id] or {}
            table.insert(acc[id], { r.minPrice, math.max(1, r.totalQuantity or 1) })
        end
    end
    P:Book().lastBrowseCount = #results   -- referencia para el % del próximo escaneo
    Finish(acc, #results, Tr["escaneo por páginas completo (precio mínimo)"])
end

local function RequestMoreBrowse()
    if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
        P.waitThrottle = true      -- seguimos cuando el servidor nos deje (AUCTION_HOUSE_THROTTLED_SYSTEM_READY)
        return
    end
    P.waitThrottle = false
    C_AuctionHouse.RequestMoreBrowseResults()
end

local function OnBrowseResults()
    if not P.scanning or P.mode ~= "browse" then return end
    P.lastBrowseEvent = GetTime()
    local results = C_AuctionHouse.GetBrowseResults() or {}
    local n = #results
    -- El servidor no dice cuántos objetos hay en total: usamos el total del último escaneo
    local total = P:Book().lastBrowseCount
    P.browseFrac = (total and total > 0) and math.min(0.99, n / total) or nil
    if total and total > 0 then
        SetStatus((Tr["Escaneando %d%%"]):format(math.floor(math.min(0.99, n / total) * 100)))
    else
        SetStatus((Tr["Escaneando: %d objetos"]):format(n))
    end
    if C_AuctionHouse.HasFullBrowseResults() then
        FinishBrowse(results)
    else
        RecordBrowsePartial(results)
        RequestMoreBrowse()
    end
end

function P:StartBrowseScan()
    if not (C_AuctionHouse and C_AuctionHouse.SendBrowseQuery) then
        return Abort(Tr["no se pudo escanear: el cliente no permite búsquedas de subasta desde addons."])
    end
    self.mode = "browse"
    self.progress = nil
    self.browseDone = 0
    self.browseFrac = nil
    self.lastBrowseEvent = GetTime()
    SetStatus(P:Book().lastBrowseCount and Tr["Escaneando 0%"] or Tr["Escaneando por páginas..."])
    if P:Book().lastBrowseCount then
        P:Log((Tr["Recorriendo la subasta por páginas (~%d objetos)..."]):format(P:Book().lastBrowseCount))
    else
        P:Log(Tr["Recorriendo la subasta por páginas. El porcentaje saldrá a partir del siguiente escaneo."])
    end
    local sortOrder = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0
    local query = {
        searchString = "",
        sorts = { { sortOrder = sortOrder, reverseSort = false } },
        filters = {},
        itemClassFilters = {},
    }
    local ok, err = pcall(C_AuctionHouse.SendBrowseQuery, query)
    if not ok then return Abort(Tr["no se pudo iniciar la búsqueda: "] .. tostring(err)) end

    -- Vigilante: si el servidor deja de contestar, guardamos lo que haya
    local myToken = token
    local function watch()
        if myToken ~= token or not P.scanning then return end
        if not P.ahOpen then return Abort(Tr["escaneo cancelado: cerraste la subasta."]) end
        if GetTime() - (P.lastBrowseEvent or 0) > BROWSE_IDLE then
            if #(C_AuctionHouse.GetBrowseResults() or {}) > 0 then return FinishBrowse() end
            return Abort(Tr["la subasta no respondió a la búsqueda; se reintentará en 15 min."])
        end
        C_Timer.After(2, watch)
    end
    C_Timer.After(2, watch)
end

----------------------------------------------------------------------
-- Modo clásico (QueryAuctionItems getAll), por si acaso
----------------------------------------------------------------------
local function ProcessClassic()
    if P.mode ~= "classic" then return end
    local n = GetNumAuctionItems("list") or 0
    local acc = {}
    for i = 1, n do
        local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = GetAuctionItemInfo("list", i)
        if itemID and buyout and buyout > 0 and count and count > 0 then
            acc[itemID] = acc[itemID] or {}
            table.insert(acc[itemID], { buyout / count, count })
        end
    end
    Finish(acc, n, Tr["escaneo completo"])
end

----------------------------------------------------------------------
-- API pública
----------------------------------------------------------------------
-- Avance del escaneo: 0..1, o nil si aún no se sabe (esperando al servidor)
function P:Fraction()
    if not self.scanning then return nil end
    if self.progress then return self.progress end
    if self.mode == "browse" then return self.browseFrac end
    return nil
end

function P:IsAHOpen()
    return self.ahOpen == true
end

-- auto = true usa también el último intento fallido para no insistir
function P:CanFullScan(auto)
    local last = P:Book().lastFullScan or 0
    if auto then last = math.max(last, P:Book().lastAttempt or 0) end
    local wait = FULL_SCAN_COOLDOWN - (time() - last)
    return wait <= 0, math.max(0, wait)
end

function P:SupportsAutoScan()
    return C_AuctionHouse ~= nil and (C_AuctionHouse.ReplicateItems ~= nil or C_AuctionHouse.SendBrowseQuery ~= nil)
end

function P:SetAutoScan(on)
    T.settings.autoScan = on and true or false
    T:Print(Tr["escaneo automático "] .. (on and ("|cff40ff40" .. Tr["activado"] .. "|r") or ("|cffff4040" .. Tr["desactivado"] .. "|r")))
    if on and not self:SupportsAutoScan() then
        T:Print(Tr["aviso: este cliente no permite escanear sin pulsar el botón."])
    end
    T:Fire("AUTOSCAN_CHANGED", T.settings.autoScan)
    if on then self:TryAutoScan() end
end

function P:TryAutoScan()
    if not T.settings.autoScan or not self.ahOpen or self.scanning then return end
    if not self:SupportsAutoScan() then return end
    if not self:CanFullScan(true) then return end
    self:StartScan(true)
end

function P:StartScan(auto)
    if self.scanning then if not auto then T:Print(Tr["ya hay un escaneo en curso."]) end; return end
    if not self.ahOpen then T:Print(Tr["abre la casa de subastas para escanear."]); return end
    local ok, wait = self:CanFullScan(auto)
    if not ok then
        if not auto then
            T:Print((Tr["sólo se permite un escaneo completo cada 15 min. Espera %d min."]):format(math.ceil(wait / 60)))
        end
        return
    end

    self.scanning = true
    token = token + 1
    local myToken = token

    -- Si en esta sesión el escaneo completo ya falló, vamos directos al modo por páginas
    if C_AuctionHouse and C_AuctionHouse.ReplicateItems and not self.replicateBroken then
        self.mode = "replicate"
        SetStatus(Tr["Escaneando..."])
        P:Log(auto and Tr["Escaneo automático: pidiendo la subasta completa al servidor..."] or Tr["Pidiendo la subasta completa al servidor..."])
        C_AuctionHouse.ReplicateItems()
        -- No dependemos sólo del evento: comprobamos cada segundo si han llegado datos
        local waited, lastN = 0, -1
        local function poll()
            if myToken ~= token or self.mode ~= "replicate" or self.progress then return end
            if not self.ahOpen then return Abort(Tr["escaneo cancelado: cerraste la subasta."]) end
            local n = C_AuctionHouse.GetNumReplicateItems() or 0
            if n > 0 and n == lastN then return ProcessReplicate() end
            lastN = n
            waited = waited + 1
            if waited >= REPLICATE_WAIT then
                if n > 0 then return ProcessReplicate() end
                self.replicateBroken = true
                P:Log(Tr["El servidor no envió el escaneo completo; paso a recorrer la subasta por páginas."], "warn")
                return self:StartBrowseScan()
            end
            C_Timer.After(1, poll)
        end
        C_Timer.After(1, poll)
    elseif C_AuctionHouse and C_AuctionHouse.SendBrowseQuery then
        if auto then P:Log(Tr["Escaneo automático."]) end
        self:StartBrowseScan()
    elseif QueryAuctionItems then
        local _, canAll = CanSendAuctionQuery()
        if not canAll then self.scanning = false; T:Print(Tr["todavía no puedes hacer un escaneo completo."]); return end
        self.mode = "classic"
        P:Log(Tr["Escaneando la subasta (modo clásico)..."])
        QueryAuctionItems("", nil, nil, 0, false, nil, true)
        C_Timer.After(90, function()
            if myToken == token and self.mode == "classic" then Abort(Tr["el escaneo no recibió respuesta del servidor."]) end
        end)
    else
        self.scanning = false
        T:Print(Tr["esta versión del cliente no expone una API de subasta compatible."])
    end
end

----------------------------------------------------------------------
-- Actualizaciones sueltas mientras navegas por la subasta
----------------------------------------------------------------------
-- Listas que ves al buscar a mano: ya traen el mínimo de cada objeto, así que lo apuntamos
-- (antes solo se actualizaba al entrar en cada objeto y el tooltip enseñaba el precio viejo).
local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local function OnUserBrowse(results)
    if P.scanning or not P.ahOpen or type(results) ~= "table" then return end
    local acc = {}
    for _, r in ipairs(results) do
        local id = r.itemKey and r.itemKey.itemID
        if id and r.minPrice and r.minPrice > 0 then
            local a = acc[id]
            if not a then acc[id] = { r.minPrice, r.totalQuantity or 1 }
            else a[1] = math.min(a[1], r.minPrice); a[2] = a[2] + (r.totalQuantity or 1) end
        end
    end
    local db, changed = DB(), false
    for id, a in pairs(acc) do
        local p, mn, qty = db[id], a[1], math.max(1, a[2])
        local class
        if GetInstant then class = select(6, GetInstant(id)) end
        -- Armas y armaduras tienen variantes, y tus filtros pueden esconder la más barata:
        -- ahí solo nos fiamos si el precio es más bajo que el que teníamos
        local gear = class == 2 or class == 4
        if not (gear and p and p.min and mn >= p.min) then
            if not p or not p.market or P:Book().lastBrowseCount then
                P:Record(id, mn, mn, qty)
            else
                -- Con escaneo completo el valor de mercado es más fino: solo tocamos el mínimo
                p.min, p.qty, p.last = mn, qty, time()
                T.Hours:Add(P:Book(), id, mn, qty)
            end
            changed = true
        end
    end
    if changed then Changed() end
end

local function OnCommodityResults(itemID)
    if not itemID or not C_AuctionHouse.GetNumCommoditySearchResults then return end
    local n = C_AuctionHouse.GetNumCommoditySearchResults(itemID) or 0
    if n == 0 then return end
    local list = {}
    for i = 1, math.min(n, 100) do
        local r = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
        if r and r.unitPrice and r.quantity then list[#list + 1] = { r.unitPrice, r.quantity } end
    end
    local market, minPrice, qty = ComputeMarket(list)
    if market then P:Record(itemID, market, minPrice, qty, true); Changed() end
end

local function OnItemResults(itemKey)
    if type(itemKey) ~= "table" or not itemKey.itemID or not C_AuctionHouse.GetNumItemSearchResults then return end
    local n = C_AuctionHouse.GetNumItemSearchResults(itemKey) or 0
    if n == 0 then return end
    local list = {}
    for i = 1, math.min(n, 100) do
        local r = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
        if r and r.buyoutAmount and r.buyoutAmount > 0 then
            local q = math.max(1, r.quantity or 1)
            list[#list + 1] = { r.buyoutAmount / q, q }
        end
    end
    local market, minPrice, qty = ComputeMarket(list)
    if market then P:Record(itemKey.itemID, market, minPrice, qty, true); Changed() end
end

-- Limpieza de los libros de precios: días de historial caducados y el formato
-- antiguo del máximo reciente (p.obs). Se hace poco a poco tras entrar al juego
-- para no frenar la carga; así el archivo de datos pesa menos la próxima vez.
local UPKEEP_CHUNK = 400
local function Upkeep()
    local today = T.DayNumber()
    local keep = T.settings.histDays or 14
    local books = {}
    for _, b in pairs(StonksForeverDB.realms) do
        if type(b) == "table" and type(b.prices) == "table" then books[#books + 1] = b.prices end
    end
    local bi, key = 1, nil
    local function step()
        -- Si empieza un escaneo, lo dejamos y volvemos a empezar más tarde
        if P.scanning or P.ahOpen then return C_Timer.After(30, Upkeep) end
        local db = books[bi]
        if not db then return end
        local n = 0
        while n < UPKEEP_CHUNK do
            local p
            key, p = next(db, key)
            if key == nil then
                bi = bi + 1
                break
            end
            n = n + 1
            if type(p) == "table" then
                p.obs, p.hi, p.hiT = nil, nil, nil
                if p.hist then
                    for day in pairs(p.hist) do
                        if type(day) ~= "number" or today - day >= keep then p.hist[day] = nil end
                    end
                end
            end
        end
        C_Timer.After(0, step)
    end
    step()
end

P.Upkeep = Upkeep

T:OnInit(function()
    C_Timer.After(8, Upkeep)
    T:On("AUCTION_HOUSE_SHOW", function()
        P.ahOpen = true
        if P:DetectNeutral() then
            if P.active ~= "neutral" then
                P:Log((Tr["Subasta neutral: precios y comisión (%d%%) aparte."]):format(math.floor(P:Cut("neutral") * 100 + 0.5)), "warn")
            end
            SetActive("neutral")
        else
            SetActive("faction")
        end
        T:Fire("AH_SHOW")
        C_Timer.After(2, function() P:TryAutoScan() end)
        if P.autoTicker then P.autoTicker:Cancel() end
        P.autoTicker = C_Timer.NewTicker(30, function() P:TryAutoScan() end)
    end)
    T:On("AUCTION_HOUSE_CLOSED", function()
        P.ahOpen = false
        if P.autoTicker then P.autoTicker:Cancel(); P.autoTicker = nil end
        if P.scanning and not P.progress then Abort() end
        SetActive("faction")
        T:Fire("AH_CLOSED")
    end)
    T:On("REPLICATE_ITEM_LIST_UPDATE", function()
        if P.scanning then C_Timer.After(0.5, ProcessReplicate) end
    end)
    T:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function()
        if P.scanning then OnBrowseResults() else OnUserBrowse(C_AuctionHouse.GetBrowseResults()) end
    end)
    T:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function(added)
        if P.scanning then OnBrowseResults() else OnUserBrowse(added) end
    end)
    T:On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function()
        if P.scanning and P.mode == "browse" and P.waitThrottle then RequestMoreBrowse() end
    end)
    T:On("AUCTION_ITEM_LIST_UPDATE", function()
        if P.scanning and P.mode == "classic" then C_Timer.After(0.5, ProcessClassic) end
    end)
    T:On("COMMODITY_SEARCH_RESULTS_UPDATED", OnCommodityResults)
    T:On("ITEM_SEARCH_RESULTS_UPDATED", OnItemResults)
end)
