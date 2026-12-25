-- StonksForever: ruta por los nodos que has recolectado en una zona.
-- Ordena los sitios para dar la vuelta más corta, la dibuja en el mapa del mundo y
-- señala el siguiente punto en el minimapa. Son líneas rectas: no sabe de montañas ni agua.
local _, T = ...
local Tr = T.Tr

local R = {}
T.Route = R
local N = T.Nodes

local SAME = 45        -- yardas: sitios más juntos que esto son una sola parada
local ARRIVE = 35      -- yardas para dar una parada por visitada
local LOOK_AHEAD = 4   -- si te saltas alguna, cuenta la que alcances de las siguientes
local SPEED = 11.2     -- yardas por segundo con montura del 60 %
local FILTERS = { "all", "mine", "herb" }
local FILTER_NAME = { all = "Todo", mine = "Filones", herb = "Hierbas" }
R.filter = "all"

----------------------------------------------------------------------
-- Cálculo
----------------------------------------------------------------------
-- pts = { { X, Y }, ... } en yardas -> orden de la vuelta cerrada más corta que encuentra, y su largo
function R:Solve(pts)
    local n, D = #pts, {}
    for i = 1, n do
        D[i] = {}
        for j = 1, n do
            local dx, dy = pts[i].X - pts[j].X, pts[i].Y - pts[j].Y
            D[i][j] = math.sqrt(dx * dx + dy * dy)
        end
    end
    local function Length(o)
        local s = D[o[n]][o[1]]
        for i = 1, n - 1 do s = s + D[o[i]][o[i + 1]] end
        return s
    end
    local function Improve(o)
        local again = true
        while again do
            again = false
            -- Deshacer cruces: dar la vuelta a un tramo
            for i = 1, n - 2 do
                for j = i + 2, n do
                    if not (i == 1 and j == n) then
                        local a, b, c, d = o[i], o[i + 1], o[j], o[j % n + 1]
                        if D[a][c] + D[b][d] < D[a][b] + D[c][d] - 1e-6 then
                            local l, r = i + 1, j
                            while l < r do o[l], o[r] = o[r], o[l]; l, r = l + 1, r - 1 end
                            again = true
                        end
                    end
                end
            end
            -- Cambiar una parada de sitio
            for i = 1, n do
                local p, x, q = o[(i - 2) % n + 1], o[i], o[i % n + 1]
                local gain = D[p][x] + D[x][q] - D[p][q]
                local best, at = 1e-6, nil
                for j = 1, n do
                    local a, b = o[j], o[j % n + 1]
                    if a ~= x and b ~= x then
                        local g = gain - (D[a][x] + D[x][b] - D[a][b])
                        if g > best then best, at = g, a end
                    end
                end
                if at then
                    table.remove(o, i)
                    for j = 1, #o do if o[j] == at then table.insert(o, j + 1, x); break end end
                    again = true
                end
            end
        end
        return o
    end
    -- Desde varios comienzos (siempre al más cercano), mejorando cada uno
    local best, bestL
    local starts = math.min(n, n > 80 and 4 or 12)
    for s = 1, starts do
        local first = math.floor((s - 1) * n / starts) + 1
        local o, used = { first }, { [first] = true }
        for k = 2, n do
            local cur, pick = o[k - 1], nil
            for j = 1, n do if not used[j] and (not pick or D[cur][j] < D[cur][pick]) then pick = j end end
            o[k] = pick; used[pick] = true
        end
        Improve(o)
        local l = Length(o)
        if not bestL or l < bestL then best, bestL = o, l end
    end
    return best, bestL
end

local function MapSize(mapID)
    if not (C_Map and C_Map.GetMapWorldSize) then return nil end
    local w, h = C_Map.GetMapWorldSize(mapID)
    if not w or w == 0 or not h or h == 0 then return nil end
    return w, h
end

local function PlayerPos(mapID)
    if not (C_Map and C_Map.GetPlayerMapPosition) then return nil end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if not ok or not pos then return nil end
    local x, y = pos:GetXY()
    if not x or (x == 0 and y == 0) then return nil end
    return x, y
end

