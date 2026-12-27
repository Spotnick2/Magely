-- ============================================================================
-- MagelyOptions.lua  -  Magely's pages in Esc > Options > AddOns (#107)
--
-- The widgets, the Mage's sheet and the "Edit instances" dialog are Buffy's
-- (Family/Settings.lua, ClassSheet.lua, InstancePicker.lua; Buffy
-- docs/FAMILY.md, "The shared settings layer"), so Magely shows the same sheet
-- Buffy does. This file is what stays Magely's: which pages there are, their
-- words, the rows Buffy's sheet doesn't have, and what each change does to
-- the window.
--
-- Two pages: "Magely" (the sheet, and what a left click in a group casts) and
-- "Window". They only read through the host and write through it, so every
-- write still goes through Magely_SetConfig / Magely_SetInstance
-- (MagelyConfig.lua). They hold no secure frame and cast nothing.
-- ============================================================================

local _, ns = ...

-- Said in chat already, by MagelyCompat.lua or MagelyFamily.lua.
if not Magely.API or not ns.mage then return end

local F, MAGE, host = ns.family, ns.mage, ns.host

-- ─── What a page reads and writes through ───────────────────────────────────

-- One rebuild per change, which re-reads every setting. Out of combat it
-- redraws the window, coalesced by the library, so saving twenty instances is
-- one rebuild. In combat nothing about the rows can change - they are secure
-- buttons - so a change made mid-fight takes effect when the library rebuilds
-- the visible window at combat end.
local function Rebuild()
    if Magely_ForceRebuild then Magely_ForceRebuild() end
end

-- What a change needs besides the rebuild. Each hook is Magely.lua's, looked up
-- guarded: the pages must save a setting even if the window failed to load.
local function ApplyAlpha()
    if Magely_ApplyAlpha then Magely_ApplyAlpha() end
end
-- The left click's spell is chosen at every pick; what a refresh renews is the
-- target already wired to the button for combat.
local function RefreshClicks()
    if Magely_ScheduleRefresh then Magely_ScheduleRefresh() end
end
-- Read at the next vendor visit; nothing on the window shows it.
local function Nothing() end
local EFFECTS = {
    autoBuyPowder = Nothing,
    powderTarget  = Nothing,
    frameAlpha    = ApplyAlpha,
    buffDuration  = RefreshClicks,
    groupMode     = RefreshClicks,
    groupMinCount = RefreshClicks,
    showSolo      = function(value)
        if Magely_OnSoloToggle then Magely_OnSoloToggle(value) end
        Rebuild()
    end,
}

-- Complete writes: the value, then what the window does about it.
function host.SetConfig(key, value)
    Magely_SetConfig(key, value)
    local effect = EFFECTS[key] or Rebuild
    effect(value)
end
function host.SetInstance(id, key, on)
    Magely_SetInstance(id, key, on)
    Rebuild()
end
host.Stores = ns.storesSetting
host.scope = "Settings are saved for this character."
host.icon = MAGE.icon

local O = F.Settings(host)
local categories = {}       -- the Settings categories: main, window

-- ─── The "Magely" page ──────────────────────────────────────────────────────

local GROUP_TIP = "What a left click on a group's Arcane Intellect row casts once you know Arcane "
    .. "Brilliance. Solo, it casts Arcane Intellect, and so does any right click. If you haven't learned "
    .. "Arcane Intellect, Arcane Brilliance is the only spell a click there can cast, for a powder, whatever "
    .. "you choose here. With no Arcane Powder in your bags, a left click casts Arcane Intellect if you've learned it. "
    .. "So does a click on the row when the only members missing the buff are too low level for Arcane Brilliance and one is in range."
local MIN_TIP = "With fewer than this, the left click casts Arcane Intellect instead, if you've learned it, "
    .. "without a powder. "
    .. "Only members within Arcane Intellect's 30-yard range whose buffs can be read count: those "
    .. "missing the buff, or with under 10 minutes of it left. Arcane Brilliance may reach someone "
    .. "farther away, who isn't counted. Neither is anyone too low level for Arcane Brilliance."
