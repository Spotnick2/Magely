------------------------------------------------------------
-- test_frames.lua - run every script handler, event and slash command the
-- addon installs.
--
-- The other test files assert behaviour; this one exists to *execute* code,
-- because tests/wow_stubs.lua fails on the read of any global it does not
-- stub, and a global that quietly went away in the move to the Retail
-- codebase only shows up when the handler that uses it actually runs. That is
-- how Priestly shipped a call to MouseIsOver: nothing ran the popover's hover
-- poll, and the first sign was a Lua error on mouseover in game.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_frames.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T = H.loadAddon()

local function setup(known)
    WoW.reset()
    MagelyDB = nil
    Magely_EnsureDefaults()
    MagelyDB.amplifyMode, MagelyDB.dampenMode = "always", "always"
    H.TeachSpells(known or { "INT_SINGLE", "AMPLIFY", "DAMPEN" })
    T.RefreshSpellData()
    WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = "MAGE" })
    WoW.SetUnit("party1", { name = "Zoruka Mortalis", guid = "P1", class = "WARRIOR" })
    WoW.groupMembers = 2
    WoW.dispatch("PLAYER_LOGIN")
    WoW.flushTimers()
    T.UpdateUI()
end

-- Call a frame's script handler, failing the test rather than the run if it
-- throws - including on an unstubbed global.
local function runScript(frame, script, ...)
    if not frame then H.check(false, "no frame for " .. script) return end
    local fn = frame._scripts and frame._scripts[script]
    if not fn then H.check(false, "no " .. script .. " handler installed") return end
    local ok, err = pcall(fn, frame, ...)
    H.check(ok, script .. " ran without error: " .. tostring(err))
    return ok
end

