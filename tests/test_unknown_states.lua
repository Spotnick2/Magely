-- Unknown range and localized buff state: distinguish the two '?' indicators without claiming a live BG repro.
dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T = H.loadAddon()

for _, locale in ipairs({ "enUS", "deDE" }) do
    for _, instanceType in ipairs({ "none", "pvp" }) do
        WoW.reset()
        MagelyDB = nil
        Magely_EnsureDefaults()
        WoW.locale = locale
        WoW.instanceType = instanceType
        WoW.instanceName = instanceType == "pvp" and "Warsong Gulch" or "Elwynn Forest"
        local single = locale == "deDE" and "Arkane Intelligenz" or "Arcane Intellect"
        local prayer = locale == "deDE" and "Arkane Brillanz" or "Arcane Brilliance"
        WoW.Know(1459, single)
        WoW.DefineSpell(23028, prayer) -- known by the client, not learned by this caster
        T.RefreshSpellData()
        WoW.groupMembers = 2
        WoW.SetUnit("player", { name = "Priest", guid = "P", class = "MAGE" })
        WoW.SetUnit("party1", { name = "Friend", guid = "F", class = "WARRIOR" })
        WoW.SetAura("party1", prayer, 3600, 3000)
        WoW.range.party1 = true
        T.UpdateUI()
        local row
        for _, r in ipairs(T.rows()) do
            if r._active and r._def.id == "intellect" then row = r; break end
        end
        H.check(row ~= nil, "Arcane Intellect row exists in " .. locale .. "/" .. instanceType)
        T.UpdatePopover(row, row._members, row._def)
        local pop
        for _, pr in ipairs(T.popRows()) do
            if pr._active and pr._unit == "party1" then pop = pr; break end
        end
        H.check(pop ~= nil, "friend appears in popover")
        H.eq(pop:GetAttribute("spell1"), single, "secure click uses resolved localized name")
        H.eq(select(3, T.engine:BuffRem("party1", row._def)), T.states.HAS,
            "localized unlearned group buff aura is recognized")
        H.eq(pop.rangeTxt:GetText(), "R", "localized spell range resolves")
        H.check(pop.timeTxt:GetText() ~= "?" and pop.timeTxt:GetText() ~= "MISS",
            "readable localized aura produces a timer")

        WoW.range.party1 = nil
        T.ui:ApplyPopRowVisuals(pop)
        H.eq(pop.rangeTxt:GetText(), "?", "unknown range has its own indicator")
        H.check(pop.timeTxt:GetText() ~= "?", "unknown range does not hide a readable buff")

        -- Model blocked reads separately from locale and instance type. These
        -- flags simulate a possible client response, not measured BG policy.
        WoW.range.party1 = true
        WoW.secret = true
        WoW.auraReadsThrow = true
        T.ui:ApplyPopRowVisuals(pop)
        H.check(pop.timeTxt:GetText() ~= "?", "cached localized buff survives blocked reads")
        WoW.units.party1.guid = "NEW-FRIEND-" .. locale .. "-" .. instanceType
        T.ui:ApplyPopRowVisuals(pop)
        H.eq(pop.timeTxt:GetText(), "?", "new member with blocked reads has no cached state")
        H.eq(pop.rangeTxt:GetText(), "R", "blocked aura does not imply unknown range")
        WoW.secret = false
        WoW.auraReadsThrow = false
        T.ui:ApplyPopRowVisuals(pop)
        H.check(pop.timeTxt:GetText() ~= "?" and pop.timeTxt:GetText() ~= "MISS",
            "live localized aura recovers when reads resume")
    end
end

-- A failed lookup retains a previously resolved name, then recovers by ID.
local def = T.DEFS[1]
local single, group = def.sngl, def.grp
local spellName = Magely.API.SpellName
Magely.API.SpellName = function(id)
    if id == def.snglID or id == def.grpID then return nil end
    return spellName(id)
