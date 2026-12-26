-- StonksForever: skins (colores, fondo, bordes y botones de todas las ventanas). Se cambian al momento.
local _, T = ...
local Tr = T.Tr

local S = {}
T.Skin = S

local WHITE = "Interface\\Buttons\\WHITE8x8"
local MEDIA = "Interface\\AddOns\\StonksForever\\Media\\skin_"

-- win = ventanas, inset = cuadros y listas, card = tarjetas, line = bordes, accent = títulos y selección.
-- button = botones planos de ese color (sin él, los del juego). art = dibujo del fondo y su fuerza.
-- round = borde redondeado en las ventanas. Verde y rojo (ganar y perder) son iguales en todas.
S.LIST = {
    { key = "clasica", name = "Clásica", win = { 0.05, 0.05, 0.07 }, line = { 0.25, 0.25, 0.3 },
        accent = { 1, 0.82, 0 }, bar = { 1, 0.75, 0.1 }, sep = { 0.4, 0.35, 0.1 } },
    { key = "medianoche", name = "Medianoche", win = { 0.035, 0.055, 0.11 }, inset = { 0.02, 0.03, 0.07 }, card = { 0.06, 0.09, 0.17 },
        line = { 0.15, 0.24, 0.4 }, accent = { 0.35, 0.78, 1 }, button = { 0.09, 0.17, 0.3 }, art = { "lines", 0.035 }, glow = 0.12 },
    { key = "esmeralda", name = "Esmeralda", win = { 0.03, 0.07, 0.065 }, inset = { 0.015, 0.04, 0.038 }, card = { 0.05, 0.11, 0.1 },
        line = { 0.1, 0.29, 0.25 }, accent = { 0.05, 0.82, 0.62 }, button = { 0.05, 0.21, 0.18 }, glow = 0.12 },
    { key = "horda", name = "Horda", win = { 0.09, 0.03, 0.03 }, inset = { 0.05, 0.018, 0.018 }, card = { 0.14, 0.05, 0.045 },
        line = { 0.42, 0.12, 0.1 }, accent = { 1, 0.55, 0.3 }, button = { 0.36, 0.06, 0.05 }, art = { "grain", 0.07 }, glow = 0.14, round = true },
    { key = "alianza", name = "Alianza", win = { 0.04, 0.07, 0.17 }, inset = { 0.025, 0.04, 0.1 }, card = { 0.07, 0.11, 0.25 },
        line = { 0.5, 0.42, 0.18 }, accent = { 1, 0.84, 0.4 }, button = { 0.1, 0.2, 0.46 }, art = { "grain", 0.05 }, glow = 0.1, round = true },
    { key = "cuero", name = "Cuero", win = { 0.13, 0.085, 0.05 }, inset = { 0.07, 0.045, 0.028 }, card = { 0.18, 0.12, 0.07 },
        line = { 0.42, 0.29, 0.16 }, accent = { 0.95, 0.76, 0.45 }, button = { 0.31, 0.19, 0.09 }, art = { "grain", 0.11 }, glow = 0.08, round = true },
    { key = "arcana", name = "Arcana", win = { 0.075, 0.04, 0.125 }, inset = { 0.042, 0.022, 0.075 }, card = { 0.12, 0.065, 0.19 },
        line = { 0.32, 0.18, 0.48 }, accent = { 0.82, 0.6, 1 }, button = { 0.24, 0.11, 0.37 }, art = { "stars", 0.3 }, glow = 0.16 },
    { key = "carbon", name = "Carbón", win = { 0.07, 0.07, 0.07 }, inset = { 0.04, 0.04, 0.04 }, card = { 0.11, 0.11, 0.11 },
        line = { 0.17, 0.17, 0.17 }, accent = { 0.95, 0.95, 0.95 }, button = { 0.17, 0.17, 0.17 } },
}

local byKey = {}
for _, s in ipairs(S.LIST) do byKey[s.key] = s end

function S:Get() return T.settings and byKey[T.settings.skin or ""] or S.LIST[1] end
function S:Accent() local a = self:Get().accent; return a[1], a[2], a[3] end
function S:Bar() local s = self:Get(); local a = s.bar or s.accent; return a[1], a[2], a[3] end
local function Sep(s)
    if s.sep then return s.sep[1], s.sep[2], s.sep[3] end
    return s.accent[1] * 0.45, s.accent[2] * 0.45, s.accent[3] * 0.45
end

-- Todo lo que hay que repintar al cambiar: { [objeto] = función que lo pinta con una skin }
local painted = {}
local function Register(obj, paint)
    painted[obj] = paint
    paint(S:Get())
    return obj
end

