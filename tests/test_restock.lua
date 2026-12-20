-- Vendor restocking (#57): Magely's buyer over Family/'s F.PlanRestock and
-- LibGroupBuffs r49's merchant facts. The cases are Buffy's tests/test_merchant.lua
-- (776093e) for the Mage, who has one reagent, plus the rule that Magely buys
-- nothing while Buffy is loaded. What the plan does with two items sharing gold
-- and bag slots is tested in Buffy and with Priestly's two candles.
dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T = H.loadAddon()

local POWDER = 17020

local function shop(price, stock, pack, itemID)
    WoW.merchantItems = { { itemID = itemID or POWDER, price = price, numAvailable = stock or -1,
        stackCount = pack or 1, isPurchasable = true } }
end

-- A logged-in mage at a vendor with powder, 20 in the bags, restocking on. A
-- purchase an earlier case left pending is timed out first: the record outlives
-- a reset of the mock client, as it would a visit.
local function visit(known)
    WoW.itemCounts = {}
    WoW.flushTimers(11)
    WoW.reset()
    WoW.addonsLoaded = {}
    MagelyDB = nil
    H.TeachSpells(known or { "INT_SINGLE", "INT_GROUP" })
    WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = "MAGE" })
    WoW.dispatch("PLAYER_LOGIN")
    WoW.flushTimers()
    MagelyDB.autoBuyPowder = true
    WoW.money = 100000
    WoW.itemCounts[POWDER] = 20
    shop(100)
    WoW.messages = {}
end
local function open() WoW.dispatch("MERCHANT_SHOW") end
local function bags(count)
    WoW.itemCounts[POWDER] = count
    WoW.dispatch("BAG_UPDATE_DELAYED")
