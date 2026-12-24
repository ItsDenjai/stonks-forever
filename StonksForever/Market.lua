-- StonksForever: mercado
--   * Chollos del escaneo: lo que está muy por debajo de su precio normal
--     (y lo que se vende en la subasta por menos de lo que paga el vendedor).
--   * Subastas superadas: tus subastas que ya tienen a alguien más barato.
--   * Seguimiento: "avísame si X baja de Y".
--   * Ventana de precio con la gráfica de los últimos 14 días.
local _, T = ...
local Tr = T.Tr

local M = {}
T.Market = M

local DEAL_MAX_AGE = 2 * 3600   -- solo precios vistos hace poco (si no, ya se habrá vendido)
local DEAL_RATIO = 0.6          -- chollo: el mínimo está al 60 % o menos de lo normal
local DEAL_MIN_GAIN = 2000      -- y se ganan al menos 20 platas por unidad
local VENDOR_MIN_GAIN = 50      -- (vender al vendedor es dinero seguro: basta con 50 cobres)
local MIN_DAYS = 3              -- días de historial para saber cuál es el precio normal
-- Filtros contra precios inflados o raros (ver M:DealRef)
local DEAL_DAYS = 7             -- solo cuenta la última semana
local DEAL_OUTLIER = 3          -- un día a más del triple de la mediana es un precio absurdo
local DEAL_ERRATIC = 4          -- si el precio va del 1 al 4 en la semana, no hay precio "normal"
local DEAL_SEEN_LOW = 1.25      -- si esta semana ya estuvo a este precio (+25 %), no es un chollo

local function Median(t)
    if #t == 0 then return nil end
    table.sort(t)
    local m = math.floor((#t + 1) / 2)
    if #t % 2 == 1 then return t[m] end
    return (t[m] + t[m + 1]) / 2
end

-- Precio de referencia para los chollos, con filtros contra precios inflados o raros:
--   1) Solo la última semana (sin hoy) y al menos 3 días con precio.
--   2) Fuera los días absurdos: más del triple de la mediana (alguien lo puso a 9.999 oro).
--   3) Si el precio baila mucho (el más caro es 4 veces el más barato), no hay precio fiable.
--   4) Si en la semana ya estuvo a este precio (o casi), no es un chollo: es su precio.
--   5) La referencia es lo más bajo entre la mediana y los dos últimos días: si el precio
--      lleva días bajando, se compara con lo de ahora y no con lo de hace una semana.
-- Devuelve la referencia o nil y el motivo por el que se descarta.
function M:DealRef(p, mn)
    if not p or not p.hist then return nil, "nohist" end
    local today, days = T.DayNumber(), {}
    for day, v in pairs(p.hist) do
        if type(day) == "number" and day < today and today - day <= DEAL_DAYS and v and v > 0 then
            days[#days + 1] = { day, v }
        end
    end
    if #days < MIN_DAYS then return nil, "nohist" end
    table.sort(days, function(a, b) return a[1] > b[1] end)
    local vals = {}
    for i, d in ipairs(days) do vals[i] = d[2] end
    local med = Median({ unpack(vals) })
    local clean, lo, hi = {}, math.huge, 0
    for _, v in ipairs(vals) do
        if v <= med * DEAL_OUTLIER then
            clean[#clean + 1] = v
            if v < lo then lo = v end
            if v > hi then hi = v end
        end
    end
    if #clean < MIN_DAYS then return nil, "outliers" end
    if hi > lo * DEAL_ERRATIC then return nil, "erratic" end
    if mn and lo <= mn * DEAL_SEEN_LOW then return nil, "seenlow" end
    local ref = Median(clean)
    local recent = math.min(days[1][2], days[2][2])
    if recent < ref then ref = recent end
    return ref
end

-- Precio "normal" de un objeto: mediana de los días anteriores a hoy
function M:NormalPrice(p)
    if not p or not p.hist then return nil end
    local today, vals = T.DayNumber(), {}
    for day, v in pairs(p.hist) do
        if type(day) == "number" and day < today then vals[#vals + 1] = v end
    end
    if #vals < MIN_DAYS then return nil end
    return Median(vals)
end

----------------------------------------------------------------------
-- Chollos
----------------------------------------------------------------------
local dealCache, dealVersion, dealBook
function M:Deals()
    local book = T.Prices:Book()
    if dealCache and dealVersion == T.Prices.version and dealBook == book then return dealCache end
    local list, now, cut = {}, time(), T.Prices:Cut()
    local A = T.Analysis
    for id, p in pairs(book.prices) do
        local mn = p.min
        if mn and mn > 0 and p.last and now - p.last <= DEAL_MAX_AGE then
            -- 1) Comprar en la subasta y vender al vendedor: dinero seguro
            local vendor = A:Vendor(id)
            if vendor and vendor - mn >= VENDOR_MIN_GAIN then
                list[#list + 1] = { itemID = id, min = mn, ref = vendor, gain = vendor - mn,
                                    pct = (vendor - mn) / mn, qty = p.qty or 0, vendor = true }
            else
                -- 2) Muy por debajo de su precio normal
                local normal = self:DealRef(p, mn)
                if normal and mn <= normal * DEAL_RATIO then
                    local gain = normal * (1 - cut) - mn
                    if gain >= DEAL_MIN_GAIN then
                        list[#list + 1] = { itemID = id, min = mn, ref = normal, gain = gain,
                                            pct = gain / mn, qty = p.qty or 0 }
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.gain > b.gain end)
    for i = #list, 101, -1 do list[i] = nil end
    dealCache, dealVersion, dealBook = list, T.Prices.version, book
    return list
