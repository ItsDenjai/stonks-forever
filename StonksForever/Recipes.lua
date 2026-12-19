-- StonksForever: recetas / conversiones (integradas + aprendidas de tus profesiones)
local _, T = ...
local Tr = T.Tr

local R = {}
T.Recipes = R

-- reagents = { [itemID] = cantidad }, output = itemID, yield = unidades producidas
-- Las recetas que conozcas en tus profesiones se añaden solas al abrir la ventana
-- de profesión. Puedes añadir más en StonksForeverDB.customRecipes con el mismo formato.
local builtin = {
    -- Minería: fundición
    { key = "b_copper",   name = "Fundir cobre",          prof = "Minería", reagents = { [2770] = 1 },  output = 2840,  yield = 1 },
    { key = "b_tin",      name = "Fundir estaño",         prof = "Minería", reagents = { [2771] = 1 },  output = 3576,  yield = 1 },
    { key = "b_bronze",   name = "Fundir bronce",         prof = "Minería", reagents = { [2840] = 1, [3576] = 1 }, output = 2841, yield = 2 },
    { key = "b_silver",   name = "Fundir plata",          prof = "Minería", reagents = { [2775] = 1 },  output = 2842,  yield = 1 },
    { key = "b_iron",     name = "Fundir hierro",         prof = "Minería", reagents = { [2772] = 1 },  output = 3575,  yield = 1 },
    { key = "b_steel",    name = "Fundir acero",          prof = "Minería", reagents = { [3575] = 1, [3857] = 1 }, output = 3859, yield = 1 },
    { key = "b_gold",     name = "Fundir oro",            prof = "Minería", reagents = { [2776] = 1 },  output = 3577,  yield = 1 },
    { key = "b_mithril",  name = "Fundir mitril",         prof = "Minería", reagents = { [3858] = 1 },  output = 3860,  yield = 1 },
    { key = "b_truesil",  name = "Fundir veraplata",      prof = "Minería", reagents = { [7911] = 1 },  output = 6037,  yield = 1 },
    { key = "b_thorium",  name = "Fundir torio",          prof = "Minería", reagents = { [10620] = 1 }, output = 12359, yield = 1 },
    { key = "b_darkiron", name = "Fundir hierro negro",   prof = "Minería", reagents = { [11370] = 8 }, output = 11371, yield = 1 },

    -- Peletería: cuero
    { key = "b_medleather", name = "Cuero medio",      prof = "Peletería", reagents = { [2318] = 4 }, output = 2319, yield = 1 },
    { key = "b_hvyleather", name = "Cuero pesado",     prof = "Peletería", reagents = { [2319] = 5 }, output = 4234, yield = 1 },
    { key = "b_rugleather", name = "Cuero basto",      prof = "Peletería", reagents = { [4304] = 5 }, output = 8170, yield = 1 },

    -- Sastrería: rollos de tela
    { key = "b_linen",    name = "Rollo de lino",      prof = "Sastrería", reagents = { [2589] = 2 },  output = 2996,  yield = 1 },
    { key = "b_wool",     name = "Rollo de lana",      prof = "Sastrería", reagents = { [2592] = 3 },  output = 2997,  yield = 1 },
    { key = "b_silk",     name = "Rollo de seda",      prof = "Sastrería", reagents = { [4306] = 4 },  output = 4305,  yield = 1 },
    { key = "b_mageweave",name = "Rollo de tejido mágico", prof = "Sastrería", reagents = { [4338] = 5 }, output = 4339, yield = 1 },
    { key = "b_runecloth",name = "Rollo de paño rúnico",   prof = "Sastrería", reagents = { [14047] = 5 }, output = 14048, yield = 1 },

    -- Encantamiento: esencias (en ambos sentidos)
    { key = "b_magic_up",   name = "Esencia mágica superior", prof = "Encantamiento", reagents = { [10938] = 3 }, output = 10939, yield = 1 },
    { key = "b_magic_dn",   name = "Esencia mágica menor",    prof = "Encantamiento", reagents = { [10939] = 1 }, output = 10938, yield = 3 },
    { key = "b_astral_up",  name = "Esencia astral superior", prof = "Encantamiento", reagents = { [10998] = 3 }, output = 11082, yield = 1 },
    { key = "b_astral_dn",  name = "Esencia astral menor",    prof = "Encantamiento", reagents = { [11082] = 1 }, output = 10998, yield = 3 },
    { key = "b_mystic_up",  name = "Esencia mística superior",prof = "Encantamiento", reagents = { [11134] = 3 }, output = 11135, yield = 1 },
    { key = "b_mystic_dn",  name = "Esencia mística menor",   prof = "Encantamiento", reagents = { [11135] = 1 }, output = 11134, yield = 3 },
    { key = "b_nether_up",  name = "Esencia abisal superior", prof = "Encantamiento", reagents = { [11174] = 3 }, output = 11175, yield = 1 },
    { key = "b_nether_dn",  name = "Esencia abisal menor",    prof = "Encantamiento", reagents = { [11175] = 1 }, output = 11174, yield = 3 },
    { key = "b_eternal_up", name = "Esencia eterna superior", prof = "Encantamiento", reagents = { [16202] = 3 }, output = 16203, yield = 1 },
    { key = "b_eternal_dn", name = "Esencia eterna menor",    prof = "Encantamiento", reagents = { [16203] = 1 }, output = 16202, yield = 3 },
}