end
local function calls()
    local q = {}
    for _, p in ipairs(WoW.purchases) do q[#q + 1] = p.quantity end
    return table.concat(q, ",")
end
local function total()
    local n = 0
    for _, p in ipairs(WoW.purchases) do n = n + p.quantity end
    return n
end
local function said(text)
    local n = 0
    for _, m in ipairs(WoW.messages) do if m:find(text, 1, true) then n = n + 1 end end
    return n
end

H.eq(T.mage.restock.items()[1], nil, "a mage who knows nothing needs no powder")

------------------------------------------------------------
-- What is bought
------------------------------------------------------------

visit()
MagelyDB.autoBuyPowder = false
open()
H.eq(calls(), "", "off, which is the default: nothing is bought")

visit()
open()
H.eq(total(), 60, "20 in the bags, a target of 80: 60 are bought")
H.eq(calls(), "20,20,20", "in calls of the vendor's limit, since one call over it buys nothing")
H.eq(said("Restock:"), 0, "asking is not reported")
bags(80)
H.eq(said("Restock: 60 more Arcane Powder in your bags."), 1, "what arrived is")
WoW.dispatch("BAG_UPDATE_DELAYED")
WoW.flushTimers(11)
H.eq(said("Restock:"), 1, "once")
open()
H.eq(total(), 60, "at the target, the next visit buys nothing")

visit()
MagelyDB.powderTarget = 35
open()
H.eq(total(), 15, "the target is the player's")

visit({ "INT_SINGLE" })
open()
H.eq(calls(), "", "without Arcane Brilliance, powder is no use")
visit()
MagelyDB.trackIntellect = false
open()
H.eq(calls(), "", "nor with the Intellect buff untracked")

-- Brilliance learned in the session counts from then on.
visit({ "INT_SINGLE" })
WoW.Know(H.SPELL.INT_GROUP, H.NAME.INT_GROUP)
WoW.dispatch("SPELLS_CHANGED")
open()
H.eq(total(), 60, "Brilliance just learned: the next vendor sells its powder")

------------------------------------------------------------
-- What stops it
------------------------------------------------------------

for _, case in ipairs({
    { "another reagent's vendor", function() shop(100, -1, 1, 17056) end, 0 },
    { "a vendor with nothing to sell", function() WoW.merchantItems = {} end, 0 },
    { "sold out", function() shop(100, 0) end, 0 },
    { "seven in stock", function() shop(100, 7) end, 7 },
    { "gold for five", function() WoW.money = 550 end, 5 },
    { "no gold", function() WoW.money = 0 end, 0 },
    { "full bags, but room on the stack", function() WoW.bagFree[0] = 0; WoW.itemCounts[POWDER] = 12 end, 8 },
    { "full bags and full stacks", function() WoW.bagFree[0] = 0 end, 0 },
    { "one empty slot", function() WoW.bagFree[0] = 1 end, 20 },
    { "a price in something other than gold", function() WoW.merchantItems[1].hasExtendedCost = true end, 0 },
    { "a price in a currency", function() WoW.merchantItems[1].currencyID = 1 end, 0 },
    { "one the player can't buy", function() WoW.merchantItems[1].isPurchasable = false end, 0 },
    { "packs of five, never over the target", function() shop(500, -1, 5); WoW.itemCounts[POWDER] = 72 end, 5 },
}) do
    visit()
    case[2]()
    open()
    H.eq(total(), case[3], case[1] .. ": buys " .. case[3])
end

visit()
shop(500, -1, 5)
WoW.merchantItems[1].maxStack = 18
WoW.itemCounts[POWDER] = 33
open()
H.eq(calls(), "15,15,15", "packs of 5 and a limit of 18: whole packs under the limit")
visit()
shop(500, -1, 5)
WoW.merchantItems[1].maxStack = 4
open()
H.eq(calls(), "", "a limit under one pack: no call can work, so none is made")
visit()
WoW.merchantItems[1].maxStack = false
open()
H.eq(calls(), "20,20,20", "a limit the client won't give: the item's own stack size")

-- What the client hides is unknown, never plenty (r49 gives nil).
for _, fact in ipairs({ "Money", "BagRoom" }) do
    visit()
    local real = Magely.API[fact]
    Magely.API[fact] = function() return nil end
    local ok, err = pcall(open)
    Magely.API[fact] = real
    H.check(ok, "unknown " .. fact .. " raises no error: " .. tostring(err))
    H.eq(calls(), "", "and buys nothing")
end

------------------------------------------------------------
-- One record per purchase: never bought twice, reported once
------------------------------------------------------------

visit()
open()
open()
H.eq(total(), 60, "opening the vendor again before it arrives buys nothing more")
WoW.dispatch("BAG_UPDATE_DELAYED")
open()
H.eq(total(), 60, "nor after a bag update about something else")
bags(60)
H.eq(said("Restock:"), 0, "40 of 60 arrived: not reported yet")
bags(80)
H.eq(said("Restock: 60 more Arcane Powder in your bags."), 1, "reported when all of it has")

visit()
open()
bags(50)
WoW.flushTimers(11)
H.eq(said("Restock: 30 more Arcane Powder in your bags."), 1, "only part arrived: said at the timeout, with what did")
open()
H.eq(total(), 90, "and the next visit buys the rest")

visit()
open()
WoW.flushTimers(11)
H.eq(said("Restock:"), 0, "nothing arrived by the timeout: nothing said")

-- An older purchase's timer leaves a newer one's record alone.
visit()
open()
bags(80)
WoW.flushTimers(3)
WoW.itemCounts[POWDER] = 40
WoW.messages, WoW.purchases = {}, {}
open()
H.eq(total(), 40, "a second purchase 3 s after the first")
WoW.flushTimers(7.5)
open()
H.eq(total(), 40, "the first one's timer, at 10 s, does not free the second to be bought again")
bags(80)
H.eq(said("Restock: 40 more Arcane Powder in your bags."), 1, "and the second is reported when it arrives")

visit()
open()
bags(85)
H.eq(said("Restock: 65 more Arcane Powder in your bags."), 1, "five more bought by hand: the bags' gain is what it says")

-- 40 of the 60 arrive, and the player buys 20 by hand: the gain is true, and
-- nothing says Magely bought it all (Codex on #114).
visit()
open()
bags(60)
bags(80)
H.eq(said("Restock: 60 more Arcane Powder in your bags."), 1, "a purchase by hand that makes up the rest is in the gain")
H.eq(said("ought"), 0, "and the line never says who bought it")

-- A call that raises an error ends the purchase; the record is for what was asked.
visit()
local realBuy, n = BuyMerchantItem, 0
BuyMerchantItem = function(...)
    n = n + 1
    if n == 2 then error("refused") end
    return realBuy(...)
end
open()
BuyMerchantItem = realBuy
H.eq(calls(), "20", "no call after one that raised an error")
bags(40)
H.eq(said("Restock: 20 more Arcane Powder in your bags."), 1, "and the 20 asked for are reported")

------------------------------------------------------------
-- Buffy always: while it is loaded, Magely buys nothing
------------------------------------------------------------

visit()
WoW.addonsLoaded.Buffy = true
open()
H.eq(calls(), "", "with Buffy loaded, Magely buys nothing")
H.eq(MagelyDB.autoBuyPowder, true, "and keeps the player's choice")
WoW.addonsLoaded.Buffy = nil
open()
H.eq(total(), 60, "without it, Magely buys again")

-- Buffy loaded in between doesn't lose the report of what Magely bought.
visit()
open()
WoW.addonsLoaded.Buffy = true
bags(80)
H.eq(said("Restock: 60 more Arcane Powder in your bags."), 1, "a purchase already made is still reported")

-- A client that can't say whether Buffy is loaded must never cause a double
-- purchase: nothing is bought, and nothing errors (the call exists on 71542).
for _, case in ipairs({ { "missing", nil }, { "throwing", function() error("no") end },
    { "answering nothing", function() end }, { "answering nil", function() return nil end },
    { "answering 0", function() return 0 end }, { "answering 1", function() return 1 end },
    { "answering true", function() return true end } })
do
    visit()
    local real = C_AddOns.IsAddOnLoaded
    C_AddOns.IsAddOnLoaded = case[2]
    local ok, err = pcall(open)
    C_AddOns.IsAddOnLoaded = real
    H.check(ok, "IsAddOnLoaded " .. case[1] .. ": no error: " .. tostring(err))
    H.eq(calls(), "", "and nothing is bought")
    open()
    H.eq(total(), 60, "once the client answers, Magely buys")
end

-- Another class: Magely does nothing at all at a vendor.
visit()
WoW.SetUnit("player", { name = "Sten Thornbeard", guid = "P0", class = "WARRIOR" })
WoW.dispatch("PLAYER_LOGIN")
open()
H.eq(calls(), "", "on another class Magely buys nothing")

H.done("test_restock")
