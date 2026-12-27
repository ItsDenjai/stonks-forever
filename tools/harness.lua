-- Banco de pruebas: imita lo justo de la API de WoW para cargar Stonks Forever
-- y ejecutar sus caminos principales. Cualquier error de Lua (variable nil,
-- función inexistente...) sale por pantalla.
local errors = {}
local function report(e) errors[#errors + 1] = tostring(e) end

-- Objeto comodín: cualquier campo es una función que devuelve nil (o el propio objeto)
local function Magic(name)
    local m = {}
    return setmetatable(m, {
        __index = function(t, k)
            local f = function() return nil end
            rawset(t, k, f)
            return f
        end,
        __call = function() return nil end,
    })
end

-- Marcos falsos
local frameMT = {}
local function NewFrame(kind, name)
    local f = { _kind = kind, _name = name, _shown = true, _scripts = {}, _points = 0, _w = 100, _h = 100, _children = {} }
    return setmetatable(f, frameMT)
end
local methods = {
    SetScript = function(self, ev, fn) self._scripts[ev] = fn end,
    GetScript = function(self, ev) return self._scripts[ev] end,
    HookScript = function(self, ev, fn) local old = self._scripts[ev]; self._scripts[ev] = function(...) if old then old(...) end; fn(...) end end,
    RegisterEvent = function(self, ev) _G.__events[ev] = _G.__events[ev] or {}; table.insert(_G.__events[ev], self) end,
    RegisterUnitEvent = function(self, ev) _G.__events[ev] = _G.__events[ev] or {}; table.insert(_G.__events[ev], self) end,
    UnregisterEvent = function() end,
    Show = function(self) self._shown = true; if self._scripts.OnShow then self._scripts.OnShow(self) end end,
    Hide = function(self) self._shown = false end,
    SetShown = function(self, v) self._shown = v and true or false end,
    IsShown = function(self) return self._shown end,
    IsVisible = function(self) return self._shown end,
    GetWidth = function(self) return self._w end,
    GetHeight = function(self) return self._h end,
    SetWidth = function(self, w) self._w = w end,
    SetHeight = function(self, h) self._h = h end,
    SetSize = function(self, w, h) self._w, self._h = w, h end,
    GetName = function(self) return self._name end,
    GetParent = function(self) return self._parent end,
    SetParent = function(self, p) self._parent = p end,
    GetChildren = function(self) return unpack(self._children) end,
    GetRegions = function() return end,
    CreateTexture = function(self) return NewFrame("Texture") end,
    CreateFontString = function(self) return NewFrame("FontString") end,
    CreateMaskTexture = function(self) return NewFrame("MaskTexture") end,
    CreateLine = function(self) return NewFrame("Line") end,
    GetFrameLevel = function() return 1 end,
    GetID = function() return 0 end,
    GetText = function(self) return self._text end,
    SetText = function(self, t) self._text = t end,
    GetStringWidth = function() return 50 end,
    GetChecked = function(self) return self._checked end,
    SetChecked = function(self, v) self._checked = v end,
    GetCenter = function() return 50, 50 end,
    GetEffectiveScale = function() return 1 end,
    GetZoom = function() return 0 end,
    GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end,
    GetFontString = function(self) self._fs = self._fs or NewFrame("FontString"); return self._fs end,
    GetCanvas = function(self) self._canvas = self._canvas or NewFrame("Frame"); return self._canvas end,
    GetCanvasScale = function() return 1 end,
    GetMapID = function() return 1 end,
    IsObjectType = function(self, t) return self._kind == t end,
    GetMinMaxValues = function() return 0, 1 end,
    GetValue = function() return 0 end,
    GetItem = function() return nil end,
    GetUnit = function() return nil end,
    NumLines = function() return 0 end,
}
frameMT.__index = function(t, k)
    if methods[k] then return methods[k] end
    -- Métodos tipo SetPoint, EnableMouse... (dos palabras o más): no hacen nada.
    -- Campos sueltos (Text, Icon, ScrollContainer...): nil, como en el juego.
    if type(k) == "string" and k:match("^%u%l+%u") then return function() return nil end end
    return nil
end

_G.__events = {}
function CreateFrame(kind, name, parent)
    local f = NewFrame(kind, name)
    f._parent = parent
    if name then _G[name] = f end
    if parent and parent._children then table.insert(parent._children, f) end
    return f
end

-- API básica
local now = 1800000000
function time(t) if t then return os.time(t) end return now end
function date(fmt, t) return os.date(fmt, t or now) end
local gt = 1000
function GetTime() gt = gt + 0.016; return gt end
function GetLocale() return "esES" end
function GetRealmName() return "" end
function UnitName() return "Tester", "Uno" end
function UnitFactionGroup(u) if u == "player" then return "Horde" end return nil end
function UnitClass() return "Guerrero", "WARRIOR" end
function UnitLevel() return 30 end
function UnitExists() return false end
function GetMoney() return 123456 end
function hooksecurefunc(a, b, c) if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = { old and old(...) }; b(...); return unpack(r) end end end
function geterrorhandler() return report end
function issecretvalue() return false end
function InCombatLockdown() return false end
function IsIndoors() return false end
function GetCVar() return "0" end
function GetMinimapShape() return "ROUND" end
function GetCoinTextureString(n) return tostring(n) .. "c" end
local profs = { 186 }
function GetProfessions() return profs[1], profs[2] end
function GetProfessionInfo(line) return "Prof", nil, 50, 75, 0, 0, line end
function GetNumLootItems() return 0 end
function GetRealZoneText() return "Tanaris" end
function GetSubZoneText() return "" end
function GetInboxNumItems() return 0 end
function IsResting() return false end
function UnitIsAFK() return false end
function UnitIsDeadOrGhost() return false end
function UnitOnTaxi() return false end
function MouseIsOver() return false end
function StaticPopup_Show() end
function PlaySound() end
function IsModifiedClick() return false end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
tinsert, tremove = table.insert, table.remove
_G.__stock = {}
function GetItemCount(id) return _G.__stock[id] or 0 end
function GetMerchantNumItems() return 0 end
FACTION_HORDE, FACTION_ALLIANCE = "Horda", "Alianza"
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 4
SlashCmdList = {}
UISpecialFrames = {}
StaticPopupDialogs = {}
ITEM_QUALITY_COLORS = { [0] = { hex = "|cff9d9d9d" }, [1] = { hex = "|cffffffff" }, [2] = { hex = "|cff1eff00" }, [3] = { hex = "|cff0070dd" }, [4] = { hex = "|cffa335ee" } }
RAID_CLASS_COLORS = { WARRIOR = { colorStr = "ffc79c6e" } }
LOOT_ITEM_SELF = "Recibes botín: %s."
LOOT_ITEM_SELF_MULTIPLE = "Recibes botín: %sx%d."
LOOT_ITEM_PUSHED_SELF = "Recibes: %s."
LOOT_ITEM_PUSHED_SELF_MULTIPLE = "Recibes: %sx%d."
ERR_AUCTION_EXPIRED_S = "Tu subasta de %s ha caducado."
YES, NO = "Sí", "No"
NUM_BAG_SLOTS = 4

-- Objetos: un pequeño "catálogo"
local items = { [2770] = { "Mineral de cobre", 1, 5 }, [2840] = { "Barra de cobre", 1, 10 }, [818] = { "Ojo de tigre", 2, 100 } }
C_Item = {
    GetItemInfo = function(id) local i = items[id]; if not i then return nil end
        return i[1], "|cffffffff|Hitem:" .. id .. "|h[" .. i[1] .. "]|h|r", i[2], 10, 1, "Comercio", "Metal", 20, "", 134400, i[3], 7, 0 end,
    GetItemInfoInstant = function(id) return id, nil, nil, nil, 134400, 7, 0 end,
    GetItemIconByID = function() return 134400 end,
    RequestLoadItemDataByID = function() end,
    GetItemID = function() return nil end,
}
C_Container = {
    GetContainerNumSlots = function(b) return b == 0 and 4 or 0 end,
    GetContainerItemInfo = function(b, s) if b == 0 and s == 1 then return { itemID = 2770, stackCount = 10, quality = 1 } end
        if b == 0 and s == 2 then return { itemID = 818, stackCount = 1, quality = 2 } end end,
    GetContainerItemID = function(b, s) if b == 0 and s == 1 then return 2770 end if b == 0 and s == 2 then return 818 end end,
    UseContainerItem = function() end,
}
local timers = {}
C_Timer = {
    After = function(d, fn) timers[#timers + 1] = fn end,
    NewTicker = function(d, fn) return { Cancel = function() end } end,
}
C_Map = {
    GetBestMapForUnit = function() return 1 end,
    GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end,
    GetMapWorldSize = function() return 1000, 1000 end,
    GetMapInfo = function() return { mapType = 3 } end,
}
C_AuctionHouse = Magic("C_AuctionHouse")
C_TradeSkillUI = Magic("C_TradeSkillUI")
C_CurrencyInfo = { GetCoinTextureString = GetCoinTextureString }
C_AddOns = { IsAddOnLoaded = function() return false end }
C_EquipmentSet = { GetEquipmentSetIDs = function() return {} end, GetItemIDs = function() return {} end }
Enum = setmetatable({}, { __index = function(t, k) local v = setmetatable({}, { __index = function() return 1 end }); rawset(t, k, v); return v end })
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) if kind ~= "ALL" then _G.__itemTooltip = fn end end, AllTypes = "ALL" }
GameTooltip = CreateFrame("GameTooltip", "GameTooltip")
ItemRefTooltip = CreateFrame("GameTooltip", "ItemRefTooltip")
Minimap = CreateFrame("Frame", "Minimap")
UIParent = CreateFrame("Frame", "UIParent")
WorldMapFrame = CreateFrame("Frame", "WorldMapFrame")
_G.GameTooltipTextLeft1 = CreateFrame("FontString")
WorldMapFrame.ScrollContainer = CreateFrame("Frame")

