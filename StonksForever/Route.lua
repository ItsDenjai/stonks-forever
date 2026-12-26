-- StonksForever: ruta por los nodos que has recolectado en una zona.
-- Ordena los sitios para dar la vuelta más corta, la dibuja en el mapa del mundo y
-- también en el minimapa. Si recolectas algo que no estaba en ella, se reajusta. Son líneas rectas: no sabe de montañas ni agua.
local _, T = ...
local Tr = T.Tr

local R = {}
T.Route = R
local N = T.Nodes

local SAME = 45        -- yardas: sitios más juntos que esto son una sola parada
local ARRIVE = 35      -- yardas para dar por visitada una parada de más adelante
local PASS = 60        -- yardas: pasar así de cerca de la que toca cuenta como haber ido a mirar
local AWAY = 25        -- yardas que te tienes que alejar para dar por hecho que sigues camino
local LOOK_AHEAD = 4   -- si te saltas alguna, cuenta la que alcances de las siguientes
local STRAY = 60       -- yardas: alejarte esto de la que toca es que vas a otro sitio
local CLOSER = 0.6     -- y se cambia a otra si está, como mucho, a esta parte de la distancia
local JUST = 120       -- segundos: parada en la que acabas de estar
local SPEED = 11.2     -- yardas por segundo con montura del 60 %
local FILTERS = { "all", "mine", "herb" }
local FILTER_NAME = { all = "Todo", mine = "Filones", herb = "Hierbas" }
R.filter = "all"

----------------------------------------------------------------------
-- Cálculo
----------------------------------------------------------------------
-- pts = { { X, Y }, ... } en yardas -> orden de la vuelta cerrada más corta que encuentra, y su largo
-- together = { i, j }: esas dos tienen que ir seguidas (así se calcula un camino con principio y final fijos)
function R:Solve(pts, together)
    local n, D = #pts, {}
    for i = 1, n do
        D[i] = {}
        for j = 1, n do
            local dx, dy = pts[i].X - pts[j].X, pts[i].Y - pts[j].Y
            D[i][j] = math.sqrt(dx * dx + dy * dy)
        end
    end
    if together then
        local i, j = together[1], together[2]
        D[i][j] = -1e6; D[j][i] = -1e6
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
    local new = not self.route   -- cambiar el filtro rehace la ruta, pero no es una nueva
    self.route = { map = mapID, w = w, h = h, stops = stops, at = 1, length = length }
    self:Changed()
    if new and T.Farm then T.Farm:OnRoute() end
    return true
end

function R:Stop()
    self.route = nil
    self:Changed()
end

function R:Toggle(mapID)
    if self.route and self.route.map == mapID then self:Stop() else self:Start(mapID) end
end

local function Dist(a, b)
    local dx, dy = a.X - b.X, a.Y - b.Y
    return math.sqrt(dx * dx + dy * dy)
end

local function Measure(r)
    local s, n = 0, #r.stops
    for i = 1, n do s = s + Dist(r.stops[i], r.stops[i % n + 1]) end
    r.length = s
end

-- Vuelta nueva con todas las paradas, dejando para el final aquella en la que estás
local function NewLap(r, here)
    local order = R:Solve(r.stops)
    local n, at = #order, 1
    for i = 1, n do if r.stops[order[i]] == here then at = i end end
    local stops = {}
    for i = 1, n do stops[i] = r.stops[order[(at + i - 1) % n + 1]] end
    r.stops, r.at, r.changed = stops, 1, nil
    Measure(r)
end

