------------------------------------------------------------
-- test_config_seam.lua - one write path for MagelyDB, the check that watches
-- for the client being fixed, and no notice about the client's build (#94).
--
-- Nothing an addon wrote survived a real restart through build 69977; 70009
-- fixed it. Every settings change still goes through Magely_SetConfig, so a
-- migration - or the next time the client breaks it - lands in one place.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_config_seam.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local _, TC = H.loadAddon()

-- Up to v1.1.2 a build notice spoke in a development copy only. There is none
-- now, in any copy: the checks below run as `dev`, what Tools/deploy.ps1
-- writes, and the last section also runs an unpackaged checkout and a release.
local releaseMetadata = C_AddOns.GetAddOnMetadata
local function runAsVersion(version)
    C_AddOns.GetAddOnMetadata = function(_, key)
        if key == "Version" then return version end
        return nil
    end
end
runAsVersion("dev")

local BROKEN = "69977"   -- a test fixture: "a build older than the one running"
local FIXED = "70123"    -- any build other than the one above

-- No build constant (#94): no addon records the build it was checked on.
H.eq(TC.MEASURED_ON_BUILD, nil, "Magely exports no MEASURED_ON_BUILD")
-- There is no settings-check constant either since LibGroupBuffs r14: the library decides
-- whether settings came back from the marker's own recorded build, so no host
-- build number is left to go stale - or to be bumped into announcing a fix
-- that never happened, which is what it used to do.
H.eq(TC.SV_BROKEN_ON_BUILD, nil,
    "and no build constant for the settings check, which r14 decides itself")
-- The seam only shows what Magely exports; the constant could come back into
-- the Settings.New spec without being exported, and the library would accept
-- it in silence. So the source is read too: neither field is passed at all.
do
    local src = H.readFile("MagelyConfig.lua") or ""
    local code = {}
    for line in (src .. "\n"):gmatch("([^\n]*)\n") do code[#code + 1] = (line:gsub("%-%-.*$", "")) end
    code = table.concat(code, "\n")
    H.check(not code:find("svBrokenOnBuild", 1, true) and not code:find("svBrokenSince", 1, true),
        "MagelyConfig.lua passes no svBrokenOnBuild / svBrokenSince to the library")
    H.check(not code:find("SV_BROKEN_ON_BUILD", 1, true), "and defines no SV_BROKEN_ON_BUILD")
    H.check(not code:find("measuredOnBuild", 1, true) and not code:find("MEASURED_ON_BUILD", 1, true),
        "nor measuredOnBuild / MEASURED_ON_BUILD, which LibGroupBuffs r40 retired")
end

------------------------------------------------------------
-- The setters
------------------------------------------------------------

WoW.reset()
MagelyDB = nil
Magely_EnsureDefaults()

local changed = {}
local realHook = Magely_OnConfigChanged
Magely_OnConfigChanged = function(key) changed[#changed + 1] = key end

Magely_SetConfig("frameAlpha", 0.5)
H.eq(MagelyDB.frameAlpha, 0.5, "SetConfig assigns")
H.eq(changed[#changed], "frameAlpha", "and reports the key")

-- Set first, so clearing it is an actual change the test can see fail.
Magely_SetConfig("pos", { point = "RIGHT", x = 1, y = 2 })
H.check(MagelyDB.pos ~= nil, "a position is stored")
Magely_SetConfig("pos", nil)
H.eq(MagelyDB.pos, nil, "SetConfig can clear a key that was set")
H.eq(changed[#changed], "pos", "and reports the clear")

-- An unchanged value is not a change. The window sets `visible` on every
-- refresh; without this the hook runs on the aura hot path.
local count = #changed
Magely_SetConfig("frameAlpha", 0.5)
H.eq(#changed, count, "setting the same value again does not report")

-- The learned-duration cache, keyed by the client's Interface (Buffy's step 2
-- on #92, as Wildly#80). Reading never writes - the engine asks on the aura hot
-- path - so a table that isn't this Interface's answers nothing and stays as
-- it is until something is learned. Then it is replaced once, and that one
-- write is reported once.
local INTERFACE = select(4, GetBuildInfo())
H.eq(TC.ClientInterface(), INTERFACE, "the cache is keyed by GetBuildInfo's 4th value, the Interface")

-- A table from v1.1.2 or earlier is keyed by build, with no Interface: it is
-- relearned once, whatever build it names.
local stale = { build = WoW.build, ["Arcane Intellect"] = 1800 }
MagelyDB.learnedDurations = stale
count = #changed
H.eq(Magely_GetLearnedDuration("Arcane Intellect"), nil,
    "a build-keyed table from v1.1.2 is not used, even for the running build")
H.eq(#changed, count, "and reading it reports nothing")
H.check(MagelyDB.learnedDurations == stale, "and writes nothing")
Magely_LearnDuration("Arcane Intellect", 1200)
H.check(MagelyDB.learnedDurations ~= stale, "the first learn replaces the table")
H.eq(MagelyDB.learnedDurations.interface, INTERFACE, "with one keyed by the Interface")
H.eq(MagelyDB.learnedDurations.build, nil, "and no build in it")
H.eq(#changed, count + 1, "reported exactly once for the replacement and the value together")
H.eq(changed[#changed], "learnedDurations", "under the table's key")
count = #changed
Magely_LearnDuration("Arcane Intellect", 1200)
H.eq(#changed, count, "re-learning the same value is not a change")
Magely_LearnDuration("Arcane Intellect", 900)
H.eq(#changed, count + 1, "a new value is")

-- A new build on the same Interface keeps what was learned: a build ships
-- twice a week. A new Interface discards it.
local learned = MagelyDB.learnedDurations
local realGetBuildInfo = GetBuildInfo
local function runOn(build, interface)
    GetBuildInfo = function() return "1.60.1", build, "Dec  1 2026", interface end
    Magely_EnsureDefaults()   -- a new session: the Interface is read again
end
runOn("71309", INTERFACE)
H.eq(Magely_GetLearnedDuration("Arcane Intellect"), 900, "a new build on the same Interface keeps it")
H.check(MagelyDB.learnedDurations == learned, "the same table, untouched")
runOn("71309", INTERFACE + 1)
H.eq(Magely_GetLearnedDuration("Arcane Intellect"), nil, "a new Interface doesn't use it")
H.check(MagelyDB.learnedDurations == learned, "and reading it still writes nothing")
Magely_LearnDuration("Arcane Brilliance", 3600)
H.eq(MagelyDB.learnedDurations.interface, INTERFACE + 1, "the first learn there starts the new Interface's table")
H.eq(MagelyDB.learnedDurations["Arcane Intellect"], nil, "without the old Interface's durations")
-- A client that won't say keeps a cache of its own rather than throwing.
GetBuildInfo = function() error("no build info") end
Magely_EnsureDefaults()
H.eq(TC.ClientInterface(), "?", "an unreadable Interface reads as \"?\"")
H.eq(Magely_GetLearnedDuration("Arcane Brilliance"), nil, "and matches no Interface's table")
GetBuildInfo = realGetBuildInfo
Magely_EnsureDefaults()

-- EnsureDefaults' own writes reach the hook too: it is where the SavedVariables
-- fix or a migration lands, and a value it never heard about would never reach
-- a new store.
MagelyDB = {}
count = #changed
Magely_EnsureDefaults()
local seeded = {}
for i = count + 1, #changed do seeded[changed[i]] = true end
for key in pairs(TC.DEFAULTS) do
    H.check(seeded[key], "seeding " .. key .. " is reported")
end
count = #changed
Magely_EnsureDefaults()
H.eq(#changed, count, "a second run seeds nothing and reports nothing")
MagelyDB.amplifyMode = "boss"
Magely_EnsureDefaults()
H.eq(changed[#changed], "amplifyMode", "repairing an unknown Amplify mode is reported")
H.eq(#changed, count + 1, "and only that")
count = #changed
MagelyDB.dampenInstances["Scholomance"] = nil
Magely_EnsureDefaults()
H.eq(changed[#changed], "dampenInstances", "backfilling an instance is reported under its map")
H.eq(#changed, count + 1, "once, for the map")

-- One instance flag is written through the setter's nested form, and
-- reported under the map's own key, which is what is saved.
count = #changed
Magely_SetInstance("amplify", "Scholomance", true)
H.eq(MagelyDB.amplifyInstances["Scholomance"], true, "Magely_SetInstance writes the flag")
H.eq(changed[#changed], "amplifyInstances", "and reports the map")
Magely_SetInstance("amplify", "Scholomance", true)
H.eq(#changed, count + 1, "setting the same flag again does not report")

MagelyDB = nil
Magely_SetConfig("lockFrame", true)
H.eq(MagelyDB and MagelyDB.lockFrame, true, "SetConfig survives a missing table")

Magely_OnConfigChanged = realHook

------------------------------------------------------------
-- The source scan
--
-- A behavioural test cannot catch a new direct write: it works perfectly well.
-- So every file the TOC loads is read, and any assignment into Magely's
-- saved tables outside a `config-owner` region fails the run.
--
-- The scanner is LibGroupBuffs' tests/config_scan.lua, loaded from the same
-- library checkout the rest of the suite runs against (CI clones the pinned
-- tag). Its own tests cover the shapes it must catch; the cases here only
-- prove it is wired to Magely's names.
--
-- Files the port has not reached (H.NOT_YET_PORTED) are skipped: the TBC
-- Magely.lua writes MagelyDB directly throughout, and slice 3 replaces it.
-- Until then only the bridge and the config are scanned.
------------------------------------------------------------

local SAVED = { "MagelyDB", "MagelySVCheck" }
local CS = dofile(H.libraryRoot() .. "/tests/config_scan.lua")

H.eq(#CS.Scan("synthetic", "MagelyDB.lockFrame = true", SAVED), 1,
    "the scanner catches a direct MagelyDB write")
H.eq(#CS.Scan("synthetic", "MagelySVCheck.svLoadCheck = {}", SAVED), 1,
    "and a direct MagelySVCheck write")
H.eq(#CS.Scan("synthetic", "local p = MagelyDB.pos", SAVED), 0, "but not a read")

-- Every file the TOC loads, read from the TOC so a new one cannot be missed.
local files = {}
for _, path in ipairs(H.tocFiles()) do
    if not H.NOT_YET_PORTED[path] then files[#files + 1] = path end
end
H.check(#files >= (H.NOT_YET_PORTED["Magely.lua"] and 2 or 3), "the ported files are scanned: " .. table.concat(files, ", "))

-- Owner regions must stay few, or the scan stops meaning anything. Each file's
-- count is pinned, so adding one has to be done here on purpose.
local expectedRegions = { ["MagelyConfig.lua"] = 3 }
for _, path in ipairs(files) do
    local src = H.readFile(path)
    H.check(src ~= nil, path .. " is readable")
    local bad, regions = CS.Scan(path, src or "", SAVED)
    H.check(#bad == 0, path .. " writes its saved tables only through the setters: " ..
        table.concat(bad, " | "))
    H.eq(regions, expectedRegions[path] or 0, path .. " has the expected owner regions "
        .. "(MagelyConfig: the saved-table accessors, EnsureDefaults, the duration cache)")
end

------------------------------------------------------------
-- Magely is class-specific
--
-- On any other class it registers no options page, creates no saved table and
-- says nothing in chat: a build notice from an addon that does nothing on this
-- character is noise.
------------------------------------------------------------

WoW.reset()
WoW.build = "70123"                 -- any build: no copy says anything about it (#94)
WoW.SetUnit("player", { name = "Karuzo Elegia", class = "DRUID" })
MagelyDB, MagelySVCheck = nil, nil
local panelFrame = _G["MagelyOptionsPanel"]
panelFrame._category = nil
WoW.dispatch("PLAYER_LOGIN")
WoW.dispatch("PLAYER_ENTERING_WORLD", true, false)
H.eq(#WoW.messages, 0, "a Druid hears nothing from Magely: " .. table.concat(WoW.messages, " | "))
H.eq(MagelyDB, nil, "gets no saved table")
H.eq(MagelySVCheck, nil, "in either scope")
H.eq(panelFrame._category, nil, "and no options page")
H.eq(Magely_IsBuffEnabled("intellect"), true, "while the accessors still answer without a table")
-- Nor does zoning do anything for it: no instance check, no rebuild asked.
WoW.instanceName, WoW.instanceType = "Some New Dungeon", "party"
WoW.dispatch("ZONE_CHANGED_NEW_AREA")
H.eq(#WoW.messages, 0, "and zoning into a dungeon says nothing either")
WoW.instanceName, WoW.instanceType = "", nil

WoW.SetUnit("player", { name = "Karuzo Elegia", class = "MAGE" })
WoW.dispatch("PLAYER_LOGIN")
WoW.dispatch("PLAYER_ENTERING_WORLD", true, false)
H.check(MagelyDB ~= nil, "a Mage gets the saved table")
H.check(panelFrame._category ~= nil, "and the options page")
H.check(type(MagelyDB.svLoadCheck) == "table" and type(MagelySVCheck.svLoadCheck) == "table",
    "and the load check ran, writing its marker in both scopes")
H.check(not table.concat(WoW.messages, " "):find("build", 1, true),
    "while nothing is said about the build: " .. table.concat(WoW.messages, " | "))

------------------------------------------------------------
-- svLoadCheck: has Blizzard fixed it?
------------------------------------------------------------

H.eq(TC.DEFAULTS.svLoadCheck, nil,
    "svLoadCheck is NOT in DEFAULTS - if it were, EnsureDefaults would recreate it " ..
    "every session and the check could never tell a real load from a fresh start")

local function said(fromIndex)
    if #WoW.messages <= fromIndex then return "" end
    return table.concat(WoW.messages, " | ", fromIndex + 1, #WoW.messages)
end

local function freshSession(build)
    WoW.reset()
    WoW.build = build
    MagelyDB, MagelySVCheck = nil, nil
    Magely_EnsureDefaults()
end

-- On the broken build (69977), nothing loaded: nothing announced, markers written.
freshSession(BROKEN)
local before = #WoW.messages
Magely_HandleEnteringWorld(true, false)
-- Silence: the load check may say NOTHING here, not merely nothing containing
-- one phrase. Up to v1.1.2 a build notice spoke here and was set aside; there
-- is none now (#94).
H.eq(said(before), "", "no marker at login, nothing announced")
H.check(type(MagelyDB.svLoadCheck) == "table", "the per-character marker is written")
H.check(type(MagelySVCheck.svLoadCheck) == "table", "and the account-wide one")
H.eq(MagelyDB.svLoadCheck.build, BROKEN, "with the build it was written on")

-- A marker stamped with the build running now: that is a relog or a /reload
-- served from the client's cache - on any build, not only a broken one; r14
-- decides from the marker's own build, and 69977 plays no special part.
-- Neither may announce.
before = #WoW.messages
Magely_HandleEnteringWorld(true, false)
H.eq(said(before), "",
    "a marker from the running build is silent on a relog")
Magely_HandleEnteringWorld(false, true)
H.eq(said(before), "", "and on a /reload")

-- A zone change is neither, and must not touch the marker.
local marker = MagelyDB.svLoadCheck
Magely_HandleEnteringWorld(false, false)
H.check(MagelyDB.svLoadCheck == marker, "a zone change leaves the marker alone")

-- The fix: a new build, and the marker came back on a real login.
WoW.build = FIXED
before = #WoW.messages
Magely_HandleEnteringWorld(true, false)
local msg = said(before)
H.check(msg:find("came back", 1, true), "a real login on a new build announces it: " .. msg)
H.check(msg:find(BROKEN, 1, true) and msg:find(FIXED, 1, true),
    "naming the build it was saved on and the one it was read on: " .. msg)
H.check(msg:find("fully restarted", 1, true),
    "and why that settles it - the game restarted in between: " .. msg)
H.check(msg:find("is fixed", 1, true), "so it says so plainly: " .. msg)
H.check(msg:find("per-character", 1, true) and msg:find("account-wide", 1, true),
    "naming the scopes that came back: " .. msg)
H.check(not msg:find("proves nothing", 1, true),
    "with the old hedge gone, because a relog cannot produce this: " .. msg)

-- Once only. The next login on the same build is silent because the marker
-- now carries that build - no latch involved.
before = #WoW.messages
Magely_HandleEnteringWorld(true, false)
H.check(not said(before):find("came back", 1, true), "it does not repeat at the next login")
-- The latch is what keeps it silent across the NEXT patch: the marker comes
-- back from a different build again, which is not news on a healthy client.
H.eq(MagelyDB.svLoadCheck.loads, true, "the announcement latched that loading works")
WoW.build = "70200"
before = #WoW.messages
Magely_HandleEnteringWorld(true, false)
H.check(not said(before):find("came back", 1, true),
    "and a later patch does not announce the fix again: " .. said(before))

-- A player r12 already told has a marker latched r12's way, `announced =
-- true`. r14 ignored that and would tell them again at the next patch; the
-- pinned r15 reads it (LibGroupBuffs #31).
freshSession(FIXED)
MagelyDB = { svLoadCheck = { stamp = "then", build = FIXED, announced = true } }
MagelySVCheck = { svLoadCheck = { stamp = "then", build = FIXED, announced = true } }
Magely_EnsureDefaults()
before = #WoW.messages
Magely_HandleEnteringWorld(true, false)
H.check(not said(before):find("came back", 1, true), "an r12-latched marker is silent on its build")
WoW.build = "70300"
before = #WoW.messages
Magely_HandleEnteringWorld(true, false)
H.check(not said(before):find("came back", 1, true),
    "and across the next patch - a player r12 told is not told again: " .. said(before))

-- Account-wide fixed on its own is worth knowing: it is where settings would
-- move back to.
freshSession(FIXED)
-- An OLDER build in the marker: one stamped with the build already running is
-- what a relog looks like, and r14 says nothing to that, on purpose.
MagelySVCheck = { svLoadCheck = { stamp = "then", build = BROKEN } }
before = #WoW.messages
Magely_HandleEnteringWorld(true, false)
msg = said(before)
H.check(msg:find("account-wide", 1, true) and not msg:find("per-character", 1, true),
    "a fix to account-wide storage alone is reported as that: " .. msg)

-- Wired to the real event, not just callable.
freshSession(BROKEN)
WoW.dispatch("PLAYER_ENTERING_WORLD", true, false)
H.check(type(MagelyDB.svLoadCheck) == "table", "PLAYER_ENTERING_WORLD drives the check")

------------------------------------------------------------
-- No build notice (#94)
--
-- Blizzard ships a build twice a week or more, all on one Interface. A build
-- with the same Interface is a diff checked centrally, an Interface bump is the
-- full re-check, and what flags an addon out of date is the TOC's Interface.
-- So nothing is said about the build at any login, in a development copy or a
-- release, and nothing about it is saved. As Wildly#80 tests it.
------------------------------------------------------------

-- A session whose saved tables already exist, as a returning player's do: the
-- marker written on this build, so the settings check has nothing to say
-- either and any line would be about the build.
local function quietSession(build)
    freshSession(build)
    Magely_HandleEnteringWorld(true, false)
    return #WoW.messages
end

for _, version in ipairs({ "dev", "@project-version@", "release" }) do
    if version == "release" then
        C_AddOns.GetAddOnMetadata = releaseMetadata
        H.check(Magely.API.AddonVersion("Magely") ~= "dev", "the stub reports a release version")
    else
        runAsVersion(version)
    end
    for _, build in ipairs({ "70959", FIXED, "71309" }) do
        before = quietSession(build)
        WoW.build = "71400"     -- the client patched since: a real login on a new build
        Magely_HandleEnteringWorld(true, false)
        Magely_HandleEnteringWorld(false, true)
        WoW.dispatch("PLAYER_LOGIN")
        -- The settings check may say its marker came back from the earlier
        -- build: that line is the load check's, about a restart. Any other
        -- line naming a build would be a build notice.
        local other = {}
        for i = before + 1, #WoW.messages do
            if not WoW.messages[i]:find("came back", 1, true) then other[#other + 1] = WoW.messages[i] end
        end
        local text = table.concat(other, " | ")
        H.check(not text:find("build", 1, true) and not text:find("71400", 1, true),
            version .. " copy, " .. build .. " then 71400: no line about the build: " .. text)
        H.eq(MagelySVCheck.seenBuild, nil, version .. " copy: no build is saved")
    end
end
runAsVersion("dev")

-- The build v1.1.2's development copy remembered (MagelySVCheck.seenBuild) is
-- removed once, at the next login, and the removal goes through the hook like
-- any other write. A table without it is left alone.
freshSession(FIXED)
MagelySVCheck = { seenBuild = "70959", svLoadCheck = { stamp = "then", build = FIXED } }
local removed = {}
Magely_OnConfigChanged = function(key) removed[#removed + 1] = key end
Magely_EnsureDefaults()
H.eq(MagelySVCheck.seenBuild, nil, "v1.1.2's seenBuild is removed")
H.check(MagelySVCheck.svLoadCheck ~= nil, "and the load-check marker beside it is kept")
local reported = false
for _, key in ipairs(removed) do if key == "seenBuild" then reported = true end end
H.check(reported, "the removal is reported through the hook")
removed = {}
Magely_EnsureDefaults()
H.eq(#removed, 0, "and a second run has nothing to remove")
MagelySVCheck = nil
Magely_EnsureDefaults()
H.eq(MagelySVCheck, nil, "a character with no account table doesn't get one for this")
-- A holder that isn't a table (a corrupt or hand-edited file) is left as it
-- is, and the login goes on: an error here would stop PLAYER_LOGIN before the
-- options panel is registered (Codex on Wildly#80).
for _, odd in ipairs({ true, "70959", 7 }) do
    MagelySVCheck = odd
    removed = {}
    local ok, err = pcall(Magely_EnsureDefaults)
    H.check(ok, "a " .. type(odd) .. " MagelySVCheck doesn't stop EnsureDefaults: " .. tostring(err))
    H.eq(MagelySVCheck, odd, "and it is left as it is (" .. type(odd) .. ")")
    H.eq(#removed, 0, "and nothing is reported (" .. type(odd) .. ")")
end
MagelySVCheck = nil
Magely_OnConfigChanged = realHook

H.done("test_config_seam")
