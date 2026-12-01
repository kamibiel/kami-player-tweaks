--[[
    PlayerTweaks - Grounded 2 (UE4SS Lua)
    Survival, stamina, movement and mutation tweaks for your own character, set from the KamiHub
    menu (or by editing config.ini). Nothing in the game files is replaced: the mod changes the values
    on your character while you play and puts the game's own values back when an option is turned off.

    Every option keeps track of the game's value. When the game changes a value by itself (a mutation,
    a status effect, an upgrade), the mod takes the new value as the game's value and applies the
    option on top of it.
--]]

-- Loops run on the game thread. A LoopAsync thread runs this mod's Lua at the same time as the game
-- thread runs its callbacks (new objects, hooks), which can corrupt the mod's Lua state and crash the game.
local LoopAsync = function(ms, fn)
    if LoopInGameThreadWithDelay then return LoopInGameThreadWithDelay(ms, function() fn() end) end
    return _G.LoopAsync(ms, fn)
end


local VERSION = "1.0.0"
local VERBOSE = false -- log every value the mod changes

local function log(fmt, ...)
    print(string.format("[PlayerTweaks] " .. fmt .. "\n", ...))
end

local MOD_DIR
do
    local ok, src = pcall(function() return debug.getinfo(1, "S").source end)
    if ok and src then MOD_DIR = src:gsub("^@", ""):match("^(.*[\\/])Scripts[\\/][^\\/]*$") end
    MOD_DIR = MOD_DIR or "ue4ss\\Mods\\PlayerTweaks\\"
end
local CONFIG_FILE = MOD_DIR .. "config.ini"

---------------------------------------------------------------------------
-- Settings: defaults come from menu.lua, values from config.ini (re-read every second)
---------------------------------------------------------------------------
local Items = {}
do
    local chunk = loadfile(MOD_DIR .. "menu.lua", "t", {})
    local ok, def = pcall(chunk or error)
    if ok and type(def) == "table" then
        for _, item in ipairs(def.items) do if item.key then Items[item.key] = item end end
    else
        log("menu.lua missing or broken - using built-in defaults")
    end
end

local DEFAULTS = {
    Enabled = true, Preset = "default", DeathDelay = 0, StaminaRegen = 100, ExhaustedDelay = 100,
    WalkSpeed = 100, SprintSpeed = 100, SwimSpeed = 100, FlySpeed = 100, ClimbAngle = 0,
    MutationsOn = false, MaxMutations = 99, GoldCards = 0,
}
for k, item in pairs(Items) do DEFAULTS[k] = item.default end

local Config = {}
for k, v in pairs(DEFAULTS) do Config[k] = v end
local lastText

local function readConfig()
    local f = io.open(CONFIG_FILE, "r")
    if not f then return false end
    local text = f:read("a")
    f:close()
    if text == lastText then return true end
    lastText = text
    for k, v in pairs(DEFAULTS) do Config[k] = v end
    for line in text:gmatch("[^\r\n]+") do
        local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
        if k and DEFAULTS[k] ~= nil and not line:match("^%s*;") then
            if type(DEFAULTS[k]) == "boolean" then Config[k] = (v == "true" or v == "1")
            elseif type(DEFAULTS[k]) == "number" then Config[k] = tonumber(v) or DEFAULTS[k]
            else Config[k] = v end
        end
    end
    log("settings loaded")
    return true
end

local function writeDefaults()
    local f = io.open(CONFIG_FILE, "w")
    if not f then return end
    f:write("; PlayerTweaks settings - change them in the KamiHub menu or here (applied within a second)\n")
    local keys = {}
    for k in pairs(DEFAULTS) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do f:write(k .. " = " .. tostring(DEFAULTS[k]) .. "\n") end
    f:close()
end

if not readConfig() then writeDefaults() readConfig() end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function valid(o)
    if o == nil then return false end
    local ok, v = pcall(function() return o:IsValid() end)
    return ok and v == true
end

local function addr(o)
    local ok, a = pcall(function() return o:GetAddress() end)
    return ok and tostring(a) or nil
end

