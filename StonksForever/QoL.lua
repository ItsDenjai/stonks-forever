-- StonksForever: calidad de vida
-- Al abrir un vendedor: vender la basura (grises), vender los verdes
-- (armas y armaduras poco comunes) y reparar. Todo opcional.
local _, T = ...
local Tr = T.Tr

local Q = {}
T.QoL = Q

local SELL_DELAY = 0.15   -- entre venta y venta (el servidor no traga ráfagas)
local MAX_SELL = 120      -- tope por visita, por si acaso

Q.atMerchant = false

local function S() return T.settings end

-- EllesmereUI (módulo QoL) trae su propia venta de basura y reparación, encendidas
-- por defecto. Si están activas, las dejamos a él para no hacerlo dos veces.
local function AddonLoaded(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) end
    return IsAddOnLoaded and IsAddOnLoaded(name)
end
function Q:EUIHandlesJunk()
    return AddonLoaded("EllesmereUIQoL") and type(EllesmereUIDB) == "table" and EllesmereUIDB.autoSellJunk ~= false
end
function Q:EUIHandlesRepair()
    return AddonLoaded("EllesmereUIQoL") and type(EllesmereUIDB) == "table" and EllesmereUIDB.autoRepair ~= false
end

-- Objetos de los conjuntos de equipo: nunca se venden
local function EquipSetItems()
    local set = {}
    local ES = C_EquipmentSet
    if ES and ES.GetEquipmentSetIDs and ES.GetItemIDs then
        for _, sid in ipairs(ES.GetEquipmentSetIDs() or {}) do
            for _, id in pairs(ES.GetItemIDs(sid) or {}) do
                if type(id) == "number" and id > 0 then set[id] = true end
            end
        end
    end
    return set
end

local function IsGear(itemID)
    local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(itemID)
    return classID == 2 or classID == 4
end

-- ¿Por qué se vendería este objeto? "junk", "green" o nil
local function Reason(info, keep)
    if not info or not info.itemID or info.isLocked or info.hasNoValue then return nil end
    local _, _, _, _, sellPrice = T.ItemInfo(info.itemID)
    if not sellPrice or sellPrice <= 0 then return nil end
    if keep[info.itemID] then return nil end
    local q = info.quality
    if q == 0 and S().sellJunk and not Q:EUIHandlesJunk() then return "junk" end
    if q == 2 and S().sellGreens and IsGear(info.itemID) then
        -- Si eres encantador y renta más desencantarlo, no se vende
        local ev = T.Analysis:Evaluate(info.itemID)
        if ev and ev.deRec then return nil end
        -- Lo que no está ligado puede valer más en la subasta: lo respetamos
        if S().greensOnlyVendor and not info.isBound then
            local kind = T.Analysis.RecKind and T.Analysis:RecKind(info.itemID)
            if kind ~= "vendor" then return nil end
            -- La recomendación sigue al precio de ahora mismo; para vender solo pedimos además
            -- que tampoco compensara a su precio habitual (puede ser una subasta trampa)
            local p = T.Prices:Book().prices[info.itemID]
            local normal = p and T.Market and T.Market:NormalPrice(p)
            if normal and normal * (1 - T.Prices:Cut()) >= sellPrice * (1 + (S().vendorMargin or 0.15)) then return nil end
        end
        return "green"
    end
    return nil
end

-- Lista de lo que se vendería ahora: { bag, slot, itemID, count, value, reason }
function Q:Candidates()
    local list, keep = {}, EquipSetItems()
    local numBags = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, numBags do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local why = Reason(info, keep)
            if why then
                local _, _, _, _, sellPrice = T.ItemInfo(info.itemID)
                local n = info.stackCount or 1
                list[#list + 1] = { bag = bag, slot = slot, itemID = info.itemID, count = n,
                                    value = sellPrice * n, reason = why }
            end
        end
    end
    table.sort(list, function(a, b) return a.value > b.value end)
    return list
end

local selling = false
function Q:SellNow(silent)
    if selling then return end
    if not self.atMerchant then
        if not silent then T:Print(Tr["abre un vendedor para vender."]) end
        return
    end
    local list = self:Candidates()
    if #list == 0 then
        if not silent then T:Print(Tr["no hay nada que vender."]) end
        Q:Repair()
        return
    end
    selling = true
    local i, sold, total = 0, 0, 0
    local function step()
        i = i + 1
        local e = list[i]
        if not e or i > MAX_SELL or not Q.atMerchant then
            selling = false
            if sold > 0 then
                T:Print((Tr["vendidos %d objetos por %s."]):format(sold, T.Money(total)))
            end
            T:Fire("QOL_UPDATED")
            Q:Repair()
            return
        end
        -- Comprobamos que en ese hueco sigue el mismo objeto
        local info = C_Container.GetContainerItemInfo(e.bag, e.slot)
        if info and info.itemID == e.itemID and not info.isLocked then
            C_Container.UseContainerItem(e.bag, e.slot)
            sold = sold + 1
            total = total + e.value
        end
        C_Timer.After(SELL_DELAY, step)
    end
    step()
end

function Q:Repair()
    if not S().autoRepair or not self.atMerchant or self:EUIHandlesRepair() then return end
    if not (CanMerchantRepair and CanMerchantRepair()) then return end
    local cost, can = GetRepairAllCost()
    if not cost or cost <= 0 or can == false then return end
    if S().repairGuild and CanGuildBankRepair and CanGuildBankRepair() then
        local funds = GetGuildBankWithdrawMoney and GetGuildBankWithdrawMoney() or 0
        local bank = GetGuildBankMoney and GetGuildBankMoney() or 0
        if funds == -1 then funds = bank end
        if funds >= cost and bank >= cost then
            RepairAllItems(true)
            T:Print((Tr["reparado todo por %s (banco de la hermandad)."]):format(T.Money(cost)))
            return
        end
    end
    if GetMoney() >= cost then
        RepairAllItems()
        T:Print((Tr["reparado todo por %s."]):format(T.Money(cost)))
    else
        T:Print((Tr["no tienes oro para reparar (%s)."]):format(T.Money(cost)))
    end
end

local function OnMerchant()
    if Q.atMerchant then return end
    Q.atMerchant = true
    T:Fire("QOL_UPDATED")
    -- Un momento para que el juego tenga la ventana lista
    C_Timer.After(0.3, function()
        if not Q.atMerchant then return end
        if S().sellJunk or S().sellGreens then Q:SellNow(true) else Q:Repair() end
    end)
end

local function OnMerchantClosed()
    Q.atMerchant = false
    T:Fire("QOL_UPDATED")
end

T:OnInit(function()
    local s = S()
    if s.sellJunk == nil then s.sellJunk = false end
    if s.sellGreens == nil then s.sellGreens = false end
    if s.greensOnlyVendor == nil then s.greensOnlyVendor = true end
    if s.autoRepair == nil then s.autoRepair = false end
    if s.repairGuild == nil then s.repairGuild = true end
    T:On("MERCHANT_SHOW", OnMerchant)
    T:On("MERCHANT_CLOSED", OnMerchantClosed)
    if Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Merchant then
        local m = Enum.PlayerInteractionType.Merchant
        T:On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(t) if t == m then OnMerchant() end end)
        T:On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(t) if t == m then OnMerchantClosed() end end)
    end
    T:On("BAG_UPDATE_DELAYED", function() T:Fire("QOL_UPDATED") end)
end)