local function said(from)
    return table.concat(WoW.messages, " ", from + 1, #WoW.messages)
end

local function firstRow()
    for _, r in ipairs(T.rows()) do
        if r._active then return r end
    end
end

setup()

------------------------------------------------------------
-- Login
------------------------------------------------------------

H.check(T.isMage(), "a mage is recognised at login")
H.check(said(0):find("Loaded", 1, true) ~= nil, "and told Magely loaded: " .. said(0))
H.eq(MagelyDB.visible, true, "the window starts visible by preference")

------------------------------------------------------------
-- The popover hover poll
------------------------------------------------------------

local row = firstRow()
H.check(row ~= nil, "there is a row to hover")
runScript(row, "OnEnter")
local pop = T.popFrame()
H.check(pop and pop:IsShown(), "mousing over a row opens the popover")
WoW.mouseOver[pop] = true
runScript(pop, "OnUpdate", 5.0)
H.check(pop:IsShown(), "the popover stays open while the mouse is over it")
WoW.mouseOver[pop] = nil
runScript(pop, "OnUpdate", 5.0)
H.check(not pop:IsShown(), "and closes once the mouse leaves")

------------------------------------------------------------
-- Row and popover-row handlers
------------------------------------------------------------

for _, button in ipairs({ "LeftButton", "RightButton" }) do
    runScript(row, "PreClick", button)
    runScript(row, "PostClick", button)
end
runScript(row, "OnEnter")
runScript(row, "OnLeave")
local pr = T.popRows()[1]
runScript(pr, "OnEnter")
runScript(pr, "OnLeave")
runScript(pr, "PreClick", "LeftButton")
runScript(pr, "PostClick", "LeftButton")

-- An offline member takes the tooltip branch in the popover's OnEnter.
WoW.units.party1.connected = false
T.UpdateUI()
runScript(firstRow(), "OnEnter")
runScript(T.popRows()[2], "OnEnter")
WoW.units.party1.connected = true

------------------------------------------------------------
-- Main frame: ticker, drag, close
------------------------------------------------------------

local main = T.mainFrame()
runScript(main, "OnUpdate", 1.0)
runScript(main, "OnUpdate", 5.0)
H.check(pcall(T.RefreshTimers), "RefreshTimers runs")
H.check(pcall(T.RefreshFooter), "RefreshFooter runs")

local drag = main.dragHandle
runScript(drag, "OnDragStart")
MagelyDB.pos = nil
runScript(drag, "OnDragStop")
H.check(MagelyDB.pos ~= nil and MagelyDB.pos.point ~= nil, "dragging the frame saves its position")

MagelyDB.lockFrame = true
main._moving = false
runScript(drag, "OnDragStart")
H.check(not main._moving, "locked, dragging the header does nothing")
MagelyDB.lockFrame = false

runScript(main.closeBtn, "OnClick")
H.check(not main:IsShown(), "the close button closes the window")
H.eq(MagelyDB.visible, false, "and records that as deliberate")

------------------------------------------------------------
-- Closing in combat is answered, whichever way it is asked
------------------------------------------------------------

setup()
main = T.mainFrame()
WoW.inCombat = true
local at = #WoW.messages
SlashCmdList["MAGELY"]("hide")
H.check(main:IsShown(), "the window is still up during the fight")
H.check(said(at):find("leave combat", 1, true) ~= nil, "and the player is told when it goes: " .. said(at))
H.eq(MagelyDB.visible, false, "the preference is saved straight away")
WoW.inCombat = false
WoW.dispatch("PLAYER_REGEN_ENABLED")
H.check(not main:IsShown(), "and combat's end hides it")
WoW.flushTimers()

T.UpdateUI()
WoW.inCombat = true
at = #WoW.messages
runScript(main.closeBtn, "OnClick")
H.check(said(at):find("leave combat", 1, true) ~= nil, "the X button says the same: " .. said(at))
WoW.inCombat = false
WoW.dispatch("PLAYER_REGEN_ENABLED")
WoW.flushTimers()

-- The window's own close in combat (r27, LibGroupBuffs#45): solo, with "show
-- when solo" unticked mid-fight. It is explained too, in other words than the
-- player's own close, and is not saved as the player's choice.
setup()
main = T.mainFrame()
Magely_SetConfig("showSolo", true)
Magely_OnSoloToggle(true)
WoW.groupMembers = 0
WoW.units.party1 = nil
WoW.dispatch("GROUP_ROSTER_UPDATE")
WoW.flushTimers()
T.UpdateUI()
H.check(main:IsShown(), "solo with show-when-solo on, the window is up")
WoW.inCombat = true
at = #WoW.messages
Magely_SetConfig("showSolo", false)
Magely_OnSoloToggle(false)
WoW.flushTimers()
local auto = said(at)
H.check(main:IsShown(), "unticking it mid-fight leaves the window up until combat ends")
H.check(auto:find("closes itself when you leave combat", 1, true) ~= nil,
    "and says the window will close itself: " .. auto)
H.check(not auto:find("The window closes when you leave combat", 1, true),
    "in words of its own, not the player's close: " .. auto)
H.check(MagelyDB.visible ~= false, "and it is not saved as the player closing it")
-- The player's X in the same fight is still answered, in the player's words.
at = #WoW.messages
runScript(main.closeBtn, "OnClick")
H.check(said(at):find("The window closes when you leave combat", 1, true) ~= nil,
    "the X after it is answered too: " .. said(at))
WoW.inCombat = false
WoW.dispatch("PLAYER_REGEN_ENABLED")
WoW.flushTimers()
H.check(not main:IsShown(), "and combat's end hides it")

------------------------------------------------------------
-- Events
------------------------------------------------------------

setup()
local events = {
    { "PLAYER_LOGIN" },
    { "READY_CHECK" },
    { "UNIT_AURA", "player", { isFullUpdate = true } },
    { "UNIT_AURA", "party1", { addedAuras = { { name = "Arcane Intellect" } } } },
    { "UNIT_AURA", "party1", { addedAuras = { { name = "Amplify Magic" } } } },
    { "UNIT_AURA", "nameplate1", { isFullUpdate = true } },
    { "UNIT_AURA", "player", WoW.SecretUpdateInfo() },
    { "UNIT_PET" },
    { "GROUP_ROSTER_UPDATE" },
    { "RAID_ROSTER_UPDATE" },
    { "PLAYER_TALENT_UPDATE" },
    { "SPELLS_CHANGED" },
    { "ACTIVE_TALENT_GROUP_CHANGED" },
    { "PLAYER_REGEN_ENABLED" },
    { "BAG_UPDATE" },
    { "PLAYER_ENTERING_WORLD", true, false },
    { "PLAYER_ENTERING_WORLD", false, false },
    { "ZONE_CHANGED_NEW_AREA" },
}
for _, e in ipairs(events) do
    -- To every frame registered for it, as the game does: the host's and the
    -- config's frames both listen for PLAYER_LOGIN.
    local ok, err = pcall(WoW.dispatch, e[1], e[2], e[3])
    H.check(ok, e[1] .. " handler ran: " .. tostring(err))
end
-- In combat, spells changing refreshes only what can change.
WoW.inCombat = true
H.check(pcall(WoW.dispatch, "SPELLS_CHANGED"), "SPELLS_CHANGED in combat")
WoW.inCombat = false
H.check(pcall(WoW.flushTimers), "and everything they queued runs clean")

-- An Amplify or Dampen landing is relevant even with its row hidden: in
-- detect mode it is what makes the row appear.
MagelyDB.amplifyMode = "detect"
H.eq(T.AuraEventIsRelevant("party1", { addedAuras = { { name = "Amplify Magic" } } }), true,
    "an Amplify landing is relevant")
H.eq(T.AuraEventIsRelevant("party1", { addedAuras = { { name = "Renew" } } }), false,
    "somebody else's buff is not")
MagelyDB.amplifyMode = "always"

-- A secret UNIT_AURA payload refreshes rather than being dropped.
H.eq(T.AuraEventIsRelevant("player", WoW.SecretUpdateInfo()), true,
    "an unreadable payload counts as relevant")

------------------------------------------------------------
-- Slash commands
------------------------------------------------------------

local slash = SlashCmdList["MAGELY"]
H.check(slash ~= nil and SLASH_MAGELY1 == "/magely", "/magely is registered")
for _, cmd in ipairs({ "", "help", "show", "hide", "close", "reset", "config",
                       "options", "settings", "opt", "pos", "garbage" }) do
    local ok, err = pcall(slash, cmd)
    H.check(ok, "/magely " .. (cmd == "" and "<no args>" or cmd) .. ": " .. tostring(err))
end
WoW.flushTimers()

-- Help describes the mapping that is actually live.
at = #WoW.messages
slash("help")
H.check(said(at):find("no Arcane Brilliance known yet", 1, true) ~= nil,
    "without Brilliance, help says left-click is single-target: " .. said(at))
setup({ "INT_SINGLE", "INT_GROUP" })
at = #WoW.messages
slash("help")
H.check(said(at):find("Left-click   Arcane Brilliance", 1, true) ~= nil,
    "with Brilliance, left-click is the group cast: " .. said(at))
for _, case in ipairs({ { "never", "set to single buffs only" }, { "min", "when 4 or more need it" },
    { "always", "Arcane Intellect solo" } })
do
    MagelyDB.groupMode, MagelyDB.groupMinCount = case[1], 4
    at = #WoW.messages
    slash("help")
    H.check(said(at):find(case[2], 1, true), "help says what left-click is set to (" .. case[1] .. "): " .. said(at))
    -- The popover's own left click: the skip doesn't cover it (Codex, #110).
    H.eq(said(at):find("left can cast Arcane Brilliance and spend a powder", 1, true) ~= nil, case[1] ~= "never",
        "and whether a click on a member can spend a powder (" .. case[1] .. ")")
    H.eq(said(at):find("skips a group recast", 1, true), nil, "not that recasts are skipped, while they aren't")
    MagelyDB.buffDuration = true
    at = #WoW.messages
    slash("help")
    H.eq(said(at):find("skips a group recast nobody needs (this click only", 1, true) ~= nil, case[1] ~= "never",
        "with skipping on, help says so, for the row's click only (" .. case[1] .. ")")
    MagelyDB.buffDuration = false
end

-- Brilliance learned and Intellect not (#112): no choice gives the single buff.
setup({ "INT_GROUP" })
for _, mode in ipairs({ "always", "min", "never" }) do
    MagelyDB.groupMode, MagelyDB.buffDuration = mode, true
    at = #WoW.messages
    slash("help")
    local text = said(at)
    H.check(text:find("Left-click   only Arcane Brilliance, for a powder, solo too: Arcane Intellect isn't learned", 1, true),
        "only Brilliance learned (" .. mode .. "): help says left-click casts it: " .. text)
    H.check(text:find("Right-click  only Arcane Brilliance too", 1, true), "and right-click (" .. mode .. ")")
    H.check(text:find("either can only cast Arcane Brilliance, for a powder", 1, true), "and the popover (" .. mode .. ")")
    H.check(text:find("skips a group recast nobody needs", 1, true), "and that the skip still applies (" .. mode .. ")")
    H.check(not text:find("single buff", 1, true), "with no single buff promised (" .. mode .. ")")
end
setup({ "INT_SINGLE", "INT_GROUP" })

-- Restocking (#57): what help says of it.
for _, case in ipairs({ { false, false, "Arcane Powder isn't bought for you" }, { true, false, "buys Arcane Powder up to 80" },
    { true, true, "Buffy is loaded, so Magely buys nothing" } })
do
    MagelyDB.autoBuyPowder, WoW.addonsLoaded.Buffy = case[1], case[2] or nil
    at = #WoW.messages
    slash("help")
    H.check(said(at):find(case[3], 1, true), "help says: " .. case[3])
end
MagelyDB.autoBuyPowder, WoW.addonsLoaded.Buffy = false, nil

-- Reset works while locked, and says the window is still locked.
MagelyDB.lockFrame = true
MagelyDB.pos = { point = "CENTER", relPoint = "CENTER", x = 9999, y = 9999 }
at = #WoW.messages
slash("reset")
H.eq(MagelyDB.pos, nil, "/magely reset works while locked")
H.check(said(at):find("locked", 1, true) ~= nil, "and says the window is still locked: " .. said(at))
MagelyDB.lockFrame = false
at = #WoW.messages
slash("reset")
H.check(not said(at):find("is locked", 1, true), "unlocked, it does not nag: " .. said(at))

-- The position diagnostic survives a missing position and an unbuilt frame.
MagelyDB.pos = nil
at = #WoW.messages
H.check(pcall(slash, "pos"), "/magely pos with no saved position")
H.check(said(at):find("nothing saved", 1, true) ~= nil, "says so plainly: " .. said(at))

------------------------------------------------------------
-- Config hooks
------------------------------------------------------------

H.check(pcall(Magely_ApplyAlpha), "Magely_ApplyAlpha runs")
H.check(pcall(Magely_ForceRebuild), "Magely_ForceRebuild runs")
H.check(pcall(Magely_ScheduleRefresh), "Magely_ScheduleRefresh runs")
H.check(pcall(Magely_OnSoloToggle, true), "Magely_OnSoloToggle(true) runs")
H.check(pcall(Magely_OnSoloToggle, false), "Magely_OnSoloToggle(false) runs")
WoW.inCombat = true
H.check(pcall(Magely_ForceRebuild), "Magely_ForceRebuild in combat does nothing, quietly")
H.check(pcall(Magely_OnSoloToggle, true), "and so does the solo toggle")
WoW.inCombat = false
H.check(pcall(WoW.flushTimers), "queued timers run")

------------------------------------------------------------
-- The reagent footer tooltip
--
-- Built only when there is a reagent to show - here, Arcane Powder once
-- Brilliance is known - and it is where a GameTooltip method this client
-- lacks would hide: the stub's catch-all makes an unknown METHOD a silent
-- no-op. So it is run, and what it produces is asserted.
------------------------------------------------------------

setup({ "INT_SINGLE", "INT_GROUP" })
local powder = T.footerButton(17020)
H.check(powder ~= nil, "the Arcane Powder button exists once Brilliance is known")
WoW.clearTooltip()
runScript(powder, "OnEnter")
local tip = WoW.tooltipText()
H.check(tip:find("Item 17020", 1, true), "its tooltip names the item: " .. tip)
H.check(tip:find("in your bags", 1, true), "and how many you have: " .. tip)
H.check(tip:find("Arcane Brilliance", 1, true), "and what consumes it: " .. tip)
runScript(powder, "OnLeave")

WoW.clearTooltip()
WoW.itemsUncached[17020] = true
runScript(powder, "OnEnter")
tip = WoW.tooltipText()
H.check(tip:find("Loading", 1, true), "an uncached item shows a placeholder: " .. tip)
H.check(WoW.itemsRequested[17020], "and the data is requested for next time")
WoW.itemsUncached[17020] = nil

-- Bags changing updates the count.
WoW.itemCounts[17020] = 12
H.check(pcall(WoW.dispatch, "BAG_UPDATE"), "BAG_UPDATE with the footer up")
H.eq(powder.countTxt._text, 12, "and the count follows the bags")

H.done("test_frames")