function R:Start(mapID)
    local w, h = MapSize(mapID)
    local list = {}
    for _, n in ipairs(T.db.nodes and T.db.nodes[mapID] or {}) do
        if self.filter == "all" or n.kind == self.filter then
            -- Para la ruta da igual que sea filón o hierba: si están juntos, es una parada
            list[#list + 1] = { x = n.x, y = n.y, name = n.name, kind = "stop", count = n.count, last = n.last }
        end
    end
    local pts = w and N:Groups(list, w, h, SAME) or {}
    if #pts < 3 then
        self:Stop()
        T:Print(Tr["para hacer una ruta hacen falta al menos 3 sitios recolectados en esta zona."])
        return false
    end
    for _, p in ipairs(pts) do p.X, p.Y = p.x * w, p.y * h end
    local order, length = self:Solve(pts)
    -- Empieza por la parada más cercana a ti
    local px, py = PlayerPos(mapID)
    local first = 1
    if px then
        local bd
        for i, k in ipairs(order) do
            local dx, dy = pts[k].X - px * w, pts[k].Y - py * h
            local d = dx * dx + dy * dy
            if not bd or d < bd then first, bd = i, d end
        end
    end
    local stops = {}
    for i = 1, #order do stops[i] = pts[order[(first + i - 2) % #order + 1]] end
    self.route = { map = mapID, w = w, h = h, stops = stops, at = 1, length = length }
    self:Changed()
    return true
end

function R:Stop()
    self.route = nil
    self:Changed()
end

function R:Toggle(mapID)
    if self.route and self.route.map == mapID then self:Stop() else self:Start(mapID) end
end

-- Pasa a la parada siguiente (al acabar la vuelta, vuelve a empezar)
function R:Next(k)
    local r = self.route
    if not r then return end
    r.at = (r.at + (k or 1) - 1) % #r.stops + 1
    self:Changed()
end

function R:CycleFilter(mapID)
    for i, f in ipairs(FILTERS) do
        if f == self.filter then self.filter = FILTERS[i % #FILTERS + 1]; break end
    end
    if self.route and self.route.map == mapID then self:Start(mapID) else self:Changed() end
end

-- ¿Has llegado a la siguiente parada (o a una de las de después)?
function R:Arrived(px, py)
    local r = self.route
    for k = 0, math.min(LOOK_AHEAD, #r.stops - 1) - 1 do
        local s = r.stops[(r.at + k - 1) % #r.stops + 1]
        local dx, dy = s.X - px * r.w, s.Y - py * r.h
        if dx * dx + dy * dy <= ARRIVE * ARRIVE then self:Next(k + 1); return true end
    end
    return false
end

----------------------------------------------------------------------
-- Mapa del mundo
----------------------------------------------------------------------
local layer, lines, labels, guide = nil, {}, {}, nil

-- Línea con borde oscuro, para que se lea sobre cualquier fondo
local function NewLine(sub)
    return { edge = layer:CreateLine(nil, "BORDER", nil, sub), line = layer:CreateLine(nil, "ARTWORK", nil, sub) }
end
local function PutLine(l, x1, y1, x2, y2, thick, r, g, b, a)
    for _, t in pairs(l) do
        t:SetStartPoint("TOPLEFT", layer, x1, -y1)
        t:SetEndPoint("TOPLEFT", layer, x2, -y2)
        t:Show()
    end
    l.edge:SetThickness(thick * 1.9); l.edge:SetColorTexture(0, 0, 0, a * 0.65)
    l.line:SetThickness(thick); l.line:SetColorTexture(r, g, b, a)
end
local function HideLine(l) l.edge:Hide(); l.line:Hide() end

local function CanvasScale(map) return math.max(map.GetCanvasScale and map:GetCanvasScale() or 1, 0.01) end

-- Tramo amarillo de donde estás a la siguiente parada (se mueve contigo)
function R:Guide(px, py)
    local r, map = self.route, WorldMapFrame
    if not (r and px and layer and layer:IsShown() and map and map:IsShown()) then
        if guide then HideLine(guide) end
        return
    end
    guide = guide or NewLine(2)
    local w, h, s = layer:GetWidth(), layer:GetHeight(), r.stops[r.at]
    PutLine(guide, px * w, py * h, s.x * w, s.y * h, 3 / CanvasScale(map), 1, 0.85, 0.1, 1)
end

local function MapButtons()
    local map = WorldMapFrame
    local cb = N.mapCheck
    if R.button or not map or not cb then return end
    local b = CreateFrame("Button", nil, map, "UIPanelButtonTemplate")
    b:SetSize(104, 20); b:SetPoint("RIGHT", cb, "LEFT", -6, 0); b:SetFrameLevel(cb:GetFrameLevel())
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then R:Next() else R:Toggle(map:GetMapID()) end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(Tr["Ruta por tus nodos"])
        GameTooltip:AddLine(Tr["Ordena los sitios donde has recolectado en esta zona para dar la vuelta más corta. Son líneas rectas: no tiene en cuenta montañas ni agua."], 1, 1, 1, true)
        GameTooltip:AddLine(Tr["Clic derecho: saltar a la parada siguiente."], 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local f = CreateFrame("Button", nil, map, "UIPanelButtonTemplate")
    f:SetSize(70, 20); f:SetPoint("RIGHT", b, "LEFT", -4, 0); f:SetFrameLevel(cb:GetFrameLevel())
    f:SetScript("OnClick", function() R:CycleFilter(map:GetMapID()) end)
    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(Tr["Qué entra en la ruta: todo, solo filones o solo hierbas."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local info = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    info:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 0, -3); info:SetJustifyH("RIGHT")
    info:SetShadowOffset(1, -1)
    R.button, R.filterButton, R.info = b, f, info
end

function R:Draw()
    MapButtons()
    local map, r = WorldMapFrame, self.route
    if not map or not map:IsShown() then return end
    local mapID = map.GetMapID and map:GetMapID()
    local here = r and r.map == mapID
    if self.button then
        self.button:SetText(here and Tr["Quitar ruta"] or Tr["Hacer ruta"])
        self.filterButton:SetText(Tr[FILTER_NAME[self.filter]])
        self.info:SetText(here and (Tr["Parada %d de %d  ·  %d yardas  ·  unos %d min"]):format(
            r.at, #r.stops, math.floor(r.length + 0.5), math.max(1, math.floor(r.length / SPEED / 60 + 0.5))) or "")
    end
    local canvas = map.GetCanvas and map:GetCanvas()
    if not canvas then return end
    if not layer then layer = CreateFrame("Frame", nil, canvas); layer:SetAllPoints(canvas) end
    layer:SetShown(here and true or false)
    if not here then return end
    local level = N:PinLevel(map, canvas)
    layer:SetFrameLevel(level - 2)   -- debajo de los círculos
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    local scale = CanvasScale(map)
    local px, py = PlayerPos(r.map)
    local n = #r.stops
    for i = 1, n do
        local a, b = r.stops[i], r.stops[i % n + 1]
        local line = lines[i]
        if not line then line = NewLine(1); lines[i] = line end
        -- El tramo i va de la parada i a la i+1: gris lo hecho, azul lo que queda
        local x1, y1, x2, y2 = a.x * w, a.y * h, b.x * w, b.y * h
        if i < r.at then PutLine(line, x1, y1, x2, y2, 2 / scale, 0.75, 0.75, 0.75, 0.4)
        else PutLine(line, x1, y1, x2, y2, 2.5 / scale, 0.25, 0.8, 1, 0.95) end

        local t = labels[i]
        if not t then
            t = CreateFrame("Frame", nil, layer); t:SetSize(1, 1)
            t.text = t:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall"); t.text:SetPoint("BOTTOMLEFT", 5, 4)
            labels[i] = t
        end
        t:SetFrameLevel(level + 1)
        t:SetScale(1 / scale)
        t:ClearAllPoints(); t:SetPoint("CENTER", layer, "TOPLEFT", a.x * w * scale, -a.y * h * scale)
        t.text:SetText(i)
        if i == r.at then t.text:SetTextColor(1, 0.85, 0.1)
        elseif i < r.at then t.text:SetTextColor(0.6, 0.6, 0.6)
        else t.text:SetTextColor(1, 1, 1) end
        t:Show()
    end
    for i = n + 1, #lines do HideLine(lines[i]); labels[i]:Hide() end
    self:Guide(px, py)
end

----------------------------------------------------------------------
-- Minimapa: la parada siguiente, o una flecha en el borde si está lejos
----------------------------------------------------------------------
local mark, ticker
function R:RefreshMini()
    local r = self.route
    local px, py
    if r then px, py = PlayerPos(r.map) end
    if px and self:Arrived(px, py) then r = self.route end
    self:Guide(px, py)
    local v = px and Minimap and Minimap:IsVisible() and N:MiniView()
    if not v then if mark then mark:Hide() end return end
    if not mark then
        mark = CreateFrame("Frame", nil, Minimap); mark:SetSize(22, 22); mark:EnableMouse(false)
        mark.icon = mark:CreateTexture(nil, "OVERLAY"); mark.icon:SetAllPoints()
        mark.dist = mark:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall"); mark.dist:SetPoint("TOP", mark, "BOTTOM", 0, 1)
    end
    local s = r.stops[r.at]
    local dx, dy = (s.x - px) * r.w, (py - s.y) * r.h
    if v.rotate then dx, dy = dx * v.cosF + dy * v.sinF, -dx * v.sinF + dy * v.cosF end
    local dist = math.sqrt(dx * dx + dy * dy)
    local reach = v.square and math.max(math.abs(dx), math.abs(dy)) or dist
    local edge = v.radius * 0.88
    if reach > edge then
        mark.icon:SetTexture("Interface\\AddOns\\StonksForever\\Media\\arrow.tga")
        mark.icon:SetRotation(math.atan2(dy, dx) - math.pi / 2)
        dx, dy = dx * edge / reach, dy * edge / reach
    else
        mark.icon:SetTexture("Interface\\AddOns\\StonksForever\\Media\\ring3.tga")
        mark.icon:SetRotation(0)
    end
    mark.icon:SetVertexColor(1, 0.85, 0.1, 1)
    mark.dist:SetText(math.floor(dist + 0.5))
    mark:SetFrameLevel(Minimap:GetFrameLevel() + 6)
    mark:ClearAllPoints(); mark:SetPoint("CENTER", Minimap, "CENTER", dx * v.pxPerYard, dy * v.pxPerYard)
    mark:Show()
end

function R:Changed()
    if self.route and not ticker then
        local acc = 0
        ticker = CreateFrame("Frame")
        ticker:SetScript("OnUpdate", function(_, elapsed)
            acc = acc + elapsed
            if acc < 0.1 then return end
            acc = 0
            if not pcall(R.RefreshMini, R) and mark then mark:Hide() end
        end)
    end
    if ticker then ticker:SetShown(self.route ~= nil) end
    if not self.route and mark then mark:Hide() end
    self:Draw()
end

-- El mapa se redibuja con los nodos (al abrirlo, cambiar de zona o de zoom)
local RefreshMap = N.RefreshMap
function N:RefreshMap()
    RefreshMap(self)
    R:Draw()
end
