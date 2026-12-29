------------------------------------------------------------
-- test_options.lua - Magely's two settings pages (#107): built, read, and every
-- control used the way a player does.
--
-- The widgets, the Mage's sheet and the instance dialog are Buffy's
-- (Family/Settings.lua, ClassSheet.lua, InstancePicker.lua) and tested there.
-- What is tested here is Magely's side: which pages and controls there are,
-- that each writes the MagelyDB key it names through the one write path, what
-- the window is asked to do about it, and that Magely's settings and another
-- addon's, built from the same files, never touch each other.
--
-- The hooks Magely.lua defines - Magely_ForceRebuild and friends - are
-- replaced by spies: what the host does with them is test_frames' and
-- test_visibility's.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_options.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T = H.loadAddon()
local TO = Magely._testOptions
local O, controls = TO.O, TO.O.controls
local INSTANCES = T.mage.instances

local function showsHere(id)
    for _, d in ipairs(T.DEFS) do if d.id == id then return T.IsVisible(d, {}, {}) end end
end

WoW.reset()
MagelyDB = nil
H.TeachSpells({ "INT_SINGLE", "INT_GROUP", "AMPLIFY", "DAMPEN" })
T.RefreshSpellData()

-- Before login there is no page: the way in says where the options are.
local before = #WoW.messages
H.check(pcall(Magely_OpenConfig), "Magely_OpenConfig runs before the pages are registered")
H.check(#WoW.messages > before and WoW.messages[#WoW.messages]:find("AddOns", 1, true) ~= nil,
    "and says where to find the options rather than doing nothing")

WoW.dispatch("PLAYER_LOGIN")
WoW.flushTimers()

