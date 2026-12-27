-- ============================================================================
-- MagelyConfig.lua  –  Magely's settings: defaults, saved data and every write
-- to it. The options pages are MagelyOptions.lua.
-- ============================================================================

local _, ns = ...
local API = Magely.API

-- MagelyCompat.lua has already said in chat why Magely cannot start if the
-- shared library is missing, and MagelyFamily.lua if its Mage rules are. Stop
-- here rather than building half an addon and failing further down, far from
-- the cause.
if not API or not ns.mage then return end

-- Buffy's Mage recipe, built for Magely by MagelyFamily.lua (#92): which
-- setting turns each buff on, which holds its mode, and the instance list.
local MAGE = ns.mage

-- ─── Default configuration ──────────────────────────────────────────────────

-- Magely's own list: the settings MagelyDB stores. The recipe has defaults for
-- more (Buffy's restock, grow direction, scale), which Magely does not seed;
-- tests/test_family.lua checks the shared values are equal. The last three are
-- the window's, not the recipe's: they say what a group's left click may cast
-- (#107), under the keys and defaults Buffy uses.
local DEFAULTS = {
    trackIntellect  = true,
    trackAmplify    = true,
    trackDampen     = true,
    amplifyMode     = "detect",   -- "always" | "detect" | "instance"
    dampenMode      = "detect",   -- "always" | "detect" | "instance"
    showSolo        = false,
    trackPets       = true,
    frameAlpha      = 0.96,
    popoverSide     = "auto",     -- "auto" | "left" | "right"
    lockFrame       = false,
    showClickHints  = true,
    buffDuration    = false,      -- true: the group buff only when someone needs it
    groupMode       = "always",   -- "always" | "min" | "never"
    groupMinCount   = 3,          -- 1-40, read in "min"
    autoBuyPowder   = false,      -- buy Arcane Powder at vendors (#57)
    powderTarget    = 80,         -- 1-200, up to this many in the bags
}

-- Deliberately NOT in DEFAULTS:
--   amplifyInstances, dampenInstances  -- [instance name] = bool, backfilled
--                                         from the recipe by EnsureDefaults
--   learnedDurations  -- [spellName] = seconds, scoped to the client's Interface
--   visible, pos      -- the window's own state, written by Magely.lua
--
-- And one that must NEVER be in DEFAULTS, or it stops working:
--   svLoadCheck       -- proof the client read the file; see the load check

-- ─── One write path for MagelyDB ─────────────────────────────────────────────
--
-- Through build 69977 nothing an addon wrote survived a real client restart -
-- account-wide and per-character SavedVariables, and CVars too (Priestly's
-- docs/FOREVER-PROBE.md section 11). 70009 fixed SavedVariables. Every
-- settings change still goes through one setter, so that whatever comes next -
-- a migration, a validation pass, the client breaking it again - lands in one
-- place instead of in each handler.
--
-- The setter and the check that notices the fix are shared by every addon on
-- LibGroupBuffs-1.0 (its Settings). Magely supplies what is its own: the saved
-- tables and how it speaks in chat.
--
-- The contract, enforced by a source scan in tests/test_config_seam.lua: no
-- file writes MagelyDB or MagelySVCheck directly except inside a
-- `config-owner` region - the code that creates the tables, seeds defaults
-- and keeps the learned-duration cache. Everything else calls the setter.

-- No addon records or announces the client build it was checked on (the root
-- CLAUDE.md's rule; #94). A new build with the same Interface is a diff checked
-- centrally, and the client itself flags an out-of-date Interface. Up to
-- v1.1.2 a development copy said once per new build that it differed from
-- MEASURED_ON_BUILD (70959 last) and remembered it as MagelySVCheck.seenBuild,
-- which Magely_EnsureDefaults now removes; LibGroupBuffs r40 retired the
-- library's half. docs/FOREVER-NOTES.md keeps each build's findings, dated.
--
-- There is no companion constant for the settings check. Magely used to pass
-- SV_BROKEN_ON_BUILD - 69977, the last build SavedVariables were measured
-- broken on - and the library trusted a returning marker on every build
-- except that one, so every relog on a build the constant did not name
-- announced a fix that had not happened. This addon, Priestly and Wildly all
-- shipped that when 69913 patched to 69977 without fixing loading.
--
-- As of LibGroupBuffs r14 the library reads the marker's OWN recorded build: a
-- build changes only when the client is patched, a patch requires a full exit,
-- so a marker returning under a different build cannot be the in-process cache
-- a relog hands back. 70009 fixed loading for real, and r14 reads that
-- correctly with nothing here to keep current. r15 (pinned) also honours the
-- "already told" latch r12 wrote, so a player r12 told is not told again at the
-- next patch (LibGroupBuffs #31).

-- config-owner: begin
-- The two saved tables, created on first use. MagelyDB holds the settings
-- (per character); MagelySVCheck is a small account-wide table declared only
-- so the load check can watch that scope too.
local function CharacterStore()
    if not MagelyDB then MagelyDB = {} end
    return MagelyDB
end

local function AccountCheckStore()
    if not MagelySVCheck then MagelySVCheck = {} end
    return MagelySVCheck
end
-- config-owner: end

-- Empty on purpose: the one place the SavedVariables fix, or a migration, will
-- land. The library looks it up at call time, so replacing it works.
function Magely_OnConfigChanged(key)
end

-- What the settings check says goes through Magely's one reporter
-- (MagelyCompat.lua); the kind this file owns is reworded here. Read by the
-- reporter when a message arrives.
Magely.reportFilters.settingsLoaded = function(text)
    return "|cff55ff55" .. text .. "|r"
end

-- owner and report are the instance's: GB.Settings fills them in.
local settings = Magely.GB.Settings({
    scopes = {
        { label = "per-character", get = CharacterStore },
        { label = "account-wide",  get = AccountCheckStore },
    },
    -- Looked up at call time, not captured: the hook is Magely's extension
    -- point, and whatever replaces it later (or a test) must be the one called.
    -- The shared rule hears of every key first, on its own line so replacing the
    -- hook can't lose it: a mode switched away and back in combat gets no
    -- rebuild in between to notice it, and a buff turned off isn't asked about,
    -- so its answer grows old (#126).
    onChanged = function(key)
        ns.forgetDetected(key)
        Magely_OnConfigChanged(key)
    end,
})

-- An unchanged value is not a change: the window sets `visible` on every
-- refresh, which would otherwise run the hook on the aura hot path. Tables
-- are always reported.
function Magely_SetConfig(key, value)
    settings:Set(key, value)
end

-- ─── Instances ──────────────────────────────────────────────────────────────
--
-- The list is the recipe's (MAGE.instances): Forever's 31 instances from
-- Family/Instances.lua, each with its `key`, map ID and category, and from
-- Family/Mage.lua the Mage's `amplify` and `dampen` defaults and the tooltip.
-- The key is the saved choice's name and the row's label, the same names
-- Magely has always saved; the map ID is what is matched, so an instance the
-- client names differently, or in another language, still finds its choice.
-- The defaults are advice, not measurement. A change to any of it is made in
-- Buffy.

-- Which saved map belongs to which buff.
local INSTANCE_MAPS = { amplify = "amplifyInstances", dampen = "dampenInstances" }

-- Whether Magely saves a setting, for the options pages: Buffy's shared sheet
-- leaves out a control whose key the addon does not store. Magely's own answer,
-- not a look in MagelyDB, where an old key could linger.
local STORED = {}
for key in pairs(DEFAULTS) do STORED[key] = true end
for _, key in pairs(INSTANCE_MAPS) do STORED[key] = true end
function ns.storesSetting(key) return STORED[key] == true end

-- "Buffy always" (the owner's rule, Buffy #130): while Buffy is loaded, Magely
-- buys nothing at vendors, even with Buffy's own restocking off, so two addons
-- never fill the same bags. Asked at each visit and by the options page: the
-- setting itself is kept for when Buffy isn't loaded. nil when the client can't
-- answer: the buyer needs a plain false, so not knowing never buys twice.
function ns.buffyLoaded()
    if not (C_AddOns and C_AddOns.IsAddOnLoaded) then return nil end
    local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, "Buffy")
    if ok and type(loaded) == "boolean" then return loaded end
    return nil
end

-- ─── Ensure defaults ────────────────────────────────────────────────────────

-- The client's Interface, GetBuildInfo()'s 4th value (16001 on 1.60.1), or
-- "?" when the client won't say. Resolved once per session (see
-- Magely_EnsureDefaults) so that learning a duration does not call
-- GetBuildInfo for every member of every group. As Wildly does (Wildly#80).
local g_Interface

local function ClientInterface()
    local ok, _, _, _, interface = pcall(GetBuildInfo)
    return ok and tonumber(interface) or "?"
end

-- Every key seeded or repaired here is reported through settings:Changed, the
-- same as a setter's write: Magely_OnConfigChanged is where the SavedVariables
-- fix or a migration lands, and a value it never heard about would never reach
-- a new store. Cheap, because the hook is.
-- config-owner: begin
function Magely_EnsureDefaults()
    local db = CharacterStore()
    -- The Interface can only change across a restart, which means a fresh
    -- login, which means this runs again. Re-resolving here is what keeps the
    -- cached value honest while keeping GetBuildInfo off the aura hot path.
    g_Interface = nil
    for k, v in pairs(DEFAULTS) do
        if db[k] == nil then
            db[k] = v
            settings:Changed(k)
        end
    end
    -- A mode this build does not know (a typo, or a later build's) would
    -- otherwise be read as the default by the getter but shown as nothing in
    -- the panel, where no radio would be checked.
    for _, def in ipairs(MAGE.defs) do
        local key, mode = MAGE.modeKeys[def.id], ns.buffMode(def)
        if key and db[key] ~= mode then
            db[key] = mode
            settings:Changed(key)
        end
    end

    -- The left-click settings, repaired to what they default to when they hold
    -- something no page can write: the window would read them one way and the
    -- page show another.
    local function Repair(key, good)
        if good then return end
        db[key] = DEFAULTS[key]
        settings:Changed(key)
    end
    local count = db.groupMinCount
    Repair("buffDuration", type(db.buffDuration) == "boolean")
    Repair("groupMode", db.groupMode == "always" or db.groupMode == "min" or db.groupMode == "never")
    Repair("groupMinCount", type(count) == "number" and count >= 1 and count <= 40
        and count == math.floor(count))
    -- Restocking spends gold: anything but a plain true is off.
    local target = db.powderTarget
    Repair("autoBuyPowder", type(db.autoBuyPowder) == "boolean")
    Repair("powderTarget", type(target) == "number" and target >= 1 and target <= 200
        and target == math.floor(target))

    -- Backfill instances the saved maps do not name yet. Deliberately NOT
    -- pruning names the list no longer has, as Priestly does not: an entry
    -- the list does not name is inert - nothing reads these maps except the
    -- visibility rule, which looks up the instance you are in - so pruning
    -- buys tidiness and costs a player's own choices for good.
    for id, key in pairs(INSTANCE_MAPS) do
        local saved = db[key]
        local touched = false
        if type(saved) ~= "table" then
            saved = {}
            db[key] = saved
            touched = true
        end
        for _, entry in ipairs(MAGE.instances) do
            if saved[entry.key] == nil then
                saved[entry.key] = entry[id]
                touched = true
            end
        end
        if touched then settings:Changed(key) end
    end

    -- The build a development copy last announced, up to v1.1.2 (#94). Nothing
    -- reads it now, and no addon keeps the build it ran on: removed once, as
    -- Buffy and Wildly do. Only an existing table is touched: a character that
    -- never had one gets none, and a holder that isn't a table (the library's
    -- load check skips those too) is left alone rather than indexed.
    if type(MagelySVCheck) == "table" and MagelySVCheck.seenBuild ~= nil then
        MagelySVCheck.seenBuild = nil
        settings:Changed("seenBuild")
    end
end
-- config-owner: end

-- ─── Learned buff durations ─────────────────────────────────────────────────
--
-- Forever's durations match neither TBC nor Vanilla, so the values in DEFS are
-- only seeds: whatever a live aura reports wins. Replacement goes in BOTH
-- directions - pinning "the longest we ever saw" would survive a duration nerf
-- and quietly mis-colour every bar. Keyed by spell name: Arcane Intellect and
-- Arcane Brilliance share a row and need not share a duration.
--
-- The whole table is discarded when the client's Interface changes, not its
-- build (owner, 2026-11-27; #92's acceptance list): durations don't change from
-- build to build, a build ships twice a week, and a duration that did change is
-- relearned from the next live aura anyway. Buffy (Buffy#72) and Wildly
-- (Wildly#80) key theirs the same way. A table from v1.1.2 or earlier carries
-- `build` and no `interface`, so it answers nothing and is replaced by the
-- first learn, once.

-- The store for THIS Interface, or nil. Reading never writes: the engine asks
-- on the aura hot path, and a stale table simply answers nothing until
-- something is learned.
local function DurationStore()
    if not MagelyDB then return nil end
    if not g_Interface then g_Interface = ClientInterface() end
    local store = MagelyDB.learnedDurations
    if type(store) == "table" and store.interface == g_Interface then return store end
    return nil
end

-- config-owner: begin
function Magely_LearnDuration(spellName, seconds)
    if not spellName or not seconds or seconds <= 0 then return end
    local db = CharacterStore()
    local store = DurationStore()
    -- Almost every call re-learns the value we already have; only write when it
    -- actually changed.
    if store and store[spellName] == seconds then return end
    if not store then
        -- First learn on this Interface: the only place the table is replaced.
        store = { interface = g_Interface }
        db.learnedDurations = store
    end
    store[spellName] = seconds
    -- One write, one report. It went through a local alias, which the source
    -- scan cannot see, so it reports by hand.
    settings:Changed("learnedDurations")
end
-- config-owner: end

function Magely_GetLearnedDuration(spellName)
    if not spellName then return nil end
    local store = DurationStore()
    return store and store[spellName] or nil
end

-- ─── The optional rows ──────────────────────────────────────────────────────
--
-- When Amplify and Dampen show is Family/Family.lua's rule (ns.isVisible, which
-- Magely.lua gives the engine). What is left here is what the panel needs.

-- "always" | "detect" | "instance" for one of the two optional buffs, nil
-- for a buff with no mode: the mode the rule itself follows.
function Magely_GetBuffMode(defId)
    for _, def in ipairs(MAGE.defs) do
        if def.id == defId then return ns.buffMode(def) end
    end
end

-- One instance's flag for one buff. `which` is "amplify" or "dampen".
function Magely_SetInstance(which, name, tracked)
    local key = INSTANCE_MAPS[which]
    if not key or not name then return end
    settings:SetIn(key, name, tracked and true or false)
end

-- ─── Accessors ──────────────────────────────────────────────────────────────

function Magely_TrackPets()
    return MagelyDB and MagelyDB.trackPets ~= false
end

function Magely_IsBuffEnabled(defId)
    if not MagelyDB then return true end
    local key = MAGE.enabledKeys[defId]
    return not key or MagelyDB[key] ~= false
end

function Magely_GetFrameAlpha()
    return MagelyDB and MagelyDB.frameAlpha or 0.96
end

-- True when the window must not be dragged. Checked in the drag handler
-- rather than by unregistering the drag, which keeps this clear of the secure
-- frame rules and safe to toggle in combat.
function Magely_FrameLocked()
    return MagelyDB and MagelyDB.lockFrame == true
end

-- Whether a row explains what its clicks will cast, on hover. Only an
-- explicit false turns them off.
function Magely_ShowClickHints()
    return not (MagelyDB and MagelyDB.showClickHints == false)
end

-- "auto" | "left" | "right". Auto means "wherever there is room", decided
-- fresh each time the popover opens.
function Magely_PopoverSide()
    return (MagelyDB and MagelyDB.popoverSide) or "auto"
end

function Magely_ShowSolo()
    return MagelyDB and MagelyDB.showSolo == true
end

-- PallyPower's "Buff Duration", its polarity and its default: false, a group
-- row's left click casts Arcane Brilliance at will; true, only when somebody
-- needs it (LibGroupBuffs r44).
function Magely_BuffDuration()
    return MagelyDB ~= nil and MagelyDB.buffDuration == true
end

-- When that click may spend a powder at all (LibGroupBuffs r45): nil whenever
-- it would, 0 never, N only when at least N members need it.
function Magely_GroupMin()
    local mode = MagelyDB and MagelyDB.groupMode
    if mode == "never" then return 0 end
    if mode == "min" then return MagelyDB.groupMinCount end
    return nil
end

-- ─── Has Blizzard fixed it? ──────────────────────────────────────────────────
--
-- The check lives in LibGroupBuffs-1.0's Settings. It keeps a `svLoadCheck`
-- marker in each scope - written every session, never in DEFAULTS - and says
-- so once when one comes back carrying a build OTHER than the one running,
-- which only a patched client can produce. There is no build check any more
-- (#94; LibGroupBuffs r40).

-- PLAYER_LOGIN fires on /reload too and cannot tell the two apart.
-- PLAYER_ENTERING_WORLD can: it carries (isInitialLogin, isReloadingUi). It
-- also fires on every zone change with both false, which the library ignores.
function Magely_HandleEnteringWorld(isInitialLogin, isReloadingUi)
    settings:HandleEnteringWorld(isInitialLogin, isReloadingUi)
end

-- ─── Events ─────────────────────────────────────────────────────────────────

-- Magely is class-specific. On anyone else it registers no options page,
-- creates no saved table and says nothing in chat: the build and settings
-- notices belong to an addon that is doing something on this character. The
-- accessors above all cope with MagelyDB being nil. Asked at the event, not at
-- file scope, where the class is not guaranteed to be known yet.
local function IsMage()
    local _, class = UnitClass("player")
    return class == "MAGE"
end

-- Zoning is where a row can appear by instance, so every zone change asks for a
-- rebuild, and the rule looks at where the player stands then. Through
-- Magely_ForceRebuild, not a refresh: a refresh does nothing for a window
-- that is not open, and a window that closed itself for want of rows has to
-- be able to come back when a zone gives it one. Magely.lua's ForceRebuild
-- never reopens a window the player closed.
--
-- The zone events are registered at a Mage's login, so another class isn't
-- called for them (#116). The login's own PLAYER_ENTERING_WORLD comes after
-- PLAYER_LOGIN, so it still arrives.
local cfgFrame = CreateFrame("Frame", "MagelyConfigEvents")
Magely.RegisterEvents(cfgFrame, "PLAYER_LOGIN")
cfgFrame:SetScript("OnEvent", function(self, event, isInitialLogin, isReloadingUi)
    if not IsMage() then return end
    if event == "PLAYER_LOGIN" then
        Magely.RegisterEvents(cfgFrame, "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA")
        Magely_EnsureDefaults()
        if ns.RegisterOptions then ns.RegisterOptions() end   -- MagelyOptions.lua
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        Magely_HandleEnteringWorld(isInitialLogin, isReloadingUi)
    end
    if Magely_ForceRebuild then Magely_ForceRebuild() end
end)

-- ─── Test seam ───────────────────────────────────────────────────────────────

Magely._testConfig = {
    DEFAULTS             = DEFAULTS,
    INSTANCE_MAPS        = INSTANCE_MAPS,
    DurationStore        = DurationStore,
    ClientInterface      = ClientInterface,
    IsMage               = IsMage,
    eventFrame           = function() return cfgFrame end,
}