end
T.RefreshSpellData()
Magely.API.SpellName = spellName
H.eq(def.sngl, single, "localized single name survives lookup failure")
H.eq(def.grp, group, "localized group name survives lookup failure")
H.eq(def.snglFrom, "remembered", "lookup failure has remembered provenance")
T.RefreshSpellData()
H.eq(def.snglFrom, "resolved", "single lookup recovers")
H.eq(def.grpFrom, "resolved", "unlearned group lookup recovers")
WoW.dispatch("PLAYER_LOGIN")
SlashCmdList.MAGELY("help")
local help = table.concat(WoW.messages, " ")
H.check(help:find("? beside the class icon = spell range unknown", 1, true), "help distinguishes range")
H.check(help:find("? instead of a timer = can't be read now: no reading yet, and you haven't cast it on them", 1, true),
    "help distinguishes aura state")
H.check(help:find("Grey timer = can't be read now: estimated from your own cast", 1, true), "and names the grey timer")
H.check(not help:find("you cast it since", 1, true), "no longer a ? after your own cast (#122)")

-- The player's own cast while auras can't be read (LibGroupBuffs r51, #122): a
-- grey time counted from it, through the events Magely forwards.
WoW.reset()
MagelyDB = nil
Magely_EnsureDefaults()
H.TeachSpells({ "INT_SINGLE" })
T.RefreshSpellData()
WoW.groupMembers = 3
WoW.SetUnit("player", { name = "Mage", guid = "P0", class = "MAGE" })
WoW.SetUnit("party1", { name = "Warrior", guid = "P1", class = "WARRIOR" })
WoW.SetUnit("party2", { name = "Priest", guid = "P2", class = "PRIEST" })
WoW.dispatch("PLAYER_LOGIN")
T.UpdateUI()                                -- both read as missing it
WoW.SetUnit("party2", { name = "Newcomer", guid = "P3", class = "PRIEST" })
WoW.secret, WoW.auraReadsThrow = true, true
local row
for _, r in ipairs(T.rows()) do
    if r._active and r._def.id == "intellect" then row = r end
end
T.UpdatePopover(row, row._members, row._def)
local function shown(unit)
    for _, pr in ipairs(T.popRows()) do
        if pr._active and pr._unit == unit then
            T.ui:ApplyPopRowVisuals(pr)
            return pr.timeTxt:GetText(), { pr.timeTxt:GetTextColor() }
        end
    end
end
local UI = LibStub("LibGroupBuffs-1.0").UI
local function is(colour, name)
    local want = UI.STATE_COLOUR[name]
    return want ~= nil and math.abs(colour[1] - want[1]) + math.abs(colour[2] - want[2])
        + math.abs(colour[3] - want[3]) < 1e-6
end
local text, colour = shown("party1")
H.eq(text, "MISS", "missing at the last reading: MISS")
H.check(is(colour, "REMEMBERED"), "muted")
H.eq(shown("party2"), "?", "never read and not cast on: ?")
for i, name in ipairs({ "Warrior", "Newcomer" }) do
    WoW.dispatch("UNIT_SPELLCAST_SENT", "player", name, "Cast-" .. i, H.SPELL.INT_SINGLE)
    WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. i, H.SPELL.INT_SINGLE)
end
for unit, was in pairs({ party1 = "missing before", party2 = "never read" }) do
    text, colour = shown(unit)
    H.eq(text, UI.FmtTime(row._def.duration), was .. ", then cast on: the time the cast would last")
    H.check(is(colour, "ESTIMATED"), "in grey (" .. unit .. ")")
end
WoW.secret, WoW.auraReadsThrow = false, false
WoW.SetAura("party1", H.NAME.INT_SINGLE, 3600, 1200, H.SPELL.INT_SINGLE)
text, colour = shown("party1")
H.eq(text, UI.FmtTime(1200), "the first real reading replaces the estimate")
H.check(not is(colour, "ESTIMATED"), "and it isn't grey any more")

