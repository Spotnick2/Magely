------------------------------------------------------------
-- family_parity.lua - one scripted session over existing MagelyDB fixtures,
-- written as text, for tests/test_family.lua (#92; Wildly's tests/family_parity.lua
-- is the model).
--
-- It uses only what Magely had before it adopted Buffy's recipe (the Magely_*
-- hooks, the events, and the _test seam's engine, RefreshSpellData,
-- FooterItems and Appearance), so the same session runs on the code before #92
-- and after it. test_family.lua holds the text it gave on 556a56c, the last
-- commit before #92, and checks the adopted code gives the same, byte for
-- byte: the same reads from the same saved data, and the same MagelyDB written
-- back. Saved data that comes out identical is what a rollback (reverting #92)
-- reads.
--
-- Every instance here goes by its key AND its map ID, so the old name match
-- and the new ID match see the same place. Where the two differ on purpose (the
-- five instances the client names differently) is test_family.lua's.
--
--   local run = dofile("tests/family_parity.lua")
--   local text = run(T, H)        -- T, H: the _test seam and the harness
------------------------------------------------------------

-- Every value in a stable order: keys sorted, numbers with %.17g.
local function serialize(v, indent)
    indent = indent or ""
    local t = type(v)
    if t == "table" then
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        if #keys == 0 then return "{}" end
        local out = { "{" }
        for _, k in ipairs(keys) do
            out[#out + 1] = indent .. "  " .. tostring(k) .. " = " .. serialize(v[k], indent .. "  ")
        end
        out[#out + 1] = indent .. "}"
        return table.concat(out, "\n")
    elseif t == "number" then
        return string.format("%.17g", v)
    elseif t == "string" then
        return string.format("%q", v)
    end
    return tostring(v)
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

-- The 31 instances, written out rather than read from the source under test.
local PLACES = {
    { "The Barrow Deeps", 3052, "raid" }, { "Hyjal Summit", 2981, "raid" },
    { "Onyxia's Lair", 249, "raid" }, { "Ragefire Chasm", 389 }, { "The Hall of Thanes", 3065 },
    { "Ruins of Lordaeron", 2999 }, { "Wailing Caverns", 43 }, { "The Deadmines", 36 },
    { "Shadowfang Keep", 33 }, { "The Stockade", 34 }, { "Excavation Site: Wetlands", 2998 },
    { "Blackfathom Deeps", 48 }, { "City of Dalaran", 2959 }, { "Scarlet Monastery", 189 },
    { "Gnomeregan", 90 }, { "Razorfen Kraul", 47 }, { "The Drowned City", 2970 },
    { "Krol'Dok Stronghold", 3039 }, { "Razorfen Downs", 129 }, { "Uldaman", 70 },
    { "Zul'Farrak", 209 }, { "Maraudon", 349 }, { "Alcaz Prison", 2994 },
    { "The Temple of Atal'Hakkar", 109 }, { "Blackrock Depths", 230 }, { "Blackrock Spire", 229 },
    { "Blackmaw Hold", 2974 }, { "Dire Maul", 429 }, { "Scholomance", 289 }, { "Stratholme", 329 },
    { "Shaper's Terrace", 3001 },
}

-- The fixtures: what a player's MagelyDB holds before the update.
local FIXTURES = {
    -- Shaped like a v1.1.2 character file: every default key, durations
    -- stamped with the build, the load check's marker. Values made up.
    { name = "v1.1.2 character", db = {
        trackIntellect = true, trackAmplify = true, trackDampen = true, amplifyMode = "detect",
        dampenMode = "detect", showSolo = true, trackPets = true, frameAlpha = 0.96,
        popoverSide = "auto", lockFrame = false, showClickHints = true, visible = true,
        amplifyInstances = { ["The Deadmines"] = true, ["Hyjal Summit"] = false },
        dampenInstances = { ["Scholomance"] = true, ["Hyjal Summit"] = false },
        learnedDurations = { build = "70959", ["Arcane Intellect"] = 3600.003 },
        svLoadCheck = { build = "70959", loads = true, stamp = "2026-11-19 12:35:44" },
    } },
    -- Every setting away from its default, a moved window, instance choices
    -- against the defaults, one the list doesn't name, v1.2.0's durations.
    { name = "changed settings", db = {
        trackIntellect = false, trackAmplify = true, trackDampen = true, amplifyMode = "instance",
        dampenMode = "instance", showSolo = false, trackPets = false, frameAlpha = 0.55,
        popoverSide = "left", lockFrame = true, showClickHints = false, visible = false,
        pos = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 412.5, y = -233 },
        amplifyInstances = { ["The Deadmines"] = false, ["Scholomance"] = true,
            ["An Instance From Some Other Build"] = true },
        dampenInstances = { ["Scholomance"] = false, ["Uldaman"] = true },
        learnedDurations = { interface = 16001, ["Arcane Intellect"] = 1800, ["Dampen Magic"] = 600 },
    } },
    -- Modes no release wrote, and a map that isn't a table: repaired at login.
    { name = "unknown modes", db = {
        amplifyMode = "boss", dampenMode = false, amplifyInstances = "broken", trackPets = true,
    } },
    -- Both rows off: no mode brings them back.
    { name = "optional buffs off", db = {
        trackAmplify = false, trackDampen = false, amplifyMode = "always", dampenMode = "instance",
    } },
    -- The first login: no MagelyDB at all.
    { name = "first login", db = nil },
}

-- What the window reads, for a party with a warrior, a hunter and a mage, each
-- of the last two with a pet.
local function party()
    WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = "MAGE" })
    WoW.SetUnit("party1", { name = "Sten Thornbeard", guid = "P1", class = "WARRIOR" })
    WoW.SetUnit("party2", { name = "Mirel Dawnsong", guid = "P2", class = "HUNTER" })
    WoW.SetUnit("partypet2", { name = "Wolf", guid = "PET2" })
    WoW.SetUnit("party3", { name = "Anso Vale", guid = "P3", class = "MAGE" })
    WoW.SetUnit("partypet3", { name = "Water Elemental", guid = "PET3" })
    WoW.groupMembers = 4