-- Cualquier otra global desconocida: nil (como en el juego). Las listamos para revisar.
local unknown = {}
setmetatable(_G, { __index = function(t, k) unknown[k] = true; return nil end })

-- Cargar el addon en orden del .toc
local T = {}
local dir = ...
local toc = io.open(dir .. "/StonksForever.toc"):read("*a")
for file in toc:gmatch("([%w_]+%.lua)") do
    local chunk, err = loadfile(dir .. "/" .. file)
    if not chunk then report(err) else
        local ok, e = pcall(chunk, "StonksForever", T)
        if not ok then report(file .. ": " .. tostring(e)) end
    end
end

local function fire(ev, ...)
    for _, f in ipairs(_G.__events[ev] or {}) do
        local fn = f._scripts.OnEvent
        if fn then local ok, e = pcall(fn, f, ev, ...); if not ok then report(ev .. ": " .. tostring(e)) end end
    end
end
local function runTimers(rounds)
    for _ = 1, rounds or 50 do
        local list = timers; timers = {}
        if #list == 0 then return end
        for _, fn in ipairs(list) do local ok, e = pcall(fn); if not ok then report("timer: " .. tostring(e)) end end
    end
end
local function try(label, fn, ...) local ok, e = pcall(fn, ...); if not ok then report(label .. ": " .. tostring(e)) end end

-- Inicio de sesión
fire("ADDON_LOADED", "StonksForever")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
runTimers()

-- Precios de prueba
local P = T.Prices
try("Record", function()
    P:Record(2770, 120, 100, 50); P:Record(2840, 300, 280, 30); P:Record(818, 2000, 1800, 5)
end)
try("RecentMax", function() assert(P:RecentMax(2770) == 100, "RecentMax") end)
try("Count", function() assert(P:Count() == 3, "Count=" .. tostring(P:Count())) end)

-- Análisis y tooltips
try("Evaluate", function() for _, id in ipairs({ 2770, 2840, 818, 99999 }) do T.Analysis:Evaluate(id); T.Analysis:Recommendation(id) end end)
try("Conversions", function() T.Analysis:Conversions(2770); T.Analysis:AllRecipeProfits() end)
try("Disenchant", function() T.Disenchant:Value(818) end)
try("Nodes", function() T.Nodes:Drops("Filón de cobre"); T.Nodes:FullDrops("Flor de paz"); T.Nodes:Learn("Filón de cobre") end)
try("NodeRecord", function() T.Nodes:Record("Filón de cobre"); T.Nodes:RefreshMinimap(); T.Nodes:RefreshMinimap() end)
try("Advice", function() T.Advice:Tips(); T.Advice:TopItems(1); T.Advice:TopItems(50); T.Advice:Materials(); T.Advice:Zones(); T.Advice:Flips() end)
try("Ledger", function() T.Ledger:Totals("session"); T.Ledger:Totals("all"); T.Ledger:Stats(); T.Ledger:DailyGold(14); T.Ledger:AllChars(); T.Ledger:AHLosses() end)
try("QoL", function() T.QoL:Candidates() end)
try("BagHighlight", function() T.BagHighlight:Refresh() end)

-- Panel: todas las secciones (se construyen al abrirlas)
for _, key in ipairs({ "balance", "loot", "farm", "nodes", "craft", "ah", "tips", "deals", "heat", "stats", "qol", "chars" }) do
    try("page " .. key, function() T.UI:Show(key); T.UI:Refresh() end)
end
runTimers()

-- Sesión de farmeo y contador
try("Farm", function() T.Farm:Start(); T.UI:UpdateTracker(); T.Farm:Pause(); T.Farm:Stop() end)

-- Escaneo por páginas simulado y fin en trozos
try("Scan", function()
    P.ahOpen = true; P.scanning = true; P.mode = "browse"
    -- Finish se llama a través de un escaneo "classic" falso
end)
fire("AUCTION_HOUSE_SHOW")
runTimers()
fire("AUCTION_HOUSE_CLOSED")
runTimers()
fire("PLAYER_MONEY")
fire("BAG_UPDATE_DELAYED")
fire("MERCHANT_SHOW"); runTimers(); fire("MERCHANT_CLOSED")
fire("PLAYER_LOGOUT")
runTimers()

-- Escaneo completo simulado: 5.000 subastas de 2.500 objetos
try("FullScan", function()
    local N = 5000
    C_AuctionHouse = {
        ReplicateItems = function() end,
        GetNumReplicateItems = function() return N end,
        GetReplicateItemInfo = function(i) return nil, nil, 1 + (i % 3), nil, nil, nil, nil, nil, nil, 1000 + i, nil, nil, nil, nil, nil, nil, 100000 + (i % 2500) end,
    }
    P.ahOpen = true; P.scanning = false
    T.realmDB.lastFullScan, T.realmDB.lastAttempt = 0, 0
    P:StartScan()
    runTimers(200)
    assert(not P.scanning, "el escaneo no terminó")
    assert(P:Count() >= 2500, "precios guardados: " .. P:Count())
    assert(T.realmDB.scanCount and T.realmDB.scanCount >= 1, "scanCount")
end)
-- Limpieza: historial viejo y formato antiguo
try("Upkeep", function()
    local p = T.realmDB.prices[100001]
    p.obs = { { 1, 2 } }; p.hist[1] = 5
    P.ahOpen = false; P.scanning = false
    P.Upkeep()
    runTimers(200)
end)
print("tras escaneo: " .. P:Count() .. " precios; obs=" .. tostring(T.realmDB.prices[100001].obs) .. " hist[1]=" .. tostring(T.realmDB.prices[100001].hist[1]))

