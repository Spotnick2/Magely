------------------------------------------------------------
-- test_low_level.lua - a low-level member gets the highest known rank that lands
-- on them (#126, LibGroupBuffs #169): the library's rule over the recipe's rank
-- lists, through Magely's own rows. After Buffy's test of the same name.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_low_level.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T = H.loadAddon()

-- Every form has its ranks, starting at the definition's own spell.
local WANT = { intellect = { 5, 1 }, amplify = { 4 }, dampen = { 5 } }
for _, def in ipairs(T.DEFS) do
    for i, form in ipairs({ { "snglRanks", def.snglID }, { "grpRanks", def.grpID } }) do
        local list, name = def[form[1]], def.id .. " " .. form[1]
        H.eq(list and #list, WANT[def.id][i], name .. ": how many")
        if list then H.eq(list[1][1], form[2], name .. ": starts at the definition's own spell") end
    end
end

local INT = T.DEFS[1]
local SINGLE, GROUP = H.NAME.INT_SINGLE, H.NAME.INT_GROUP

-- A Mage with these many Arcane Intellect ranks, and one party member missing it.
local function setup(ranks, level, group)
    WoW.reset()
    T.CloseUI(false)
    MagelyDB = nil
    Magely_EnsureDefaults()
    H.TeachSpells(group and { "INT_GROUP" } or {})
    for i = 1, ranks do WoW.Know(INT.snglRanks[i][1], SINGLE, "Rank " .. i) end
    WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "Low-P0", class = "MAGE", level = 60 })
    WoW.SetUnit("party1", { name = "Sten Thornbeard", guid = "Low-P1", class = "WARRIOR", level = level })
    WoW.groupMembers = 2
    WoW.range.player, WoW.range.party1 = true, true
    WoW.SetAura("player", SINGLE, 3600, 3000, INT.snglRanks[ranks][1])
    WoW.dispatch("PLAYER_LOGIN")
    WoW.flushTimers()
    SlashCmdList.MAGELY("show")
    WoW.flushTimers()
end
local function row()
    for _, r in ipairs(T.rows()) do if r._active and r._def == INT then return r end end
end
local function click(button)
    local r = row()
    r._scripts.PreClick(r, button, true)
    local n = button == "LeftButton" and "1" or "2"
    return r:GetAttribute("spell" .. n), r:GetAttribute("unit" .. n)
end

setup(5, 21)
local spell, unit = click("RightButton")
H.eq(unit, "party1", "right click: on the level 21")
H.eq(spell, 1461, "right click: Arcane Intellect rank 3")
setup(5, 60)
H.eq(click("RightButton"), SINGLE, "at 60: the highest rank, by name")

-- Arcane Brilliance, level 56, would buy nothing for them.
setup(5, 21, true)
spell, unit = click("LeftButton")
H.eq(spell, 1461, "left click, only a level 21 missing it: Arcane Intellect rank 3")
H.eq(unit, "party1", "on them")
WoW.range.party1 = false
H.eq(click("LeftButton"), GROUP, "with them out of range: Arcane Brilliance still, as the README says")
Magely_SetConfig("buffDuration", true)
H.eq(click("LeftButton"), nil, "and nothing with Skip on")
setup(5, 46, true)
H.eq(click("LeftButton"), GROUP, "at 46, high enough: Arcane Brilliance")

-- Too low for every rank known (Amplify Magic starts at level 18): said, and not
-- counted as missing.
setup(5, 5)
Magely_SetConfig("amplifyMode", "always")
WoW.Know(H.SPELL.AMPLIFY, H.NAME.AMPLIFY, "Rank 1")
WoW.SetAura("player", H.NAME.AMPLIFY, 600, 500, H.SPELL.AMPLIFY)
WoW.dispatch("SPELLS_CHANGED")
WoW.flushTimers()
local r
for _, each in ipairs(T.rows()) do
    if each._active and each._def.id == "amplify" then r = each end
end
H.check(not r.missCount:IsShown(), "too low for every rank: not in the count")
r._scripts.OnEnter(r)
local low
for _, pr in ipairs(T.popRows()) do
    if pr._active and pr._unit == "party1" then low = pr.timeTxt:GetText() end
end
H.eq(low, "LOW", "and LOW in the member list")

-- The help says the row's rule only where it applies.
local function help(ranks, group, mode)
    setup(ranks, 60, group)
    Magely_SetConfig("groupMode", mode)
    local from = #WoW.messages
    SlashCmdList.MAGELY("help")
    local text = table.concat(WoW.messages, " ", from + 1)
    return text:find("too low for Arcane Brilliance", 1, true) ~= nil, text:find("revived during the fight", 1, true) ~= nil
end
H.eq(help(5, true, "always"), true, "help: Arcane Intellect for those too low for Brilliance")
H.eq(help(5, true, "never"), false, "not under single buffs only")
H.eq(help(5, false, "always"), false, "nor without Arcane Brilliance")
H.eq(select(2, help(5, false, "always")), true, "help: a revived member comes first")

H.done("test_low_level")
