-- StonksForever: a qué horas de la semana está más barato cada objeto.
-- Guarda el precio mínimo visto en cada hora (una lectura por hora como mucho) y, con
-- varias semanas, compara cada hora con el nivel normal de esos días.
local _, T = ...

local X = {}
T.Hours = X

local KEEP = 28 * 24        -- horas de historial (4 semanas)
local MAX_OBS = 150         -- lecturas por objeto
local MIN_QTY = 20          -- con menos unidades a la venta el precio baila por azar
local WINDOW = 84           -- ± horas para el nivel normal (una semana centrada)
local MIN_AROUND = 4        -- lecturas mínimas alrededor para fiarse de ese nivel
local SUPPLY_WEIGHT = 0.05  -- a igual precio, mejor cuando hay más a la venta

local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local function HourNow() return math.floor(time() / 3600) end

----------------------------------------------------------------------
-- Guardado: book.hours[id] = "hora:mínimo:cantidad;..." en hexadecimal. En texto ocupa
-- varias veces menos que en tablas, y solo se lee al abrir la ficha del objeto.
----------------------------------------------------------------------
function X:Add(book, itemID, price, qty)
    if not price or price <= 0 or (qty or 0) < MIN_QTY then return end
    -- Armas y armaduras no: cada variante tiene su precio
    local class = GetInstant and select(6, GetInstant(itemID))
    if class == 2 or class == 4 then return end
    book.hours = book.hours or {}
    local now = HourNow()
    local tag = ("%x:"):format(now)
    local s = book.hours[itemID] or ""
    -- En la misma hora manda la última lectura
    -- (se mira solo el final: el texto entero es largo y esto se hace con miles de objetos)
    local last = s:sub(-40):match("([^;]*;)$")
    if last and last:sub(1, #tag) == tag then s = s:sub(1, -#last - 1) end
    -- Fuera lo caducado (van en orden, así que siempre está al principio)
    while true do
        local h = s:match("^(%x+):")
        if not h or now - tonumber(h, 16) < KEEP then break end
        s = s:gsub("^[^;]*;", "", 1)
    end
    if #s > MAX_OBS * 9 then
        local _, n = s:gsub(";", "")
        for _ = 1, n - MAX_OBS + 1 do s = s:gsub("^[^;]*;", "", 1) end
    end
    book.hours[itemID] = s .. tag .. ("%x:%x;"):format(math.floor(price + 0.5), math.floor(qty))
end

-- Objetos que hace más de 4 semanas que no se ven
function X:Clean(book)
    if type(book.hours) ~= "table" then return end
    local now = HourNow()
    for id, s in pairs(book.hours) do
        local h = type(s) == "string" and s:sub(-40):match("(%x+):%x+:%x+;$")
        if not h or now - tonumber(h, 16) >= KEEP then book.hours[id] = nil end
    end
end

function X:Read(book, itemID)
    local out, now = {}, HourNow()
    local s = book.hours and book.hours[itemID]
    if not s then return out end
    for h, p, q in s:gmatch("(%x+):(%x+):(%x+);") do
        h = tonumber(h, 16)
        if now - h < KEEP then
            out[#out + 1] = { h = h, p = tonumber(p, 16), q = tonumber(q, 16) }
        end
    end
    return out
end

----------------------------------------------------------------------
-- Cálculo
----------------------------------------------------------------------
local function Median(t)
    if #t == 0 then return nil end
    table.sort(t)
    local m = math.floor((#t + 1) / 2)
    if #t % 2 == 1 then return t[m] end
    return (t[m] + t[m + 1]) / 2
end

-- Hora local -> día (1 = lunes) y hora (0-23)
function X:Slot(h)
    local d = date("*t", h * 3600 + 1800)
    return (d.wday + 5) % 7 + 1, d.hour
end

local function Bucket() return { rel = {}, score = {}, supply = {}, keys = {}, n = 0 } end
local function Put(b, key, o)
    b.rel[#b.rel + 1], b.score[#b.score + 1], b.supply[#b.supply + 1] = o.rel, o.score, o.supply
    if not b.keys[key] then b.keys[key] = true; b.n = b.n + 1 end
end
local function Close(b, guess)
    return { rel = Median(b.rel), score = Median(b.score), supply = Median(b.supply), n = b.n, guess = guess }
end

-- Devuelve { cells = { [día] = { [hora] = celda } }, best = { ... }, obs, slots }
-- celda: rel (precio respecto a lo normal: 0.9 = 10 % más barato), score (con el ajuste por
-- cantidad), supply, n (semanas distintas, o días si guess) y guess (estimada con otros días).
function X:Heat(itemID)
    local obs = self:Read(T.Prices:Book(), itemID)
    local slots, hours, used = {}, {}, 0
    for i, o in ipairs(obs) do
        local ps, qs, days, nd = {}, {}, {}, 0
        for j = i, 1, -1 do
            local x = obs[j]
            if o.h - x.h > WINDOW then break end
            ps[#ps + 1], qs[#qs + 1] = x.p, x.q
            local day = math.floor(x.h / 24); if not days[day] then days[day] = true; nd = nd + 1 end
        end
        for j = i + 1, #obs do
            local x = obs[j]
            if x.h - o.h > WINDOW then break end
            ps[#ps + 1], qs[#qs + 1] = x.p, x.q
            local day = math.floor(x.h / 24); if not days[day] then days[day] = true; nd = nd + 1 end
        end
        -- Sin varios días alrededor no se sabe qué era lo normal
        if #ps >= MIN_AROUND and nd >= 2 then
            local r = { rel = o.p / Median(ps), supply = o.q / Median(qs) }
            r.score = r.rel - SUPPLY_WEIGHT * math.max(-1, math.min(1, r.supply - 1))
            local d, h = self:Slot(o.h)
            local key = d * 100 + h
            slots[key] = slots[key] or Bucket()
            hours[h] = hours[h] or Bucket()
            Put(slots[key], math.floor(o.h / 168 + 0.5), r)
            Put(hours[h], math.floor(o.h / 24), r)
            used = used + 1
        end
    end

    local out = { cells = {}, best = {}, obs = used, slots = 0 }
    local cand = {}
    for d = 1, 7 do
        out.cells[d] = {}
        for h = 0, 23 do
            local b = slots[d * 100 + h]
            if b then
                local c = Close(b, false)
                c.day, c.hour = d, h
                out.cells[d][h] = c
                out.slots = out.slots + 1
                if c.n >= 2 then cand[#cand + 1] = c end
            elseif hours[h] and hours[h].n >= 2 then
                out.cells[d][h] = Close(hours[h], true)
            end
        end
    end
    -- Sin huecos vistos en dos semanas distintas, las mejores horas sin decir el día
    if #cand == 0 then
        for h = 0, 23 do
            if hours[h] and hours[h].n >= 3 then
                local c = Close(hours[h], true); c.hour = h
                cand[#cand + 1] = c
            end
        end
    end
    table.sort(cand, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        return (a.day or 0) * 100 + a.hour < (b.day or 0) * 100 + b.hour
    end)
    for _, c in ipairs(cand) do
        if c.rel <= 0.97 and #out.best < 3 then out.best[#out.best + 1] = c end
    end
    return out
end

T:OnInit(function()
    C_Timer.After(12, function()
        for _, b in pairs(StonksForeverDB.realms) do
            if type(b) == "table" then X:Clean(b) end
        end
    end)
end)
