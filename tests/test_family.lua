------------------------------------------------------------
-- test_family.lua - Buffy's Mage recipe in Magely (#92, Buffy docs/FAMILY.md):
-- how it is wired, what stays Magely's, and parity with the code before it.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_family.lua
--
-- That Family/ is exactly Buffy's at family.pin is tests/verify_family.sh's
-- job (CI runs it; it fetches Buffy). This file checks the adapter.
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T, TC = H.loadAddon()

local MAGE = T.mage

------------------------------------------------------------
-- The recipe is built once, for Magely, from its private table
------------------------------------------------------------

H.check(type(MAGE) == "table", "MagelyFamily.lua built the Mage recipe")
H.check(T.DEFS == MAGE.defs, "Magely's engine runs the recipe's definitions, not a copy")
H.check(T.engine.isVisible == T.IsVisible, "and the shared visibility rule")
H.check(T.engine.membersFor == MAGE.membersFor, "and the recipe's pet rule")
-- The recipe registers in the private table the client hands Magely's files,
-- never in a global: Buffy's copy and this one must not meet.
for _, name in ipairs({ "family", "recipes", "MAGE", "F", "Buffy" }) do
    H.eq(rawget(_G, name), nil, "no global '" .. name .. "' from Family/")
end
-- What the recipe and the shared rules replaced is gone, not left beside them.
for _, name in ipairs({ "Magely_ShouldShowBuff" }) do
    H.eq(rawget(_G, name), nil, name .. " is gone: the rule is Family/Family.lua's")
end
H.eq(Magely.auraNames, nil, "and so are the published aura names: the rule reads the definitions'")

-- The rules read MagelyDB through the host, live: a setting changed through
-- Magely's one write path is what they see next.
WoW.reset()
MagelyDB = nil
Magely_EnsureDefaults()
H.TeachSpells({ "INT_SINGLE", "AMPLIFY", "DAMPEN" })
T.RefreshSpellData()
Magely_SetConfig("amplifyMode", "always")
H.eq(T.IsVisible(T.DEFS[2], {}, {}), true, "Amplify set to always: the rule sees it")
Magely_SetConfig("amplifyMode", "detect")
H.eq(T.IsVisible(T.DEFS[2], {}, {}), false, "and back to detect, with nobody in the group")

-- Before MagelyDB exists (another class, or before PLAYER_LOGIN), the host
-- answers nil and the rules their own fallbacks; nothing errors.
MagelyDB = nil
H.eq(Magely_GetBuffMode("amplify"), "detect", "no MagelyDB: the default mode")
H.eq(Magely_IsBuffEnabled("intellect"), true, "and every buff on")
MagelyDB = "corrupt"
local ok, err = pcall(Magely_GetBuffMode, "amplify")
H.check(ok and err == "detect", "a MagelyDB that isn't a table reads as nothing, not an error: " .. tostring(err))

------------------------------------------------------------
-- What stays Magely's: its defaults, and only the keys it stores
--
-- The recipe carries Buffy's Mage defaults, some for features Magely doesn't
-- have. MagelyDB gets none of those, and the values the two share are equal: a
-- re-export that changes one fails here, so changing a Magely default is a
-- decision, not a side effect.
------------------------------------------------------------

-- The window's own three (#107), which the recipe doesn't hold: their defaults
-- are Buffy's, set in its host.
local WINDOW = { buffDuration = false, groupMode = "always", groupMinCount = 3 }
local shared = 0
for key, value in pairs(TC.DEFAULTS) do if WINDOW[key] ~= nil then
    H.eq(MAGE.defaults[key], nil, "the recipe has no " .. key .. ": drop it from this list if it gains one")
    H.eq(value, WINDOW[key], "and Magely's default for it is Buffy's")
else
    H.check(MAGE.defaults[key] ~= nil, "the recipe has Magely's default " .. key)
    H.eq(value, MAGE.defaults[key], "and the same value for " .. key)
    shared = shared + 1
end end
H.eq(shared, 13, "and thirteen settings come from the recipe")
WoW.reset()
MagelyDB = nil
Magely_EnsureDefaults()
for _, key in ipairs({ "growDirection", "showReagents", "frameScale" }) do
    H.check(MAGE.defaults[key] ~= nil, "the recipe has Buffy's " .. key)
    H.eq(MagelyDB[key], nil, "which Magely does not seed: " .. key)
end
-- Every buff the recipe gives a mode or an instance list has somewhere in
-- MagelyDB to keep it, under the key the rule reads.
for id, key in pairs(MAGE.modeKeys) do
    H.check(TC.DEFAULTS[key] ~= nil, id .. "'s mode is a Magely setting: " .. key)
    H.eq(TC.INSTANCE_MAPS[id], id .. "Instances", "and its instances are kept where the rule looks")
end
for _, key in ipairs({ MAGE.restock.enabledKey, MAGE.restock.targetKey }) do
    H.check(TC.DEFAULTS[key] ~= nil, "restocking's " .. key .. " is a Magely setting")
end
H.eq(TC.DEFAULTS[MAGE.restock.enabledKey], false, "and restocking is off until it is asked for")
for id, key in pairs(MAGE.enabledKeys) do
    H.check(TC.DEFAULTS[key] ~= nil, id .. "'s checkbox is a Magely setting: " .. key)
