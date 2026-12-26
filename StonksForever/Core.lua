-- StonksForever: núcleo (eventos, base de datos, utilidades, comandos)
local ADDON, T = ...
local Tr = T.Tr
_G.StonksForever = T

T.name = ADDON
T.version = "0.3.30"

----------------------------------------------------------------------
-- Eventos
----------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}

function T:On(event, fn)
    if not handlers[event] then
        -- Algunos eventos no existen en todas las versiones del cliente
        local ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
        if not ok then return false end
        handlers[event] = {}
    end
    table.insert(handlers[event], fn)
    return true
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then geterrorhandler()(err) end
    end
end)

-- Eventos de unidad solo para las unidades indicadas (RegisterUnitEvent):
-- UNIT_SPELLCAST_* llega por cada lanzamiento de todo el mundo; así solo nos llegan los nuestros
function T:OnUnit(event, unit, fn)
    local f = CreateFrame("Frame")
    local ok = pcall(f.RegisterUnitEvent, f, event, unit)
    if not ok then return self:On(event, fn) end
    f:SetScript("OnEvent", function(_, _, ...)
        local okc, err = pcall(fn, ...)
        if not okc then geterrorhandler()(err) end
    end)
    return true
end

-- Callbacks internos (p.ej. "PRICES_UPDATED", "LEDGER_UPDATED")
local callbacks = {}
function T:Listen(msg, fn)
    callbacks[msg] = callbacks[msg] or {}
    table.insert(callbacks[msg], fn)
end
function T:Fire(msg, ...)
    local list = callbacks[msg]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then geterrorhandler()(err) end
    end
end

-- Módulos que se inicializan cuando la base de datos ya está cargada
T.initQueue = {}
function T:OnInit(fn) table.insert(self.initQueue, fn) end

----------------------------------------------------------------------
-- Base de datos
----------------------------------------------------------------------
local defaults = {
    settings = {
        ahCut = 0.05,        -- comisión de la casa de subastas
        neutralCut = 0.15,   -- comisión de la subasta neutral (goblins)
        marketPct = 0.15,    -- % más barato del volumen usado para el valor de mercado
        histDays = 14,       -- días de historial de precios
        depth = 2,           -- profundidad de cadenas de crafteo (mena -> barra -> aleación)
        minGain = 0.03,      -- ganancia mínima (3 %) para recomendar craftear
        vendorMargin = 0.15, -- la subasta debe dar un 15 % más que el vendedor para que compense
        tooltip = true,
        autoScan = true,     -- escanear solo al abrir la subasta y cada vez que pase el cooldown
        minimap = { angle = 215, hide = false },
    },
    realms = {},
    chars = {},
    customRecipes = {},
}

local function CopyDefaults(src, dst)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

function T.RealmKey()
    return (GetRealmName() or "?") .. "-" .. (UnitFactionGroup("player") or "?")
end

-- En Forever los personajes llevan apellido y el nombre solo se puede repetir: UnitName lo da
-- como segundo valor. La clave es "Nombre Apellido-Reino" y no cambia en toda la sesión.
local charKey
function T.CharKey()
    if charKey then return charKey end
    local name, surname = (UnitNameUnmodified or UnitName)("player")
    name = name or "?"
    if type(surname) == "string" and not T.IsSecret(surname) and surname ~= "" then name = name .. " " .. surname end
    return name .. "-" .. (GetRealmName() or "?")
end

-- La clave de antes de la 0.3.30, solo con el nombre
function T.OldCharKey()
    return ((UnitNameUnmodified or UnitName)("player") or "?") .. "-" .. (GetRealmName() or "?")
end