-- Reordena lo que queda de la vuelta: de donde estás (X, Y) hasta cerrar donde empezaste.
-- Lo que ya has hecho no se toca.
local function Replan(r, X, Y)
    local stops, first = r.stops, r.at
    local left = #stops - first + 1
    if left >= 2 then
        local pts = { { X = X, Y = Y } }
        for i = first, #stops do pts[#pts + 1] = stops[i] end
        local close = first > 2   -- si solo llevas una parada, es en la que estás: no hay otro final
        if close then pts[#pts + 1] = stops[1] end
        local n = #pts
        local order = R:Solve(pts, close and { 1, n } or nil)
        local me = 1
        for i = 1, n do if order[i] == 1 then me = i end end
        local function At(i) return order[(me + i - 1) % n + 1] end   -- At(0) = tú
        local back
        if close then back = At(1) == n
        else back = Dist(pts[1], pts[At(1)]) > Dist(pts[1], pts[At(n - 1)]) end
        local out = {}
        for i = 1, n - 1 do
            local k = At(back and n - i or i)
            if not (close and k == n) then out[#out + 1] = pts[k] end
        end
        for i = 1, left do stops[first + i - 1] = out[i] end
    end
    Measure(r)
end

-- Pasa a la parada siguiente (al acabar la vuelta, vuelve a empezar)
function R:Next(k)
    local r = self.route
    if not r then return end
    local at, n = r.at + (k or 1), #r.stops
    for _, s in ipairs(r.stops) do s.close = nil end
    if at > n and r.changed then NewLap(r, r.stops[(at - 2) % n + 1])
    else r.at = (at - 1) % n + 1 end
    self:Changed()
end

-- Has recolectado algo: si no era lo que tocaba, la ruta se adapta
function R:Gathered(mapID, x, y, kind, name)
    local r = self.route
    if not r or r.map ~= mapID or T.settings.routeAdapt == false then return end
    if self.filter ~= "all" and kind ~= self.filter then return end
    local here = { x = x, y = y, X = x * r.w, Y = y * r.h, count = 1 }
    local near, nd
    for i, s in ipairs(r.stops) do
        local d = Dist(s, here)
        if d <= SAME and (not nd or d < nd) then near, nd = i, d end
    end
    local now = GetTime()
    if near then
        local s = r.stops[near]
        local just = s.seen and now - s.seen < JUST
        s.seen = now
        if near < r.at or just then return end          -- ya estaba hecha
        if near == r.at then return self:Next() end      -- era la que tocaba
        table.remove(r.stops, near)                      -- era de más adelante: hecha, y se reordena el resto
        here = s
    end
    here.seen = now
    table.insert(r.stops, r.at, here)
    r.at, r.changed = r.at + 1, true
    if r.at > #r.stops then NewLap(r, here) else Replan(r, x * r.w, y * r.h) end
    if not near then
        T:Print((Tr["ruta reajustada: %s se añade a la vuelta."]):format(name or "?"))
    end
    self:Changed()
end
T:Listen("NODE_GATHERED", function(...) R:Gathered(...) end)

-- ¿Te queda por visitar este sitio? nil = no hay ruta en esa zona
function R:Pending(mapID, node)
    local r = self.route
    if not r or r.map ~= mapID then return nil end
    local X, Y = node.x * r.w, node.y * r.h
    for i = r.at, #r.stops do
        local s = r.stops[i]
        local dx, dy = s.X - X, s.Y - Y
        if dx * dx + dy * dy <= SAME * SAME then return true end
    end
    return false
end

function R:SetFilter(filter)
    self.filter = filter
    T.settings.routeFilter = filter
    if self.route then self:Start(self.route.map) else self:Changed() end
end

function R:CycleFilter()
    for i, f in ipairs(FILTERS) do
        if f == self.filter then return self:SetFilter(FILTERS[i % #FILTERS + 1]) end
    end
end

-- Resumen de la ruta en una línea, o nil si no hay
function R:Status()
    local r = self.route
    if not r then return nil end
    local left, n = 0, #r.stops
    for i = r.at, n do left = left + Dist(r.stops[i], r.stops[i % n + 1]) end
    return (Tr["Parada %d de %d  ·  quedan %d yardas, unos %d min"]):format(
        r.at, n, math.floor(left + 0.5), math.max(1, math.floor(left / SPEED / 60 + 0.5)))
end

T:OnInit(function()
    local s = T.settings
    if s.routeMini == nil then s.routeMini = true end
    if s.routeAdapt == nil then s.routeAdapt = true end
    if FILTER_NAME[s.routeFilter or ""] then R.filter = s.routeFilter end
end)

-- ¿Has pasado por la parada que toca (o por una de las de después)?
-- La parada se mantiene mientras te acercas o estás en ella. Si la recolectas, Gathered pasa a la
-- siguiente; si te alejas sin recolectar (no estaba, o no la querías), se pasa aquí.
function R:Arrived(px, py)
    local r = self.route
    -- Con el reajuste, llegar a otra parada lo lleva Strayed, que no se salta las de en medio
    local ahead = T.settings.routeAdapt == false and math.min(LOOK_AHEAD, #r.stops - 1) - 1 or 0
    for k = 0, ahead do
        local s = r.stops[(r.at + k - 1) % #r.stops + 1]
        local dx, dy = s.X - px * r.w, s.Y - py * r.h
        local d = math.sqrt(dx * dx + dy * dy)
        -- La que toca cuenta aunque pases algo lejos; las siguientes, solo si has estado en ellas
        if d <= (k == 0 and PASS or ARRIVE) and d < (s.close or math.huge) then s.close = d end
        if s.close and d > s.close + AWAY then
            s.seen = GetTime()
            self:Next(k + 1)
            return true
        end
    end
    return false
end

-- ¿Te has ido hacia otro lado? Si llegas a otra parada pendiente, sea la que sea, o te alejas de la que
-- toca y hay otra bastante más cerca, se va a la más cercana y lo que queda se reordena desde ella.
-- No se pierde ninguna parada.
function R:Strayed(px, py)
    local r = self.route
    if T.settings.routeAdapt == false then return false end
    if UnitOnTaxi and UnitOnTaxi("player") or UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return false end
    local me, goal = { X = px * r.w, Y = py * r.h }, r.stops[r.at]
    local d = Dist(goal, me)
    if r.goal ~= goal then r.goal, r.nearest = goal, d end
    if d < r.nearest then r.nearest = d end
    local near, nd
    for i = r.at + 1, #r.stops do
        local k = Dist(r.stops[i], me)
        if not nd or k < nd then near, nd = i, k end
    end
    if not near then return false end
    local there = nd <= PASS and d > PASS
    if not there and (d < r.nearest + STRAY or nd > d * CLOSER) then return false end
    if goal.close then goal.seen = GetTime(); r.at = r.at + 1 end   -- en la que tocaba ya has estado
    local s = table.remove(r.stops, near)
    table.insert(r.stops, r.at, s)
    for _, q in ipairs(r.stops) do q.close = nil end
    if nd <= PASS then s.close = nd end
    r.at = r.at + 1
    Replan(r, s.X, s.Y)
    r.at, r.changed = r.at - 1, true
    self:Changed()
    return true
end

----------------------------------------------------------------------
-- Mapa del mundo
----------------------------------------------------------------------
local layer, lines, labels, guide = nil, {}, {}, nil

-- Línea con borde oscuro, para que se lea sobre cualquier fondo
-- (coordenadas desde point del marco, con y hacia arriba)
local function NewLine(frame, sub)
    return { edge = frame:CreateLine(nil, "BORDER", nil, sub), line = frame:CreateLine(nil, "ARTWORK", nil, sub) }
end
local function PutLine(l, frame, point, x1, y1, x2, y2, thick, r, g, b, a)
    for _, t in pairs(l) do
        t:SetStartPoint(point, frame, x1, y1)
        t:SetEndPoint(point, frame, x2, y2)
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
    guide = guide or NewLine(layer, 2)
    local w, h, s = layer:GetWidth(), layer:GetHeight(), r.stops[r.at]
    PutLine(guide, layer, "TOPLEFT", px * w, -py * h, s.x * w, -s.y * h, 3 / CanvasScale(map), 1, 0.85, 0.1, 1)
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
    f:SetScript("OnClick", function() R:CycleFilter() end)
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
        self.info:SetText(here and self:Status() or "")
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
        if not line then line = NewLine(layer, 1); lines[i] = line end
        -- El tramo i va de la parada i a la i+1: gris lo hecho, azul lo que queda
        local x1, y1, x2, y2 = a.x * w, -a.y * h, b.x * w, -b.y * h
        if i < r.at then PutLine(line, layer, "TOPLEFT", x1, y1, x2, y2, 2 / scale, 0.75, 0.75, 0.75, 0.4)
        else PutLine(line, layer, "TOPLEFT", x1, y1, x2, y2, 2.5 / scale, 0.25, 0.8, 1, 0.95) end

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
-- Minimapa: la ruta que tienes cerca y la parada siguiente (o una flecha en el borde si está lejos)
----------------------------------------------------------------------
local mark, ticker
local miniLayer, miniLines = nil, {}

-- Trozo del segmento que cae dentro del minimapa (redondo o cuadrado, de radio rad), o nil
function R:Clip(x1, y1, x2, y2, rad, square)
    local dx, dy = x2 - x1, y2 - y1
    local t0, t1 = 0, 1
    if square then
        for _, e in ipairs({ { -dx, x1 + rad }, { dx, rad - x1 }, { -dy, y1 + rad }, { dy, rad - y1 } }) do
            local p, q = e[1], e[2]
            if p == 0 then
                if q < 0 then return nil end
            elseif p < 0 then t0 = math.max(t0, q / p)
            else t1 = math.min(t1, q / p) end
        end
    else
        local a, b, c = dx * dx + dy * dy, x1 * dx + y1 * dy, x1 * x1 + y1 * y1 - rad * rad
        local disc = b * b - a * c
        if a == 0 or disc <= 0 then return nil end
        local s = math.sqrt(disc)
        t0, t1 = math.max(0, (-b - s) / a), math.min(1, (-b + s) / a)
    end
    if t0 >= t1 then return nil end
    return x1 + dx * t0, y1 + dy * t0, x1 + dx * t1, y1 + dy * t1
end

-- Trozos del segmento que quedan fuera de unos círculos { x, y, radio }: lista de { t0, t1 }, de 0 a 1
function R:Cut(x1, y1, x2, y2, discs)
    local dx, dy = x2 - x1, y2 - y1
    local a = dx * dx + dy * dy
    if a == 0 then return {} end
    local parts = { { 0, 1 } }
    for _, d in ipairs(discs) do
        local ox, oy = x1 - d[1], y1 - d[2]
        local b, c = ox * dx + oy * dy, ox * ox + oy * oy - d[3] * d[3]
        local disc = b * b - a * c
        if disc > 0 then
            local s = math.sqrt(disc)
            local t0, t1 = (-b - s) / a, (-b + s) / a
            local out = {}
            for _, p in ipairs(parts) do
                if t1 <= p[1] or t0 >= p[2] then out[#out + 1] = p
                else
                    if t0 > p[1] then out[#out + 1] = { p[1], t0 } end
                    if t1 < p[2] then out[#out + 1] = { t1, p[2] } end
                end
            end
            parts = out
        end
    end
    return parts
end

local function HideMiniLines(from)
    for i = from or 1, #miniLines do HideLine(miniLines[i]) end
end

-- Amarillo: de ti a la siguiente. Azul: lo que queda. Lo ya hecho no se dibuja, para no tapar el minimapa.
local function DrawMiniLines(r, px, py, v)
    if T.settings.routeMini == false then return HideMiniLines() end
    if not miniLayer then miniLayer = CreateFrame("Frame", nil, Minimap); miniLayer:SetAllPoints(Minimap); miniLayer:EnableMouse(false) end
    miniLayer:SetFrameLevel(Minimap:GetFrameLevel() + 4)   -- debajo de los círculos
    local used, rad, k = 0, v.radius * 0.95, v.pxPerYard
    local function At(s)
        local dx, dy = (s.x - px) * r.w, (py - s.y) * r.h
        if v.rotate then return dx * v.cosF + dy * v.sinF, -dx * v.sinF + dy * v.cosF end
        return dx, dy
    end
    local n = #r.stops
    -- Dentro de los círculos (y encima de tu flecha) no hay línea: el punto del nodo lo pinta el propio
    -- minimapa, por debajo de todo lo nuestro, y lo taparía
    local size = N:MiniSize()
    local discs = { { 0, 0, 7 / k } }
    local function Hole(s, px2)
        local hx, hy = At(s)
        local d = px2 / 2 / k
        if math.abs(hx) <= rad + d and math.abs(hy) <= rad + d then discs[#discs + 1] = { hx, hy, d } end
    end
    for i, s in ipairs(r.stops) do Hole(s, i == r.at and size + 4 or size - 1) end
    for _, pin in ipairs(N:MiniPins()) do if pin.node then Hole(pin.node, pin.px - 1) end end
    local function Seg(x1, y1, x2, y2, thick, cr, cg, cb, a)
        x1, y1, x2, y2 = R:Clip(x1, y1, x2, y2, rad, v.square)
        if not x1 then return end
        local dx, dy = x2 - x1, y2 - y1
        for _, p in ipairs(R:Cut(x1, y1, x2, y2, discs)) do
            used = used + 1
            local l = miniLines[used]
            if not l then l = NewLine(miniLayer, 0); miniLines[used] = l end
            PutLine(l, miniLayer, "CENTER", (x1 + dx * p[1]) * k, (y1 + dy * p[1]) * k,
                (x1 + dx * p[2]) * k, (y1 + dy * p[2]) * k, thick, cr, cg, cb, a)
        end
    end
    local x1, y1 = At(r.stops[r.at])
    local gx, gy = x1, y1
    for i = r.at, n do
        local x2, y2 = At(r.stops[i % n + 1])
        Seg(x1, y1, x2, y2, 1.5, 0.25, 0.8, 1, 0.8)
        x1, y1 = x2, y2
    end
    Seg(0, 0, gx, gy, 2, 1, 0.85, 0.1, 0.95)
    HideMiniLines(used + 1)
end

function R:RefreshMini()
    local r = self.route
    local px, py
    if r then px, py = PlayerPos(r.map) end
    if px and (self:Arrived(px, py) or self:Strayed(px, py)) then r = self.route end
    self:Guide(px, py)
    local v = px and Minimap and Minimap:IsVisible() and N:MiniView()
    if not v then HideMiniLines(); if mark then mark:Hide() end return end
    DrawMiniLines(r, px, py, v)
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
        mark:SetSize(22, 22)
        mark.icon:SetRotation(math.atan2(dy, dx) - math.pi / 2)
        dx, dy = dx * edge / reach, dy * edge / reach
    else
        mark.icon:SetTexture("Interface\\AddOns\\StonksForever\\Media\\ring3.tga")
        mark.icon:SetRotation(0)
        mark:SetSize(N:MiniSize() + 6, N:MiniSize() + 6)   -- por fuera del círculo del nodo
    end
    mark.icon:SetVertexColor(1, 0.85, 0.1, 1)
    mark.dist:SetText(math.floor(dist + 0.5))
    mark:SetFrameLevel(Minimap:GetFrameLevel() + 6)
    mark:ClearAllPoints(); mark:SetPoint("CENTER", Minimap, "CENTER", dx * v.pxPerYard, dy * v.pxPerYard)
    mark:Show()
end

function R:Changed()
    N.routeVersion = (N.routeVersion or 0) + 1   -- para repintar los círculos del minimapa
    if self.route and not ticker then
        local acc = 0
        ticker = CreateFrame("Frame")
        ticker:SetScript("OnUpdate", function(_, elapsed)
            acc = acc + elapsed
            if acc < 0.05 then return end
            acc = 0
            if not pcall(R.RefreshMini, R) then HideMiniLines(); if mark then mark:Hide() end end
        end)
    end
    if ticker then ticker:SetShown(self.route ~= nil) end
    if not self.route then
        HideMiniLines()
        if mark then mark:Hide() end
    end
    self:Draw()
    T:Fire("ROUTE_UPDATED")
end

-- Sin nodos no hay ruta
local Clear = N.Clear
function N:Clear()
    Clear(self)
    if R.route then R:Stop() end
end

-- El mapa se redibuja con los nodos (al abrirlo, cambiar de zona o de zoom)
local RefreshMap = N.RefreshMap
function N:RefreshMap()
    RefreshMap(self)
    R:Draw()
end
