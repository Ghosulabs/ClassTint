-- ClassTint Sort: tidy your bags (or bank) in WotLK 3.3.5a, which has no
-- built-in sort. It first merges partial stacks, then moves items one
-- swap at a time, waiting for the server to confirm each move.
--
-- Order: hearthstone first, then by item type (the auction house order:
-- weapons, armor, containers, consumables, ...), subtype, quality (best
-- first), item level, name and stack size. Gray junk goes last, then
-- empty slots. Special bags (quivers, soul bags, herb bags...) are left
-- alone.

local NS = ClassTint

local HEARTHSTONE = 6948
local INVENTORY_BAGS = { 0, 1, 2, 3, 4 }
local BANK_BAGS = { -1, 5, 6, 7, 8, 9, 10, 11 }

local sorter = CreateFrame("Frame")
sorter:Hide()

local job        -- current sort: { bags, phase, desired, ... }
local bankOpen = false

------------------------------------------------------------------------
-- Reading the bags
------------------------------------------------------------------------

local function IsGeneralBag(bag)
    if bag == 0 or bag == -1 then return true end
    if GetContainerNumSlots(bag) == 0 then return false end
    local _, bagType = GetContainerNumFreeSlots(bag)
    return bagType == 0 or bagType == nil
end

-- List of { bag, slot } for every slot we're allowed to touch.
local function SlotList(bags)
    local list = {}
    for _, bag in ipairs(bags) do
        if IsGeneralBag(bag) then
            for slot = 1, GetContainerNumSlots(bag) do
                list[#list + 1] = { bag = bag, slot = slot }
            end
        end
    end
    return list
end

local function ItemAt(s)
    local link = GetContainerItemLink(s.bag, s.slot)
    if not link then return nil end
    local _, count, locked = GetContainerItemInfo(s.bag, s.slot)
    return link, count or 1, locked
end

local function AnyLocked(slots)
    for _, s in ipairs(slots) do
        local _, _, locked = GetContainerItemInfo(s.bag, s.slot)
        if locked then return true end
    end
    return false
end

local function ItemID(link)
    return tonumber(link:match("item:(%d+)"))
end

------------------------------------------------------------------------
-- Sort order
------------------------------------------------------------------------

local classOrder

local function ClassRank(class)
    if not classOrder then
        classOrder = {}
        local classes = { GetAuctionItemClasses() }
        for i, c in ipairs(classes) do classOrder[c] = i end
    end
    return classOrder[class] or 99
end

local function SortKey(link, count)
    local name, _, quality, ilvl, _, class, subclass = GetItemInfo(link)
    name = name or link
    quality = quality or 1
    local junk = (quality == 0) and 1 or 0
    local hearth = (ItemID(link) == HEARTHSTONE) and 0 or 1
    return { hearth, junk, ClassRank(class), subclass or "", -quality, -(ilvl or 0), name, -count, link }
end

local function Less(a, b)
    local ka, kb = a.key, b.key
    for i = 1, #ka do
        if ka[i] ~= kb[i] then return ka[i] < kb[i] end
    end
    return false
end

-- What each slot should hold once sorted: a list of { link, count }
-- (nil for empty), in slot order.
local function DesiredOrder(slots)
    local items = {}
    for _, s in ipairs(slots) do
        local link, count = ItemAt(s)
        if link then
            items[#items + 1] = { link = link, count = count, key = SortKey(link, count) }
        end
    end
    table.sort(items, Less)
    return items
end

local function Matches(s, want)
    local link, count = ItemAt(s)
    if not want then return link == nil end
    return link == want.link and count == want.count
end

------------------------------------------------------------------------
-- One step at a time
------------------------------------------------------------------------

local function Move(from, to)
    ClearCursor()
    PickupContainerItem(from.bag, from.slot)
    PickupContainerItem(to.bag, to.slot)
    ClearCursor()
end

-- Merge one pair of partial stacks. Returns true if it moved something.
local function StackStep(slots)
    local partial = {} -- link -> first slot with a partial stack
    for _, s in ipairs(slots) do
        local link, count = ItemAt(s)
        if link then
            local maxStack = select(8, GetItemInfo(link)) or 1
            if maxStack > 1 and count < maxStack then
                local first = partial[link]
                if first then
                    Move(s, first)
                    return true
                end
                partial[link] = s
            end
        end
    end
    return false
end

-- Put the right item into the first wrong slot. Returns "moved", "done"
-- or "changed" (bags changed under us; work out the order again).
local function SortStep(slots, desired)
    for i, s in ipairs(slots) do
        local want = desired[i]
        if not Matches(s, want) then
            if not want then return "changed" end
            for j = i + 1, #slots do
                if Matches(slots[j], want) then
                    Move(slots[j], s)
                    return "moved"
                end
            end
            return "changed"
        end
    end
    return "done"
end

local function Finish(msg)
    job = nil
    sorter:Hide()
    ClearCursor()
    if msg then NS.Print(msg) end
    if NS.OnSortFinished then NS.OnSortFinished() end
end

local STEP_DELAY = 0.05
local LOCK_TIMEOUT = 4
local MAX_TIME = 90

sorter:SetScript("OnUpdate", function(self, elapsed)
    if not job then self:Hide() return end
    job.wait = job.wait - elapsed
    job.total = job.total + elapsed
    if job.wait > 0 then return end
    job.wait = STEP_DELAY

    if job.total > MAX_TIME then return Finish("sorting stopped (took too long).") end
    if job.bank and not bankOpen then return Finish("sorting stopped: bank closed.") end
    if CursorHasItem() then return end

    -- Wait for the server to confirm the last move.
    if AnyLocked(job.slots) then
        job.lockTime = job.lockTime + STEP_DELAY
        if job.lockTime < LOCK_TIMEOUT then return end
    end
    job.lockTime = 0

    if job.phase == "stack" then
        if StackStep(job.slots) then return end
        job.phase = "sort"
        job.desired = DesiredOrder(job.slots)
        return
    end

    local result = SortStep(job.slots, job.desired)
    if result == "done" then
        Finish()
    elseif result == "changed" then
        job.retries = job.retries + 1
        if job.retries > 5 then return Finish("sorting stopped: your bags kept changing.") end
        job.slots = SlotList(job.bags)
        job.phase = "stack"
    end
end)

------------------------------------------------------------------------
-- Public
------------------------------------------------------------------------

function NS.SortBags(which)
    if job then
        Finish("sorting cancelled.")
        return
    end
    local bank = (which == "bank")
    if bank and not bankOpen then
        NS.Print("open your bank first.")
        return
    end
    if SpellIsTargeting() then return end
    local bags = bank and BANK_BAGS or INVENTORY_BAGS
    job = {
        bags = bags, bank = bank, slots = SlotList(bags),
        phase = "stack", wait = 0, total = 0, lockTime = 0, retries = 0,
    }
    sorter:Show()
end

function NS.IsSorting() return job ~= nil end

local ev = CreateFrame("Frame")
ev:RegisterEvent("BANKFRAME_OPENED")
ev:RegisterEvent("BANKFRAME_CLOSED")
ev:SetScript("OnEvent", function(_, event)
    bankOpen = (event == "BANKFRAME_OPENED")
end)

NS.slash.sort = function(a) NS.SortBags(a == "bank" and "bank" or "bags") end
NS.helpLines[#NS.helpLines + 1] = "/ctint sort [bank]  - tidy your bags (or bank)"