end

local function rows(T)
    local groups, ord = T.engine:GatherGroups()
    local out = {}
    for _, d in ipairs(T.engine:ActiveDefs(groups, ord)) do out[#out + 1] = d.id end
    return table.concat(out, ",")
end

local function covers(T)
    local groups, ord = T.engine:GatherGroups()
    local out = {}
    for _, d in ipairs(T.DEFS) do
        local units = {}
        for _, g in ipairs(ord) do
            for _, m in ipairs(T.engine.membersFor(d, groups[g])) do units[#units + 1] = m.unit end
        end
        table.sort(units)
        out[d.id] = table.concat(units, ",")
    end
    return out
end

-- As the client does it: the place changes, then the zone event says so.
local function goTo(name, mapID, kind)
    WoW.instanceName, WoW.instanceMapID, WoW.instanceType = name, mapID, kind
    WoW.dispatch("ZONE_CHANGED_NEW_AREA")
end

local function everywhere(T)
    local out = {}
    goTo("Eastern Kingdoms", 0, "none")
    out["(outdoors)"] = rows(T)
    for _, place in ipairs(PLACES) do
        goTo(place[1], place[2], place[3] or "party")
        out[place[1]] = rows(T)
    end
    goTo("Warsong Gulch", 2106, "pvp")
    out["(battleground)"] = rows(T)
    goTo("Eastern Kingdoms", 0, "none")
    return out
end

local function reads(T)
    local footer = {}
    for _, item in ipairs(T.FooterItems()) do
        footer[#footer + 1] = tostring(item.itemID) .. " " .. tostring(item.usedBy)
    end
    return {
        amplifyMode  = Magely_GetBuffMode("amplify"),
        dampenMode   = Magely_GetBuffMode("dampen"),
        intellectMode = tostring(Magely_GetBuffMode("intellect")),
        intellectOn  = Magely_IsBuffEnabled("intellect"),
        amplifyOn    = Magely_IsBuffEnabled("amplify"),
        dampenOn     = Magely_IsBuffEnabled("dampen"),
        trackPets    = Magely_TrackPets(),
        showSolo     = Magely_ShowSolo(),
        alpha        = Magely_GetFrameAlpha(),
        locked       = Magely_FrameLocked(),
        clickHints   = Magely_ShowClickHints(),
        popoverSide  = Magely_PopoverSide(),
        covers       = covers(T),
        footer       = table.concat(footer, ","),
        look         = T.Appearance(),
        intellectDuration = tostring(Magely_GetLearnedDuration("Arcane Intellect")),
    }
end

-- Detect mode, buff by buff and with the reads refused.
local function detected(T)
    local out = { nobody = rows(T) }
    WoW.SetAura("party1", "Amplify Magic", 600, 400)
    out.amplify = rows(T)
    WoW.SetAura("partypet2", "Dampen Magic", 600, 400)
    out.both = rows(T)
    WoW.ClearAuras("party1")
    WoW.ClearAuras("partypet2")
    return out
end

-- Settings added since the record (#107). The session leaves them out of what it
-- writes down, so the record still says what it did on 556a56c: everything that
-- was there then reads and saves the same. test_config.lua tests these.
local ADDED = { buffDuration = true, groupMode = true, groupMinCount = true,
    autoBuyPowder = true, powderTarget = true }

return function(T, H)
    local out = {}
    for _, fixture in ipairs(FIXTURES) do
        WoW.reset()
        MagelyDB = copy(fixture.db)
        MagelySVCheck = nil
        local reported = {}
        local realHook = Magely_OnConfigChanged
        Magely_OnConfigChanged = function(key)
            if not ADDED[key] then reported[#reported + 1] = key end
        end

        Magely_EnsureDefaults()
        H.TeachSpells({ "INT_SINGLE", "INT_GROUP", "AMPLIFY", "DAMPEN" })
        WoW.Know(11129, "Combustion")
        T.RefreshSpellData()
        party()
        table.sort(reported)
        local atLogin = { reported = table.concat(reported, ","), reads = reads(T),
            detected = detected(T), places = everywhere(T) }

        -- A session: both buffs go by instance, two choices change, Intellect
        -- is tracked again, and a cast teaches its duration.
        Magely_SetConfig("trackIntellect", true)
        Magely_SetConfig("amplifyMode", "instance")
        Magely_SetConfig("dampenMode", "instance")
        Magely_SetInstance("amplify", "Stratholme", true)
        Magely_SetInstance("dampen", "Stratholme", false)
        Magely_LearnDuration("Arcane Intellect", 2400)
        local byInstance = { reads = reads(T), places = everywhere(T) }
        Magely_SetConfig("amplifyMode", "always")
        Magely_SetConfig("dampenMode", "detect")
        local mixed = { reads = reads(T), detected = detected(T) }

        Magely_OnConfigChanged = realHook
        local saved = copy(MagelyDB)
        for key in pairs(ADDED) do saved[key] = nil end
        out[#out + 1] = "== " .. fixture.name .. "\n" .. serialize({
            atLogin = atLogin, byInstance = byInstance, mixed = mixed, saved = saved,
        })
    end
    WoW.reset()
    return table.concat(out, "\n") .. "\n"
end
