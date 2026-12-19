------------------------------------------------------------
-- test_visibility.lua - when the window opens itself, and when it must not.
--
-- Closing the window is a preference, and the addon also opens itself when you
-- join a group. Those two rules meet in a few places where the wrong one can
-- win: a deliberate close overwritten on the next login or roster update, and
-- a show asked for during combat dropped entirely. Magely decides these; the
-- library only carries them out.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_visibility.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T = H.loadAddon()

local function setup(groupSize, class)
    WoW.reset()
    -- The addon's own module state survives between sections of this file,
    -- where a real login always starts with nothing on screen. Close first so
    -- each section is testing the open, not inheriting one.
    WoW.inCombat = false
    T.CloseUI(false)
    MagelyDB = nil
    Magely_EnsureDefaults()
    H.TeachSpells({ "INT_SINGLE" })
    T.RefreshSpellData()
    WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = class or "MAGE" })
    WoW.SetUnit("party1", { name = "Zoruka Mortalis", guid = "P1", class = "WARRIOR" })
    WoW.groupMembers = groupSize or 2
end

-- Logically open, which is what the addon's policy is about. In combat the
-- frame can still be on screen after a close, because the client refuses to
-- hide a frame that parents secure buttons.
local function shown()
    local main = T.mainFrame()
    return main ~= nil and main:IsShown() and T.ui:IsVisible()
end

local function settle()
    WoW.flushTimers()
    WoW.flushTimers()   -- a deferred rebuild can queue another
end

-- Past the few seconds after login in which a roster arriving is the client
-- catching up rather than the player joining.
local function afterLogin() WoW.time = WoW.time + 30 end