----------------------------------------------------------------------
-- Piezas
----------------------------------------------------------------------
local FLAT = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 }
local ROUND = { bgFile = WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 } }

-- Dibujo de fondo y brillo de arriba, dentro de un marco
local function Art(f, s, window)
    local round = s.round and window
    local pad = round and 3 or 1
    if s.art and not f.skinArt then f.skinArt = f:CreateTexture(nil, "BACKGROUND", nil, 1) end
    if f.skinArt then
        f.skinArt:SetShown(s.art ~= nil)
        if s.art then
            f.skinArt:ClearAllPoints()
            f.skinArt:SetPoint("TOPLEFT", pad, -pad); f.skinArt:SetPoint("BOTTOMRIGHT", -pad, pad)
            f.skinArt:SetTexture(MEDIA .. s.art[1], "REPEAT", "REPEAT")
            f.skinArt:SetHorizTile(true); f.skinArt:SetVertTile(true)
            f.skinArt:SetVertexColor(s.accent[1], s.accent[2], s.accent[3], s.art[2] * (window and 1 or 0.6))
        end
    end
    local glow = window and s.glow
    if glow and not f.skinGlow then
        f.skinGlow = f:CreateTexture(nil, "BACKGROUND", nil, 2)
        f.skinGlow:SetTexture(MEDIA .. "shade")
    end
    if f.skinGlow then
        f.skinGlow:SetShown(glow and true or false)
        if glow then
            f.skinGlow:ClearAllPoints()
            f.skinGlow:SetPoint("TOPLEFT", pad, -pad); f.skinGlow:SetPoint("TOPRIGHT", -pad, -pad); f.skinGlow:SetHeight(70)
            f.skinGlow:SetVertexColor(s.accent[1], s.accent[2], s.accent[3], glow)
        end
    end
end

local function EdgeColor(f, s)
    local e = f.skinEdge
    if e == "accent" then f:SetBackdropBorderColor(s.accent[1], s.accent[2], s.accent[3], 0.8)
    elseif e == "sep" then local r, g, b = Sep(s); f:SetBackdropBorderColor(r, g, b, 1)
    elseif e then f:SetBackdropBorderColor(e[1], e[2], e[3], 1)
    else f:SetBackdropBorderColor(s.line[1], s.line[2], s.line[3], 1) end
end

-- Marco de una ventana ("win"), un cuadro ("inset") o una tarjeta ("card"). base = su color en la Clásica
function S:Panel(f, kind, base)
    return Register(f, function(s)
        local c = s[kind] or base
        f:SetBackdrop(kind == "win" and s.round and ROUND or FLAT)
        f:SetBackdropColor(c[1], c[2], c[3], base[4])
        EdgeColor(f, s)
        Art(f, s, kind == "win")
    end)
end

-- Borde propio: "accent", "sep", { r, g, b } o nil (el normal de la skin)
function S:Edge(f, edge)
    f.skinEdge = edge
    EdgeColor(f, self:Get())
end

-- Marco que solo sigue a la skin en el borde (la barra de progreso)
function S:Border(f, edge)
    f.skinEdge = edge
    return Register(f, function(s) EdgeColor(f, s) end)
end

-- Textura del color de los títulos, del de los bordes o del de los separadores
function S:Tint(tex, alpha, role)
    return Register(tex, function(s)
        if role == "line" then tex:SetColorTexture(s.line[1] * 1.3, s.line[2] * 1.3, s.line[3] * 1.3, alpha)
        elseif role == "sep" then local r, g, b = Sep(s); tex:SetColorTexture(r, g, b, alpha)
        else tex:SetColorTexture(s.accent[1], s.accent[2], s.accent[3], alpha) end
    end)
end

function S:Title(fs)
    return Register(fs, function(s) fs:SetTextColor(s.accent[1], s.accent[2], s.accent[3]) end)
end

-- La marca de las casillas, del color de la skin
function S:Check(cb)
    return Register(cb, function(s)
        local mark = cb.GetCheckedTexture and cb:GetCheckedTexture()
        if not mark then return end
        local flat = s.button ~= nil
        mark:SetDesaturated(flat)
        if flat then mark:SetVertexColor(s.accent[1], s.accent[2], s.accent[3]) else mark:SetVertexColor(1, 1, 1) end
    end)
end