local function InitDB()
    StonksForeverDB = StonksForeverDB or {}
    CopyDefaults(defaults, StonksForeverDB)
    T.db = StonksForeverDB
    T.settings = StonksForeverDB.settings

    local rk = T.RealmKey()
    StonksForeverDB.realms[rk] = StonksForeverDB.realms[rk] or {}
    T.realmDB = StonksForeverDB.realms[rk]
    CopyDefaults({ prices = {}, lastFullScan = 0, scanCount = 0 }, T.realmDB)

    charKey = T.CharKey()
    local ck = charKey
    StonksForeverDB.chars[ck] = StonksForeverDB.chars[ck] or {}
    T.charDB = StonksForeverDB.chars[ck]
    CopyDefaults({ days = {}, learned = {}, money = 0, class = "", ahlog = {}, gathered = {}, looted = {}, zones = {} }, T.charDB)
    local _, class = UnitClass("player")
    T.charDB.class = class or ""
    T.charDB.level = UnitLevel("player")
    T.charDB.lastSeen = time()

    -- Al entrar con otro personaje, el selector pasa a ese personaje
    -- (si tenías elegido "Todos", se queda en Todos)
    local f = T.settings.charFilter
    if f and f ~= ck then T.settings.charFilter = ck end
end

T:On("PLAYER_LEVEL_UP", function(level) if T.charDB then T.charDB.level = level end end)
-- El oro NO se guarda aquí: al cerrar sesión GetMoney() devuelve 0. Ya se guarda en cada cambio (Ledger).
T:On("PLAYER_LOGOUT", function() if T.charDB then T.charDB.lastSeen = time() end end)

T:On("PLAYER_LOGIN", function()
    InitDB()
    for _, fn in ipairs(T.initQueue) do
        local ok, err = pcall(fn)
        if not ok then geterrorhandler()(err) end
    end
    T:Print(Tr["cargado. Escribe |cffffd100/sf|r para abrir el panel."])
end)

----------------------------------------------------------------------
-- Utilidades
----------------------------------------------------------------------
function T:Print(...)
    print(Tr["|cffffd100Stonks Forever|r:"], ...)
end

function T.IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) or false
end

function T.Today()
    return date("%Y-%m-%d")
end

function T.DayNumber(t)
    return math.floor((t or time()) / 86400)
end

local GetItemInfoFn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local RequestItem = C_Item and C_Item.RequestLoadItemDataByID

-- Objetos cuyos datos (nombre, precio de vendedor) aún no ha mandado el servidor.
-- itemMisses sube con cada consulta sin datos: sirve para saber si un cálculo quedó a medias.
T.missingItems, T.itemMisses = {}, 0
function T.ItemReady(itemID) return GetItemInfoFn(itemID) ~= nil end

-- Devuelve name, link, quality, icon, sellPrice (puede ser nil si no está en caché)
function T.ItemInfo(itemID)
    if not itemID then return nil end
    local name, link, quality, _, _, _, _, _, _, icon, sellPrice = GetItemInfoFn(itemID)
    if not name then
        T.missingItems[itemID] = true
        T.itemMisses = T.itemMisses + 1
        if RequestItem then RequestItem(itemID) end
    end
    if not icon and C_Item and C_Item.GetItemIconByID then
        icon = C_Item.GetItemIconByID(itemID)
    end
    return name, link, quality, icon, sellPrice
end

function T.ItemName(itemID)
    local name, _, quality = T.ItemInfo(itemID)
    if not name then return Tr["objeto:"] .. tostring(itemID) end
    local c = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
    if c and c.hex then return c.hex .. name .. "|r" end
    return name
end

function T.ItemIDFromLink(link)
    if type(link) ~= "string" then return nil end
    return tonumber(link:match("item:(%d+)"))
end

local CoinString = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or GetCoinTextureString

-- Formatea cobre como oro/plata/cobre con iconos. Admite negativos.
function T.Money(amount, colorize)
    if not amount then return Tr["|cff888888—|r"] end
    amount = math.floor(amount + 0.5)
    local neg = amount < 0
    local s = CoinString(math.abs(amount))
    if neg then s = "-" .. s end
    if colorize then
        if amount > 0 then s = "|cff40ff40+" .. s .. "|r"
        elseif amount < 0 then s = "|cffff4040" .. s .. "|r" end
    end
    return s
end

