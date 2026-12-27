-- ============================================================================
-- Family/Mage.lua  -  the Mage recipe (docs/FAMILY.md; Magely #92, part 1).
--
-- Authored in Buffy, copied unchanged into Magely. A factory: every call
-- builds fresh definitions, defaults, spec state and instance rows for the host
-- that calls it, because LibGroupBuffs' engine writes into the definitions it
-- is given (names, hasSingle, hasGroup) when spells refresh.
--
-- The host passes:
--   host.Get(key)            a setting's current value
--   host.IsBuffEnabled(id)   whether a buff's row is turned on
--   host.API                 LibGroupBuffs' compat table (looked up at call time)
--   host.title               the product name the window title shows (optional)
-- When Amplify and Dampen show is F.ShowRule's (Family/Family.lua), over
-- C.modeKeys and C.instances. Saved data, its scope and every write stay the
-- host's.
-- ============================================================================

local _, ns = ...
local F = ns.family
-- A partial install without Family/Family.lua: register nothing, and let the
-- host report the missing recipe in its own words, without a Lua error here (#101).
if not F or type(F.recipes) ~= "table" then return end

-- What a Mage recommends per instance, keyed by Family/Instances.lua's key.
-- Read-only data, shared by every call; the rows built from it are not.
local RECOMMEND = {
    ["The Barrow Deeps"] = { amplify = false, dampen = true,
      tooltip = "10 player. NEW in Forever. Heavy magic damage on every encounter: Frost (Well of Sorrow, "
      .. "Chillhowl), Nature (Khalith the Dreadspinner), Arcane (Amethrax). Dampen helps." },
    ["Hyjal Summit"] = { amplify = false, dampen = true,
      tooltip = "20 player. NEW in Forever. Heavy magic damage on most encounters: Shadow (Kathris the "
      .. "Haunted), Arcane and Shadow (Anara Chillwind), Nature (The Wild King, Nythus the Dreambound, "
      .. "Ancient of Decay, Bandalar). Council of Thorns is mostly physical. Dampen helps. Note this is Forever's own raid, "
      .. "not the TBC one of the same name." },
    ["Onyxia's Lair"] = { amplify = false, dampen = true,
      tooltip = "40 player. Breath and Fireball: heavy Fire damage, so Dampen is commonly preferred." },

    ["Ragefire Chasm"] = { amplify = true, dampen = false,
      tooltip = "Levels 13-18. Mostly physical; Jergosh the Invoker casts Shadow Bolt. Amplify is usually "
      .. "safe." },
    ["The Hall of Thanes"] = { amplify = false, dampen = false,
      tooltip = "Levels 13-18. NEW in Forever. Encounters are not catalogued yet." },
    ["Ruins of Lordaeron"] = { amplify = false, dampen = false,
      tooltip = "Levels 15-20. NEW in Forever. Encounters are not catalogued yet." },
    ["Wailing Caverns"] = { amplify = false, dampen = true,
      tooltip = "Levels 15-25. Nature damage from the Druids of the Fang throughout; Dampen helps." },
    ["The Deadmines"] = { amplify = true, dampen = false,
      tooltip = "Levels 18-23. Primarily physical, with some Fire. Amplify is usually fine." },
    ["Shadowfang Keep"] = { amplify = true, dampen = false,
      tooltip = "Levels 22-30. Arugal and shadow casters, but usually fine for Amplify in level-appropriate "
      .. "groups." },
    ["The Stockade"] = { amplify = true, dampen = false,
      tooltip = "Levels 22-30. Primarily physical damage; Amplify is usually fine." },
    ["Excavation Site: Wetlands"] = { amplify = false, dampen = false,
      tooltip = "Levels 24-29. NEW in Forever. Encounters are not catalogued yet." },
    ["Blackfathom Deeps"] = { amplify = false, dampen = true,
      tooltip = "Levels 24-32. Nature and Frost casters, and Twilight Lord Kelris' Mind Blast; Dampen "
      .. "helps." },
    ["City of Dalaran"] = { amplify = false, dampen = false,
      tooltip = "Levels 28-33. NEW in Forever. Encounters are not catalogued yet." },
    ["Scarlet Monastery"] = { amplify = true, dampen = false,
      tooltip = "Levels 28-45, all four wings. The Armory and Cathedral are physical; the Graveyard has "
      .. "shadow casters. Amplify suits most runs." },
    ["Gnomeregan"] = { amplify = false, dampen = true,
      tooltip = "Levels 29-38. Nature, Fire and mechanical damage; Dampen is often worth it." },
    ["Razorfen Kraul"] = { amplify = false, dampen = true,
      tooltip = "Levels 30-40. Nature and poison casters throughout; Dampen helps." },
    ["The Drowned City"] = { amplify = false, dampen = false,
      tooltip = "Levels 35-40. NEW in Forever. Encounters are not catalogued yet." },
    ["Krol'Dok Stronghold"] = { amplify = false, dampen = false,
      tooltip = "Levels 40-45. NEW in Forever. Encounters are not catalogued yet." },
    ["Razorfen Downs"] = { amplify = true, dampen = false,
      tooltip = "Levels 40-50. Amplify is usually fine; Amnennar deals Shadow and Frost damage at the end." },
    ["Uldaman"] = { amplify = true, dampen = false,
      tooltip = "Levels 42-52. Primarily physical, with some Nature and Arcane. Amplify is usually fine." },
    ["Zul'Farrak"] = { amplify = false, dampen = true,
      tooltip = "Levels 44-54. Witch Doctor Zum'rah and Nature casters; Dampen helps." },
    ["Maraudon"] = { amplify = true, dampen = false,
      tooltip = "Levels 45-57, all entrances. Amplify is usually fine." },
    ["Alcaz Prison"] = { amplify = false, dampen = false,
      tooltip = "Levels 48-53. NEW in Forever. Encounters are not catalogued yet." },
    ["The Temple of Atal'Hakkar"] = { amplify = false, dampen = true,
      tooltip = "Levels 50-60. Magic damage spikes (Shade of Eranikus, Jammal'an); Dampen is favoured. "
      .. "Known to players as the Sunken Temple." },
    ["Blackrock Depths"] = { amplify = true, dampen = false,
      tooltip = "Levels 52-60. Situational; Amplify in the low-pressure sections." },
    ["Blackrock Spire"] = { amplify = true, dampen = false,
      tooltip = "Levels 55-60, Lower and Upper. Amplify is often acceptable." },
    ["Blackmaw Hold"] = { amplify = false, dampen = false,
      tooltip = "Levels 55-60. NEW in Forever. Encounters are not catalogued yet." },
    ["Dire Maul"] = { amplify = true, dampen = false,
      tooltip = "Levels 58-60, all wings. Amplify is often fine outside caster-heavy pulls." },
    ["Scholomance"] = { amplify = false, dampen = true,
      tooltip = "Levels 58-60. Caster-heavy pulls; Dampen recommended." },
    ["Stratholme"] = { amplify = false, dampen = true,
      tooltip = "Levels 58-60, both sides. Frequent magic damage favours Dampen." },
    ["Shaper's Terrace"] = { amplify = false, dampen = false,
      tooltip = "Levels 58-60. NEW in Forever. Encounters are not catalogued yet." },
}

F.recipes.MAGE = function(host)
    local API = host.API
    local C = {}
    local function KnowsSpell(...) return API.KnowsSpell(...) end
    local function ItemIcon(...) return API.ItemIcon(...) end
    -- snglRanks, grpRanks: each rank's { spell ID, level }, lowest first (SpellLevels, build
    -- 71619). LibGroupBuffs r54 casts the highest known rank that lands on a low-level member
    -- (LibGroupBuffs #169); an older one ignores them.
    local DEFS = {
        {
            id          = "intellect",
            snglID      = 1459,
            grpID       = 23028,
            sngl        = "Arcane Intellect",
            grp         = "Arcane Brilliance",
            fallbackIcon= "Interface\\Icons\\Spell_Holy_MagicalSentry",
            duration    = 3600,
            snglRanks   = { { 1459, 1 }, { 1460, 14 }, { 1461, 28 }, { 10156, 42 }, { 10157, 56 } },
            grpRanks    = { { 23028, 56 } },
        },
        {
            id          = "amplify",
            snglID      = 1008,
            sngl        = "Amplify Magic",
            fallbackIcon= "Interface\\Icons\\Spell_Holy_FlashHeal",
            duration    = 600,
            snglRanks   = { { 1008, 18 }, { 8455, 30 }, { 10169, 42 }, { 10170, 54 } },
        },
        {
            id          = "dampen",
            snglID      = 604,
            sngl        = "Dampen Magic",
            fallbackIcon= "Interface\\Icons\\Spell_Nature_AbolishMagic",
            duration    = 600,
            snglRanks   = { { 604, 12 }, { 8450, 24 }, { 8451, 36 }, { 10173, 48 }, { 10174, 60 } },
        },
    }
    local DEFAULTS = {
        trackIntellect  = true,
        trackAmplify    = true,
        trackDampen     = true,
        amplifyMode     = "detect",   -- "always" | "detect" | "instance"
        dampenMode      = "detect",   -- "always" | "detect" | "instance"
        showSolo        = false,
        trackPets       = true,
        frameAlpha      = 0.96,
        growDirection   = "down",
        popoverSide     = "auto",     -- "auto" | "left" | "right"
        lockFrame       = false,
        showClickHints  = true,
        showReagents    = true,
        autoBuyPowder   = false,
        powderTarget    = 80,
    }
    DEFAULTS.frameScale = 1
    C.defs, C.defaults = DEFS, DEFAULTS
    local MAGE_ICON = "Interface\\Icons\\ClassIcon_Mage"
    local INTELLECT = DEFS[1]
    local g_Spec, g_ReagentFree
    local RefreshDerived
    local SPECS = {
        { id = 12042, key = "ARCANE", icon = "Interface\\Icons\\Spell_Nature_StarFall",
          color = { 0.35, 0.62, 1.00 } },                                   -- Arcane Power
        { id = 11129, key = "FIRE",   icon = "Interface\\Icons\\Spell_Fire_FireBolt02",
          color = { 1.00, 0.43, 0.16 } },                                   -- Combustion
        { id = 11426, key = "FROST",  icon = "Interface\\Icons\\Spell_Frost_FrostBolt02",
          color = { 0.39, 0.90, 1.00 } },                                   -- Ice Barrier
    }
    local PLAIN_MAGE = { key = "MAGE", icon = MAGE_ICON, color = { 0.25, 0.78, 0.92 } }

    local function FindSpec()
        for _, s in ipairs(SPECS) do
            if KnowsSpell(s.id) then return s end
        end
        return PLAIN_MAGE
    end

    local function GetSpec() return g_Spec or PLAIN_MAGE end

    local BORDER = { 0.25, 0.78, 0.92, 0.85 }

    local function Hex(c)
        return string.format("%02x%02x%02x",
            math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
    end

    local function Appearance()
        local spec = GetSpec()
        local r, g, b = spec.color[1], spec.color[2], spec.color[3]
        return {
            icon       = spec.icon,
            -- The product name is the host's (Buffy, Magely); the spec colours it.
            title      = host.title and ("|cff" .. Hex(spec.color) .. host.title .. "|r") or nil,
            border     = BORDER,
            header     = { 0.03 + r * 0.20, 0.05 + g * 0.10, 0.10 + b * 0.08, 0.98 },
            headerLine = { r, g, b, 0.70 },
            footerLine = { r, g, b, 0.40 },
        }
    end

    local ARCANE_POWDER = 17020

    RefreshDerived = function()
        g_Spec = FindSpec()
        g_ReagentFree = F.ReagentFree(host)
    end

    local function FooterItems()
        local items = {}
        if not host.IsBuffEnabled("intellect") then return items end
        if INTELLECT.hasGroup then
            items[#items + 1] = {
                itemID = ARCANE_POWDER, icon = ItemIcon(ARCANE_POWDER), usedBy = INTELLECT.grp,
                color = function(count)
                    if count >= 50 then return 0.20, 1.00, 0.20 end
                    if count >= 25 then return 1.00, 0.88, 0.10 end
                    return 1.00, 0.22, 0.10
                end,
            }
        end
        return items
    end

    -- Forever refuses stat buffs on hunter and warlock pets (forever-bugs #27,
    -- closed as intended), so Intellect and Brilliance neither count nor target
    -- them. Amplify, Dampen and other pet types are unchanged (Magely #54).
    local function EligibleMembers(def, members)
        if def.id ~= "intellect" then return members end
        local out = {}
        for _, m in ipairs(members) do
            if m.class ~= "PET_HUNTER" and m.class ~= "PET_WARLOCK" then
                out[#out + 1] = m
            end
        end
        return out
    end

    C.membersFor = EligibleMembers
    C.appearance, C.footerItems, C.refresh = Appearance, FooterItems, RefreshDerived
    C.restock = {
        enabledKey = "autoBuyPowder", targetKey = "powderTarget",
        label = "Buy Arcane Powder at vendors", targetLabel = "Arcane Powder target",
        items = function()
            if host.IsBuffEnabled("intellect") and INTELLECT.hasGroup then return { ARCANE_POWDER } end
            return {}
        end,
        names = { [ARCANE_POWDER] = "Arcane Powder" },
    }
    -- The reagent a group cast spends, for a host's settings (Buffy's Casting & Reagents examples).
    C.groupReagent = function()
        return { name = C.restock.names[ARCANE_POWDER], icon = ItemIcon(ARCANE_POWDER) }
    end
    -- How many Arcane Powder are in the bags, for LibGroupBuffs' groupReagentCount (r52,
    -- Buffy #18): exactly 0 makes the left click cast the single. nil = unknown, or none is
    -- spent (Amplify and Dampen have no group form): no change. The library asks several times a
    -- rebuild, so the perk is read in C.refresh.
    C.groupReagentCount = function(def)
        if def.id ~= "intellect" or not def.hasGroup or g_ReagentFree then return nil end
        return API.CountItem(ARCANE_POWDER)
    end
    C.previewFooterItems = function()
        return { { itemID = ARCANE_POWDER, icon = ItemIcon(ARCANE_POWDER), usedBy = INTELLECT.grp } }
    end
    C.icon = MAGE_ICON
    C.enabledKeys = { intellect = "trackIntellect", amplify = "trackAmplify", dampen = "trackDampen" }
    C.modeKeys = { amplify = "amplifyMode", dampen = "dampenMode" }
    -- The buffs hunter and warlock pets never take (EligibleMembers), for the settings sheet.
    C.petFiltered = { intellect = true }
    C.reopenForAura = true
    -- One row per instance in Family/Instances.lua (Buffy #87): the registry holds
    -- identity (key, mapID, category), this file only the Mage's recommendation. A
    -- host seeds <def.id>Instances[entry.key] from entry.amplify / entry.dampen. A
    -- partial install without the registry gets an empty list here; the host
    -- reports the missing file in its own words.
    C.instances = {}
    local REGISTRY = F.instances
    if type(REGISTRY) == "table" then
        for _, inst in ipairs(REGISTRY) do
            local rec = RECOMMEND[inst.key]
            if rec then
                C.instances[#C.instances + 1] = { key = inst.key, label = inst.label, mapID = inst.mapID,
                    category = inst.category, amplify = rec.amplify, dampen = rec.dampen,
                    tooltip = rec.tooltip }
            end
        end
    end
    return C
end