-- Mercado: chollos, seguimiento, ventana de precio y subastas superadas
try("Market", function()
    local M = T.Market
    local today = T.DayNumber()
    local p = T.realmDB.prices[2840]
    p.hist = { [today - 3] = 10000, [today - 2] = 11000, [today - 1] = 10500 }
    p.min, p.last, p.qty = 3000, time(), 30
    T.Prices.version = T.Prices.version + 1
    local deals = M:Deals()
    assert(#deals >= 1 and deals[1].itemID == 2840, "chollo esperado: barra de cobre")
    -- Precios inflados, que bailan o que ya estuvieron así de baratos: fuera
    assert(M:DealRef({ hist = { [today - 3] = 10000, [today - 2] = 99999999, [today - 1] = 10500, [today - 4] = 11000 } }, 3000) == 10500, "día absurdo descartado")
    assert(select(2, M:DealRef({ hist = { [today - 3] = 3500, [today - 2] = 11000, [today - 1] = 10500 } }, 3000)) == "seenlow", "ya estuvo barato")
    assert(select(2, M:DealRef({ hist = { [today - 3] = 10000, [today - 2] = 25000, [today - 1] = 50000, [today - 4] = 60000 } }, 3000)) == "erratic", "precio que baila")
    assert(M:DealRef({ hist = { [today - 4] = 20000, [today - 3] = 20000, [today - 2] = 12000, [today - 1] = 11000 } }, 3000) == 11000, "precio que baja")
    M:SetWatch(2840, 5000)
    assert(M:CheckWatch() == 1, "aviso de seguimiento")
    assert(#M:WatchList() == 1, "lista de seguidos")
    T.UI:Show("deals"); T.UI:Refresh()
    assert(T.UI.page == "deals", "sección Chollos")
    T.UI:Show("tips"); T.UI:Refresh()
    M:ShowItem(2840); M:RefreshWindow()
    C_AuctionHouse = {
        GetNumOwnedAuctions = function() return 1 end,
        GetOwnedAuctionInfo = function() return { itemKey = { itemID = 2840 }, buyoutAmount = 4000, quantity = 1, status = Enum.AuctionStatus.Active } end,
        GetItemKeyInfo = function() return { isCommodity = true } end,
    }
    M:CheckOwned()
    assert(#M.undercuts == 1, "subasta superada")
    M:SetWatch(2840, nil)
end)

-- Inventario de cuenta: bolsas, banco, tooltip y valor
try("Inventory", function()
    local I = T.Inventory
    I:ScanBags()
    local list, total = I:Counts(2770)
    assert(total == 10, "cobre en bolsas: " .. tostring(total))
    T.charDB.inv.bank[2770] = 5; T.charDB.inv.bankAt = time()
    list, total = I:Counts(2770)
    assert(total == 15, "con banco: " .. tostring(total))
    I:TooltipLines(GameTooltip, 2770)
    assert(I:Value(T.charDB) > 0, "valor de objetos")
    T.UI:Show("chars"); T.UI:Refresh()
end)

-- Sesiones: objetivo, resumen al terminar y aviso de bolsas
try("FarmGoal", function()
    C_Container.GetContainerNumFreeSlots = function(b) return b == 0 and 1 or 0, 0 end
    local F = T.Farm
    F:SetGoal(50000)
    F:Start()
    local f = F:Current()
    f.acc = 7200; f.gold = 30000; f.items[2770] = 5
    T.UI:UpdateTracker()
    F:Stop()
    assert(_G.StonksForeverFarmSummary and _G.StonksForeverFarmSummary:IsShown(), "resumen de la sesión")
    T.UI:Show("farm"); T.UI:Refresh()
    F:SetGoal(nil)
    assert(T.Inventory:FreeSlots() == 1, "huecos libres")
    fire("BAG_UPDATE_DELAYED"); runTimers()
end)

-- Lista de la compra, correo y opciones
try("Extras", function()
    local X = T.Extras
    assert(X.options, "panel de opciones")
    X.options:Show()
    local r = T.Recipes.all[1]
    X:ShowShopping(r)
    assert(_G.StonksForeverShoppingList:IsShown(), "lista de la compra")
    InboxFrame = CreateFrame("Frame", "InboxFrame"); MailFrame = CreateFrame("Frame", "MailFrame")
    -- Bandeja simulada: oro, objetos (3 que salen de uno en uno), contra reembolso y vacía
    local inbox = { { money = 100, items = 0 }, { money = 0, items = 3 }, { money = 50, items = 0, cod = 10 }, { money = 0, items = 0 } }
    MailFrame:Show()
    function GetInboxNumItems() return #inbox, #inbox end
    function GetInboxHeaderInfo(i) local m = inbox[i]; return nil, nil, "x", "y", m.money, m.cod or 0, 3, m.items end
    local function clean(i) local m = inbox[i]; if m.money == 0 and m.items == 0 then table.remove(inbox, i) end; fire("MAIL_INBOX_UPDATE") end
    local calls = 0
    function TakeInboxMoney(i) calls = calls + 1; inbox[i].money = 0; clean(i) end
    function AutoLootMailItem(i) calls = calls + 1; inbox[i].items = inbox[i].items - 1; clean(i) end
    fire("MAIL_SHOW"); runTimers()
    X:OpenAllMail(); runTimers(50)
    assert(#inbox == 2, "quedan cartas sin abrir: " .. #inbox)
    assert(calls == 4, "llamadas al correo: " .. calls)
end)

-- Tooltips al día: precios, datos de objetos que llegan tarde, bolsas y búsquedas a mano
try("Tooltip en vivo", function()
    local tt, A = GameTooltip, T.Analysis
    assert(_G.__itemTooltip, "sin gancho de tooltip")
    local draws = 0
    local oGetItem, oRefresh = tt.GetItem, tt.RefreshData
    tt.GetItem = function() return "x", "item:2770" end
    tt.RefreshData = function() draws = draws + 1; _G.__itemTooltip(tt, { id = 2770 }) end
    tt:Show(); _G.__itemTooltip(tt, { id = 2770 }); runTimers()
    -- Precio nuevo
    draws = 0; T:Fire("PRICES_UPDATED"); T:Fire("PRICES_UPDATED"); runTimers()
    assert(draws == 1, "redibujado por precio: " .. draws)
    -- Un material se redibuja siempre (depende de los demás que lleves), pero una sola vez
    draws = 0; T:Fire("INVENTORY_UPDATED"); T:Fire("INVENTORY_UPDATED"); runTimers()
    assert(draws == 1, "redibujado por materiales: " .. draws)
    draws = 0
    T.charDB.inv.bags[2770] = (T.charDB.inv.bags[2770] or 0) + 7
    T:Fire("INVENTORY_UPDATED"); runTimers()
    assert(draws == 1, "redibujado por bolsas: " .. draws)
    -- Datos de la barra (lo que da la mena) que aún no han llegado
    local info, hide = C_Item.GetItemInfo, true
    local real = T.ItemInfo
    T.ItemReady = function(id) return not (hide and id == 2840) and info(id) ~= nil end
    T.ItemInfo = function(id)
        if hide and id == 2840 then T.missingItems[id] = true; T.itemMisses = T.itemMisses + 1; return nil end
        return real(id)
    end
    A:Invalidate(); _G.__itemTooltip(tt, { id = 2770 })
    draws = 0
    fire("GET_ITEM_INFO_RECEIVED", 2840, false); runTimers()
    assert(draws == 0, "sin datos no se redibuja (bucle)")
    assert(A:IsPartial(2770), "informe a medias")
    hide = false
    fire("ITEM_DATA_LOAD_RESULT", 2840, true); fire("GET_ITEM_INFO_RECEIVED", 2840, true); runTimers()
    assert(draws == 1, "redibujado al llegar los datos: " .. draws)
    assert(not A:IsPartial(2770), "informe completo")
    T.ItemInfo = real
    -- Buscar a mano en la subasta actualiza el mínimo
    P.scanning, P.ahOpen = false, true
    draws = 0
    fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", { { itemKey = { itemID = 2770 }, minPrice = 77, totalQuantity = 9 } }); runTimers()
    assert(select(2, P:Get(2770)) == 77, "mínimo de la búsqueda")
    assert(draws == 1, "redibujado por búsqueda: " .. draws)
    -- Con la subasta cerrada no se apunta nada
    local inst = P:Book().prices[2770].min
    P.ahOpen = false
    fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", { { itemKey = { itemID = 2770 }, minPrice = 5, totalQuantity = 1 } }); runTimers()
    assert(P:Book().prices[2770].min == inst, "subasta cerrada")
    tt.GetItem, tt.RefreshData = oGetItem, oRefresh
    -- Coste de dibujar (solo la parte Lua)
    local t0 = os.clock()
    for _ = 1, 2000 do _G.__itemTooltip(tt, { id = 2770 }) end
    print(("tooltip: %.3f ms por dibujado"):format((os.clock() - t0) / 2))
end)

-- La recomendación sigue al mínimo actual, sin fiarse de trampas ni de precios inflados
try("Valor actual", function()
    local db = P:Book().prices
    local function market(m, mn, qty, age)
        db[2770] = { hist = {}, market = m, min = mn, qty = qty, last = time() - (age or 0) }
        return (P:Get(2770))
    end
    assert(market(1000, 700, 50) == 700, "baja con el mínimo")
    assert(market(1000, 1300, 5) == 1300, "sube con el mínimo")
    assert(market(1000, 10, 50) == 500, "subasta trampa")
    assert(market(1000, 90000, 5) == 1500, "precio inflado con pocas unidades")
    assert(market(1000, 3000, 50) == 3000, "sube con volumen")
    assert(market(1000, 700, 50, 3 * 86400) == 1000, "precio viejo")
    -- El cambio llega a la recomendación sin esperar a otro día
    local A = T.Analysis
    local vendor = A:Vendor(2770)
    assert(vendor and vendor > 0, "vendedor de prueba")
    P.version = P.version + 1
    db[2770] = { hist = {}, market = vendor * 1.6, min = vendor * 1.6, qty = 50, last = time() }
    assert(select(2, A:RawValue(2770)) == "subasta", "debería ir a subasta")
    db[2770].min = vendor
    assert(select(2, A:RawValue(2770)) == "vendedor", "debería ir al vendedor")
end)

-- Solo se recomiendan crafteos con los materiales que llevas
try("Materiales", function()
    local A, R, st = T.Analysis, T.Recipes, _G.__stock
    local db = P:Book().prices
    local function price(id, v) db[id] = { hist = {}, market = v, min = v, qty = 50, last = time() } end
    -- 1 piedra + 1 tela -> pesa (300); 3 piedras -> pulir (900) ; pulir + barra -> vara (9000)
    price(901, 100); price(902, 50); price(903, 300); price(904, 900); price(905, 500); price(906, 9000)
    local before = R.byReagent
    local weight = { key = "t1", name = "Pesa", source = "custom", reagents = { [901] = 1, [902] = 1 }, output = 903, yield = 1 }
    local grind = { key = "t2", name = "Pulir", source = "custom", reagents = { [901] = 3 }, output = 904, yield = 1 }
    local rod = { key = "t3", name = "Vara", source = "custom", reagents = { [904] = 1, [905] = 1 }, output = 906, yield = 1 }
    R.byReagent = { [901] = { weight, grind }, [902] = { weight }, [904] = { rod }, [905] = { rod } }
    local function rec(stock)
        wipe(st); for k, v in pairs(stock) do st[k] = v end
        fire("BAG_UPDATE_DELAYED")
        local e = A:Evaluate(901)
        return e.path and e.path.recipe.name, e.path and e.path.next and e.path.next.recipe.name, e
    end
    local a, b, e = rec({ [901] = 11 })
    assert(a == "Pulir" and b == nil, "sin barra no hay vara: " .. tostring(a) .. ">" .. tostring(b))
    assert(e.units == 9 and e.path.made == 3, "da para 3")
    a, b, e = rec({ [901] = 11, [905] = 1 })
    assert(a == "Pulir" and b == "Vara", "con barra sí hay vara")
    a, b = rec({ [901] = 2 })
    assert(a == nil, "dos piedras sueltas no dan para nada: " .. tostring(a))
    a, b, e = rec({ [901] = 2, [902] = 5 })
    assert(a == "Pesa" and e.units == 2, "con tela, pesa")
    a, b = rec({})
    assert(a == "Pulir" and b == nil, "mirándolo en la subasta: solo lo que no pide más")
    -- El tooltip dice qué falta y no se cae
    rec({ [901] = 11 })
    local cs = A:Conversions(901)
    assert(cs[1].recipe == grind and cs[2].lack == 902, "orden y material que falta")
    _G.__itemTooltip(GameTooltip, { id = 901 })
    assert(A:Recommendation(901):find("3"), "texto de la recomendación")
    local list = A:BuildList({ [901] = 11 })
    assert(math.abs(list[1].best * 11 - (e and (900 * 0.95 * 3 + 2 * 95))) < 1, "valor de las bolsas")
    R.byReagent = before; wipe(st); fire("BAG_UPDATE_DELAYED"); runTimers()
end)

-- Mejor hora para comprar
try("Mejor hora", function()
    local X, book = T.Hours, T.Prices:Book()
    local realTime, clock = time, nil
    time = function(t) if t then return realTime(t) end return clock or realTime() end
    local start = math.floor(realTime() / 3600) * 3600 - 27 * 86400
    local ID = 777001
    local cheapD, cheapH
    -- 27 días, cada 3 horas, con el precio subiendo poco a poco: los de una hora concreta salen un 20 % más baratos
    for i = 0, 27 * 8 - 1 do
        clock = start + i * 3 * 3600
        local d, h = X:Slot(math.floor(clock / 3600))
        if not cheapD and i == 20 then cheapD, cheapH = d, h end
        local base = 1000 + i * 2
        X:Add(book, ID, (d == cheapD and h == cheapH) and base * 0.8 or base, 100)
    end
    local _, n = book.hours[ID]:gsub(";", "")
    assert(n <= 201, "tope de lecturas: " .. n)
    local r = X:Heat(ID)
    assert(#r.best == 1 and r.best[1].day == cheapD and r.best[1].hour == cheapH, "encuentra la hora barata y solo esa: " .. #r.best)
    assert(math.abs(r.best[1].rel - 0.8) < 0.03, "cuánto más barata: " .. r.best[1].rel)
    assert(r.slots == 56, "huecos con datos: " .. r.slots)
    -- La misma hora se sustituye, no se acumula
    local before = book.hours[ID]
    X:Add(book, ID, 900, 100); X:Add(book, ID, 950, 100)
    local _, n2 = book.hours[ID]:gsub(";", ""); assert(n2 == n, "misma hora: " .. n2)
    -- Se ve aunque la pestaña cambie y con pocos datos
    T.Market:ShowItem(ID); T.Market:SetTab("hours"); T.Market:SetTab("price"); T.Market:SetTab("hours")
    book.hours[777002] = nil; X:Add(book, 777002, 500, 30)
    assert(X:Heat(777002).obs == 0, "una lectura no dice nada")
    T.Market:ShowItem(777002)
    X:Add(book, 777003, 500, 3); assert(not book.hours[777003], "pocas unidades")
    -- Caducidad: al añadir y al limpiar
    clock = clock + 40 * 86400
    X:Add(book, ID, 1000, 100); assert(#X:Read(book, ID) == 1 and select(2, book.hours[ID]:gsub(";", "")) == 1, "caduca")
    X:Clean(book); assert(not book.hours[777002] and book.hours[ID], "limpieza")
    book.hours[ID] = nil; time = realTime; T.settings.priceTab = nil
    -- Un escaneo real también apunta la hora
    P:Record(2770, 120, 100, 50); assert(book.hours[2770], "Record apunta la hora")
end)

-- Sección «Mapa de calor»: buscador
try("Mapa de calor", function()
    local X, book, names = T.Hours, T.Prices:Book(), T.realmDB.names
    T.realmDB.names = { [778001] = "1Filón de ÑANDÚ rojo", [778002] = "2Filón azul", [778003] = "1Barra roja" }
    for id = 778001, 778003 do book.prices[id] = { hist = {}, market = 100, min = 100, qty = 50, last = time() } end
    X:Add(book, 778002, 100, 50)
    local function ids(t, max) local o, n = X:Search(t, max); local r = {}; for i, e in ipairs(o) do r[i] = e.id end; return table.concat(r, ","), n end
    assert(ids("FILON") == "778002,778001", "sin tildes, primero el que tiene datos: " .. ids("FILON"))
    assert(ids("rojo filón") == "778001", "varias palabras")
    assert(ids("ñandu") == "778001" and ids("nandú") == "778001", "eñes y tildes")
    assert(ids("%") == "" and ids("(") == "", "signos raros")
    local s, n = ids("filon", 1); assert(s == "778002" and n == 2, "tope de resultados")
    assert((X:Search(""))[1], "sin texto, los que tienen datos")
    assert(X:Name(778002):find("Filón azul"), "nombre")
    T.UI:Show("heat"); T.UI:SelectHeat(778002); T.UI:SelectHeat(778001); T.UI:Refresh()
    for id = 778001, 778003 do book.prices[id] = nil end
    book.hours[778002] = nil; T.realmDB.names = names; T.UI:Show("balance")
end)

-- Mapa de calor: sin buscar, lo que más vendes (aunque la venta solo traiga el nombre)
try("Lo que más vendes", function()
    local X, book, names, log = T.Hours, T.Prices:Book(), T.realmDB.names, T.charDB.ahlog
    T.realmDB.names = { [779001] = "1Seda rara", [779002] = "1Bauxita rara", [779003] = "1Jade raro", [779004] = "1Seda rara" }
    for id = 779001, 779004 do book.prices[id] = { hist = {}, market = 100, min = 100, qty = 50, last = time() } end
    X:Add(book, 779001, 100, 50)
    local function sale(name, item, qty) return { kind = "sale", name = name, item = item, qty = qty, total = 100, t = time() } end
    T.charDB.ahlog = { sale("Bauxita rara", nil, 1), sale("Seda rara", nil, 1), sale("Seda rara", 779001, 1), sale("Jade raro", nil, 9),
        sale("No existe"), { kind = "post", item = 779003, t = time() }, { kind = "expired", name = "Jade raro", t = time() } }
    -- La lista de nombres se guarda un minuto: otro reloj para que se rehaga
    local realGet = GetTime; GetTime = function() return realGet() + 1000 end
    local list, sales = X:Sold()
    local r = {}; for i, e in ipairs(list) do r[i] = e.id end
    assert(table.concat(r, ",") == "779001,779003,779002", "orden: " .. table.concat(r, ","))
    assert(sales[779001] == 2 and not sales[779004], "ventas: " .. tostring(sales[779001]))
    T.UI:Show("heat")
    local rows, total, _, mode = T.UI:HeatRows()
    assert(mode == "sold" and total == 3 and rows[1].id == 779001, "por defecto: " .. tostring(mode) .. " " .. tostring(total))
    T.charDB.ahlog = {}
    local _, _, _, m2 = T.UI:HeatRows(); assert(m2 == "data", "sin ventas: " .. tostring(m2))
    T.UI:RefreshHeatPage()
    GetTime = realGet; T.charDB.ahlog = log; T.realmDB.names = names; book.hours[779001] = nil
    for id = 779001, 779004 do book.prices[id] = nil end
    T.UI:Show("balance")
end)

-- Ruta por los nodos
try("Ruta", function()
    local R, map, nodes = T.Route, C_Map, T.db.nodes
    local px, py = 0.5, 0.05
    C_Map = setmetatable({ GetBestMapForUnit = function() return 1 end, GetMapWorldSize = function() return 1000, 1000 end,
        GetPlayerMapPosition = function() return { GetXY = function() return px, py end } end }, { __index = map })
    -- 24 sitios en círculo, desordenados: la vuelta más corta es el propio círculo
    local list = {}
    for i = 0, 23 do
        local a = (i * 7 % 24) / 24 * 2 * math.pi
        list[#list + 1] = { x = 0.5 + 0.45 * math.sin(a), y = 0.5 - 0.45 * math.cos(a), name = "Filón de cobre", kind = i % 2 == 0 and "mine" or "herb", count = 1, last = 1 }
    end
    T.db.nodes = { [1] = list }
    assert(R:Start(1), "crea la ruta")
    local r = R.route
    assert(#r.stops == 24, "paradas: " .. #r.stops)
    assert(math.abs(r.length - 24 * 900 * math.sin(math.pi / 24)) < 1, "largo: " .. r.length)
    assert(math.abs(r.stops[1].x - 0.5) < 0.01 and r.stops[1].y < 0.1, "empieza a tu lado")
    WorldMapFrame:Show(); R:Draw(); R:RefreshMini()
    -- Por encima del terreno explorado y del que añade OpenMap
    local fake = { GetPinFrameLevelsManager = function() return { GetValidFrameLevel = function(_, k)
        return k == "PIN_FRAME_LEVEL_MAP_HIGHLIGHT" and 2150 or 2001 end } end }
    assert(T.Nodes:PinLevel(fake, { GetFrameLevel = function() return 3 end }) - 2 > 2150, "altura de la ruta")
    assert(T.Nodes:PinLevel({}, { GetFrameLevel = function() return 3 end }) == 2013, "sin gestor de capas")
    assert(r.at == 1, "se mantiene mientras estás en ella: " .. r.at)
    px, py = 0.5, 0.5; R:RefreshMini(); assert(r.at == 2, "te vas sin recolectar: pasa a la siguiente")
    px, py = r.stops[4].x, r.stops[4].y; R:RefreshMini(); px, py = 0.5, 0.5; R:RefreshMini(); assert(r.at == 3 and #r.stops == 24, "la adelantada, hecha; las de en medio, pendientes: " .. r.at); R:Next(2)
    R:RefreshMini(); assert(r.at == 5, "lejos no avanza")
    -- Pasar de largo: cuenta a 50 yardas, no a 70 (el mapa mide 1000)
    local s5, s6 = r.stops[5], r.stops[6]
    local function Near(s, d) px, py = s.x + (0.5 - s.x) * d / 450, s.y + (0.5 - s.y) * d / 450; R:RefreshMini() end
    for _, d in ipairs({ 100, 70, 100 }) do Near(s5, d) end; assert(r.at == 5, "a 70 no has ido")
    for _, d in ipairs({ 100, 50, 60, 70 }) do Near(s5, d) end; assert(r.at == 5, "aún puedes volver")
    Near(s5, 80); assert(r.at == 6, "de largo a 50: " .. r.at)
    -- Recolectar pasa al momento, y al irte no se salta otra
    Near(s6, 0); assert(r.at == 6); R:Gathered(1, s6.x, s6.y, "mine", "Oro"); assert(r.at == 7 and #r.stops == 24, "recolectada: " .. r.at)
    Near(s6, 50); Near(s6, 200); assert(r.at == 7, "solo una: " .. r.at)
    R:Next(-2)
    for _ = 1, 20 do R:Next() end; assert(r.at == 1, "da la vuelta: " .. r.at)
    R:Draw()
    R:CycleFilter(1); assert(R.filter == "mine" and #R.route.stops == 12, "solo filones")
    R:CycleFilter(1); R:CycleFilter(1); assert(R.filter == "all")
    -- Lo que queda se ve normal; lo hecho y lo de fuera, apagado
    do local q = R.route; local keep = q.at; q.at = 3
        assert(R:Pending(1, q.stops[3]) == true and R:Pending(1, q.stops[1]) == false, "pendiente")
        assert(R:Pending(1, { x = 0.5, y = 0.5 }) == false and R:Pending(2, q.stops[3]) == nil, "fuera de la ruta"); q.at = keep end
    -- Reajuste: r2 = vuelta con todo; el punto de partida está arriba y hecho
    local function Sum(q) local l = 0; for i, st in ipairs(q.stops) do local o = q.stops[i % #q.stops + 1]
        l = l + math.sqrt((st.X - o.X) ^ 2 + (st.Y - o.Y) ^ 2) end return l end
    local function Has(q, st) local k = 0; for _, z in ipairs(q.stops) do if z == st then k = k + 1 end end return k end
    local q = R.route
    px, py = q.stops[1].x, q.stops[1].y; R:RefreshMini(); for _ = 1, 4 do R:Next() end
    assert(q.at == 5, "cuatro hechas: " .. q.at)
    local done, all, before = { unpack(q.stops, 1, 4) }, { unpack(q.stops) }, q.length
    R:Gathered(2, 0.5, 0.5, "mine", "Oro"); assert(#q.stops == 24, "otra zona no cuenta")
    -- Uno nuevo en mitad del círculo
    px, py = 0.5, 0.5; R:Gathered(1, px, py, "mine", "Oro")
    assert(#q.stops == 25 and q.at == 6 and q.stops[5].X == 500, "se añade como hecho")
    for i = 1, 4 do assert(q.stops[i] == done[i], "lo hecho no se toca") end
    for _, st in ipairs(all) do assert(Has(q, st) == 1, "no se pierde ni se repite ninguna") end
    assert(math.abs(q.length - Sum(q)) < 0.01 and q.length < before + 1000, "largo: " .. q.length)
    -- Más golpes al mismo no lo repiten
    R:Gathered(1, px, py, "mine", "Oro"); assert(#q.stops == 25 and q.at == 6, "mismo filón")
    -- Uno que tocaba más adelante: queda hecho y se sigue desde ahí
    local far = q.stops[16]; px, py = far.x, far.y
    R:Gathered(1, px, py, "mine", "Oro")
    assert(#q.stops == 25 and q.at == 7 and q.stops[6] == far and Has(q, far) == 1, "adelantada")
    local nx = q.stops[7]; assert(math.sqrt((nx.X - far.X) ^ 2 + (nx.Y - far.Y) ^ 2) < 130, "sigue por una de al lado")
    -- Al acabar, la vuelta siguiente se calcula entera y empieza lejos de donde estás
    local final = q.stops[25]
    for _ = 1, 19 do R:Next() end
    assert(q.at == 1 and not q.changed and q.stops[25] == final and math.abs(q.length - Sum(q)) < 0.01, "vuelta nueva")
    -- Con el ajuste quitado, no cambia
    T.settings.routeAdapt = false; R:Gathered(1, 0.4, 0.5, "mine", "Oro"); assert(#q.stops == 25, "sin reajuste"); T.settings.routeAdapt = true
    -- Con filtro, lo que no entra no la toca
    R:SetFilter("herb"); local m = #R.route.stops; R:Gathered(1, 0.5, 0.5, "mine", "Oro"); assert(#R.route.stops == m, "filtro"); R:SetFilter("all")
    -- Recorte de las líneas al minimapa
    local function Near(a, b) return math.abs(a - b) < 1e-6 end
    local x1, y1, x2, y2 = R:Clip(-20, 0, 20, 0, 10, false); assert(Near(x1, -10) and Near(x2, 10) and y1 == 0 and y2 == 0, "redondo")
    x1, y1, x2, y2 = R:Clip(0, 0, 20, 20, 10, true); assert(Near(x1, 0) and Near(x2, 10) and Near(y2, 10), "cuadrado")
    x1, y1, x2, y2 = R:Clip(0, 0, 20, 20, 10, false); assert(Near(x2, y2) and Near(x2 * x2 + y2 * y2, 100), "borde")
    assert(not R:Clip(-20, 15, 20, 15, 10, false) and not R:Clip(-20, 15, 20, 15, 10, true), "por fuera")
    assert(not R:Clip(12, 0, 20, 0, 10, false) and not R:Clip(12, 0, 20, 0, 10, true), "por delante")
    assert(R:Clip(1, 1, 2, 2, 10, false) == 1, "dentro entero")
    -- Las líneas no entran en los círculos
    local c = R:Cut(0, 0, 100, 0, { { 0, 0, 10 }, { 50, 0, 5 }, { 100, 0, 10 }, { 30, 40, 5 } })
    assert(#c == 2 and Near(c[1][1], 0.1) and Near(c[1][2], 0.45) and Near(c[2][1], 0.55) and Near(c[2][2], 0.9), "corte")
    assert(#R:Cut(0, 0, 8, 0, { { 0, 0, 10 } }) == 0 and #R:Cut(0, 0, 8, 0, {}) == 1 and #R:Cut(1, 1, 1, 1, {}) == 0, "corte entero")
    local t0 = os.clock(); for i = 1, 500 do px = 0.4 + i / 5000; R:RefreshMini() end
    local ms = (os.clock() - t0) * 2; assert(ms < 1, "refresco: " .. ms .. " ms")
    T.settings.routeMini = false; R:RefreshMini(); T.settings.routeMini = true; R:RefreshMini()
    R:Toggle(1); assert(not R.route, "se quita"); R:RefreshMini(); R:Draw()
    T.db.nodes = { [1] = { list[1], list[2] } }; assert(not R:Start(1), "con dos no hay ruta")
    C_Map, T.db.nodes = map, nodes
end)

-- Sección Nodos y rutas
try("Nodos y rutas", function()
    local saved = T.db.nodes
    T.db.nodes = { [5] = { { x = 0, y = 0, kind = "mine", name = "a", count = 3 }, { x = 1, y = 1, kind = "herb", name = "b" } },
        [6] = { { x = 0, y = 0, kind = "mine", name = "a", count = 9 } }, [7] = {} }
    local z = T.UI:NodeZones()
    assert(#z == 2 and z[1].map == 6 and z[2].mine == 1 and z[2].herb == 1 and z[2].count == 4, "zonas")
    T.UI:Show("nodes"); T.UI:Refresh()
    T:Fire("NODE_GATHERED", 5, 0, 0, "mine", "a"); T:Fire("QOL_UPDATED")
    T.db.nodes = {}; T.UI:RefreshNodes(); T.db.nodes = saved; T.UI:RefreshNodes()
end)

-- El tooltip de un círculo lleva la lista una sola vez y no cuenta como mirar un filón de verdad
try("Tooltip del círculo", function()
    local saved, create, G, canvas = T.db.nodes, CreateFrame, GameTooltip, WorldMapFrame:GetCanvas()
    local list, made, w, h = {}, {}, canvas._w, canvas._h
    for i = 0, 99 do list[#list + 1] = { x = (i % 10) / 10, y = math.floor(i / 10) / 10, name = "Depósito de hierro", kind = "mine", count = 2, last = 1 } end
    T.db.nodes = { [1] = list }; canvas._w, canvas._h = 10000, 10000
    CreateFrame = function(...) local f = create(...); made[#made + 1] = f; return f end
    WorldMapFrame:Show(); T.Nodes:RefreshMap()
    CreateFrame = create
    local pin; for _, f in ipairs(made) do if f._scripts.OnEnter and f.group or f._scripts.OnEnter and f.node then pin = f end end
    assert(pin, "hay un círculo")
    local times = 0
    local left = _G.GameTooltipTextLeft1
    _G.GameTooltipTextLeft1 = { GetText = function() return "Depósito de hierro" end }
    rawset(G, "AddLine", function(_, t) if type(t) == "string" and t:find("puede dar", 1, true) then times = times + 1 end end)
    G.stonksNode = nil; T.Nodes.lastHover = nil
    pin._scripts.OnEnter(pin)
    local once, hover = times, T.Nodes.lastHover
    -- Un filón de verdad sí la lleva
    G.stonksNode = nil; G:Show()
    rawset(G, "AddLine", nil); _G.GameTooltipTextLeft1 = left; G.stonksNode = nil
    T.db.nodes = saved; canvas._w, canvas._h = w, h; T.Nodes:RefreshMap()
    assert(once == 1, "lista repetida: " .. once); assert(not hover, "no es un filón de verdad")
    assert(times == 2, "el filón de verdad: " .. times)
end)

-- Al pasar el ratón por un nodo, su círculo se pone verde hasta recolectarlo o pasar de largo
try("Nodos vistos", function()
    local Nd, map, saved, G, left = T.Nodes, C_Map, T.db.nodes, GameTooltip, _G.GameTooltipTextLeft1
    local realGet, cursor, plus = GetTime, GetCursorPosition, 0
    local over, text, mx, my, px, py = true, nil, 0, 0, 0.5, 0.5
    GetTime = function() return realGet() + plus end
    GetCursorPosition = function() return 50 + mx, 50 + my end   -- el centro del minimapa simulado es 50, 50
    C_Map = setmetatable({ GetBestMapForUnit = function() return 1 end, GetMapWorldSize = function() return 1000, 1000 end,
        GetPlayerMapPosition = function() return { GetXY = function() return px, py end } end }, { __index = map })
    rawset(Minimap, "IsMouseOver", function() return over end)
    _G.GameTooltipTextLeft1 = { GetText = function() return text end }
    G:Show()
    local wasW = Minimap._w; Minimap._w = 466
    -- Filón a 100 yardas al este y otro a 100 al norte; en el minimapa simulado, 1 punto = 1 yarda más o menos
    T.db.nodes = { [1] = { { x = 0.6, y = 0.5, name = "Depósito de hierro", kind = "mine", count = 1, last = 1 },
        { x = 0.5, y = 0.4, name = "Filón de cobre", kind = "mine", count = 1, last = 1 } } }
    local function Go() Nd:RefreshMinimap(); Nd:SpotMinimap(); Nd:CheckSpots(); Nd:RefreshMinimap() end
    local function Green() local out = {}; for _, p in ipairs(Nd:MiniPins()) do if p.spot then out[#out + 1] = p.node.names[1].name end end return table.concat(out, ",") end
    Nd:RefreshMinimap(); Go(); assert(#Nd:MiniPins() == 2 and Green() == "", "sin ratón, nada: " .. #Nd:MiniPins())
    mx, my, text = 100, 0, "Otra cosa"; Go(); assert(Green() == "", "no es un nodo")
    text = "Orco cualquiera\n|cffffd100Depósito de hierro|r"; mx = 60; Go(); assert(Green() == "", "ratón en otro sitio")
    mx = 104; Go(); assert(Green() == "Depósito de hierro", "verde: " .. Green())
    text = nil; Go(); assert(Green() == "Depósito de hierro", "sigue verde al quitar el ratón")
    px = 0.52; Go(); assert(Green() ~= "", "acercarse no lo quita")
    px = 0.59; Go(); assert(Green() ~= ""); px = 0.55; Go(); assert(Green() == "", "de largo se quita")
    -- Recolectado
    px = 0.5; mx, my, text = 0, 100, "Filón de cobre"; Go(); assert(Green() == "Filón de cobre")
    text = nil; T:Fire("NODE_GATHERED", 1, 0.5, 0.41, "mine", "Filón de cobre"); Go(); assert(Green() == "", "recolectado")
    -- En el mundo: solo el cercano y del mismo nombre
    over = false; Nd:SpotWorld("Filón de cobre"); Go(); assert(Green() == "", "a 100 yardas no se sabe cuál es")
    py = 0.44; Go(); Nd:SpotWorld("Depósito de hierro"); Go(); assert(Green() == "", "otro nombre")
    Nd:SpotWorld("Filón de cobre"); Go(); assert(Green() == "Filón de cobre", "en el mundo")
    plus = 700; Go(); assert(Green() == "", "caduca")
    rawset(Minimap, "IsMouseOver", nil); Minimap._w = wasW
    GetTime, GetCursorPosition, C_Map, T.db.nodes, _G.GameTooltipTextLeft1 = realGet, cursor, map, saved, left
    Nd:RefreshMinimap()
end)

-- Alejarse de la parada que toca: a la pendiente más cercana, sin perder ninguna
try("Ruta: alejarse", function()
    local R, map, nodes, taxi = T.Route, C_Map, T.db.nodes, UnitOnTaxi
    local px, py = 0.1, 0.1
    C_Map = setmetatable({ GetBestMapForUnit = function() return 1 end, GetMapWorldSize = function() return 2000, 2000 end,
        GetPlayerMapPosition = function() return { GetXY = function() return px, py end } end }, { __index = map })
    local list = {}
    for _, p in ipairs({ { 0.1, 0.1 }, { 0.5, 0.1 }, { 0.9, 0.1 }, { 0.9, 0.5 }, { 0.9, 0.9 }, { 0.5, 0.9 }, { 0.1, 0.9 }, { 0.1, 0.5 } }) do
        list[#list + 1] = { x = p[1], y = p[2], name = "Filón de cobre", kind = "mine", count = 1, last = 1 } end
    T.db.nodes = { [1] = list }
    local function Go(x, y) local x0, y0 = px, py
        for i = 1, 40 do px, py = x0 + (x - x0) * i / 40, y0 + (y - y0) * i / 40; R:RefreshMini() end end
    R:Start(1); local r = R.route; R:Next(); local goal = r.stops[2]
    local all = { unpack(r.stops) }
    Go(goal.x, goal.y); assert(r.at == 2 and r.stops[2] == goal, "de camino no cambia")
    px, py = 0.1, 0.1; R:Next(-1); R:Next(); r.goal = nil; R:RefreshMini()
    -- Hacia la esquina contraria
    Go(0.115, 0.115); assert(r.stops[r.at] == goal, "un rodeo corto no cambia")
    UnitOnTaxi = function() return true end; Go(0.8, 0.8); assert(r.stops[r.at] == goal, "volando no cambia"); UnitOnTaxi = nil
    T.settings.routeAdapt = false; R:RefreshMini(); assert(r.stops[r.at] == goal, "apagado no cambia"); T.settings.routeAdapt = true
    R:RefreshMini(); local s = r.stops[r.at]
    assert(s.x == 0.9 and s.y == 0.9 and r.at == 2 and r.changed, "a la más cercana")
    assert(#r.stops == 8 and r.stops[1] == all[1], "lo hecho no se toca")
    for _, a in ipairs(all) do local k = 0; for _, b in ipairs(r.stops) do if a == b then k = k + 1 end end; assert(k == 1, "ninguna se pierde ni se repite") end
    local q = r.stops[3]; assert(math.abs(q.x - s.x) + math.abs(q.y - s.y) < 0.41, "sigue por una de al lado")
    R:RefreshMini(); assert(r.stops[r.at] == s, "no salta de una a otra")
    -- De la primera a la última, que está al lado: cuenta y sigue desde ahí
    px, py = 0.1, 0.1; R:Stop(); R:Start(1); r = R.route; Go(0.1, 0.1)
    R:Gathered(1, 0.1, 0.1, "mine", "Oro"); assert(r.at == 2)
    local two, last = r.stops[2], r.stops[8]
    Go(last.x, last.y); assert(r.at == 2 and r.stops[2] == last, "la última es la que toca al llegar")
    local bx, by = (last.x > 0.3) and 0.6 or 0.1, (last.x > 0.3) and 0.1 or 0.6
    Go(bx, by); assert(r.at == 3 and #r.stops == 8, "y hecha al irte: " .. r.at)
    local q3 = r.stops[3]; assert(math.abs(q3.x - last.x) + math.abs(q3.y - last.y) < 0.41 and q3 ~= two, "sigue por ese lado")
    local k = 0; for i = 3, 8 do if r.stops[i] == two then k = k + 1 end end; assert(k == 1, "la 2 sigue pendiente")
    r.at = 8; r.goal = nil; Go(0.5, 0.5); Go(0.1, 0.9); assert(#r.stops == 8, "con una sola pendiente no falla")
    R:Stop(); T.charDB.farm = nil
    C_Map, T.db.nodes, UnitOnTaxi = map, nodes, taxi
end)

-- Skins: todas se ponen con todas las secciones abiertas, y la Clásica deja todo como estaba
try("Skins", function()
    local S = T.Skin
    assert(S:Get().key == "clasica", "de serie, la Clásica")
    local seen = {}
    for _, page in ipairs({ "balance", "loot", "farm", "nodes", "craft", "ah", "tips", "deals", "heat", "stats", "qol", "chars" }) do T.UI:Show(page) end
    for _, s in ipairs(S.LIST) do
        assert(not seen[s.key], "repetida"); seen[s.key] = true
        assert(S:Set(s.key) and S:Get() == s, s.key)
        assert(S:Find(s.name) == s.key and S:Find(s.name:upper()) == s.key, "buscar " .. s.key)
    end
    -- Un botón y un marco, ida y vuelta
    local b, game = CreateFrame("Button"), CreateFrame("Texture"); game._kind = "Texture"
    local color, edge
    b.GetRegions = function() return game end; b.IsEnabled = function() return true end
    game.SetAlpha = function(_, a) game.a = a end
    S:Set("horda"); S:Button(b); assert(game.a == 0 and b.skinFill:IsShown(), "botón plano")
    S:Set("clasica"); assert(game.a == 1 and not b.skinFill:IsShown(), "botón del juego")
    local f = CreateFrame("Frame")
    f.SetBackdropColor = function(_, r, g, bl, a) color = { r, g, bl, a } end
    f.SetBackdropBorderColor = function(_, r) edge = r end
    S:Panel(f, "inset", { 0.03, 0.04, 0.05, 0.9 }); assert(color[2] == 0.04 and color[4] == 0.9 and edge == 0.25, "clásica exacta")
    S:Edge(f, { 0.3, 0.9, 0.4 }); S:Set("cuero"); assert(edge == 0.3 and color[1] == 0.07 and color[4] == 0.9, "el borde verde se mantiene")
    S:Edge(f, nil); assert(edge == 0.42, "borde de la skin")
    assert(not S:Set("nada") and S:Get().key == "cuero", "desconocida"); S:Set("clasica")
    T.settings.skin = "borrada"; assert(S:Get().key == "clasica", "si ya no existe"); T.settings.skin = nil
end)

-- La ruta abre el contador de farmeo; la X lo cierra
try("Ruta y farmeo", function()
    local R, F, map, nodes, farm, farms = T.Route, T.Farm, C_Map, T.db.nodes, T.charDB.farm, T.charDB.farms
    C_Map = setmetatable({ GetBestMapForUnit = function() return 1 end, GetMapWorldSize = function() return 1000, 1000 end,
        GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end }, { __index = map })
    local list = {}
    for i = 1, 5 do list[i] = { x = i / 10, y = (i % 2) / 2 + 0.2, name = "Filón de cobre", kind = "mine", count = 1, last = 1 } end
    T.db.nodes, T.charDB.farm, T.charDB.farms = { [1] = list, [2] = {} }, nil, {}
    R:Stop(); assert(T.settings.routeFarm == true, "encendido de serie")
    R:Start(2); assert(not F:IsActive(), "sin ruta no empieza")
    R:Start(1); assert(F:IsRunning() and F:Current().auto, "empieza sola")
    F:Pause(); R:SetFilter("mine"); assert(not F:IsRunning(), "cambiar el filtro no la reanuda")
    R:Stop(); assert(F:IsActive(), "quitar la ruta no la termina")
    R:Start(1); assert(F:IsRunning(), "otra ruta la reanuda")
    F:Current().acc = 600; F:Close()
    assert(not F:IsActive() and #T.charDB.farms == 1 and T.settings.routeFarm == false, "la X la guarda y lo apaga")
    R:Stop(); R:Start(1); assert(not F:IsActive(), "ya no se abre")
    F:Start(); F:Close(); assert(F:IsRunning() and F:Current().hidden, "la tuya sigue contando")
    T.UI:UpdateTracker(); F:Stop(); assert(#T.charDB.farms == 2, "se guarda")
    T.settings.routeFarm = true; R:Stop(); R:Start(1); F:Close(); assert(not F:IsActive() and #T.charDB.farms == 2, "menos de un minuto no se guarda")
    T.settings.routeFarm = true; T.settings.farmTrackerHidden = true
    R:Stop(); R:Start(1); assert(not F:IsActive(), "con el contador oculto no empieza"); T.settings.farmTrackerHidden = nil
    R:Stop(); R:SetFilter("all")
    C_Map, T.db.nodes, T.charDB.farm, T.charDB.farms = map, nodes, farm, farms
end)

-- Buscador: en qué zonas sale más un nodo
try("Dónde sale", function()
    local S, saved, map = T.Spawns, T.db.nodes, C_Map
    C_Map = setmetatable({ GetMapInfo = function(m) return { name = "z" .. m } end }, { __index = map })
    T.db.nodes = { [2548] = { { x = 0, y = 0, kind = "mine", name = "Depósito de hierro", count = 3 }, { x = 0, y = 0, kind = "mine", name = "Filón de oro", count = 1 } },
        [1425] = { { x = 0, y = 0, kind = "mine", name = "Depósito de mitril cubierto de moco", count = 5 }, { x = 0, y = 0, kind = "mine", name = "Filón de oro", count = 3 },
            { x = 0, y = 0, kind = "herb", name = "Planta rara", count = 2 } }, [99999] = { { x = 0, y = 0, kind = "mine", name = "Depósito de hierro", count = 1 } } }
    local h = S:Search("HIERRO"); assert(#h == 2 and h[1].es == "Depósito de hierro" and h[2].en == "Dark Iron Deposit", "hierro: " .. #h)
    local z, own = S:Zones(h[1])
    assert(not own and z[1].map == 2548 and z[1].points == 187 and z[1].times == 3 and math.abs(z[1].share - 187 / h[1].total) < 1e-9, "Clarofluvial la primera")
    assert(#z == 20 and z[20].map == 99999 and z[20].share == 0 and z[20].times == 1, "zona tuya sin datos, al final")
    local sum = 0; for _, q in ipairs(z) do sum = sum + q.share end; assert(math.abs(sum - 1) < 1e-9, "suma 100 %")
    assert(S:Search("iron deposit")[1] == h[1] and S:Search("filon plata")[1].en == "Silver Vein", "inglés y sin tildes")
    local m = S:Zones(S:Search("mitril")[1]); assert(m[1].map == 1425 and m[1].times == 5, "el de moco cuenta como el normal")
    local o = S:Search("oro")[1]; assert(o.en == "Gold Vein", "oro: " .. o.es)
    local g; g, own = S:Zones(o); assert(own and #g == 2 and g[1].map == 1425 and g[1].share == 0.75, "solo tuyos")
    assert(S:Search("planta rara")[1].es == "Planta rara" and #S:Search("zzz") == 0 and #S:Search("  ") == 0, "otros")
    -- En la página
    T.UI:Show("nodes")
    for _, text in ipairs({ "hierro", "oro", "petrosangre", "zzz", "" }) do T.UI:NodeSearchText(text); T.UI:RefreshNodes() end
    C_Map, T.db.nodes = map, saved; T.UI:RefreshNodes()
end)

-- Un solo círculo por sitio, con las veces de cada filón
try("Grupos de nodos", function()
    local Nd = T.Nodes
    local list = {
        { x = 0.5, y = 0.5, name = "Oro", kind = "mine", count = 2, last = 10 },
        { x = 0.5001, y = 0.5, name = "Hierro", kind = "mine", count = 9, last = 5 },
        { x = 0.503, y = 0.5, name = "Hierro", kind = "mine", count = 1, last = 20 },
        { x = 0.5, y = 0.5, name = "Flor", kind = "herb", count = 1, last = 5 },
        { x = 0.6, y = 0.5, name = "Hierro", kind = "mine", count = 1, last = 5 },
    }
    local g = Nd:Groups(list, 1000, 1000, 10)
    assert(#g == 3, "grupos: " .. #g)
    assert(g[1].count == 12 and g[1].x == 0.5001 and #g[1].names == 2, "junta y suma")
    assert(g[1].names[1].name == "Hierro" and g[1].names[1].count == 10 and g[1].names[1].last == 20, "por nombre")
    assert(#Nd:Groups(list, 1000000, 1000000, 10) == 5, "de cerca, separados")
    assert(#list == 5 and list[1].count == 2, "lo apuntado no cambia")
    -- Varios golpes al mismo filón son una sola recolección; al reaparecer, otra
    local realGet, realTime, plus = GetTime, time, 0
    local map, nodes = C_Map, T.db.nodes
    GetTime = function() return realGet() + 5000 + plus end
    time = function(t) if t then return realTime(t) end return realTime() + plus end
    C_Map = setmetatable({ GetBestMapForUnit = function() return 99 end,
        GetPlayerMapPosition = function() return { GetXY = function() return 0.4, 0.4 end } end }, { __index = map })
    T.db.nodes = {}
    for _, t in ipairs({ 0, 10, 20 }) do plus = t; Nd:Record("Filón de cobre") end
    local n = T.db.nodes[99][1]
    local once = n.count
    plus = 400; Nd:Record("Filón de cobre")
    GetTime, time, C_Map, T.db.nodes = realGet, realTime, map, nodes
    assert(once == 1 and n.count == 2, "golpes: " .. once .. ", luego " .. n.count)
end)

-- Círculos de los nodos: color y grosor
try("Círculos", function()
    local Nd = T.Nodes
    assert(Nd:RingWidth() == 2, "grosor de serie"); local r0 = Nd:RingColor("herb"); assert(r0 == 0.3, "color de serie")
    T.UI:Show("nodes")
    Nd:SetRingWidth(99); assert(Nd:RingWidth() == 5, "tope"); Nd:SetRingWidth(0); assert(Nd:RingWidth() == 1, "mínimo")
    Nd:SetRingColor("herb", 0, 0, 1); local r, _, b = Nd:RingColor("herb"); assert(r == 0 and b == 1, "color elegido")
    assert(Nd:RingColor("mine") == 1, "el otro no cambia")
    local path; local tex = { SetVertexColor = function() end }
    tex.SetTexture = function(_, p) path = p end
    Nd:PaintRing(tex, "herb"); assert(path:find("ring1%.tga$"), "textura: " .. tostring(path))
    T.UI:Refresh(); Nd:SetRingColor("herb"); assert(Nd:RingColor("herb") == 0.3, "vuelve al original")
    assert(Nd:MiniSize() == 20, "tamaño de serie"); Nd:SetMiniSize(99); assert(Nd:MiniSize() == 32); Nd:SetMiniSize(1); assert(Nd:MiniSize() == 14)
    T.UI:RefreshNodes(); T.settings.miniRingSize = nil
    T.settings.ringWidth, T.settings.ringColor = nil, nil; T.UI:Show("balance")
end)

-- Saqueo rápido
try("Saqueo rápido", function()
    local s, G = T.settings, _G
    local old = { GetNumLootItems, GetLootSlotLink, GetLootSlotInfo, LootSlot, GetCVar, IsModifiedClick, GetLootSourceInfo, C_AddOns, T.ItemIDFromLink }
    local slots, taken, auto, key, sends = {}, {}, "1", false, 0
    G.GetNumLootItems = function() return #slots end
    G.GetLootSlotLink = function(i) return slots[i] and "item:" .. slots[i].id end
    T.ItemIDFromLink = function(l) return tonumber(l:match("item:(%d+)")) end
    G.GetLootSlotInfo = function(i) return 1, "x", slots[i].q, nil, 1, slots[i].locked end
    G.GetLootSourceInfo = function() return "GameObject-0-1" end
    G.GetCVar = function(k) return k == "autoLootDefault" and auto or "0" end
    G.IsModifiedClick = function() return key end
    G.LootSlot = function(i) sends = sends + 1; taken[#taken + 1] = slots[i].id end
    local seen = 0
    T:Listen("LOOT_CONTENTS", function() seen = seen + 1; assert(#taken == 0, "se apunta antes de coger") end)
    local function open(lateItems)
        taken, sends, seen = {}, 0, 0
        slots = { { id = 2770, q = 2 }, { id = 818, q = 1 }, { id = 774, q = 1, locked = true } }
        local all = slots
        if lateItems then slots = {} end
        fire("LOOT_READY", true); slots = all
        if s.fastLoot and not lateItems then slots = {} end     -- el servidor ya lo ha vaciado
        fire("LOOT_OPENED", true); slots = all
    end
    local function close() slots = {}; fire("LOOT_CLOSED") end

    s.fastLoot = false; open(); assert(#taken == 0 and seen == 1, "apagado"); close()
    s.fastLoot = true
    local st = T.db.nodeStats and T.db.nodeStats["Filón de cobre"]
    local n0 = st and st.n or 0
    T.Nodes.pendingGather = { name = "Filón de cobre", t = GetTime() }
    open(); assert(table.concat(taken, ",") == "818,2770", "coge todo menos lo bloqueado: " .. table.concat(taken, ",")); assert(seen == 1, "una vez")
    assert(T.db.nodeStats["Filón de cobre"].n == n0 + 1, "el nodo aprende aunque se vacíe al instante")
    -- Bolsas llenas: el servidor reenvía el botín sin cerrar la ventana
    for _ = 1, 20 do fire("LOOT_OPENED", true) end
    assert(sends == 2, "sin bucle con las bolsas llenas: " .. sends); close()
    open(true); assert(sends == 2, "si el botín llega tarde, al abrirse la ventana"); close()
    key = true; open(); assert(sends == 0, "con la tecla, ventana normal"); close()
    auto = "0"; open(); assert(sends == 2, "sin saqueo automático, la tecla lo activa"); close()
    key = false; open(); assert(sends == 0, "sin saqueo automático no se toca"); close(); auto = "1"
    key = true; G.GetModifiedClick = function() return "NONE" end
    open(); assert(sends == 2, "sin tecla asignada"); close(); G.GetModifiedClick = nil; key = false
    -- Otro addon ya lo hace
    G.C_AddOns = { IsAddOnLoaded = function(n) return n == "Leatrix_Plus" end }
    G.LeaPlusDB = { FasterLooting = "On" }
    open(); assert(sends == 0 and seen == 1, "Leatrix se encarga"); close(); T.UI:Show("qol"); T.UI:RefreshQoL()
    G.LeaPlusDB.FasterLooting = "Off"; open(); assert(sends == 2, "Leatrix apagado"); close()
    G.LeaPlusDB = nil; s.fastLoot = false
    GetNumLootItems, GetLootSlotLink, GetLootSlotInfo, LootSlot, GetCVar, IsModifiedClick, GetLootSourceInfo, C_AddOns, T.ItemIDFromLink = unpack(old, 1, 9)
end)

-- Personajes con el mismo nombre y distinto apellido
try("Apellidos", function()
    assert(T.CharKey() == "Tester Uno-" and T.OldCharKey() == "Tester-", "clave: " .. T.CharKey())
    local L, db, c = T.Ledger, T.db, T.charDB
    assert(c == db.chars["Tester Uno-"] and L:CharLabel(T.CharKey()) == "Tester Uno")
    assert(not L:AskOldData(true), "sin datos antiguos no pregunta")
    local shown; local real = StaticPopup_Show
    StaticPopup_Show = function(_, a, b) shown = a .. ">" .. b end
    local day, inc = T.Today(), (c.days[T.Today()] or { inc = {} }).inc.vendor or 0
    local life, sales, farms, money = c.records.lifeInc or 0, #c.ahlog, #(c.farms or {}), c.money
    db.statRecords = db.statRecords or {}; db.statRecords["Tester-"] = { bestStreak = 9 }
    db.chars["Tester-"] = { money = 5, class = "X", level = 7, gold = { [day] = 5, ["2020-01-01"] = 7 },
        days = { [day] = { inc = { vendor = 10 }, exp = {}, loot = { [1] = 2 } }, ["2020-01-01"] = { inc = { ah = 3 }, exp = {} } },
        ahlog = { { t = 1, kind = "sale" } }, farms = { { start = 1 } }, learned = { [99] = { name = "R", prof = "", output = 2840, yield = 1, reagents = { [2770] = 1 } } },
        zones = { Durotar = { secs = 10, gold = 1, items = { [1] = 1 }, last = 50 } }, inv = { bank = { [1] = 3 }, bankAt = 4, bags = { [2] = 1 } },
        records = { lifeInc = 100, maxGold = { v = 1e9, t = 1 }, firstDay = "2020-01-01" } }
    c.zones.Durotar = { secs = 5, gold = 2, items = { [1] = 1 }, last = 60 }
    local bank = c.inv and c.inv.bank
    assert(L:AskOldData() and shown == "Tester>Tester Uno", "pregunta: " .. tostring(shown))
    local pop = StaticPopupDialogs["STONKS_OLD_DATA"]
    pop.OnCancel(nil, nil, "override"); assert(L:AskOldData(), "cerrarla no es decir que no")
    pop.OnCancel(nil, nil, "clicked"); assert(not L:AskOldData() and L:AskOldData(true), "un no se recuerda")
    assert(db.chars["Tester-"], "decir que no no borra nada")
    pop.OnAccept()
    assert(not db.chars["Tester-"] and T.charDB == c and db.chars["Tester Uno-"] == c, "pasados")
    assert(c.days[day].inc.vendor == inc + 10 and c.days["2020-01-01"].inc.ah == 3, "días")
    assert(c.money == money and c.class == "WARRIOR" and c.gold["2020-01-01"] == 7 and c.gold[day] ~= 5, "el oro de ahora no se toca")
    assert(#c.ahlog == sales + 1 and c.ahlog[1].t == 1 and #c.farms == farms + 1, "subasta y sesiones")
    local z = c.zones.Durotar; assert(z.secs == 15 and z.gold == 3 and z.items[1] == 2 and z.last == 60, "zonas")
    assert(c.records.lifeInc == life + 100 and c.records.maxGold.v == 1e9 and c.learned[99], "récords y recetas")
    assert(db.statRecords["Tester Uno-"].bestStreak == 9 and c.inv.bank and (bank == nil or c.inv.bank == bank), "banco")
    assert(not L:ClaimOldData(), "solo una vez")
    StaticPopup_Show = real; T.UI:Show("chars"); T.UI:OpenCharMenu(); T.UI:Show("balance")
end)

-- Nodos según la profesión
try("Nodos sin profesión", function()
    local Nd, s, c, old = T.Nodes, T.settings, T.charDB, profs
    s.mapNodes = true
    fire("SKILL_LINES_CHANGED"); assert(Nd:Shown(), "con minería")
    profs = { 393, 165 }; fire("SKILL_LINES_CHANGED"); assert(not Nd:Shown() and s.mapNodes, "desuello no cuenta; la opción común no cambia")
    T.UI:Show("nodes"); T.UI:RefreshNodes(); Nd:RefreshMinimap(); Nd:RefreshMap()
    Nd:SetMapNodes(true); assert(Nd:Shown() and c.mapNodes, "se puede encender a mano")
    Nd:SetMapNodes(false); assert(not Nd:Shown() and s.mapNodes)
    profs = { 393, 182 }; fire("SKILL_LINES_CHANGED"); assert(Nd:Shown(), "al aprender herboristería se enciende")
    Nd:SetMapNodes(false); assert(not Nd:Shown() and s.mapNodes == false, "apagado a mano, se respeta"); Nd:SetMapNodes(true)
    profs = {}; fire("SKILL_LINES_CHANGED"); assert(not Nd:Shown(), "sin profesiones")
    profs, c.mapNodes = old, nil; fire("SKILL_LINES_CHANGED"); assert(Nd:Shown()); T.UI:Show("balance")
end)

-- Comandos
for _, cmd in ipairs({ "", "ayuda", "qol", "calor", "rutas", "donde hierro", "skin", "skin", "skin carbon", "skin zzz", "skin clasica", "personaje", "nodos", "nodos", "tooltip", "tooltip", "consejos", "auto", "auto", "xyz" }) do
    try("/sf " .. cmd, SlashCmdList.STONKS, cmd)
end
runTimers()

print(("errores: %d"):format(#errors))
for _, e in ipairs(errors) do print("  " .. e) end
local u = {}
for k in pairs(unknown) do u[#u + 1] = k end
table.sort(u)
print("globales sin definir que se consultaron: " .. table.concat(u, ", "))