end

----------------------------------------------------------------------
-- Seguimiento de precios (para toda la cuenta)
----------------------------------------------------------------------
local function Watch()
    T.db.watch = T.db.watch or {}
    return T.db.watch
end

function M:IsWatched(itemID) return Watch()[itemID] ~= nil end
function M:WatchMax(itemID) local w = Watch()[itemID]; return w and w.max end
function M:SetWatch(itemID, max)
    if not itemID then return end
    Watch()[itemID] = max and { max = math.floor(max), since = time() } or nil
    T:Fire("WATCH_UPDATED")
end

-- Lista para la pestaña Seguidos: { itemID, max, min, last, hit }
function M:WatchList()
    local out = {}
    for id, w in pairs(Watch()) do
        local _, mn, last = T.Prices:Get(id)
        out[#out + 1] = { itemID = id, max = w.max, min = mn, last = last, hit = mn and mn <= w.max or false }
    end
    table.sort(out, function(a, b)
        if a.hit ~= b.hit then return a.hit end
        return a.itemID < b.itemID
    end)
    return out
end

local alerted = {}
local ALERT_EVERY = 3600
local function Alert(text)
    T:Print(text)
    if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
        pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo["RAID_WARNING"])
    end
    if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
end

function M:CheckWatch()
    local now, hits = time(), 0
    for id, w in pairs(Watch()) do
        local _, mn, last = T.Prices:Get(id)
        if mn and last and now - last <= DEAL_MAX_AGE and mn <= w.max then
            hits = hits + 1
            if not alerted[id] or now - alerted[id] >= ALERT_EVERY then
                alerted[id] = now
                Alert((Tr["%s está a %s en la subasta (tu aviso: %s)."]):format(T.ItemName(id), T.Money(mn), T.Money(w.max)))
            end
        end
    end
    return hits
end

----------------------------------------------------------------------
-- Subastas superadas
----------------------------------------------------------------------
M.undercuts = {}
local ACTIVE = Enum and Enum.AuctionStatus and Enum.AuctionStatus.Active or 0

