-- ============================================================================
-- Magely Forever  –  Pally Power–style Mage buff manager
-- World of Warcraft: Forever 1.60.1  ·  /magely [show|hide|help]
--
-- Every removed/moved API goes through Magely.API (MagelyCompat.lua). The
-- buff engine and the window are LibGroupBuffs-1.0's, and what a Mage does is
-- Buffy's Mage recipe (Family/, through MagelyFamily.lua). This file puts them
-- together: the events, the slash commands and Magely's words.
--
-- Main frame rows (per group, per buff):
--   [Icon] [██████████████  2  27:54]   ← left-click = Arcane Brilliance, or
--                                          Arcane Intellect when Brilliance is
--                                          not known
--                                        ← right-click = single on 1st missing
--                                        ← mouseover = popover
--
-- Amplify Magic and Dampen Magic have no group form, so both clicks cast the
-- single spell. Each has its own mode for when its row appears, and both can
-- show at once.
-- ============================================================================

local _, ns = ...
local addonName = "Magely"

-- ─── Compat layer (MagelyCompat.lua, loaded first) ───────────────────────────
local API = Magely.API

-- MagelyCompat.lua has already said in chat why Magely cannot start if the
-- shared library is missing, and MagelyFamily.lua if its Mage rules are. Stop
-- here rather than building half an addon and failing further down, far from
-- the cause.
if not API or not ns.mage then return end

-- Buffy's Mage recipe, built for Magely by MagelyFamily.lua (#92): the buffs,
-- who each row covers, the spec look and the Arcane Powder footer.
local MAGE = ns.mage

local VERSION = API.AddonVersion(addonName)

-- ─── Sizes ───────────────────────────────────────────────────────────────────
-- The window is LibGroupBuffs' UI.lua; it sizes its own pools from the worst
-- roster the engine can produce. Magely decides one number: how many members a
-- popover lists, which is also how many pets share a pet row.
local MAX_MEMBERS = 8

-- The mage class icon, for a popover member whose class the client does not
-- report.
local MAGE_ICON = MAGE.icon

-- ─── Buff definitions ────────────────────────────────────────────────────────
--
-- The recipe's, built fresh for Magely: the engine writes into them (names,
-- hasSingle, hasGroup) when spells refresh. Spell IDs are the source of truth
-- and names are resolved from them at runtime; `duration` is only a seed for
-- the timer gradient, the real value learned from live auras
-- (MagelyConfig.lua, per client Interface).
local DEFS = MAGE.defs

-- The Arcane Intellect def, which the help text asks about.
local INTELLECT = DEFS[1]

-- ─── When a row appears ─────────────────────────────────────────────────────
--
-- Availability is the engine's: a row exists only for a spell the Mage knows,
-- and only if its checkbox is ticked. On top of that, Amplify and Dampen each
-- follow their own mode - always, when detected on the group, or by instance -
-- by the rule every class with modes shares (Family/Family.lua's ShowRule,
-- ns.isVisible). It is asked one buff at a time, so both rows can show at once.

