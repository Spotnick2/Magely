-- ============================================================================
-- MagelyFamily.lua  -  Magely's host for Buffy's Mage recipe (#92)
--
-- The files in Family/ are Buffy's, copied byte for byte at the commit
-- family.pin names (Buffy docs/FAMILY.md): never edit them here, re-export
-- instead. They own the Mage rules: the buffs, which pets Intellect skips, the
-- spec look, the Arcane Powder footer, the instance list with its advice, when
-- the Amplify and Dampen rows appear, and what an aura change means for the
-- window. Magely keeps its product: MagelyDB (per
-- character), every write to it, its defaults, its window, its words.
--
-- This file builds the host those rules read Magely through, and calls them
-- once. MagelyConfig.lua and Magely.lua find the result in the addon's private
-- table (ns.mage), never in a global, so Buffy's copy of the recipe and this
-- one never meet even when both addons are loaded.
-- ============================================================================

local _, ns = ...

-- MagelyCompat.lua has already said in chat why Magely cannot start if the
-- shared library is missing. Stop here, as the other files do.
if not Magely.API then return end

local function Tell(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff3fc7eb[Magely]|r " .. text) end
end

-- The recipe interface this file was written against. Family/Family.lua raises
-- its F.API only when that interface breaks; what is added without breaking it
-- is checked by name. Anything missing is a packaging fault, said once in
-- chat, and Magely does not start rather than run half a recipe. The instance
-- registry is checked too: without it the recipe's list is silently empty.
local FAMILY_API = 1
local F = ns.family
local function Missing()
    if type(F) ~= "table" then return "Family/Family.lua" end
    if F.API ~= FAMILY_API then
        return "recipe interface " .. FAMILY_API .. ", found " .. tostring(F.API)
    end
    for _, rule in ipairs({ "Mode", "ShowRule", "AuraAction", "CastAction", "PlanRestock", "ReagentFree" }) do
        if type(F[rule]) ~= "function" then return "Family/Family.lua's " .. rule end
    end
    if type(F.instances) ~= "table" then return "Family/Instances.lua" end
    if type(F.recipes) ~= "table" or type(F.recipes.MAGE) ~= "function" then return "Family/Mage.lua" end
    -- The settings pages' files (MagelyOptions.lua).
    for _, part in ipairs({ "Settings", "ClassSheet", "InstancePicker" }) do
        if type(F[part]) ~= "function" then return "Family/" .. part .. ".lua" end
    end
end
local missing = Missing()
if missing then
    Tell("|cffff6666Magely cannot start:|r its Mage rules are missing or from another version ("
        .. missing .. "). Reinstalling Magely should fix it.")
    return
end

-- What the rules read, looked up when they ask: MagelyConfig.lua and Magely.lua
-- load after this file, and Magely.lua makes the engine and the visibility
-- controller.
local host = {
    -- A setting as MagelyDB stores it, nil before the defaults exist: the rules
    -- apply their own fallbacks.
    Get = function(key)
        local db = MagelyDB
        if type(db) ~= "table" then return nil end
        return db[key]
    end,
    -- Guarded: if MagelyConfig.lua failed to load, every buff counts as on.
    IsBuffEnabled = function(id) return not Magely_IsBuffEnabled or Magely_IsBuffEnabled(id) end,
    -- LibGroupBuffs' compat table; the recipe looks its functions up at call
    -- time, so a newer library copy upgrades them.
    API = Magely.API,
    title = "Magely",       -- the recipe colours it by spec
    -- Through the engine, so a read joins whatever aura pass the window has
    -- open rather than walking everyone's auras a second time.
    ReadAura = function(unit, names) return Magely.engine:ReadAura(unit, names) end,
    WantsOpen = function() return Magely.visibility:WantsOpen() end,
    -- What detect mode reads instead of ReadAura: it knows the player's own cast
    -- while the game hides auras. A cast's estimate ends with no event, so the
    -- rule asks for a rebuild then (#126, Buffy #163).
    BuffRem = function(unit, def) return Magely.engine:BuffRem(unit, def) end,
    ScheduleRefresh = function() if Magely_ScheduleRefresh then Magely_ScheduleRefresh() end end,
    -- The rule says when (a dungeon or raid its list doesn't have, once a
    -- session, only while a "by instance" row is being decided), this how.
    -- The map ID is what the list matches on, so the report asks for both.
    UnknownInstance = function(name, mapID)
        Tell("does not recognise this instance: |cffffffff\"" .. tostring(name) .. "\"|r (map "
            .. tostring(mapID) .. ") - Amplify and Dampen Magic's \"by instance\" mode cannot work "
            .. "here. Please report that name and number so it can be added.")
    end,
}

local MAGE = F.recipes.MAGE(host)
ns.mage = MAGE
-- MagelyOptions.lua adds what only the settings pages use: the writes, with
-- what each does to the window, and the words.
ns.host = host

-- The shared rules over that recipe. One ShowRule for the session: it
-- remembers which unknown instances it has reported, and what detect mode last
-- saw while auras could be read. forgetDetected(key) hears every setting that
-- changes (MagelyConfig.lua): a buff's mode or its checkbox drops what was seen for it.
ns.isVisible, ns.forgetDetected = F.ShowRule(host, MAGE)
function ns.buffMode(def) return F.Mode(host, MAGE, def) end
function ns.auraAction(unit, visible, inCombat)
    return F.AuraAction(host, MAGE, unit, visible, inCombat)
end
function ns.castAction(unit, spellID, visible, inCombat)
    return F.CastAction(host, MAGE, unit, spellID, visible, inCombat)
end
