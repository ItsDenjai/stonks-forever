-- StonksForever: extras
--   * Lista de la compra de una receta (desde Crafteos).
--   * Abrir todo el correo de un clic.
--   * Panel en Opciones > AddOns del juego.
local _, T = ...
local Tr = T.Tr

local X = {}
T.Extras = X

----------------------------------------------------------------------
-- Lista de la compra
----------------------------------------------------------------------
local shop

-- Precio de compra de un reactivo: lo que cobre un NPC si lo vende, si no el mínimo de la subasta
local function BuyPrice(id)
    local vs = T.Advice and T.Advice:VendorSource(id)
    local _, mn = T.Prices:Get(id)
    if vs and (not mn or vs.price <= mn) then return vs.price, "npc", vs end
    if mn then return mn, "ah" end
    return nil
end

-- Cuántos tiene este personaje (bolsas + banco)
local function Have(id)
    local inv = T.charDB.inv
    if not inv then return 0 end
    return ((inv.bags and inv.bags[id]) or 0) + ((inv.bank and inv.bank[id]) or 0)
end

local function BuildShop()
    local H = T.UI.H
    local f = H.Panel(UIParent, 0.05, 0.05, 0.07, 0.97)
    f:SetSize(470, 330); f:SetPoint("CENTER", 0, 40)
    f:SetFrameStrata("DIALOG"); f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    _G.StonksForeverShoppingList = f
    tinsert(UISpecialFrames, "StonksForeverShoppingList")

    f.title = H.Text(f, "GameFontNormalLarge"); f.title:SetPoint("TOPLEFT", 12, -10); f.title:SetWidth(400)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", 2, 2)
    local tl = H.Text(f, H.FONT); tl:SetPoint("TOPLEFT", 12, -38); tl:SetText(Tr["Cuántas veces:"])
    f.times = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.times:SetSize(44, 20); f.times:SetPoint("LEFT", tl, "RIGHT", 10, 0); f.times:SetAutoFocus(false); f.times:SetNumeric(true)
    f.times:SetScript("OnEnterPressed", function(self) self:ClearFocus(); X:RefreshShop() end)
    f.times:SetScript("OnEditFocusLost", function() X:RefreshShop() end)
    f.times:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.makes = H.Text(f, "GameFontDisableSmall"); f.makes:SetPoint("LEFT", f.times, "RIGHT", 10, 0)

    f.list = H.List(f, {
        { title = Tr["Reactivo"], x = 4, w = 150, icon = true },
        { title = Tr["Necesitas"], x = 156, w = 56, justify = "RIGHT" },
        { title = Tr["Tienes"], x = 214, w = 46, justify = "RIGHT" },
        { title = Tr["Comprar"], x = 262, w = 50, justify = "RIGHT" },
        { title = Tr["Coste"], x = 314, w = 110, justify = "RIGHT" },
    })
    f.list.box:SetPoint("TOPLEFT", 8, -64); f.list.box:SetPoint("BOTTOMRIGHT", -8, 78)
    f.sum = {}
    for i = 1, 3 do
        local l = H.Text(f, H.FONT); l:SetPoint("BOTTOMLEFT", 14, 62 - i * 16)
        local r = H.Text(f, H.FONT, "RIGHT"); r:SetPoint("BOTTOMRIGHT", -14, 62 - i * 16)
        f.sum[i] = { l = l, r = r }
    end
    f.note = H.Text(f, "GameFontDisableSmall"); f.note:SetPoint("BOTTOMLEFT", 14, 8); f.note:SetWidth(440)
    f.note:SetText(Tr["Precio: el del NPC si lo vende más barato, si no el mínimo de la subasta.  Tienes: bolsas + banco de este personaje."])
    f:Hide()
    return f
end