local function localPawn()
    for _, pc in ipairs(FindAllOf("PlayerController") or {}) do
        local ok, isLocal = pcall(function() return pc:IsLocalController() end)
        if ok and isLocal then
            local p = pc.Pawn
            if valid(p) then return p end
        end
    end
    return nil
end

---------------------------------------------------------------------------
-- Tracked values: remembers the game's value and what the mod wrote
---------------------------------------------------------------------------
local Track = {} -- key -> { obj, prop, game, written, setter }

local function same(a, b) return math.abs(a - b) < 0.01 end

-- want(gameValue) returns the value to write, or nil to leave the game's value
local function apply(obj, prop, want, setter)
    if not valid(obj) then return end
    local key = (addr(obj) or "?") .. "." .. prop
    local ok, cur = pcall(function() return obj[prop] end)
    if not ok or type(cur) ~= "number" then return end
    local t = Track[key]
    if t and not same(cur, t.written) then
        t.game = cur -- the game changed it: that is the new game value
    elseif not t then
        t = { obj = obj, prop = prop, game = cur, setter = setter }
    end
    local target = want(t.game)
    if target == nil then
        if Track[key] then
            if not same(cur, t.game) then
                pcall(function() if setter then setter(obj, t.game) else obj[prop] = t.game end end)
                if VERBOSE then log("%s back to %.2f", prop, t.game) end
            end
            Track[key] = nil
        end
        return
    end
    t.written = target
    Track[key] = t
    if not same(cur, target) then
        pcall(function() if setter then setter(obj, target) else obj[prop] = target end end)
        if VERBOSE then log("%s %.2f -> %.2f", prop, t.game, target) end
    end
end

local function restoreAll()
    for key, t in pairs(Track) do
        if valid(t.obj) then
            pcall(function() if t.setter then t.setter(t.obj, t.game) else t.obj[t.prop] = t.game end end)
        end
        Track[key] = nil
    end
end

local function pct(key)
    return function(game)
        local p = Config.Enabled and Config[key] or 100
        if not p or p == 100 then return nil end
        return game * p / 100
    end
end

local function abs(key)
    return function()
        local v = Config.Enabled and Config[key] or 0
        if not v or v == 0 then return nil end
        return v
    end
end

local function setFloorAngle(cm, v) cm:SetWalkableFloorAngle(v) end

