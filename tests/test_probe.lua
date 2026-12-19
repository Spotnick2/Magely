------------------------------------------------------------
-- test_probe.lua - Tools/MagelyProbe, the in-game release check
-- (/fp steps mp check), a ForeverProbe module.
--
-- A check that passes a step it never saw, or leaves the owner's settings
-- changed, is worse than none. So the procedure is run end to end here: its
-- waits read Magely's real rows, its checks fail when a mode shows the wrong
-- rows, and the settings it changes come back exactly.
--
-- ForeverProbe is private and local (..\ForeverProbe, or $FOREVERPROBE): CI,
-- which cannot see it, sets FOREVERPROBE_OPTIONAL=1 and skips this file.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_probe.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")

WoW.reset()
local FP = H.loadForeverProbe()
local T = H.loadAddon()

-- A Mage who knows every buff, alone (showSolo is what the check turns on),
-- who untracked Intellect: the check has to turn it on for its clicks and
-- footer, and put it back (Codex, #78).
MagelyDB = nil
Magely_EnsureDefaults()
MagelyDB.amplifyMode, MagelyDB.dampenMode, MagelyDB.showSolo = "detect", "instance", false
MagelyDB.trackIntellect = false
H.TeachSpells({ "INT_SINGLE", "INT_GROUP", "AMPLIFY", "DAMPEN" })
WoW.DefineSpell(116, "Frostbolt")
T.RefreshSpellData()
WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = "MAGE" })
WoW.dispatch("PLAYER_LOGIN")
WoW.flushTimers()

local KNOWN = { [1459] = true, [23028] = true, [1008] = true, [604] = true }
rawset(_G, "IsPlayerSpell", function(id) return KNOWN[id] == true end)

local ns = {}
assert(loadfile("Tools/MagelyProbe/MagelyProbe.lua"))("MagelyProbe", ns)
WoW.dispatch("ADDON_LOADED", "MagelyProbe")
local P = ns._test

