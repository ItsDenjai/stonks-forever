-- StonksForever: inventario de toda la cuenta
-- Qué lleva cada personaje en las bolsas y en el banco, para el tooltip
-- ("Den: 20 · Banco: 45") y para el valor total de la cuenta.
--   charDB.inv = { bags = { [id] = n }, bank = { [id] = n }, bagsAt, bankAt }
local _, T = ...
local Tr = T.Tr

local I = {}
T.Inventory = I

local function Inv(c)
    c = c or T.charDB
    c.inv = c.inv or { bags = {}, bank = {} }
    c.inv.bags = c.inv.bags or {}
    c.inv.bank = c.inv.bank or {}
    return c.inv
end

-- Bolsas que lleva encima: 0 (mochila) hasta la última equipada (incluida la de componentes)
local function BagIDs()
    local ids = {}
    for b = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do ids[#ids + 1] = b end
    return ids
end

-- Contenedores del banco del personaje (no el de banda/cuenta). Según el cliente:
-- -1 (banco), -3 (componentes) y las bolsas o pestañas del banco.
local function BankIDs()
    local ids, seen = {}, {}
    local function add(id) if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
    add(BANK_CONTAINER or -1)
    add(REAGENTBANK_CONTAINER or -3)
    if Enum and Enum.BagIndex then
        for name, id in pairs(Enum.BagIndex) do
            if type(name) == "string" and name:find("Bank") and not name:find("Account") then add(id) end
        end
    end
    local first = (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) + 1
    for b = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do add(b) end
    return ids
end

local function Scan(ids)
    local out = {}
    if not C_Container then return out end
    for _, bag in ipairs(ids) do
        local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
        for slot = 1, (ok and n or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then out[info.itemID] = (out[info.itemID] or 0) + (info.stackCount or 1) end
        end
    end
    return out
end

function I:ScanBags()
    local inv = Inv()
    inv.bags = Scan(BagIDs())
    inv.bagsAt = time()
end

local bankOpen = false
function I:ScanBank()
    if not bankOpen then return end
    local inv = Inv()
    local items = Scan(BankIDs())
    -- Al abrir, el banco puede tardar un momento en tener datos: no machacamos con vacío
    if next(items) or not next(inv.bank) then
        inv.bank = items
        inv.bankAt = time()
    end
end

-- Cuántos tiene cada personaje: { { key, bags, bank }, ... } y el total
function I:Counts(itemID)
    local out, total = {}, 0
    for ck, c in pairs(T.db.chars) do
        local inv = c.inv
        local bags = inv and inv.bags and inv.bags[itemID] or 0
        local bank = inv and inv.bank and inv.bank[itemID] or 0
        if bags + bank > 0 then
            out[#out + 1] = { key = ck, bags = bags, bank = bank, me = ck == T.CharKey() }
            total = total + bags + bank
        end
    end
    table.sort(out, function(a, b) return (a.bags + a.bank) > (b.bags + b.bank) end)
    return out, total
end

-- Valor de lo que tiene un personaje (bolsas + banco) a precio de hoy
function I:Value(c)
    local inv = c and c.inv
    if not inv then return 0, false end
    local A, v = T.Analysis, 0
    for _, where in ipairs({ inv.bags or {}, inv.bank or {} }) do
        for id, n in pairs(where) do
            local unit = A:RawValue(id)
            if unit then v = v + unit * n end
        end
    end
    return v, inv.bankAt ~= nil
end

-- Línea para el tooltip
function I:TooltipLines(tt, itemID)
    local list, total = self:Counts(itemID)
    if total == 0 then return end
    local parts = {}
    for _, e in ipairs(list) do
        local name = T.Ledger:CharLabel(e.key)
        local txt = name .. " " .. (e.bags > 0 and e.bags or "")
        if e.bank > 0 then
            txt = txt .. (e.bags > 0 and " + " or "") .. e.bank .. Tr[" banco"]
        end
        parts[#parts + 1] = txt
    end
    tt:AddDoubleLine(Tr["En tu cuenta"], tostring(total), 1, 1, 1, 1, 1, 1)
    tt:AddLine("  " .. table.concat(parts, "  ·  "), 0.6, 0.6, 0.6, true)
end

-- Huecos libres en las bolsas que llevas encima
function I:FreeSlots()
    local free = 0
    if not (C_Container and C_Container.GetContainerNumFreeSlots) then return nil end
    for _, bag in ipairs(BagIDs()) do
        local ok, n, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
        -- Solo bolsas normales (las de profesión no valen para cualquier cosa)
        if ok and n and (family == nil or family == 0) then free = free + n end
    end
    return free
end

local BAG_WARN_AT = 2
local warned = false
local function CheckFull()
    if T.settings.bagWarn == false then return end
    local free = I:FreeSlots()
    if not free then return end
    if free <= BAG_WARN_AT then
        if not warned then
            warned = true
            local msg = free == 0 and Tr["¡Bolsas llenas!"] or (Tr["Bolsas casi llenas: %d huecos libres."]):format(free)
            if UIErrorsFrame then UIErrorsFrame:AddMessage(msg, 1, 0.5, 0.1) end
            if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
            T:Print(msg)
        end
    elseif free > BAG_WARN_AT + 2 then
        warned = false
    end
end

T:OnInit(function()
    Inv()
    if T.settings.bagWarn == nil then T.settings.bagWarn = true end
    C_Timer.After(3, function() I:ScanBags() end)
    local queued = false
    T:On("BAG_UPDATE_DELAYED", function()
        if queued then return end
        queued = true
        C_Timer.After(0.2, function()
            queued = false
            I:ScanBags()
            CheckFull()
            if bankOpen then I:ScanBank() end
            T:Fire("INVENTORY_UPDATED")
        end)
    end)
    local function Open() bankOpen = true; C_Timer.After(0.5, function() I:ScanBank() end) end
    local function Close() I:ScanBank(); bankOpen = false end
    T:On("BANKFRAME_OPENED", Open)
    T:On("BANKFRAME_CLOSED", Close)
    T:On("PLAYERBANKSLOTS_CHANGED", function() if bankOpen then I:ScanBank() end end)
    local PIT = Enum and Enum.PlayerInteractionType
    if PIT and PIT.Banker then
        T:On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(t) if t == PIT.Banker then Open() end end)
        T:On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(t) if t == PIT.Banker then Close() end end)
    end
end)