function M:CheckOwned()
    local AH = C_AuctionHouse
    if not (AH and AH.GetNumOwnedAuctions and AH.GetOwnedAuctionInfo) then return end
    local list, seen = {}, {}
    for i = 1, AH.GetNumOwnedAuctions() or 0 do
        local ok, a = pcall(AH.GetOwnedAuctionInfo, i)
        if ok and a and a.itemKey and a.itemKey.itemID and (a.status == nil or a.status == ACTIVE) and a.buyoutAmount then
            local id = a.itemKey.itemID
            local commodity = false
            if AH.GetItemKeyInfo then
                local okk, info = pcall(AH.GetItemKeyInfo, a.itemKey)
                commodity = okk and info and info.isCommodity or false
            end
            local qty = math.max(1, a.quantity or 1)
            local unit = commodity and a.buyoutAmount or a.buyoutAmount / qty
            local _, mn, last = T.Prices:Get(id)
            -- Solo con un precio reciente, y si el mínimo es más bajo que el tuyo
            if mn and last and time() - last <= DEAL_MAX_AGE and mn < unit - 0.5 and not seen[id] then
                seen[id] = true
                list[#list + 1] = { itemID = id, mine = unit, min = mn, qty = qty }
            end
        end
    end
    table.sort(list, function(a, b) return (a.mine - a.min) * a.qty > (b.mine - b.min) * b.qty end)
    self.undercuts = list
    T:Fire("UNDERCUTS_UPDATED")
    if #list > 0 and not self.undercutTold then
        self.undercutTold = true
        local first = list[1]
        local msg = (Tr["te han superado en %d subastas. La primera: %s (la tuya %s, ahora %s)."]):format(
            #list, T.ItemName(first.itemID), T.Money(first.mine), T.Money(first.min))
        T:Print(msg)
        T.Prices:Log((Tr["Superadas: %d subastas tuyas tienen a alguien más barato."]):format(#list), "warn")
    end
end

----------------------------------------------------------------------
-- Ventana de precio: datos, gráfica de 14 días y seguimiento
----------------------------------------------------------------------
local win
local DAYS = 14

local function GoldInput(text)
    -- "1.5" o "1,5" oros, "50s" platas, "30c" cobres
    if not text then return nil end
    text = text:gsub(",", "."):lower():gsub("%s", "")
    local n = tonumber(text:match("^([%d%.]+)"))
    if not n then return nil end
    if text:find("c$") then return n end
    if text:find("s$") or text:find("p$") then return n * 100 end
    return n * 10000
end

local function BuildWindow()
    local H = T.UI.H
    local f = H.Panel(UIParent, 0.05, 0.05, 0.07, 0.97)
    f:SetSize(440, 366)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("DIALOG"); f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    _G.StonksForeverPriceWindow = f
    tinsert(UISpecialFrames, "StonksForeverPriceWindow")

    f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(28, 28); f.icon:SetPoint("TOPLEFT", 12, -10)
    f.name = H.Text(f, "GameFontNormalLarge"); f.name:SetPoint("LEFT", f.icon, "RIGHT", 8, 0); f.name:SetWidth(330)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", 2, 2)

    f.info = H.Text(f, H.FONT); f.info:SetPoint("TOPLEFT", 12, -46); f.info:SetPoint("RIGHT", -12, 0)
    f.info:SetWordWrap(true); f.info:SetJustifyV("TOP")

    -- Pestañas
    f.tabPrice = H.Button(f, Tr["Precio por día"], 120, function() M:SetTab("price") end)
    f.tabPrice:SetPoint("TOPLEFT", 12, -98)
    f.tabHours = H.Button(f, Tr["Mejor hora"], 120, function() M:SetTab("hours") end)
    f.tabHours:SetPoint("LEFT", f.tabPrice, "RIGHT", 4, 0)

    -- Gráfica
    local plot = CreateFrame("Frame", nil, f)
    plot:SetPoint("TOPLEFT", 60, -130); plot:SetPoint("BOTTOMRIGHT", -14, 76)
    f.plot = plot
    local bg = plot:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.25)
    f.grid = {}
    for i = 1, 3 do
        local g = plot:CreateTexture(nil, "BORDER"); g:SetHeight(1); g:SetColorTexture(1, 1, 1, i == 1 and 0.2 or 0.08)
        local lbl = H.Text(plot, "GameFontDisableSmall", "RIGHT"); lbl:SetWidth(54)
        f.grid[i] = { tex = g, lbl = lbl }
    end
    f.lines, f.dots, f.labels = {}, {}, {}
    for i = 1, DAYS do
        if i < DAYS and plot.CreateLine then
            local l = plot:CreateLine(nil, "ARTWORK"); l:SetThickness(2); l:SetColorTexture(1, 0.75, 0.1, 1)
            f.lines[i] = l
        end
        local d = plot:CreateTexture(nil, "OVERLAY"); d:SetSize(5, 5); d:SetColorTexture(1, 0.82, 0, 1)
        f.dots[i] = d
        local lbl = H.Text(plot, "GameFontDisableSmall", "CENTER"); lbl:SetWidth(30)
        f.labels[i] = lbl
    end
    f.minLine = plot:CreateTexture(nil, "ARTWORK"); f.minLine:SetHeight(1); f.minLine:SetColorTexture(0.25, 0.75, 1, 0.8)
    f.noData = H.Text(plot, "GameFontDisable", "CENTER"); f.noData:SetPoint("CENTER")
    f.noData:SetText(Tr["Aún no hay historial de este objeto: escanea la subasta unos días."])
    f.noData:SetWidth(320); f.noData:SetWordWrap(true)

    -- Seguimiento
    local wl = H.Text(f, H.FONT); wl:SetPoint("BOTTOMLEFT", 12, 44)
    wl:SetText(Tr["Avísame si baja de"])
    f.edit = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.edit:SetSize(70, 20); f.edit:SetPoint("LEFT", wl, "RIGHT", 10, 0); f.edit:SetAutoFocus(false)
    local unit = H.Text(f, "GameFontDisableSmall"); unit:SetPoint("LEFT", f.edit, "RIGHT", 4, 0)
    unit:SetText(Tr["oro (o 50s, 30c)"])
    f.watch = H.Button(f, Tr["Seguir"], 100, function()
        local v = GoldInput(f.edit:GetText())
        if not v or v <= 0 then T:Print(Tr["escribe un precio, por ejemplo 1.5 (oros) o 80s."]); return end
        M:SetWatch(f.itemID, v)
        M:RefreshWindow()
    end)
    f.watch:SetPoint("BOTTOMRIGHT", -110, 40)
    f.unwatch = H.Button(f, Tr["Dejar de seguir"], 96, function()
        M:SetWatch(f.itemID, nil)
        M:RefreshWindow()
    end)
    f.unwatch:SetPoint("LEFT", f.watch, "RIGHT", 4, 0)
    f.edit:SetScript("OnEnterPressed", function(self) self:ClearFocus(); f.watch:Click() end)
    f.edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.watchInfo = H.Text(f, "GameFontDisableSmall"); f.watchInfo:SetPoint("BOTTOMLEFT", 12, 14); f.watchInfo:SetWidth(410)
    f:Hide()
    return f
end

----------------------------------------------------------------------
-- Pestaña «Mejor hora»: mapa de calor por día y hora
----------------------------------------------------------------------
local LEFT = 34
local DAY_NAMES = { "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb", "Dom" }
local MID, SPREAD = 1, 0.15      -- ±15 % respecto a lo normal ya es el color más intenso

-- Barato = verde claro; caro = rojo oscuro. La claridad también cambia, para quien no distinga los colores
local function HeatColor(score)
    local k = math.max(-1, math.min(1, (MID - score) / SPREAD))
    if k >= 0 then return 0.42 - 0.27 * k, 0.45 + 0.47 * k, 0.20 + 0.22 * k end
    k = -k
    return 0.42 + 0.18 * k, 0.45 - 0.35 * k, 0.20 - 0.10 * k
end

local function Percent(rel)
    local v = math.floor((rel - 1) * 100 + 0.5)
    return (v > 0 and "+" or "") .. v .. " %"
end
local function SlotName(c)
    return (c.day and (Tr[DAY_NAMES[c.day]] .. " ") or "") .. ("%02d:00"):format(c.hour)
end

-- Lo usan la ficha del objeto y la sección «Mapa de calor»; quien lo crea lo coloca
function M:BuildHeat(f, CELL, ROW)
    local H = T.UI.H
    local hm = CreateFrame("Frame", nil, f)
    hm.cells, hm.cw, hm.ch = {}, CELL - 2, ROW - 2
    for h = 0, 23, 3 do
        local l = H.Text(hm, "GameFontDisableSmall"); l:SetPoint("TOPLEFT", LEFT + h * CELL, 0)
        l:SetText(("%02d"):format(h))
    end
    -- Marco dorado: la hora de ahora
    hm.now = hm:CreateTexture(nil, "BACKGROUND"); hm.now:SetSize(CELL + 2, ROW + 2)
    hm.now:SetColorTexture(1, 0.82, 0, 1)
    for d = 1, 7 do
        local l = H.Text(hm, "GameFontDisableSmall"); l:SetPoint("TOPLEFT", 0, -14 - (d - 1) * ROW - 2)
        l:SetText(Tr[DAY_NAMES[d]])
        for h = 0, 23 do
            local c = CreateFrame("Frame", nil, hm)
            c:SetSize(CELL - 2, ROW - 2)
            c:SetPoint("CENTER", hm, "TOPLEFT", LEFT + h * CELL + CELL / 2, -14 - (d - 1) * ROW - ROW / 2)
            c:EnableMouse(true)
            c.bg = c:CreateTexture(nil, "BORDER"); c.bg:SetAllPoints(); c.bg:SetColorTexture(0.11, 0.11, 0.13, 1)
            c.tex = c:CreateTexture(nil, "ARTWORK"); c.tex:SetPoint("CENTER")
            c:SetScript("OnEnter", function(self)
                local v = self.data
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(("%s %02d:00 - %02d:00"):format(Tr[DAY_NAMES[d]], h, (h + 1) % 24))
                if v then
                    GameTooltip:AddDoubleLine(Tr["Precio respecto a lo normal"], Percent(v.rel), 1, 1, 1, HeatColor(v.score))
                    GameTooltip:AddDoubleLine(Tr["Cantidad a la venta"], Percent(v.supply), 1, 1, 1, 1, 1, 1)
                    GameTooltip:AddLine((v.guess and Tr["Estimado con otros días a esta hora (%d días)."] or Tr["Visto en %d semanas."]):format(v.n), 0.6, 0.6, 0.6, true)
                else
                    GameTooltip:AddLine(Tr["Sin datos suficientes a esta hora."], 0.6, 0.6, 0.6, true)
                end
                GameTooltip:Show()
            end)
            c:SetScript("OnLeave", function() GameTooltip:Hide() end)
            hm.cells[d * 100 + h] = c
        end
    end
    hm.best = H.Text(hm, H.FONT); hm.best:SetPoint("TOPLEFT", 0, -14 - 7 * ROW - 6); hm.best:SetPoint("RIGHT", 0, 0)
    hm.best:SetWordWrap(true)
    return hm
end

function M:RefreshHeat(hm, itemID)
    local data = T.Hours:Heat(itemID)
    local nowD, nowH = T.Hours:Slot(math.floor(time() / 3600))
    for d = 1, 7 do
        for h = 0, 23 do
            local c, v = hm.cells[d * 100 + h], data.cells[d][h]
            c.data = v
            c.tex:SetShown(v ~= nil)
            if v then
                -- Cuadro pequeño = estimado con otros días
                local s = v.guess and 7 or nil
                c.tex:SetSize(s or hm.cw, s or hm.ch)
                c.tex:SetColorTexture(HeatColor(v.score))
            end
            if d == nowD and h == nowH then
                hm.now:ClearAllPoints(); hm.now:SetPoint("CENTER", c, "CENTER")
            end
        end
    end
    if #data.best > 0 then
        local parts = {}
        for i, c in ipairs(data.best) do parts[i] = SlotName(c) .. " |cff40e070(" .. Percent(c.rel) .. ")|r" end
        hm.best:SetText("|cffffd100" .. Tr["Mejor para comprar:"] .. "|r " .. table.concat(parts, "   "))
    elseif data.obs == 0 then
        hm.best:SetText("|cff888888" .. Tr["Aún no hay datos: se apunta el precio cada hora que escaneas o buscas el objeto. Solo objetos con 20 unidades o más a la venta, sin armas ni armaduras."] .. "|r")
    else
        hm.best:SetText("|cff888888" .. (Tr["Todavía no se ve ninguna hora claramente mejor (%d lecturas)."]):format(data.obs) .. "|r")
    end
end

function M:SetTab(tab)
    T.settings.priceTab = tab
    self:RefreshWindow()
end

function M:RefreshWindow()
    local f = win
    if not f or not f:IsShown() or not f.itemID then return end
    local id = f.itemID
    local _, _, _, icon = T.ItemInfo(id)
    f.icon:SetTexture(icon or 134400)
    f.name:SetText(T.ItemName(id))
    local market, mn, last, qty = T.Prices:Get(id)
    local p = T.Prices:Book().prices[id]
    local normal = self:NormalPrice(p)
    local vendor = T.Analysis:Vendor(id)
    local parts = {
        Tr["|cffaaaaaaMínimo:|r "] .. (mn and T.Money(mn) or "—") .. (last and ("  |cff888888" .. T.Ago(last) .. "|r") or ""),
        Tr["|cffaaaaaaMercado:|r "] .. (market and T.Money(market) or "—") .. (qty and ("  |cff888888(" .. qty .. Tr[" en venta"] .. ")|r") or ""),
    }
    local parts2 = {
        Tr["|cffaaaaaaNormal (14 días):|r "] .. (normal and T.Money(normal) or "—"),
        Tr["|cffaaaaaaVendedor:|r "] .. ((vendor and vendor > 0) and T.Money(vendor) or "—"),
    }
    f.info:SetText(table.concat(parts, "     ") .. "\n" .. table.concat(parts2, "     ")
        .. "\n|cffffd100" .. Tr["Recomendación:"] .. "|r " .. T.Analysis:Recommendation(id))

    local hoursTab = T.settings.priceTab == "hours"
    f.tabPrice:SetEnabled(hoursTab); f.tabHours:SetEnabled(not hoursTab)
    f.plot:SetShown(not hoursTab)
    if hoursTab then
        if not f.heat then
            f.heat = self:BuildHeat(f, 15, 16)
            f.heat:SetPoint("TOPLEFT", 14, -126); f.heat:SetPoint("BOTTOMRIGHT", -14, 72)
        end
        self:RefreshHeat(f.heat, id)
    end
    if f.heat then f.heat:SetShown(hoursTab) end

    -- Gráfica: los últimos 14 días
    local today = T.DayNumber()
    local vals, lo, hi = {}, nil, nil
    for i = 1, DAYS do
        local v = p and p.hist and p.hist[today - (DAYS - i)]
        vals[i] = v
        if v then lo = math.min(lo or v, v); hi = math.max(hi or v, v) end
    end
    local plot = f.plot
    local w, h = plot:GetWidth(), plot:GetHeight()
    f.noData:SetShown(not hi)
    if mn then lo = math.min(lo or mn, mn); hi = math.max(hi or mn, mn) end
    if not hi then
        for i = 1, DAYS do f.dots[i]:Hide(); if f.lines[i] then f.lines[i]:Hide() end; f.labels[i]:SetText("") end
        for _, g in ipairs(f.grid) do g.tex:Hide(); g.lbl:SetText("") end
        f.minLine:Hide()
    else
        lo = lo * 0.9; hi = hi * 1.1
        if hi - lo < 1 then hi = lo + 1 end
        local function Y(v) return (v - lo) / (hi - lo) * h end
        for gi, g in ipairs(f.grid) do
            local v = lo + (hi - lo) * (gi - 1) / 2
            g.tex:ClearAllPoints()
            g.tex:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, Y(v)); g.tex:SetPoint("RIGHT", plot, "RIGHT")
            g.tex:Show()
            g.lbl:ClearAllPoints(); g.lbl:SetPoint("RIGHT", plot, "BOTTOMLEFT", -4, Y(v))
            g.lbl:SetText(T.Money(v))
        end
        local step = w / (DAYS - 1)
        local prevX, prevY
        for i = 1, DAYS do
            local x = (i - 1) * step
            local v = vals[i]
            local d = f.dots[i]
            if v then
                local y = Y(v)
                d:ClearAllPoints(); d:SetPoint("CENTER", plot, "BOTTOMLEFT", x, y); d:Show()
                if prevX and f.lines[i - 1] then
                    local l = f.lines[i - 1]
                    l:SetStartPoint("BOTTOMLEFT", plot, prevX, prevY)
                    l:SetEndPoint("BOTTOMLEFT", plot, x, y)
                    l:Show()
                end
                prevX, prevY = x, y
            else
                d:Hide()
            end
            if f.lines[i] and not (vals[i] and vals[i + 1]) then f.lines[i]:Hide() end
            f.labels[i]:ClearAllPoints(); f.labels[i]:SetPoint("TOP", plot, "BOTTOMLEFT", x, -2)
            f.labels[i]:SetText((i % 2 == 0 or i == DAYS) and date("%d/%m", (today - (DAYS - i)) * 86400 + 43200) or "")
        end
        if mn then
            f.minLine:ClearAllPoints()
            f.minLine:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, Y(mn)); f.minLine:SetPoint("RIGHT", plot, "RIGHT")
            f.minLine:Show()
        else
            f.minLine:Hide()
        end
    end

    -- Seguimiento
    local wmax = self:WatchMax(id)
    f.unwatch:SetEnabled(wmax ~= nil)
    f.watch:SetText(wmax and Tr["Cambiar"] or Tr["Seguir"])
    if wmax then
        f.watchInfo:SetText(hoursTab and (Tr["Siguiendo: te aviso si el mínimo baja de %s (al escanear o buscarlo)."]):format(T.Money(wmax))
            or (Tr["Siguiendo: te aviso si el mínimo baja de %s (al escanear o buscarlo).  |cff40c0ffAzul|r: mínimo actual."]):format(T.Money(wmax)))
    else
        f.watchInfo:SetText(hoursTab and Tr["Verde: más barato de lo normal. Cuadro pequeño: estimado con otros días. Marco dorado: ahora."]
            or Tr["Puntos: precio de cada día.  |cff40c0ffLínea azul|r: mínimo actual."])
    end
end

function M:ShowItem(itemID)
    if not itemID or not T.UI or not T.UI.H then return end
    win = win or BuildWindow()
    win.itemID = itemID
    local wmax = self:WatchMax(itemID)
    win.edit:SetText(wmax and ("%.2f"):format(wmax / 10000):gsub("%.?0+$", "") or "")
    win:Show()
    self:RefreshWindow()
end

----------------------------------------------------------------------
-- Eventos
----------------------------------------------------------------------
T:OnInit(function()
    T:Listen("SCAN_FINISHED", function()
        local deals = M:Deals()
        if #deals > 0 then
            local best = deals[1]
            T.Prices:Log((Tr["%d chollos (mejor: %s, +%s/u). Míralos en la sección Chollos."]):format(
                #deals, T.ItemName(best.itemID), T.Money(best.gain)), "good")
        end
        M:CheckWatch()
        if T.Prices.ahOpen then M:CheckOwned() end
    end)
    T:Listen("PRICES_UPDATED", function()
        if win and win:IsShown() then M:RefreshWindow() end
    end)
    T:Listen("AH_SHOW", function()
        M.undercutTold = nil
        if C_AuctionHouse and C_AuctionHouse.QueryOwnedAuctions then
            C_Timer.After(1.5, function()
                if T.Prices.ahOpen then pcall(C_AuctionHouse.QueryOwnedAuctions, {}) end
            end)
        end
    end)
    T:On("OWNED_AUCTIONS_UPDATED", function() if T.Prices.ahOpen then M:CheckOwned() end end)
    -- Buscar un objeto a mano en la subasta también comprueba el seguimiento
    T:On("COMMODITY_SEARCH_RESULTS_UPDATED", function() C_Timer.After(0.2, function() M:CheckWatch() end) end)
    T:On("ITEM_SEARCH_RESULTS_UPDATED", function() C_Timer.After(0.2, function() M:CheckWatch() end) end)
end)