-- "1 h 05 min" / "12 min" / "45 s"
function T.Duration(secs)
    secs = math.floor(secs or 0)
    local h, m = math.floor(secs / 3600), math.floor((secs % 3600) / 60)
    if h > 0 then return ("%d h %02d min"):format(h, m) end
    if m > 0 then return ("%d min"):format(m) end
    return ("%d s"):format(secs)
end

-- "1:05:09" para el cronómetro
function T.Clock(secs)
    secs = math.floor(secs or 0)
    return ("%d:%02d:%02d"):format(math.floor(secs / 3600), math.floor((secs % 3600) / 60), secs % 60)
end

function T.Ago(t)
    if not t or t == 0 then return Tr["nunca"] end
    local d = time() - t
    if d < 60 then return (Tr["hace %d s"]):format(d) end
    if d < 3600 then return (Tr["hace %d min"]):format(math.floor(d / 60)) end
    if d < 86400 then return (Tr["hace %d h"]):format(math.floor(d / 3600)) end
    return (Tr["hace %d días"]):format(math.floor(d / 86400))
end

----------------------------------------------------------------------
-- Comandos
----------------------------------------------------------------------
SLASH_STONKS1 = "/stonks"
SLASH_STONKS2 = "/sf"
SlashCmdList.STONKS = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "" then
        if T.UI then T.UI:Toggle() end
    elseif msg == "scan" or msg == "escanear" then
        T.Prices:StartScan()
    elseif msg == "bolsas" or msg == "bags" then
        if T.UI then T.UI:Show("loot", "bags") end
    elseif msg == "sesiones" or msg == "sesion" or msg == "farmeo" or msg == "farm" then
        if T.Farm then T.Farm:Toggle() end
    elseif msg == "sesiones pausa" or msg == "sesion pausa" or msg == "farmeo pausa" or msg == "farm pause" then
        if T.Farm then T.Farm:TogglePause() end
    elseif msg == "consejos" or msg == "tips" then
        if T.UI then T.UI:Show("tips") end
    elseif msg == "calor" or msg == "heat" or msg == "heatmap" then
        if T.UI then T.UI:Show("heat") end
    elseif msg == "chollos" or msg == "deals" then
        if T.UI then T.UI:Show("deals") end
    elseif msg == "crafteos" or msg == "conversiones" or msg == "craft" then
        if T.UI then T.UI:Show("craft") end
    elseif msg == "reset sesion" or msg == "reset session" then
        T.Ledger:ResetSession()
        T:Print(Tr["sesión reiniciada."])
    elseif msg == "minimapa" or msg == "minimap" then
        T.settings.minimap.hide = not T.settings.minimap.hide
        if T.UI then T.UI:UpdateMinimap() end
        T:Fire("QOL_UPDATED")
    elseif msg == "auto" then
        T.Prices:SetAutoScan(not T.settings.autoScan)
    elseif msg:match("^idioma") or msg:match("^lang") then
        local lang = msg:match("%s(%a+)$")
        if lang == "es" or lang == "en" or lang == "auto" then
            T:SetLanguage(lang)
        else
            print(Tr["  /sf idioma es | en | auto"])
        end
    elseif msg == "ayuda" or msg == "help" or msg == "guia" or msg == "guide" then
        if T.UI then T.UI:ShowGuide() end
    elseif msg == "vida" or msg == "qol" or msg == "calidad" then
        T.UI:Show("qol")
    elseif msg == "ruta" or msg == "route" then
        local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        if map and T.Route then T.Route:Toggle(map) end
    elseif msg:match("^donde%s+%S") or msg:match("^where%s+%S") then
        T.UI:Show("nodes")
        T.UI:NodeSearchText(msg:match("^%a+%s+(.+)$"))
        T.UI:RefreshNodes()
    elseif msg == "skin" or msg == "skins" then
        T.UI:ToggleSkins()
    elseif msg:match("^skin%s+%S") then
        local key = T.Skin:Find(msg:match("^skin%s+(.+)$"))
        if key then T.Skin:Set(key)
        else
            local names = {}
            for i, s in ipairs(T.Skin.LIST) do names[i] = Tr[s.name] end
            T:Print(Tr["skins: "] .. table.concat(names, ", "))
        end
    elseif msg == "personaje" or msg == "character" then
        if not T.Ledger:AskOldData(true) then T:Print(Tr["no hay datos antiguos que asignar a este personaje."]) end
    elseif msg == "rutas" or msg == "routes" then
        T.UI:Show("nodes")
    elseif msg == "nodos" or msg == "nodes" then
        T.Nodes:SetMapNodes(not T.settings.mapNodes)
        T:Print(Tr["nodos en el mapa: "] .. (T.settings.mapNodes and ("|cff40ff40" .. Tr["activado"] .. "|r") or ("|cffff4040" .. Tr["desactivado"] .. "|r")))
    elseif msg == "nodos minimapa" or msg == "nodes minimap" then
        T.settings.minimapNodes = not (T.settings.minimapNodes ~= false)
        T.Nodes:RefreshMinimap()
        T:Fire("QOL_UPDATED")
        T:Print(Tr["nodos en el minimapa: "] .. (T.settings.minimapNodes and ("|cff40ff40" .. Tr["activado"] .. "|r") or ("|cffff4040" .. Tr["desactivado"] .. "|r")))
    elseif msg == "nodos borrar" or msg == "nodes clear" then
        T.Nodes:Clear()
        T:Print(Tr["nodos del mapa borrados."])
    elseif msg == "resaltar" or msg == "highlight" then
        T.BagHighlight:Toggle()
    elseif msg == "tooltip" then
        T.settings.tooltip = not T.settings.tooltip
        T:Print("tooltip " .. (T.settings.tooltip and Tr["activado"] or Tr["desactivado"]))
    else
        local id = T.ItemIDFromLink(msg) or tonumber(msg)
        if id then
            if T.Market and T.UI and T.UI.H then T.Market:ShowItem(id) else T.Analysis:PrintReport(id) end
        else
            T:Print(Tr["comandos:"])
            print(Tr["  /sf  - abrir/cerrar panel"])
            print(Tr["  /sf ayuda  - guía de uso del addon"])
            print(Tr["  /sf scan  - escanear la subasta (con la casa de subastas abierta)"])
            print(Tr["  /sf bolsas  - analizar lo que llevas en las bolsas"])
            print(Tr["  /sf resaltar  - colorear los objetos de las bolsas según la recomendación"])
            print(Tr["  /sf qol  - calidad de vida: vender basura y verdes, reparar, saqueo rápido"])
            print(Tr["  /sf nodos  - mostrar u ocultar en el mapa los nodos recolectados (/sf nodos borrar)"])
            print(Tr["  /sf donde <mineral o planta>  - en qué zonas sale más"])
            print(Tr["  /sf skin  - cambiar el aspecto de las ventanas"])
            print(Tr["  /sf personaje  - asignar a este personaje los datos guardados sin apellido"])
            print(Tr["  /sf rutas  - abrir la sección Nodos y rutas"])
            print(Tr["  /sf ruta  - hacer o quitar la ruta por tus nodos de la zona"])
            print(Tr["  /sf crafteos  - ver qué crafteos dan beneficio"])
            print(Tr["  /sf consejos  - qué te renta farmear"])
            print(Tr["  /sf calor  - mapa de calor: a qué horas está más barato cada objeto"])
            print(Tr["  /sf chollos  - chollos del último escaneo y objetos que sigues"])
            print(Tr["  /sf sesiones  - empezar o terminar una sesión de farmeo (pausa: /sf sesiones pausa)"])
            print(Tr["  /sf <enlace de objeto>  - precio, gráfica de 14 días y seguimiento de un objeto"])
            print(Tr["  /sf auto  - activar/desactivar el escaneo automático"])
            print(Tr["  /sf reset sesion | minimapa | tooltip"])
            print(Tr["  /sf idioma es | en | auto"])
        end
    end
end
