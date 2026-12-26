-- StonksForever: sesiones de farmeo que inicias y acabas tú
-- Mientras está en marcha apunta el oro despojado, el botín, lo recolectado
-- y los gastos (reparaciones, compras al vendedor), y el tiempo por zona.
local _, T = ...
local Tr = T.Tr

local F = {}
T.Farm = F

local MAX_HISTORY = 50
local TICK = 15
local RESUME_WINDOW = 180   -- tras un /reload (o reconectar en menos de 3 min) sigue en marcha sola

local function Cur() return T.charDB and T.charDB.farm end

local function Fire() T:Fire("FARM_UPDATED") end

function F:IsActive() return Cur() ~= nil end
function F:IsRunning() local f = Cur(); return f ~= nil and f.runningSince ~= nil end
function F:Current() return Cur() end

function F:Elapsed(f)
    f = f or Cur()
    if not f then return 0 end
    if f.secs then return f.secs end   -- sesión terminada
    return (f.acc or 0) + (f.runningSince and (time() - f.runningSince) or 0)
end

function F:Start()
    if Cur() then return self:Resume() end
    T.charDB.farm = {
        start = time(), acc = 0, runningSince = time(),
        gold = 0, exp = 0, items = {}, gather = {}, zones = {},
        startZone = GetRealZoneText and GetRealZoneText() or nil,
    }
    T:Print(Tr["sesión de farmeo iniciada. ¡A por ello!"])
    Fire()
end

function F:Pause()
    local f = Cur()
    if not f or not f.runningSince then return end
    f.acc = (f.acc or 0) + (time() - f.runningSince)
    f.runningSince = nil
    T:Print(Tr["sesión de farmeo en pausa."])
    Fire()
end

function F:Resume()
    local f = Cur()
    if not f or f.runningSince then return end
    f.runningSince = time()
    T:Print(Tr["sesión de farmeo reanudada."])
    Fire()
end

function F:TogglePause()
    if self:IsRunning() then self:Pause() else self:Resume() end
end

-- Zona en la que más tiempo has pasado
function F:MainZone(f)
    local best, bestS
    for z, s in pairs(f.zones or {}) do
        if not bestS or s > bestS then best, bestS = z, s end
    end
    return best or f.startZone or "?"
end

-- quiet = sin resumen en pantalla (y si no llegó al minuto, no se guarda)
function F:Stop(quiet)
    local f = Cur()
    if not f then return end
    f.secs = self:Elapsed(f)
    f.stop = time()
    f.acc, f.runningSince = nil, nil
    f.zone = self:MainZone(f)
    if quiet and f.secs < 60 then
        T.charDB.farm = nil
        return Fire()
    end
    T.charDB.farms = T.charDB.farms or {}
    table.insert(T.charDB.farms, 1, f)
    while #T.charDB.farms > MAX_HISTORY do table.remove(T.charDB.farms) end
    T.charDB.farm = nil
    local v = self:Value(f)
    T:Print((Tr["sesión de farmeo terminada: %s en %s (%s por hora)."]):format(
        T.Money(v.total, true), T.Duration(f.secs), T.Money(v.perHour or 0, true)))
    Fire()
    if not quiet then T:Fire("FARM_STOPPED", f) end
end

-- Al marcar una ruta se empieza (o se sigue) sola, salvo que no quieras o tengas el contador oculto
function F:OnRoute()
    if T.settings.routeFarm == false or T.settings.farmTrackerHidden or self:IsRunning() then return end
    local new = not Cur()
    self:Start()
    if new then Cur().auto = true end
end

-- La X del contador. Si la sesión la abrió una ruta, se acaba y las rutas ya no la abren más;
-- si la empezaste tú, solo se quita de la pantalla y sigue contando.
function F:Close()
    local f = Cur()
    if not f then return end
    if f.auto then
        T.settings.routeFarm = false
        self:Stop(true)
        T:Print(Tr["las rutas ya no abrirán el contador de farmeo. Puedes volver a activarlo en Nodos y rutas."])
    else
        f.hidden = true
        T:Print(Tr["contador oculto; la sesión sigue en marcha. Para volver a verlo, usa el menú del botón del minimapa."])
        Fire()
    end
end

-- Objetivo de oro por hora (en cobre), o nil
function F:Goal() return T.settings.farmGoal end
function F:SetGoal(copper)
    T.settings.farmGoal = (copper and copper > 0) and math.floor(copper) or nil
    Fire()
end

-- Media de oro por hora de tus sesiones anteriores (de 10 min o más), sin contar "f"
function F:AverageRate(except, zone)
    local sum, secs = 0, 0
    for _, e in ipairs(self:History()) do
        local s = e.farm
        if s ~= except and (s.secs or 0) >= 600 and (not zone or s.zone == zone) then
            local v = self:Value(s)
            sum = sum + v.total
            secs = secs + v.secs
        end
    end
    if secs < 600 then return nil end
    return sum / (secs / 3600)
end

function F:Toggle()
    if self:IsActive() then self:Stop() else self:Start() end
end

