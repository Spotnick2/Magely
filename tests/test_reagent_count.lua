------------------------------------------------------------
-- test_reagent_count.lua - with no Arcane Powder left, the Intellect row's left
-- click casts Arcane Intellect (#124, LibGroupBuffs r52's groupReagentCount).
-- Through Magely's own rows and events; after Buffy's test of the same name.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_reagent_count.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T = H.loadAddon()

local POWDER = 17020
local SINGLE, GROUP = H.NAME.INT_SINGLE, H.NAME.INT_GROUP
local UNITS = { "player", "party1" }

local function bags(n)
    WoW.itemCounts[POWDER] = n
    WoW.dispatch("BAG_UPDATE", 0)
end

local function setup(known, powder, extra)
    WoW.reset()
    MagelyDB = nil
    Magely_EnsureDefaults()
    H.TeachSpells(known)
    if extra then WoW.Know(extra, "Reagent Economy") end
    WoW.itemCounts[POWDER] = powder
    WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = "MAGE" })
    WoW.SetUnit("party1", { name = "Sten Thornbeard", guid = "P1", class = "WARRIOR" })
    WoW.groupMembers = 2
    for _, unit in ipairs(UNITS) do WoW.range[unit] = true end
    WoW.dispatch("PLAYER_LOGIN")
    WoW.flushTimers()
    SlashCmdList.MAGELY("show")
end

local function row()
    for _, r in ipairs(T.rows()) do
        if r._active and r._def.id == "intellect" then return r end
    end
end
local function wired() return row():GetAttribute("spell1") end
local function click()
    local r = row()
    r._scripts.PreClick(r, "LeftButton", true)
    return r:GetAttribute("spell1")
end
local function hint()
    WoW.clearTooltip()
    local r = row()
    r._scripts.OnEnter(r)
    return WoW.tooltipText()
end

local BOTH = { "INT_SINGLE", "INT_GROUP" }

-- Spent, and bought again. No timer runs between the bags and the check: a pull
-- right after the last powder inherits what is wired then.
setup(BOTH, 1)
H.eq(wired(), GROUP, "one powder left: Arcane Brilliance")
H.check(not hint():find("No reagent", 1, true), "and the tooltip has nothing to explain")
bags(0)
H.eq(wired(), SINGLE, "none left: Arcane Intellect, in the same event")
H.eq(row():GetAttribute("unit1") ~= nil, true, "aimed at somebody")
H.check(hint():find("No reagent for " .. GROUP .. " in your bags.", 1, true), "and the tooltip says why: " .. hint())
bags(5)
H.eq(wired(), GROUP, "bought again: Arcane Brilliance")

-- Spent in combat: nothing can be rewired until it ends.
WoW.inCombat = true
bags(0)
H.eq(wired(), GROUP, "spent in combat: the button keeps its spell")
WoW.inCombat = false
WoW.dispatch("PLAYER_REGEN_ENABLED")
WoW.flushTimers()
H.eq(wired(), SINGLE, "after the fight: Arcane Intellect")

-- Pulled again inside the 0.2 s before the library's rebuild: no timer runs, so
-- the second fight inherits what the end of the first one wired.
local function fightThenPull(powder)
    WoW.inCombat = true
    bags(powder)
    WoW.inCombat = false
    WoW.dispatch("PLAYER_REGEN_ENABLED")
    WoW.inCombat = true
    return wired()
end
H.eq(fightThenPull(5), GROUP, "looted in a fight, then pulled again at once: Arcane Brilliance")
H.eq(fightThenPull(0), SINGLE, "spent in a fight, then pulled again at once: Arcane Intellect")
WoW.inCombat = false
WoW.dispatch("PLAYER_REGEN_ENABLED")
WoW.flushTimers()

-- Bought, or spent, while the window is closed.
SlashCmdList.MAGELY("hide")
bags(5)
SlashCmdList.MAGELY("show")
H.eq(wired(), GROUP, "bought while closed, then opened: Arcane Brilliance")
SlashCmdList.MAGELY("hide")
bags(0)
SlashCmdList.MAGELY("show")
H.eq(wired(), SINGLE, "spent while closed, then opened: Arcane Intellect")

-- The popover's left click follows the bags too.
local r = row()
r._scripts.OnEnter(r)
local pop = T.popRows()[1]
pop._scripts.PreClick(pop, "LeftButton", true)
H.eq(pop:GetAttribute("spell1"), SINGLE, "a member in the list, no powder: Arcane Intellect")
bags(5)
pop._scripts.PreClick(pop, "LeftButton", true)
H.eq(pop:GetAttribute("spell1"), GROUP, "with powder: Arcane Brilliance")

-- Skip on and nobody needing it: nothing with powder, Arcane Intellect without,
-- as the README, /magely help and the options page say.
setup(BOTH, 5)
Magely_SetConfig("buffDuration", true)
for _, unit in ipairs(UNITS) do WoW.SetAura(unit, GROUP, 3600, 3600) end
T.UpdateUI()
H.eq(click(), nil, "Skip, nobody needs it: nothing to cast")
bags(0)
H.eq(click(), SINGLE, "Skip, nobody needs it, no powder: Arcane Intellect")

-- "Single buffs only" wins, powder or not.
setup(BOTH, 5)
Magely_SetConfig("groupMode", "never")
T.UpdateUI()
H.eq(wired(), SINGLE, "single buffs only, with powder")
H.check(not hint():find("No reagent", 1, true), "for no lack of powder")
bags(0)
H.eq(wired(), SINGLE, "and without")

-- Nothing to swap in, and nothing spent.
setup({ "INT_GROUP" }, 0)
H.eq(wired(), GROUP, "Arcane Intellect not learned: Arcane Brilliance is all there is")
setup({ "INT_SINGLE" }, 0)
H.eq(wired(), SINGLE, "Arcane Brilliance not learned: Arcane Intellect")
H.check(not hint():find("No reagent", 1, true), "and no word about a reagent")
setup(BOTH, 0, 1225503)
H.eq(wired(), GROUP, "Reagent Economy: Arcane Brilliance needs no powder")

-- The recipe reads the perk on MAGE.refresh only, so each event that runs it has
-- to bring the click back, with no bag change to help.
for _, event in ipairs({ "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED" }) do
    setup(BOTH, 0)
    H.eq(wired(), SINGLE, event .. ": no powder, no perk yet")
    WoW.Know(1225503, "Reagent Economy")
    WoW.dispatch(event)
    WoW.flushTimers()
    H.eq(wired(), GROUP, event .. ": the perk just taken counts, without a reload")
end

-- /magely help says it where it applies.
local WHY = "with no Arcane Powder: Arcane Intellect, needed or not"
local function help(known, mode)
    setup(known, 5)
    Magely_SetConfig("groupMode", mode)
    local from = #WoW.messages
    SlashCmdList.MAGELY("help")
    return table.concat(WoW.messages, " ", from + 1):find(WHY, 1, true) ~= nil
end
H.eq(help(BOTH, "always"), true, "help says it")
H.eq(help(BOTH, "min"), true, "under a minimum too")
H.eq(help(BOTH, "never"), false, "not under single buffs only")
H.eq(help({ "INT_GROUP" }, "always"), false, "nor without Arcane Intellect")
H.eq(help({ "INT_SINGLE" }, "always"), false, "nor without Arcane Brilliance")

H.done("test_reagent_count")
