------------------------------------------------------------
-- test_detect_pull.lua - "When detected on a group member" while the game hides
-- auras (#126, Buffy #163). A boss encounter closes the aura reads just before
-- the lockdown, and a rebuild in between used to give Amplify and Dampen rows
-- nobody needed. Through Magely's own rows, events and settings; after the #163
-- blocks of Buffy's tests/test_detect_visibility.lua.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_detect_pull.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T = H.loadAddon()

-- The library's cast estimates are kept by GUID and outlive WoW.reset(), so
-- every case has its own people.
local case = 0
local function settle() WoW.flushTimers(1) WoW.flushTimers(1) end
local function closeReads(closed) WoW.secret, WoW.auraReadsThrow = closed, closed end

local function party(opts)
    opts = opts or {}
    case = case + 1
    WoW.reset()
    WoW.inCombat = false
    closeReads(false)
    T.CloseUI(false)
    MagelyDB = nil
    Magely_EnsureDefaults()
    Magely_SetConfig("trackIntellect", not opts.alone)
    -- Through "always", so an answer from an earlier case is forgotten.
    for _, key in ipairs({ "amplifyMode", "dampenMode" }) do
        Magely_SetConfig(key, "always")
        Magely_SetConfig(key, "detect")
    end
    H.TeachSpells({ "INT_SINGLE", "AMPLIFY", "DAMPEN" })
    WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "Pull-P0-" .. case, class = "MAGE" })
    WoW.SetUnit("party1", { name = "Sten Thornbeard", guid = "Pull-P1-" .. case, class = "WARRIOR" })
    WoW.groupMembers = 2
    if opts.aura then WoW.SetAura("party1", opts.aura, 600, 600) end
    if opts.closed then closeReads(true) end
    WoW.dispatch("PLAYER_LOGIN")
    settle()
end

local function hasRow(id)
    if not T.ui:IsVisible() then return false end
    for _, r in ipairs(T.rows()) do
        if r._active and r._def and r._def.id == id then return true end
    end
    return false
end

-- One successful cast of the player's own on party1, as the client reports it.
local casts = 0
local function cast(key)
    casts = casts + 1
    local guid = "Pull-Cast-" .. casts
    WoW.dispatch("UNIT_SPELLCAST_SENT", "player", "Sten Thornbeard", guid, H.SPELL[key])
    WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", guid, H.SPELL[key])
end

local function fightEnds()
    WoW.inCombat = false
    WoW.dispatch("PLAYER_REGEN_ENABLED")
    settle()
end