function X:RefreshShop()
    local f = shop
    if not f or not f:IsShown() or not f.recipe then return end
    local r = f.recipe
    local n = math.max(1, tonumber(f.times:GetText()) or 1)
    f.title:SetText(T.ItemName(r.output) .. ((r.yield or 1) ~= 1 and (" x%g"):format(r.yield) or ""))
    f.makes:SetText((Tr["fabricas %g"]):format(n * (r.yield or 1)))
    local rows, buyTotal, missing = {}, 0, false
    for id, q in pairs(r.reagents) do
        local need = q * n
        local have = Have(id)
        local buy = math.max(0, need - have)
        local unit, src = BuyPrice(id)
        local cost = unit and unit * buy or nil
        if buy > 0 and not unit then missing = true end
        if cost then buyTotal = buyTotal + cost end
        rows[#rows + 1] = { itemID = id, need = need, have = have, buy = buy, unit = unit, src = src, cost = cost }
    end
    table.sort(rows, function(a, b) return (a.cost or 0) > (b.cost or 0) end)
    f.list:SetData(rows, function(row, e)
        local _, _, _, icon = T.ItemInfo(e.itemID)
        row.itemID = e.itemID
        row.icon:SetTexture(icon or 134400)
        row.cells[1]:SetText(T.ItemName(e.itemID))
        row.cells[2]:SetText(e.need)
        row.cells[3]:SetText(e.have >= e.need and ("|cff4ce666" .. e.have .. "|r") or e.have)
        row.cells[4]:SetText(e.buy > 0 and e.buy or "|cff4ce666-|r")
        if e.buy == 0 then row.cells[5]:SetText("|cff888888—|r")
        elseif e.cost then row.cells[5]:SetText(T.Money(e.cost) .. (e.src == "npc" and " |cffffd100NPC|r" or ""))
        else row.cells[5]:SetText("|cfff25959" .. Tr["sin precio"] .. "|r") end
    end)
    local out = T.Analysis:RawValue(r.output)
    local value = out and out * (r.yield or 1) * n
    local lines = {
        { Tr["Comprar lo que falta"], T.Money(buyTotal) .. (missing and " |cfff25959+?|r" or "") },
        { Tr["Valor de lo que fabricas"], value and T.Money(value) or "—" },
        { Tr["Beneficio (sobre lo que compras)"], value and T.Money(value - buyTotal, true) or "—" },
    }
    for i, s in ipairs(f.sum) do
        s.l:SetText("|cffaaaaaa" .. lines[i][1] .. "|r"); s.r:SetText(lines[i][2])
    end
end

function X:ShowShopping(recipe)
    if not recipe or not T.UI or not T.UI.H then return end
    shop = shop or BuildShop()
    shop.recipe = recipe
    shop.times:SetText("1")
    shop:Show()
    self:RefreshShop()
end

----------------------------------------------------------------------
-- Abrir todo el correo
----------------------------------------------------------------------
local opening = false
local waiting, waitToken = false, 0
local took, tries, lastSig, refetch = 0, 0, nil, 0
local function FreeSlots() return T.Inventory and T.Inventory:FreeSlots() or 99 end

local function Finish(msg)
    opening, waiting = false, false
    if msg then T:Print(msg) end
    if took > 0 then T:Print((Tr["correo abierto: %d cartas."]):format(took)) end
end

-- Busca la última carta con oro u objetos (sin contra reembolso)
local function NextMail()
    local n = GetInboxNumItems() or 0
    for i = n, 1, -1 do
        local ok, _, _, _, _, money, cod, _, itemCount = pcall(GetInboxHeaderInfo, i)
        if ok and (cod or 0) == 0 and ((money or 0) > 0 or (itemCount or 0) > 0) then
            return i, money or 0, itemCount or 0
        end
    end
end

local Step
-- Espera a que el servidor confirme (MAIL_INBOX_UPDATE / bolsas) o a un tiempo máximo
local function Wait(timeout)
    waiting = true
    waitToken = waitToken + 1
    local tok = waitToken
    C_Timer.After(timeout or 1.5, function()
        if opening and waiting and tok == waitToken then waiting = false; Step() end
    end)
end
function X:_MailEvent()
    if opening and waiting then
        waiting = false
        waitToken = waitToken + 1
        C_Timer.After(0.15, function() if opening and not waiting then Step() end end)
    end
end

Step = function()
    if not opening then return end
    if not (MailFrame and MailFrame:IsShown()) then return Finish() end
    local idx, money, items = NextMail()
    if not idx then
        -- La bandeja muestra 50 cartas como máximo: pedimos más si quedan en el servidor
        local shown, total = GetInboxNumItems()
        if total and shown and total > shown and refetch < 5 and CheckInbox then
            refetch = refetch + 1
            CheckInbox()
            return Wait(3)
        end
        return Finish()
    end
    if items > 0 and money == 0 and (FreeSlots() or 99) == 0 then
        return Finish(Tr["bolsas llenas: paro de abrir el correo."])
    end
    -- Si la misma carta no cambia tras varios intentos, paramos para no quedarnos en bucle
    local sig = idx .. ":" .. money .. ":" .. items .. ":" .. (GetInboxNumItems() or 0)
    if sig == lastSig then
        tries = tries + 1
        if tries >= 4 then return Finish() end
    else
        tries, lastSig = 0, sig
        took = took + 1
    end
    if money > 0 then TakeInboxMoney(idx) else AutoLootMailItem(idx) end
    Wait(1.5)
end

function X:OpenAllMail()
    if opening or not GetInboxNumItems then return end
    opening, waiting = true, false
    took, tries, lastSig, refetch = 0, 0, nil, 0
    Step()
end

local function AddMailButton()
    if X.mailButton or not InboxFrame then return end
    -- Si el cliente ya muestra su propio "Abrir todo", no duplicamos el botón
    local native = _G.OpenAllMail
    if type(native) == "table" and native.IsShown and native:IsShown() then return end
    local b = T.UI.H.Button(InboxFrame, Tr["Abrir todo"], 100, function() X:OpenAllMail() end)
    b:SetPoint("BOTTOM", InboxFrame, "BOTTOM", -10, 100)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(Tr["Abrir todo"])
        GameTooltip:AddLine(Tr["Recoge el oro y los objetos de todas las cartas (salta las de contra reembolso). Las ventas de subasta se apuntan igual."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    X.mailButton = b
end

----------------------------------------------------------------------
-- Panel en Opciones > AddOns
----------------------------------------------------------------------
local function BuildOptions()
    local H = T.UI.H
    local p = CreateFrame("Frame")
    p.name = "Stonks Forever"
    local title = H.Text(p, "GameFontNormalLarge"); title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("|cffffd100Stonks|r |cff40c0ffForever|r  |cff888888v" .. T.version .. "|r")
    local sub = H.Text(p, "GameFontHighlightSmall"); sub:SetPoint("TOPLEFT", 16, -42); sub:SetWidth(560); sub:SetWordWrap(true)
    sub:SetText(Tr["Subasta, oro y farmeo para WoW Forever. Casi todo se configura dentro del panel (/sf); aquí tienes lo principal."])

    local buttons = {
        { Tr["Abrir el panel"], function() T.UI:Show() end },
        { Tr["Nodos y rutas"], function() T.UI:Show("nodes") end },
        { Tr["Calidad de vida"], function() T.UI:Show("qol") end },
        { Tr["Guía"], function() T.UI:ShowGuide() end },
    }
    local prev
    for _, b in ipairs(buttons) do
        local btn = H.Button(p, b[1], 140, b[2])
        if prev then btn:SetPoint("LEFT", prev, "RIGHT", 8, 0) else btn:SetPoint("TOPLEFT", 16, -76) end
        prev = btn
    end

    local checks = {
        { "tooltip", Tr["Información de Stonks en los tooltips"] },
        { "autoScan", Tr["Escanear la subasta automáticamente"] },
        { "bagHighlight", Tr["Resaltar los objetos de las bolsas"] },
        { "mapNodes", Tr["Marcar en el mapa los nodos que recolectas"] },
        { "bagWarn", Tr["Avisar con las bolsas casi llenas"] },
    }
    p.checks = {}
    for i, c in ipairs(checks) do
        local cb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
        cb:SetSize(24, 24); cb:SetPoint("TOPLEFT", 16, -116 - (i - 1) * 28)
        local fs = H.Text(cb, "GameFontHighlight"); fs:SetPoint("LEFT", cb, "RIGHT", 4, 0); fs:SetText(c[2])
        cb:SetScript("OnClick", function(self)
            local on = self:GetChecked() and true or false
            if c[1] == "autoScan" then T.Prices:SetAutoScan(on)
            elseif c[1] == "mapNodes" and T.Nodes then T.Nodes:SetMapNodes(on)
            else
                T.settings[c[1]] = on
                if c[1] == "bagHighlight" and T.BagHighlight then T.BagHighlight:Refresh() end
            end
            T:Fire("QOL_UPDATED")
        end)
        cb.key = c[1]
        p.checks[#p.checks + 1] = cb
    end
    local lang = H.Text(p, "GameFontHighlight"); lang:SetPoint("TOPLEFT", 16, -270); lang:SetText(Tr["Idioma"] .. " / Language")
    local es = H.Button(p, "Español", 90, function() T:SetLanguage("es") end)
    es:SetPoint("TOPLEFT", 16, -290)
    local en = H.Button(p, "English", 90, function() T:SetLanguage("en") end)
    en:SetPoint("LEFT", es, "RIGHT", 8, 0)

    p:SetScript("OnShow", function(self)
        for _, cb in ipairs(self.checks) do 
            if cb.key == "mapNodes" then cb:SetChecked(T.Nodes:Shown())
            else cb:SetChecked(T.settings[cb.key] ~= false and T.settings[cb.key] ~= nil) end
        end
    end)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local cat = Settings.RegisterCanvasLayoutCategory(p, "Stonks Forever")
        Settings.RegisterAddOnCategory(cat)
        X.optionsCategory = cat
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(p)
    end
    X.options = p
end

T:OnInit(function()
    T:On("MAIL_SHOW", function() C_Timer.After(0.2, AddMailButton) end)
    T:On("MAIL_CLOSED", function() if opening then Finish() end end)
    T:On("MAIL_INBOX_UPDATE", function()
        X:_MailEvent()
        if shop and shop:IsShown() then X:RefreshShop() end
    end)
    T:On("BAG_UPDATE_DELAYED", function() X:_MailEvent(); if shop and shop:IsShown() then C_Timer.After(1.2, function() X:RefreshShop() end) end end)
    pcall(BuildOptions)
end)