-- ─── The buff engine (LibGroupBuffs-1.0's Engine.lua) ─────────────────────
--
-- Aura reads and the combat-secrecy cache, durations, the roster, group stats,
-- target picking, click mapping and UNIT_AURA filtering are shared with
-- Priestly and Wildly. The config accessors are looked up when called, so
-- MagelyConfig.lua can replace them and tests can install their own.
local engine = Magely.GB.Engine({
    defs       = DEFS,
    bucketSize = MAX_MEMBERS,           -- pets are split into popover-sized buckets
    showSolo      = function() return Magely_ShowSolo() end,
    trackPets     = function() return Magely_TrackPets() end,
    isBuffEnabled = function(defId) return Magely_IsBuffEnabled(defId) end,
    isVisible       = ns.isVisible,
    membersFor      = MAGE.membersFor,    -- Intellect skips hunter and warlock pets
    learnDuration   = function(spell, secs) Magely_LearnDuration(spell, secs) end,
    learnedDuration = function(spell) return Magely_GetLearnedDuration(spell) end,
})

-- The shared rules read auras through the engine (MagelyFamily.lua), which is
-- built after them.
Magely.engine = engine

local ST_HAS     = Magely.GB.STATES.HAS
local ST_MISSING = Magely.GB.STATES.MISSING
local ST_UNKNOWN = Magely.GB.STATES.UNKNOWN

-- Resolve localized names and what this mage knows. Rerun on SPELLS_CHANGED
-- and talent changes: what a mage knows changes as they level. The recipe's
-- refresh re-reads the spec, which the window asks for on every rebuild - in a
-- raid, every aura burst - while it only changes when spells do.
local function RefreshSpellData()
    engine:RefreshSpells()
    MAGE.refresh()
end

local function ClickSpells(def) return engine:ClickSpells(def) end
local function ActiveDefs(groups, ord) return engine:ActiveDefs(groups, ord) end
local function PickTarget(...) return engine:PickTarget(...) end
local function AuraEventIsRelevant(unit, updateInfo)
    return engine:AuraEventIsRelevant(unit, updateInfo)
end

-- ─── State ───────────────────────────────────────────────────────────────────
local g_IsMage = false
-- Settings writes go through MagelyConfig's single write path. Guarded: if
-- MagelyConfig failed to load, a bare call would throw from a drag or a
-- refresh instead of quietly doing nothing.
local function SetConfig(key, value)
    if Magely_SetConfig then Magely_SetConfig(key, value) end
end

-- ─── The window (LibGroupBuffs-1.0's UI.lua) ─────────────────────────────────
--
-- Rows, popover, clicks, dragging, the ticker and what combat defers are shared
-- with Priestly and Wildly. The recipe supplies the spec's title, icon and
-- colours and the reagent, Magely the config. WHEN the window opens is the
-- library's too, through the policy object built below; the events and slash
-- commands below call the ui's methods.
local ui = Magely.GB.UI({
    engine  = engine,                   -- owner is the instance's: GB.UI fills it in
    title   = "|cff3fc7ebMagely|r",
    version = VERSION,
    minimizable = true,
    appearance = MAGE.appearance,
    unknownClassIcon = MAGE_ICON,
    footerItems = MAGE.footerItems,
    alpha       = function() return Magely_GetFrameAlpha and Magely_GetFrameAlpha() or 0.96 end,
    -- `Magely_FrameLocked and` is not decoration: if MagelyConfig fails to
    -- load, calling a nil global would throw - silently, errors are off by
    -- default here - and kill the drag. Short-circuiting leaves the window
    -- draggable, which is the safe way to be wrong.
    locked      = function() return Magely_FrameLocked and Magely_FrameLocked() or false end,
    popoverSide = function() return Magely_PopoverSide and Magely_PopoverSide() or "auto" end,
    showClickHints = function() return not Magely_ShowClickHints or Magely_ShowClickHints() end,
    -- What a left click on a group's Intellect row may cast (#107). Asked at
    -- every pick. Solo it is Arcane Intellect whatever these say.
    buffDuration = function() return Magely_BuffDuration ~= nil and Magely_BuffDuration() end,
    groupMin     = function() if Magely_GroupMin then return Magely_GroupMin() end end,
    -- With no Arcane Powder left, that click casts Arcane Intellect (r52, #124).
    -- The library asks on RefreshFooter, which BAG_UPDATE below calls directly.
    groupReagentCount = MAGE.groupReagentCount,
    getPos = function()
        if not MagelyDB then return nil, "MagelyDB was nil" end
        if not MagelyDB.pos then return nil, "MagelyDB.pos was nil" end
        return MagelyDB.pos
    end,
    setPos     = function(pos) SetConfig("pos", pos) end,
    setVisible = function(visible) SetConfig("visible", visible) end,
    onMinimizeDeferred = function(_, minimized)
        DEFAULT_CHAT_FRAME:AddMessage("|cff3fc7eb[Magely]|r The window "
            .. (minimized and "minimizes" or "restores") .. " when you leave combat.")
    end,
    -- The window parents secure buttons, so in combat the client refuses to
    -- hide it. Every way of closing - the X button, /magely hide, the toggle -
    -- lands here, so none of them looks ignored. Since r27 the window's own
    -- closes do too (the group emptied, "show when solo" unticked), with
    -- `manual` false. The two are worded apart on purpose: after an automatic
    -- close the player's X is answered again in the same fight, and the same
    -- line twice would read as a glitch (LibGroupBuffs#45).
    onCloseDeferred = function(_, manual)
        if manual then
            DEFAULT_CHAT_FRAME:AddMessage("|cff3fc7eb[Magely]|r The window closes when you leave combat.")
        else
            DEFAULT_CHAT_FRAME:AddMessage("|cff3fc7eb[Magely]|r Nothing to show here now:"
                .. " the window closes itself when you leave combat.")
        end
    end,
})

-- When the window opens itself, and when it must not. Magely still owns its
-- events, its slash commands and its class; this decides what each of them
-- means for the window. It lived here, in Priestly and in the third addon as
-- three near-identical copies, and the copies produced six defects - each
-- found in one, fixed there, and left standing in the others
-- (LibGroupBuffs#22).
local vis = Magely.GB.Visibility({
    ui            = ui,
    isMyClass     = function() return g_IsMage end,
    showSolo      = function() return Magely_ShowSolo() end,
    getPreference = function()
        if not MagelyDB then return nil end
        return MagelyDB.visible
    end,
    setPreference = function(v) SetConfig("visible", v) end,
})
Magely.visibility = vis     -- the reopen gate asks it (MagelyFamily.lua)

-- Refusal memory (LibGroupBuffs r39, #97). When the client refuses a buff cast
-- out of combat with "A more powerful spell is already active" (say, a top-up
-- on a member whose Arcane Intellect is a higher rank from another mage),
-- whether from the window, an action bar or a macro, the row's click-time
-- target skips that member for a while. The library learns it from these
-- events, so each one goes to it whole, from a frame of its own: the main
-- handler below passes on only two arguments. Registered at a Mage's login.
-- Its handler is below, beside the aura latch it shares.
local refusalFrame = CreateFrame("Frame")

-- ─── Global hooks for MagelyConfig.lua ──────────────────────────────────────

function Magely_ScheduleRefresh()
    ui:ScheduleRefresh()
end

-- Force a full rebuild (used when config changes affect layout, and on every
-- zone change, where a row can appear by instance). Only of a window that is
-- open, or one that would open by itself: ui:Open shows the window and
-- records it as visible, so rebuilding a closed one would undo the player's
-- close for a settings change or a zone-in.
--
-- A window that closed ITSELF because nothing had a row - Intellect untracked
-- and Amplify set to "by instance", say, until zoning into a checked instance
-- - is not a close the player asked for, so the next change that could give it
-- rows reopens it.
--
-- In combat: an open window is left to the library, which rebuilds it at
-- combat end. A closed one that would open has nothing recorded for combat
-- end to act on, so it asks ui:Open, which remembers a show made under
-- lockdown and carries it out when the fight ends.
-- Something may have given the window rows, or taken them away: a setting, a
-- spell learned, a tank appearing, an aura landing. The library decides what
-- that means for a window that is open, one the player closed, and one that
-- closed itself for want of rows.
function Magely_ForceRebuild()
    vis:ContentChanged()
end

-- Called when the solo checkbox is toggled in config. Not refused in combat:
-- ui:Open and ui:Close both remember what was asked and carry it out when the
-- fight ends, so ticking the box mid-fight is honoured rather than lost.
function Magely_OnSoloToggle(enabled)
    vis:SoloToggled(enabled)
end

function Magely_ApplyAlpha()
    ui:ApplyAppearance()
end

-- What a relevant aura change means for the window is the shared rule's
-- (Family/Family.lua's AuraAction, Buffy #128): refresh an open one, and for a
-- closed one, only when it would open by itself and a learned, enabled buff in
-- detect mode could give it a row. UNIT_AURA is the noisiest event there is,
-- and every update or removal counts as relevant, since those arrive without a
-- spell to filter on: before that gate, each one was a full rebuild of the
-- hidden window. A burst that does pass costs one rebuild (ui:Open coalesces
-- since LibGroupBuffs r14, #22).
--
-- The latch stays Magely's. Auras cannot be read in combat, so "latch" is
-- remembered and checked once when the fight ends (#91, Buffy's fix from
-- 8e25929). A flag, not a queue, and a later event with nothing to do doesn't
-- clear it. The check is vis:ContentChanged(), so a close the player made
-- still wins and an aura gone by then opens nothing.
local auraRecheckPending = false

-- The casts too (#126, Buffy #163). While the game hides auras, the player's own
-- cast is the only sign that Amplify or Dampen is on somebody. The library hears
-- it first and refreshes an open window itself; the shared F.CastAction says
-- whether a closed one may have a row now.
refusalFrame:SetScript("OnEvent", function(_, event, ...)
    ui:RefusalEvent(event, ...)
    if event ~= "UNIT_SPELLCAST_SUCCEEDED" or not g_IsMage then return end
    local unit, _, spellID = ...
    local action = ns.castAction(unit, spellID, ui:IsVisible(), InCombatLockdown())
    if action == "latch" then
        auraRecheckPending = true
    elseif action == "reopen" then
        vis:ContentChanged()
    end
end)

local function Say(text) DEFAULT_CHAT_FRAME:AddMessage("|cff3fc7eb[Magely]|r " .. text) end

-- ─── A vendor visit (#57) ────────────────────────────────────────────────────
-- Buffy's buyer (Buffy.lua at 776093e, Buffy #130). Magely gathers the facts
-- through LibGroupBuffs r49 (gold, unknown when the client hides it; the bag
-- room in parts; the vendor's per-purchase limit), Family/'s F.PlanRestock
-- decides what to buy, and Magely makes the calls, keeps one pending record per
-- item and says what arrived. Which items, and the settings' keys, are the
-- recipe's (MAGE.restock): Arcane Powder, once Arcane Brilliance is learned and
-- the Intellect buff is tracked.

-- [itemID] = { before, requested }. The record is also the guard against buying
-- twice, so it lives until everything arrived or its own timeout.
local pendingRestock = {}
local RESTOCK_TIMEOUT = 10

-- A record settles once everything requested has arrived, or at its timeout with
-- whatever did arrive. Until then a bag update (any bag, any reason) leaves it
-- be. The report is what the bags gained, not what Magely bought: the client
-- doesn't say which purchase an item came from, and one made by hand meanwhile
-- is in the same count (Codex on #114).
local function SettleRestock(itemID, record, timedOut)
    local gained = API.CountItem(itemID) - record.before
    if gained < record.requested and not timedOut then return end
    pendingRestock[itemID] = nil
    if gained > 0 then
        Say("Restock: " .. gained .. " more " .. (MAGE.restock.names[itemID] or "reagents") .. " in your bags.")
    end
end

local function ReportRestock()
    for itemID, record in pairs(pendingRestock) do SettleRestock(itemID, record, false) end
end

local function RestockReagents()
    local restock, db = MAGE.restock, MagelyDB
    if type(db) ~= "table" or db[restock.enabledKey] ~= true or ns.buffyLoaded() ~= false then return end
    local wanted = {}
    for _, itemID in ipairs(restock.items()) do wanted[itemID] = true end
    local offers = {}
    for index = 1, API.MerchantItemCount() do
        local itemID, info = API.MerchantItem(index)
        if itemID and wanted[itemID] and not pendingRestock[itemID] then
            local partial, empty, stackSize = API.BagRoom(itemID)
            offers[#offers + 1] = { index = index, itemID = itemID, info = info,
                count = API.CountItem(itemID), partial = partial, empty = empty, stackSize = stackSize,
                maxPerCall = API.MerchantItemMaxStack(index) }
        end
    end
    if #offers == 0 then return end
    local plan = ns.family.PlanRestock({ target = db[restock.targetKey], money = API.Money(), offers = offers })
    for _, item in ipairs(plan) do
        local itemID, before, bought = item.itemID, API.CountItem(item.itemID), 0
        -- A call that raises a Lua error ends this item's purchase. A refusal the
        -- client reports afterwards ("Internal Bag Error") doesn't stop the later
        -- calls: the record then settles on what arrives.
        for _, n in ipairs(item.calls) do
            if not API.BuyMerchantItem(item.index, n) then break end
            bought = bought + n
        end
        if bought > 0 then
            local record = { before = before, requested = bought }
            pendingRestock[itemID] = record
            -- This purchase's own timeout: a timer whose record was settled, or
            -- replaced by a newer purchase, does nothing.
            C_Timer.After(RESTOCK_TIMEOUT, function()
                if pendingRestock[itemID] == record then SettleRestock(itemID, record, true) end
            end)
        end
    end
end

-- ─── Events ──────────────────────────────────────────────────────────────────

-- RegisterEvent throws on an unknown event name on this client, so every
-- registration goes through the bridge, which reports what it skipped rather
-- than leaving a handler silently dead. The TBC build also listened to the
-- combat log, INSPECT_READY and CHAT_MSG_ADDON for its cooldown pane; the
-- first cannot even be registered here (a forbidden action), and the pane is
-- not part of Magely: it is being built in Buffy (#75).
local evtFrame = CreateFrame("Frame", "MagelyEvents")
Magely.RegisterEvents(evtFrame, "PLAYER_LOGIN")

-- Everything else waits for a Mage's login (#116): another class is never called
-- for an aura, a cast, a bag or a vendor. A new event goes here, not at file scope.
local function RegisterGameplayEvents()
    Magely.RegisterEvents(evtFrame,
        "READY_CHECK",
        "UNIT_AURA",
        "UNIT_PET",
        "RAID_ROSTER_UPDATE",
        "GROUP_ROSTER_UPDATE",
        -- The client saying you JOINED, rather than us inferring it from the
        -- roster changing. It fires: Blizzard's own UI for this build registers
        -- and acts on it (Blizzard_DamageMeter/DamageMeter.lua:78,
        -- Blizzard_QuickJoin/QuickJoin.lua:19, in C:/Projects/WoW/wow-ui-source).
        -- The roster heuristic stays as the fallback anyway - it costs nothing
        -- and covers every join we can see for ourselves.
        "GROUP_JOINED",
        "PLAYER_TALENT_UPDATE",
        "ACTIVE_TALENT_GROUP_CHANGED",
        "PLAYER_REGEN_ENABLED",
        "BAG_UPDATE",
        "SPELLS_CHANGED",
        "MERCHANT_SHOW",
        "BAG_UPDATE_DELAYED")
    Magely.RegisterEvents(refusalFrame, unpack(ui:RefusalEvents()))
end

evtFrame:SetScript("OnEvent", function(self, event, arg1, arg2)
    if event == "PLAYER_LOGIN" then
        local _, cls = UnitClass("player")
        g_IsMage = (cls == "MAGE")
        -- Class-specific: on anyone else Magely builds nothing and says nothing.
        if not g_IsMage then return end
        RegisterGameplayEvents()

        Magely_EnsureDefaults()
        if MagelyDB.visible == nil then SetConfig("visible", true) end

        -- Resolve localized spell names and what this mage knows before
        -- anything reads DEFS. Init applies the colours and opacity.
        RefreshSpellData()
        ui:Init()

        -- Auto-open in a group (or solo mode) - unless the window was
        -- deliberately closed, which is a preference that should survive a
        -- reload.
        -- A new session: whatever we saw before this login is not something
        -- we have seen in it. Said out loud rather than left to the file being
        -- re-executed, because that is what makes the rule true rather than
        -- incidentally true.
        -- A new session, and the auto-open decision with it: in a group or
        -- solo mode, and never over a window the player closed.
        vis:Login()

        DEFAULT_CHAT_FRAME:AddMessage(
            "|cff3fc7eb[Magely]|r Loaded. Auto-opens when you join a group. " ..
            "Type |cffffffff/magely help|r for commands. " ..
            "Type |cffffffff/magely config|r for options.")
        return
    end

    if not g_IsMage then return end

    if event == "READY_CHECK" then
        vis:ReadyCheck()

    elseif event == "UNIT_AURA" then
        -- First, whatever the window does: it also clears the cast refusals the
        -- library remembers (r48). It checks against every def, not only the
        -- visible ones: an Amplify landing on somebody is what makes its row
        -- appear in detect mode.
        if AuraEventIsRelevant(arg1, arg2) then
            local action = ns.auraAction(arg1, ui:IsVisible(), InCombatLockdown())
            if action == "refresh" then
                ui:ScheduleRefresh()
            elseif action == "latch" then
                auraRecheckPending = true
            elseif action == "reopen" then
                vis:ContentChanged()
            end
        end

    elseif event == "UNIT_PET" then
        -- Pet summoned or dismissed: rebuild to add/remove pet rows. Prune
        -- first, so a pet that left drops its cache and any refusal the
        -- library holds for it (r39, #97): one back within 30 s starts clean.
        engine:PruneCache()
        ui:ScheduleRefresh()

    elseif event == "GROUP_JOINED" then
        vis:GroupJoined()

    elseif event == "RAID_ROSTER_UPDATE" or event == "GROUP_ROSTER_UPDATE" then
        -- Unit tokens are reassigned.
        engine:PruneCache()
        -- The host's own caches first, then the decision: the library
        -- reads the roster to make it, so anything that must be
        -- invalidated has to be invalidated before the call.
        vis:RosterChanged()

    elseif event == "PLAYER_TALENT_UPDATE" or event == "SPELLS_CHANGED"
        or event == "ACTIVE_TALENT_GROUP_CHANGED"
    then
        -- Newly learned spells change which rows exist, how they cast, the
        -- spec look and the reagent. In combat only the counts and colours can
        -- move; the rebuild follows the fight. A window that is not open may
        -- have closed itself for want of a known spell - the spellbook can
        -- arrive after PLAYER_LOGIN - so it opens now if it would have opened
        -- then.
        RefreshSpellData()
        ui:ApplyAppearance()
        -- A rebuild: what a respec or a new spell changes is which rows
        -- exist, and the library decides whether a closed window should come
        -- back for them. In combat an open window can only move its counts,
        -- and the rebuild follows the fight.
        if ui:IsVisible() and InCombatLockdown() then
            ui:RefreshFooter()
        else
            vis:ContentChanged()
        end

    elseif event == "PLAYER_REGEN_ENABLED" then
        -- What combat deferred - a close, a drag, a rebuild, a show.
        ui:OnCombatEnd()
        -- Its rebuild comes 0.2 s later. Powder spent or looted in the fight
        -- rewires the click now, so a pull before then has the right spell (#124).
        if ui:IsVisible() then ui:RefreshFooter() end
        -- Then an aura that landed on a closed window during the fight, now
        -- that the auras can be read: after OnCombatEnd, so the check sees the
        -- window as the fight left it, a deferred close included.
        if auraRecheckPending then
            auraRecheckPending = false
            vis:ContentChanged()
        end

    elseif event == "BAG_UPDATE" then
        -- Directly, never from a timer: a pull right after the last powder must
        -- find the row already wired to Arcane Intellect (#124).
        if ui:IsVisible() then ui:RefreshFooter() end

    elseif event == "MERCHANT_SHOW" then
        RestockReagents()

    elseif event == "BAG_UPDATE_DELAYED" then
        ReportRestock()
    end
end)

-- ─── Spell report ────────────────────────────────────────────────────────────
-- The names Magely matches auras against, as this client gave them, printed
-- at the end of /magely help. It is the one diagnostic that settles a
-- non-English report (#48): a name still on its English fallback reads as
-- missing on everyone. The library answers with data (Engine:SpellReport);
-- the wording is Magely's, after Priestly's.
local FROM_NOTE = {
    resolved   = "",
    remembered = " (remembered)",
    fallback   = " |cffff6666(UNRESOLVED - English name)|r",
    unknown    = " (provenance unknown)",
}

local function LiveLibraryMinor()
    local lib, live = LibStub("LibGroupBuffs-1.0", true)
    if not live then return "?" end
    if lib.ready ~= live then
        return tostring(live) .. " (incomplete; r" .. tostring(lib.ready) .. " complete)"
    end
    return live
end

local function PrintSpellReport()
    if not DEFAULT_CHAT_FRAME then return end
    local report = engine:SpellReport()
    Say("Spell names, as this client gave them:")
    DEFAULT_CHAT_FRAME:AddMessage(string.format("  locale %s, game build %s, Magely %s, library r%s",
        tostring(report.locale), tostring(API.ClientBuild and API.ClientBuild() or "?"),
        tostring(VERSION), tostring(LiveLibraryMinor())))
    for _, entry in ipairs(report) do
        for _, form in ipairs(entry.forms) do
            DEFAULT_CHAT_FRAME:AddMessage(string.format("  %-9s %-6s %s%s%s",
                entry.id, form.role, tostring(form.name),
                FROM_NOTE[form.from] or "", form.known and "" or " - not learned"))
        end
    end
    for _, r in ipairs(report.ranks or {}) do
        DEFAULT_CHAT_FRAME:AddMessage(string.format(
            "  |cffff6666rank unreadable|r  %s  - the client says \"%s\"",
            tostring(r.name), tostring(r.subtext)))
    end
    if (report.unresolved or 0) > 0 then
        DEFAULT_CHAT_FRAME:AddMessage("  |cffff6666" .. report.unresolved
            .. " name(s) could not be read from the client.|r Buffs Magely cannot name are "
            .. "read as missing on everyone. Please report this with the lines above.")
    end
    -- r34: forms built by an older copy of the library, whose names may be
    -- either. Counted apart so they are said rather than hidden in a zero.
    if (report.unknown or 0) > 0 then
        DEFAULT_CHAT_FRAME:AddMessage("  " .. report.unknown .. " name(s) of unknown origin "
            .. "(built by an older copy of the library, so English or this client's).")
    end
end

-- ─── Slash commands ──────────────────────────────────────────────────────────


SLASH_MAGELY1 = "/magely"
SlashCmdList["MAGELY"] = function(msg)
    local cmd = strtrim(msg or ""):lower()

    -- Class-specific: on anyone else there is no window to show and nothing
    -- to save, so say that once rather than building frames for nothing.
    if not g_IsMage then
        Say("Magely manages Mage buffs; it does nothing on this character.")
        return
    end

    if cmd == "help" then
        Say("Commands:")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/magely|r            toggle window")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/magely show|r       force open")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/magely hide|r       close")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/magely config|r     open the options")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/magely reset|r      reset window position")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/magely pos|r        why the window is where it is")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/magely help|r       this message")
        -- Describe the mapping that is actually live: without Arcane
        -- Brilliance left-click is single-target.
        Say("Main frame rows:")
        if INTELLECT.hasGroup then
            -- Without the single learned the library casts Brilliance on either
            -- button, whatever the settings and solo too (#112).
            local onlyGroup = not INTELLECT.hasSingle
            local min = Magely_GroupMin and Magely_GroupMin()
            if onlyGroup then min = nil end
            local left = "Arcane Brilliance in a group, Arcane Intellect solo"
            if onlyGroup then
                left = "only Arcane Brilliance, for a powder, solo too: Arcane Intellect isn't learned"
            elseif min == 0 then
                left = "Arcane Intellect (set to single buffs only)"
            elseif min then
                left = "Arcane Brilliance in a group when " .. min .. " or more need it, else Arcane Intellect"
            end
            DEFAULT_CHAT_FRAME:AddMessage("  Left-click   " .. left .. " (Intellect row); Amplify/Dampen on their rows")
            if min ~= 0 and Magely_BuffDuration and Magely_BuffDuration() then
                DEFAULT_CHAT_FRAME:AddMessage("               skips a group recast nobody needs (this click only, not the popover's)")
            end
            if not onlyGroup and min ~= 0 then
                DEFAULT_CHAT_FRAME:AddMessage("               with no Arcane Powder: Arcane Intellect, needed or not")
            end
            if not onlyGroup and min ~= 0 then
                DEFAULT_CHAT_FRAME:AddMessage("               when only members too low for Arcane Brilliance miss it: Arcane Intellect on one in range")
            end
            DEFAULT_CHAT_FRAME:AddMessage(onlyGroup and "  Right-click  only Arcane Brilliance too, for a powder"
                or "  Right-click  single buff on the first person missing it")
        else
            DEFAULT_CHAT_FRAME:AddMessage("  Left-click   buff the first person missing it")
            DEFAULT_CHAT_FRAME:AddMessage("  Right-click  same (no Arcane Brilliance known yet)")
        end
        if INTELLECT.hasSingle then
            DEFAULT_CHAT_FRAME:AddMessage("               in combat, someone revived during the fight comes first (not checked in game yet)")
        end
        DEFAULT_CHAT_FRAME:AddMessage("  Mouseover    open per-member popover")
        DEFAULT_CHAT_FRAME:AddMessage("  Count = without the buff: red alive / muted red from memory / grey dead / white offline")
        DEFAULT_CHAT_FRAME:AddMessage("  Header -/+   minimize/restore (this session; waits for combat to end)")
        Say("Popover:")
        DEFAULT_CHAT_FRAME:AddMessage("  Left/Right   buff that person")
        if INTELLECT.hasGroup and not INTELLECT.hasSingle then
            DEFAULT_CHAT_FRAME:AddMessage("               for Intellect, either can only cast Arcane Brilliance, for a powder")
        elseif INTELLECT.hasGroup and not (Magely_GroupMin and Magely_GroupMin() == 0) then
            DEFAULT_CHAT_FRAME:AddMessage("               in a group, left can cast Arcane Brilliance and spend a powder, needed or not")
        end
        DEFAULT_CHAT_FRAME:AddMessage("  R = green (in range) / yellow (out of range) / grey (offline)")
        DEFAULT_CHAT_FRAME:AddMessage("  Timer = green >50% / yellow 10-50% / red <10%")
        DEFAULT_CHAT_FRAME:AddMessage("  LOW = too low level for every rank you know / DEAD = dead without the buff")
        DEFAULT_CHAT_FRAME:AddMessage("  ? beside the class icon = spell range unknown")
        DEFAULT_CHAT_FRAME:AddMessage("  ? instead of a timer = can't be read now: no reading yet, and you haven't cast it on them (casting it on one pet doesn't count)")
        DEFAULT_CHAT_FRAME:AddMessage("  Grey timer = can't be read now: estimated from your own cast, and a dispel can end it sooner")
        Say("Vendors:")
        local restock, db = MAGE.restock, MagelyDB or {}
        DEFAULT_CHAT_FRAME:AddMessage(db[restock.enabledKey] ~= true
            and "  Arcane Powder isn't bought for you (turn it on in /magely config)"
            or "  buys Arcane Powder up to " .. tostring(db[restock.targetKey]) .. ", once you know Arcane Brilliance")
        DEFAULT_CHAT_FRAME:AddMessage(ns.buffyLoaded()
            and "  Buffy is loaded, so Magely buys nothing: Buffy's own restocking setting decides"
            or "  While Buffy is loaded, Magely buys nothing, even with Buffy's restocking off")
        PrintSpellReport()

    elseif cmd == "config" or cmd == "options" or cmd == "settings" or cmd == "opt" then
        if Magely_OpenConfig then Magely_OpenConfig() end

    elseif cmd == "reset" then
        if ui:ResetPosition() then
            Say("Window position reset.")
        else
            -- Re-anchoring the window is blocked in combat: it parents secure
            -- buttons, so the move waits.
            Say("Window position reset - it moves when combat ends.")
        end
        -- Reset deliberately ignores the lock, so a locked window dragged
        -- somewhere unreachable can always be recovered. The trap is what
        -- comes next: centred AND still locked reads exactly like "the
        -- position is not saved".
        if Magely_FrameLocked and Magely_FrameLocked() then
            Say("|cffffcc00The window is locked|r - untick " ..
                "|cffffffffLock window position|r in |cffffffff/magely config|r to move it.")
        end

    elseif cmd == "pos" then
        -- Diagnostic for "the window does not remember where I put it".
        local p = MagelyDB and MagelyDB.pos
        Say("position diagnostic:")
        DEFAULT_CHAT_FRAME:AddMessage("  saved: " .. (p and string.format(
            "%s/%s  %.1f, %.1f", tostring(p.point), tostring(p.relPoint),
            tonumber(p.x) or 0/0, tonumber(p.y) or 0/0) or "|cffff6666nothing saved|r"))
        local restore = ui:RestoreInfo()
        DEFAULT_CHAT_FRAME:AddMessage("  last restore: " .. tostring(restore.log))
        if restore.skips > 0 then
            DEFAULT_CHAT_FRAME:AddMessage(string.format(
                "    (%d refresh%s since, which leave the position alone)",
                restore.skips, restore.skips == 1 and "" or "es"))
        end
        local main = ui:MainFrame()
        if main then
            local pt, rel, relPt, x, y = main:GetPoint()
            DEFAULT_CHAT_FRAME:AddMessage(string.format(
                "  frame now: %s/%s  %.1f, %.1f  (relativeTo %s)",
                tostring(pt), tostring(relPt), tonumber(x) or 0/0, tonumber(y) or 0/0,
                rel and (rel.GetName and rel:GetName() or "unnamed") or "nil"))
        else
            DEFAULT_CHAT_FRAME:AddMessage("  frame now: |cffff6666not built|r")
        end
        DEFAULT_CHAT_FRAME:AddMessage("  locked: " ..
            tostring(Magely_FrameLocked and Magely_FrameLocked() or false))

    elseif cmd == "hide" or cmd == "close" then
        ui:Close(true)      -- onCloseDeferred says so if combat refuses it

    elseif cmd == "show" then
        SetConfig("visible", true)
        ui:Update()

    else
        if ui:IsVisible() then
            ui:Close(true)
        else
            SetConfig("visible", true)
            ui:Update()
        end
    end
end

-- ─── Test seam ───────────────────────────────────────────────────────────────
-- Harmless in game; tests/ reaches the file-locals through this.

Magely._test = {
    DEFS             = DEFS,
    RefreshSpellData = RefreshSpellData,
    ClickSpells      = ClickSpells,
    ActiveDefs       = ActiveDefs,
    PickTarget       = PickTarget,
    mage             = MAGE,
    IsVisible        = ns.isVisible,
    AuraEventIsRelevant = AuraEventIsRelevant,
    FooterItems      = MAGE.footerItems,
    Appearance       = MAGE.appearance,
    MAGE_ICON        = MAGE_ICON,
    states           = { HAS = ST_HAS, MISSING = ST_MISSING, UNKNOWN = ST_UNKNOWN },
    engine           = engine,
    ui               = ui,
    isMage           = function() return g_IsMage end,
    UpdateUI         = function() return ui:Update() end,
    UpdatePopover    = function(...) return ui:UpdatePopover(...) end,
    PopoverSide      = function(row) return ui:PopoverSide(row) end,
    ShowClickHint    = function(row) return ui:ShowClickHint(row) end,
    rows             = function() return ui.rows end,
    popRows          = function() return ui.popRows end,
    mainFrame        = function() return ui.main end,
    popFrame         = function() return ui.pop end,
    eventFrame       = function() return evtFrame end,
    CloseUI          = function(...) return ui:Close(...) end,
    RefreshTimers    = function() return ui:RefreshTimers() end,
    RefreshFooter    = function() return ui:RefreshFooter() end,
    -- The footer's buttons are anonymous; find one by the item it shows.
    footerButton     = function(itemID)
        for _, btn in ipairs(ui.footerBtns) do
            if btn._itemID == itemID and btn:IsShown() then return btn end
        end
    end,
}