------------------------------------------------------------
-- A roster arriving before PLAYER_LOGIN is discarded outright
--
-- Not by the "have we seen the roster?" guard, which is why this says so: the
-- handler returns on `not g_Is<Class>` for every event except the login
-- itself, and the class is not known until then. Priestly has no such gate and
-- does need the guard for this path (Spotnick2/priestly#69), which is worth
-- knowing before anyone "tidies" the difference away.
------------------------------------------------------------

setup(0)
MagelyDB.visible = false
WoW.groupMembers = 5
WoW.dispatch("GROUP_ROSTER_UPDATE")
settle()
H.eq(MagelyDB.visible, false, "a roster before the class is known changes nothing")

------------------------------------------------------------
-- Login opens the window for a mage in a group
------------------------------------------------------------

setup(2)
WoW.dispatch("PLAYER_LOGIN")
settle()
H.check(shown(), "a mage logging in inside a group gets the window")

setup(0)
WoW.dispatch("PLAYER_LOGIN")
settle()
H.check(not shown(), "a mage logging in alone does not")

setup(0)
MagelyDB.showSolo = true
WoW.dispatch("PLAYER_LOGIN")
settle()
H.check(shown(), "unless solo display is on")

------------------------------------------------------------
-- ...and nothing at all for any other class
------------------------------------------------------------

setup(2, "DRUID")
local before = #WoW.messages
WoW.dispatch("PLAYER_LOGIN")
settle()
H.check(not shown(), "a druid in a group gets no window")
H.eq(#WoW.messages, before, "and no Magely chat line")
WoW.dispatch("GROUP_ROSTER_UPDATE")
WoW.dispatch("READY_CHECK")
settle()
H.check(not shown(), "nor does a roster change or a ready check open one")
H.check(not T.isMage(), "Magely knows it is on another class")
-- Nor does the config's zone rebuild: ForceRebuild does nothing off-class.
Magely_ForceRebuild()
settle()
H.check(not shown(), "and a forced rebuild (the config's, or a zone change's) opens nothing")

-- Typed commands too: one line, and no saved table, no frames.
MagelyDB = nil
local framesBefore = T.mainFrame()
for _, cmd in ipairs({ "", "show", "reset", "hide", "pos", "config" }) do
    before = #WoW.messages
    SlashCmdList["MAGELY"](cmd)
    H.eq(#WoW.messages, before + 1, "/magely " .. cmd .. " answers once on a druid")
end
H.check(WoW.messages[#WoW.messages]:find("Mage", 1, true) ~= nil,
    "saying what Magely is for: " .. WoW.messages[#WoW.messages])
settle()
H.eq(MagelyDB, nil, "and creates no saved table")
H.eq(T.mainFrame(), framesBefore, "and builds no window")
H.check(not shown(), "and shows nothing")
Magely_OnSoloToggle(true)
settle()
H.check(not shown(), "the solo hook does nothing on a druid either")

------------------------------------------------------------
-- A deliberate close survives a reload
------------------------------------------------------------

setup(2)
MagelyDB.visible = false
WoW.dispatch("PLAYER_LOGIN")
settle()
H.check(not shown(), "a window closed on purpose stays closed across a reload")
H.eq(MagelyDB.visible, false, "and the preference is not overwritten")

------------------------------------------------------------
-- Roster churn does not reopen a closed window...
------------------------------------------------------------

setup(2)
WoW.dispatch("PLAYER_LOGIN")
settle()
H.check(shown(), "open to start with")
T.CloseUI(true)                     -- /magely hide
H.check(not shown(), "closed by hand")
H.eq(MagelyDB.visible, false, "which is remembered")

afterLogin()
WoW.groupMembers = 3
WoW.SetUnit("party2", { name = "Sten Thornbeard", guid = "P2" })
WoW.dispatch("GROUP_ROSTER_UPDATE")
settle()
H.check(not shown(), "a third member joining does not reopen it")
H.eq(MagelyDB.visible, false, "and does not overwrite the preference")

WoW.dispatch("READY_CHECK")
settle()
H.check(not shown(), "nor does a ready check")

------------------------------------------------------------
-- ...but joining a group does, because that is the advertised behaviour
------------------------------------------------------------

WoW.groupMembers = 0
WoW.dispatch("GROUP_ROSTER_UPDATE")
settle()
H.check(not shown(), "leaving the group leaves it closed")

WoW.groupMembers = 2
WoW.dispatch("GROUP_ROSTER_UPDATE")
settle()
H.check(shown(), "joining a group reopens it - that is what the addon promises")
H.eq(MagelyDB.visible, true, "and the preference follows")

WoW.groupMembers = 0
WoW.dispatch("GROUP_ROSTER_UPDATE")
settle()
H.check(not shown(), "leaving the group closes it again, with solo display off")

------------------------------------------------------------
-- The roster arriving just after login is not a join
--
-- Inside a group GetNumGroupMembers() can still read 0 at PLAYER_LOGIN. The
-- first roster update then looks like 0 -> n, and treating that as a join
-- would undo a close on every login.
------------------------------------------------------------

setup(0)
MagelyDB.visible = false
WoW.dispatch("PLAYER_LOGIN")
settle()
WoW.groupMembers = 5
WoW.dispatch("GROUP_ROSTER_UPDATE")
settle()
H.check(not shown(), "a roster that arrives just after login does not undo a close")

------------------------------------------------------------
-- Logging in alone and THEN being invited still reopens the window
--
-- The regression the roster guard nearly shipped. "Have we ever seen the
-- roster?" answers the login catch-up correctly, but on its own it costs the
-- thing it was protecting: log in alone, get invited, and if the client sent
-- no zero-member roster in between, the invite IS the first observation - so
-- it would not count as joining, and the window would stay shut for the rest
-- of the session.
--
-- There is deliberately NO zero-member roster update here. That is the whole
-- point: a test that sent one would pass without GROUP_JOINED.
------------------------------------------------------------

setup(0)
MagelyDB.visible = false
WoW.dispatch("PLAYER_LOGIN")
settle()
H.check(not shown(), "logging in alone with the window closed leaves it closed")

WoW.groupMembers = 3
WoW.dispatch("GROUP_JOINED")
WoW.dispatch("GROUP_ROSTER_UPDATE")
settle()
H.check(shown(), "and an invite after it reopens the window")
H.eq(MagelyDB.visible, true, "and is remembered as the player's preference")

-- The event is not sent for a catch-up roster, so that is still not a join.
setup(0)
MagelyDB.visible = false
WoW.dispatch("PLAYER_LOGIN")
settle()
WoW.groupMembers = 5
WoW.dispatch("GROUP_ROSTER_UPDATE")
settle()
H.eq(MagelyDB.visible, false, "a roster catching up without a join event is still not a join")

------------------------------------------------------------
-- The two ways a few seconds' grace still got this wrong
--
-- This guard was a five-second window after PLAYER_LOGIN until
-- Spotnick2/priestly#69. That is a guess at the wrong question, and it had two
-- holes: the events are registered at file scope, so a roster can arrive
-- before PLAYER_LOGIN runs at all and the anchor is still 0; and the window is
-- anchored before the world loads, so a slow load pushes the catch-up roster
-- past it. Both fail silently and look exactly like the bug.
------------------------------------------------------------

-- A loading screen longer than any grace period would have been. The clock is
-- not consulted at all now.
setup(0)
MagelyDB.visible = false
WoW.dispatch("PLAYER_LOGIN")
settle()
WoW.time = WoW.time + 300
WoW.groupMembers = 5
WoW.dispatch("GROUP_ROSTER_UPDATE")
settle()
H.eq(MagelyDB.visible, false,
    "however long the world takes to load, the first roster is not a join")
H.check(not shown(), "and the window stays closed")
H.eq(MagelyDB.visible, false, "and the preference stands")

afterLogin()
WoW.groupMembers = 0
WoW.dispatch("GROUP_ROSTER_UPDATE")
WoW.groupMembers = 2
WoW.dispatch("GROUP_ROSTER_UPDATE")
settle()
H.check(shown(), "a real join later on still reopens it")

------------------------------------------------------------
-- A settings change never reopens a closed window
------------------------------------------------------------

setup(2)
WoW.dispatch("PLAYER_LOGIN")
settle()
T.CloseUI(true)
Magely_ForceRebuild()
settle()
H.check(not shown(), "a rebuild asked for by the options panel leaves a closed window closed")
H.eq(MagelyDB.visible, false, "and the close is still remembered")
SlashCmdList["MAGELY"]("show")
settle()
Magely_ForceRebuild()
settle()
H.check(shown(), "an open window is rebuilt and stays open")

------------------------------------------------------------
-- Spells the client reports only after login still open the window
------------------------------------------------------------

setup(2)
WoW.knownSpells = {}                  -- nothing known yet at login
WoW.spellbook = {}
WoW.dispatch("PLAYER_LOGIN")
settle()
H.check(not shown(), "with nothing to cast there is no window")
H.eq(MagelyDB.visible, true, "which is not a close: the preference is untouched")
WoW.Know(H.SPELL.INT_SINGLE, H.NAME.INT_SINGLE)
WoW.dispatch("SPELLS_CHANGED")
settle()
H.check(shown(), "the spellbook arriving opens the window it would have opened at login")

T.CloseUI(true)
WoW.dispatch("SPELLS_CHANGED")
settle()
H.check(not shown(), "but spells changing never overrides a close")

------------------------------------------------------------
-- A show asked for during combat happens when combat ends
------------------------------------------------------------

setup(2)
WoW.dispatch("PLAYER_LOGIN")
settle()
T.CloseUI(true)
WoW.inCombat = true
SlashCmdList["MAGELY"]("show")
settle()
H.check(not shown(), "the window cannot be built during combat lockdown")
WoW.inCombat = false
WoW.dispatch("PLAYER_REGEN_ENABLED")
settle()
H.check(shown(), "so the request is honoured the moment combat ends, not dropped")

------------------------------------------------------------
-- The solo checkbox
------------------------------------------------------------

setup(0)
WoW.dispatch("PLAYER_LOGIN")
settle()
-- In the checkbox's order: the setting is saved, then the hook is called.
Magely_SetConfig("showSolo", true)
Magely_OnSoloToggle(true)
settle()
H.check(shown(), "ticking solo opens the window alone")
Magely_SetConfig("showSolo", false)
Magely_OnSoloToggle(false)
settle()
H.check(not shown(), "and unticking it alone closes it")

-- Mid-fight, the tick is honoured when the fight ends rather than lost.
WoW.inCombat = true
Magely_SetConfig("showSolo", true)
Magely_OnSoloToggle(true)
settle()
H.check(not shown(), "nothing can be built during the fight")
WoW.inCombat = false
WoW.dispatch("PLAYER_REGEN_ENABLED")
settle()
H.check(shown(), "and the window appears when it ends")

------------------------------------------------------------
-- Toggling
------------------------------------------------------------

setup(2)
WoW.dispatch("PLAYER_LOGIN")
settle()
H.check(shown(), "open")
SlashCmdList["MAGELY"]("")          -- bare /magely toggles
settle()
H.check(not shown(), "toggles closed")
SlashCmdList["MAGELY"]("")
settle()
H.check(shown(), "and back open")

------------------------------------------------------------
-- Zoning never undoes a close, but can bring back a window that closed
-- itself for want of rows
--
-- The config calls Magely_ForceRebuild on every zone change, because a row
-- can appear by instance. That must never reopen a window the player closed.
------------------------------------------------------------

setup(2)
WoW.dispatch("PLAYER_LOGIN")
settle()
T.CloseUI(true)
MagelyDB.amplifyMode = "instance"
H.TeachSpells({ "INT_SINGLE", "AMPLIFY" })
T.RefreshSpellData()
H.enter("The Deadmines")
WoW.dispatch("ZONE_CHANGED_NEW_AREA")
settle()
H.check(not shown(), "zoning into an Amplify instance leaves a closed window closed")
H.eq(MagelyDB.visible, false, "and the close is still remembered")

-- Nothing to show outdoors: Intellect untracked, Amplify only by instance.
-- The window closes itself - which is not a close the player asked for - and
-- zoning in, where the Amplify row appears, brings it back.
setup(2)
MagelyDB.trackIntellect = false
MagelyDB.trackDampen = false
MagelyDB.amplifyMode = "instance"
H.TeachSpells({ "INT_SINGLE", "AMPLIFY" })
T.RefreshSpellData()
H.leave()
WoW.dispatch("PLAYER_LOGIN")
settle()
H.check(not shown(), "with nothing to show outdoors there is no window")
H.eq(MagelyDB.visible, true, "which is not a close")
H.enter("The Deadmines")
WoW.dispatch("ZONE_CHANGED_NEW_AREA")
settle()
H.check(shown(), "zoning into an Amplify instance brings the window back with its row")
local ampRow
for _, r in ipairs(T.rows()) do
    if r._active and r._def and r._def.id == "amplify" then ampRow = r end
end
H.check(ampRow ~= nil, "and the row is Amplify's")
H.leave()
WoW.dispatch("ZONE_CHANGED_NEW_AREA")
settle()
H.check(not shown(), "leaving the instance takes it away again")
H.eq(MagelyDB.visible, true, "without that counting as a close either")
H.leave()

------------------------------------------------------------
-- A detect-mode buff landing brings back a window that closed for want of
-- rows - but never one the player closed, never in combat, and once per
-- burst of aura events
------------------------------------------------------------

local function detectOnly()
    setup(2)
    MagelyDB.trackIntellect = false
    MagelyDB.amplifyMode, MagelyDB.dampenMode = "detect", "detect"
    H.TeachSpells({ "INT_SINGLE", "AMPLIFY", "DAMPEN" })
    T.RefreshSpellData()
    WoW.dispatch("PLAYER_LOGIN")
    settle()
end

local function rowOf(id)
    for _, r in ipairs(T.rows()) do
        if r._active and r._def and r._def.id == id then return r end
    end
end

for _, pair in ipairs({ { "amplify", "Amplify Magic" }, { "dampen", "Dampen Magic" } }) do
    detectOnly()
    H.check(not shown(), pair[2] .. ": with nobody buffed and Intellect untracked there is no window")
    H.eq(MagelyDB.visible, true, "which is not a close")
    WoW.SetAura("party1", pair[2], 600, 400)
    WoW.dispatch("UNIT_AURA", "party1", { addedAuras = { { name = pair[2] } } })
    settle()
    H.check(shown(), pair[2] .. " landing on a member brings the window back")
    H.check(rowOf(pair[1]) ~= nil, "with the " .. pair[2] .. " row")
end

-- The player's close wins.
detectOnly()
SlashCmdList["MAGELY"]("show")
settle()
T.CloseUI(true)
WoW.SetAura("party1", "Amplify Magic", 600, 400)
WoW.dispatch("UNIT_AURA", "party1", { addedAuras = { { name = "Amplify Magic" } } })
settle()
H.check(not shown(), "an aura never reopens a window the player closed")
H.eq(MagelyDB.visible, false, "and the close is still remembered")

------------------------------------------------------------
-- Combat: the auras cannot be read to decide, so an aura landing on a closed
-- window is remembered and checked once when the fight ends (#91). The check
-- is the same visibility rule as out of combat: a close still wins, an aura
-- gone by then opens nothing, and a burst is one check.
------------------------------------------------------------

local function fightEnds()
    WoW.auraReadsThrow = false
    WoW.inCombat = false
    WoW.dispatch("PLAYER_REGEN_ENABLED")
    settle()
end

-- Buffy's case (tests/test_detect_visibility.lua at b55379f): solo, Intellect
-- and Dampen untracked, Amplify in detect mode, the aura added in combat
-- while every aura read throws.
setup(0)
MagelyDB.showSolo = true
MagelyDB.trackIntellect = false
MagelyDB.trackDampen = false
MagelyDB.amplifyMode = "detect"
H.TeachSpells({ "INT_SINGLE", "AMPLIFY", "DAMPEN" })
T.RefreshSpellData()
WoW.dispatch("PLAYER_LOGIN")
settle()
H.check(not shown(), "hidden with only an undetected Amplify Magic")
WoW.inCombat = true
WoW.auraReadsThrow = true
WoW.SetAura("player", "Amplify Magic", 600, 600)
WoW.dispatch("UNIT_AURA", "player")
settle()
H.check(not shown(), "stays hidden while combat blocks aura reads")
fightEnds()
H.check(shown(), "reopens for an aura added during combat, when the fight ends")
H.check(rowOf("amplify") ~= nil, "with the Amplify Magic row")
H.eq(#WoW.combatWrites, 0, "detect visibility causes no secure writes in combat")

-- An aura that is gone by the end of the fight opens nothing: the check
-- reads the auras as they are then, not as they were.
detectOnly()
WoW.inCombat = true
WoW.SetAura("party1", "Amplify Magic", 600, 400)
WoW.dispatch("UNIT_AURA", "party1", { addedAuras = { { name = "Amplify Magic" } } })
settle()
H.check(not shown(), "an aura event in combat opens nothing during the fight")
WoW.ClearAuras("party1")
WoW.dispatch("UNIT_AURA", "party1", { removedAuraInstanceIDs = { 1 } })
fightEnds()
H.check(not shown(), "an aura gone by combat's end leaves the window closed")
H.eq(MagelyDB.visible, true, "which is still not a close")
H.eq(#WoW.combatWrites, 0, "and nothing secure was written in combat")

-- A close the player made before the fight still wins at its end.
detectOnly()
SlashCmdList["MAGELY"]("show")
settle()
T.CloseUI(true)
WoW.inCombat = true
WoW.SetAura("party1", "Amplify Magic", 600, 400)
WoW.dispatch("UNIT_AURA", "party1", { addedAuras = { { name = "Amplify Magic" } } })
fightEnds()
H.check(not shown(), "the check at combat's end never reopens a window the player closed")
H.eq(MagelyDB.visible, false, "and the close is still remembered")
H.eq(#WoW.combatWrites, 0, "nothing secure was written in combat")

-- An aura event that is not one of Magely's leaves nothing to check. Amplify
-- is already on party1, unannounced, so a check at combat's end would open
-- the window: it staying closed is what shows none ran.
detectOnly()
WoW.SetAura("party1", "Amplify Magic", 600, 400)
WoW.inCombat = true
WoW.SetAura("party1", "Power Word: Fortitude", 1800, 1800)
WoW.dispatch("UNIT_AURA", "party1", { addedAuras = { { name = "Power Word: Fortitude" } } })
fightEnds()
H.check(not shown(), "an irrelevant aura in combat queues no check for its end")
H.eq(#WoW.combatWrites, 0, "nothing secure was written in combat")

-- One check per burst: a raid's UNIT_AURA storm while the window is closed
-- must not queue a full rebuild per event. The costly case is the one where
-- the reopen succeeds: a burst that finds nothing closes again after the first
-- rebuild, and the library drops the rest, but one that finds a row keeps
-- every queued open alive.
local ui = T.ui
local realUpdate = ui.Update
local updates = 0
local function countUpdates() updates = 0
    ui.Update = function(self, ...) updates = updates + 1 return realUpdate(self, ...) end
end

detectOnly()
countUpdates()
for _ = 1, 25 do
    WoW.dispatch("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { 1 } })
end
settle()
H.eq(updates, 0, "25 aura events that find nothing cost no rebuild at all (the gate, Buffy #96)")
H.check(not shown(), "and with still nothing to show, the window stays closed")

detectOnly()
WoW.SetAura("party1", "Dampen Magic", 600, 400)
countUpdates()
for _ = 1, 25 do
    WoW.dispatch("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { 1 } })
end
settle()
H.check(shown(), "a burst that does find a row opens the window")
H.eq(updates, 1, "with one rebuild, not one per event")

-- The same burst in combat is one check at the fight's end, not one per event.
detectOnly()
WoW.inCombat = true
WoW.SetAura("party1", "Dampen Magic", 600, 400)
for _ = 1, 25 do
    WoW.dispatch("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { 1 } })
end
settle()
H.check(not shown(), "a burst in combat opens nothing during the fight")
countUpdates()
fightEnds()
H.check(shown(), "and its one check at combat's end finds the row")
H.eq(updates, 1, "with one rebuild for the 25 events")
H.eq(#WoW.combatWrites, 0, "nothing secure was written in combat")
-- What passes the gate out of combat (Family/Family.lua's AuraAction): a learned, enabled
-- buff in detect mode, now on the unit whose aura changed. Everything else
-- leaves the hidden window alone, rebuilding nothing. Each case sets itself up
-- without an event, so only the dispatch under test could open the window.
local function gate(name, prepare, unit, expected)
    detectOnly()
    prepare()
    countUpdates()
    for _ = 1, 20 do WoW.dispatch("UNIT_AURA", unit, { updatedAuraInstanceIDs = { 1 } }) end
    settle()
    H.eq(updates, expected, name)
    H.eq(shown(), expected > 0, name .. ": and the window is " .. (expected > 0 and "open" or "still closed"))
end
local function amplified() WoW.SetAura("party1", "Amplify Magic", 600, 400) end
gate("an aura change on the member who has Amplify rebuilds once", amplified, "party1", 1)
gate("one on somebody else does not", amplified, "player", 0)
gate("nor for an untracked buff", function() amplified(); MagelyDB.trackAmplify = false end, "party1", 0)
gate("nor for one shown by instance", function() amplified(); MagelyDB.amplifyMode = "instance" end, "party1", 0)
gate("nor for one this mage has not learned (another Mage's Amplify)", function()
    amplified()
    WoW.knownSpells[H.SPELL.AMPLIFY] = nil
    WoW.spellbook = {}
    WoW.Know(H.SPELL.DAMPEN, H.NAME.DAMPEN)
    T.RefreshSpellData()
end, "party1", 0)
-- In combat no aura is read, so the rule can't ask who has it: an aura is
-- remembered for the fight's end only while a learned, enabled buff is in
-- detect mode (Buffy #128). Otherwise nothing is rebuilt then either.
local function latch(name, prepare, expected, open)
    detectOnly()
    prepare()
    WoW.inCombat = true
    WoW.auraReadsThrow = true
    WoW.SetAura("party1", "Amplify Magic", 600, 400)
    countUpdates()
    for _ = 1, 5 do
        WoW.dispatch("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { 1 } })
        settle()
    end
    H.eq(updates, 0, name .. ": nothing is rebuilt in the fight")
    fightEnds()
    H.eq(updates, expected, name .. ": rebuilds when it ends")
    H.eq(shown(), open, name .. ": and the window is " .. (open and "open" or "still closed"))
    H.eq(#WoW.combatWrites, 0, name .. ": nothing secure was written in combat")
end
latch("Amplify when detected", function() end, 1, true)
latch("both by instance", function() MagelyDB.amplifyMode, MagelyDB.dampenMode = "instance", "instance" end, 0, false)
latch("both untracked", function() MagelyDB.trackAmplify, MagelyDB.trackDampen = false, false end, 0, false)
-- It can't tell in combat that the aura isn't the buff it waits for: one look
-- afterwards, which finds nothing.
latch("Amplify landing, only Dampen when detected", function() MagelyDB.trackAmplify = false end, 1, false)

-- A later event with nothing to do doesn't clear what an earlier one latched.
detectOnly()
WoW.inCombat = true
WoW.SetAura("party1", "Amplify Magic", 600, 400)
WoW.dispatch("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { 1 } })
MagelyDB.amplifyMode, MagelyDB.dampenMode = "instance", "instance"
WoW.dispatch("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { 1 } })
MagelyDB.amplifyMode = "detect"
fightEnds()
H.check(shown(), "an aura that counted is still checked after one that didn't")

-- Detect mode chosen during the fight, after an aura that wasn't remembered:
-- the setting's own rebuild finds the row (Codex on Buffy #128).
detectOnly()
MagelyDB.amplifyMode, MagelyDB.dampenMode = "instance", "instance"
WoW.inCombat = true
WoW.SetAura("party1", "Amplify Magic", 600, 400)
WoW.dispatch("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { 1 } })
Magely._testOptions.host.SetConfig("amplifyMode", "detect")
settle()
fightEnds()
H.check(shown(), "detect mode chosen in combat opens the window when the fight ends")

-- The library's check runs even when there's nothing to do: it also clears the
-- cast refusals it remembers (r48).
detectOnly()
MagelyDB.visible = false
local asked, realRelevant = 0, T.engine.AuraEventIsRelevant
T.engine.AuraEventIsRelevant = function(...) asked = asked + 1 return realRelevant(...) end
WoW.dispatch("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { 1 } })
T.engine.AuraEventIsRelevant = nil
H.eq(asked, 1, "the library hears of every aura event, with the window closed by hand too")

-- A close is checked first, before any aura is read.
detectOnly()
MagelyDB.visible = false
amplified()
local reads, realRead = 0, T.engine.ReadAura
T.engine.ReadAura = function(...) reads = reads + 1 return realRead(...) end
WoW.dispatch("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { 1 } })
settle()
T.engine.ReadAura = nil
H.eq(reads, 0, "a window the player closed reads no aura for the gate")
H.check(not shown(), "and stays closed")
ui.Update = nil   -- back to the shared method

H.done("test_visibility")