---------------------------------------------------------------------------
-- Applying the options
---------------------------------------------------------------------------
local Reported = {}
local function report(pawn)
    -- log the game's values once per character so the defaults are known
    local key = addr(pawn)
    if Reported[key] then return end
    Reported[key] = true
    local parts = {}
    local function add(name, fn)
        local ok, v = pcall(fn)
        if ok and type(v) == "number" then parts[#parts + 1] = string.format("%s=%.2f", name, v) end
    end
    add("DeathDelay", function() return pawn.SurvivalComponent.DeathDelayTime end)
    add("RegenRate", function() return pawn.StaminaComponent.RegenRate end)
    add("ExhaustedDelay", function() return pawn.StaminaComponent.ExhaustedStaminaDelay end)
    add("Walk", function() return pawn.CharacterMovement.MaxWalkSpeed end)
    add("Sprint", function() return pawn.CharacterMovement.MaxSprintSpeed end)
    add("Swim", function() return pawn.CharacterMovement.MaxSwimSpeed end)
    add("SwimSprint", function() return pawn.CharacterMovement.MaxSwimSprintSpeed end)
    add("Fly", function() return pawn.CharacterMovement.MaxFlySpeed end)
    add("FloorAngle", function() return pawn.CharacterMovement.WalkableFloorAngle end)
    add("Mutations", function() return pawn.PlayerState.PerkComponent.MaxEquippedPerks end)
    log("game values: %s", table.concat(parts, " "))
end

local function wantPerks(game)
    if not (Config.Enabled and Config.MutationsOn) then return nil end
    return math.max(math.floor(game), math.floor(Config.MaxMutations or 99))
end

local function applyPerks(perks) apply(perks, "MaxEquippedPerks", wantPerks) end

-- The mutation slots are set the moment the game creates your perk component, before the save puts your
-- equipped mutations back. Otherwise the game drops the mutations above its own limit while loading.
pcall(function()
    NotifyOnNewObject("/Script/Maine.PerkComponent", function(perks)
        local ok, err = pcall(applyPerks, perks)
        if not ok then log("mutations: %s", tostring(err)) end
    end)
end)

local function tick()
    readConfig()
    local pawn = localPawn()
    if not pawn then return end
    report(pawn)

    local ok, sc = pcall(function() return pawn.SurvivalComponent end)
    if ok then apply(sc, "DeathDelayTime", abs("DeathDelay")) end

    local ok2, st = pcall(function() return pawn.StaminaComponent end)
    if ok2 then
        apply(st, "RegenRate", pct("StaminaRegen"))
        apply(st, "ExhaustedStaminaDelay", pct("ExhaustedDelay"))
    end

    local ok3, cm = pcall(function() return pawn.CharacterMovement end)
    if ok3 then
        apply(cm, "MaxWalkSpeed", pct("WalkSpeed"))
        apply(cm, "MaxSprintSpeed", pct("SprintSpeed"))
        apply(cm, "MaxSwimSpeed", pct("SwimSpeed"))
        apply(cm, "MaxSwimSprintSpeed", pct("SwimSpeed"))
        apply(cm, "MaxFlySpeed", pct("FlySpeed"))
        apply(cm, "MaxFlySprintSpeed", pct("FlySpeed"))
        apply(cm, "WalkableFloorAngle", abs("ClimbAngle"), setFloorAngle)
    end

    local ok4, perks = pcall(function() return pawn.PlayerState.PerkComponent end)
    if ok4 then applyPerks(perks) end
end

---------------------------------------------------------------------------
-- Gold creature cards: RareDropChance of every row in the bestiary tables
---------------------------------------------------------------------------
local Gold = { tables = nil, count = -1, game = {}, last = nil, reported = false }

local function bestiaryTables()
    local all = FindAllOf("DataTable") or {}
    if Gold.tables and Gold.count == #all then return Gold.tables, false end
    local list = {}
    for _, dt in ipairs(all) do
        local ok, name = pcall(function() return dt:GetRowStruct():GetFName():ToString() end)
        if ok and name == "BestiaryData" then list[#list + 1] = dt end
    end
    local grew = not Gold.tables or #list ~= #Gold.tables
    Gold.tables, Gold.count = list, #all
    return list, grew
end

local function applyGold()
    local want = Config.Enabled and math.floor(Config.GoldCards or 0) or 0
    -- looking for new tables is not free: only every 60 s, or at once when the option changes
    if want == Gold.last and os.time() - (Gold.at or 0) < 60 then return end
    Gold.at = os.time()
    local tables, grew = bestiaryTables()
    if #tables == 0 or (not grew and Gold.last == want) then return end
    Gold.last = want
    local rows, sample = 0, {}
    for ti, dt in ipairs(tables) do
        pcall(function()
            dt:ForEachRow(function(rowName, row)
                local key = ti .. ":" .. tostring(rowName)
                local ok, cur = pcall(function() return row.RareDropChance end)
                if not ok or type(cur) ~= "number" then return end
                if Gold.game[key] == nil then
                    Gold.game[key] = cur
                    if #sample < 8 then sample[#sample + 1] = string.format("%s=%.3f", tostring(rowName), cur) end
                end
                local game = Gold.game[key]
                -- the game keeps the chance as 0..1; 0 in the menu = the game's own chance
                local target = want > 0 and want / 100 or game
                if math.abs(cur - target) > 0.0001 then pcall(function() row.RareDropChance = target end) end
                rows = rows + 1
            end)
        end)
    end
    if not Gold.reported and #sample > 0 then
        Gold.reported = true
        log("gold cards: %d creatures, game chances %s ...", rows, table.concat(sample, " "))
    end
    log("gold cards: %s", want > 0 and (want .. " %") or "game chance")
end

local busy = false
LoopAsync(1000, function()
    if busy then return false end
    busy = true
    ExecuteInGameThread(function()
        local ok, err = pcall(tick)
        pcall(applyGold)
        if not ok then log("error: %s", tostring(err)) end
        busy = false
    end)
    return false
end)

log("v%s loaded - settings %s", VERSION, CONFIG_FILE)
