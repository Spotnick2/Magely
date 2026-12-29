------------------------------------------------------------
-- wow_stubs.lua - Magely's layer over the SHARED stub.
--
-- The client surface itself lives in LibGroupBuffs (tests/wow_stubs.lua), the
-- same way tests/config_scan.lua does: every absence and refusal measured on
-- this client is measured once, for three addons. Magely kept its own copy
-- until the glass material arrived needing mask, slice, gradient and
-- status-bar methods in all three at once - which is the drift that copy was
-- always going to cause (LibGroupBuffs#21).
--
-- What stays here is Magely's alone: a mage rather than a priest, and the
-- globals this addon owns.
--
--     dofile("tests/wow_stubs.lua")     -- FIRST, in every test file
--     WoW.reset()
------------------------------------------------------------

-- Same rule as tests/harness.lua, which is not loaded yet when this runs.
local LIBRARY = os.getenv("LIBGROUPBUFFS") or "../LibGroupBuffs"
local shared = LIBRARY .. "/tests/wow_stubs.lua"
local chunk = loadfile(shared)
if not chunk then
    error("Magely's tests need LibGroupBuffs checked out next to this repository "
        .. "(../LibGroupBuffs) or LIBGROUPBUFFS set to its path: " .. shared .. " not found", 0)
end
chunk()

-- A mage, at the level cap. The shared stub defaults to the priest its first
-- consumer needed; a unit no test describes takes this class rather than that
-- one. Every unit without a level takes this one, and r54 refuses a rank more
-- than 10 levels above its target: at 20, nobody could take Arcane Brilliance.
WoW.SetPlayerDefaults({ name = "Magely Testcase", class = "MAGE", level = 60 })

------------------------------------------------------------
-- Globals that legitimately start out nil
--
-- Reading one is an error unless it is named here: the stub is the list of
-- APIs confirmed to exist on this client, and an unstubbed read is either a
-- typo or an API that quietly went away. These are Magely's own.
------------------------------------------------------------

-- Recorded as well as allowed, so tests/test_bridge.lua can check this list
-- against the guards in the source. Every `if Magely_X then` in the addon is
-- there because the config file can fail to load; a name missing from here
-- turns that guard into a stub error, and the branch it guards can never be
-- tested.
WoW.hostGlobals = {}
local sharedAllow = WoW.allowGlobal
function WoW.allowGlobal(...)
    for i = 1, select("#", ...) do WoW.hostGlobals[(select(i, ...))] = true end
    return sharedAllow(...)
end

WoW.allowGlobal(
    -- The addon and its saved tables.
    "Magely", "MagelyDB", "MagelySVCheck",
    -- The hooks Magely.lua defines for the config, which the config looks up
    -- guarded (`if Magely_ForceRebuild then`), so a test that loads the config
    -- on its own must be able to read them as nil.
    "Magely_ForceRebuild", "Magely_ApplyAlpha", "Magely_OnSoloToggle",
    "Magely_ScheduleRefresh", "Magely_OpenConfig", "Magely_SetConfig",
    "Magely_GetFrameAlpha", "Magely_IsBuffEnabled", "Magely_FrameLocked",
    "Magely_PopoverSide", "Magely_ShowClickHints", "Magely_ShowSolo",
    "Magely_BuffDuration", "Magely_GroupMin"
)

-- Which addons are loaded (#57): only Buffy is ever asked about. The shared stub
-- has C_AddOns without this call. The client gives two values, loadedOrLoading
-- and loaded (forever-api 71542, C_AddOns.IsAddOnLoaded).
WoW.addonsLoaded = {}
C_AddOns.IsAddOnLoaded = function(name)
    local loaded = WoW.addonsLoaded[name] == true
    return loaded, loaded
end

------------------------------------------------------------
-- The Settings window the options pages open in (#107), which neither the kit nor
-- the shared stub models. Copied from Buffy's tests/harness.lua at ebbbc5c. The
-- pages' stepper sliders and dropdowns are the kit's templates: WoW.choices(dd)
-- reads a dropdown's entries and WoW.pick(dd, text) clicks one.
------------------------------------------------------------

-- The parts of Blizzard's Settings panel the options pages use (Buffy #116), from
-- wow-ui-source, branch forever, 1.60.1 (71346). The library's stub has only the category
-- registration and OpenToCategory (wow_stubs.lua:738); these extend it.
-- - SettingsPanel: DisplayLayout (Blizzard_SettingsPanel.lua:933) parents a canvas to the
--   SettingsCanvas and shows it; ClearCurrentCategoryCanvas (:918) detaches and hides the
--   outgoing one; SelectCategory (:841) switches in place; OpenToCategory (:313) opens the
--   panel first, whose Open wipes the pending changes (:305-326, :587-590): counted in
--   WoW.settings.wipes.
local function installSettings()
    local S = { categories = {}, wipes = 0, selected = {} }
    WoW.settings = S
    SettingsPanel = CreateFrame("Frame", "SettingsPanel", UIParent)
    SettingsPanel:Hide()
    local canvas = CreateFrame("Frame", nil, SettingsPanel)
    local function display(cat)
        if S.current == cat then return end
        local old = S.current and S.current.frame
        if old then old:SetParent(nil); old:ClearAllPoints(); old:Hide() end
        S.current = cat
        if cat and cat.frame then
            cat.frame:SetParent(canvas)
            cat.frame:ClearAllPoints()
            cat.frame:SetAllPoints(canvas)
            cat.frame:Show()
        end
    end
    local function register(frame, name, parent)
        local id = 100 + #S.categories
        local cat = { frame = frame, name = name, parent = parent, GetID = function() return id end }
        S.categories[#S.categories + 1] = cat
        S[name] = cat
        return cat
    end
    Settings.RegisterCanvasLayoutCategory = function(frame, name) return register(frame, name) end
    Settings.RegisterCanvasLayoutSubcategory = function(parent, frame, name) return register(frame, name, parent) end
    Settings.OpenToCategory = function(id)
        WoW.settingsOpenedTo = id
        S.wipes = S.wipes + 1
        SettingsPanel:Show()
        for _, cat in ipairs(S.categories) do if cat:GetID() == id then display(cat) end end
    end
    rawset(SettingsPanel, "SelectCategory", function(_, cat)
        S.selected[#S.selected + 1] = cat
        display(cat)
    end)
    -- The game menu's Escape registry (Blizzard_GameMenuEsc.lua:76-107) is present, as in the
    -- client, and refuses: an addon that registers there taints every Escape after it
    -- (SpellStopCasting, SpellStopTargeting and ClearTarget forbidden, #121). Kept, not removed,
    -- so a registration behind a rawget guard still fails a test instead of being skipped.
    GameMenuEscPriority = { Dialog = 1, Menu = 2, Casting = 4, FrameworkPre = 5, Framework = 6,
        FrameworkPost = 7, AddOn = 8, AddOnPost = 9, AddOnPost2 = 10, World = 11 }
    RegisterGameMenuEscHandler = function()
        error("an addon must not register a game-menu Escape handler (Buffy #121)", 2)
    end
end
installSettings()
-- Real widget methods the pages call that the shared stub's window never does.
WoW.allowMethod("SetNormalTexture", "SetPushedTexture", "SetHighlightTexture", "SetCheckedTexture")
