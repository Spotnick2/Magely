------------------------------------------------------------
-- test_config.lua - saved variables: defaults, the Amplify and Dampen modes,
-- the instance list, the learned durations, and the accessors the engine and
-- window read.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_config.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T, TC = H.loadAddon()

-- The visibility rule as the engine asks it (Family/Family.lua's ShowRule over
-- Magely's host, #92), for one buff by id.
local function defById(id)
    for _, d in ipairs(T.DEFS) do if d.id == id then return d end end
end
local function shows(id, groups, ord) return T.IsVisible(defById(id), groups, ord) end

------------------------------------------------------------
-- Defaults on a fresh install
------------------------------------------------------------

WoW.reset()
MagelyDB = nil
Magely_EnsureDefaults()

H.check(MagelyDB ~= nil, "a missing MagelyDB is created")
H.eq(MagelyDB.trackIntellect, true, "Arcane Intellect tracked by default")
H.eq(MagelyDB.trackAmplify, true, "Amplify Magic tracked by default")
H.eq(MagelyDB.trackDampen, true, "Dampen Magic tracked by default")
H.eq(MagelyDB.amplifyMode, "detect", "Amplify shows when detected, by default")
H.eq(MagelyDB.dampenMode, "detect", "and so does Dampen")
H.eq(MagelyDB.showSolo, false, "solo display off by default")
H.eq(MagelyDB.trackPets, true, "pets tracked by default")
H.eq(MagelyDB.frameAlpha, 0.96, "near-opaque by default")
H.eq(MagelyDB.popoverSide, "auto", "the popover picks its side by default")
H.eq(MagelyDB.lockFrame, false, "unlocked by default")
H.eq(MagelyDB.showClickHints, true, "hints are on by default - they exist to be discovered")
H.eq(MagelyDB.visible, nil, "the window's own state is not a setting to default")
H.eq(MagelyDB.pos, nil, "nor is its position: nil means 'never placed'")
H.eq(TC.DEFAULTS.svLoadCheck, nil, "and the load check's marker is never a default")
for _, key in ipairs({ "cooldownPane", "trackInnervate", "innervateDebug", "trackPowerInfusion",
                       "cooldownSpamProtect" }) do
    H.eq(TC.DEFAULTS[key], nil, key .. " is gone with the cooldown pane, which is Buffy's now (#75)")
end

-- The user's own settings survive a second run.
MagelyDB.trackIntellect = false
MagelyDB.frameAlpha = 0.5
MagelyDB.amplifyMode = "always"
MagelyDB.dampenMode = "instance"
Magely_EnsureDefaults()
H.eq(MagelyDB.trackIntellect, false, "a changed setting is not reset")
H.eq(MagelyDB.frameAlpha, 0.5, "...including the slider")
H.eq(MagelyDB.amplifyMode, "always", "...and the Amplify mode")
H.eq(MagelyDB.dampenMode, "instance", "...and the Dampen mode")

------------------------------------------------------------
-- The two modes
------------------------------------------------------------

for _, mode in ipairs({ "always", "detect", "instance" }) do
    MagelyDB.amplifyMode, MagelyDB.dampenMode = mode, mode
    H.eq(Magely_GetBuffMode("amplify"), mode, "the Amplify '" .. mode .. "' mode reads back")
    H.eq(Magely_GetBuffMode("dampen"), mode, "and the Dampen one")
end
H.eq(Magely_GetBuffMode("intellect"), nil, "Intellect has no mode: it always shows")

-- A value this build does not know (a TBC-era saved table, a typo) reads as
-- the default, and EnsureDefaults repairs it, so the panel always has a radio
-- to check. Each buff independently.
MagelyDB.amplifyMode = "boss"
MagelyDB.dampenMode = "always"
H.eq(Magely_GetBuffMode("amplify"), "detect", "an unknown mode reads as the default")
Magely_EnsureDefaults()
H.eq(MagelyDB.amplifyMode, "detect", "and EnsureDefaults repairs the saved value")
H.eq(MagelyDB.dampenMode, "always", "without touching the other buff's")
MagelyDB = nil
H.eq(Magely_GetBuffMode("dampen"), "detect", "with no saved table at all, too")

------------------------------------------------------------
-- Buff toggles
------------------------------------------------------------

MagelyDB = nil
Magely_EnsureDefaults()
for _, pair in ipairs({ { "intellect", "trackIntellect" }, { "amplify", "trackAmplify" },
                        { "dampen", "trackDampen" } }) do
    H.eq(Magely_IsBuffEnabled(pair[1]), true, pair[1] .. " enabled by default")
    MagelyDB[pair[2]] = false
    H.eq(Magely_IsBuffEnabled(pair[1]), false, "and disabled by its own checkbox")
end
H.eq(Magely_IsBuffEnabled("something else"), true, "an unknown buff is not hidden by accident")
MagelyDB = nil
H.eq(Magely_IsBuffEnabled("intellect"), true, "with no saved table, everything is enabled")

------------------------------------------------------------
-- The instance list
------------------------------------------------------------

WoW.reset()
MagelyDB = nil
Magely_EnsureDefaults()

local INSTANCES = T.mage.instances
local seen, amp, damp = {}, 0, 0
for _, entry in ipairs(INSTANCES) do
    local name = entry.key
    H.check(not seen[name], name .. " is listed once")
    seen[name] = entry.mapID
    H.check(entry.category == "Raids" or entry.category == "Dungeons", name .. " has a category")
    H.check(type(entry.amplify) == "boolean" and type(entry.dampen) == "boolean", name .. " has two defaults")
    H.check(type(entry.tooltip) == "string" and entry.tooltip ~= "", name .. " has advice to hover")
    H.check(not name:find("\226\128\153", 1, true), name .. " uses ASCII apostrophes, as the client does")
    H.eq(MagelyDB.amplifyInstances[name], entry.amplify, name .. " seeds its Amplify default")
    H.eq(MagelyDB.dampenInstances[name], entry.dampen, name .. " seeds its Dampen default")
    if entry.amplify then amp = amp + 1 end
    if entry.dampen then damp = damp + 1 end
end
H.check(amp > 0 and damp > 0, "some instances suit each buff")
-- TBC's instances are dead content here; carrying them would list places no
-- one can zone into.
for _, tbc in ipairs({ "Karazhan", "Black Temple", "The Shattered Halls", "Magisters' Terrace" }) do
    H.check(not seen[tbc], tbc .. " (TBC) is not listed")
end
-- The keys are the names a player's choices are saved under, so a renamed one
-- loses them, and the map ID is what the rule matches on, so a wrong one never
-- fires and nothing says why. Both are pinned here, independently of the source:
-- the IDs are the client's own Map table's (wago.tools, 1.60.1.71346).
local EXPECTED = {
    ["The Barrow Deeps"] = 3052, ["Hyjal Summit"] = 2981, ["Onyxia's Lair"] = 249,
    ["Ragefire Chasm"] = 389, ["The Hall of Thanes"] = 3065, ["Ruins of Lordaeron"] = 2999,
    ["Wailing Caverns"] = 43, ["The Deadmines"] = 36, ["Shadowfang Keep"] = 33,
    ["The Stockade"] = 34, ["Excavation Site: Wetlands"] = 2998, ["Blackfathom Deeps"] = 48,
    ["City of Dalaran"] = 2959, ["Scarlet Monastery"] = 189, ["Gnomeregan"] = 90,
    ["Razorfen Kraul"] = 47, ["The Drowned City"] = 2970, ["Krol'Dok Stronghold"] = 3039,
    ["Razorfen Downs"] = 129, ["Uldaman"] = 70, ["Zul'Farrak"] = 209, ["Maraudon"] = 349,
    ["Alcaz Prison"] = 2994, ["The Temple of Atal'Hakkar"] = 109, ["Blackrock Depths"] = 230,
    ["Blackrock Spire"] = 229, ["Blackmaw Hold"] = 2974, ["Dire Maul"] = 429,
    ["Scholomance"] = 289, ["Stratholme"] = 329, ["Shaper's Terrace"] = 3001,
}
local expectedCount = 0
for name, mapID in pairs(EXPECTED) do
    expectedCount = expectedCount + 1
    H.eq(seen[name], mapID, name .. " is listed, spelt exactly, by its map ID")
end
H.eq(expectedCount, 31, "31 instances")
H.eq(#INSTANCES, expectedCount, "and nothing else is - a new or renamed key has to be added here on purpose")
H.eq(MagelyDB.amplifyInstances["Ruins of Lordaeron"], false,
    "and Forever's uncatalogued instances start unchecked")
-- Raid defaults from full-clear logs (#106, Buffy #110): Dampen pre-ticked for
-- both Forever raids, Amplify for neither, and the tooltips name encounters.
local byName = {}
for _, entry in ipairs(INSTANCES) do byName[entry.key] = entry end
for _, raid in ipairs({ { "The Barrow Deeps", "Amethrax" }, { "Hyjal Summit", "Kathris the Haunted" },
                         { "Hyjal Summit", "The Wild King" } }) do
    H.eq(MagelyDB.dampenInstances[raid[1]], true, raid[1] .. ": Dampen pre-ticked")
    H.eq(MagelyDB.amplifyInstances[raid[1]], false, raid[1] .. ": Amplify not pre-ticked")
    H.check(byName[raid[1]].tooltip:find(raid[2], 1, true), raid[1] .. "'s tooltip names " .. raid[2])
    H.check(not byName[raid[1]].tooltip:find("not catalogued", 1, true), raid[1] .. " is catalogued")
end
-- New defaults only: a saved choice is kept, as it is for every instance.
MagelyDB.dampenInstances["Hyjal Summit"] = false
Magely_EnsureDefaults()
H.eq(MagelyDB.dampenInstances["Hyjal Summit"], false, "a saved Hyjal Summit choice is not reset")
MagelyDB.dampenInstances["Hyjal Summit"] = true

-- A player's choice survives the next EnsureDefaults; a missing entry is
-- backfilled; an entry the list no longer names is kept.
Magely_SetInstance("amplify", "Scholomance", true)
MagelyDB.dampenInstances["Stratholme"] = nil
MagelyDB.dampenInstances["An Instance From Some Other Build"] = true
Magely_EnsureDefaults()
H.eq(MagelyDB.amplifyInstances["Scholomance"], true, "a changed flag is not reset")
H.eq(MagelyDB.dampenInstances["Stratholme"], true, "a missing one is backfilled from its default")
H.eq(MagelyDB.dampenInstances["An Instance From Some Other Build"], true,
    "and one the list does not name is not pruned")

-- A saved map that is not a table is replaced rather than indexed.
MagelyDB.amplifyInstances = "broken"
Magely_EnsureDefaults()
H.eq(type(MagelyDB.amplifyInstances), "table", "a broken instance map is rebuilt")
H.eq(MagelyDB.amplifyInstances["Blackrock Depths"], true, "with its defaults")

------------------------------------------------------------
-- By instance: the map ID decides, looked up whenever the rule is asked
------------------------------------------------------------

WoW.reset()
MagelyDB = nil
Magely_EnsureDefaults()
MagelyDB.amplifyMode, MagelyDB.dampenMode = "instance", "instance"

H.enter("Scholomance")
H.eq(shows("amplify"), false, "Scholomance is not an Amplify instance by default")
H.eq(shows("dampen"), true, "but it is a Dampen one")
H.enter("The Deadmines")
H.eq(shows("amplify"), true, "in the Deadmines Amplify shows")
H.eq(shows("dampen"), false, "and Dampen does not")

-- What the old name match missed: the five instances whose key isn't the
-- client's own name, and every instance on a client in another language.
for _, place in ipairs({
    { "Deadmines", 36, "The Deadmines" }, { "Stormwind Stockade", 34, "The Stockade" },
    { "Sunken Temple", 109, "The Temple of Atal'Hakkar" },
    { "Krol'dok Stronghold", 3039, "Krol'Dok Stronghold" },
    { "The Shaper's Terrace", 3001, "Shaper's Terrace" }, { "Die Todesminen", 36, "The Deadmines" },
}) do
    Magely_SetInstance("amplify", place[3], true)
    H.enter(place[1], "party", place[2])
    H.eq(shows("amplify"), true, place[1] .. " finds the choice saved as " .. place[3])
    Magely_SetInstance("amplify", place[3], false)
    H.eq(shows("amplify"), false, "and follows it when it changes")
end
Magely_SetInstance("amplify", "The Deadmines", true)

-- Outdoors the live client hands back the CONTINENT with instanceType
-- "none", not an empty name.
H.leave()
MagelyDB.amplifyInstances["Eastern Kingdoms"] = true
H.eq(shows("amplify"), false, "a continent with instanceType 'none' is not an instance")
MagelyDB.amplifyInstances["Eastern Kingdoms"] = nil
WoW.instanceName, WoW.instanceType = "", nil
H.eq(shows("dampen"), false, "and nor is nowhere at all")

-- An instance the list does not know is said once, in Magely's words, only for
-- a dungeon or raid, and only while a "by instance" row is being decided.
local function said(fromIndex)
    return table.concat(WoW.messages, " | ", fromIndex + 1, math.max(fromIndex, #WoW.messages))
end
local function ask() return shows("amplify"), shows("dampen") end
local before = #WoW.messages
H.enter("Some New Dungeon", "party", 4001)
ask()
H.eq(#WoW.messages, before + 1, "an unknown dungeon is reported once for the two rows")
H.check(said(before):find("[Magely]", 1, true) and said(before):find("Some New Dungeon", 1, true)
    and said(before):find("4001", 1, true), "by Magely, with its name and map ID: " .. said(before))
before = #WoW.messages
ask()
H.eq(said(before), "", "and once per session")
H.enter("Warsong Gulch", "pvp", 2106)
ask()
H.eq(said(before), "", "a battleground is not asked about")
MagelyDB.amplifyMode, MagelyDB.dampenMode = "detect", "always"
H.enter("Another New Raid", "raid", 4002)
ask()
H.eq(said(before), "", "nor is anything, to a player using neither buff's 'by instance' mode")
MagelyDB.dampenMode = "instance"
ask()
H.check(said(before):find("Another New Raid", 1, true),
    "and turning one on later still gets the report - it was not marked as told: " .. said(before))
Magely_SetInstance("nonsense", "Another New Raid", true)
H.eq(MagelyDB.nonsenseInstances, nil, "an unknown buff name writes nothing")

------------------------------------------------------------
-- Detect mode
------------------------------------------------------------

WoW.reset()
MagelyDB = nil
Magely_EnsureDefaults()
WoW.SetUnit("party1", { name = "Zoruka Mortalis", guid = "P1", class = "WARRIOR" })
local groups = { [1] = { { unit = "player" }, { unit = "party1" } } }
local ord = { 1 }

-- The rule matches on the names the engine resolves from spell IDs; a buff
-- whose names aren't resolved yet matches nothing.
T.RefreshSpellData()
WoW.SetAura("party1", "Amplify Magic", 600, 400)
H.eq(T.IsVisible({ id = "amplify" }, groups, ord), false, "without resolved names nothing is detected")

H.eq(shows("amplify", groups, ord), true, "Amplify on a member shows its row")
H.eq(shows("dampen", groups, ord), false, "and not Dampen's: each buff on its own")
H.eq(shows("amplify", nil, nil), false, "with no roster there is nothing to detect")

-- Both at once: the TBC build could show both rows, and so can this one.
WoW.SetAura("player", "Dampen Magic", 600, 300)
H.eq(shows("dampen", groups, ord), true, "Dampen on another member shows its row too")
H.eq(shows("amplify", groups, ord), true, "alongside Amplify's")

-- A read the client refuses says nothing new (#126): the last readable answer
-- stands, whichever it was, and with none the row shows.
H.secrecy(true)
H.eq(shows("amplify", groups, ord), true, "unreadable after somebody had it: the row stays")
H.secrecy(false)
WoW.ClearAuras("party1")
WoW.ClearAuras("player")
H.eq(shows("amplify", groups, ord), false, "nobody has it: no row")
H.secrecy(true)
H.eq(shows("amplify", groups, ord), false, "unreadable after nobody had it: no row appears at the pull")
Magely_SetConfig("amplifyMode", "always")
Magely_SetConfig("amplifyMode", "detect")
H.eq(shows("amplify", groups, ord), true, "with no answer to keep, the row shows")
H.secrecy(false)

-- Detect mode runs from ActiveDefs, immediately before the rows ask about the
-- same members. Reading through the engine puts it inside the aura pass the
-- window opens around a rebuild, so it walks everybody once and the rows that
-- follow walk nobody. Going straight to API.ReadBuff walked them all twice.
WoW.reset()
MagelyDB = nil
Magely_EnsureDefaults()
T.RefreshSpellData()
local eng = Magely.engine
H.check(eng == T.engine, "the engine is published for the shared rule to read through")
local wide = {}
for i = 1, 8 do
    WoW.SetUnit("party" .. i, { name = "Mage" .. i, guid = "P" .. i, class = "MAGE" })
    for a = 1, 12 do WoW.SetAura("party" .. i, "Filler" .. a, 600, 300) end
    wide[#wide + 1] = { unit = "party" .. i }
end
WoW.byNameBlind = true          -- force the walk, which is the path being shared

WoW.auraReads.byIndex = 0
H.eq(shows("amplify", { [1] = wide }, { 1 }), false, "nobody has Amplify")
local alone = WoW.auraReads.byIndex
H.check(alone > 0, "the scan really does walk auras: " .. alone .. " reads")

eng:BeginAuraPass()
WoW.auraReads.byIndex = 0
H.eq(shows("amplify", { [1] = wide }, { 1 }), false, "same answer inside a pass")
H.eq(WoW.auraReads.byIndex, alone, "which costs the same walk, once")
WoW.auraReads.byIndex = 0
local amplifyDef = defById("amplify")
for _, m in ipairs(wide) do eng:BuffRem(m.unit, amplifyDef) end
H.eq(WoW.auraReads.byIndex, 0, "and the rows that follow it read nothing at all")
eng:EndAuraPass()
WoW.byNameBlind = false

H.eq(shows("intellect", groups, ord), true, "Intellect has no rule of its own")
MagelyDB.amplifyMode = "always"
H.eq(shows("amplify", nil, nil), true, "'always' needs no roster at all")
MagelyDB = nil
H.eq(shows("dampen", groups, ord), false, "no saved table: the default, detect, and nobody has it")
H.eq(shows("intellect", groups, ord), true, "while Intellect still shows")

------------------------------------------------------------
-- Duration store is per client Interface, keyed by spell name
------------------------------------------------------------

WoW.reset()
MagelyDB = nil
Magely_EnsureDefaults()

H.check(Magely_GetLearnedDuration("Arcane Intellect") == nil, "nothing learned yet")
Magely_LearnDuration("Arcane Intellect", 1800)
H.eq(Magely_GetLearnedDuration("Arcane Intellect"), 1800, "a learned duration is stored")
Magely_LearnDuration("Arcane Intellect", 900)
H.eq(Magely_GetLearnedDuration("Arcane Intellect"), 900, "and replaced downward on a nerf")
Magely_LearnDuration("Arcane Intellect", 0)
H.eq(Magely_GetLearnedDuration("Arcane Intellect"), 900, "a nonsense value is ignored")
Magely_LearnDuration("Arcane Brilliance", 3600)
H.eq(Magely_GetLearnedDuration("Arcane Brilliance"), 3600,
    "the group form of the same buff is stored separately")
H.eq(Magely_GetLearnedDuration("Arcane Intellect"), 900, "...without overwriting the single form")
H.check(pcall(Magely_LearnDuration, nil, 600), "a nil spell name is ignored rather than erroring")
H.eq(Magely_GetLearnedDuration(nil), nil, "and reads as nothing")

-- Keyed by the Interface, not the build (Buffy's step 2 on #92): a build
-- ships twice a week, and durations don't change with it.
WoW.build = "70000"
Magely_EnsureDefaults()       -- a build change means a restart means a login
H.eq(Magely_GetLearnedDuration("Arcane Intellect"), 900, "a new build keeps what was learned")
local realGetBuildInfo = GetBuildInfo
GetBuildInfo = function() return "1.60.2", "71500", "Jan  1 2027", 16002 end
Magely_EnsureDefaults()       -- so does an Interface bump
H.check(Magely_GetLearnedDuration("Arcane Intellect") == nil, "a new Interface resets the table")
Magely_LearnDuration("Arcane Intellect", 1200)
H.eq(Magely_GetLearnedDuration("Arcane Intellect"), 1200, "and starts learning again")
GetBuildInfo = realGetBuildInfo
Magely_EnsureDefaults()

------------------------------------------------------------
-- The window's settings
------------------------------------------------------------

MagelyDB = nil
Magely_EnsureDefaults()
H.eq(Magely_PopoverSide(), "auto", "the popover side reads back")
MagelyDB.popoverSide = "right"
H.eq(Magely_PopoverSide(), "right", "an explicit side is reported back")
MagelyDB.popoverSide = nil
H.eq(Magely_PopoverSide(), "auto", "a missing key falls back to auto")

H.eq(Magely_FrameLocked(), false, "unlocked")
MagelyDB.lockFrame = true
H.eq(Magely_FrameLocked(), true, "locking is reported")
MagelyDB.lockFrame = nil
H.eq(Magely_FrameLocked(), false, "a missing key is unlocked, not a window nobody can move")

H.eq(Magely_ShowClickHints(), true, "hints on")
MagelyDB.showClickHints = false
H.eq(Magely_ShowClickHints(), false, "turning them off is respected")
MagelyDB.showClickHints = nil
H.eq(Magely_ShowClickHints(), true, "only an explicit false turns them off")

H.eq(Magely_GetFrameAlpha(), 0.96, "the default opacity")
MagelyDB.frameAlpha = 0.4
H.eq(Magely_GetFrameAlpha(), 0.4, "a chosen opacity")

H.eq(Magely_ShowSolo(), false, "solo off")
MagelyDB.showSolo = true
H.eq(Magely_ShowSolo(), true, "solo on")
H.eq(Magely_TrackPets(), true, "pets on")
MagelyDB.trackPets = false
H.eq(Magely_TrackPets(), false, "pets off")

MagelyDB = nil
H.eq(Magely_GetFrameAlpha(), 0.96, "no saved table: default opacity")
H.check(not Magely_FrameLocked(), "no saved table: unlocked")
H.check(Magely_ShowClickHints(), "no saved table: hints on")
H.check(not Magely_ShowSolo(), "no saved table: not solo")
H.eq(Magely_BuffDuration(), false, "no saved table: recast at will")
H.eq(Magely_GroupMin(), nil, "no saved table: no minimum")

------------------------------------------------------------
-- What a group's left click may cast (#107): defaults, repairs, and what the
-- window is told
------------------------------------------------------------

Magely_EnsureDefaults()
H.eq(MagelyDB.buffDuration, false, "recast at will is the default")
H.eq(MagelyDB.groupMode, "always", "with no condition on it")
H.eq(MagelyDB.groupMinCount, 3, "and 3 ready as the minimum")
-- A player's choices are kept over a login.
MagelyDB.buffDuration, MagelyDB.groupMode, MagelyDB.groupMinCount = true, "min", 40
Magely_EnsureDefaults()
H.eq(Magely_BuffDuration(), true, "a saved choice survives a login")
H.eq(Magely_GroupMin(), 40, "so does a minimum, at the top of its range")
MagelyDB.groupMinCount = 1
Magely_EnsureDefaults()
H.eq(Magely_GroupMin(), 1, "and at the bottom")
MagelyDB.groupMode = "never"
H.eq(Magely_GroupMin(), 0, "never is 0 to the library")
-- What no page can write is put back to the default, and reported.
local reportedKeys, hook = {}, Magely_OnConfigChanged
Magely_OnConfigChanged = function(key) reportedKeys[key] = true end
for _, bad in ipairs({ 0, 41, 2.5, -1, 0/0, "3", false }) do
    MagelyDB.groupMinCount, reportedKeys = bad, {}
    Magely_EnsureDefaults()
    H.eq(MagelyDB.groupMinCount, 3, "a minimum of " .. tostring(bad) .. " is repaired")
    H.check(reportedKeys.groupMinCount, "and reported")
end
MagelyDB.buffDuration, MagelyDB.groupMode, reportedKeys = "yes", "sometimes", {}
Magely_EnsureDefaults()
H.eq(MagelyDB.buffDuration, false, "a switch that isn't one is repaired")
H.eq(MagelyDB.groupMode, "always", "and an unknown choice")
H.check(reportedKeys.buffDuration and reportedKeys.groupMode, "both reported")
-- Restocking (#57): off and 80 by default, kept when valid, repaired otherwise.
MagelyDB.autoBuyPowder, MagelyDB.powderTarget = nil, nil
Magely_EnsureDefaults()
H.eq(MagelyDB.autoBuyPowder, false, "nothing is bought by default")
H.eq(MagelyDB.powderTarget, 80, "the target is 80 by default")
for _, good in ipairs({ 1, 200 }) do
    MagelyDB.autoBuyPowder, MagelyDB.powderTarget = true, good
    Magely_EnsureDefaults()
    H.eq(MagelyDB.powderTarget, good, "a target of " .. good .. " is kept")
    H.eq(MagelyDB.autoBuyPowder, true, "and so is the choice to buy")
end
for _, bad in ipairs({ 0, 201, 2.5, 0/0, "80" }) do
    MagelyDB.powderTarget = bad
    Magely_EnsureDefaults()
    H.eq(MagelyDB.powderTarget, 80, "a target of " .. tostring(bad) .. " is repaired")
end
for _, bad in ipairs({ 1, "true" }) do
    MagelyDB.autoBuyPowder = bad
    Magely_EnsureDefaults()
    H.eq(MagelyDB.autoBuyPowder, false, "a choice to buy of " .. tostring(bad) .. " is off")
end
Magely_OnConfigChanged = hook

H.done("test_config")
