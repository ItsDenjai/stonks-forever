-- StonksForever: desencantar
-- Qué materiales da desencantar un objeto verde, azul o morado, cuánto valen
-- en la subasta y si sale más a cuenta que venderlo.
-- Tabla calibrada con los datos de Wowhead para WoW Forever (por nivel de objeto).
local _, T = ...
local Tr = T.Tr

local D = {}
T.Disenchant = D

local ENCHANTING = 333   -- línea de habilidad de Encantamiento

-- Materiales de encantamiento (de Wowhead: objetos > comerciables > encantamiento)
D.MATS = {
    -- Polvos
    10940, 11083, 11137, 11176, 16204,
    -- Esencias (inferior / superior)
    10938, 10939, 10998, 11082, 11134, 11135, 11174, 11175, 16202, 16203,
    -- Fragmentos (pequeño / grande) y cristales
    10978, 11084, 11138, 11139, 11177, 11178, 14343, 14344, 20725, 274030,
    -- Varas y otros
    247786, 247884, 6217, 6218, 6338, 6339, 11128, 11130, 11144, 11145, 16206, 16207, 275724, 247883,
}
local IS_MAT = {}
for _, id in ipairs(D.MATS) do IS_MAT[id] = true end
function D:IsMaterial(itemID) return IS_MAT[itemID] == true end

-- Verdes: hasta nivel de objeto "max" → polvo, esencia, fragmento (y habilidad necesaria)
-- { max, polvo, min, máx, esencia, min, máx, fragmento, habilidad }
local GREEN = {
    { 15, 10940, 1, 2, 10938, 1, 2, nil,   1 },
    { 20, 10940, 2, 3, 10939, 1, 2, 10978, 1 },
    { 25, 10940, 4, 6, 10998, 1, 2, 10978, 25 },
    { 30, 11083, 1, 2, 11082, 1, 2, 11084, 50 },
    { 35, 11083, 2, 5, 11134, 1, 2, 11138, 75 },
    { 40, 11137, 1, 2, 11135, 1, 2, 11139, 100 },
    { 45, 11137, 2, 5, 11174, 1, 2, 11177, 125 },
    { 50, 11176, 1, 2, 11175, 1, 2, 11178, 150 },
    { 55, 11176, 2, 5, 16202, 1, 2, 14343, 175 },
    { 60, 16204, 1, 2, 16203, 1, 2, 14344, 200 },
    { 99, 16204, 2, 5, 16203, 2, 3, 14344, 225 },
}
-- Azules: un fragmento según el nivel (los de nivel alto, a veces un Cristal Nexus)
local BLUE = {
    { 25, 10978, 1 }, { 30, 11084, 25 }, { 35, 11138, 50 }, { 40, 11139, 75 },
    { 45, 11177, 100 }, { 50, 11178, 125 }, { 55, 14343, 150 }, { 99, 14344, 175 },
}
-- Morados: 2-4 fragmentos, o un Cristal Nexus a partir de nivel 56
local EPIC = {
    { 45, 11177, 2, 4, 225 }, { 50, 11178, 2, 4, 225 }, { 55, 14343, 2, 4, 225 },
    { 60, 20725, 1, 1, 225 }, { 99, 20725, 1, 2, 300 },
}

local function Band(t, ilvl)
    for _, b in ipairs(t) do if ilvl <= b[1] then return b end end
    return t[#t]
end

local NO_DE_SLOT = { INVTYPE_BODY = true, INVTYPE_TABARD = true, [""] = true }

-- Posibles resultados: { { itemID, prob, min, max }, ... }, habilidad necesaria
function D:Outcomes(itemID)
    if not itemID or not C_Item or not C_Item.GetItemInfo then return nil end
    local _, _, quality, ilvl, _, _, _, _, equipLoc, _, _, classID = C_Item.GetItemInfo(itemID)
    if not quality or not ilvl or ilvl < 5 then return nil end
    if quality < 2 or quality > 4 then return nil end
    if classID ~= 2 and classID ~= 4 then return nil end
    if NO_DE_SLOT[equipLoc or ""] then return nil end
    local out
    if quality == 2 then
        local b = Band(GREEN, ilvl)
        local weapon = classID == 2
        -- Armaduras: sobre todo polvo. Armas: sobre todo esencia.
        local pDust, pEss = weapon and 0.20 or 0.75, weapon and 0.75 or 0.20
        if not b[8] then pDust, pEss = weapon and 0.2 or 0.8, weapon and 0.8 or 0.2 end
        out = { { b[2], pDust, b[3], b[4] }, { b[5], pEss, b[6], b[7] } }
        if b[8] then out[3] = { b[8], 0.05, 1, 1 } end
        return out, b[9]
    elseif quality == 3 then
        local b = Band(BLUE, ilvl)
        out = { { b[2], ilvl > 55 and 0.995 or 1, 1, 1 } }
        if ilvl > 55 then out[2] = { 20725, 0.005, 1, 1 } end
        return out, b[3]
    else
        if ilvl < 40 then return nil end
        local b = Band(EPIC, ilvl)
        return { { b[2], 1, b[3], b[4] } }, b[5]
    end
end

function D:CanDisenchant(itemID) return self:Outcomes(itemID) ~= nil end

-- Precio neto de un material (subasta menos comisión)
local function MatPrice(id)
    return T.Analysis:NetAH(id)
end

-- Valor esperado de desencantar; incomplete = falta el precio de algún material importante
function D:Value(itemID)
    local outs, skill = self:Outcomes(itemID)
    if not outs then return nil end
    local ev, incomplete = 0, false
    local detail = {}
    for _, o in ipairs(outs) do
        local avg = (o[3] + o[4]) / 2
        local price = MatPrice(o[1])
        if price then ev = ev + o[2] * avg * price
        elseif o[2] >= 0.2 then incomplete = true end
        detail[#detail + 1] = { itemID = o[1], prob = o[2], min = o[3], max = o[4], avg = avg, price = price }
    end
    return ev, detail, skill, incomplete
end

-- Material que más aporta al valor (o el más probable si no hay precios)
function D:MainMat(detail)
    local best, bestV
    for _, d in ipairs(detail or {}) do
        local v = d.prob * d.avg * (d.price or 0) + d.prob * 1e-6
        if not bestV or v > bestV then best, bestV = d.itemID, v end
    end
    return best
end

-- "Polvo extraño, Esencia mágica inferior" (los resultados habituales)
function D:MatNames(detail)
    local names = {}
    for _, d in ipairs(detail or {}) do
        if d.prob >= 0.2 then names[#names + 1] = T.ItemName(d.itemID) end
    end
    return table.concat(names, ", ")
end

----------------------------------------------------------------------
-- ¿El personaje es encantador? (y con qué habilidad)
----------------------------------------------------------------------
local enchSkill   -- nil = no lo sabemos aún, false = no es encantador
function D:Skill()
    if enchSkill ~= nil then return enchSkill or nil end
    enchSkill = false
    if GetProfessions and GetProfessionInfo then
        local p1, p2 = GetProfessions()
        for _, idx in pairs({ p1, p2 }) do
            local ok, _, _, skill, _, _, _, line = pcall(GetProfessionInfo, idx)
            if ok and line == ENCHANTING then enchSkill = skill or 0 end
        end
    end
    return enchSkill or nil
end
function D:IsEnchanter() return self:Skill() ~= nil end

T:On("SKILL_LINES_CHANGED", function()
    local before = enchSkill
    enchSkill = nil
    if D:Skill() ~= (before or nil) and T.Analysis.Invalidate then T.Analysis:Invalidate() end
end)