end

------------------------------------------------------------
-- Parity with the code before #92, from existing MagelyDB fixtures
--
-- tests/family_parity.lua runs one session over five saved files (a v1.1.2
-- character, every setting changed, unknown modes and a broken map, the
-- optional buffs off, a first login): the login repair and what it reports,
-- every read the window makes, the rows in each mode and in all 31 instances,
-- a few writes, a duration learned, and the MagelyDB left behind.
-- tests/family_parity_556a56c.txt is what that session gave on 556a56c, Magely
-- before #92. The same text now means:
--   * an existing MagelyDB reads exactly as it did, and
--   * the code writes back exactly what the old code wrote, so reverting #92
--     (the rollback) reads the same data it would have written itself.
-- One line has changed since (#126): detect mode reads through the engine's
-- BuffRem, so an Amplify or Dampen it finds has its duration learned even while
-- its row is hidden. That is what an open row always wrote, so a rollback
-- reads it too.
-- A re-export that changes what a Magely player sees fails here. Check the
-- difference, and only then record the new text, saying why in the PR.
------------------------------------------------------------

local expected = H.readFile("tests/family_parity_556a56c.txt") or ""
H.check(#expected > 0, "the record from 556a56c is there")
local actual = dofile("tests/family_parity.lua")(T, H)
if actual == expected then
    H.check(true, "the session gives exactly what it gave before #92")
else
    -- Name the first line that differs, so a failure says where.
    local a, e, n = {}, {}, 0
    for l in actual:gmatch("([^\n]*)\n") do a[#a + 1] = l end
    for l in expected:gmatch("([^\n]*)\n") do e[#e + 1] = l end
    for i = 1, math.max(#a, #e) do
        if a[i] ~= e[i] then n = i break end
    end
    H.check(false, "the session differs from 556a56c's at line " .. n .. ": got "
        .. tostring(a[n]) .. ", expected " .. tostring(e[n]))
end
for _, name in ipairs({ "v1.1.2 character", "changed settings", "unknown modes",
    "optional buffs off", "first login" })
do
    H.check(expected:find("== " .. name .. "\n", 1, true) ~= nil, "the record covers: " .. name)
end

------------------------------------------------------------
-- Without its recipe Magely does not start, and says so once
--
-- Only a broken package gets here (a Family/ file missing, or from another
-- revision). One line in chat naming what is missing, then the config and the
-- addon stop at their first line, as they do for a missing library: no
-- frames, no half an addon.
------------------------------------------------------------

local function loadWith(ns, file)
    return pcall(function() assert(loadfile(file))("Magely", ns) end)
end
local realCreateFrame = CreateFrame
local function refused(name, ns, files, names)
    local before, frames, errors = #WoW.messages, 0, {}
    CreateFrame = function(...) frames = frames + 1 return realCreateFrame(...) end
    for _, file in ipairs(files) do
        local loaded, why = loadWith(ns, file)
        if not loaded then errors[#errors + 1] = file .. ": " .. tostring(why) end
    end
    CreateFrame = realCreateFrame
    H.eq(table.concat(errors, "; "), "", name .. ": every file returns quietly")
    H.eq(ns.mage, nil, name .. ": no recipe built")
    H.eq(frames, 0, name .. ": no frames")
    H.eq(#WoW.messages, before + 1, name .. ": one line in chat")
    local said = tostring(WoW.messages[#WoW.messages])
    H.check(said:find("cannot start", 1, true) and said:find(names, 1, true),
        name .. ": saying Magely cannot start, and why (" .. names .. "): " .. said)
end

local ADAPTER_ON = { "MagelyFamily.lua", "MagelyConfig.lua", "MagelyOptions.lua", "Magely.lua" }
local function family(without)
    local f = { API = 1, recipes = { MAGE = function() return {} end }, instances = {},
        Mode = function() end, ShowRule = function() end, AuraAction = function() end, PlanRestock = function() end,
        CastAction = function() end,
        ReagentFree = function() end,
        Settings = function() end, ClassSheet = function() end, InstancePicker = function() end }
    if without then f[without] = nil end
    return { family = f }
end
local other = family()
other.family.API = 2
refused("another recipe interface", other, ADAPTER_ON, "found 2")
for _, rule in ipairs({ "Mode", "ShowRule", "AuraAction", "CastAction", "PlanRestock", "ReagentFree" }) do
    refused("an older Family.lua without " .. rule, family(rule), ADAPTER_ON, rule)
end

-- The same partial installs as the client loads them: every file the TOC lists
-- after the bridge, in its order, but one Family/ file missing. Buffy's other
-- files then register nothing, or less, without a Lua error of their own.
for _, file in ipairs({ "Family/Family.lua", "Family/Instances.lua", "Family/Mage.lua",
    "Family/Settings.lua", "Family/ClassSheet.lua", "Family/InstancePicker.lua" })
do
    local files = {}
    for _, listed in ipairs(H.tocFiles()) do
        if listed ~= "MagelyCompat.lua" and listed ~= file then files[#files + 1] = listed end
    end
    H.eq(#files, 9, "the rest of the TOC loads without " .. file)
    refused(file .. " missing", {}, files, file)
end

H.done("test_family")