local function fp(cmd) SlashCmdList.FOREVERPROBE(cmd) end
local S = FP.Steps
-- A step's screenshot holds the procedure until the client has taken it,
-- which needs the wall clock to tick (ForeverProbe's Screenshots.lua). Here
-- it finishes at once, as a client that can't take one would.
FP.Screenshots.Take = function(_, _, done) if done then done(nil, "no screenshots under test") end end
local function record() return ForeverProbeDB.steps.records["MagelyProbe/check"] end
local function at() return record().at end
local function result(i) return record().results[i] end

------------------------------------------------------------
-- The module
------------------------------------------------------------

H.check(FP.byCmd.mp ~= nil and FP.byCmd.mp.name == "MagelyProbe", "it is /fp mp")
H.check(type(MagelyProbeDB) == "table" and type(MagelyProbeDB.log) == "table", "its log is bound at its ADDON_LOADED")
H.eq(rawget(_G, "MagelyProbe"), nil, "no global of its own")

local ok, detail = P.stateOK()
H.check(ok, "a Mage on r36+ and LibGlass r13+ who knows Amplify and Dampen is ready: " .. tostring(detail))
KNOWN[1008] = nil
ok, detail = P.stateOK()
H.check(not ok and detail:find("Amplify Magic unknown", 1, true), "without Amplify it says so: " .. tostring(detail))
KNOWN[1008] = true

-- The settings it changes come back exactly, through Magely's write path.
P.saveSettings()
P.setModes("always")
H.eq(MagelyDB.amplifyMode, "always", "setModes writes Magely's setting")
H.eq(MagelyDB.showSolo, true, "and shows the window solo")
H.check(P.restore(), "restore runs")
H.eq(MagelyDB.amplifyMode, "detect", "amplifyMode is back")
H.eq(MagelyDB.dampenMode, "instance", "dampenMode is back")
H.eq(MagelyDB.showSolo, false, "showSolo is back")
H.eq(MagelyDB.trackIntellect, false, "and Intellect untracked again, as it was")
H.eq(P.db().saved, nil, "and nothing is left to restore")

-- A snapshot left by a stopped run of an older probe, from before Magely had
-- the left-click settings (#107) or an instance: the new run keeps what it
-- holds and adds the rest before anything changes, so all of it comes back.
for _, shape in ipairs({ "rev 4", "flat" }) do
    local realMode, realInstance = MagelyDB.amplifyMode, MagelyDB.dampenInstances["Uldaman"]
    MagelyDB.groupMode, MagelyDB.groupMinCount, MagelyDB.buffDuration = "never", 7, true
    P.saveSettings()
    local old = P.db().saved
    old.values.groupMode, old.values.groupMinCount, old.values.buffDuration = nil, nil, nil
    old.instances.dampen["Uldaman"] = nil
    if shape == "flat" then P.db().saved = { amplifyMode = old.values.amplifyMode, showSolo = old.values.showSolo } end
    P.setModes("always")                          -- as the stopped run left it
    P.saveSettings()                              -- the new run starts
    Magely_SetConfig("groupMode", "always")       -- its options step: every control
    Magely_SetConfig("groupMinCount", 1)
    Magely_SetConfig("buffDuration", false)
    Magely_SetInstance("dampen", "Uldaman", not realInstance)
    H.check(P.restore(), shape .. ": restore runs")
    H.eq(MagelyDB.groupMode, "never", shape .. ": single buffs only is back, so no click spends a powder")
    H.eq(MagelyDB.groupMinCount, 7, shape .. ": and the minimum")
    H.eq(MagelyDB.buffDuration, true, shape .. ": and skipping recasts")
    H.eq(MagelyDB.dampenInstances["Uldaman"], realInstance, shape .. ": and an instance the snapshot lacked")
    H.eq(MagelyDB.amplifyMode, realMode, shape .. ": and the mode from before the stopped run, not the one it set")
    H.eq(P.db().saved, nil, shape .. ": with nothing left to restore")
    -- What the flat snapshot never held came back as the stopped run left it.
    MagelyDB.dampenMode, MagelyDB.trackIntellect = "instance", false
    MagelyDB.groupMode, MagelyDB.groupMinCount, MagelyDB.buffDuration = "always", 3, false
end

-- The dungeon step reads the saved boxes of the instance you are in, by its map
-- ID: the client calls the Deadmines "Deadmines", Magely's list "The Deadmines".
H.enter("Deadmines", "party", 36)
local _, mapID, key, amplifyHere, dampenHere = P.instanceHere()
H.eq(key, "The Deadmines", "map " .. tostring(mapID) .. " is The Deadmines")
H.eq(amplifyHere, true, "with Amplify ticked")
H.eq(dampenHere, false, "and Dampen not")
H.enter("Somewhere New", "party", 4001)
H.eq(select(3, P.instanceHere()), nil, "an instance the list doesn't have is none of its entries")
H.leave()
H.eq(select(3, P.instanceHere()), nil, "nor is outdoors")

------------------------------------------------------------
-- The procedure, end to end
------------------------------------------------------------

-- WoW.SetAura only adds (a nil duration is a permanent aura), so an aura
-- comes off by taking it out of the unit's list.
local function clearAura(unit, name)
    local list = WoW.auras[unit] or {}
    for i = #list, 1, -1 do if list[i].name == name then table.remove(list, i) end end
end

local function poll(times) for _ = 1, times or 1 do WoW.flushTimers(1); S.Poll() end end

H.check(pcall(fp, "steps mp check"), "the check starts")
S.Next()                                                       -- 1: the setup
H.eq(result(2).check, "PASS", "versions and known buffs pass")
H.check(P.db().saved ~= nil, "and the settings are saved before anything changes")
H.eq(at(), 3, "then /magely help")
S.Run()
H.eq(result(3).check, "PASS", "the spell report has nothing unresolved")

-- always
S.Run()                                                        -- 4: set always
poll()
H.eq(at(), 6, "always: both rows show, so the wait completes")
H.eq(MagelyDB.amplifyMode, "always", "(the mode was set)")
H.eq(MagelyDB.trackIntellect, true, "and Intellect is tracked for the steps that need its row")

-- detect: nobody has them, then Amplify, then Dampen.
S.Run()                                                        -- 6: set detected
poll()
H.eq(at(), 8, "detected with nobody buffed: neither row, so the wait completes")
poll()
H.eq(at(), 8, "it waits for Amplify to land")
WoW.SetAura("player", "Amplify Magic", 600, 600, 1008)
WoW.dispatch("UNIT_AURA", "player")
poll(2)
H.eq(at(), 9, "the Amplify row appears and the wait completes")
clearAura("player", "Amplify Magic")
WoW.SetAura("player", "Dampen Magic", 600, 600, 604)
WoW.dispatch("UNIT_AURA", "player")
poll(2)
H.eq(at(), 10, "then the Dampen row")
S.Answer(true)

-- instance, outdoors
S.Run()                                                        -- 11: set by instance
H.eq(result(11).check, "PASS", "the setting step runs outdoors")
poll()
H.eq(at(), 13, "outdoors neither row shows (Dampen is still on you, and doesn't count here)")
S.Skip() S.Skip()                                              -- no dungeon today
H.eq(at(), 15, "the dungeon steps can be skipped")
S.Run()                                                        -- Read, pressed outdoors
H.eq(at(), 15, "Read outdoors refuses and keeps the step, for Skip, rather than failing it")
H.eq(result(15).check, nil, "with no check recorded")
S.Skip()
H.eq(at(), 16, "and Skip moves on")

-- clicks
-- A cast from before the Arm must not count for the click.
WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", "g0", 1459)
S.Run()                                                        -- 16: arm
poll()
H.eq(at(), 17, "it waits for the click's cast")
WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", "f1", 116)
poll()
H.eq(at(), 17, "a Frostbolt is not a click on Magely's window")
WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", "g1", 1459)
poll()
H.eq(at(), 18, "and goes on when it lands")
S.Skip() S.Skip()                                              -- alone: no party click
S.Answer(true)
poll()
H.eq(at(), 21, "it waits for combat")
WoW.inCombat = true
poll()
H.eq(at(), 22, "in combat it waits for a cast")
poll()
H.eq(at(), 22, "the out-of-combat click before it doesn't count")
WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", "f2", 116)
poll()
H.eq(at(), 22, "nor does a Frostbolt at the mob")
WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", "g2", 1459)
poll()
H.eq(at(), 23, "a cast in combat completes it")
S.Answer(true)
poll()
H.eq(at(), 24, "it waits for the end of combat")
WoW.inCombat = false
poll()
H.eq(result(25).check, "PASS", "Brilliance known and Arcane Powder in the footer")
-- The options step: the owner clicks through everything, as asked.
Magely_SetConfig("lockFrame", true)
Magely_SetConfig("frameAlpha", 0.5)
Magely_SetConfig("trackPets", false)
Magely_SetConfig("showClickHints", false)
Magely_SetInstance("amplify", "The Deadmines", false)
Magely_SetInstance("dampen", "Ragefire Chasm", true)
S.Answer(true)
H.eq(result(27).check, "PASS", "the settings are put back")
H.eq(MagelyDB.amplifyMode, "detect", "amplifyMode is the owner's again")
H.eq(MagelyDB.showSolo, false, "and showSolo")
H.eq(MagelyDB.trackIntellect, false, "and Intellect untracked")
H.eq(MagelyDB.lockFrame, false, "and what the options step changed: the lock")
H.eq(MagelyDB.frameAlpha, 0.96, "the alpha")
H.eq(MagelyDB.trackPets, true, "pets")
H.eq(MagelyDB.showClickHints, true, "click hints")
H.eq(MagelyDB.amplifyInstances["The Deadmines"], true, "an Amplify instance flag")
H.eq(MagelyDB.dampenInstances["Ragefire Chasm"], false, "and a Dampen one")
S.Stop()

------------------------------------------------------------
-- The row waits only observe: if Magely's aura refresh is broken, the
-- detected row never appears and the wait times out (Codex, #78).
------------------------------------------------------------

clearAura("player", "Dampen Magic")
WoW.dispatch("UNIT_AURA", "player")
WoW.flushTimers(1)
fp("steps mp check")
S.Next() S.Run()
S.Run() poll()                                                 -- always
S.Run() poll(3)                                                -- detected, none; its rebuild done
H.eq(at(), 8, "at the Amplify wait")
local evt = T.eventFrame()
evt:UnregisterEvent("UNIT_AURA")                               -- a Magely that misses the aura
WoW.SetAura("player", "Amplify Magic", 600, 600, 1008)
WoW.dispatch("UNIT_AURA", "player")
for _ = 1, 125 do WoW.flushTimers(1); WoW.advance(1); S.Poll() end
H.eq(result(8).status, "timeout", "with Magely's refresh broken, the Amplify wait times out instead of passing")
evt:RegisterEvent("UNIT_AURA")
clearAura("player", "Amplify Magic")
S.Stop()
H.check(P.restore(), "restore by hand")

------------------------------------------------------------
-- A mode showing the wrong rows fails
------------------------------------------------------------

clearAura("player", "Dampen Magic")
fp("steps mp check")
S.Next()
S.Run()
S.Run()                                                        -- set always
-- A Magely that drops the Amplify row in "always" mode:
local realRule = T.engine.isVisible
T.engine.isVisible = function(def, ...) return def.id ~= "amplify" and realRule(def, ...) end
for _ = 1, 12 do WoW.flushTimers(1); WoW.advance(1); S.Poll() end
H.eq(result(5).status, "timeout", "the always wait never completes, and times out")
T.engine.isVisible = realRule
S.Stop()
H.check(P.restore(), "restore by hand after a stopped check")
H.eq(MagelyDB.amplifyMode, "detect", "puts the owner's mode back")

------------------------------------------------------------
-- The restock procedure (#57): judged by the bags, alone and with Buffy
------------------------------------------------------------

local function restockRecord() return ForeverProbeDB.steps.records["MagelyProbe/restock"] end
-- One run up to the vendor step's result. `arrives` is what the bags gain, and
-- `o` changes the vendor: sells, maxStack (false: unreadable), pack, price, paid
-- (copper that leaves the purse), call (a purchase made by hand), money (a function in GetMoney's place, at the end).
local function visitVendor(buffy, arrives, o)
    o = o or {}
    WoW.flushTimers(11)
    WoW.addonsLoaded.Buffy = buffy or nil
    WoW.itemCounts = { [17020] = 30 }
    WoW.money, WoW.purchases = 1000000, {}
    WoW.merchantItems = { { itemID = o.sells or 17020, price = o.price or 100, numAvailable = -1,
        stackCount = o.pack or 1, isPurchasable = true, maxStack = o.maxStack } }
    fp("steps mp restock")
    S.Next()                                                   -- 1; 2 is automatic
    S.Run()                                                    -- 3: turn it on
    H.eq(MagelyDB.powderTarget, 75, "armed 45 above the 30 in the bags")
    H.eq(MagelyDB.autoBuyPowder, true, "with restocking on")
    WoW.dispatch("MERCHANT_SHOW")
    if o.call then o.call() end
    WoW.itemCounts[17020] = 30 + arrives
    WoW.money = WoW.money - (o.paid or arrives * 100)
    WoW.dispatch("BAG_UPDATE_DELAYED")
    local realMoney = GetMoney
    if o.money then GetMoney = o.money end
    for _ = 1, 8 do WoW.flushTimers(1); WoW.advance(1); S.Poll() end
    GetMoney = realMoney
    return restockRecord()
end
MagelyDB.autoBuyPowder, MagelyDB.powderTarget = false, 60
local r = visitVendor(false, 45)
H.eq(r.results[4].check, "PASS", "alone: 45 arrived, as asked")
H.eq(#WoW.purchases, 3, "in three calls, over the vendor's limit of 20")
local logged = false
for _, line in ipairs(P.db().log) do
    if tostring(type(line) == "table" and (line.msg or line.text or line[2] or line[1]) or line):find("stack size 20", 1, true) then logged = true end
end
H.check(logged, "with the stack size the client gave in the log")
S.Answer(true)
H.eq(MagelyDB.autoBuyPowder, false, "the player's restocking choice is back")
H.eq(MagelyDB.powderTarget, 60, "and their target")
S.Stop()
r = visitVendor(true, 0)
H.eq(r.results[4].check, "PASS", "with Buffy loaded: nothing arrived, as it should")
H.eq(#WoW.purchases, 0, "and Magely asked for nothing")
S.Stop()
H.check(P.restore(), "restore by hand after stopping it")
r = visitVendor(true, 20)
H.eq(r.results[4].check, "FAIL", "with Buffy loaded, any powder that arrives fails it")
S.Stop()
P.restore()
r = visitVendor(false, 20)
H.eq(r.at, 4, "alone, part of it is not enough: it keeps waiting")
S.Stop()
P.restore()
visitVendor(false, 45, { sells = 17056 })
H.eq(restockRecord().at, 4, "a vendor without powder doesn't count as the visit")
S.Stop()
P.restore()
-- What 45 in the bags doesn't prove (Codex on #114): each of these fails.
for _, case in ipairs({
    { "a vendor who sells 45 in one call shows no split", { maxStack = 45 } },
    { "nor does one with a higher limit", { maxStack = 200 } },
    { "a limit that can't be read", { maxStack = false } },
    { "nothing spent", { paid = 0 } },
    { "the wrong price spent", { paid = 4400 } },
    { "gold the client stops showing", { money = function() return nil end } },
    { "a listing without a pack size", { pack = 0 } },
}) do
    r = visitVendor(false, 45, case[2])
    H.eq(r.results[4] and r.results[4].check, "FAIL", "45 arrived, but it fails: " .. case[1])
    S.Stop()
    P.restore()
end
r = visitVendor(false, 45, { pack = 5, price = 500 })
H.eq(r.results[4].check, "PASS", "a listing in packs of 5: the price is for the pack")
S.Stop()
P.restore()
-- A call over the vendor's limit (45 in all), or calls for more than the shortfall.
for _, case in ipairs({ { "over the limit", { 25, 15, 5 } }, { "for more than it was short of", { 20, 20, 20 } } }) do
    local M, call = Magely.API.BuyMerchantItem, 0
    Magely.API.BuyMerchantItem = function(index) call = call + 1 return M(index, case[2][call]) end
    r = visitVendor(false, 45)
    Magely.API.BuyMerchantItem = M
    H.eq(r.results[4].check, "FAIL", "a purchase call " .. case[1] .. " fails it")
    S.Stop()
    P.restore()
end
-- Magely reads the price and the probe can't, whichever of them looks first:
-- nothing to compare the gold with.
local realInfo = C_MerchantFrame.GetItemInfo
C_MerchantFrame.GetItemInfo = function(index)
    local info = realInfo(index)
    if not debug.traceback():find("MagelyProbe.lua", 1, true) then return info end
    return { itemID = info.itemID, stackCount = 1, isPurchasable = true, numAvailable = -1 }
end
r = visitVendor(false, 45)
C_MerchantFrame.GetItemInfo = realInfo
H.eq(r.results[4].check, "FAIL", "45 arrived, but a price it can't read fails it")
S.Stop()
P.restore()
-- A purchase call the client refuses: no powder, no gold, but it was made. The
-- vendor window gives no quantity.
for _, buffy in ipairs({ true, false }) do
    r = visitVendor(buffy, buffy and 0 or 45, { call = function() BuyMerchantItem(1) end })
    H.eq(r.results[4].check, "FAIL", (buffy and "with Buffy loaded" or "alone") .. ", a refused call with no quantity fails it")
    S.Stop()
    P.restore()
end
r = visitVendor(true, 0, { call = function() BuyMerchantItem(1, 0) end })
H.eq(r.results[4].check, "FAIL", "with Buffy loaded, so does a call for 0")
S.Stop()
P.restore()
r = visitVendor(true, 0, { paid = 100 })
H.eq(r.results[4].check, "FAIL", "with Buffy loaded, gold spent fails it")
S.Stop()
P.restore()
WoW.addonsLoaded.Buffy = nil

H.eq(#WoW.messages > 0, true, "(the /magely commands it ran printed, as typed)")

H.done("test_probe")