-- Who a single-buff row click goes to out of combat when nobody was ever read
-- (in combat the target stays as wired before the fight; LibGroupBuffs
-- r52, #163): everyone still on ? first, then whoever was buffed longest ago.
-- r51 stayed on the member just buffed.
local NAMES = { player = "Mage", party1 = "Warrior", party2 = "Priest" }
local runs = 0
local function aims(firstOn, clicks, button, known)
    runs = runs + 1                         -- new GUIDs: estimates outlive WoW.reset
    WoW.reset()
    MagelyDB = nil
    Magely_EnsureDefaults()
    H.TeachSpells(known)
    T.RefreshSpellData()
    WoW.groupMembers = 3
    for unit, name in pairs(NAMES) do
        WoW.SetUnit(unit, { name = name, guid = unit .. "-unread-" .. runs, class = name:upper() })
        WoW.range[unit] = true
    end
    WoW.secret, WoW.auraReadsThrow = true, true
    WoW.dispatch("PLAYER_LOGIN")
    T.UpdateUI()
    local n = 0
    local function cast(unit)
        n = n + 1
        local id = "Unread-" .. runs .. "-" .. n
        WoW.dispatch("UNIT_SPELLCAST_SENT", "player", NAMES[unit], id, H.SPELL.INT_SINGLE)
        WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", id, H.SPELL.INT_SINGLE)
        WoW.now = WoW.now + 10
    end
    if firstOn then cast(firstOn) end
    local seen = {}
    for _ = 1, clicks do
        T.UpdateUI()
        local r
        for _, x in ipairs(T.rows()) do
            if x._active and x._def.id == "intellect" then r = x end
        end
        r._scripts.PreClick(r, button, true)
        local n2 = button == "RightButton" and "2" or "1"
        H.eq(r:GetAttribute("spell" .. n2), H.NAME.INT_SINGLE, "the click casts the single buff")
        local unit = r:GetAttribute("unit" .. n2)
        seen[#seen + 1] = unit
        cast(unit)
    end
    return table.concat(seen, " ")
end
for _, form in ipairs({ { "LeftButton", { "INT_SINGLE" } }, { "RightButton", { "INT_SINGLE", "INT_GROUP" } } }) do
    local button, known = form[1], form[2]
    H.eq(aims(nil, 4, button, known), "player party1 party2 player", button .. ": every unread member, then the oldest cast")
    H.eq(aims("party1", 3, button, known), "player party2 party1", button .. ": after a cast on party1, the others first")
    H.eq(aims("party2", 3, button, known), "player party1 party2", button .. ": after a cast on party2, the others first")
end

-- A single buff cast on a pet gives no estimate: a pet's name isn't unique, so
-- the library can't tell which one it went to. Arcane Brilliance names nobody
-- and credits everyone listed, pets included. README and /magely help say so.
WoW.reset()
MagelyDB = nil
Magely_EnsureDefaults()
MagelyDB.amplifyMode = "always"
H.TeachSpells({ "INT_SINGLE", "INT_GROUP", "AMPLIFY" })
T.RefreshSpellData()
WoW.groupMembers = 2
WoW.SetUnit("player", { name = "Mage", guid = "PET-P0", class = "MAGE" })
WoW.SetUnit("party1", { name = "Friend", guid = "PET-P1", class = "MAGE" })  -- a hunter's pet is never listed for Intellect
WoW.SetUnit("partypet1", { name = "Wolf", guid = "Pet-W1", class = "WARRIOR" })
WoW.secret, WoW.auraReadsThrow = true, true
WoW.dispatch("PLAYER_LOGIN")
T.UpdateUI()
local amplify
for _, d in ipairs(T.DEFS) do if d.id == "amplify" then amplify = d end end
for i, name in ipairs({ "Friend", "Wolf" }) do
    WoW.dispatch("UNIT_SPELLCAST_SENT", "player", name, "Pet-" .. i, H.SPELL.AMPLIFY)
    WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", "Pet-" .. i, H.SPELL.AMPLIFY)
end
H.check(T.engine:BuffRem("party1", amplify) > 0, "a player gets an estimate from your cast")
H.eq(T.engine:BuffRem("partypet1", amplify), 0, "a pet doesn't")
WoW.dispatch("UNIT_SPELLCAST_SENT", "player", "Wolf", "Pet-3", H.SPELL.INT_SINGLE)
WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", "Pet-3", H.SPELL.INT_SINGLE)
H.eq(T.engine:BuffRem("partypet1", T.DEFS[1]), 0, "nor from Arcane Intellect")
WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", "Pet-4", H.SPELL.INT_GROUP)
H.check(T.engine:BuffRem("partypet1", T.DEFS[1]) > 0, "but Arcane Brilliance gives the pet one")
H.done("test_unknown_states")