R.byReagent = {}
R.byOutput = {}
R.all = {}

local function Add(r, source)
    if not r.output or not r.reagents then return end
    r.source = source
    r.yield = r.yield or 1
    table.insert(R.all, r)
    R.byOutput[r.output] = R.byOutput[r.output] or {}
    table.insert(R.byOutput[r.output], r)
    for id in pairs(r.reagents) do
        R.byReagent[id] = R.byReagent[id] or {}
        table.insert(R.byReagent[id], r)
    end
end

-- ¿El personaje conoce alguna receta que produzca este objeto?
function R:IsKnown(r)
    if r.source == "learned" or r.source == "custom" then return true end
    local known = T.charDB and T.charDB.learnedOutputs
    return known and known[r.output] or false
end

function R:Rebuild()
    wipe(R.byReagent); wipe(R.byOutput); wipe(R.all)
    local learnedOutputs = {}
    local learnedSet = {}

    -- Recetas aprendidas (de todos tus personajes del reino, para planificar alts)
    for ck, char in pairs(T.db.chars) do
        for recipeID, r in pairs(char.learned or {}) do
            if ck == T.CharKey() then learnedOutputs[r.output] = true end
            local sig = r.output .. ":" .. recipeID
            if not learnedSet[sig] then
                learnedSet[sig] = true
                local copy = { key = "l" .. recipeID, name = r.name, prof = r.prof, reagents = r.reagents,
                               output = r.output, yield = r.yield, owner = ck }
                Add(copy, ck == T.CharKey() and "learned" or "alt")
            end
        end
    end
    T.charDB.learnedOutputs = learnedOutputs

    -- Integradas, salvo que ya tengamos la aprendida equivalente
    for _, r in ipairs(builtin) do
        if not learnedOutputs[r.output] then
            local copy = {}
            for k, v in pairs(r) do copy[k] = v end
            Add(copy, "builtin")
        end
    end

    for i, r in ipairs(T.db.customRecipes or {}) do
        r.key = r.key or ("c" .. i)
        Add(r, "custom")
    end
    T:Fire("RECIPES_UPDATED")
end

----------------------------------------------------------------------
-- Aprender recetas desde la ventana de profesión (API moderna)
----------------------------------------------------------------------
local BASIC = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
local scanPending = false
local scannedProfs = {}   -- profesiones ya leídas en esta sesión

local function ScanTradeSkill()
    scanPending = false
    if not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeSchematic) then return end
    if C_TradeSkillUI.IsTradeSkillLinked and C_TradeSkillUI.IsTradeSkillLinked() then return end
    if C_TradeSkillUI.IsTradeSkillGuild and C_TradeSkillUI.IsTradeSkillGuild() then return end

    local profName
    if C_TradeSkillUI.GetBaseProfessionInfo then
        local info = C_TradeSkillUI.GetBaseProfessionInfo()
        profName = info and info.professionName
    end

    local learned = T.charDB.learned
    local added = 0
    -- La primera vez en la sesión repasamos todas (por si cambió algo); después,
    -- solo las que aún no conocemos: la ventana avisa de cambios con cada objeto que fabricas
    local full = not scannedProfs[profName or "?"]
    scannedProfs[profName or "?"] = true
    for _, recipeID in ipairs(C_TradeSkillUI.GetAllRecipeIDs() or {}) do
        local info = (full or not learned[recipeID]) and C_TradeSkillUI.GetRecipeInfo(recipeID)
        if info and info.learned and not info.isEnchantingRecipe then
            local ok, sch = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
            if ok and sch and sch.outputItemID and sch.reagentSlotSchematics then
                local reagents, valid = {}, false
                for _, slot in ipairs(sch.reagentSlotSchematics) do
                    if slot.reagentType == BASIC and slot.reagents and slot.reagents[1] and slot.reagents[1].itemID then
                        local id = slot.reagents[1].itemID
                        reagents[id] = (reagents[id] or 0) + (slot.quantityRequired or 1)
                        valid = true
                    end
                end
                if valid then
                    local qmin = sch.quantityMin or 1
                    local qmax = sch.quantityMax or qmin
                    if not learned[recipeID] then added = added + 1 end
                    learned[recipeID] = {
                        name = info.name or sch.name, prof = profName,
                        reagents = reagents, output = sch.outputItemID,
                        yield = (qmin + qmax) / 2,
                    }
                end
            end
        end
    end
    if added > 0 then
        T:Print((Tr["aprendidas %d recetas de %s."]):format(added, profName or Tr["profesión"]))
    end
    if added > 0 or full then R:Rebuild() end
end

local function QueueScan()
    if scanPending then return end
    scanPending = true
    C_Timer.After(1, ScanTradeSkill)
end

T:OnInit(function()
    R:Rebuild()
    T:On("TRADE_SKILL_SHOW", QueueScan)
    T:On("TRADE_SKILL_LIST_UPDATE", QueueScan)
end)
