------------------------------------------------------------
-- test_class_gate.lua - which events reach Magely, by class (#116)
--
-- UNIT_AURA, casts, bags and vendors are events every character gets, some of
-- them constantly. On a character that isn't a Mage, Magely must not be called
-- for any: PLAYER_LOGIN is the only event it registers before it has read the
-- class. What each event DOES for a Mage is tested elsewhere (test_frames,
-- test_visibility, test_refusal, test_restock).
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_class_gate.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
WoW.reset()
H.loadLibrary()

-- Every event anything has registered, as "EVENT" or "EVENTxN" for N frames, over
-- what the libraries had registered before Magely loaded.
local function registered()
    local n = {}
    for _, events in pairs(WoW.events) do
        for event, on in pairs(events) do if on then n[event] = (n[event] or 0) + 1 end end
    end
    return n
end
local libraries = registered()
local function magelys()
    local list = {}
    for event, n in pairs(registered()) do
        n = n - (libraries[event] or 0)
        if n > 0 then list[#list + 1] = event .. (n > 1 and "x" .. n or "") end
    end
    table.sort(list)
    return table.concat(list, " ")
end

local T = H.loadAddon()

-- The main frame's, the config frame's two, and the library's refusal events. A
-- new event goes here, and is registered at login, never at file scope.
local GAMEPLAY = {
    "READY_CHECK", "UNIT_AURA", "UNIT_PET", "RAID_ROSTER_UPDATE", "GROUP_ROSTER_UPDATE", "GROUP_JOINED",
    "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_REGEN_ENABLED", "BAG_UPDATE",
    "SPELLS_CHANGED", "MERCHANT_SHOW", "BAG_UPDATE_DELAYED",
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA",
}
local refusal = T.ui:RefusalEvents()
H.check(#refusal > 0, "the library names its refusal events")

local ONLY_LOGIN = "PLAYER_LOGINx2"     -- MagelyEvents and MagelyConfigEvents
H.eq(magelys(), ONLY_LOGIN, "loading registers the login and nothing else")

------------------------------------------------------------
-- Another class, or one the client can't name
------------------------------------------------------------

local function reached()
    local hit = {}
    for _, list in ipairs({ GAMEPLAY, refusal }) do
        for _, event in ipairs(list) do
            if WoW.dispatch(event, "player") > (libraries[event] or 0) then hit[#hit + 1] = event end
        end
    end
    return table.concat(hit, " ")
end

for _, class in ipairs({ "WARRIOR", "PRIEST", "DRUID" }) do
    WoW.SetUnit("player", { name = "Sten Thornbeard", guid = "P0", class = class })
    WoW.dispatch("PLAYER_LOGIN")
    H.eq(magelys(), ONLY_LOGIN, class .. ": the login registers nothing more")
    H.eq(reached(), "", class .. ": no gameplay event calls Magely")
end
local realClass = UnitClass
UnitClass = function() return nil end
WoW.dispatch("PLAYER_LOGIN")
UnitClass = realClass
H.eq(magelys(), ONLY_LOGIN, "a class the client doesn't give registers nothing either")
H.eq(MagelyDB, nil, "and none of them left a saved table")
H.eq(#WoW.messages, 0, "or a chat line")

------------------------------------------------------------
-- A Mage
------------------------------------------------------------

-- What each event's frames should be: one, and one more where two lists share it.
local want = { PLAYER_LOGIN = 2 }
for _, list in ipairs({ GAMEPLAY, refusal }) do
    for _, event in ipairs(list) do want[event] = (want[event] or 0) + 1 end
end
local expected = {}
for event, n in pairs(want) do expected[#expected + 1] = event .. (n > 1 and "x" .. n or "") end
table.sort(expected)
expected = table.concat(expected, " ")

WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = "MAGE" })

-- An options page that raises an error costs the page, not the zone events:
-- they are registered before it.
local config, realRegister = Magely._testConfig.eventFrame(), Settings.RegisterCanvasLayoutCategory
Settings.RegisterCanvasLayoutCategory = function() error("no page") end
local ok = pcall(config:GetScript("OnEvent"), config, "PLAYER_LOGIN")
Settings.RegisterCanvasLayoutCategory = realRegister
H.eq(ok, false, "(the options page raised its error)")
H.check(config:IsEventRegistered("PLAYER_ENTERING_WORLD") and config:IsEventRegistered("ZONE_CHANGED_NEW_AREA"),
    "an options page that fails doesn't cost the zone events")
WoW.dispatch("PLAYER_LOGIN")
H.eq(magelys(), expected, "a Mage's login registers every gameplay event, once per frame that handles it")
WoW.dispatch("PLAYER_LOGIN")
H.eq(magelys(), expected, "and a second login changes nothing")
H.check(MagelyDB ~= nil, "with the saved table made")

H.done("test_class_gate")