local calls, changed = {}, {}
local HOOKS = { "Magely_ForceRebuild", "Magely_OnSoloToggle", "Magely_ApplyAlpha", "Magely_ScheduleRefresh" }
local realHooks = {}
for _, name in ipairs(HOOKS) do
    realHooks[name] = rawget(_G, name)
    _G[name] = function(...) calls[#calls + 1] = { name = name, args = { ... } } end
end
local realChanged = Magely_OnConfigChanged
Magely_OnConfigChanged = function(key) changed[#changed + 1] = key end

-- What one action did: the hooks asked for and the keys written, as text.
local function during(fn)
    local c, w = #calls, #changed
    fn()
    local hooks, keys = {}, {}
    for i = c + 1, #calls do hooks[#hooks + 1] = (calls[i].name:gsub("^Magely_", "")) end
    for i = w + 1, #changed do keys[#keys + 1] = changed[i] end
    return table.concat(hooks, ","), table.concat(keys, ",")
end

------------------------------------------------------------
-- The pages: registered at login, built when first shown
------------------------------------------------------------

H.check(WoW.settings.Magely ~= nil, "the Magely page is registered at login")
H.eq(WoW.settings.Window and WoW.settings.Window.parent, WoW.settings.Magely, "with Window under it")
H.eq(#WoW.settings.categories, 2, "and nothing else")
WoW.dispatch("PLAYER_LOGIN")
H.eq(#WoW.settings.categories, 2, "a second login event registers nothing twice")
H.check(not O.pages.Magely.built and not O.pages.Window.built, "neither is built before it is shown")

Magely_OpenConfig()
WoW.flushTimers()
H.eq(WoW.settingsOpenedTo, TO.categories.main:GetID(), "/magely config opens the Magely page")
H.check(O.pages.Magely.built and O.pages.Magely:IsShown(), "which builds and shows")
H.check(not O.pages.Window.built, "alone")
local main = O.pages.Magely
H.check(main.header.title:GetText():find("Magely", 1, true) ~= nil, "titled Magely")
H.eq(main.header.sub:GetText(), "Settings are saved for this character.", "saying whose settings they are")

-- With Settings already open, the page is selected in place: reopening would
-- drop a change another page still holds for Apply.
H.openSettings("Window")
local wipes = WoW.settings.wipes
Magely_OpenConfig()
WoW.flushTimers()
H.eq(WoW.settings.wipes, wipes, "with Settings open, /magely config does not reopen it")
H.check(O.pages.Magely:IsShown() and not O.pages.Window:IsShown(), "it switches to the Magely page")

------------------------------------------------------------
-- Every setting has one control, and every control a stored setting
------------------------------------------------------------

local STORED_ELSEWHERE = { amplifyInstances = true, dampenInstances = true }   -- the dialog's
for key in pairs(Magely._testConfig.DEFAULTS) do
    H.check(controls[key] ~= nil, key .. " has a control")
end
for key in pairs(controls) do
    H.check(Magely._testConfig.DEFAULTS[key] ~= nil, key .. "'s control is for a setting Magely stores")
    H.check(TO.host.Stores(key), "and Magely says so: " .. key)
end
for key in pairs(STORED_ELSEWHERE) do H.check(TO.host.Stores(key), key .. " is stored too") end
-- Keys the shared sheet can ask for that Magely doesn't save, even with an old
-- value lying in MagelyDB.
MagelyDB.shadowInBG, MagelyDB.thornsMode, MagelyDB.frameScale = true, "self", 1.2
for _, key in ipairs({ "shadowInBG", "thornsMode", "frameScale", "visible", "pos", "svLoadCheck" }) do
    H.eq(TO.host.Stores(key), false, key .. " is not one of Magely's settings")
end
MagelyDB.shadowInBG, MagelyDB.thornsMode, MagelyDB.frameScale = nil, nil, nil

------------------------------------------------------------
-- Checkboxes
--
-- The client toggles a checkbox before OnClick fires, so the test does too.
------------------------------------------------------------

for key, hooks in pairs({
    trackIntellect = "ForceRebuild", trackAmplify = "ForceRebuild", trackDampen = "ForceRebuild",
    trackPets = "ForceRebuild", lockFrame = "ForceRebuild", showClickHints = "ForceRebuild",
    showSolo = "OnSoloToggle,ForceRebuild", buffDuration = "ScheduleRefresh", autoBuyPowder = "",
}) do
    local box = controls[key]
    H.eq(box:GetChecked(), MagelyDB[key], key .. "'s box shows the saved value")
    for _, state in ipairs({ not MagelyDB[key], MagelyDB[key] }) do
        local asked, wrote = during(function() H.tick(box, state) end)
        H.eq(MagelyDB[key], state, key .. " follows its box to " .. tostring(state))
        H.eq(wrote, key, "through the one write path")
        H.eq(asked, hooks, "and the window is asked for what it needs")
    end
end
during(function() H.tick(controls.showSolo, true) end)
H.eq(calls[#calls - 1].args[1], true, "ticking solo tells the window to show")

------------------------------------------------------------
-- When Amplify and Dampen appear
------------------------------------------------------------

local MODES = { { "always", "Always" }, { "detect", "When detected on a group member" },
    { "instance", "In selected instances" } }
for _, id in ipairs({ "amplify", "dampen" }) do
    local other = (id == "amplify" and "dampen" or "amplify") .. "Mode"
    local otherBefore = MagelyDB[other]
    local dd = controls[id .. "Mode"]
    for _, mode in ipairs({ MODES[1], MODES[3], MODES[2] }) do
        local asked, wrote = during(function() H.check(WoW.pick(dd, mode[2]), id .. " offers: " .. mode[2]) end)
        H.eq(MagelyDB[id .. "Mode"], mode[1], id .. " takes the mode " .. mode[1])
        H.eq(wrote, id .. "Mode", "through the write path")
        H.eq(asked, "ForceRebuild", "and the window rebuilds")
        local _, selected = WoW.choices(dd)
        H.eq(selected, mode[2], "and the menu shows it")
    end
    H.eq(MagelyDB[other], otherBefore, "the other buff's mode is left alone")
end

-- "In selected instances" brings the summary and the way to the dialog.
local card = main.sheet.cards.amplify
H.eq(card.edit:IsVisible(), false, "no Edit instances while Amplify is detected")
WoW.pick(controls.amplifyMode, "In selected instances")
H.eq(card.edit:IsVisible(), true, "it appears with the mode")
H.check(card.summary:GetText():find("dungeon", 1, true) ~= nil, "with how many are ticked: " .. card.summary:GetText())

------------------------------------------------------------
-- The instances, in the dialog: nothing is written before Save
------------------------------------------------------------

local picker = main.picker
local function row(key)
    for _, r in ipairs(picker.shown) do if r.entry.key == key then return r end end
end
card.edit._scripts.OnClick(card.edit)
H.eq(picker.frame:IsShown(), true, "Edit instances opens the dialog")
H.eq(#picker.shown, 31, "with Forever's 31 instances")
H.eq(#INSTANCES, 31, "the recipe's list")
for _, r in ipairs(picker.shown) do
    H.eq(r:GetChecked(), MagelyDB.amplifyInstances[r.entry.key] == true, r.entry.key .. " shows its saved tick")
end
local tip = row("Scholomance")
tip._scripts.OnEnter(tip)
H.check(WoW.tooltipText():find("Caster-heavy", 1, true) ~= nil, "hovering an instance gives its advice")
tip._scripts.OnLeave(tip)

H.enter("Scholomance")
H.eq(showsHere("amplify"), false, "Scholomance starts without Amplify")
local asked, wrote = during(function() H.tick(row("Scholomance"), true) end)
H.eq(asked .. wrote, "", "a tick alone writes nothing and asks for nothing")
H.eq(MagelyDB.amplifyInstances["Scholomance"], false, "MagelyDB is unchanged")
asked, wrote = during(function() picker.Save() end)
H.eq(MagelyDB.amplifyInstances["Scholomance"], true, "Save writes the Amplify choice")
H.eq(MagelyDB.dampenInstances["Scholomance"], true, "and leaves Dampen's as it was")
H.eq(wrote, "amplifyInstances", "through the write path, once, for the one that changed")
H.eq(asked, "ForceRebuild", "and the window rebuilds")
H.eq(showsHere("amplify"), true, "so Amplify shows where the player stands")
H.eq(picker.frame:IsShown(), false, "and the dialog closes")

-- "Use recommended" replaces the old tab's Reset Defaults, now per buff and
-- only on Save. A name the list doesn't know is the player's and stays.
MagelyDB.amplifyInstances["An Instance From Some Other Build"] = true
picker.Open(T.DEFS[2], nil)
picker.UseRecommended()
picker.Close()
H.eq(MagelyDB.amplifyInstances["Scholomance"], true, "Cancel keeps what was saved")
picker.Open(T.DEFS[2], nil)
picker.UseRecommended()
picker.Save()
for _, entry in ipairs(INSTANCES) do
    H.eq(MagelyDB.amplifyInstances[entry.key], entry.amplify, entry.key .. " is back to its recommendation")
end
H.eq(MagelyDB.amplifyInstances["An Instance From Some Other Build"], true, "an unlisted name is not pruned")
H.leave()

------------------------------------------------------------
-- What a left click in a group casts (LibGroupBuffs r44, r45)
------------------------------------------------------------

H.eq(MagelyDB.groupMode, "always", "by default, whenever you click")
H.eq(controls.groupMinCount:IsVisible(), false, "so there is no number to set")
H.eq(controls.buffDuration:IsVisible(), true, "and skipping needless recasts is offered")
asked, wrote = during(function() WoW.pick(controls.groupMode, "When enough members need it") end)
H.eq(MagelyDB.groupMode, "min", "a minimum can be chosen")
H.eq(asked .. "/" .. wrote, "ScheduleRefresh/groupMode", "which re-aims the buttons")
H.eq(controls.groupMinCount:IsVisible(), true, "and brings its number")
H.eq(main.minNote:IsVisible(), true, "with who counts")
H.check(main.minNote:GetText():find("Arcane Intellect's 30-yard range", 1, true) ~= nil, "and whose range it is")
asked, wrote = during(function() H.slide(controls.groupMinCount, 5) end)
H.eq(MagelyDB.groupMinCount, 5, "the number is saved")
H.eq(asked .. "/" .. wrote, "ScheduleRefresh/groupMinCount", "and re-aims the buttons too")
H.eq(T.ui.host.groupMin(), 5, "the window reads the minimum")
WoW.pick(controls.groupMode, "Never, single buffs only")
H.eq(T.ui.host.groupMin(), 0, "never: the window is told 0")
H.eq(controls.buffDuration:IsVisible(), false, "and there is no group recast to skip")
WoW.pick(controls.groupMode, "Whenever you click")
H.eq(T.ui.host.groupMin(), nil, "whenever: no minimum")
H.eq(T.ui.host.buffDuration(), false, "and recast at will")
controls.buffDuration._scripts.OnEnter(controls.buffDuration)
H.check(WoW.tooltipText():find("only the row's own left click", 1, true) ~= nil
    and WoW.tooltipText():find("can still spend a powder", 1, true) ~= nil,
    "hovering it says what it covers, and that a click on a member can still spend a powder")
controls.buffDuration._scripts.OnLeave(controls.buffDuration)
H.tick(controls.buffDuration, true)
H.eq(T.ui.host.buffDuration(), true, "until skipping is ticked")
H.tick(controls.buffDuration, false)

-- Brilliance learned and Intellect not (#112): the page says no choice here gives
-- the single buff, and keeps the skip, which still applies, under "never".
local INTELLECT = T.DEFS[1]
local hadSingle, hadGroup = INTELLECT.hasSingle, INTELLECT.hasGroup
H.eq(INTELLECT.id, "intellect", "the Intellect row's buff")
local function learned(single, group)
    INTELLECT.hasSingle, INTELLECT.hasGroup = single, group
    H.openSettings("Window")
    H.openSettings("Magely")
end
for _, case in ipairs({ { true, true }, { true, false }, { false, false } }) do
    learned(case[1], case[2])
    H.eq(main.onlyBrilliance:IsVisible(), false, "no note with Intellect " .. tostring(case[1])
        .. " and Brilliance " .. tostring(case[2]))
end
learned(false, true)
for _, choice in ipairs({ "Whenever you click", "When enough members need it", "Never, single buffs only" }) do
    WoW.pick(controls.groupMode, choice)
    H.eq(main.onlyBrilliance:IsVisible(), true, choice .. ": the note shows")
    H.eq(controls.buffDuration:IsVisible(), true, choice .. ": and the skip stays")
end
H.check(main.onlyBrilliance:GetText():find("the only spell a click on the Intellect row can cast", 1, true) ~= nil
    and main.onlyBrilliance:GetText():find("Skip unnecessary group recasts still applies", 1, true) ~= nil,
    "saying it is the only spell a click can cast, and that the skip still applies")
controls.groupMode._scripts.OnEnter(controls.groupMode)
H.check(WoW.tooltipText():find("If you haven't learned Arcane Intellect, Arcane Brilliance is the only spell a click there can cast", 1, true) ~= nil,
    "the dropdown's tooltip says it too")
controls.groupMode._scripts.OnLeave(controls.groupMode)
WoW.pick(controls.groupMode, "Whenever you click")
learned(hadSingle, hadGroup)

------------------------------------------------------------
-- Vendor restocking (#57)
------------------------------------------------------------

H.eq(MagelyDB.autoBuyPowder, false, "restocking is off by default")
H.eq(controls.powderTarget:IsVisible(), false, "so there is no target to set")
H.tick(controls.autoBuyPowder, true)
H.eq(controls.powderTarget:IsVisible(), true, "ticking it brings the target")
H.eq(main.buffyNote:IsVisible(), false, "with nothing said about Buffy while it isn't loaded")
asked, wrote = during(function() H.slide(controls.powderTarget, 120) end)
H.eq(MagelyDB.powderTarget, 120, "the target is saved")
H.eq(asked .. "/" .. wrote, "/powderTarget", "and the window has nothing to redo")
controls.autoBuyPowder._scripts.OnEnter(controls.autoBuyPowder)
H.check(WoW.tooltipText():find("While Buffy is loaded, Magely buys nothing", 1, true) ~= nil,
    "its tooltip says Buffy comes first")
controls.autoBuyPowder._scripts.OnLeave(controls.autoBuyPowder)
WoW.addonsLoaded.Buffy = true
H.openSettings("Window")
H.openSettings("Magely")
H.eq(main.buffyNote:IsVisible(), true, "with Buffy loaded, the page says Magely buys nothing")
H.eq(MagelyDB.autoBuyPowder, true, "and the choice is kept for when it isn't")
WoW.addonsLoaded.Buffy = nil
H.slide(controls.powderTarget, 80)
H.tick(controls.autoBuyPowder, false)

------------------------------------------------------------
-- The Window page
------------------------------------------------------------

H.openSettings("Window")
H.check(O.pages.Window.built and O.pages.Window:IsShown(), "the Window page builds and shows")
for _, side in ipairs({ { "left", "Left" }, { "right", "Right" }, { "auto", "Automatic" } }) do
    asked, wrote = during(function() WoW.pick(controls.popoverSide, side[2]) end)
    H.eq(MagelyDB.popoverSide, side[1], "the member list opens: " .. side[1])
    H.eq(asked .. "/" .. wrote, "ForceRebuild/popoverSide", "for a list that is open now as well")
end

-- Showing the page writes nothing, even with a saved opacity between two steps.
H.eq(MagelyDB.frameAlpha, 0.96, "the default opacity is between two steps")
asked, wrote = during(function() H.openSettings("Magely") H.openSettings("Window") end)
H.eq(wrote, "", "opening the pages writes nothing")
H.eq(MagelyDB.frameAlpha, 0.96, "and does not round it")
asked, wrote = during(function() H.slide(controls.frameAlpha, 0.5) end)
H.eq(MagelyDB.frameAlpha, 0.5, "the slider saves the opacity")
H.eq(asked .. "/" .. wrote, "ApplyAlpha/frameAlpha", "and applies it to the window")
H.slide(controls.frameAlpha, 0.73)
H.eq(MagelyDB.frameAlpha, 0.75, "an in-between value goes to a 5% step")
H.slide(controls.frameAlpha, 0.2)
H.eq(MagelyDB.frameAlpha, 0.2, "down to 20%")
H.slide(controls.frameAlpha, 1)
H.eq(MagelyDB.frameAlpha, 1, "and up to full")

-- A setting changed elsewhere shows when the page is opened again.
MagelyDB.lockFrame = not controls.lockFrame:GetChecked()
H.openSettings("Magely") H.openSettings("Window")
H.eq(controls.lockFrame:GetChecked(), MagelyDB.lockFrame, "a page shows what is saved each time it opens")

------------------------------------------------------------
-- Zoning asks for a rebuild
--
-- Through ForceRebuild, never a plain refresh, which does nothing for a window
-- that closed for want of rows. (That it respects a player's close is
-- Magely.lua's, tested in test_visibility.)
------------------------------------------------------------

MagelyDB.dampenMode = "instance"
H.enter("Stratholme")
H.eq(during(function() WoW.dispatch("ZONE_CHANGED_NEW_AREA") end), "ForceRebuild", "zoning in asks for a rebuild")
H.eq(showsHere("dampen"), true, "with Stratholme noticed")
H.leave()
H.eq(during(function() WoW.dispatch("PLAYER_ENTERING_WORLD", false, false) end), "ForceRebuild", "so does leaving")
H.eq(showsHere("dampen"), false, "noticed too")

------------------------------------------------------------
-- Two addons, the same files: neither touches the other
--
-- Buffy ships the same three settings files. Loaded into a private table of
-- their own with a host of their own, as the client does for another addon.
------------------------------------------------------------

local theirs, theirWrites = { family = nil }, {}
for _, file in ipairs(H.tocFiles()) do
    if file:find("^Family/") then assert(loadfile(file))("Buffy", theirs) end
end
local store = {}
for k, v in pairs(MagelyDB) do store[k] = v end
store.amplifyInstances, store.dampenInstances = { ["Uldaman"] = true }, {}
local otherHost = { title = "Buffy", scope = "Theirs.", API = Magely.API,
    Get = function(key) return store[key] end, IsBuffEnabled = function() return true end,
    Stores = function(key) return store[key] ~= nil end,
    SetConfig = function(key, v) store[key] = v theirWrites[#theirWrites + 1] = key end,
    SetInstance = function(id, key, on) store[id .. "Instances"][key] = on theirWrites[#theirWrites + 1] = id end }
local otherO = theirs.family.Settings(otherHost)
local otherC = theirs.family.recipes.MAGE(otherHost)
local otherPicker
local otherPage = otherO.NewPage("Buffs", function(page, content)
    otherPicker = theirs.family.InstancePicker(otherO, otherHost, otherC, page)
    return theirs.family.ClassSheet(otherO, otherHost, otherC, { picker = otherPicker })(page, content)
end)
otherPage:Show()
WoW.flushTimers()
H.check(otherO.controls.trackAmplify ~= controls.trackAmplify, "the two addons have their own controls")
asked, wrote = during(function()
    H.tick(otherO.controls.trackAmplify, not store.trackAmplify)
end)
H.eq(asked .. wrote, "", "a tick in the other addon's page reaches nothing of Magely's")
H.eq(table.concat(theirWrites, ","), "trackAmplify", "only its own")
H.tick(controls.trackDampen, not MagelyDB.trackDampen)
H.eq(#theirWrites, 1, "and a tick in Magely's reaches nothing of theirs")
H.tick(controls.trackDampen, not MagelyDB.trackDampen)
-- Both dialogs open: Escape in one's search box closes that one. Neither
-- registers with the game menu's Escape, which the stub refuses with an error
-- (an addon's registration taints it: Buffy #121).
H.openSettings("Magely")
picker.Open(T.DEFS[2], nil)
otherPicker.Open(otherC.defs[2], nil)
picker.search._scripts.OnEscapePressed(picker.search)
H.eq(picker.frame:IsShown(), false, "Escape in Magely's search box closes Magely's dialog")
H.eq(otherPicker.frame:IsShown(), true, "and leaves the other addon's open")
otherPicker.Close()
-- Leaving the page drops an open dialog, and what it had staged.
picker.Open(T.DEFS[2], nil)
H.tick(row("Uldaman"), not MagelyDB.amplifyInstances["Uldaman"])
local uldaman = MagelyDB.amplifyInstances["Uldaman"]
H.openSettings("Window")
H.eq(picker.frame:IsShown(), false, "another page closes the dialog")
H.eq(MagelyDB.amplifyInstances["Uldaman"], uldaman, "and saves nothing")

------------------------------------------------------------
-- Without Magely.lua's hooks at all
--
-- If Magely.lua failed to load, the settings still save: each hook is looked
-- up guarded.
------------------------------------------------------------

for _, name in ipairs(HOOKS) do _G[name] = nil end
for _, key in ipairs({ "trackIntellect", "showSolo", "buffDuration" }) do
    local want = not MagelyDB[key]
    H.check(pcall(H.tick, controls[key], want), key .. "'s box works with no window")
    H.eq(MagelyDB[key], want, "and saves")
end
H.check(pcall(H.slide, controls.frameAlpha, 0.6), "so does the opacity slider")
H.eq(MagelyDB.frameAlpha, 0.6, "and saves")
H.check(pcall(TO.host.SetInstance, "dampen", "Uldaman", true), "and an instance")
H.check(pcall(WoW.dispatch, "ZONE_CHANGED_NEW_AREA"), "and zoning does not need the window either")
for name, fn in pairs(realHooks) do _G[name] = fn end
Magely_OnConfigChanged = realChanged

H.done("test_options")