for _, buff in ipairs({ { "amplify", "AMPLIFY" }, { "dampen", "DAMPEN" } }) do
    local id, key = buff[1], buff[2]
    local name = H.NAME[key]

    -- Nobody has it: hidden through the pull and after it.
    party()
    H.check(T.ui:IsVisible(), name .. ": the window is open, for Arcane Intellect")
    H.eq(hasRow(id), false, name .. ": nobody has it, no row")
    closeReads(true)
    T.UpdateUI()
    H.eq(hasRow(id), false, name .. ": the reads close before the lockdown, still no row")
    WoW.inCombat = true
    WoW.dispatch("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { 1 } })
    settle()
    fightEnds()
    H.eq(hasRow(id), false, name .. ": after the fight, reads still closed, still no row")
    -- The player's own cast is a reason for one.
    cast(key)
    settle()
    H.eq(hasRow(id), true, name .. ": the player's own cast gives it a row")
    -- And its estimate ends with no event at all.
    WoW.flushTimers(700)
    settle()
    H.eq(hasRow(id), false, name .. ": the estimate over, no row again")

    -- Somebody has it: shown through the pull.
    party({ aura = name })
    H.eq(hasRow(id), true, name .. ": a member has it, a row")
    closeReads(true)
    T.UpdateUI()
    H.eq(hasRow(id), true, name .. ": the reads close, the row stays")
    closeReads(false)
    WoW.ClearAuras("party1")
    T.UpdateUI()
    H.eq(hasRow(id), false, name .. ": readable again and gone, no row")

    -- A buff read as gone doesn't outlive a cast after it.
    closeReads(true)
    cast(key)
    settle()
    H.eq(hasRow(id), true, name .. ": cast again after a dispel, a row")

    -- Nothing read yet (a /reload in the fight): shown, as before.
    party({ closed = true })
    H.eq(hasRow(id), true, name .. ": never read, a row")

    -- Switched away and back in combat, with no rebuild in between: what was
    -- seen before it is forgotten.
    party()
    closeReads(true)
    WoW.inCombat = true
    Magely._testOptions.host.SetConfig(id .. "Mode", "always")
    Magely._testOptions.host.SetConfig(id .. "Mode", "detect")
    fightEnds()
    H.eq(hasRow(id), true, name .. ": the mode changed and back, the old answer is gone")

    -- A window closed for want of rows, with no aura event to reopen it.
    party({ alone = true })
    H.check(not T.ui:IsVisible(), name .. ": hidden with nobody buffed and Intellect untracked")
    closeReads(true)
    cast("INT_SINGLE")
    settle()
    H.check(not T.ui:IsVisible(), name .. ": another spell doesn't reopen it")
    cast(key)
    settle()
    H.eq(hasRow(id), true, name .. ": the player's own cast does")

    party({ alone = true })
    closeReads(true)
    WoW.inCombat = true
    cast(key)
    settle()
    H.check(not T.ui:IsVisible(), name .. ": cast in combat, it stays hidden")
    fightEnds()
    H.eq(hasRow(id), true, name .. ": and reopens when the fight ends")
    H.eq(#WoW.combatWrites, 0, name .. ": with no secure write in combat")

    -- Gained just before a pull, on a hidden window: the reads close before the
    -- rebuild that the aura's own event asked for (priestly #180).
    party({ alone = true })
    WoW.SetAura("party1", name, 600, 600)
    WoW.dispatch("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { 1 } })
    closeReads(true)
    settle()
    H.eq(hasRow(id), true, name .. ": gained just before the reads closed, a row")

    -- Gained while nothing can be read, and still unreadable after it: the first
    -- readable event brings the window back, on whichever member it is.
    for _, fighting in ipairs({ true, false }) do
        local when = name .. (fighting and ": gained in a fight" or ": gained out of combat, unreadable")
        party({ alone = true })
        closeReads(true)
        WoW.inCombat = fighting
        WoW.SetAura("party1", name, 600, 600)
        WoW.dispatch("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { 1 } })
        settle()
        if fighting then fightEnds() end
        H.check(not T.ui:IsVisible(), when .. ", hidden while nothing can be read")
        closeReads(false)
        WoW.dispatch("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 2 } })
        settle()
        H.eq(hasRow(id), true, when .. ", back at another member's event")
    end

    -- Unticked and ticked again: what was seen before it is forgotten.
    party()
    Magely._testOptions.host.SetConfig(key == "AMPLIFY" and "trackAmplify" or "trackDampen", false)
    settle()
    closeReads(true)
    Magely._testOptions.host.SetConfig(key == "AMPLIFY" and "trackAmplify" or "trackDampen", true)
    settle()
    H.eq(hasRow(id), true, name .. ": tracked again with nothing readable, no old answer")

    -- The player's close wins, in combat too.
    for _, fighting in ipairs({ false, true }) do
        party({ alone = true })
        MagelyDB.visible = false
        closeReads(true)
        WoW.inCombat = fighting
        cast(key)
        settle()
        fightEnds()
        H.check(not T.ui:IsVisible(), name .. ": a window the player closed stays closed")
    end
end

-- Refused reads on a hidden window rebuild nothing.
party({ alone = true })
closeReads(true)
local updates, realUpdate = 0, T.ui.Update
T.ui.Update = function(...) updates = updates + 1 return realUpdate(...) end
for i = 1, 5 do
    WoW.dispatch("UNIT_AURA", "party1", { updatedAuraInstanceIDs = { i } })
    settle()
end
T.ui.Update = nil
H.eq(updates, 0, "refused reads don't rebuild a hidden window")
H.check(not T.ui:IsVisible(), "and it stays hidden")
-- Readable again with nobody buffed: one rebuild settles it.
closeReads(false)
updates = 0
T.ui.Update = function(...) updates = updates + 1 return realUpdate(...) end
for i = 1, 5 do
    WoW.dispatch("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 10 + i } })
    settle()
end
T.ui.Update = nil
H.eq(updates, 1, "readable again, nobody has it: one rebuild, then none")
H.check(not T.ui:IsVisible(), "and the window stays hidden")

H.done("test_detect_pull")