-- Botones: los del juego, o planos del color de la skin
local function ButtonFill(b, s)
    if not s.button then return end
    local on = b.skinOn
    local k = on and 1.25 or 1
    b.skinFill:SetColorTexture(math.min(1, s.button[1] * k), math.min(1, s.button[2] * k), math.min(1, s.button[3] * k), 1)
    if on then b.skinBorder:SetColorTexture(s.accent[1], s.accent[2], s.accent[3], 0.9)
    else b.skinBorder:SetColorTexture(s.button[1] + 0.14, s.button[2] + 0.14, s.button[3] + 0.14, 1) end
    local a = b:IsEnabled() == false and 0.4 or 1
    b.skinFill:SetAlpha(a); b.skinBorder:SetAlpha(a)
end

function S:Button(b)
    local game = {}
    for _, r in ipairs({ b:GetRegions() }) do
        if r.IsObjectType and r:IsObjectType("Texture") then game[#game + 1] = r end
    end
    local fonts = { b.GetNormalFontObject and b:GetNormalFontObject(), b.GetHighlightFontObject and b:GetHighlightFontObject() }
    b.skinBorder = b:CreateTexture(nil, "BACKGROUND", nil, 1); b.skinBorder:SetAllPoints()
    b.skinFill = b:CreateTexture(nil, "BACKGROUND", nil, 2)
    b.skinFill:SetPoint("TOPLEFT", 1, -1); b.skinFill:SetPoint("BOTTOMRIGHT", -1, 1)
    b.skinHover = b:CreateTexture(nil, "HIGHLIGHT"); b.skinHover:SetAllPoints(b.skinFill); b.skinHover:SetColorTexture(1, 1, 1, 0.1)
    local function Fill() ButtonFill(b, S:Get()) end
    b:HookScript("OnEnable", Fill); b:HookScript("OnDisable", Fill)
    return Register(b, function(s)
        local flat = s.button ~= nil
        for _, r in ipairs(game) do r:SetAlpha(flat and 0 or 1) end
        b.skinBorder:SetShown(flat); b.skinFill:SetShown(flat); b.skinHover:SetShown(flat)
        if fonts[1] then b:SetNormalFontObject(flat and GameFontHighlight or fonts[1]) end
        if fonts[2] then b:SetHighlightFontObject(flat and GameFontHighlight or fonts[2]) end
        ButtonFill(b, s)
        if b.skinOn ~= nil then S:Select(b, b.skinOn) end
    end)
end

-- Pestaña elegida (o no) en un grupo de botones
function S:Select(b, on)
    b.skinOn = on and true or false
    if on then b:LockHighlight(); b:GetFontString():SetTextColor(self:Accent())
    else b:UnlockHighlight(); b:GetFontString():SetTextColor(1, 1, 1) end
    if b.skinFill then ButtonFill(b, self:Get()) end
end

----------------------------------------------------------------------
-- Cambiar de skin
----------------------------------------------------------------------
function S:Set(key)
    if not byKey[key] then return false end
    T.settings.skin = key
    local s = byKey[key]
    for _, paint in pairs(painted) do paint(s) end
    T:Fire("SKIN_CHANGED")
    return true
end

-- Por nombre, sin tildes ni mayúsculas y en los dos idiomas: "/sf skin carbon"
function S:Find(text)
    text = T.Fold(text or "")
    for _, s in ipairs(S.LIST) do
        if s.key == text or T.Fold(s.name) == text or T.Fold(Tr[s.name]) == text then return s.key end
    end
end

-- Muestra en pequeño de una skin (para elegirla): siempre con sus colores, no con los de la que está puesta
function S:Sample(f, s)
    local inset, card = s.inset or { 0.03, 0.03, 0.05 }, s.card or { 0.08, 0.08, 0.11 }
    f:SetBackdrop(s.round and ROUND or FLAT)
    f:SetBackdropColor(s.win[1], s.win[2], s.win[3], 1)
    f:SetBackdropBorderColor(s.line[1], s.line[2], s.line[3], 1)
    Art(f, s, true)
    if f.skinGlow then f.skinGlow:SetHeight(26) end
    local function Box(x, y, w, h, c, a)
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetPoint("TOPLEFT", x, -y); t:SetSize(w, h); t:SetColorTexture(c[1], c[2], c[3], a or 1)
    end
    Box(8, 24, 26, 48, inset); Box(8, 28, 26, 8, s.accent, 0.2); Box(8, 28, 2, 8, s.accent)
    Box(38, 24, 42, 14, card); Box(84, 24, 42, 14, card)
    Box(42, 28, 16, 2, s.accent); Box(88, 28, 16, 2, s.accent)
    Box(38, 42, 88, 16, inset); Box(42, 46, 50, 2, { 1, 1, 1 }, 0.5); Box(42, 51, 34, 2, { 1, 1, 1 }, 0.3)
    Box(96, 62, 30, 10, s.button or { 0.5, 0.05, 0.03 })
end
