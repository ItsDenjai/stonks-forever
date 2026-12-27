-- StonksForever: panel principal (menú lateral y sus secciones), botón de escaneo y minimapa
local _, T = ...
local Tr = T.Tr

local UI = {}
T.UI = UI

local W, H = 780, 520
UI.ICON = "Interface\\AddOns\\StonksForever\\Media\\icon"
local FONT = "GameFontHighlightSmall"

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function Text(parent, template, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or FONT)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    if template and template:find("^GameFontNormal") then T.Skin:Title(fs) end
    return fs
end

-- Si el texto no cabe en max, le baja un poco la letra (hay interfaces con fuentes más anchas)
local function Fit(fs, max)
    local w = fs:GetStringWidth()
    local font, size, flags = fs:GetFont()
    if font and type(size) == "number" and w and w > max then
        fs:SetFont(font, math.max(8, size * max / w), flags)
    end
    return fs
end

-- Los colores son los de la skin Clásica; las demás ponen los suyos según el tipo ("win", "inset" o "card")
local function Panel(parent, r, g, b, a, kind)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    return T.Skin:Panel(f, kind or parent == UIParent and "win" or "inset", { r, g, b, a })
end

local function Button(parent, label, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 90, 22)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    T.Skin:Button(b)
    return b
end

-- Barra de progreso del escaneo. Avanza suave hacia el valor real;
-- si aún no se sabe cuánto falta, un bloque va y viene.
local scanBars = {}
local function ProgressBar(parent, width, height)
    local bar = CreateFrame("StatusBar", nil, parent, "BackdropTemplate")
    bar:SetSize(width, height or 16)
    bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    bar:SetBackdropColor(0, 0, 0, 0.7)
    T.Skin:Border(bar, "sep")
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(T.Skin:Bar())
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar.text = Text(bar, FONT, "CENTER")
    bar.text:SetPoint("CENTER")
    bar.shown = 0
    bar:SetScript("OnUpdate", function(self, elapsed)
        local P = T.Prices
        if not P.scanning then self:Hide(); return end
        local f = P:Fraction()
        if f then
            self.shown = self.shown + (f - self.shown) * math.min(1, elapsed * 6)
            self:SetValue(self.shown)
            self:SetStatusBarColor(T.Skin:Bar())
        else
            -- Sin dato: barra que respira mientras esperamos al servidor
            self.t = (self.t or 0) + elapsed
            self.shown = 0
            self:SetValue(1)
            local r, g, b = T.Skin:Bar()
            self:SetStatusBarColor(r, g, b, 0.25 + 0.2 * math.sin(self.t * 4))
        end
        self.text:SetText(UI.ScanText())
    end)
    bar:Hide()
    scanBars[#scanBars + 1] = bar
    return bar
end

local function UpdateScanBars()
    for _, bar in ipairs(scanBars) do
        if T.Prices.scanning then
            if not bar:IsShown() then bar.shown = 0; bar:Show() end
            if bar.onShow then bar.onShow(true) end
        else
            bar:Hide()
            if bar.onShow then bar.onShow(false) end
        end
    end
end

-- Casilla "Escaneo automático" (sincronizada en todos los sitios donde aparece)
local autoChecks = {}
local function AutoCheck(parent)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    local label = cb.Text or cb.text or Text(cb, FONT)
    if not cb.Text and not cb.text then label:SetPoint("LEFT", cb, "RIGHT", 2, 0) end
    label:SetText("Auto")
    cb:SetScript("OnClick", function(self) T.Prices:SetAutoScan(self:GetChecked()) end)
    cb:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(Tr["Escaneo automático"])
        GameTooltip:AddLine(Tr["Escanea al abrir la casa de subastas y repite cada vez que el servidor lo permita (15 min)."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    cb:SetChecked(T.settings and T.settings.autoScan)
    T.Skin:Check(cb)
    autoChecks[#autoChecks + 1] = cb
    return cb
end
T:Listen("AUTOSCAN_CHANGED", function(on)
    for _, cb in ipairs(autoChecks) do cb:SetChecked(on) end
end)

-- Grupo de botones excluyentes (pestañas / periodos)
local function ButtonGroup(parent, items, width, onSelect)
    local group = { buttons = {} }
    local prev
    for _, it in ipairs(items) do
        local b = Button(parent, Tr[it[2]], width, function() group:Select(it[1]); onSelect(it[1]) end)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) end
        b.key = it[1]
        group.buttons[#group.buttons + 1] = b
        prev = b
    end
    function group:Select(key)
        self.selected = key
        for _, b in ipairs(self.buttons) do
            T.Skin:Select(b, b.key == key)
        end
    end
    group.first = group.buttons[1]
    return group
end

-- Lista con scroll y columnas
local function List(parent, columns, rowH)
    rowH = rowH or 22
    local box = Panel(parent, 0.03, 0.03, 0.05, 0.9)
    local header = CreateFrame("Frame", nil, box)
    header:SetPoint("TOPLEFT", 4, -4); header:SetPoint("TOPRIGHT", -26, -4); header:SetHeight(18)
    for _, c in ipairs(columns) do
        local fs = Text(header, "GameFontNormalSmall", c.justify)
        fs:SetPoint("LEFT", c.x, 0); fs:SetWidth(c.w); fs:SetText(c.title)
    end

    local sf = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 4, -24); sf:SetPoint("BOTTOMRIGHT", -26, 4)
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(1, 1)
    sf:SetScrollChild(content)
    sf:SetScript("OnSizeChanged", function(self, w) content:SetWidth(w) end)

    local list = { box = box, rows = {}, columns = columns }

    local function GetRow(i)
        local row = list.rows[i]
        if row then return row end
        row = CreateFrame("Button", nil, content)
        row:SetHeight(rowH)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * rowH); row:SetPoint("RIGHT", content, "RIGHT")
        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(); bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.03 or 0)
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(); T.Skin:Tint(hl, 0.08)
        row.cells = {}
        for ci, c in ipairs(columns) do
            local x = c.x
            if c.icon then
                local ic = row:CreateTexture(nil, "ARTWORK")
                ic:SetSize(rowH - 4, rowH - 4); ic:SetPoint("LEFT", x, 0)
                ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.icon = ic
                x = x + rowH
            end
            local fs = Text(row, FONT, c.justify)
            fs:SetPoint("LEFT", x, 0); fs:SetWidth(c.w - (c.icon and rowH or 0))
            row.cells[ci] = fs
        end
        row:SetScript("OnEnter", function(self)
            if self.itemID then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetItemByID(self.itemID)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnClick", function(self)
            if self.itemID and IsModifiedClick("CHATLINK") then
                local _, link = T.ItemInfo(self.itemID)
                if link then ChatEdit_InsertLink(link) end
            elseif self.itemID and list.onClick then
                list.onClick(self.itemID)
            elseif self.itemID and T.Market then
                -- Clic normal: precio, gráfica de 14 días y seguimiento
                T.Market:ShowItem(self.itemID)
            end
        end)
        list.rows[i] = row
        return row
    end

    -- fill(row, item) debe rellenar row.cells, row.icon y row.itemID
    function list:SetData(data, fill)
        for i, item in ipairs(data) do
            local row = GetRow(i)
            row.itemID = nil
            fill(row, item)
            row:Show()
        end
        for i = #data + 1, #self.rows do self.rows[i]:Hide() end
        content:SetHeight(math.max(1, #data * rowH))
    end
    return list
end

----------------------------------------------------------------------
-- Selector de personaje (todos o uno): afecta a Balance y Botín
----------------------------------------------------------------------
local picker

local function ClassName(key, class)
    local label = T.Ledger:CharLabel(key)
    local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if cc and key then return ("|c%s%s|r"):format(cc.colorStr or "ffffffff", label) end
    return label
end

function UI:UpdateCharPicker()
    if not picker then return end
    local f = T.Ledger:GetFilter()
    local c = f and T.db.chars[f]
    local label = f and ClassName(f, c and c.class) or Tr["Todos los personajes"]
    picker.btn:SetText(label)
end

function UI:BuildCharPicker(parent, anchor)
    picker = {}
    local btn = Button(parent, "", 150, function()
        if picker.menu:IsShown() then picker.menu:Hide() else UI:OpenCharMenu() end
    end)
    btn:SetPoint("RIGHT", anchor, "LEFT", -10, 0)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(Tr["Personaje"])
        GameTooltip:AddLine(Tr["Elige de qué personaje ver el balance, el botín y las bolsas, o todos juntos."], 1, 1, 1, true)
        GameTooltip:AddLine(Tr["Los demás personajes se actualizan al cerrar sesión con ellos."], 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    picker.btn = btn

    local menu = Panel(parent, 0.06, 0.06, 0.08, 0.98, "win")
    menu:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 0, -2)
    menu:SetWidth(310)
    menu:SetFrameStrata("DIALOG")
    menu:EnableMouse(true)
    menu:Hide()
    menu.rows = {}
    picker.menu = menu
    parent:HookScript("OnHide", function() menu:Hide() end)
    UI:UpdateCharPicker()
end

function UI:OpenCharMenu()
    local menu = picker.menu
    local entries = { { key = nil } }
    local all = 0
    local list = T.Ledger:CharList()
    for _, c in ipairs(list) do
        if c.key == T.CharKey() then c.money = GetMoney() end
        all = all + c.money
        entries[#entries + 1] = c
    end
    entries[1].money = all

    local sel = T.Ledger:GetFilter()
    local rowH = 20
    for i, e in ipairs(entries) do
        local row = menu.rows[i]
        if not row then
            row = CreateFrame("Button", nil, menu)
            row:SetHeight(rowH)
            row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * rowH); row:SetPoint("RIGHT", -4, 0)
            local hl = row:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints(); T.Skin:Tint(hl, 0.12)
            row.check = Text(row, FONT); row.check:SetPoint("LEFT", 4, 0)
            row.name = Text(row, FONT); row.name:SetPoint("LEFT", 18, 0); row.name:SetWidth(180)
            row.money = Text(row, FONT, "RIGHT"); row.money:SetPoint("RIGHT", -4, 0); row.money:SetWidth(100)
            row:SetScript("OnClick", function(self)
                menu:Hide()
                T.Ledger:SetFilter(self.key)
                UI:UpdateCharPicker()
                UI:Refresh()
            end)
            menu.rows[i] = row
        end
        row.key = e.key
        row.check:SetText(e.key == sel and Tr["|cffffd100>|r"] or "")
        row.name:SetText(e.key and ClassName(e.key, e.class) or Tr["|cffffd100Todos tus personajes|r"])
        row.money:SetText(T.Money(e.money))
        row:Show()
    end
    for i = #entries + 1, #menu.rows do menu.rows[i]:Hide() end
    menu:SetHeight(8 + #entries * rowH)
    menu:Show()
end

----------------------------------------------------------------------
-- Menú lateral: cada sección cambia todo el contenido del panel
----------------------------------------------------------------------
local SB = 164   -- ancho del menú lateral
local SECTIONS = {
    { "balance", "Balance",      "Interface\\Icons\\INV_Misc_Coin_02" },
    { "loot",    "Botín y bolsas", "Interface\\Icons\\INV_Misc_Bag_10" },
    { "farm",    "Sesiones",     "Interface\\Icons\\INV_Misc_PocketWatch_01" },
    { "nodes",   "Nodos y rutas", "Interface\\Icons\\INV_Misc_Map_01" },
    { "craft",   "Crafteos",     "Interface\\Icons\\Trade_BlackSmithing" },
    { "ah",      "Ventas AH",    "Interface\\Icons\\INV_Misc_Note_02" },
    { "tips",    "Consejos",     "Interface\\Icons\\INV_Misc_Book_09" },
    { "deals",   "Chollos",      "Interface\\Icons\\INV_Misc_Coin_01" },
    { "heat",    "Mapa de calor", "Interface\\Icons\\Spell_Fire_Fire" },
    { "stats",   "Estadísticas", "Interface\\Icons\\INV_Misc_Spyglass_03" },
    { "qol",     "Calidad de vida", "Interface\\Icons\\Trade_Engineering" },
    -- bottom = abajo del todo, separado del resto por una línea
    { "chars",   "Cuenta",       "Interface\\Icons\\INV_Misc_GroupNeedMore", bottom = true },
}

local function Sidebar(parent, onSelect)
    local bar = Panel(parent, 0.03, 0.03, 0.045, 0.95)
    bar:SetPoint("TOPLEFT", 8, -42); bar:SetPoint("BOTTOMLEFT", 8, 36); bar:SetWidth(SB - 12)
    local group = { buttons = {} }
    local top, bottom = 0, 0
    for _, s in ipairs(SECTIONS) do
        local b = CreateFrame("Button", nil, bar)
        b:SetHeight(32)
        if s.bottom then
            b:SetPoint("BOTTOMLEFT", 1, 6 + bottom * 34); b:SetPoint("RIGHT", bar, "RIGHT", -1, 0)
            bottom = bottom + 1
        else
            b:SetPoint("TOPLEFT", 1, -6 - top * 34); b:SetPoint("RIGHT", bar, "RIGHT", -1, 0)
            top = top + 1
        end
        b.key = s[1]
        b.sel = b:CreateTexture(nil, "BACKGROUND")
        b.sel:SetAllPoints(); T.Skin:Tint(b.sel, 0.12)
        b.accent = b:CreateTexture(nil, "ARTWORK")
        b.accent:SetPoint("TOPLEFT"); b.accent:SetPoint("BOTTOMLEFT"); b.accent:SetWidth(3)
        T.Skin:Tint(b.accent, 1)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(22, 22); b.icon:SetPoint("LEFT", 10, 0); b.icon:SetTexture(s[3])
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.label = Text(b, "GameFontNormal"); b.label:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
        b.label:SetText(Tr[s[2]])
        Fit(b.label, SB - 12 - 46)
        b:SetScript("OnClick", function() group:Select(s[1]); onSelect(s[1]) end)
        group.buttons[#group.buttons + 1] = b
    end
    -- Línea que separa las secciones de abajo (Cuenta) del resto
    if bottom > 0 then
        local line = bar:CreateTexture(nil, "ARTWORK")
        line:SetHeight(1)
        line:SetPoint("BOTTOMLEFT", 10, 6 + bottom * 34 + 4); line:SetPoint("BOTTOMRIGHT", -10, 6 + bottom * 34 + 4)
        T.Skin:Tint(line, 0.9, "line")
    end

    function group:Select(key)
        self.selected = key
        for _, b in ipairs(self.buttons) do
            local on = b.key == key
            b.sel:SetShown(on); b.accent:SetShown(on)
            if on then b.label:SetTextColor(T.Skin:Accent()) else b.label:SetTextColor(0.85, 0.85, 0.85) end
            b.icon:SetDesaturated(not on); b.icon:SetAlpha(on and 1 or 0.75)
        end
    end
    group.frame = bar
    return group
end

----------------------------------------------------------------------
-- Marco principal
----------------------------------------------------------------------
local frame, pages, tabs, statusText, scanBtnMain

local function CreateMain()
    frame = Panel(UIParent, 0.05, 0.05, 0.07, 0.96)
    frame:SetSize(W + SB, H)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true); frame:EnableMouse(true); frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    _G.StonksForeverFrame = frame
    tinsert(UISpecialFrames, "StonksForeverFrame")

    local title = Text(frame, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText(Tr["|T"] .. UI.ICON .. Tr[":20|t |cffffd100Stonks|r |cff40c0ffForever|r  |cff888888v"] .. T.version .. "|r")

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    local help = Button(frame, "?", 24, function() UI:ShowGuide() end)
    help:SetHeight(22); help:SetPoint("RIGHT", close, "LEFT", -2, 0)
    help:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(Tr["Ayuda"])
        GameTooltip:AddLine(Tr["Abre la guía de Stonks Forever."], 1, 1, 1)
        GameTooltip:Show()
    end)
    help:SetScript("OnLeave", function() GameTooltip:Hide() end)

    tabs = Sidebar(frame, function(key) UI:ShowPage(key) end)
    UI:BuildCharPicker(frame, close)
    -- Arriba, centrado, en todas las secciones menos Cuenta (que es general)
    picker.btn:ClearAllPoints()
    picker.btn:SetPoint("TOP", frame, "TOP", 0, -10)
    picker.btn:SetWidth(200)

    statusText = Text(frame, FONT)
    statusText:SetPoint("BOTTOMLEFT", 14, 12)
    statusText:SetWidth(W - 160)

    scanBtnMain = Button(frame, Tr["Escanear subasta"], 130, function() T.Prices:StartScan() end)
    scanBtnMain:SetPoint("BOTTOMRIGHT", -12, 8)
    local auto = AutoCheck(frame)
    auto:SetPoint("RIGHT", scanBtnMain, "LEFT", -48, 0)

    -- Selector de idioma (ES / EN): cambia y recarga la interfaz
    local langBtn = Button(frame, T.lang == "en" and "EN" or "ES", 44, function()
        T:SetLanguage(T.lang == "en" and "es" or "en")
    end)
    langBtn:SetPoint("RIGHT", auto, "LEFT", -12, 0)
    langBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(Tr["Idioma"] .. " / Language")
        GameTooltip:AddLine(Tr["Cambia el idioma del addon (recarga la interfaz)."], 1, 1, 1, true)
        GameTooltip:AddLine("ES: Español   ·   EN: English", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    langBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Elegir la skin
    local skinBtn = Button(frame, "Skin", 48, function() UI:ToggleSkins() end)
    skinBtn:SetPoint("RIGHT", langBtn, "LEFT", -6, 0)
    skinBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Skin")
        GameTooltip:AddLine(Tr["Cambia el aspecto de todas las ventanas de Stonks."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    skinBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    statusText:SetWidth(W + SB - 366)

    local panelBar = ProgressBar(frame, W + SB - 386, 16)
    panelBar:SetPoint("BOTTOMLEFT", 12, 11)
    panelBar.onShow = function(scanning) statusText:SetShown(not scanning) end

    -- Las secciones se construyen la primera vez que se abren (abrir el panel es más rápido)
    pages = {}
    for _, key in ipairs({ "balance", "loot", "farm", "nodes", "craft", "ah", "tips", "deals", "heat", "stats", "qol", "chars" }) do
        local p = CreateFrame("Frame", nil, frame)
        p:SetPoint("TOPLEFT", SB + 4, -42); p:SetPoint("BOTTOMRIGHT", -12, 36)
        p:Hide()
        pages[key] = p
    end
end

----------------------------------------------------------------------
-- Elegir skin: una muestra de cada una; se cambia al hacer clic
----------------------------------------------------------------------
local skins

local function BuildSkins()
    local CW, CH, COLS = 134, 80, 4
    local list = T.Skin.LIST
    local f = Panel(UIParent, 0.05, 0.05, 0.07, 0.98)
    f:SetSize(COLS * (CW + 8) + 16, math.ceil(#list / COLS) * (CH + 8) + 66)
    f:SetPoint("CENTER", 0, -20)
    f:SetFrameStrata("DIALOG"); f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    _G.StonksForeverSkins = f
    tinsert(UISpecialFrames, "StonksForeverSkins")
    local t = Text(f, "GameFontNormalLarge"); t:SetPoint("TOPLEFT", 12, -10); t:SetText(Tr["Elige una skin"])
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", 2, 2)
    f.cards = {}
    for i, s in ipairs(list) do
        local c = CreateFrame("Button", nil, f, "BackdropTemplate")
        c:SetSize(CW, CH)
        c:SetPoint("TOPLEFT", 12 + (i - 1) % COLS * (CW + 8), -38 - math.floor((i - 1) / COLS) * (CH + 8))
        T.Skin:Sample(c, s)
        c.name = Text(c, "GameFontHighlightSmall"); c.name:SetPoint("TOPLEFT", 9, -8); c.name:SetText(Tr[s.name])
        c.name:SetTextColor(s.accent[1], s.accent[2], s.accent[3])
        c.used = Text(c, "GameFontHighlightSmall", "RIGHT"); c.used:SetPoint("TOPRIGHT", -8, -8); c.used:SetText(Tr["En uso"])
        local hl = c:CreateTexture(nil, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 2, -2); hl:SetPoint("BOTTOMRIGHT", -2, 2)
        hl:SetColorTexture(1, 1, 1, 0.08)
        c:SetScript("OnClick", function() T.Skin:Set(s.key) end)
        c.skin = s
        f.cards[i] = c
    end
    local note = Text(f, "GameFontDisableSmall"); note:SetPoint("BOTTOMLEFT", 12, 10)
    note:SetText(Tr["Haz clic en una para ponerla. Puedes mover esta ventana."])
    f:Hide()
    return f
end

function UI:RefreshSkins()
    if not skins then return end
    local cur = T.Skin:Get()
    for _, c in ipairs(skins.cards) do
        c.used:SetShown(c.skin == cur)
        local b = c.skin == cur and { 1, 1, 1 } or c.skin.line
        c:SetBackdropBorderColor(b[1], b[2], b[3], 1)
    end
end

function UI:ToggleSkins()
    skins = skins or BuildSkins()
    skins:SetShown(not skins:IsShown())
    self:RefreshSkins()
end

T:Listen("SKIN_CHANGED", function()
    UI:RefreshSkins()
    if tabs and tabs.selected then tabs:Select(tabs.selected) end
    if frame and frame:IsShown() then UI:Refresh() end
end)

local BUILDERS = {
    balance = "BuildBalance", loot = "BuildLoot", craft = "BuildCraft", ah = "BuildAH", tips = "BuildTips",
    farm = "BuildFarm", chars = "BuildChars", stats = "BuildStats", qol = "BuildQoL",
    deals = "BuildDeals", heat = "BuildHeatPage", nodes = "BuildNodes",
}
local function EnsurePage(key)
    local p = pages and pages[key]
    if not p or p.built then return end
    p.built = true
    UI[BUILDERS[key]](UI, p)
end

-- Texto del progreso del escaneo (porcentaje o lo que diga el modo por páginas)
-- Frases que van rotando mientras escanea (cambian cada pocos segundos)
local SCAN_PHRASES = {
    "Haciéndote rico...",
    "Espiando a los goblins para saber qué se vende...",
    "STONKS",
    "Contando monedas ajenas...",
    "Buscando gangas...",
    "Sobornando al subastador...",
    "Calculando tu jubilación...",
    "Olfateando el mercado...",
    "Leyendo la letra pequeña...",
    "Comprando barato, vendiendo caro...",
    "Preguntando precios a los goblins...",
    "Invirtiendo en cobre...",
}
local SCAN_ROTATE = 3

-- short = true: versión corta para el botón de la subasta
function UI.ScanText(short)
    local P = T.Prices
    local frac = P:Fraction()
    local tail = ""
    if frac then tail = (" %d%%"):format(math.floor(frac * 100))
    elseif P.mode == "browse" and (P.browseDone or 0) > 0 then tail = (" (%d)"):format(P.browseDone) end
    if short then return "STONKS" .. tail end
    local i = math.floor(GetTime() / SCAN_ROTATE) % #SCAN_PHRASES + 1
    return Tr[SCAN_PHRASES[i]] .. tail
end

function UI:UpdateStatus()
    if not frame then return end
    self:UpdateScanLabel()
    local s
    if self.page == "balance" then
        s = (Tr["Precios: |cffffffff%d|r objetos"]):format(T.Prices:Count())
    else
        s = (Tr["Precios: |cffffffff%d|r objetos  ·  Último escaneo: |cffffffff%s|r"]):format(T.Prices:Count(), T.Ago(T.Prices:Book().lastFullScan))
    end
    if T.Prices.scanning then
        s = s .. Tr["  ·  |cff40ff40"] .. UI.ScanText() .. "|r"
    end
    statusText:SetText(s)
    scanBtnMain:SetEnabled(T.Prices:IsAHOpen() and not T.Prices.scanning)
end

----------------------------------------------------------------------
-- Página: Balance
----------------------------------------------------------------------
local bal = {}

-- Texto "Último escaneo" de la pestaña Balance: verde < 1 h, amarillo < 6 h, rojo más viejo
function UI:UpdateScanLabel()
    if not bal.scan then return end
    if T.Prices.scanning then
        bal.scan.text:SetText("|cff40ff40" .. UI.ScanText() .. "|r")
        return
    end
    local last = T.Prices:Book().lastFullScan
    local age = last and (time() - last) or math.huge
    local color = age < 3600 and "|cff40ff40" or age < 6 * 3600 and "|cffffd100" or "|cffff5050"
    bal.scan.text:SetText(Tr["|cffaaaaaaÚltimo escaneo:|r "] .. color .. (last and T.Ago(last) or Tr["nunca"]) .. "|r")
end

local PERIODS = { { "session", "Sesión" }, { "today", "Hoy" }, { "7", "7 días" }, { "30", "30 días" }, { "all", "Todo" } }

local function Card(parent, label, x, w)
    local c = Panel(parent, 0.08, 0.08, 0.11, 0.95, "card")
    c:SetSize(w, 52); c:SetPoint("TOPLEFT", x, -30)
    c.label = Text(c, "GameFontNormalSmall"); c.label:SetPoint("TOPLEFT", 8, -8); c.label:SetText(label)
    c.value = Text(c, "GameFontHighlight"); c.value:SetPoint("BOTTOMLEFT", 8, 9); c.value:SetWidth(w - 16)
    return c
end

local function CategoryColumn(parent, title, x, w, r, g, b)
    local col = Panel(parent, 0.04, 0.04, 0.06, 0.9)
    col:SetPoint("TOPLEFT", x, -90); col:SetSize(w, 214)
    local t = Text(col, "GameFontNormal"); t:SetPoint("TOPLEFT", 8, -6); t:SetText(title)
    col.total = Text(col, "GameFontHighlight", "RIGHT"); col.total:SetPoint("TOPRIGHT", -8, -6)
    col.lines = {}
    for i = 1, 11 do
        local y = -26 - (i - 1) * 17
        local bar = col:CreateTexture(nil, "ARTWORK")
        bar:SetPoint("TOPLEFT", 8, y - 1); bar:SetHeight(15); bar:SetColorTexture(r, g, b, 0.22)
        local name = Text(col, FONT); name:SetPoint("TOPLEFT", 12, y - 2); name:SetWidth(w * 0.55)
        local val = Text(col, FONT, "RIGHT"); val:SetPoint("TOPRIGHT", -10, y - 2); val:SetWidth(w * 0.42)
        col.lines[i] = { bar = bar, name = name, val = val }
    end
    col.maxBar = w - 16
    return col
end

local function FillColumn(col, order, labels, values, total)
    local rows = {}
    for _, k in ipairs(order) do
        if (values[k] or 0) > 0 then rows[#rows + 1] = { label = Tr[labels[k]], v = values[k] } end
    end
    table.sort(rows, function(a, b) return a.v > b.v end)
    local maxV = rows[1] and rows[1].v or 1
    for i, line in ipairs(col.lines) do
        local r = rows[i]
        if r then
            line.name:SetText(r.label); line.val:SetText(T.Money(r.v))
            line.bar:SetWidth(math.max(1, col.maxBar * r.v / maxV)); line.bar:Show()
        else
            line.name:SetText(i == 1 and Tr["|cff666666Sin movimientos|r"] or ""); line.val:SetText(""); line.bar:Hide()
        end
    end
    col.total:SetText(T.Money(total))
end

-- Tooltip explicativo al pasar el ratón por una tarjeta
local function CardTip(card, title, text)
    card:EnableMouse(true)
    card:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(title)
        GameTooltip:AddLine(text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    card:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function UI:BuildBalance(p)
    bal.period = ButtonGroup(p, PERIODS, 80, function() UI:Refresh() end)
    bal.period.first:SetPoint("TOPLEFT", 0, 0)
    bal.period:Select("session")

    -- Último escaneo de la subasta, en el hueco a la derecha de los periodos
    local scan = CreateFrame("Frame", nil, p)
    scan:SetPoint("TOPRIGHT", 0, 0); scan:SetSize(320, 22)
    scan.text = Text(scan, "GameFontNormal", "RIGHT")
    scan.text:SetPoint("RIGHT", -2, 0)
    scan:EnableMouse(true)
    scan:SetScript("OnEnter", function(self)
        local last = T.Prices:Book().lastFullScan
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(Tr["Último escaneo de la subasta"])
        GameTooltip:AddDoubleLine(Tr["Fecha"], last and date("%d/%m %H:%M", last) or Tr["nunca"], 1, 1, 1, 1, 1, 1)
        GameTooltip:AddDoubleLine(Tr["Objetos con precio"], T.Prices:Count(), 1, 1, 1, 1, 1, 1)
        local ok, wait = T.Prices:CanFullScan()
        GameTooltip:AddLine(ok and Tr["Ya puedes volver a escanear."]
            or (Tr["Próximo escaneo posible en %d min."]):format(math.ceil(wait / 60)), 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    scan:SetScript("OnLeave", function() GameTooltip:Hide() end)
    scan:SetScript("OnUpdate", function(self, elapsed)
        self.t = (self.t or 0) + elapsed
        if self.t > 5 then self.t = 0; UI:UpdateScanLabel() end
    end)
    bal.scan = scan

    local cw, gap = 102, 7
    bal.cInc   = Card(p, Tr["Ingresos"], 0, cw)
    bal.cExp   = Card(p, Tr["Gastos"], (cw + gap), cw)
    bal.cNet   = Card(p, Tr["Balance neto"], (cw + gap) * 2, cw)
    bal.cRate  = Card(p, Tr["Oro / hora"], (cw + gap) * 3, cw)
    bal.cLoot  = Card(p, Tr["Botín enemigos"], (cw + gap) * 4, cw)
    bal.cMat   = Card(p, Tr["Materiales"], (cw + gap) * 5, cw)
    bal.cAH    = Card(p, Tr["Ventas subasta"], (cw + gap) * 6, cw)
    CardTip(bal.cLoot, Tr["Botín de enemigos"], Tr["Lo que valen los objetos despojados de cadáveres y cofres que aún no has vendido (lo vendido ya cuenta en Ingresos). No incluye lo que recolectas (minería, hierbas, desuello, pesca)."])
    CardTip(bal.cMat, Tr["Materiales vendidos"], Tr["Oro que has sacado vendiendo materiales que recolectaste (en subasta o al vendedor). Lo que usas para craftear no cuenta."])
    CardTip(bal.cAH, Tr["Ventas en subasta"], Tr["Oro cobrado del correo por tus ventas en la casa de subastas, ya sin la comisión."])

    local colW = (W - 24 - 16) / 3
    bal.inc = CategoryColumn(p, Tr["|cff40ff40Ingresos|r"], 0, colW, 0.25, 1, 0.25)
    bal.exp = CategoryColumn(p, Tr["|cffff4040Gastos|r"], colW + 8, colW, 1, 0.25, 0.25)

    -- Tercer cuadro: análisis en texto del periodo
    local an = Panel(p, 0.04, 0.04, 0.06, 0.9)
    an:SetPoint("TOPLEFT", (colW + 8) * 2, -90); an:SetSize(colW, 214)
    an.title = Text(an, "GameFontNormal"); an.title:SetPoint("TOPLEFT", 8, -6)
    an.text = Text(an, FONT)
    an.text:SetPoint("TOPLEFT", 8, -28); an.text:SetPoint("BOTTOMRIGHT", -8, 6)
    an.text:SetWordWrap(true); an.text:SetJustifyV("TOP")
    if an.text.SetSpacing then an.text:SetSpacing(3) end
    bal.analysis = an

    -- Gráfica de líneas: ingresos (verde) y gastos (rojo) por día, últimos 14 días
    local chart = Panel(p, 0.04, 0.04, 0.06, 0.9)
    chart:SetPoint("TOPLEFT", 0, -312); chart:SetPoint("BOTTOMRIGHT", 0, 0)
    bal.chartMode = ButtonGroup(chart, { { "flow", Tr["Ingresos y gastos"] }, { "gold", Tr["Oro total"] } }, 120, function(key)
        T.settings.chartMode = key
        UI:Refresh()
    end)
    for _, b in ipairs(bal.chartMode.buttons) do b:SetHeight(18) end
    bal.chartMode.first:SetPoint("TOPLEFT", 6, -4)
    bal.chartMode:Select("flow")
    local ct = Text(chart, "GameFontNormalSmall")
    ct:SetPoint("LEFT", bal.chartMode.buttons[2], "RIGHT", 10, 0)
    bal.chartTitle = ct
    bal.gold = Text(chart, "GameFontHighlight", "RIGHT"); bal.gold:SetPoint("TOPRIGHT", -8, -6)

    local plot = CreateFrame("Frame", nil, chart)
    plot:SetPoint("TOPLEFT", 64, -28); plot:SetPoint("BOTTOMRIGHT", -14, 20)
    bal.plot = plot

    -- Rejilla horizontal con etiquetas de oro (0, mitad, máximo)
    bal.grid = {}
    for i = 1, 3 do
        local g = plot:CreateTexture(nil, "BACKGROUND")
        g:SetHeight(1)
        g:SetColorTexture(1, 1, 1, i == 1 and 0.25 or 0.08)
        local lbl = Text(chart, "GameFontDisableSmall", "RIGHT")
        lbl:SetWidth(58)
        bal.grid[i] = { tex = g, lbl = lbl }
    end

    local n = 14
    bal.days = {}
    bal.incLines, bal.expLines = {}, {}
    local function NewLine(r, g, b2)
        if not plot.CreateLine then return nil end
        local l = plot:CreateLine(nil, "ARTWORK")
        l:SetThickness(2)
        l:SetColorTexture(r, g, b2, 1)
        return l
    end
    local function NewDot(r, g, b2)
        local d = plot:CreateTexture(nil, "OVERLAY")
        d:SetSize(6, 6)
        d:SetColorTexture(r, g, b2, 1)
        return d
    end
    for i = 1, n do
        if i < n then
            bal.expLines[i] = NewLine(0.95, 0.35, 0.35)
            bal.incLines[i] = NewLine(0.3, 0.9, 0.4)
        end
        local col = CreateFrame("Frame", nil, plot)
        col:EnableMouse(true)
        local hl = col:CreateTexture(nil, "BACKGROUND")
        hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.05); hl:Hide()
        local lbl = Text(chart, "GameFontDisableSmall", "CENTER")
        lbl:SetWidth(44)
        col:SetScript("OnEnter", function(self)
            hl:Show()
            if not self.data then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(self.data.key)
            if self.data.gold then
                GameTooltip:AddDoubleLine(Tr["Oro al final del día"], T.Money(self.data.gold), 1, 0.82, 0, 1, 1, 1)
                if self.data.change then
                    GameTooltip:AddDoubleLine(Tr["Cambio"], T.Money(self.data.change, true), 1, 1, 1, 1, 1, 1)
                end
                GameTooltip:Show()
                return
            end
            GameTooltip:AddDoubleLine(Tr["Ingresos"], T.Money(self.data.inc), 0.3, 0.9, 0.4, 1, 1, 1)
            GameTooltip:AddDoubleLine(Tr["Gastos"], T.Money(self.data.exp), 0.95, 0.35, 0.35, 1, 1, 1)
            GameTooltip:AddDoubleLine(Tr["Neto"], T.Money(self.data.net, true), 1, 1, 1, 1, 1, 1)
            GameTooltip:Show()
        end)
        col:SetScript("OnLeave", function() hl:Hide(); GameTooltip:Hide() end)
        bal.days[i] = { col = col, lbl = lbl, inc = NewDot(0.3, 0.9, 0.4), exp = NewDot(0.95, 0.35, 0.35) }
    end
    plot:SetScript("OnSizeChanged", function() if bal.daily then UI:DrawChart() end end)
end

-- Máximo "redondo" para el eje Y (1, 2, 2.5, 5 × 10^n cobre)
local function NiceMax(v)
    if v <= 0 then return 10000 end
    local mag = 10 ^ math.floor(math.log10(v))
    for _, f in ipairs({ 1, 2, 2.5, 5, 10 }) do
        if f * mag >= v then return f * mag end
    end
    return 10 * mag
end

-- Etiqueta corta del eje: 12o, 2.5o, 50p, 30c
local GOLD_ICON = "|TInterface\\MoneyFrame\\UI-GoldIcon:11:11:1:0|t"
local SILVER_ICON = "|TInterface\\MoneyFrame\\UI-SilverIcon:11:11:1:0|t"
local COPPER_ICON = "|TInterface\\MoneyFrame\\UI-CopperIcon:11:11:1:0|t"
local function ShortMoney(c)
    local function num(x) return (("%.1f"):format(x):gsub("%.0$", "")) end
    if c >= 10000 then return num(c / 10000) .. GOLD_ICON end
    if c >= 100 then return num(c / 100) .. SILVER_ICON end
    return num(c) .. COPPER_ICON
end

-- Gráfica de oro total: eje Y ajustado a los datos; tramos verdes si sube y rojos si baja
function UI:DrawGoldChart()
    local daily, plot = bal.goldDaily, bal.plot
    local w, h = plot:GetWidth(), plot:GetHeight()
    if not w or w <= 0 or not h or h <= 0 then return end
    local n = #bal.days
    local lo, hi
    for _, d in ipairs(daily) do
        lo = math.min(lo or d.gold, d.gold); hi = math.max(hi or d.gold, d.gold)
    end
    local step = NiceMax(math.max((hi - lo) / 2, 10000))
    local base = math.floor(lo / step) * step
    while base + 2 * step < hi do step = NiceMax(step * 1.01) ; base = math.floor(lo / step) * step end
    local top = base + 2 * step

    for i, g in ipairs(bal.grid) do
        local y = h * (i - 1) / 2
        g.tex:ClearAllPoints()
        g.tex:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, y)
        g.tex:SetPoint("BOTTOMRIGHT", plot, "BOTTOMRIGHT", 0, y)
        g.lbl:ClearAllPoints()
        g.lbl:SetPoint("RIGHT", plot, "BOTTOMLEFT", -6, y)
        local v = base + step * (i - 1)
        g.lbl:SetText(v == 0 and "0" or ShortMoney(v))
    end

    local colW = w / n
    local function X(i) return (i - 0.5) * colW end
    local function Y(v) return h * (v - base) / (top - base) end
    for i, day in ipairs(bal.days) do
        local d = daily[i]
        d.change = i > 1 and (d.gold - daily[i - 1].gold) or nil
        day.col.data = d
        day.col:ClearAllPoints()
        day.col:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", (i - 1) * colW, 0)
        day.col:SetSize(colW, h)
        day.lbl:ClearAllPoints()
        day.lbl:SetPoint("TOP", plot, "BOTTOMLEFT", X(i), -4)
        day.lbl:SetText(d.key:sub(9, 10) .. "/" .. d.key:sub(6, 7))
        day.exp:Hide()
        day.inc:Show(); day.inc:SetColorTexture(1, 0.82, 0, 1)
        day.inc:ClearAllPoints(); day.inc:SetPoint("CENTER", plot, "BOTTOMLEFT", X(i), Y(d.gold))
        if i < n then
            local nx = daily[i + 1]
            local li, le = bal.incLines[i], bal.expLines[i]
            if li then
                le:Hide(); li:Show()
                if nx.gold > d.gold then li:SetColorTexture(0.3, 0.9, 0.4, 1)
                elseif nx.gold < d.gold then li:SetColorTexture(0.95, 0.35, 0.35, 1)
                else li:SetColorTexture(1, 0.82, 0, 0.8) end
                li:SetStartPoint("BOTTOMLEFT", plot, X(i), Y(d.gold)); li:SetEndPoint("BOTTOMLEFT", plot, X(i + 1), Y(nx.gold))
            end
        end
    end
end

function UI:DrawChart()
    if bal.chartMode.selected == "gold" then return self:DrawGoldChart() end
    local daily, plot = bal.daily, bal.plot
    local w, h = plot:GetWidth(), plot:GetHeight()
    if not w or w <= 0 or not h or h <= 0 then return end
    local n = #bal.days
    local maxV = 0
    for _, d in ipairs(daily) do maxV = math.max(maxV, d.inc, d.exp) end
    local top = NiceMax(maxV)

    for i, g in ipairs(bal.grid) do
        local v = top * (i - 1) / 2
        local y = h * (i - 1) / 2
        g.tex:ClearAllPoints()
        g.tex:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, y)
        g.tex:SetPoint("BOTTOMRIGHT", plot, "BOTTOMRIGHT", 0, y)
        g.lbl:ClearAllPoints()
        g.lbl:SetPoint("RIGHT", plot, "BOTTOMLEFT", -6, y)
        g.lbl:SetText(i == 1 and "0" or ShortMoney(v))
    end

    local step = w / n
    local function X(i) return (i - 0.5) * step end
    local function Y(v) return h * v / top end
    for i, day in ipairs(bal.days) do
        local d = daily[i]
        day.col.data = d
        day.col:ClearAllPoints()
        day.col:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", (i - 1) * step, 0)
        day.col:SetSize(step, h)
        day.lbl:ClearAllPoints()
        day.lbl:SetPoint("TOP", plot, "BOTTOMLEFT", X(i), -4)
        day.lbl:SetText(d.key:sub(9, 10) .. "/" .. d.key:sub(6, 7))
        day.inc:Show(); day.exp:Show(); day.inc:SetColorTexture(0.3, 0.9, 0.4, 1)
        day.inc:ClearAllPoints(); day.inc:SetPoint("CENTER", plot, "BOTTOMLEFT", X(i), Y(d.inc))
        day.exp:ClearAllPoints(); day.exp:SetPoint("CENTER", plot, "BOTTOMLEFT", X(i), Y(d.exp))
        if i < n then
            local nx = daily[i + 1]
            local li, le = bal.incLines[i], bal.expLines[i]
            if li then
                li:Show(); le:Show(); li:SetColorTexture(0.3, 0.9, 0.4, 1)
                li:SetStartPoint("BOTTOMLEFT", plot, X(i), Y(d.inc)); li:SetEndPoint("BOTTOMLEFT", plot, X(i + 1), Y(nx.inc))
                le:SetStartPoint("BOTTOMLEFT", plot, X(i), Y(d.exp)); le:SetEndPoint("BOTTOMLEFT", plot, X(i + 1), Y(nx.exp))
            end
        end
    end
end

----------------------------------------------------------------------
-- Cuadro de análisis en texto (verde = bueno, rojo = malo)
----------------------------------------------------------------------
local GOOD, BAD, NOTE, MUTED = "|cff4ce666", "|cfff25959", "|cffffd100", "|cff999999"
local PERIOD_NAMES = { session = "la sesión", today = "hoy", ["7"] = "los últimos 7 días", ["30"] = "los últimos 30 días", all = "todo el historial" }
-- Para frases: "Has ganado X hoy", "... en la sesión"
local PERIOD_WHEN = { session = "en la sesión", today = "hoy", ["7"] = "en los últimos 7 días", ["30"] = "en los últimos 30 días", all = "en todo el historial" }

-- Ritmo de la sesión: lo que GANAS por hora (ingresos + botín por vender).
-- Los gastos (reparar, entrenar, volar...) no cuentan: son puntuales y un
-- solo pago al empezar daría un ritmo negativo sin sentido. El neto ya los incluye.
local RATE_MIN_SECS = 600
local function SessionRate(t, lootValue)
    if not t.seconds or t.seconds < RATE_MIN_SECS then return nil end
    return ((t.incTotal or 0) + (lootValue or 0)) / (t.seconds / 3600)
end

local function AnalysisLines(period, t, lootValue)
    local L, lines = T.Ledger, {}
    lootValue = lootValue or 0
    local function add(color, text) lines[#lines + 1] = color .. "• " .. text .. "|r" end
    local inc, exp = t.incTotal, t.expTotal

    if inc == 0 and exp == 0 and lootValue == 0 then
        add(MUTED, (Tr["Sin movimientos %s."]):format(Tr[PERIOD_WHEN[period]]))
        return lines
    end

    -- Resultado neto, con y sin el botín por vender
    if t.net >= 0 then add(GOOD, (Tr["Has ganado %s %s."]):format(T.Money(t.net), Tr[PERIOD_WHEN[period]]))
    else add(BAD, (Tr["Has perdido %s %s."]):format(T.Money(-t.net), Tr[PERIOD_WHEN[period]])) end
    if lootValue > 0 then
        local total = t.net + lootValue
        add(total >= 0 and GOOD or BAD, (Tr["Con el botín que llevas (%s), %s habrías hecho %s."]):format(
            T.Money(lootValue), Tr[PERIOD_WHEN[period]], (total < 0 and "-" or "+") .. T.Money(math.abs(total))))
    end

    -- Ritmo por hora en la sesión
    if period == "session" then
        local perHour = SessionRate(t, lootValue)
        if perHour and perHour > 0 then
            add(GOOD, (Tr["Ritmo: ganas %s por hora (sin contar gastos)."]):format(T.Money(perHour)))
        end
    end

    -- Mejor fuente de ingresos
    local bestK, bestV = nil, 0
    for k, v in pairs(t.inc) do if v > bestV then bestK, bestV = k, v end end
    if bestK and inc > 0 then
        add(GOOD, (Tr["Tu mejor fuente: %s (%d%% de lo que entra)."]):format(Tr[L.INCOME[bestK] or bestK], math.floor(bestV / inc * 100 + 0.5)))
    end

    -- Mayor gasto
    local worstK, worstV = nil, 0
    for k, v in pairs(t.exp) do if v > worstV then worstK, worstV = k, v end end
    if worstK then
        local pctInc = inc > 0 and worstV / inc or 1
        local color = (worstK == "trainer" or pctInc < 0.25) and NOTE or BAD
        add(color, (Tr["Tu mayor gasto: %s (%s)."]):format(Tr[L.EXPENSE[worstK] or worstK], T.Money(worstV)))
    end

    -- Reparaciones
    local repair = t.exp.repair or 0
    if repair > 0 and inc > 0 and repair / inc > 0.2 then
        add(BAD, (Tr["Las reparaciones se comen el %d%% de lo que ganas."]):format(math.floor(repair / inc * 100 + 0.5)))
    end

    -- Subasta: ventas frente a fianzas y cancelaciones
    local ahSale, deposits, cancels = t.inc.ahsale or 0, t.exp.ahdeposit or 0, t.exp.ahcancel or 0
    if ahSale > 0 then
        add(GOOD, (Tr["Subasta: has vendido %s."]):format(T.Money(ahSale)))
        if deposits > ahSale * 0.2 then add(BAD, (Tr["Las fianzas (%s) son altas para lo que vendes."]):format(T.Money(deposits))) end
    elseif deposits > 0 then
        add(NOTE, (Tr["Has pagado %s en fianzas; aún no has cobrado ventas."]):format(T.Money(deposits)))
    end
    if cancels > 0 then add(BAD, (Tr["Cancelar subastas te ha costado %s."]):format(T.Money(cancels))) end

    -- Gastos mayores que ingresos
    if exp > inc and inc > 0 then
        add(BAD, (Tr["Gastas %d%% más de lo que ingresas."]):format(math.floor((exp / inc - 1) * 100 + 0.5)))
    end
    return lines
end

local function FillAnalysis(box, period, t, lootValue)
    box.title:SetText((Tr["Análisis de %s"]):format(Tr[PERIOD_NAMES[period]]))
    box.text:SetText(table.concat(AnalysisLines(period, t, lootValue), "\n"))
end

-- Valor del botín que aún no has vendido (lo vendido ya está en Ingresos)
local function LootValue(loot, sold)
    local v = 0
    for itemID, count in pairs(loot) do
        count = count - ((sold and sold[itemID]) or 0)
        if count > 0 then
            local e = T.Analysis:Evaluate(itemID)
            if e and e.raw then v = v + e.raw * count end
        end
    end
    return v
end

function UI:RefreshBalance()
    local period = bal.period.selected
    local t = T.Ledger:Totals(period)
    local lootValue = LootValue(t.loot, t.lootsold)

    bal.cInc.value:SetText(T.Money(t.incTotal))
    bal.cExp.value:SetText(T.Money(t.expTotal))
    bal.cNet.value:SetText(T.Money(t.net, true))
    bal.cLoot.value:SetText(T.Money(lootValue))
    bal.cMat.value:SetText(T.Money(t.matsold or 0))
    bal.cAH.value:SetText(T.Money(t.inc.ahsale or 0))
    if period == "session" then
        bal.cRate.label:SetText(Tr["Oro/hora + botín"])
        local perHour = SessionRate(t, lootValue)
        if perHour then
            bal.cRate.value:SetText(T.Money(perHour))
        else
            bal.cRate.value:SetText("|cff888888" .. Tr["calculando..."] .. "|r")
        end
    else
        local days = period == "7" and 7 or period == "30" and 30 or 1
        bal.cRate.label:SetText(period == "today" and Tr["Neto + botín hoy"] or Tr["Media diaria"])
        if period == "today" then
            bal.cRate.value:SetText(T.Money(t.net + lootValue, true))
        elseif period == "all" then
            local n = T.Ledger:DayCount()
            bal.cRate.value:SetText(T.Money(t.net / math.max(1, n), true))
        else
            bal.cRate.value:SetText(T.Money(t.net / days, true))
        end
    end

    FillColumn(bal.inc, T.Ledger.INCOME_ORDER, T.Ledger.INCOME, t.inc, t.incTotal)
    FillColumn(bal.exp, T.Ledger.EXPENSE_ORDER, T.Ledger.EXPENSE, t.exp, t.expTotal)
    FillAnalysis(bal.analysis, period, t, lootValue)

    -- Bordes: verde el cuadro que ha ido bien, rojo el que ha ido mal
    local NEUTRAL = nil   -- el de la skin
    local function Border(f, c) T.Skin:Edge(f, c) end
    local G, R = { 0.3, 0.9, 0.4 }, { 0.95, 0.35, 0.35 }
    Border(bal.inc, NEUTRAL); Border(bal.exp, NEUTRAL); Border(bal.analysis, NEUTRAL)
    if t.incTotal > 0 or t.expTotal > 0 then
        if t.incTotal >= t.expTotal then Border(bal.inc, G) else Border(bal.exp, R) end
        Border(bal.analysis, (t.net + lootValue) >= 0 and G or R)
    end

    local total = T.Ledger:AllCharsMoney()
    bal.gold:SetText(T.Money(total))
    local who = T.Ledger:GetFilter()
    local whoText = who and (Tr["oro de "] .. T.Ledger:CharLabel(who)) or Tr["oro de todos tus personajes"]
    local mode = T.settings.chartMode == "gold" and "gold" or "flow"
    bal.chartMode:Select(mode)
    if mode == "gold" then
        bal.chartTitle:SetText(Tr["Últimos 14 días: |cff4ce666sube|r / |cfff25959baja|r   |cff888888("] .. whoText .. Tr[")|r"])
        bal.goldDaily = T.Ledger:DailyGold(#bal.days)
    else
        bal.chartTitle:SetText(Tr["Últimos 14 días: |cff4ce666ingresos|r / |cfff25959gastos|r   |cff888888("] .. whoText .. Tr[")|r"])
    end
    bal.daily = T.Ledger:DailyNet(#bal.days)
    self:DrawChart()
end

----------------------------------------------------------------------
-- Página: Botín (y bolsas)
----------------------------------------------------------------------
local loot = {}

-- Qué hacer con el objeto, en corto (el detalle sale al pasar el ratón)
local function ShortAction(itemID)
    local e = T.Analysis:Evaluate(itemID)
    if not e or not e.raw then
        if e and e.path then return Tr["|cff40ff40Craftear|r"] end
        return Tr["|cff666666Sin datos|r"]
    end
    if e.path then return Tr["|cff40ff40Craftear|r"] end
    if e.deRec then return Tr["|cffa335eeDesencantar|r"] end
    if e.rawSrc == "vendedor" then return Tr["|cffffd100Vendedor|r"] end
    return Tr["|cff40c0ffSubasta|r"]
end

-- Medio panel: título, resumen y lista de objetos
local function LootHalf(p, x, w, title)
    local h = {}
    h.title = Text(p, "GameFontNormal"); h.title:SetPoint("TOPLEFT", x, -5); h.title:SetText(title)
    h.summary = Text(p, FONT); h.summary:SetPoint("TOPLEFT", x, -30); h.summary:SetWidth(w)
    h.list = List(p, {
        { title = Tr["Objeto"], x = 4, w = 152, icon = true },
        { title = Tr["Cant."], x = 158, w = 36, justify = "RIGHT" },
        { title = Tr["Total"], x = 198, w = 76, justify = "RIGHT" },
        { title = Tr["Qué hacer"], x = 282, w = 64 },
    })
    h.list.box:SetPoint("TOPLEFT", x, -48); h.list.box:SetPoint("BOTTOM", 0, 0); h.list.box:SetWidth(w)
    h.empty = Text(h.list.box, "GameFontDisable", "CENTER")
    h.empty:SetPoint("CENTER"); h.empty:SetWidth(w - 40); h.empty:SetWordWrap(true)
    return h
end

local function FillHalf(h, items, emptyText)
    local data, total, totalBest = T.Analysis:BuildList(items)
    local s = (Tr["Tal cual: %s  ·  Óptimo: %s"]):format(T.Money(total), T.Money(totalBest))
    if totalBest > total then s = s .. "  " .. T.Money(totalBest - total, true) end
    h.summary:SetText(s)
    h.empty:SetShown(#data == 0)
    h.empty:SetText(emptyText)
    h.list:SetData(data, function(row, it)
        local _, _, _, icon = T.ItemInfo(it.itemID)
        row.itemID = it.itemID
        row.icon:SetTexture(icon or 134400)
        row.cells[1]:SetText(T.ItemName(it.itemID))
        row.cells[2]:SetText(it.count)
        row.cells[3]:SetText(it.unit > 0 and T.Money(it.unit * it.count) or Tr["|cff666666—|r"])
        row.cells[4]:SetText(ShortAction(it.itemID))
    end)
end

function UI:BuildLoot(p)
    local half = (W - 16 - 8) / 2

    -- Izquierda: lo que te va cayendo
    loot.drops = LootHalf(p, 0, half, Tr["Lo que te va cayendo"])
    loot.source = ButtonGroup(p, { { "session", Tr["Sesión"] }, { "today", Tr["Hoy"] }, { "7", Tr["7 días"] } }, 66,
        function() UI:Refresh() end)
    local last = loot.source.buttons[#loot.source.buttons]
    last:ClearAllPoints(); last:SetPoint("TOPRIGHT", p, "TOPLEFT", half, 0)
    for i = #loot.source.buttons - 1, 1, -1 do
        local b, nextB = loot.source.buttons[i], loot.source.buttons[i + 1]
        b:ClearAllPoints(); b:SetPoint("RIGHT", nextB, "LEFT", -4, 0)
    end
    loot.source:Select("session")

    -- Derecha: lo que llevas en las bolsas
    loot.bags = LootHalf(p, half + 8, half, Tr["En tus bolsas"])
    loot.bagsNote = Text(p, "GameFontDisableSmall", "RIGHT")
    loot.bagsNote:SetPoint("TOPRIGHT", 0, -8)
    loot.bagsNote:SetText(Tr["Pasa el ratón por un objeto para ver el detalle."])
end

function UI:RefreshLoot()
    local tt = T.Ledger:Totals(loot.source.selected)
    local drops = {}
    for id, n in pairs(tt.loot) do drops[id] = (drops[id] or 0) + n end
    for id, n in pairs(tt.gather) do drops[id] = (drops[id] or 0) + n end
    FillHalf(loot.drops, drops, Tr["Aún no te ha caído nada en este periodo. Despoja enemigos o recolecta y aparecerá aquí."])
    FillHalf(loot.bags, T.Ledger:Bags(), T.Ledger:IncludesMe() and Tr["Tus bolsas están vacías (los objetos ligados no cuentan)."]
        or Tr["Las bolsas de este personaje se guardan al cerrar sesión con él."])
end

----------------------------------------------------------------------
-- Página: Conversiones
----------------------------------------------------------------------
local craft = {}

function UI:BuildCraft(p)
    -- Por defecto solo las recetas que sabe el personaje conectado
    craft.show = ButtonGroup(p, { { "mine", Tr["Mis recetas"] }, { "all", Tr["Todas"] } }, 100, function(key)
        T.settings.craftShow = key
        UI:Refresh()
    end)
    craft.show.first:SetPoint("TOPLEFT", 0, 0)
    craft.show:Select(T.settings.craftShow == "all" and "all" or "mine")

    local info = Text(p, FONT)
    info:SetPoint("TOPLEFT", 214, 0); info:SetPoint("RIGHT", 0, 0); info:SetWordWrap(true)
    info:SetText(Tr["Beneficio por crafteo = valor del producto (neto de comisión) − lo que sacarías vendiendo los reactivos. "] ..
        Tr["|cff888888Abre tus profesiones para que se añadan tus recetas. Clic en una receta: lista de la compra.|r"])

    craft.list = List(p, {
        { title = Tr["Producto"], x = 4, w = 210, icon = true },
        { title = Tr["Reactivos"], x = 216, w = 200 },
        { title = Tr["Coste"], x = 420, w = 85, justify = "RIGHT" },
        { title = Tr["Valor"], x = 508, w = 85, justify = "RIGHT" },
        { title = Tr["Beneficio"], x = 596, w = 90, justify = "RIGHT" },
        { title = "", x = 690, w = 50 },
    })
    craft.list.box:SetPoint("TOPLEFT", 0, -30); craft.list.box:SetPoint("BOTTOMRIGHT", 0, 0)
    craft.empty = Text(craft.list.box, "GameFontDisable", "CENTER")
    craft.empty:SetPoint("CENTER"); craft.empty:SetWidth(500); craft.empty:SetWordWrap(true)
end

function UI:RefreshCraft()
    local mine = craft.show.selected ~= "all"
    local data, seen = {}, {}
    for _, it in ipairs(T.Analysis:AllRecipeProfits()) do
        local r = it.recipe
        -- La misma receta puede venir dos veces (integrada y aprendida por un alt): solo una
        local parts = {}
        for id, q in pairs(r.reagents) do parts[#parts + 1] = id .. "x" .. q end
        table.sort(parts)
        local sig = r.output .. "|" .. (r.yield or 1) .. "|" .. table.concat(parts, ",")
        if (not mine or it.known) and not seen[sig] then
            seen[sig] = true
            data[#data + 1] = it
        end
    end
    craft.empty:SetShown(#data == 0)
    craft.empty:SetText(mine and Tr["Este personaje aún no tiene recetas con beneficio. Abre la ventana de tus profesiones para que el addon aprenda las que sabes, o pulsa «Todas» para ver todas las conocidas."]
        or Tr["No hay recetas con precios suficientes. Escanea la subasta."])
    craft.list:SetData(data, function(row, it)
        local r = it.recipe
        local _, _, _, icon = T.ItemInfo(r.output)
        row.itemID = r.output
        row.icon:SetTexture(icon or 134400)
        local name = T.ItemName(r.output)
        if r.yield ~= 1 then name = name .. (" x%g"):format(r.yield) end
        row.cells[1]:SetText(name)
        local parts = {}
        for id, q in pairs(r.reagents) do parts[#parts + 1] = q .. "× " .. T.ItemName(id) end
        row.cells[2]:SetText(table.concat(parts, ", "))
        row.cells[3]:SetText(T.Money(it.cost))
        row.cells[4]:SetText(T.Money(it.value))
        row.cells[5]:SetText(T.Money(it.profit, true))
        row.cells[6]:SetText(it.known and Tr["|cff40ff40Sabes|r"] or Tr["|cff888888—|r"])
        -- Clic: lista de la compra de esta receta (mayúsculas + clic: enlace al chat)
        row:SetScript("OnClick", function(self)
            if IsModifiedClick("CHATLINK") then
                local _, link = T.ItemInfo(r.output)
                if link then ChatEdit_InsertLink(link) end
            elseif T.Extras then
                T.Extras:ShowShopping(r)
            end
        end)
        -- Fondo verde si da beneficio, rojo si pierdes, con una barra de color a la izquierda
        if not row.tint then
            row.tint = row:CreateTexture(nil, "BACKGROUND", nil, 1)
            row.tint:SetAllPoints()
            row.bar = row:CreateTexture(nil, "ARTWORK")
            row.bar:SetPoint("TOPLEFT"); row.bar:SetPoint("BOTTOMLEFT"); row.bar:SetWidth(3)
        end
        if it.profit > 0 then
            row.tint:SetColorTexture(0.3, 0.9, 0.4, 0.13); row.bar:SetColorTexture(0.3, 0.9, 0.4, 0.9)
        else
            row.tint:SetColorTexture(0.95, 0.3, 0.3, 0.13); row.bar:SetColorTexture(0.95, 0.3, 0.3, 0.9)
        end
    end)
end

----------------------------------------------------------------------
-- Página: Subasta (registro de operaciones)
----------------------------------------------------------------------
local ahp = {}
local KINDS = {
    sale    = { "Venta", "|cff40ff40" },
    buy     = { "Compra", "|cffff6060" },
    post    = { "Publicada", "|cff40c0ff" },
    cancel  = { "Cancelada", "|cffff9933" },
    expired = { "Caducada", "|cff999999" },
}
local KIND_FILTERS = {
    { "all", "Todo" }, { "sale", "Ventas" }, { "buy", "Compras" },
    { "post", "Publicadas" }, { "gone", "Canceladas/caducadas" },
}

function UI:BuildAH(p)
    ahp.kind = ButtonGroup(p, KIND_FILTERS, 86, function() UI:Refresh() end)
    ahp.kind.buttons[#ahp.kind.buttons]:SetWidth(150)
    ahp.kind.first:SetPoint("TOPLEFT", 0, 0)
    ahp.kind:Select("all")

    ahp.summary = Text(p, FONT, "RIGHT")
    ahp.summary:SetPoint("TOPRIGHT", 0, -5); ahp.summary:SetWidth(240)

    ahp.list = List(p, {
        { title = Tr["Fecha"], x = 4, w = 70 },
        { title = Tr["Tipo"], x = 76, w = 68 },
        { title = Tr["Objeto"], x = 146, w = 196, icon = true },
        { title = Tr["Cant."], x = 344, w = 40, justify = "RIGHT" },
        { title = Tr["Precio/u"], x = 388, w = 86, justify = "RIGHT" },
        { title = Tr["Total"], x = 478, w = 96, justify = "RIGHT" },
        { title = Tr["Detalle"], x = 584, w = 150 },
    })
    ahp.list.box:SetPoint("TOPLEFT", 0, -50); ahp.list.box:SetPoint("BOTTOMRIGHT", 0, 0)
    -- Línea de pérdidas: fianzas que no vuelven y costes de cancelar
    ahp.losses = Text(p, FONT); ahp.losses:SetPoint("TOPLEFT", 2, -32); ahp.losses:SetPoint("RIGHT", 0, 0)

    ahp.empty = Text(ahp.list.box, "GameFontDisable", "CENTER")
    ahp.empty:SetPoint("CENTER"); ahp.empty:SetWidth(600); ahp.empty:SetWordWrap(true)
    ahp.empty:SetText(Tr["Aún no hay operaciones registradas.\nSe apuntan al publicar, comprar, cancelar, "] ..
        Tr["cuando caduca una subasta y al recoger del correo el oro de tus ventas."])
end

function UI:RefreshAH()
    local filter = ahp.kind.selected
    local showChar = not T.Ledger:GetFilter()
    local data = {}
    local sales, buys, cuts, deposits = 0, 0, 0, 0
    for _, row in ipairs(T.Ledger:AHLog()) do
        local e = row.e
        if e.kind == "sale" then sales = sales + (e.total or 0) - (e.cut or 0); cuts = cuts + (e.cut or 0)
        elseif e.kind == "buy" then buys = buys + (e.total or 0)
        elseif e.kind == "post" then deposits = deposits + (e.deposit or 0) end
        if filter == "all" or e.kind == filter or (filter == "gone" and (e.kind == "cancel" or e.kind == "expired")) then
            data[#data + 1] = row
        end
    end
    ahp.summary:SetText((Tr["Ventas netas |cff40ff40%s|r  ·  Compras |cffff6060%s|r"]):format(T.Money(sales), T.Money(buys)))
    local loss = T.Ledger:AHLosses()
    if loss.unsold > 0 then
        local s = (Tr["|cfff25959Perdido en la subasta: %s|r  ·  %d sin vender (caducadas o canceladas)  ·  fianzas %s  ·  cancelar %s"]):format(
            T.Money(loss.total), loss.unsold, T.Money(loss.deposits), T.Money(loss.fees))
        if sales > 0 then s = s .. (Tr["  ·  |cffaaaaaa%d%% de lo vendido|r"]):format(math.floor(loss.total / sales * 100 + 0.5)) end
        ahp.losses:SetText(s)
    else
        ahp.losses:SetText(Tr["|cff4ce666Sin pérdidas: no se te ha caducado ni has cancelado ninguna subasta.|r"])
    end
    ahp.empty:SetShown(#data == 0)

    ahp.list:SetData(data, function(r, row)
        local e = row.e
        local icon = e.item and select(4, T.ItemInfo(e.item))
        r.itemID = e.item
        r.icon:SetTexture(icon or 134400)
        local k = KINDS[e.kind] or { e.kind, "" }
        k = { Tr[k[1]], k[2] }
        r.cells[1]:SetText(date("%d/%m %H:%M", e.t))
        r.cells[2]:SetText(k[2] .. k[1] .. "|r")
        r.cells[3]:SetText(e.item and T.ItemName(e.item) or e.name or Tr["|cff888888(desconocido)|r"])
        r.cells[4]:SetText(e.qty or (e.kind == "sale" and "|cff888888?|r" or ""))
        r.cells[5]:SetText(e.unit and T.Money(e.unit) or "")
        r.cells[6]:SetText(e.total and T.Money(e.total) or "")
        local d = {}
        if e.kind == "sale" and e.cut then d[#d + 1] = Tr["comisión "] .. T.Money(e.cut) end
        if e.kind == "post" and e.deposit then d[#d + 1] = Tr["fianza "] .. T.Money(e.deposit) end
        local l = loss.byEntry[e]
        if l then
            if l.known then d[#d + 1] = "|cfff25959" .. Tr["fianza perdida "] .. T.Money(l.deposit) .. "|r"
            else d[#d + 1] = "|cff888888" .. Tr["fianza desconocida"] .. "|r" end
            if l.fee > 0 then d[#d + 1] = "|cfff25959" .. Tr["cancelar "] .. T.Money(l.fee) .. "|r" end
        elseif e.fee then d[#d + 1] = Tr["coste "] .. T.Money(e.fee) end
        if showChar then d[#d + 1] = "|cff888888" .. T.Ledger:CharLabel(row.char) .. "|r" end
        r.cells[7]:SetText(table.concat(d, "  ·  "))
    end)
end

----------------------------------------------------------------------
-- Página: Farmeo (sesiones que empiezas y acabas tú)
----------------------------------------------------------------------
local farm = {}

function UI:BuildFarm(p)
    farm.startBtn = Button(p, Tr["Empezar a farmear"], 160, function() T.Farm:Toggle() end)
    farm.startBtn:SetPoint("TOPLEFT", 0, 0)
    farm.pauseBtn = Button(p, Tr["Pausa"], 100, function() T.Farm:TogglePause() end)
    farm.pauseBtn:SetPoint("LEFT", farm.startBtn, "RIGHT", 6, 0)
    farm.status = Text(p, "GameFontNormal", "RIGHT")
    farm.status:SetPoint("TOPRIGHT", 0, -4); farm.status:SetWidth(330)
    -- Objetivo de oro por hora
    local gl = Text(p, FONT); gl:SetPoint("LEFT", farm.pauseBtn, "RIGHT", 14, 0); gl:SetText(Tr["Objetivo"])
    farm.goal = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
    farm.goal:SetSize(46, 20); farm.goal:SetPoint("LEFT", gl, "RIGHT", 8, 0); farm.goal:SetAutoFocus(false)
    local gu = Text(p, "GameFontDisableSmall"); gu:SetPoint("LEFT", farm.goal, "RIGHT", 4, 0); gu:SetText(Tr["oro/h"])
    local function SaveGoal(self)
        self:ClearFocus()
        local n = tonumber((self:GetText() or ""):gsub(",", "."))
        T.Farm:SetGoal(n and n * 10000 or nil)
        UI:RefreshFarm()
    end
    farm.goal:SetScript("OnEnterPressed", SaveGoal)
    farm.goal:SetScript("OnEditFocusLost", SaveGoal)
    farm.goal:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    farm.goal:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(Tr["Objetivo de oro por hora"])
        GameTooltip:AddLine(Tr["El contador te dice si vas por encima o por debajo. Déjalo vacío para quitarlo."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    farm.goal:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local g = T.Farm:Goal()
    farm.goal:SetText(g and ("%g"):format(g / 10000) or "")

    local cw, gap = 102, 7
    farm.cTime   = Card(p, Tr["Tiempo"], 0, cw)
    farm.cGold   = Card(p, Tr["Oro despojado"], (cw + gap), cw)
    farm.cLoot   = Card(p, Tr["Vendido"], (cw + gap) * 2, cw)
    farm.cGather = Card(p, Tr["Gastos"], (cw + gap) * 3, cw)
    farm.cExp    = Card(p, Tr["Cobrado"], (cw + gap) * 4, cw)
    farm.cTotal  = Card(p, Tr["Por vender (est.)"], (cw + gap) * 5, cw)
    farm.cRate   = Card(p, Tr["Cobrado / hora"], (cw + gap) * 6, W - 16 - (cw + gap) * 6)
    CardTip(farm.cLoot, Tr["Vendido"], Tr["Lo que has cobrado vendiendo cosas sacadas en esta sesión (al vendedor o ventas de subasta ya cobradas del correo). Publicar en la subasta no cuenta hasta que se vende."])
    CardTip(farm.cGather, Tr["Gastos"], Tr["Reparaciones, compras al vendedor, fianzas de subasta y cancelaciones durante la sesión."])
    CardTip(farm.cExp, Tr["Cobrado"], Tr["Oro real de la sesión: oro despojado + vendido - gastos."])
    CardTip(farm.cTotal, Tr["Por vender (estimado)"], Tr["Lo que vale, a precios de subasta de hoy, lo que has sacado en la sesión y aún no has vendido. Es una estimación: no es oro hasta que lo vendas."])
    CardTip(farm.cRate, Tr["Cobrado / hora"], Tr["Oro real por hora. En la línea de arriba ves también el total por hora contando lo que tienes por vender."])

    local half = (W - 16 - 8) / 2
    farm.itemsTitle = Text(p, "GameFontNormal"); farm.itemsTitle:SetPoint("TOPLEFT", 0, -92)
    farm.items = List(p, {
        { title = Tr["Objeto"], x = 4, w = 180, icon = true },
        { title = Tr["Cant."], x = 186, w = 50, justify = "RIGHT" },
        { title = Tr["Valor"], x = 240, w = 98, justify = "RIGHT" },
    })
    farm.items.box:SetPoint("TOPLEFT", 0, -110); farm.items.box:SetPoint("BOTTOMLEFT", 0, 0); farm.items.box:SetWidth(half)
    farm.itemsEmpty = Text(farm.items.box, "GameFontDisable", "CENTER")
    farm.itemsEmpty:SetPoint("CENTER"); farm.itemsEmpty:SetWidth(half - 30); farm.itemsEmpty:SetWordWrap(true)

    local ht = Text(p, "GameFontNormal"); ht:SetPoint("TOPLEFT", half + 8, -92); ht:SetText(Tr["Sesiones anteriores"])
    -- Orden del historial
    farm.sort = ButtonGroup(p, { { "recent", Tr["Recientes"] }, { "gold", Tr["Más oro"] }, { "rate", Tr["Oro/hora"] } }, 70, function(key)
        T.settings.farmSort = key
        UI:RefreshFarm()
    end)
    for _, b in ipairs(farm.sort.buttons) do b:SetHeight(18) end
    local lastSB = farm.sort.buttons[#farm.sort.buttons]
    lastSB:ClearAllPoints(); lastSB:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -88)
    for i = #farm.sort.buttons - 1, 1, -1 do
        local b = farm.sort.buttons[i]
        b:ClearAllPoints(); b:SetPoint("RIGHT", farm.sort.buttons[i + 1], "LEFT", -3, 0)
    end
    farm.sort:Select(T.settings.farmSort or "recent")

    -- Borrar: la sesión elegida o todas
    local del = Button(p, Tr["Borrar todas"], 100, function() StaticPopup_Show("STONKS_DELETE_FARMS") end)
    del:SetPoint("BOTTOMRIGHT", 0, 0); del:SetHeight(20)
    farm.delOne = Button(p, Tr["Borrar la elegida"], 130, function()
        if farm.selected then StaticPopup_Show("STONKS_DELETE_FARM") end
    end)
    farm.delOne:SetPoint("RIGHT", del, "LEFT", -6, 0); farm.delOne:SetHeight(20)
    StaticPopupDialogs["STONKS_DELETE_FARM"] = {
        text = Tr["¿Borrar la sesión de farmeo elegida?"],
        button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function()
            if farm.selected then T.Farm:DeleteSession(farm.selected); farm.selected = nil; UI:RefreshFarm() end
        end,
    }
    farm.delHint = Text(p, "GameFontDisableSmall"); farm.delHint:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", half + 8, 5)
    farm.delHint:SetText(Tr["Clic en una sesión para elegirla."])
    StaticPopupDialogs["STONKS_DELETE_FARMS"] = {
        text = Tr["¿Borrar el historial de sesiones de farmeo de los personajes seleccionados?"],
        button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function() farm.selected = nil; T.Farm:DeleteHistory() end,
    }
    farm.hist = List(p, {
        { title = Tr["Fecha"], x = 4, w = 70 },
        { title = Tr["Zona"], x = 76, w = 100 },
        { title = Tr["Cobrado"], x = 178, w = 82, justify = "RIGHT" },
        { title = Tr["Por hora"], x = 262, w = 84, justify = "RIGHT" },
    })
    farm.hist.box:SetPoint("TOPLEFT", half + 8, -110); farm.hist.box:SetPoint("BOTTOMRIGHT", 0, 26)
    farm.histEmpty = Text(farm.hist.box, "GameFontDisable", "CENTER")
    farm.histEmpty:SetPoint("CENTER"); farm.histEmpty:SetWidth(half - 30); farm.histEmpty:SetWordWrap(true)
    farm.histEmpty:SetText(Tr["Aquí aparecerán tus sesiones al terminarlas."])

    -- El cronómetro avanza cada segundo mientras miras la página
    p:SetScript("OnUpdate", function(self, elapsed)
        self.t = (self.t or 0) + elapsed
        if self.t >= 1 then self.t = 0; if T.Farm:IsRunning() then UI:RefreshFarmLive() end end
    end)
end

-- Sesión que se muestra: la elegida en el historial o la que está en marcha
local function ShownFarm()
    if farm.selected then return farm.selected, false end
    return T.Farm:Current(), true
end

function UI:RefreshFarmLive()
    local F = T.Farm
    local f, live = ShownFarm()
    if F:IsActive() then
        farm.startBtn:SetText(Tr["Terminar sesión"])
        farm.pauseBtn:Show()
        farm.pauseBtn:SetText(F:IsRunning() and Tr["Pausa"] or Tr["Reanudar"])
    else
        farm.startBtn:SetText(Tr["Empezar a farmear"])
        farm.pauseBtn:Hide()
    end
    if not f then
        farm.status:SetText(Tr["|cff888888Pulsa «Empezar a farmear» cuando salgas a farmear.|r"])
        for _, c in ipairs({ farm.cTime, farm.cGold, farm.cLoot, farm.cGather, farm.cExp, farm.cTotal, farm.cRate }) do c.value:SetText("—") end
        return
    end
    local v = F:Value(f)
    if live then
        local state = F:IsRunning() and Tr["|cff4ce666En marcha|r"] or Tr["|cffffd100En pausa|r"]
        farm.status:SetText(state .. "  ·  " .. T.Clock(v.secs) .. "  ·  " .. (GetRealZoneText() or "")
            .. (v.perHour and ("  ·  " .. Tr["total estimado "] .. T.Money(v.perHour, true) .. Tr["/h"]) or ""))
    else
        farm.status:SetText((Tr["|cff40c0ffSesión del %s en %s|r  ·  |cffaaaaaa(clic de nuevo para volver a la actual)|r"]):format(
            date("%d/%m %H:%M", f.start), f.zone or "?"))
    end
    farm.cTime.value:SetText(live and T.Clock(v.secs) or T.Duration(v.secs))
    farm.cGold.value:SetText(T.Money(v.gold))
    farm.cLoot.value:SetText(T.Money(v.sold))
    farm.cGather.value:SetText(T.Money(v.exp))
    farm.cExp.value:SetText(T.Money(v.cash, true))
    farm.cTotal.value:SetText("|cffaaaaaa~|r" .. T.Money(v.pending))
    farm.cRate.value:SetText(v.cashPerHour and T.Money(v.cashPerHour, true) or "—")
end

function UI:RefreshFarm()
    self:RefreshFarmLive()
    local f, live = ShownFarm()

    -- Objetos de la sesión mostrada
    farm.itemsTitle:SetText(live and Tr["Lo que llevas en esta sesión"] or Tr["Lo que sacaste en esa sesión"])
    local data = {}
    if f then
        local A = T.Analysis
        for _, src in ipairs({ f.items or {}, f.gather or {} }) do
            for id, n in pairs(src) do
                local v = A:RawValue(id)
                local soldN = math.min(n, (f.soldItems or {})[id] or 0)
                data[#data + 1] = { itemID = id, count = n, sold = soldN, value = (v or 0) * (n - soldN), gather = src == f.gather }
            end
        end
        table.sort(data, function(a, b) return a.value > b.value end)
    end
    farm.itemsEmpty:SetShown(#data == 0)
    farm.itemsEmpty:SetText(f and Tr["Aún no has conseguido objetos en esta sesión."] or Tr["Empieza una sesión y aquí verás todo lo que vas sacando."])
    farm.items:SetData(data, function(row, it)
        local _, _, _, icon = T.ItemInfo(it.itemID)
        row.itemID = it.itemID
        row.icon:SetTexture(icon or 134400)
        row.cells[1]:SetText(T.ItemName(it.itemID) .. (it.gather and " |cff888888" .. Tr["(recolectado)"] .. "|r" or "")
            .. (it.sold > 0 and (" |cff4ce666" .. Tr["(%d vendidos)"] .. "|r"):format(it.sold) or ""))
        row.cells[2]:SetText(it.count)
        row.cells[3]:SetText(T.Money(it.value))
    end)

    -- Historial
    local hist = T.Farm:History()
    local order = farm.sort.selected or "recent"
    if order ~= "recent" then
        local key = {}
        for _, h in ipairs(hist) do
            local v = T.Farm:Value(h.farm)
            key[h] = order == "gold" and v.cash or (v.cashPerHour or -math.huge)
        end
        table.sort(hist, function(a, b) return key[a] > key[b] end)
    end
    farm.delOne:SetEnabled(farm.selected ~= nil)
    farm.histEmpty:SetShown(#hist == 0)
    farm.hist:SetData(hist, function(row, h)
        local hf = h.farm
        local v = T.Farm:Value(hf)
        local sel = farm.selected == hf
        local c = sel and "|cff40c0ff" or ""
        row.cells[1]:SetText(c .. date("%d/%m %H:%M", hf.start) .. (sel and "|r" or ""))
        row.cells[2]:SetText(c .. (hf.zone or "?") .. (sel and "|r" or ""))
        row.cells[3]:SetText(T.Money(v.cash, true))
        row.cells[4]:SetText(v.cashPerHour and T.Money(v.cashPerHour, true) or "—")
        row:SetScript("OnClick", function()
            farm.selected = (farm.selected ~= hf) and hf or nil
            UI:RefreshFarm()
        end)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine((Tr["Sesión del %s"]):format(date("%d/%m %H:%M", hf.start)))
            GameTooltip:AddDoubleLine(Tr["Tiempo"], T.Duration(v.secs), 1, 1, 1, 1, 1, 1)
            if not T.Ledger:GetFilter() then GameTooltip:AddLine(T.Ledger:CharLabel(h.char), 0.7, 0.7, 0.7) end
            GameTooltip:AddDoubleLine(Tr["Oro despojado"], T.Money(v.gold), 1, 1, 1, 1, 1, 1)
            GameTooltip:AddDoubleLine(Tr["Vendido"], T.Money(v.sold), 1, 1, 1, 1, 1, 1)
            GameTooltip:AddDoubleLine(Tr["Gastos"], T.Money(v.exp), 1, 1, 1, 1, 1, 1)
            GameTooltip:AddDoubleLine(Tr["Cobrado"], T.Money(v.cash, true), 1, 0.82, 0, 1, 1, 1)
            GameTooltip:AddDoubleLine(Tr["Por vender (est.)"], T.Money(v.pending), 1, 1, 1, 0.7, 0.7, 0.7)
            GameTooltip:AddDoubleLine(Tr["Total"], T.Money(v.total, true), 1, 0.82, 0, 1, 1, 1)
            GameTooltip:AddLine(Tr["Clic para ver sus objetos."], 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
    end)
end

----------------------------------------------------------------------
-- Mini contador flotante mientras farmeas (se puede mover)
----------------------------------------------------------------------
local tracker
local TRACKER_W, TRACKER_ROWS, TRACKER_ROW_H = 250, 8, 16

local function BuildTracker()
    tracker = Panel(UIParent, 0.05, 0.05, 0.07, 0.9)
    tracker:SetSize(TRACKER_W, 120)
    tracker:SetFrameStrata("MEDIUM")
    tracker:SetMovable(true); tracker:EnableMouse(true); tracker:SetClampedToScreen(true)
    tracker:RegisterForDrag("LeftButton")
    tracker:SetScript("OnDragStart", tracker.StartMoving)
    tracker:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        T.settings.farmTracker = { point, rel, x, y }
    end)
    local pos = T.settings.farmTracker
    if pos then tracker:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else tracker:SetPoint("TOP", 0, -120) end

    tracker.title = Text(tracker, "GameFontNormalSmall"); tracker.title:SetPoint("TOPLEFT", 8, -7)
    tracker.clock = Text(tracker, "GameFontHighlight", "RIGHT"); tracker.clock:SetPoint("TOPRIGHT", -26, -6)
    local close = CreateFrame("Button", nil, tracker, "UIPanelCloseButton")
    close:SetSize(20, 20); close:SetPoint("TOPRIGHT", -3, -3)
    close:SetScript("OnClick", function() GameTooltip:Hide(); T.Farm:Close() end)
    close:SetScript("OnEnter", function(self)
        local f = T.Farm:Current()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(Tr["Cerrar"])
        GameTooltip:AddLine(f and f.auto and Tr["Termina y guarda la sesión, y las rutas dejan de abrir el contador."]
            or Tr["Quita el contador de la pantalla. La sesión sigue en marcha."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    close:SetScript("OnLeave", function() GameTooltip:Hide() end)
    tracker.close = close
    -- Cobrado (oro de verdad) y Estimado (lo que vale lo que llevas por vender)
    tracker.cashL = Text(tracker, FONT); tracker.cashL:SetPoint("TOPLEFT", 8, -24)
    tracker.cashV = Text(tracker, FONT, "RIGHT"); tracker.cashV:SetPoint("TOPRIGHT", -8, -24)
    tracker.estL = Text(tracker, FONT); tracker.estL:SetPoint("TOPLEFT", 8, -39)
    tracker.estV = Text(tracker, FONT, "RIGHT"); tracker.estV:SetPoint("TOPRIGHT", -8, -39)
    tracker.rateL = Text(tracker, FONT); tracker.rateL:SetPoint("TOPLEFT", 8, -54)
    tracker.rateV = Text(tracker, FONT, "RIGHT"); tracker.rateV:SetPoint("TOPRIGHT", -8, -54)
    tracker.goalL = Text(tracker, FONT); tracker.goalL:SetPoint("TOPLEFT", 8, -69)
    tracker.goalV = Text(tracker, FONT, "RIGHT"); tracker.goalV:SetPoint("TOPRIGHT", -8, -69)
    tracker.goalL:SetText(Tr["Objetivo"])
    tracker.cashL:SetText(Tr["Cobrado"])
    tracker.estL:SetText("|cffaaaaaa" .. Tr["Estimado"] .. "|r")
    tracker.rateL:SetText(Tr["Por hora"])

    -- Lista de lo que llevas farmeado
    tracker.sep = tracker:CreateTexture(nil, "ARTWORK")
    T.Skin:Tint(tracker.sep, 0.6, "sep"); tracker.sep:SetHeight(1)
    tracker.sep:SetPoint("TOPLEFT", 8, -71); tracker.sep:SetPoint("TOPRIGHT", -8, -71)
    tracker.rows = {}
    for i = 1, TRACKER_ROWS + 1 do
        local l = Text(tracker, FONT); l:SetPoint("TOPLEFT", 8, -76 - (i - 1) * TRACKER_ROW_H); l:SetWidth(TRACKER_W - 90)
        local r = Text(tracker, FONT, "RIGHT"); r:SetPoint("TOPRIGHT", -8, -76 - (i - 1) * TRACKER_ROW_H)
        tracker.rows[i] = { l = l, r = r }
    end
    tracker.empty = Text(tracker, "GameFontDisableSmall"); tracker.empty:SetPoint("TOPLEFT", 8, -77)
    tracker.empty:SetText(Tr["Aún no has conseguido nada."])

    local pause = Button(tracker, Tr["Pausa"], 58, function() T.Farm:TogglePause() end)
    pause:SetSize(58, 18); pause:SetPoint("BOTTOMRIGHT", -46, 5)
    tracker.pause = pause
    local stop = Button(tracker, Tr["Fin"], 38, function() T.Farm:Stop() end)
    stop:SetSize(38, 18); stop:SetPoint("BOTTOMRIGHT", -6, 5)
    tracker:SetScript("OnMouseUp", function(_, btn) if btn == "RightButton" then UI:Show("farm") end end)
    tracker:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(Tr["Sesión de farmeo"])
        GameTooltip:AddLine(Tr["Arrastra para moverlo. Clic derecho: abrir el panel."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    tracker:SetScript("OnLeave", function() GameTooltip:Hide() end)

    tracker:SetScript("OnUpdate", function(self, elapsed)
        self.t = (self.t or 0) + elapsed
        if self.t >= 1 then self.t = 0; UI:UpdateTracker() end
    end)
end

-- Lo conseguido en la sesión, de más a menos valor: { id, n, value }
local function FarmItems(f)
    local A = T.Analysis
    local got = {}
    for id, n in pairs(f.items or {}) do got[id] = (got[id] or 0) + n end
    for id, n in pairs(f.gather or {}) do got[id] = (got[id] or 0) + n end
    local list = {}
    for id, n in pairs(got) do
        local left = n - ((f.soldItems or {})[id] or 0)
        local unit = A:RawValue(id)
        list[#list + 1] = { id = id, n = n, value = unit and math.max(0, left) * unit or nil, sold = left <= 0 }
    end
    table.sort(list, function(a, b)
        if (a.value or 0) ~= (b.value or 0) then return (a.value or 0) > (b.value or 0) end
        return a.n > b.n
    end)
    return list
end

function UI:UpdateTracker()
    local F = T.Farm
    if not F or not F:IsActive() or T.settings.farmTrackerHidden or F:Current().hidden then
        if tracker then tracker:Hide() end
        return
    end
    if not tracker then BuildTracker() end
    local v = F:Value(F:Current())
    tracker.title:SetText(F:IsRunning() and Tr["|cff4ce666Farmeando|r"] or Tr["|cffffd100En pausa|r"])
    tracker.clock:SetText(T.Clock(v.secs))
    tracker.cashV:SetText(T.Money(v.cash, true))
    tracker.estV:SetText("|cffaaaaaa" .. T.Money(v.pending) .. "|r")
    if v.cashPerHour then
        tracker.rateV:SetText(T.Money(v.cashPerHour, true) .. "  |cffaaaaaa(~" .. T.Money(v.perHour or 0) .. ")|r")
    else
        tracker.rateV:SetText("|cff888888" .. Tr["calculando..."] .. "|r")
    end

    -- Objetivo: % del ritmo total (contando lo estimado)
    local goal = F:Goal()
    local top = goal and 91 or 76
    tracker.goalL:SetShown(goal ~= nil); tracker.goalV:SetShown(goal ~= nil)
    if goal then
        if v.perHour then
            local pct = math.floor(v.perHour / goal * 100 + 0.5)
            local c = pct >= 100 and "|cff4ce666" or pct >= 70 and "|cffffd100" or "|cfff25959"
            tracker.goalV:SetText(c .. pct .. "%|r |cffaaaaaa" .. Tr["de"] .. " " .. T.Money(goal) .. Tr["/h"] .. "|r")
        else
            tracker.goalV:SetText("|cffaaaaaa" .. T.Money(goal) .. Tr["/h"] .. "|r")
        end
    end
    if tracker.top ~= top then
        tracker.top = top
        tracker.sep:ClearAllPoints()
        tracker.sep:SetPoint("TOPLEFT", 8, -(top - 5)); tracker.sep:SetPoint("TOPRIGHT", -8, -(top - 5))
        for i, row in ipairs(tracker.rows) do
            row.l:ClearAllPoints(); row.l:SetPoint("TOPLEFT", 8, -top - (i - 1) * TRACKER_ROW_H)
            row.r:ClearAllPoints(); row.r:SetPoint("TOPRIGHT", -8, -top - (i - 1) * TRACKER_ROW_H)
        end
        tracker.empty:ClearAllPoints(); tracker.empty:SetPoint("TOPLEFT", 8, -(top + 1))
    end

    local items = FarmItems(F:Current())
    local shown = math.min(#items, TRACKER_ROWS)
    for i, row in ipairs(tracker.rows) do
        local it = items[i]
        if i <= shown and it then
            local _, _, _, icon = T.ItemInfo(it.id)
            local ic = icon and ("|T" .. icon .. ":14:14:0:0:64:64:5:59:5:59|t ") or ""
            row.l:SetText(ic .. T.ItemName(it.id) .. " |cffaaaaaax" .. it.n .. "|r")
            if it.sold then row.r:SetText("|cff4ce666" .. Tr["vendido"] .. "|r")
            else row.r:SetText(it.value and ("|cffaaaaaa" .. T.Money(it.value) .. "|r") or "|cff888888—|r") end
            row.l:Show(); row.r:Show()
        elseif i == shown + 1 and #items > shown then
            row.l:SetText((Tr["|cff888888y %d más...|r"]):format(#items - shown)); row.r:SetText("")
            row.l:Show(); row.r:Show()
        else
            row.l:Hide(); row.r:Hide()
        end
    end
    tracker.empty:SetShown(#items == 0)
    local lines = math.max(1, shown + (#items > shown and 1 or 0))
    tracker:SetHeight(top + lines * TRACKER_ROW_H + 30)
    tracker.pause:SetText(F:IsRunning() and Tr["Pausa"] or Tr["Seguir"])
    tracker:Show()
end

-- Resumen de la sesión al terminarla
local summary
local function BuildSummary()
    local f = Panel(UIParent, 0.05, 0.05, 0.07, 0.97)
    f:SetSize(340, 330); f:SetPoint("CENTER", 0, 80)
    f:SetFrameStrata("DIALOG"); f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    _G.StonksForeverFarmSummary = f
    tinsert(UISpecialFrames, "StonksForeverFarmSummary")
    f.title = Text(f, "GameFontNormalLarge"); f.title:SetPoint("TOPLEFT", 12, -10)
    f.title:SetText(Tr["Sesión terminada"])
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", 2, 2)
    f.sub = Text(f, "GameFontDisableSmall"); f.sub:SetPoint("TOPLEFT", 12, -32); f.sub:SetWidth(310)
    f.lines = {}
    for i = 1, 6 do
        local l = Text(f, FONT); l:SetPoint("TOPLEFT", 14, -50 - (i - 1) * 16)
        local r = Text(f, FONT, "RIGHT"); r:SetPoint("TOPRIGHT", -14, -50 - (i - 1) * 16)
        f.lines[i] = { l = l, r = r }
    end
    local it = Text(f, "GameFontNormal"); it:SetPoint("TOPLEFT", 12, -152); it:SetText(Tr["Lo mejor de la sesión"])
    f.items = {}
    for i = 1, 6 do
        local l = Text(f, FONT); l:SetPoint("TOPLEFT", 14, -172 - (i - 1) * 17); l:SetWidth(220)
        local r = Text(f, FONT, "RIGHT"); r:SetPoint("TOPRIGHT", -14, -172 - (i - 1) * 17)
        f.items[i] = { l = l, r = r }
    end
    local view = Button(f, Tr["Ver en Sesiones"], 130, function() f:Hide(); UI:Show("farm") end)
    view:SetPoint("BOTTOMLEFT", 12, 10)
    local ok = Button(f, Tr["Cerrar"], 90, function() f:Hide() end)
    ok:SetPoint("BOTTOMRIGHT", -12, 10)
    return f
end

function UI:ShowFarmSummary(fs)
    if not fs or (fs.secs or 0) < 60 then return end
    summary = summary or BuildSummary()
    local F = T.Farm
    local v = F:Value(fs)
    summary.sub:SetText((fs.zone or "?") .. "  ·  " .. T.Duration(fs.secs))
    local avg = F:AverageRate(fs)
    local zoneAvg = fs.zone and F:AverageRate(fs, fs.zone)
    local goal = F:Goal()
    local rows = {
        { Tr["Cobrado"], T.Money(v.cash, true) },
        { Tr["Por vender (est.)"], "|cffaaaaaa" .. T.Money(v.pending) .. "|r" },
        { Tr["Total"], T.Money(v.total, true) },
        { Tr["Por hora"], v.perHour and T.Money(v.perHour, true) or "—" },
    }
    local function Compare(label, ref)
        if not ref or not v.perHour then return end
        local d = v.perHour - ref
        local pct = ref > 0 and math.floor(d / ref * 100 + 0.5) or 0
        rows[#rows + 1] = { label, T.Money(ref) .. Tr["/h"] .. "  " .. (d >= 0 and "|cff4ce666+" or "|cfff25959") .. pct .. "%|r" }
    end
    if goal then Compare(Tr["Tu objetivo"], goal) end
    if zoneAvg then Compare(Tr["Tu media en esta zona"], zoneAvg) elseif avg then Compare(Tr["Tu media"], avg) end
    for i, line in ipairs(summary.lines) do
        local r = rows[i]
        line.l:SetText(r and ("|cffaaaaaa" .. r[1] .. "|r") or "")
        line.r:SetText(r and r[2] or "")
    end
    local items = FarmItems(fs)
    for i, line in ipairs(summary.items) do
        local e = items[i]
        if e then
            local _, _, _, icon = T.ItemInfo(e.id)
            line.l:SetText((icon and ("|T" .. icon .. ":14:14:0:0:64:64:5:59:5:59|t ") or "") .. T.ItemName(e.id) .. " |cffaaaaaax" .. e.n .. "|r")
            line.r:SetText(e.value and T.Money(e.value) or (e.sold and ("|cff4ce666" .. Tr["vendido"] .. "|r") or ""))
        else
            line.l:SetText(i == 1 and ("|cff888888" .. Tr["Nada que destacar."] .. "|r") or ""); line.r:SetText("")
        end
    end
    summary:Show()
end
T:Listen("FARM_STOPPED", function(fs) UI:ShowFarmSummary(fs) end)

T:Listen("FARM_UPDATED", function()
    UI:UpdateTracker()
    if UI.page == "farm" then UI:Refresh() end
end)
T:OnInit(function() C_Timer.After(1, function() UI:UpdateTracker() end) end)

----------------------------------------------------------------------
-- Página: Todos tus personajes
----------------------------------------------------------------------
local chars = {}

function UI:BuildChars(p)
    local t = Text(p, "GameFontNormal"); t:SetPoint("TOPLEFT", 0, -4)
    t:SetText(Tr["Cuenta: todos tus personajes"])
    local hint = Text(p, "GameFontDisableSmall", "RIGHT"); hint:SetPoint("TOPRIGHT", 0, -6)
    hint:SetText(Tr["Clic en un personaje para ver su balance."])

    local cw, gap = 182, 8
    chars.cGold  = Card(p, Tr["Oro total"], 0, cw)
    chars.cCount = Card(p, Tr["Valor de la cuenta"], (cw + gap), cw)
    CardTip(chars.cCount, Tr["Valor de la cuenta"], Tr["El oro de todos tus personajes más lo que valen sus objetos (bolsas y banco) a precio de hoy. El banco de cada personaje se apunta al abrirlo."])
    chars.cToday = Card(p, Tr["Neto hoy"], (cw + gap) * 2, cw)
    chars.cWeek  = Card(p, Tr["Neto 7 días"], (cw + gap) * 3, W - 16 - (cw + gap) * 3)

    chars.list = List(p, {
        { title = Tr["Personaje"], x = 4, w = 170 },
        { title = Tr["Nivel"], x = 176, w = 40, justify = "RIGHT" },
        { title = Tr["Oro"], x = 220, w = 110, justify = "RIGHT" },
        { title = Tr["Objetos"], x = 334, w = 100, justify = "RIGHT" },
        { title = Tr["Neto hoy"], x = 438, w = 90, justify = "RIGHT" },
        { title = Tr["Neto 7 días"], x = 532, w = 90, justify = "RIGHT" },
        { title = Tr["Última vez"], x = 626, w = 98, justify = "RIGHT" },
    }, 24)
    chars.list.box:SetPoint("TOPLEFT", 0, -92); chars.list.box:SetPoint("BOTTOMRIGHT", 0, 0)
end

local function Signed(v)
    if v == 0 then return "|cff888888" .. T.Money(0) .. "|r" end
    return T.Money(v, true)
end

function UI:RefreshChars()
    local L = T.Ledger
    local list = L:AllChars()
    local gold, today, week, items = 0, 0, 0, 0
    local I = T.Inventory
    for _, c in ipairs(list) do
        gold = gold + c.money; today = today + c.today; week = week + c.week
        c.items, c.hasBank = I:Value(T.db.chars[c.key])
        items = items + c.items
    end
    chars.cGold.value:SetText(T.Money(gold))
    chars.cCount.value:SetText(T.Money(gold + items))
    chars.cToday.value:SetText(Signed(today))
    chars.cWeek.value:SetText(Signed(week))

    chars.list:SetData(list, function(row, c)
        row.cells[1]:SetText(ClassName(c.key, c.class) .. (c.me and Tr[" |cff4ce666(conectado)|r"] or ""))
        row.cells[2]:SetText(c.level or "?")
        row.cells[3]:SetText(T.Money(c.money))
        row.cells[4]:SetText(T.Money(c.items or 0) .. (c.hasBank and "" or " |cff888888*|r"))
        row.cells[5]:SetText(Signed(c.today))
        row.cells[6]:SetText(Signed(c.week))
        row.cells[7]:SetText(c.me and Tr["ahora"] or T.Ago(c.lastSeen))
        row:SetScript("OnClick", function()
            L:SetFilter(c.key)
            UI:UpdateCharPicker()
            UI:ShowPage("balance")
        end)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(ClassName(c.key, c.class))
            GameTooltip:AddLine(Tr["Clic para ver su balance."], 0.7, 0.7, 0.7)
            if not c.me then GameTooltip:AddLine(Tr["Sus datos se actualizan al cerrar sesión con él."], 0.6, 0.6, 0.6, true) end
            if not c.hasBank then GameTooltip:AddLine(Tr["* Sin su banco: abre el banco con este personaje para contarlo."], 0.6, 0.6, 0.6, true) end
            GameTooltip:Show()
        end)
    end)
end

----------------------------------------------------------------------
-- Página: Estadísticas (tu viaje monetario)
----------------------------------------------------------------------
local stats = {}

local function DayText(key)
    local y, m, d = (key or ""):match("^%d%d(%d%d)-(%d+)-(%d+)$")
    if not y then return "" end
    return ("%s/%s/%s"):format(d, m, y)
end

local function DateText(t) return t and date("%d/%m/%y", t) or "" end

local function RecCard(p, label, col, row, cw)
    local c = Panel(p, 0.06, 0.06, 0.085, 0.95, "card")
    c:SetSize(cw, 64); c:SetPoint("TOPLEFT", col * (cw + 8), -96 - row * 72)
    c.label = Text(c, "GameFontNormalSmall"); c.label:SetPoint("TOPLEFT", 9, -8); c.label:SetText(label)
    c.value = Text(c, "GameFontHighlightLarge"); c.value:SetPoint("TOPLEFT", 9, -24); c.value:SetWidth(cw - 18)
    c.sub = Text(c, "GameFontDisableSmall"); c.sub:SetPoint("BOTTOMLEFT", 9, 8); c.sub:SetWidth(cw - 18)
    return c
end

local function SetRec(c, value, sub)
    c.value:SetText(value or "|cff666666—|r")
    c.sub:SetText(sub or "")
end

function UI:BuildStats(p)
    local t = Text(p, "GameFontNormal"); t:SetPoint("TOPLEFT", 0, -4)
    t:SetText(Tr["Tu viaje monetario"])
    stats.since = Text(p, "GameFontDisableSmall", "RIGHT"); stats.since:SetPoint("TOPRIGHT", 0, -6); stats.since:SetWidth(420)

    local tw, tgap = 185, 8
    stats.cInc  = Card(p, Tr["Ganado en total"], 0, tw)
    stats.cExp  = Card(p, Tr["Gastado en total"], (tw + tgap), tw)
    stats.cNet  = Card(p, Tr["Neto total"], (tw + tgap) * 2, tw)
    stats.cAvg  = Card(p, Tr["Media por día jugado"], (tw + tgap) * 3, W - 16 - (tw + tgap) * 3)

    local cw = (W - 16 - 16) / 3
    stats.maxGold  = RecCard(p, Tr["Mayor cantidad de oro"], 0, 0, cw)
    stats.bestDay  = RecCard(p, Tr["Mejor día"], 1, 0, cw)
    stats.worstDay = RecCard(p, Tr["Peor día"], 2, 0, cw)
    stats.bigIn    = RecCard(p, Tr["Mayor ingreso de golpe"], 0, 1, cw)
    stats.bigOut   = RecCard(p, Tr["Gasto más grande"], 1, 1, cw)
    stats.streak   = RecCard(p, Tr["Racha de días en positivo"], 2, 1, cw)
    stats.bestSale = RecCard(p, Tr["Mejor venta en subasta"], 0, 2, cw)
    stats.bigBuy   = RecCard(p, Tr["Mayor compra en subasta"], 1, 2, cw)
    stats.topSold  = RecCard(p, Tr["Lo que más oro te ha dado en subasta"], 2, 2, cw)
    stats.bestFarm = RecCard(p, Tr["Mejor sesión de farmeo"], 0, 3, cw)
    stats.topInc   = RecCard(p, Tr["Tu principal fuente de oro"], 1, 3, cw)
    stats.topExp   = RecCard(p, Tr["En lo que más gastas"], 2, 3, cw)

    local note = Text(p, "GameFontDisableSmall"); note:SetPoint("BOTTOMLEFT", 0, 2)
    note:SetText(Tr["No cuenta el oro que pasas entre tus personajes por correo o banco de hermandad."])
end

function UI:RefreshStats()
    local L = T.Ledger
    local s = L:Stats()
    local showChar = not L:GetFilter()
    local function Who(ck) return showChar and ck and ("  ·  " .. L:CharLabel(ck)) or "" end
    local function Cat(list, k) return Tr[(list and list[k]) or k or "?"] end

    stats.since:SetText(s.firstDay and (Tr["Desde el %s  ·  %d días con datos"]):format(DayText(s.firstDay), s.days) or "")
    stats.cInc.value:SetText(T.Money(s.lifeInc))
    stats.cExp.value:SetText(T.Money(s.lifeExp))
    stats.cNet.value:SetText(T.Money(s.lifeInc - s.lifeExp, true))
    stats.cAvg.value:SetText(s.days > 0 and T.Money((s.lifeInc - s.lifeExp) / s.days, true) or "—")

    if s.maxGold then SetRec(stats.maxGold, T.Money(s.maxGold.v), DateText(s.maxGold.t)) else SetRec(stats.maxGold) end
    if s.bestDay then SetRec(stats.bestDay, T.Money(s.bestDay.v, true), DayText(s.bestDay.key)) else SetRec(stats.bestDay) end
    if s.worstDay then SetRec(stats.worstDay, T.Money(s.worstDay.v, true), DayText(s.worstDay.key))
    else SetRec(stats.worstDay, "|cff4ce666" .. Tr["Ninguno"] .. "|r", Tr["Aún no has tenido un día en negativo."]) end

    if s.bigIn then SetRec(stats.bigIn, T.Money(s.bigIn.v), Cat(L.INCOME, s.bigIn.cat) .. "  ·  " .. DateText(s.bigIn.t) .. Who(s.bigIn.char))
    else SetRec(stats.bigIn, nil, Tr["Se apunta desde esta versión."]) end
    if s.bigOut then SetRec(stats.bigOut, T.Money(s.bigOut.v), Cat(L.EXPENSE, s.bigOut.cat) .. "  ·  " .. DateText(s.bigOut.t) .. Who(s.bigOut.char))
    else SetRec(stats.bigOut, nil, Tr["Se apunta desde esta versión."]) end
    SetRec(stats.streak, (Tr["%d días"]):format(s.bestStreak or 0), (Tr["Racha actual: %d"]):format(s.streak or 0))

    local function ItemTxt(e) return e.item and T.ItemName(e.item) or e.name or "?" end
    local function QtyTxt(e)
        if not e.qty then return " |cff888888" .. Tr["(cantidad desconocida)"] .. "|r" end
        if e.qty > 1 then return (" x%d |cff888888(%s c/u)|r"):format(e.qty, T.Money(e.total / e.qty)) end
        return ""
    end
    if s.bestSale then SetRec(stats.bestSale, T.Money(s.bestSale.total), ItemTxt(s.bestSale) .. QtyTxt(s.bestSale) .. "  ·  " .. DateText(s.bestSale.t))
    else SetRec(stats.bestSale) end
    if s.bigBuy then SetRec(stats.bigBuy, T.Money(s.bigBuy.total), (s.bigBuy.item and T.ItemName(s.bigBuy.item) or Tr["Compra"]) .. "  ·  " .. DateText(s.bigBuy.t))
    else SetRec(stats.bigBuy) end
    if s.topSold then
        local name = type(s.topSold.key) == "number" and T.ItemName(s.topSold.key) or tostring(s.topSold.key)
        SetRec(stats.topSold, name, T.Money(s.topSold.v) .. (Tr["  ·  %d ventas en total"]):format(s.salesCount))
    else SetRec(stats.topSold) end
    if s.bestFarm then
        SetRec(stats.bestFarm, T.Money(s.bestFarm.perHour, true) .. Tr["/h"], (s.bestFarm.zone or "?") .. "  ·  " .. T.Duration(s.bestFarm.secs) .. "  ·  " .. DateText(s.bestFarm.t))
    else SetRec(stats.bestFarm, nil, Tr["Haz una sesión de 10 min o más en Sesiones."]) end
    local inc, exp = s.lifeInc > 0 and s.lifeInc or 1, s.lifeExp > 0 and s.lifeExp or 1
    if s.topInc then
        local tot = 0; for _, v in pairs(s.catInc) do tot = tot + v end
        SetRec(stats.topInc, Cat(L.INCOME, s.topInc.cat), (Tr["%s  ·  %d%% de lo que ganas"]):format(T.Money(s.topInc.v), math.floor(s.topInc.v / math.max(1, tot) * 100 + 0.5)))
    else SetRec(stats.topInc) end
    if s.topExp then
        local tot = 0; for _, v in pairs(s.catExp) do tot = tot + v end
        SetRec(stats.topExp, Cat(L.EXPENSE, s.topExp.cat), (Tr["%s  ·  %d%% de lo que gastas"]):format(T.Money(s.topExp.v), math.floor(s.topExp.v / math.max(1, tot) * 100 + 0.5)))
    else SetRec(stats.topExp) end
end

----------------------------------------------------------------------
-- Página: Consejos (qué farmear)
----------------------------------------------------------------------
local tips = {}
local TIP_COLORS = { good = "|cff4ce666", bad = "|cfff25959", info = "|cff40c0ff", muted = "|cffaaaaaa" }

local function Duration(secs)
    local h, m = math.floor(secs / 3600), math.floor((secs % 3600) / 60)
    if h > 0 then return ("%d h %02d min"):format(h, m) end
    return ("%d min"):format(m)
end

function UI:BuildTips(p)
    -- Cuadro de consejos
    local box = Panel(p, 0.04, 0.06, 0.05, 0.9)
    box:SetPoint("TOPLEFT", 0, 0); box:SetPoint("TOPRIGHT", 0, 0); box:SetHeight(158)
    T.Skin:Edge(box, { 0.3, 0.9, 0.4 })
    local title = Text(box, "GameFontNormal"); title:SetPoint("TOPLEFT", 10, -8)
    title:SetText(Tr["Qué te renta farmear"])
    tips.text = Text(box, FONT); tips.text:SetPoint("TOPLEFT", 10, -28); tips.text:SetPoint("RIGHT", -10, 0)
    tips.text:SetWordWrap(true); tips.text:SetJustifyV("TOP"); tips.text:SetSpacing(3)

    local half = (W - 16 - 8) / 2

    -- Tus zonas
    local zt = Text(p, "GameFontNormal"); zt:SetPoint("TOPLEFT", 0, -170); zt:SetText(Tr["Tus zonas (oro + botín por hora)"])
    tips.zones = List(p, {
        { title = Tr["Zona"], x = 4, w = 120 },
        { title = Tr["Tiempo"], x = 126, w = 62, justify = "RIGHT" },
        { title = Tr["Por hora"], x = 190, w = 80, justify = "RIGHT" },
        { title = Tr["Total"], x = 272, w = 66, justify = "RIGHT" },
    })
    tips.zones.box:SetPoint("TOPLEFT", 0, -188); tips.zones.box:SetPoint("BOTTOMLEFT", 0, 22); tips.zones.box:SetWidth(half)
    -- Filtro: todo, solo zonas abiertas o solo mazmorras
    tips.zoneFilter = ButtonGroup(p, { { "all", Tr["Todo"] }, { "zones", Tr["Zonas"] }, { "dungeons", Tr["Mazmorras"] } }, 72, function(key)
        T.settings.zoneFilter = key
        UI:Refresh()
    end)
    for _, b in ipairs(tips.zoneFilter.buttons) do b:SetHeight(18) end
    local lastZB = tips.zoneFilter.buttons[#tips.zoneFilter.buttons]
    lastZB:ClearAllPoints(); lastZB:SetPoint("TOPRIGHT", p, "TOPLEFT", half, -166)
    for i = #tips.zoneFilter.buttons - 1, 1, -1 do
        local b = tips.zoneFilter.buttons[i]
        b:ClearAllPoints(); b:SetPoint("RIGHT", tips.zoneFilter.buttons[i + 1], "LEFT", -3, 0)
    end
    tips.zoneFilter:Select(T.settings.zoneFilter or "all")
    tips.zonesEmpty = Text(tips.zones.box, "GameFontDisable", "CENTER")
    tips.zonesEmpty:SetPoint("CENTER"); tips.zonesEmpty:SetWidth(half - 30); tips.zonesEmpty:SetWordWrap(true)
    tips.zonesEmpty:SetText(Tr["Aún no hay datos. Se mide el tiempo que pasas en cada zona (fuera de ciudades y sin estar ausente) y lo que sacas en ella."])

    local reset = Button(p, Tr["Borrar zonas"], 110, function()
        StaticPopup_Show("STONKS_RESET_ZONES")
    end)
    reset:SetPoint("BOTTOMLEFT", 0, -2); reset:SetHeight(20)
    StaticPopupDialogs["STONKS_RESET_ZONES"] = {
        text = Tr["¿Borrar las estadísticas de zonas de los personajes seleccionados?"],
        button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function() T.Ledger:ResetZones() end,
    }
    local note = Text(p, "GameFontDisableSmall"); note:SetPoint("LEFT", reset, "RIGHT", 8, 0)
    note:SetText(Tr["Fiable a partir de 15 min en la zona.  |cffc69cffMorado|r: mazmorra.  Sin capitales."])

    -- Derecha: Materiales o Reventa de vendedor
    tips.right = ButtonGroup(p, { { "mats", Tr["Materiales"] }, { "flips", Tr["Reventa"] },
        { "top", Tr["Top"] } }, 72, function() UI:Refresh() end)
    tips.right.first:SetPoint("TOPLEFT", half + 8, -164)
    tips.right:Select("mats")
    for _, b in ipairs(tips.right.buttons) do b:SetHeight(20) end
    tips.mats = List(p, {
        { title = Tr["Material"], x = 4, w = 140, icon = true },
        { title = Tr["Dónde / requisito"], x = 146, w = 118 },
        { title = Tr["Precio/u"], x = 266, w = 80, justify = "RIGHT" },
    })
    tips.mats.box:SetPoint("TOPLEFT", half + 8, -212); tips.mats.box:SetPoint("BOTTOMRIGHT", 0, 22)
    -- Cabecera de Materiales: zona actual con su nivel, y filtro Esta zona / Todos
    tips.matsHead = Text(p, FONT); tips.matsHead:SetPoint("TOPLEFT", half + 10, -194); tips.matsHead:SetWidth(half - 150)
    tips.matsFilter = ButtonGroup(p, { { "zone", Tr["Esta zona"] }, { "all", Tr["Todos"] } }, 70, function(key)
        T.settings.matsFilter = key
        UI:Refresh()
    end)
    for _, b in ipairs(tips.matsFilter.buttons) do b:SetHeight(18) end
    tips.matsFilter.buttons[2]:ClearAllPoints()
    tips.matsFilter.buttons[2]:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -190)
    tips.matsFilter.buttons[1]:ClearAllPoints()
    tips.matsFilter.buttons[1]:SetPoint("RIGHT", tips.matsFilter.buttons[2], "LEFT", -4, 0)
    tips.matsFilter:Select(T.settings.matsFilter == "all" and "all" or "zone")
    T:On("ZONE_CHANGED_NEW_AREA", function() if UI.page == "tips" then UI:Refresh() end end)
    tips.flips = List(p, {
        { title = Tr["Objeto"], x = 4, w = 104, icon = true },
        { title = Tr["Compra"], x = 110, w = 68, justify = "RIGHT" },
        { title = Tr["Subasta"], x = 180, w = 82, justify = "RIGHT" },
        { title = Tr["Ganancia/u"], x = 264, w = 82, justify = "RIGHT" },
    })
    tips.flips.box:SetPoint("TOPLEFT", half + 8, -212); tips.flips.box:SetPoint("BOTTOMRIGHT", 0, 22)
    -- Casilla para esconder lo que no compensa revender
    tips.flipsHide = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    tips.flipsHide:SetSize(22, 22); tips.flipsHide:SetPoint("TOPLEFT", half + 6, -188)
    local hideLabel = tips.flipsHide.Text or tips.flipsHide.text or Text(tips.flipsHide, FONT)
    if not tips.flipsHide.Text and not tips.flipsHide.text then hideLabel:SetPoint("LEFT", tips.flipsHide, "RIGHT", 2, 0) end
    hideLabel:SetText(Tr["Ocultar las que no compensan"])
    tips.flipsHide:SetChecked(T.settings.hideBadFlips and true or false)
    tips.flipsHide:SetScript("OnClick", function(self)
        T.settings.hideBadFlips = self:GetChecked() and true or nil
        UI:Refresh()
    end)
    tips.flipsCount = Text(p, "GameFontDisableSmall", "RIGHT"); tips.flipsCount:SetPoint("TOPRIGHT", 0, -194)
    tips.flipsEmpty = Text(tips.flips.box, "GameFontDisable", "CENTER")
    tips.flipsEmpty:SetPoint("CENTER"); tips.flipsEmpty:SetWidth(half - 40); tips.flipsEmpty:SetWordWrap(true)
    tips.top = List(p, {
        { title = Tr["Objeto"], x = 4, w = 132, icon = true },
        { title = Tr["Precio/u"], x = 138, w = 118, justify = "RIGHT" },
        { title = Tr["En venta"], x = 260, w = 36, justify = "RIGHT" },
        { title = Tr["Visto"], x = 300, w = 46, justify = "RIGHT" },
    })
    tips.top.box:SetPoint("TOPLEFT", half + 8, -188); tips.top.box:SetPoint("BOTTOMRIGHT", 0, 22)
    tips.topEmpty = Text(tips.top.box, "GameFontDisable", "CENTER")
    tips.topEmpty:SetPoint("CENTER"); tips.topEmpty:SetWidth(half - 40); tips.topEmpty:SetWordWrap(true)
    tips.topEmpty:SetText(Tr["Escanea la subasta y aquí verás lo más caro que hay a la venta."])
    tips.legend = Text(p, "GameFontDisableSmall", "RIGHT"); tips.legend:SetPoint("BOTTOMRIGHT", 0, 4); tips.legend:SetWidth(half)
end

----------------------------------------------------------------------
-- Chollos: lo barato del último escaneo y los objetos que sigues
----------------------------------------------------------------------
local deals = {}
function UI:BuildDeals(p)
    deals.mode = ButtonGroup(p, { { "deals", Tr["Chollos"] }, { "watch", Tr["Seguidos"] } }, 110, function() UI:Refresh() end)
    deals.mode.first:SetPoint("TOPLEFT", 0, 0)
    deals.mode:Select("deals")
    deals.summary = Text(p, FONT, "RIGHT")
    deals.summary:SetPoint("TOPRIGHT", 0, -5); deals.summary:SetWidth(460)

    deals.list = List(p, {
        { title = Tr["Objeto"], x = 4, w = 270, icon = true },
        { title = Tr["En venta"], x = 278, w = 60, justify = "RIGHT" },
        { title = Tr["Mínimo"], x = 342, w = 100, justify = "RIGHT" },
        { title = Tr["Normal"], x = 446, w = 100, justify = "RIGHT" },
        { title = Tr["Descuento"], x = 550, w = 70, justify = "RIGHT" },
        { title = Tr["Ganas/u"], x = 624, w = 110, justify = "RIGHT" },
    })
    deals.list.box:SetPoint("TOPLEFT", 0, -32); deals.list.box:SetPoint("BOTTOMRIGHT", 0, 22)
    deals.empty = Text(deals.list.box, "GameFontDisable", "CENTER")
    deals.empty:SetPoint("CENTER"); deals.empty:SetWidth(560); deals.empty:SetWordWrap(true)
    deals.empty:SetText(Tr["Ningún chollo en el último escaneo. Se buscan objetos a menos del 60% de su precio de la última semana y lo que se vende por menos de lo que paga el vendedor. Se descartan los precios inflados o absurdos, los que bailan mucho y los que ya estuvieron así de baratos esta semana."])

    deals.watch = List(p, {
        { title = Tr["Objeto"], x = 4, w = 330, icon = true },
        { title = Tr["Aviso si baja de"], x = 338, w = 130, justify = "RIGHT" },
        { title = Tr["Mínimo"], x = 472, w = 130, justify = "RIGHT" },
        { title = Tr["Visto"], x = 606, w = 128, justify = "RIGHT" },
    })
    deals.watch.box:SetPoint("TOPLEFT", 0, -32); deals.watch.box:SetPoint("BOTTOMRIGHT", 0, 22)
    deals.watchEmpty = Text(deals.watch.box, "GameFontDisable", "CENTER")
    deals.watchEmpty:SetPoint("CENTER"); deals.watchEmpty:SetWidth(560); deals.watchEmpty:SetWordWrap(true)
    deals.watchEmpty:SetText(Tr["No sigues ningún objeto. Haz clic en un objeto de cualquier lista (o escribe /sf y su enlace) y pon el precio al que quieres que te avise."])

    deals.legend = Text(p, "GameFontDisableSmall", "RIGHT"); deals.legend:SetPoint("BOTTOMRIGHT", 0, 4); deals.legend:SetWidth(700)
    T:Listen("WATCH_UPDATED", function() if UI.page == "deals" then UI:Refresh() end end)
end

function UI:RefreshDeals()
    local sel = deals.mode.selected
    deals.list.box:SetShown(sel == "deals")
    deals.watch.box:SetShown(sel == "watch")
    if sel == "watch" then
        local list = T.Market:WatchList()
        local hits = 0
        for _, w in ipairs(list) do if w.hit then hits = hits + 1 end end
        deals.summary:SetText((Tr["%d objetos seguidos  ·  |cff4ce666%d|r por debajo de tu aviso"]):format(#list, hits))
        deals.legend:SetText(Tr["|cff4ce666verde|r: ya está por debajo de tu aviso  ·  clic: cambiar el aviso"])
        deals.watchEmpty:SetShown(#list == 0)
        deals.watch:SetData(list, function(row, w)
            local _, _, _, icon = T.ItemInfo(w.itemID)
            row.itemID = w.itemID
            row.icon:SetTexture(icon or 134400)
            row.cells[1]:SetText(T.ItemName(w.itemID))
            row.cells[2]:SetText(T.Money(w.max))
            row.cells[3]:SetText(w.min and ((w.hit and "|cff4ce666" or "") .. T.Money(w.min) .. (w.hit and "|r" or "")) or "|cff888888—|r")
            row.cells[4]:SetText(w.last and ("|cff888888" .. T.Ago(w.last) .. "|r") or "|cff888888—|r")
        end)
        return
    end
    local list = T.Market:Deals()
    local total = 0
    for _, d in ipairs(list) do total = total + d.gain end
    deals.summary:SetText(#list > 0 and (Tr["%d chollos  ·  si compras uno de cada, ganas %s"]):format(#list, T.Money(total, true)) or "")
    deals.legend:SetText(Tr["Precios de las últimas 2 h  ·  |cffffd100V|r: cómpralo y véndelo al vendedor  ·  clic: ver precio"])
    deals.empty:SetShown(#list == 0)
    deals.list:SetData(list, function(row, d)
        local _, _, _, icon = T.ItemInfo(d.itemID)
        row.itemID = d.itemID
        row.icon:SetTexture(icon or 134400)
        row.cells[1]:SetText(T.ItemName(d.itemID) .. (d.vendor and " |cffffd100V|r" or ""))
        row.cells[2]:SetText((d.qty or 0) > 0 and tostring(d.qty) or "|cff888888—|r")
        row.cells[3]:SetText(T.Money(d.min))
        row.cells[4]:SetText("|cff888888" .. T.Money(d.ref) .. "|r")
        local off = d.ref > 0 and math.floor((1 - d.min / d.ref) * 100 + 0.5) or 0
        row.cells[5]:SetText("|cff4ce666-" .. off .. "%|r")
        row.cells[6]:SetText(T.Money(d.gain, true))
    end)
end

----------------------------------------------------------------------
-- Mapa de calor: buscar un objeto y ver a qué horas está más barato
----------------------------------------------------------------------
local heat = {}
local HEAT_MAX = 100   -- resultados en la lista
function UI:BuildHeatPage(p)
    local left = 300
    heat.edit = CreateFrame("EditBox", nil, p, "SearchBoxTemplate")
    heat.edit:SetSize(left - 8, 22); heat.edit:SetPoint("TOPLEFT", 6, 0); heat.edit:SetAutoFocus(false)
    if heat.edit.Instructions then heat.edit.Instructions:SetText(Tr["Busca un objeto por su nombre"]) end
    -- Un momento después de la última tecla, para no buscar con cada letra
    local typed = 0
    heat.edit:HookScript("OnTextChanged", function()
        typed = typed + 1
        local mine = typed
        C_Timer.After(0.15, function() if mine == typed and UI.page == "heat" then UI:RefreshHeatList() end end)
    end)
    heat.edit:HookScript("OnEnterPressed", function(self)
        self:ClearFocus()
        local first = UI:HeatRows()[1]
        if first then UI:SelectHeat(first.id) end
    end)

    heat.list = List(p, {
        { title = Tr["Objeto"], x = 4, w = 158, icon = true },
        { title = Tr["Ventas"], x = 164, w = 44, justify = "RIGHT" },
        { title = Tr["Lecturas"], x = 210, w = 54, justify = "RIGHT" },
    })
    heat.list.box:SetPoint("TOPLEFT", 0, -28); heat.list.box:SetPoint("BOTTOMLEFT", 0, 22); heat.list.box:SetWidth(left)
    heat.list.onClick = function(id) UI:SelectHeat(id) end
    heat.empty = Text(heat.list.box, "GameFontDisable", "CENTER")
    heat.empty:SetPoint("CENTER"); heat.empty:SetWidth(left - 50); heat.empty:SetWordWrap(true)
    heat.count = Text(p, "GameFontDisableSmall"); heat.count:SetPoint("BOTTOMLEFT", 4, 4); heat.count:SetWidth(left)

    local d = CreateFrame("Frame", nil, p)
    d:SetPoint("TOPLEFT", left + 14, 0); d:SetPoint("BOTTOMRIGHT", 0, 0)
    heat.detail = d
    heat.icon = d:CreateTexture(nil, "ARTWORK"); heat.icon:SetSize(28, 28); heat.icon:SetPoint("TOPLEFT", 0, 0)
    heat.name = Text(d, "GameFontNormalLarge"); heat.name:SetPoint("LEFT", heat.icon, "RIGHT", 8, 0); heat.name:SetWidth(270)
    heat.open = Button(d, Tr["Ver precio y avisos"], 134, function() T.Market:ShowItem(heat.id) end)
    heat.open:SetPoint("TOPRIGHT", 0, -3)
    heat.price = Text(d, FONT); heat.price:SetPoint("TOPLEFT", 0, -40); heat.price:SetPoint("RIGHT", 0, 0)
    heat.map = T.Market:BuildHeat(d, 17, 24)
    heat.map:SetPoint("TOPLEFT", 0, -68); heat.map:SetPoint("BOTTOMRIGHT", 0, 60)
    heat.legend = Text(d, "GameFontDisableSmall"); heat.legend:SetPoint("BOTTOMLEFT", 0, 4); heat.legend:SetPoint("RIGHT", 0, 0)
    heat.legend:SetWordWrap(true)
    heat.legend:SetText(Tr["Verde claro: más barato de lo normal; rojo oscuro: más caro. Cuadro pequeño: estimado con otros días. Marco dorado: ahora. Pasa el ratón por un cuadro para ver el detalle."])
    heat.pick = Text(p, "GameFontDisable", "CENTER"); heat.pick:SetPoint("CENTER", d, "CENTER"); heat.pick:SetWidth(320)
    heat.pick:SetWordWrap(true)
    heat.pick:SetText(Tr["Elige un objeto de la lista para ver a qué horas suele estar más barato."])
end

function UI:SelectHeat(id)
    heat.id, heat.auto = id, false
    self:RefreshHeatPage()
end

-- Lo que toca en la lista: lo buscado; sin buscar, lo que más vendes y, si aún no has vendido nada, lo que tiene datos.
-- Devuelve la lista, el total, las ventas por objeto y el modo.
function UI:HeatRows()
    local text = heat.edit:GetText() or ""
    local sold, sales = T.Hours:Sold()
    if text:find("%S") or #sold == 0 then
        local list, total = T.Hours:Search(text, HEAT_MAX)
        return list, total, sales, text:find("%S") and "search" or "data"
    end
    local total = #sold
    for i = total, HEAT_MAX + 1, -1 do sold[i] = nil end
    return sold, total, sales, "sold"
end

function UI:RefreshHeatList()
    local list, total, sales, mode = self:HeatRows()
    local searching = mode == "search"
    -- Mientras no elijas nada, se enseña el mapa de lo que más vendes (el primero que tenga lecturas)
    if mode == "sold" and (heat.auto or not heat.id) then
        heat.id, heat.auto = list[1].id, true
        for _, e in ipairs(list) do
            if T.Hours:Count(e.id) > 0 then heat.id = e.id; break end
        end
    end
    heat.empty:SetShown(total == 0)
    heat.empty:SetText(searching and Tr["Ningún objeto con precio se llama así."]
        or Tr["Aún no hay datos: se apunta el precio cada hora que escaneas o buscas el objeto. Solo objetos con 20 unidades o más a la venta, sin armas ni armaduras."])
    heat.count:SetText(mode == "sold" and (Tr["Lo que más vendes en la subasta (%d objetos)"]):format(total)
        or total > #list and (Tr["%d objetos; se muestran los %d primeros"]):format(total, #list)
        or (Tr["%d objetos"]):format(total))
    local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    heat.list:SetData(list, function(row, e)
        row.itemID = e.id
        row.icon:SetTexture(select(5, GetInstant(e.id)) or 134400)
        row.cells[1]:SetText((e.id == heat.id and "|cffffd100>|r " or "") .. T.Hours:Name(e.id))
        local n = T.Hours:Count(e.id)
        row.cells[2]:SetText(sales[e.id] and tostring(sales[e.id]) or "|cff888888—|r")
        row.cells[3]:SetText(n > 0 and tostring(n) or "|cff888888—|r")
    end)
end

function UI:RefreshHeatPage()
    self:RefreshHeatList()
    local id = heat.id
    heat.detail:SetShown(id ~= nil); heat.pick:SetShown(id == nil)
    if not id then return end
    local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    heat.icon:SetTexture(select(5, GetInstant(id)) or 134400)
    heat.name:SetText(T.Hours:Name(id))
    local market, mn, last, qty = T.Prices:Get(id)
    heat.price:SetText(Tr["|cffaaaaaaMínimo:|r "] .. (mn and T.Money(mn) or "—") .. (last and ("  |cff888888" .. T.Ago(last) .. "|r") or "")
        .. "     " .. Tr["|cffaaaaaaMercado:|r "] .. (market and T.Money(market) or "—") .. (qty and ("  |cff888888(" .. qty .. Tr[" en venta"] .. ")|r") or ""))
    T.Market:RefreshHeat(heat.map, id)
end

function UI:RefreshTips()
    local A = T.Advice
    local lines = {}
    for _, t in ipairs(A:Tips()) do
        lines[#lines + 1] = (TIP_COLORS[t[1]] or "") .. "• " .. t[2] .. "|r"
    end
    tips.text:SetText(table.concat(lines, "\n"))

    local zones = A:Zones()
    tips.zonesEmpty:SetShown(#zones == 0)
    local zf = tips.zoneFilter.selected or "all"
    if zf ~= "all" then
        local only = {}
        for _, z in ipairs(zones) do
            if (zf == "dungeons") == (z.dungeon and true or false) then only[#only + 1] = z end
        end
        zones = only
    end
    tips.zonesEmpty:SetShown(#zones == 0)
    tips.zones:SetData(zones, function(row, z)
        local c = (not z.reliable and "|cff888888") or (z.dungeon and "|cffc69cff") or "|cffffffff"
        row.cells[1]:SetText(c .. z.name .. "|r")
        row.cells[2]:SetText(c .. Duration(z.secs) .. "|r")
        row.cells[3]:SetText(z.perHour and (z.reliable and "|cff4ce666" or "|cff888888") .. T.Money(z.perHour) .. "|r" or "|cff888888-|r")
        row.cells[4]:SetText(T.Money(z.total))
    end)

    local sel = tips.right.selected
    local showFlips = sel == "flips"
    tips.mats.box:SetShown(sel == "mats")
    tips.flips.box:SetShown(showFlips)
    tips.top.box:SetShown(sel == "top")
    tips.matsHead:SetShown(sel == "mats")
    tips.flipsHide:SetShown(showFlips)
    tips.flipsCount:SetShown(showFlips)
    for _, b in ipairs(tips.matsFilter.buttons) do b:SetShown(sel == "mats") end
    if sel == "top" then
        local top = A:TopItems(50)
        tips.legend:SetText(Tr["Lo más caro visto en la última semana  ·  |cff888888~|r: poco en venta"])
        tips.topEmpty:SetShown(#top == 0)
        tips.top:SetData(top, function(row, it)
            local _, _, _, icon = T.ItemInfo(it.itemID)
            row.itemID = it.itemID
            row.icon:SetTexture(icon or 134400)
            row.cells[1]:SetText(T.ItemName(it.itemID))
            row.cells[2]:SetText((it.qty < 3 and "|cff888888~|r" or "") .. T.Money(it.price))
            row.cells[3]:SetText(it.qty > 0 and it.qty or "?")
            row.cells[4]:SetText("|cff888888" .. T.Ago(it.last):gsub("^hace ", ""):gsub(" ago$", "") .. "|r")
        end)
        return
    end
    if showFlips then
        local all = A:Flips()
        local flips, good = {}, 0
        for _, f in ipairs(all) do
            if f.worth then good = good + 1 end
            if f.worth or not T.settings.hideBadFlips then flips[#flips + 1] = f end
        end
        tips.flipsCount:SetText((Tr["%d de %d compensan"]):format(good, #all))
        tips.legend:SetText(Tr["|cff4ce666verde|r compensa  ·  |cfff25959rojo|r no  ·  |cff888888~|r poco en venta  ·  |cffffd100!|r stock limitado"])
        tips.flipsEmpty:SetShown(#flips == 0)
        tips.flipsEmpty:SetText(A:VendorCount() == 0
            and Tr["Aún no conozco ningún vendedor. Abre la ventana de los vendedores que visites y aquí verás lo que se puede revender."]
            or (Tr["De los %d objetos de vendedor que conozco, ninguno se paga ahora más caro en la subasta."]):format(A:VendorCount()))
        tips.flips:SetData(flips, function(row, f)
            if not row.tint then
                row.tint = row:CreateTexture(nil, "BACKGROUND", nil, 1)
                row.tint:SetAllPoints()
                row.bar = row:CreateTexture(nil, "ARTWORK")
                row.bar:SetPoint("TOPLEFT"); row.bar:SetPoint("BOTTOMLEFT"); row.bar:SetWidth(3)
            end
            if f.worth then
                row.tint:SetColorTexture(0.3, 0.9, 0.4, 0.13); row.bar:SetColorTexture(0.3, 0.9, 0.4, 0.9)
            else
                row.tint:SetColorTexture(0.95, 0.3, 0.3, 0.13); row.bar:SetColorTexture(0.95, 0.3, 0.3, 0.9)
            end
            local _, _, _, icon = T.ItemInfo(f.itemID)
            row.itemID = f.itemID
            row.icon:SetTexture(icon or 134400)
            row.cells[1]:SetText(T.ItemName(f.itemID) .. (f.limited and " |cffffd100!|r" or ""))
            row.cells[2]:SetText(T.Money(f.buy))
            row.cells[3]:SetText((f.qty < 20 and "|cff888888~|r" or "") .. T.Money(f.market))
            local pctTxt = f.pct >= 10 and ">999%" or ("%d%%"):format(math.floor(f.pct * 100 + 0.5))
            row.cells[4]:SetText(T.Money(f.profit, true) .. " |cff888888" .. pctTxt .. "|r")
        end)
        return
    end
    tips.legend:SetText(Tr["|cff4ce666verde|r ya puedes  ·  |cffffd100amarillo|r te falta  ·  gris otra profesión  ·  |cff4ce666*|r recogido aquí"])
    local zname, zlo, zhi, zsrc = A:CurrentZone()
    local srcTxt = zsrc == "player" and Tr[" (estimado por tu nivel)"] or ""
    tips.matsHead:SetText(("|cffffd100%s|r  |cffaaaaaa" .. Tr["nivel %d-%d"] .. "%s|r"):format(zname, zlo, zhi, srcTxt))
    local onlyZone = tips.matsFilter.selected ~= "all"
    local mats = {}
    for _, m in ipairs(A:Materials()) do
        if not onlyZone or m.inZone then mats[#mats + 1] = m end
    end
    tips.mats:SetData(mats, function(row, m)
        local _, _, _, icon = T.ItemInfo(m.itemID)
        row.itemID = m.itemID
        row.icon:SetTexture(icon or 134400)
        row.icon:SetDesaturated(m.status == "noprof" or m.status == "old")
        local c = (m.status == "now" and "|cff4ce666") or (m.status == "next" and "|cffffd100") or "|cff888888"
        row.cells[1]:SetText(c .. T.ItemName(m.itemID) .. "|r" .. (m.seenHere and " |cff4ce666*|r" or ""))
        if not onlyZone and not m.inZone then row.cells[1]:SetAlpha(0.55) else row.cells[1]:SetAlpha(1) end
        local src = m.source
        if m.status == "next" and m.skill then src = src .. (" |cff888888(%d)|r"):format(m.skill) end
        row.cells[2]:SetText(src)
        local price = m.value and T.Money(m.value) or "|cff888888" .. Tr["sin datos"] .. "|r"
        if m.value and (m.qty or 0) < 20 then price = "|cff888888~|r" .. price end
        row.cells[3]:SetText(price)
    end)
end

----------------------------------------------------------------------
-- Página: Calidad de vida
----------------------------------------------------------------------
local qol = {}

-- Casilla ligada a un ajuste; indent = sub-opción
local OPT_W = 340   -- ancho de la columna de opciones
local function OptCheck(p, x, y, key, label, tip, onChange)
    local cb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    cb:SetSize(24, 24); cb:SetPoint("TOPLEFT", x, y)
    local fs = Text(cb, "GameFontHighlight"); fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    fs:SetText(label)
    Fit(fs, OPT_W - x - 28)
    cb.label = fs
    cb:SetScript("OnClick", function(self)
        T.settings[key] = self:GetChecked() and true or false
        if onChange then onChange(T.settings[key]) end
        UI:Refresh()
    end)
    if tip then
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(label)
            GameTooltip:AddLine(tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    T.Skin:Check(cb)
    cb.key = key
    p.checks = p.checks or {}
    p.checks[#p.checks + 1] = cb
    return cb
end
local function SyncChecks(p)
    for _, cb in ipairs(p.checks) do
        if cb.key == "mapNodes" then cb:SetChecked(T.Nodes:Shown())
        else cb:SetChecked(T.settings[cb.key] and true or false) end
    end
end
local function Enable(cb, on)   -- sub-opción que depende de otra
    cb:SetEnabled(on and true or false)
    local c = on and 1 or 0.5
    cb.label:SetTextColor(c, c, c)
end

-- Selector de color del juego; onChange recibe cada color mientras se elige y el de antes si se cancela
local function PickColor(r, g, b, onChange)
    local cp = ColorPickerFrame
    if not cp then return end
    local function Changed() onChange(cp:GetColorRGB()) end
    local function Cancel() onChange(r, g, b) end
    if cp.SetupColorPickerAndShow then
        cp:SetupColorPickerAndShow({ r = r, g = g, b = b, hasOpacity = false, swatchFunc = Changed, cancelFunc = Cancel })
    else
        cp:Hide()
        cp.func, cp.cancelFunc, cp.hasOpacity = Changed, Cancel, false
        cp:SetColorRGB(r, g, b)
        cp:Show()
    end
end

function UI:BuildQoL(p)
    qol.page = p
    local half = OPT_W
    local t = Text(p, "GameFontNormal"); t:SetPoint("TOPLEFT", 4, -4)
    t:SetText(Tr["Al abrir un vendedor"])
    OptCheck(p, 4, -24, "sellJunk", Tr["Vender la basura (objetos grises)"],
        Tr["Vende solo todos los objetos grises al hablar con un vendedor. Si te equivocas, puedes recomprarlos en la pestaña Recomprar del vendedor."])
    OptCheck(p, 4, -50, "sellGreens", Tr["Vender los verdes (armas y armaduras)"],
        Tr["Vende las armas y armaduras de calidad poco común (verdes). Nunca toca lo que tengas en un conjunto de equipo."])
    qol.onlyVendor = OptCheck(p, 28, -76, "greensOnlyVendor", Tr["Solo los que valen más en el vendedor"],
        Tr["Los verdes sin ligar que valen más en la subasta se quedan en las bolsas (los que el addon marca en azul). Los ligados solo se pueden vender al vendedor, así que se venden siempre."])
    OptCheck(p, 4, -104, "autoRepair", Tr["Reparar automáticamente"],
        Tr["Repara todo el equipo al abrir un vendedor que repare, después de vender."])
    qol.guild = OptCheck(p, 28, -130, "repairGuild", Tr["Usar el banco de la hermandad si se puede"],
        Tr["Si tu hermandad te deja reparar con su oro y le llega, lo usa. Si no, pagas tú."])

    qol.euiNote = Text(p, "GameFontDisableSmall"); qol.euiNote:SetPoint("TOPLEFT", 8, -158); qol.euiNote:SetWidth(OPT_W - 16); qol.euiNote:SetWordWrap(true)

    local t2 = Text(p, "GameFontNormal"); t2:SetPoint("TOPLEFT", 4, -200)
    t2:SetText(Tr["Bolsas y tooltips"])
    OptCheck(p, 4, -220, "bagHighlight", Tr["Resaltar los objetos de las bolsas"],
        Tr["Marco de color en cada objeto según la recomendación: verde craftear, azul subasta, amarillo vendedor."],
        function() if T.BagHighlight then T.BagHighlight:Refresh() end end)
    OptCheck(p, 4, -246, "tooltip", Tr["Información de Stonks en los tooltips"],
        Tr["Precio de subasta, vendedor, crafteos y recomendación al pasar el ratón por un objeto."])
    -- Botón del minimapa de Stonks (se guarda al revés: minimap.hide)
    local mb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    mb:SetSize(24, 24); mb:SetPoint("TOPLEFT", 4, -272)
    OptCheck(p, 4, -298, "bagWarn", Tr["Avisar con las bolsas casi llenas"],
        Tr["Mensaje en pantalla y sonido cuando te quedan 2 huecos o menos en las bolsas."])
    OptCheck(p, 4, -324, "fastLoot", Tr["Saqueo rápido"],
        Tr["Coge todo el botín de golpe, sin esperar a que el juego lo recoja objeto a objeto. Funciona con el saqueo automático del juego; si mantienes pulsada su tecla (normalmente Mayús), se abre la ventana de botín normal."])
    qol.lootNote = Text(p, "GameFontDisableSmall"); qol.lootNote:SetPoint("TOPLEFT", 34, -350); qol.lootNote:SetWidth(OPT_W - 42); qol.lootNote:SetWordWrap(true)
    mb.label = Text(mb, "GameFontHighlight"); mb.label:SetPoint("LEFT", mb, "RIGHT", 4, 0)
    mb.label:SetText(Tr["Botón de Stonks en el minimapa"])
    Fit(mb.label, OPT_W - 32)
    mb:SetScript("OnClick", function(self)
        T.settings.minimap.hide = not self:GetChecked()
        UI:UpdateMinimap()
    end)
    mb:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(Tr["Botón de Stonks en el minimapa"])
        GameTooltip:AddLine(Tr["Clic izquierdo abre el panel; clic derecho, el menú rápido. También con /sf minimapa."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    mb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    T.Skin:Check(mb)
    qol.miniButton = mb

    -- Vista previa: lo que se vendería ahora
    local t3 = Text(p, "GameFontNormal"); t3:SetPoint("TOPLEFT", half + 20, -4)
    t3:SetText(Tr["Se vendería ahora"])
    qol.list = List(p, {
        { title = Tr["Objeto"], x = 4, w = 270, icon = true },
        { title = Tr["Valor"], x = 280, w = 90, justify = "RIGHT" },
    })
    qol.list.box:SetPoint("TOPLEFT", half + 16, -22); qol.list.box:SetPoint("BOTTOMRIGHT", 0, 64)
    qol.empty = Text(qol.list.box, "GameFontDisable", "CENTER")
    qol.empty:SetPoint("CENTER"); qol.empty:SetWidth(260); qol.empty:SetWordWrap(true)
    qol.summary = Text(p, FONT); qol.summary:SetPoint("BOTTOMLEFT", half + 20, 42)
    qol.sell = Button(p, Tr["Vender ahora"], 140, function() T.QoL:SellNow() end)
    qol.sell:SetPoint("BOTTOMRIGHT", 0, 10)
    qol.hint = Text(p, "GameFontDisableSmall"); qol.hint:SetPoint("RIGHT", qol.sell, "LEFT", -8, 0)
end

function UI:RefreshQoL()
    if not qol.page then return end
    local s = T.settings
    SyncChecks(qol.page)
    Enable(qol.onlyVendor, s.sellGreens)
    Enable(qol.guild, s.autoRepair)
    qol.miniButton:SetChecked(not (s.minimap and s.minimap.hide))

    local euiJ, euiR = T.QoL:EUIHandlesJunk(), T.QoL:EUIHandlesRepair()
    if euiJ or euiR then
        local what = euiJ and euiR and Tr["la basura y la reparación"] or euiJ and Tr["la basura"] or Tr["la reparación"]
        qol.euiNote:SetText((Tr["|cff0cd29fEllesmereUI|r ya se encarga de %s: no lo hacemos dos veces."]):format(what))
    else
        qol.euiNote:SetText("")
    end

    local other = T.QoL:OtherFastLoot()
    if other then
        qol.lootNote:SetText((Tr["%s ya tiene su saqueo rápido activado: se lo dejamos a él."]):format(other))
    elseif s.fastLoot and not T.QoL:AutoLootOn() then
        qol.lootNote:SetText(Tr["Activa el saqueo automático en las opciones del juego para que funcione."])
    else
        qol.lootNote:SetText("")
    end

    local list = T.QoL:Candidates()
    local total = 0
    for _, e in ipairs(list) do total = total + e.value end
    qol.empty:SetShown(#list == 0)
    if not s.sellJunk and not s.sellGreens then
        qol.empty:SetText(Tr["Activa vender la basura o los verdes para ver aquí lo que se vendería."])
    else
        qol.empty:SetText(Tr["Nada que vender en tus bolsas."])
    end
    qol.summary:SetText((Tr["%d objetos  ·  %s"]):format(#list, T.Money(total)))
    qol.list:SetData(list, function(row, e)
        local _, _, _, icon = T.ItemInfo(e.itemID)
        row.itemID = e.itemID
        row.icon:SetTexture(icon or 134400)
        local name = T.ItemName(e.itemID) .. (e.count > 1 and (" x" .. e.count) or "")
        if e.reason == "junk" then name = "|cff9d9d9d" .. name .. "|r" else name = "|cff1eff00" .. name .. "|r" end
        row.cells[1]:SetText(name)
        row.cells[2]:SetText(T.Money(e.value))
    end)
    local at = T.QoL.atMerchant
    qol.sell:SetEnabled(at and #list > 0)
    qol.hint:SetText(at and "" or Tr["abre un vendedor"])
end

----------------------------------------------------------------------
-- Página: Nodos y rutas (lo que has recolectado, cómo se marca y la ruta para recorrerlo)
----------------------------------------------------------------------
local nodes = {}

-- Zonas con nodos apuntados, las más recolectadas primero
function UI:NodeZones()
    local out = {}
    for mapID, list in pairs(T.db.nodes or {}) do
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
        local z = { map = mapID, name = info and info.name or ("#" .. mapID), mine = 0, herb = 0, count = 0 }
        for _, n in ipairs(list) do
            local kind = n.kind == "mine" and "mine" or "herb"
            z[kind] = z[kind] + 1
            z.count = z.count + (n.count or 1)
        end
        if #list > 0 then out[#out + 1] = z end
    end
    table.sort(out, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.name < b.name
    end)
    return out
end

local function OpenZone(mapID)
    if InCombatLockdown() then T:Print(Tr["en combate no se puede abrir el mapa desde aquí."]); return end
    frame:Hide()   -- el panel taparía el mapa
    if OpenWorldMap then OpenWorldMap(mapID)
    elseif WorldMapFrame then
        if not WorldMapFrame:IsShown() then ToggleWorldMap() end
        WorldMapFrame:SetMapID(mapID)
    end
end

local function ZoneClick(row) OpenZone(row.zone) end
local function ZoneTip(row)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(row.zoneName)
    GameTooltip:AddLine(Tr["Clic: ver la zona en el mapa."], 1, 1, 1, true)
    GameTooltip:Show()
end

function UI:BuildNodes(p)
    nodes.page = p
    local t = Text(p, "GameFontNormal"); t:SetPoint("TOPLEFT", 4, -4); t:SetText(Tr["Tus nodos"])
    OptCheck(p, 4, -24, "mapNodes", Tr["Marcar en el mapa los nodos que recolectas"],
        Tr["Cada filón o hierba que recolectas queda apuntado y sale en el mapa del mundo. También se enciende y apaga desde la casilla \"Nodos Stonks\" del propio mapa. /sf nodos borrar los borra todos. Sin Herboristería ni Minería empieza apagado."],
        function(on) if T.Nodes then T.Nodes:SetMapNodes(on) end end)
    nodes.miniNodes = OptCheck(p, 28, -50, "minimapNodes", Tr["También en el minimapa"],
        Tr["Los nodos cercanos salen también en el minimapa, en su sitio según dónde estés."],
        function() if T.Nodes and T.Nodes.RefreshMinimap then T.Nodes:RefreshMinimap() end end)

    -- Aspecto del círculo: cada muestra es el propio círculo, con su color y su grosor
    nodes.rings = {}
    local function Ring(kind, x, label)
        local b = CreateFrame("Button", nil, p)
        b:SetSize(20, 20); b:SetPoint("TOPLEFT", x, -84)
        local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.6)
        local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); T.Skin:Tint(hl, 0.2)
        b.ring = b:CreateTexture(nil, "ARTWORK"); b.ring:SetSize(16, 16); b.ring:SetPoint("CENTER")
        local fs = Text(b, "GameFontHighlightSmall"); fs:SetPoint("LEFT", b, "RIGHT", 4, 0); fs:SetText(label)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(_, btn)
            local function Set(r, g, bl) T.Nodes:SetRingColor(kind, r, g, bl); UI:RefreshNodes() end
            if btn == "RightButton" then return Set() end
            local r, g, bl = T.Nodes:RingColor(kind)
            PickColor(r, g, bl, Set)
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(label)
            GameTooltip:AddLine(Tr["Clic: elegir el color del círculo. Clic derecho: volver al color original."], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b.kind = kind
        nodes.rings[#nodes.rings + 1] = b
    end
    Ring("mine", 32, Tr["Filones"]); Ring("herb", 136, Tr["Hierbas"])
    local lw = Text(p, "GameFontHighlightSmall"); lw:SetPoint("TOPLEFT", 32, -115); lw:SetText(Tr["Grosor"])
    local function Step(d) T.Nodes:SetRingWidth(T.Nodes:RingWidth() + d); UI:RefreshNodes() end
    nodes.thin = Button(p, "-", 22, function() Step(-1) end); nodes.thin:SetHeight(20); nodes.thin:SetPoint("LEFT", lw, "RIGHT", 10, 0)
    nodes.width = Text(p, "GameFontHighlightSmall", "CENTER"); nodes.width:SetPoint("LEFT", nodes.thin, "RIGHT", 0, 0); nodes.width:SetWidth(18)
    nodes.thick = Button(p, "+", 22, function() Step(1) end); nodes.thick:SetHeight(20); nodes.thick:SetPoint("LEFT", nodes.width, "RIGHT", 0, 0)

    -- Tamaño en el minimapa
    local ls = Text(p, "GameFontHighlightSmall"); ls:SetPoint("TOPLEFT", 32, -140); ls:SetText(Tr["Tamaño en el minimapa"])
    local function Size(d) T.Nodes:SetMiniSize(T.Nodes:MiniSize() + d); UI:RefreshNodes() end
    nodes.smaller = Button(p, "-", 22, function() Size(-2) end); nodes.smaller:SetHeight(20); nodes.smaller:SetPoint("LEFT", ls, "RIGHT", 10, 0)
    nodes.size = Text(p, "GameFontHighlightSmall", "CENTER"); nodes.size:SetPoint("LEFT", nodes.smaller, "RIGHT", 0, 0); nodes.size:SetWidth(24)
    nodes.bigger = Button(p, "+", 22, function() Size(2) end); nodes.bigger:SetHeight(20); nodes.bigger:SetPoint("LEFT", nodes.size, "RIGHT", 0, 0)

    -- Borrar los nodos apuntados (con confirmación)
    StaticPopupDialogs["STONKS_CLEAR_NODES"] = {
        text = Tr["¿Borrar todos los nodos apuntados en el mapa? No se puede deshacer."],
        button1 = YES, button2 = NO,
        OnAccept = function() if T.Nodes then T.Nodes:Clear() end; UI:RefreshNodes() end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
    nodes.clearNodes = Button(p, Tr["Borrar nodos"], 150, function() StaticPopup_Show("STONKS_CLEAR_NODES") end)
    nodes.clearNodes:SetHeight(20); nodes.clearNodes:SetPoint("TOPLEFT", 32, -164)
    nodes.nodeCount = Text(p, "GameFontDisableSmall"); nodes.nodeCount:SetPoint("LEFT", nodes.clearNodes, "RIGHT", 8, 0)

    -- Ruta
    local t2 = Text(p, "GameFontNormal"); t2:SetPoint("TOPLEFT", 4, -204); t2:SetText(Tr["Ruta"])
    nodes.route = Button(p, "", 150, function()
        if T.Route.route then return T.Route:Stop() end
        local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        if map then T.Route:Start(map) end
    end)
    nodes.route:SetPoint("TOPLEFT", 8, -224)
    nodes.next = Button(p, Tr["Saltar parada"], 150, function() T.Route:Next() end)
    nodes.next:SetPoint("LEFT", nodes.route, "RIGHT", 6, 0)
    nodes.filter = ButtonGroup(p, { { "all", "Todo" }, { "mine", "Filones" }, { "herb", "Hierbas" } }, 99,
        function(key) T.Route:SetFilter(key) end)
    nodes.filter.first:SetPoint("TOPLEFT", 8, -252)
    nodes.status = Text(p, "GameFontHighlightSmall"); nodes.status:SetPoint("TOPLEFT", 8, -282)
    nodes.status:SetWidth(OPT_W - 16); nodes.status:SetWordWrap(true)
    OptCheck(p, 4, -308, "routeMini", Tr["Dibujar la ruta en el minimapa"],
        Tr["Las líneas de la ruta que tienes cerca salen también en el minimapa. La marca de la siguiente parada sale siempre."])
    OptCheck(p, 4, -332, "routeAdapt", Tr["Reajustar la ruta sobre la marcha"],
        Tr["Si recolectas algo que no estaba en la ruta, se añade y lo que queda se reordena desde donde estás. Si era una parada de más adelante, cuenta como hecha. Y si te alejas de la parada que toca, pasa a la más cercana."])
    OptCheck(p, 4, -356, "routeFarm", Tr["Abrir el contador de farmeo con la ruta"],
        Tr["Al marcar una ruta empieza una sesión de farmeo, o sigue la que tengas en pausa. Quitar la ruta no la termina."])
    local note = Text(p, "GameFontDisableSmall"); note:SetPoint("TOPLEFT", 8, -384)
    note:SetWidth(OPT_W - 16); note:SetWordWrap(true)
    note:SetText(Tr["La ruta va en línea recta de un sitio a otro: no tiene en cuenta montañas ni agua. También puedes hacerla desde el mapa del mundo, en cualquier zona."])

    -- Zonas
    local t3 = Text(p, "GameFontNormal"); t3:SetPoint("TOPLEFT", OPT_W + 20, -4); t3:SetText(Tr["Zonas donde has recolectado"])
    nodes.zonesTitle = t3; t3:SetWidth(400)
    nodes.edit = CreateFrame("EditBox", nil, p, "SearchBoxTemplate")
    nodes.edit:SetSize(278, 22); nodes.edit:SetPoint("TOPLEFT", OPT_W + 24, -22); nodes.edit:SetAutoFocus(false)
    if nodes.edit.Instructions then nodes.edit.Instructions:SetText(Tr["Busca un mineral o una planta"]) end
    local typed = 0
    nodes.edit:HookScript("OnTextChanged", function()
        typed = typed + 1
        local mine = typed
        C_Timer.After(0.15, function()
            if mine == typed and UI.page == "nodes" then nodes.pick = 1; UI:RefreshNodes() end
        end)
    end)
    nodes.edit:HookScript("OnEnterPressed", function(self) self:ClearFocus() end)
    -- Si encajan varios nodos (hierro y Hierro Negro), pasa de uno a otro
    nodes.other = Button(p, "", 104, function() nodes.pick = (nodes.pick or 1) + 1; UI:RefreshNodes() end)
    nodes.other:SetPoint("LEFT", nodes.edit, "RIGHT", 6, 0)
    nodes.list = List(p, {
        { title = Tr["Zona"], x = 4, w = 170 },
        { title = Tr["Filones"], x = 176, w = 62, justify = "RIGHT" },
        { title = Tr["Hierbas"], x = 240, w = 62, justify = "RIGHT" },
        { title = Tr["Veces"], x = 304, w = 66, justify = "RIGHT" },
    })
    nodes.list.box:SetPoint("TOPLEFT", OPT_W + 16, -50); nodes.list.box:SetPoint("BOTTOMRIGHT", 0, 26)
    nodes.found = List(p, {
        { title = Tr["Zona"], x = 4, w = 170 },
        { title = Tr["Aparición"], x = 176, w = 70, justify = "RIGHT" },
        { title = Tr["Puntos"], x = 248, w = 56, justify = "RIGHT" },
        { title = Tr["Tú"], x = 306, w = 64, justify = "RIGHT" },
    })
    nodes.found.box:SetPoint("TOPLEFT", OPT_W + 16, -50); nodes.found.box:SetPoint("BOTTOMRIGHT", 0, 26)
    nodes.none = Text(nodes.found.box, "GameFontDisable", "CENTER")
    nodes.none:SetPoint("CENTER"); nodes.none:SetWidth(280); nodes.none:SetWordWrap(true)
    nodes.empty = Text(nodes.list.box, "GameFontDisable", "CENTER")
    nodes.empty:SetPoint("CENTER"); nodes.empty:SetWidth(280); nodes.empty:SetWordWrap(true)
    nodes.empty:SetText(Tr["Aún no has recolectado nada. Pica un filón o recoge una hierba y saldrá aquí."])
    local foot = Text(p, "GameFontDisableSmall"); foot:SetPoint("BOTTOMLEFT", OPT_W + 20, 8)
    foot:SetWidth(390); nodes.foot = foot
end

local function FoundTip(row)
    local z = row.found
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(z.name)
    if z.points > 0 then
        GameTooltip:AddLine((Tr["%d de los %d puntos conocidos de este nodo están aquí."]):format(z.points, row.total), 1, 1, 1, true)
    end
    if z.times > 0 then GameTooltip:AddLine((Tr["Lo has recolectado aquí %d veces."]):format(z.times), 1, 1, 1, true) end
    GameTooltip:AddLine(Tr["Clic: ver la zona en el mapa."], 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
end

function UI:NodeSearchText(text) nodes.edit:SetText(text); nodes.pick = 1 end

-- Buscador: en qué zonas sale más un mineral o una planta. Devuelve false si no se busca nada.
function UI:RefreshNodeSearch(here)
    local text = nodes.edit:GetText() or ""
    local searching = text:find("%S") ~= nil
    nodes.list.box:SetShown(not searching); nodes.found.box:SetShown(searching)
    nodes.other:Hide()
    if not searching then
        nodes.zonesTitle:SetText(Tr["Zonas donde has recolectado"])
        nodes.foot:SetText(Tr["Haz clic en una zona para verla en el mapa."])
        return false
    end
    local S = T.Spawns
    local hits = S:Search(text)
    local pick = #hits > 0 and ((nodes.pick or 1) - 1) % #hits + 1 or 0
    local e = hits[pick]
    local zones, own = {}, false
    if e then zones, own = S:Zones(e) end
    nodes.zonesTitle:SetText(e and (Tr["Dónde sale: %s"]):format(S:Name(e)) or Tr["Dónde sale"])
    nodes.other:SetShown(#hits > 1)
    nodes.other:SetText((Tr["Otro (%d/%d)"]):format(pick, #hits))
    nodes.none:SetShown(#zones == 0)
    nodes.none:SetText(e and Tr["Aún no hay datos de este nodo. Saldrán las zonas donde lo recolectes."]
        or Tr["Ningún mineral ni planta se llama así."])
    nodes.foot:SetText(#zones == 0 and "" or own and Tr["Solo con tus recolectas: no hay datos generales."]
        or (Tr["%d puntos conocidos, según Wowhead."]):format(e.total))
    nodes.found:SetData(zones, function(row, z)
        row.zone, row.found, row.total = z.map, z, e.total
        row:SetScript("OnClick", ZoneClick); row:SetScript("OnEnter", FoundTip)
        row.cells[1]:SetText(z.map == here and ("|cffffd100" .. z.name .. "|r") or z.name)
        local pct = z.share * 100
        row.cells[2]:SetText(pct == 0 and "-" or pct < 1 and "<1%" or ("%d%%"):format(math.floor(pct + 0.5)))
        row.cells[3]:SetText(z.points > 0 and z.points or "-")
        row.cells[4]:SetText(z.times > 0 and z.times or "-")
    end)
    return true
end

function UI:RefreshNodes()
    if not nodes.page then return end
    local s, r = T.settings, T.Route
    SyncChecks(nodes.page)
    Enable(nodes.miniNodes, T.Nodes:Shown())
    local total = T.Nodes:Count()
    nodes.nodeCount:SetText((Tr["%d nodos apuntados"]):format(total))
    nodes.clearNodes:SetEnabled(total > 0)
    for _, b in ipairs(nodes.rings) do T.Nodes:PaintRing(b.ring, b.kind) end
    local width = T.Nodes:RingWidth()
    nodes.width:SetText(width)
    nodes.thin:SetEnabled(width > 1); nodes.thick:SetEnabled(width < T.Nodes.RING_MAX)
    local size = T.Nodes:MiniSize()
    nodes.size:SetText(size)
    nodes.smaller:SetEnabled(size > T.Nodes.MINI_MIN); nodes.bigger:SetEnabled(size < T.Nodes.MINI_MAX)

    local zones = self:NodeZones()
    local names = {}
    for _, z in ipairs(zones) do names[z.map] = z.name end
    nodes.route:SetText(r.route and Tr["Quitar ruta"] or Tr["Hacer ruta aquí"])
    nodes.next:SetEnabled(r.route ~= nil)
    nodes.filter:Select(r.filter)
    if r.route then
        nodes.status:SetText("|cffffd100" .. (names[r.route.map] or "") .. "|r  ·  " .. r:Status())
        nodes.status:SetTextColor(1, 1, 1)
    else
        nodes.status:SetText(Tr["Une tus nodos de la zona en la vuelta más corta, empezando por el más cercano."])
        nodes.status:SetTextColor(0.6, 0.6, 0.6)
    end

    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if self:RefreshNodeSearch(here) then return end
    nodes.empty:SetShown(#zones == 0)
    nodes.list:SetData(zones, function(row, z)
        row.zone, row.zoneName = z.map, z.name
        row:SetScript("OnClick", ZoneClick); row:SetScript("OnEnter", ZoneTip)
        row.cells[1]:SetText(z.map == here and ("|cffffd100" .. z.name .. "|r") or z.name)
        row.cells[2]:SetText(z.mine > 0 and z.mine or "-")
        row.cells[3]:SetText(z.herb > 0 and z.herb or "-")
        row.cells[4]:SetText(z.count)
    end)
end

T:Listen("QOL_UPDATED", function()
    if UI.page == "qol" then UI:RefreshQoL() elseif UI.page == "nodes" then UI:RefreshNodes() end
end)
local function NodesChanged() if UI.page == "nodes" and frame and frame:IsShown() then UI:RefreshNodes() end end
T:Listen("ROUTE_UPDATED", NodesChanged)
T:Listen("NODE_GATHERED", NodesChanged)

----------------------------------------------------------------------
-- Navegación y refresco
----------------------------------------------------------------------
function UI:ShowPage(key)
    if not frame then CreateMain() end
    if not pages[key] then key = "balance" end
    self.page = key
    EnsurePage(key)
    tabs:Select(key)
    for k, p in pairs(pages) do p:SetShown(k == key) end
    -- Cuenta muestra siempre todos los personajes: ahí no hay selector
    if picker and picker.btn then
        picker.btn:SetShown(key ~= "chars")
        if key == "chars" and picker.menu then picker.menu:Hide() end
    end
    self:Refresh()
end

function UI:Show(page, sub)
    if not frame then CreateMain() end
    frame:Show()
    self:ShowPage(page or self.page or "balance")
    UpdateScanBars()
end

function UI:Toggle()
    if frame and frame:IsShown() then frame:Hide() else self:Show() end
end

function UI:Refresh()
    if not frame or not frame:IsShown() then return end
    self:UpdateStatus()
    if self.page == "balance" then self:RefreshBalance()
    elseif self.page == "loot" then self:RefreshLoot()
    elseif self.page == "craft" then self:RefreshCraft()
    elseif self.page == "ah" then self:RefreshAH()
    elseif self.page == "tips" then self:RefreshTips()
    elseif self.page == "deals" then self:RefreshDeals()
    elseif self.page == "heat" then self:RefreshHeatPage()
    elseif self.page == "farm" then self:RefreshFarm()
    elseif self.page == "nodes" then self:RefreshNodes()
    elseif self.page == "chars" then self:RefreshChars()
    elseif self.page == "stats" then self:RefreshStats()
    elseif self.page == "qol" then self:RefreshQoL() end
end

local pending = false
local function QueueRefresh()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function() pending = false; UI:Refresh() end)
end

T:Listen("LEDGER_UPDATED", QueueRefresh)
T:Listen("PRICES_UPDATED", QueueRefresh)
T:Listen("RECIPES_UPDATED", QueueRefresh)
T:Listen("AH_SHOW", QueueRefresh)
T:Listen("AH_CLOSED", QueueRefresh)
T:On("GET_ITEM_INFO_RECEIVED", function() if frame and frame:IsShown() then QueueRefresh() end end)
T:On("BAG_UPDATE_DELAYED", function() if UI.page == "loot" then QueueRefresh() end end)

----------------------------------------------------------------------
-- Botón en la casa de subastas
----------------------------------------------------------------------
local ahButton

local function UpdateAHButton()
    if not ahButton then return end
    if T.Prices.scanning then
        ahButton:SetText(UI.ScanText(true))
        ahButton:Disable()
    else
        local ok, wait = T.Prices:CanFullScan()
        ahButton:SetText(ok and Tr["Stonks Forever: Escanear"] or (Tr["Escanear (%d min)"]):format(math.ceil(wait / 60)))
        ahButton:SetEnabled(ok)
    end
end

T:Listen("AH_SHOW", function()
    local parent = AuctionHouseFrame or AuctionFrame
    if not parent then return end
    if not ahButton then
        ahButton = Button(parent, Tr["Stonks Forever: Escanear"], 190, function() T.Prices:StartScan() end)
        ahButton:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", 0, -2)
        local open = Button(parent, Tr["Panel"], 70, function() UI:Toggle() end)
        open:SetPoint("RIGHT", ahButton, "LEFT", -4, 0)
        local auto = AutoCheck(parent)
        auto:SetPoint("RIGHT", open, "LEFT", -44, 0)
        local quick = Button(parent, Tr["Venta rápida"], 110, function() UI:ToggleQuickSell() end)
        quick:SetPoint("RIGHT", auto, "LEFT", -8, 0)
        quick:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(Tr["Venta rápida"])
            GameTooltip:AddLine(Tr["Prepara la publicación de todo lo que conviene subastar de tus bolsas, al precio mínimo actual."], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        quick:SetScript("OnLeave", function() GameTooltip:Hide() end)
        UI:BuildScanPanel(parent)
        ahButton:SetScript("OnUpdate", function(self, elapsed)
            self.t = (self.t or 0) + elapsed
            if self.t > 1 then self.t = 0; UpdateAHButton() end
        end)
    end
    if UI.scanPanel then UI.scanPanel:Show(); UI:RefreshScanPanel() end
    UpdateAHButton()
    UpdateScanBars()
end)
T:Listen("SCAN_PROGRESS", function() UpdateAHButton(); UI:UpdateStatus(); UpdateScanBars() end)
T:Listen("PRICES_UPDATED", UpdateAHButton)

----------------------------------------------------------------------
-- Panel de escaneo, a la derecha de la subasta: barra, estado y registro
----------------------------------------------------------------------
local LOG_COLORS = { good = "|cff40ff40", bad = "|cffff5050", warn = "|cffffd100" }

function UI:BuildScanPanel(parent)
    local f = Panel(parent, 0.05, 0.05, 0.07, 0.95, "win")
    f:SetSize(300, 230)
    f:SetPoint("TOPLEFT", parent, "TOPRIGHT", 6, 0)
    f:EnableMouse(true)
    self.scanPanel = f

    local title = Text(f, "GameFontNormal"); title:SetPoint("TOPLEFT", 12, -10)
    title:SetText(Tr["Escaneo de la subasta"])
    f.title = title
    -- Cerrar lo oculta hasta la próxima vez que abras la subasta
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", 2, 2)

    f.state = Text(f, FONT); f.state:SetPoint("TOPLEFT", 12, -34); f.state:SetPoint("RIGHT", -12, 0)
    f.next = Text(f, FONT); f.next:SetPoint("TOPLEFT", 12, -50); f.next:SetPoint("RIGHT", -12, 0)
    f.count = Text(f, FONT); f.count:SetPoint("TOPLEFT", 12, -66); f.count:SetPoint("RIGHT", -12, 0)

    local bar = ProgressBar(f, 276, 16)
    bar:SetPoint("TOPLEFT", 12, -88)
    f.idle = Text(f, "GameFontDisableSmall", "CENTER"); f.idle:SetPoint("CENTER", bar, "CENTER")
    bar.onShow = function(shown) f.idle:SetShown(not shown) end

    local sep = f:CreateTexture(nil, "ARTWORK")
    T.Skin:Tint(sep, 0.6, "sep"); sep:SetHeight(1)
    sep:SetPoint("TOPLEFT", 12, -114); sep:SetPoint("TOPRIGHT", -12, -114)
    local lt = Text(f, "GameFontDisableSmall"); lt:SetPoint("TOPLEFT", 12, -120)
    lt:SetText(Tr["Registro"])

    f.log = Text(f, FONT)
    f.log:SetPoint("TOPLEFT", 12, -136); f.log:SetPoint("BOTTOMRIGHT", -12, 10)
    f.log:SetJustifyV("TOP"); f.log:SetWordWrap(true)

    f:SetScript("OnUpdate", function(self, elapsed)
        self.t = (self.t or 0) + elapsed
        if self.t > 1 then self.t = 0; UI:RefreshScanPanel() end
    end)
    UpdateScanBars()
end

function UI:RefreshScanPanel()
    local f = self.scanPanel
    if not f or not f:IsShown() then return end
    local P = T.Prices
    f.title:SetText(Tr["Escaneo de la subasta"] .. "  |cff888888·|r  " ..
        (P.active == "neutral" and "|cffffd100" or "|cff40c0ff") .. P:Label() .. "|r")
    if P.scanning then
        f.state:SetText(Tr["|cffaaaaaaEstado:|r "] .. "|cff40ff40" .. UI.ScanText() .. "|r")
    else
        f.state:SetText(Tr["|cffaaaaaaEstado:|r "] .. Tr["en espera"])
    end
    local ok, wait = P:CanFullScan()
    local nxt
    if P.scanning then nxt = Tr["en curso"]
    elseif ok then nxt = "|cff40ff40" .. Tr["disponible ya"] .. "|r"
    else nxt = (Tr["en %s"]):format(T.Duration(wait)) end
    if T.settings.autoScan then nxt = nxt .. Tr["  |cff888888(automático)|r"] end
    f.next:SetText(Tr["|cffaaaaaaÚltimo:|r "] .. T.Ago(T.Prices:Book().lastFullScan) .. Tr["   |cffaaaaaaPróximo:|r "] .. nxt)
    f.count:SetText((Tr["|cffaaaaaaPrecios guardados:|r %d objetos"]):format(P:Count()))
    f.idle:SetText(ok and Tr["Listo para escanear"] or Tr["Escaneo hecho"])

    local lines = {}
    for _, e in ipairs(P.log) do
        lines[#lines + 1] = "|cff888888" .. date("%H:%M", e.t) .. "|r  " .. (LOG_COLORS[e.kind] or "") .. e.text .. (e.kind and "|r" or "")
    end
    if #lines == 0 then lines[1] = "|cff888888" .. Tr["Aún no hay nada en esta sesión."] .. "|r" end
    f.log:SetText(table.concat(lines, "\n"))
end

T:Listen("SCAN_LOG", function() UI:RefreshScanPanel() end)
T:Listen("SCAN_PROGRESS", function() UI:RefreshScanPanel() end)

----------------------------------------------------------------------
-- Venta rápida: publica en la subasta lo que el addon recomienda subastar,
-- al precio mínimo actual. El juego exige un clic por publicación, así que
-- cada pulsación del botón publica el siguiente objeto de la lista.
----------------------------------------------------------------------
local qs = {}
local DURATIONS = { { 1, "12 h" }, { 2, "24 h" }, { 3, "48 h" } }
local PRICE_MAX_AGE = 6 * 3600   -- precios más viejos se marcan como dudosos

local function IsCommodity(loc)
    local AH = C_AuctionHouse
    if not (AH and AH.GetItemCommodityStatus and Enum and Enum.ItemCommodityStatus) then return nil end
    local ok, st = pcall(AH.GetItemCommodityStatus, loc)
    if not ok then return nil end
    if st == Enum.ItemCommodityStatus.Commodity then return true end
    if st == Enum.ItemCommodityStatus.Item then return false end
    return nil
end

-- Lista de publicaciones: { itemID, bag, slot, qty, unit, commodity, old }
function UI:BuildQuickSell()
    local A, P = T.Analysis, T.Prices
    local cut = T.Prices:Cut()
    local margin = T.settings.vendorMargin or 0.15
    local list, byItem = {}, {}
    local numBags = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, numBags do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            if id and not info.isBound and not info.isLocked then
                local e = A:Evaluate(id)
                local market, minPrice, last = P:Get(id)
                local unit = minPrice or market
                local vendor = A:Vendor(id) or 0
                -- Criterios: el addon recomienda subastarlo tal cual (no craftear ni vendedor)
                -- y al precio mínimo sigue compensando frente al vendedor
                if e and e.rawSrc == "subasta" and not e.path and not e.deRec and unit and unit > 0
                    and unit * (1 - cut) >= vendor * (1 + margin) then
                    local loc = ItemLocation and ItemLocation:CreateFromBagAndSlot(bag, slot)
                    local commodity = loc and IsCommodity(loc)
                    if commodity ~= nil then
                        local old = not last or (time() - last) > PRICE_MAX_AGE
                        if commodity then
                            -- Las materias primas se publican juntas (todas las que lleves)
                            local entry = byItem[id]
                            if entry then entry.qty = entry.qty + (info.stackCount or 1)
                            else
                                entry = { itemID = id, bag = bag, slot = slot, qty = info.stackCount or 1,
                                          unit = math.floor(unit), commodity = true, old = old }
                                byItem[id] = entry
                                list[#list + 1] = entry
                            end
                        else
                            list[#list + 1] = { itemID = id, bag = bag, slot = slot, qty = 1,
                                                unit = math.floor(unit), commodity = false, old = old }
                        end
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.unit * a.qty > b.unit * b.qty end)
    return list
end

local function Deposit(e, duration)
    local AH = C_AuctionHouse
    local ok, d
    if e.commodity and AH.CalculateCommodityDeposit then
        ok, d = pcall(AH.CalculateCommodityDeposit, e.itemID, duration, e.qty)
    elseif not e.commodity and AH.CalculateItemDeposit then
        ok, d = pcall(AH.CalculateItemDeposit, ItemLocation:CreateFromBagAndSlot(e.bag, e.slot), duration, e.qty)
    end
    return ok and d or nil
end

local function BuildQSFrame()
    local f = Panel(UIParent, 0.05, 0.05, 0.07, 0.97)
    f:SetSize(380, 440)
    f:SetFrameStrata("HIGH"); f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local parent = AuctionHouseFrame or AuctionFrame
    if UI.scanPanel then f:SetPoint("TOPLEFT", UI.scanPanel, "BOTTOMLEFT", 0, -6)
    elseif parent then f:SetPoint("TOPLEFT", parent, "TOPRIGHT", 6, 0) else f:SetPoint("CENTER") end

    local title = Text(f, "GameFontNormal"); title:SetPoint("TOPLEFT", 12, -10)
    title:SetText(Tr["Venta rápida"])
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", 2, 2)
    qs.info = Text(f, "GameFontDisableSmall"); qs.info:SetPoint("TOPLEFT", 12, -28); qs.info:SetPoint("RIGHT", -12, 0)
    qs.info:SetWordWrap(true)
    qs.info:SetText(Tr["Objetos de tus bolsas que conviene subastar, al precio mínimo actual. El juego pide un clic por cada publicación."])

    qs.list = List(f, {
        { title = Tr["Objeto"], x = 4, w = 150, icon = true },
        { title = Tr["Cant."], x = 156, w = 36, justify = "RIGHT" },
        { title = Tr["Precio/u"], x = 196, w = 70, justify = "RIGHT" },
        { title = Tr["Total"], x = 270, w = 70, justify = "RIGHT" },
    })
    qs.list.box:SetPoint("TOPLEFT", 8, -60); qs.list.box:SetPoint("BOTTOMRIGHT", -8, 96)
    qs.empty = Text(qs.list.box, "GameFontDisable", "CENTER")
    qs.empty:SetPoint("CENTER"); qs.empty:SetWidth(300); qs.empty:SetWordWrap(true)
    qs.empty:SetText(Tr["No hay nada en tus bolsas que convenga subastar ahora mismo."])

    qs.summary = Text(f, FONT); qs.summary:SetPoint("BOTTOMLEFT", 12, 74); qs.summary:SetPoint("RIGHT", -12, 0)

    qs.duration = ButtonGroup(f, DURATIONS, 56, function(key)
        T.settings.postDuration = key
        UI:RefreshQuickSell()
    end)
    qs.duration.first:SetPoint("BOTTOMLEFT", 12, 44)
    for _, b in ipairs(qs.duration.buttons) do b:SetHeight(20) end
    qs.duration:Select(T.settings.postDuration or 2)
    local dl = Text(f, "GameFontDisableSmall"); dl:SetPoint("LEFT", qs.duration.buttons[#qs.duration.buttons], "RIGHT", 8, 0)
    dl:SetText(Tr["duración"])

    qs.post = Button(f, Tr["Publicar"], 250, function() UI:QuickSellNext() end)
    qs.post:SetHeight(26); qs.post:SetPoint("BOTTOMLEFT", 10, 12)
    qs.skip = Button(f, Tr["Saltar"], 100, function()
        table.remove(qs.queue, 1)
        UI:RefreshQuickSell(true)
    end)
    qs.skip:SetHeight(26); qs.skip:SetPoint("BOTTOMRIGHT", -10, 12)

    f:RegisterEvent("BAG_UPDATE_DELAYED")
    f:SetScript("OnEvent", function() if f:IsShown() then UI:RefreshQuickSell() end end)
    T:Listen("AH_CLOSED", function() f:Hide() end)
    f:Hide()
    qs.frame = f
end

-- keepQueue = true mantiene el orden actual (tras saltar); si no, se recalcula
function UI:RefreshQuickSell(keepQueue)
    if not qs.frame then return end
    if not keepQueue or not qs.queue then qs.queue = self:BuildQuickSell() end
    local dur = qs.duration.selected or 2
    local total, deposits = 0, 0
    for _, e in ipairs(qs.queue) do
        total = total + e.unit * e.qty
        deposits = deposits + (Deposit(e, dur) or 0)
    end
    qs.empty:SetShown(#qs.queue == 0)
    qs.summary:SetText((Tr["%d publicaciones  ·  si se vende todo: %s  ·  fianzas: %s"]):format(
        #qs.queue, T.Money(total * (1 - T.Prices:Cut())), T.Money(deposits)))
    qs.list:SetData(qs.queue, function(row, e)
        local _, _, _, icon = T.ItemInfo(e.itemID)
        row.itemID = e.itemID
        row.icon:SetTexture(icon or 134400)
        row.cells[1]:SetText(T.ItemName(e.itemID) .. (e.old and " |cff888888" .. Tr["(precio viejo)"] .. "|r" or ""))
        row.cells[2]:SetText(e.qty)
        row.cells[3]:SetText(T.Money(e.unit))
        row.cells[4]:SetText(T.Money(e.unit * e.qty))
        if not row.tint then
            row.tint = row:CreateTexture(nil, "BACKGROUND", nil, 1); row.tint:SetAllPoints()
        end
        if e == qs.queue[1] then row.tint:SetColorTexture(1, 0.82, 0, 0.16) else row.tint:SetColorTexture(0, 0, 0, 0) end
    end)
    local nextE = qs.queue[1]
    if nextE then
        qs.post:SetText((Tr["Publicar: %s x%d"]):format(T.ItemName(nextE.itemID), nextE.qty))
        qs.post:Enable(); qs.skip:Enable()
    else
        qs.post:SetText(Tr["Nada que publicar"])
        qs.post:Disable(); qs.skip:Disable()
    end
end

-- Publica el primero de la lista (debe llamarse desde un clic)
function UI:QuickSellNext()
    local e = qs.queue and qs.queue[1]
    local AH = C_AuctionHouse
    if not e or not AH or not T.Prices:IsAHOpen() then return end
    if AH.IsThrottledMessageSystemReady and not AH.IsThrottledMessageSystemReady() then
        T:Print(Tr["la subasta va con retraso: espera un segundo y vuelve a pulsar."])
        return
    end
    local info = C_Container.GetContainerItemInfo(e.bag, e.slot)
    if not info or info.itemID ~= e.itemID then
        return self:RefreshQuickSell()   -- las bolsas han cambiado: recalculamos
    end
    local loc = ItemLocation:CreateFromBagAndSlot(e.bag, e.slot)
    local dur = qs.duration.selected or 2
    local ok, err
    if e.commodity then
        ok, err = pcall(AH.PostCommodity, loc, dur, e.qty, e.unit)
    else
        ok, err = pcall(AH.PostItem, loc, dur, 1, nil, e.unit)
    end
    if not ok then
        T:Print(Tr["no se pudo publicar: "] .. tostring(err))
        return
    end
    T:Print((Tr["publicado: %s x%d a %s/u."]):format(T.ItemName(e.itemID), e.qty, T.Money(e.unit)))
    table.remove(qs.queue, 1)
    self:RefreshQuickSell(true)
end

function UI:ToggleQuickSell()
    if not qs.frame then BuildQSFrame() end
    if qs.frame:IsShown() then qs.frame:Hide() return end
    qs.queue = nil
    qs.frame:Show()
    self:RefreshQuickSell()
end

----------------------------------------------------------------------
-- Botón del minimapa
----------------------------------------------------------------------
local mini

function UI:UpdateMinimap()
    if not mini then return end
    -- EllesmereUI y otros recogen los botones en un cajón propio: ahí manda él
    if mini:GetParent() ~= Minimap then return end
    local angle = math.rad(T.settings.minimap.angle or 215)
    local r = (Minimap:GetWidth() / 2) + 6
    mini:ClearAllPoints()
    mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
    mini:SetShown(not T.settings.minimap.hide)
end

T:OnInit(function()
    mini = CreateFrame("Button", "StonksForeverMinimapButton", Minimap)
    mini:SetSize(31, 31)
    mini:SetFrameStrata("MEDIUM"); mini:SetFrameLevel(8)
    local bg = mini:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(24, 24); bg:SetPoint("CENTER")
    local icon = mini:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(UI.ICON)
    icon:SetSize(21, 21); icon:SetPoint("CENTER")
    -- recorte redondo para que encaje en el marco del minimapa
    local mask = mini:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    local border = mini:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(50, 50); border:SetPoint("TOPLEFT")
    -- efecto de pulsado
    mini:SetScript("OnMouseDown", function() icon:SetSize(18, 18) end)
    mini:SetScript("OnMouseUp", function() icon:SetSize(21, 21) end)
    mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    mini:RegisterForClicks("AnyUp")
    mini:RegisterForDrag("LeftButton")
    mini:SetScript("OnClick", function(self, btn) GameTooltip:Hide(); UI:OnLauncherClick(btn, self) end)
    mini:SetScript("OnDragStart", function(self)
        if self:GetParent() ~= Minimap then return end
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            T.settings.minimap.angle = math.deg(math.atan2(cy / s - my, cx / s - mx))
            UI:UpdateMinimap()
        end)
    end)
    mini:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    mini:SetScript("OnEnter", function(self) UI:ShowLauncherTooltip(self, "ANCHOR_LEFT") end)
    mini:SetScript("OnLeave", function() GameTooltip:Hide() end)
    UI:UpdateMinimap()
end)

----------------------------------------------------------------------
-- Lanzador compartido (botón del minimapa y cajón de addons del minimapa)
----------------------------------------------------------------------
-- Menú del clic derecho: controles de la sesión de farmeo y accesos rápidos
local launcherMenu

local function BuildLauncherMenu()
    local m = Panel(UIParent, 0.05, 0.05, 0.07, 0.97)
    m:SetFrameStrata("DIALOG"); m:SetClampedToScreen(true); m:EnableMouse(true)
    m:SetWidth(210)
    m.rows = {}
    m.title = Text(m, "GameFontNormalSmall"); m.title:SetPoint("TOPLEFT", 10, -8)
    m.title:SetText(Tr["|cffffd100Stonks|r |cff40c0ffForever|r"])
    -- Se cierra solo al alejar el ratón un momento
    m:SetScript("OnUpdate", function(self, elapsed)
        if MouseIsOver(self) or (self.owner and MouseIsOver(self.owner)) then self.away = 0; return end
        self.away = (self.away or 0) + elapsed
        if self.away > 1.2 then self:Hide() end
    end)
    m:Hide()
    tinsert(UISpecialFrames, "StonksForeverLauncherMenu")
    _G.StonksForeverLauncherMenu = m
    return m
end

local function MenuRow(m, i)
    local row = m.rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, m)
    row:SetHeight(20)
    row:SetPoint("TOPLEFT", 4, -24 - (i - 1) * 20); row:SetPoint("RIGHT", -4, 0)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(); T.Skin:Tint(hl, 0.14)
    row.text = Text(row, FONT); row.text:SetPoint("LEFT", 8, 0); row.text:SetPoint("RIGHT", -6, 0)
    row.line = row:CreateTexture(nil, "ARTWORK")
    row.line:SetHeight(1); row.line:SetPoint("LEFT", 6, 0); row.line:SetPoint("RIGHT", -6, 0)
    T.Skin:Tint(row.line, 0.9, "line")
    m.rows[i] = row
    return row
end

function UI:OpenLauncherMenu(owner)
    launcherMenu = launcherMenu or BuildLauncherMenu()
    local m = launcherMenu
    if m:IsShown() and m.owner == owner then m:Hide(); return end
    local F = T.Farm
    local items = {}
    local function add(text, fn) items[#items + 1] = { text = text, fn = fn } end
    local function sep() items[#items + 1] = { sep = true } end

    -- Sesión de farmeo
    if F and F:IsActive() then
        local v = F:Value(F:Current())
        add((Tr["|cffaaaaaaSesión: %s · %s|r"]):format(T.Clock(v.secs), T.Money(v.total, true)), nil)
        if F:IsRunning() then add(Tr["|cffffd100Pausar sesión de farmeo|r"], function() F:Pause() end)
        else add(Tr["|cff4ce666Reanudar sesión de farmeo|r"], function() F:Resume() end) end
        add(Tr["|cfff25959Terminar sesión de farmeo|r"], function() F:Stop() end)
        local hidden = T.settings.farmTrackerHidden or F:Current().hidden
        add(hidden and Tr["Mostrar contador en pantalla"] or Tr["Ocultar contador en pantalla"], function()
            T.settings.farmTrackerHidden = not hidden or nil
            if F:Current() then F:Current().hidden = nil end
            UI:UpdateTracker()
        end)
    else
        add(Tr["|cff4ce666Empezar sesión de farmeo|r"], function() F:Start() end)
    end
    sep()
    add(Tr["Abrir panel"], function() UI:Show() end)
    add(Tr["Ayuda"], function() UI:ShowGuide() end)
    add(Tr["Ver sesiones de farmeo"], function() UI:Show("farm") end)
    add(Tr["Ver botín y bolsas"], function() UI:Show("loot") end)
    if T.Prices:IsAHOpen() then add(Tr["Escanear subasta"], function() T.Prices:StartScan() end) end

    for i, it in ipairs(items) do
        local row = MenuRow(m, i)
        row.line:SetShown(it.sep == true)
        row.text:SetShown(not it.sep)
        row.text:SetText(it.text or "")
        row:SetEnabled(it.fn ~= nil)
        row:SetScript("OnClick", function()
            m:Hide()
            if it.fn then it.fn() end
        end)
        row:Show()
    end
    for i = #items + 1, #m.rows do m.rows[i]:Hide() end
    m:SetHeight(30 + #items * 20)

    m.owner = owner
    m:ClearAllPoints()
    if owner then
        m:SetPoint("TOPRIGHT", owner, "BOTTOMLEFT", 8, 4)
    else
        local x, y = GetCursorPosition()
        local s = UIParent:GetEffectiveScale()
        m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s - 8, y / s + 8)
    end
    m.away = 0
    m:Show()
end

function UI:OnLauncherClick(btn, owner)
    if btn == "RightButton" then self:OpenLauncherMenu(owner) else self:Toggle() end
end

function UI:ShowLauncherTooltip(owner, anchor)
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_LEFT")
    GameTooltip:AddLine(Tr["|T"] .. UI.ICON .. Tr[":16|t |cffffd100Stonks|r |cff40c0ffForever|r"])
    if T.Ledger and T.Ledger.session then
        GameTooltip:AddDoubleLine(Tr["Sesión (neto)"], T.Money(T.Ledger:Totals("session").net, true), 1, 1, 1, 1, 1, 1)
        GameTooltip:AddDoubleLine(Tr["Hoy (neto)"], T.Money(T.Ledger:Totals("today").net, true), 1, 1, 1, 1, 1, 1)
        GameTooltip:AddDoubleLine(Tr["Precios"], T.Prices:Count() .. Tr[" objetos · "] .. T.Ago(T.Prices:Book().lastFullScan), 1, 1, 1, 0.8, 0.8, 0.8)
    end
    GameTooltip:AddLine(" ")
    if T.Farm and T.Farm:IsActive() then
        local v = T.Farm:Value(T.Farm:Current())
        GameTooltip:AddDoubleLine(T.Farm:IsRunning() and Tr["Farmeando"] or Tr["Farmeo en pausa"],
            T.Clock(v.secs) .. "  ·  " .. T.Money(v.total, true), 0.3, 0.9, 0.4, 1, 1, 1)
    end
    GameTooltip:AddLine(Tr["Clic: abrir panel  ·  Clic derecho: menú (farmeo, bolsas...)"], 0.7, 0.7, 0.7)
    if owner == mini then GameTooltip:AddLine(Tr["Arrastra para moverlo  ·  /sf minimapa para ocultarlo"], 0.5, 0.5, 0.5) end
    GameTooltip:Show()
end

----------------------------------------------------------------------
-- Guía de bienvenida (sale la primera vez y desde "Ayuda")
----------------------------------------------------------------------
local GUIDE = {
    { UI.ICON, "Bienvenido a Stonks Forever", "Stonks Forever te dice cuánto vale todo lo que consigues y lleva la cuenta de tu oro: lo que ganas, lo que gastas y en qué.\n\nEsta guía tarda un minuto. Puedes volver a verla cuando quieras desde el menú del botón del minimapa (clic derecho > Ayuda) o con /sf ayuda." },
    { "Interface\\Icons\\INV_Misc_Coin_02", "1. Escanea la subasta", "Ve a la casa de subastas: con la casilla Auto marcada, el addon la escanea solo al abrirla (el servidor permite un escaneo completo cada 15 minutos). Verás una barra de progreso.\n\nCuando buscas un objeto en la subasta, su precio también se actualiza al momento." },
    { "Interface\\Icons\\INV_Misc_Note_02", "2. Mira los tooltips", "Pasa el ratón por cualquier objeto: verás su precio en subasta, el del vendedor y una recomendación en amarillo (venderlo en subasta, al vendedor o craftearlo).\n\nSi lo vende un NPC, también verás quién, dónde y si compensa revenderlo." },
    { "Interface\\Icons\\INV_Misc_Bag_10", "3. El panel", "Escribe /sf o haz clic en el botón del minimapa. En el menú de la izquierda tienes:\n- Balance: ingresos, gastos, gráficas y análisis.\n- Botín y bolsas: lo que te cae y lo que llevas.\n- Crafteos: qué recetas dan beneficio.\n- Ventas AH: tus subastas, ventas y pérdidas.\n- Cuenta: todos tus personajes." },
    { "Interface\\Icons\\INV_Misc_PocketWatch_01", "4. Sesiones de farmeo", "Antes de salir a farmear, haz clic derecho en el botón del minimapa y elige Empezar sesión de farmeo. Saldrá un contador en pantalla con el tiempo, lo que llevas y el oro por hora.\n\nAl terminar, la sesión queda guardada en Sesiones para comparar." },
    { "Interface\\Icons\\INV_Misc_Book_09", "5. Consejos y estadísticas", "Consejos te dice qué te renta farmear: tu mejor zona, el material que más vale en la zona en la que estás, qué objetos de vendedor se pueden revender y lo más caro de la subasta.\n\nEstadísticas guarda tus récords: mayor cantidad de oro, mejor día, mejor venta..." },
    { "Interface\\Icons\\INV_Misc_Spyglass_03", "¡Listo!", "Un par de trucos:\n- Abre tus profesiones una vez para que el addon aprenda tus recetas.\n- Abre la ventana de los vendedores que visites para descubrir reventas.\n- El botón ES / EN de abajo cambia el idioma.\n\nTodo se guarda en tu PC. ¡Que suban esos stonks!" }
}
local guide

local function BuildGuide()
    local g = Panel(UIParent, 0.05, 0.05, 0.07, 0.98)
    g:SetSize(540, 330); g:SetPoint("CENTER", 0, 60)
    g:SetFrameStrata("DIALOG"); g:SetClampedToScreen(true)
    g:SetMovable(true); g:EnableMouse(true); g:RegisterForDrag("LeftButton")
    g:SetScript("OnDragStart", g.StartMoving); g:SetScript("OnDragStop", g.StopMovingOrSizing)
    T.Skin:Edge(g, "accent")
    _G.StonksForeverGuide = g
    tinsert(UISpecialFrames, "StonksForeverGuide")

    local head = Text(g, "GameFontNormalSmall"); head:SetPoint("TOPLEFT", 14, -12)
    head:SetText(Tr["|cffffd100Stonks|r |cff40c0ffForever|r  ·  Guía"])
    local close = CreateFrame("Button", nil, g, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() UI:CloseGuide() end)

    g.icon = g:CreateTexture(nil, "ARTWORK")
    g.icon:SetSize(64, 64); g.icon:SetPoint("TOPLEFT", 20, -40)
    g.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    g.title = Text(g, "GameFontNormalHuge"); g.title:SetPoint("TOPLEFT", g.icon, "TOPRIGHT", 16, -4); g.title:SetPoint("RIGHT", -20, 0)
    g.body = Text(g, "GameFontHighlight"); g.body:SetPoint("TOPLEFT", g.icon, "TOPRIGHT", 16, -36); g.body:SetPoint("RIGHT", -24, 0)
    g.body:SetWordWrap(true); g.body:SetJustifyV("TOP"); g.body:SetSpacing(3)

    g.prev = Button(g, Tr["Anterior"], 100, function() UI:GuidePage(g.page - 1) end)
    g.prev:SetPoint("BOTTOMLEFT", 14, 12)
    g.next = Button(g, Tr["Siguiente"], 120, function()
        if g.page >= #GUIDE then UI:CloseGuide() else UI:GuidePage(g.page + 1) end
    end)
    g.next:SetPoint("BOTTOMRIGHT", -14, 12)
    g.skip = Button(g, Tr["Saltar guía"], 100, function() UI:CloseGuide() end)
    g.skip:SetPoint("RIGHT", g.next, "LEFT", -6, 0)

    -- Puntitos de progreso
    g.dots = {}
    for i = 1, #GUIDE do
        local d = g:CreateTexture(nil, "ARTWORK")
        d:SetSize(8, 8); d:SetTexture("Interface\\Buttons\\WHITE8x8")
        d:SetPoint("BOTTOM", g, "BOTTOM", (i - (#GUIDE + 1) / 2) * 14, 20)
        g.dots[i] = d
    end
    g:Hide()
    return g
end

function UI:GuidePage(i)
    guide = guide or BuildGuide()
    i = math.max(1, math.min(#GUIDE, i))
    guide.page = i
    local pg = GUIDE[i]
    guide.icon:SetTexture(pg[1])
    guide.title:SetText(Tr[pg[2]])
    guide.body:SetText(Tr[pg[3]])
    guide.prev:SetEnabled(i > 1)
    guide.next:SetText(i == #GUIDE and Tr["¡A por ello!"] or Tr["Siguiente"])
    guide.skip:SetShown(i < #GUIDE)
    for n, d in ipairs(guide.dots) do
        if n == i then d:SetVertexColor(T.Skin:Accent()) else d:SetVertexColor(0.4, 0.4, 0.45, 1) end
    end
end

function UI:ShowGuide()
    guide = guide or BuildGuide()
    self:GuidePage(1)
    guide:Show()
end

function UI:CloseGuide()
    if guide then guide:Hide() end
    T.settings.guideSeen = T.version
end

-- La primera vez que se usa el addon, la guía sale sola
T:OnInit(function()
    if not T.settings.guideSeen then
        C_Timer.After(4, function() if not InCombatLockdown() then UI:ShowGuide() end end)
    end
end)

-- Funciones globales que usa el .toc (## AddonCompartmentFunc ...)
function StonksForever_OnCompartmentClick(_, btn)
    UI:OnLauncherClick(btn)
end
function StonksForever_OnCompartmentEnter(_, frame)
    UI:ShowLauncherTooltip(frame, "ANCHOR_LEFT")
end
function StonksForever_OnCompartmentLeave()
    GameTooltip:Hide()
end

-- Ayudantes de la interfaz para otros módulos (ventana de precio...)
UI.H = { Text = Text, Panel = Panel, Button = Button, List = List, ButtonGroup = ButtonGroup, FONT = FONT }