local SKIP_TIP = "On: a left click on a group's row casts Arcane Brilliance only when someone is missing "
    .. "the buff or has under 10 minutes of it left. Off: it recasts whenever you click, for an Arcane Powder each time. "
    .. "This covers only the row's own left click. A left click on a member in the row's list doesn't "
    .. "use it, and can still spend a powder when nobody needs the buff. With no Arcane Powder in your bags, "
    .. "the row's left click casts Arcane Intellect if you've learned it, even when nobody needs it."

local RESTOCK_TIP = "When you open a vendor who sells Arcane Powder, Magely buys enough to reach the target, once "
    .. "you know Arcane Brilliance and track the Intellect buff. It stops at your gold, your bag room and "
    .. "the vendor's stock, and says in chat how many more you have. While Buffy is loaded, Magely buys nothing, "
    .. "even with Buffy's own restocking off."

-- Arcane Brilliance learned without Arcane Intellect (a book, where the single is
-- trained): the library has no single to swap in, so Brilliance is the only spell
-- either button can cast, solo too, whatever the choice (r48's ClickSpells and
-- LeftForm; #112). The page says so while it is the case. Not "every click casts
-- it": the skip still leaves the row's left click empty when nobody needs it.
local function OnlyBrilliance()
    for _, def in ipairs(MAGE.defs) do
        if def.id == "intellect" then return def.hasGroup and not def.hasSingle end
    end
end
local ONLY_BRILLIANCE = "You know Arcane Brilliance but not Arcane Intellect, so Arcane Brilliance is the only spell a "
    .. "click on the Intellect row can cast, for an Arcane Powder, whatever you choose here. Skip unnecessary "
    .. "group recasts still applies to the row's left click."

-- Magely's own rows under the Mage's sheet: the window's inputs since
-- LibGroupBuffs r44 and r45 (Magely.lua passes them as buffDuration and
-- groupMin).
local function CastingRows(page)
    return function(col, list)
        local function Relayout() page.Relayout() end
        local function GroupForm() return host.Get("groupMode") ~= "never" or OnlyBrilliance() end
        O.Section(col, "Left click in a group")
        local box = O.Group(col)
        page.groupMode = O.Dropdown(box, "groupMode", "Arcane Brilliance", {
            { "always", "Whenever you click" },
            { "min", "When enough members need it" },
            { "never", "Never, single buffs only" },
        }, { tooltip = GROUP_TIP, onChange = Relayout, width = 220 })
        page.onlyBrilliance = O.Desc(box, ONLY_BRILLIANCE, { separator = false, gap = 0, shown = OnlyBrilliance })
        page.groupMinCount = O.Slider(box, "groupMinCount", "Members who must need it", {
            min = 1, max = 40, steps = 39, default = 3,
            format = function(v) return tostring(math.floor(v + 0.5)) end,
            shown = function() return host.Get("groupMode") == "min" end,
        })
        page.minNote = O.Desc(box, MIN_TIP, { separator = false, gap = 0,
            shown = function() return host.Get("groupMode") == "min" end })
        page.buffDuration = O.Check(box, "buffDuration", "Skip unnecessary group recasts",
            { tooltip = SKIP_TIP, shown = GroupForm })
        O.Desc(box, "In combat, a change here reaches the buttons after the fight.")
        list[#list + 1] = page.groupMode
        list[#list + 1] = page.groupMinCount
        list[#list + 1] = page.buffDuration

        -- The recipe's keys and words (MAGE.restock), Magely's rows (#57).
        local restock = MAGE.restock
        O.Section(col, "Vendor restocking")
        local shop = O.Group(col)
        list[#list + 1] = O.Check(shop, restock.enabledKey, restock.label,
            { tooltip = RESTOCK_TIP, onChange = Relayout })
        list[#list + 1] = O.Slider(shop, restock.targetKey, restock.targetLabel, {
            min = 1, max = 200, steps = 199, default = 80,
            format = function(v) return tostring(math.floor(v + 0.5)) end,
            shown = function() return host.Get(restock.enabledKey) == true end,
        })
        page.buffyNote = O.Desc(shop, "Buffy is loaded, so Magely buys nothing at vendors. Buffy's own "
            .. "restocking setting decides.", { separator = false, gap = 0, shown = ns.buffyLoaded })
    end
end

local function BuildMainPage()
    return O.NewPage("Magely", function(page, content)
        page.picker = F.InstancePicker(O, host, MAGE, page)
        local build = F.ClassSheet(O, host, MAGE, { picker = page.picker, extra = CastingRows(page) })
        return build(page, content)
    end, { title = "Magely " .. Magely.API.AddonVersion("Magely"), noClass = true })
end

-- ─── The "Window" page ──────────────────────────────────────────────────────

local function BuildWindowPage()
    return O.NewPage("Window", function(page, content)
        local list = {}
        local col = O.Column(content)
        col.frame:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)

        O.Section(col, "Visibility and controls")
        local controls = O.Group(col)
        for _, c in ipairs({
            { "showSolo", "Show while solo", "Keep the window open outside a party or raid. "
                .. "/magely hide still closes it." },
            { "lockFrame", "Lock window position", "Stop the window from being dragged by its header. "
                .. "/magely reset still recentres it, so a locked window can always be recovered." },
            { "showClickHints", "Show click hints", "Hovering a row says what each mouse button "
                .. "will cast, and on whom." },
        }) do
            list[#list + 1] = O.Check(controls, c[1], c[2], { tooltip = c[3] })
        end

        O.Section(col, "Layout")
        local layout = O.Group(col)
        list[#list + 1] = O.Dropdown(layout, "popoverSide", "Member list", {
            { "auto", "Automatic" }, { "left", "Left" }, { "right", "Right" },
        }, { tooltip = "The side of the window a group's member list opens on. Automatic picks the "
            .. "side with room." })
        list[#list + 1] = O.Slider(layout, "frameAlpha", "Opacity", {
            min = 0.20, max = 1, steps = 16, default = 0.96,
            format = function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end,
        })

        function page.Refresh() O.RefreshControls(list) end
        return function(width) return col:Layout(width) end
    end, { noClass = true })
end

-- ─── Registration and the way in ────────────────────────────────────────────

-- Called at login, on a Mage only (MagelyConfig.lua's events). The pages build
-- themselves on their first show. Retail's Settings framework only:
-- InterfaceOptions_AddCategory belongs to the UI this client replaced.
function ns.RegisterOptions()
    if categories.main or not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local main = Settings.RegisterCanvasLayoutCategory(BuildMainPage(), "Magely")
    Settings.RegisterAddOnCategory(main)
    categories.main = main
    if Settings.RegisterCanvasLayoutSubcategory then
        categories.window = Settings.RegisterCanvasLayoutSubcategory(main, BuildWindowPage(), "Window")
    end
end

-- With the Settings window already open, the page is selected in place:
-- OpenToCategory reopens the window, which drops a change still waiting for
-- Apply (a graphics setting, say). SelectCategory is Blizzard's own path for
-- that (Blizzard_SettingsPanel.lua:841).
function Magely_OpenConfig()
    local panel = rawget(_G, "SettingsPanel")
    if categories.main and panel and panel:IsShown() and type(panel.SelectCategory) == "function" then
        panel:SelectCategory(categories.main)
    elseif categories.main and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(categories.main:GetID())
    elseif DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(
            "|cff3fc7eb[Magely]|r Options are in Game Menu > Options > AddOns > Magely.")
    end
end

-- ─── Test seam ───────────────────────────────────────────────────────────────

Magely._testOptions = { O = O, host = host, categories = categories }