-- Valor de una sesión
--   cobrado    = oro despojado + lo vendido de verdad (vendedor o subasta cobrada) - gastos
--   porVender  = lo que vale (a precios de hoy) lo que sacaste y aún no has vendido
--   total      = cobrado + porVender
-- Publicar en la subasta no cuenta como venta: solo cuesta la fianza, que es un gasto.
function F:Value(f)
    local A = T.Analysis
    local sold = f.soldItems or {}
    local loot, gather = 0, 0
    for id, n in pairs(f.items or {}) do
        local left = n - (sold[id] or 0)
        local v = left > 0 and A:RawValue(id)
        if v then loot = loot + v * left end
    end
    for id, n in pairs(f.gather or {}) do
        local left = n - math.max(0, (sold[id] or 0) - ((f.items or {})[id] or 0))
        local v = left > 0 and A:RawValue(id)
        if v then gather = gather + v * left end
    end
    local secs = self:Elapsed(f)
    local cash = (f.gold or 0) + (f.sold or 0) - (f.exp or 0)
    local pending = loot + gather
    local total = cash + pending
    local hours = secs / 3600
    return {
        gold = f.gold or 0, sold = f.sold or 0, exp = f.exp or 0, loot = loot, gather = gather,
        cash = cash, pending = pending, total = total, secs = secs,
        perHour = secs >= 60 and total / hours or nil,
        cashPerHour = secs >= 60 and cash / hours or nil,
    }
end

-- Unidades de un objeto conseguidas en la sesión que aún no se han vendido
local function Unsold(f, itemID)
    local got = ((f.items or {})[itemID] or 0) + ((f.gather or {})[itemID] or 0)
    return got - ((f.soldItems or {})[itemID] or 0)
end

-- Historial de los personajes seleccionados, más reciente primero
function F:History()
    local list = {}
    for key, c in pairs(T.Ledger:SelectedChars()) do
        for _, f in ipairs(c.farms or {}) do
            list[#list + 1] = { farm = f, char = key }
        end
    end
    table.sort(list, function(a, b) return (a.farm.start or 0) > (b.farm.start or 0) end)
    return list
end

-- Borra una sesión concreta del historial
function F:DeleteSession(f)
    for _, c in pairs(T.db.chars) do
        for i, s in ipairs(c.farms or {}) do
            if s == f then table.remove(c.farms, i); Fire(); return true end
        end
    end
    return false
end

function F:DeleteHistory()
    for _, c in pairs(T.Ledger:SelectedChars()) do c.farms = {} end
    Fire()
end

----------------------------------------------------------------------
-- Lo que llega del libro de cuentas (Ledger)
----------------------------------------------------------------------
-- Gastos de la sesión: reparar, comprar al vendedor, fianzas y cancelar subastas
local EXPENSE_CATS = { repair = true, vendorbuy = true, ahdeposit = true, ahcancel = true }

function F:OnMoney(cat, delta)
    local f = Cur()
    if not f or not f.runningSince then return end
    if delta > 0 and cat == "loot" then
        f.gold = (f.gold or 0) + delta
    elseif delta < 0 and EXPENSE_CATS[cat] then
        f.exp = (f.exp or 0) - delta
    else
        return
    end
    Fire()
end

-- Venta real de algo conseguido en la sesión (al vendedor o subasta cobrada).
-- Solo cuenta hasta las unidades que sacaste en la sesión; lo de antes no.
function F:OnItemSold(itemID, count, amount)
    local f = Cur()
    if not f or not itemID or not count or count <= 0 or not amount or amount <= 0 then return end
    local n = math.min(count, Unsold(f, itemID))
    if n <= 0 then return end
    f.soldItems = f.soldItems or {}
    f.soldItems[itemID] = (f.soldItems[itemID] or 0) + n
    f.sold = (f.sold or 0) + amount * n / count
    Fire()
end

function F:OnLoot(itemID, count, kind)
    local f = Cur()
    if not f or not f.runningSince then return end
    local bucket = kind == "gather" and f.gather or f.items
    bucket[itemID] = (bucket[itemID] or 0) + count
    Fire()
end

----------------------------------------------------------------------
-- Tiempo por zona, y seguir tras /reload
----------------------------------------------------------------------
T:OnInit(function()
    T.charDB.farms = T.charDB.farms or {}
    if T.settings.routeFarm == nil then T.settings.routeFarm = true end
    local f = Cur()
    if f and f.loggedOutAt then
        if f.wasRunning and time() - f.loggedOutAt < RESUME_WINDOW then
            f.runningSince = time()
        elseif f.wasRunning then
            C_Timer.After(5, function()
                T:Print(Tr["tienes una sesión de farmeo en pausa. Usa /sf sesiones para seguir o termínala en el panel."])
            end)
        end
        f.loggedOutAt, f.wasRunning = nil, nil
    end

    T:On("PLAYER_LOGOUT", function()
        local cur = Cur()
        if not cur then return end
        cur.wasRunning = cur.runningSince ~= nil
        if cur.runningSince then
            cur.acc = (cur.acc or 0) + (time() - cur.runningSince)
            cur.runningSince = nil
        end
        cur.loggedOutAt = time()
    end)

    C_Timer.NewTicker(TICK, function()
        local cur = Cur()
        if not cur or not cur.runningSince then return end
        local z = GetRealZoneText and GetRealZoneText()
        if z and z ~= "" then cur.zones[z] = (cur.zones[z] or 0) + TICK end
    end)
end)
