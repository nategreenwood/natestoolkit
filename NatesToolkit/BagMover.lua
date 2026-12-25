-- Nate's Toolkit bags: emptying a bag into the others so it can be swapped, and selling junk.
--
-- The only code here that moves items by itself, so it's careful:
--   * one item at a time, and the next only after the game has confirmed the last one;
--   * an item is picked up and put down in the same instant, into a slot that was free just before. If that ever
--     goes wrong, ClearCursor puts it back where it was. Nothing is dropped, deleted or sold;
--   * it stops when a fight starts, when you pick something up yourself or a spell is waiting for an item, when the
--     window closes, and when an item is in use (locked) for too long.
-- Selling only ever sells grey items that are worth something, and only while the vendor's window is open.

local _, ns = ...
local C = ns.C
local B = ns.Bags

local M = {}
ns.BagMover = M

local TICK = 0.1          -- how often it looks whether the game has caught up (s)
local GIVE_UP = 5         -- how long one move, or a locked item, may take (s)

local function Items(n) return n == 1 and "1 item" or (n .. " items") end

-- Holding something, or a spell (an enchant, a poison, Disenchant) or the repair cursor is waiting for an item: the
-- next item touched would get it.
local function CursorBusy()
    if C.Ask(CursorHasItem) or C.Ask(SpellIsTargeting) then return true end
    if InRepairMode and C.Ask(InRepairMode) then return true end
    local ok, kind = pcall(GetCursorInfo)
    return ok and (C.IsSecret(kind) or kind ~= nil)
end

local function Changed() if M.OnChange then M.OnChange() end end

---------------------------------------------------------------------------
-- Emptying a bag
---------------------------------------------------------------------------

M.run = nil -- while emptying: { bag, moved, move = { item, bag, slot, since }, waiting = since }

local function ItemsIn(bag)
    local list = {}
    for slot = 1, B.NumSlots(bag) do
        local it = B.ReadSlot(bag, slot)
        if it then list[#list + 1] = it end
    end
    return list
end

local function FreeSlots(bag)
    local list = {}
    for slot = 1, B.NumSlots(bag) do
        if not B.ReadSlot(bag, slot) then list[#list + 1] = slot end
    end
    return list
end

-- Room in the other bags: special ones first, so they fill up before the normal slots do.
local function Targets(bag)
    local list = {}
    for _, other in ipairs(B.HeldBags()) do
        if other ~= bag then
            list[#list + 1] = { bag = other, free = FreeSlots(other), special = B.IsSpecial(other) }
        end
    end
    table.sort(list, function(a, b)
        if a.special ~= b.special then return a.special end
        return a.bag < b.bag
    end)
    return list
end

local function TakeSlot(targets, it)
    for _, t in ipairs(targets) do
        if t.free[1] and B.BagTakes(t.bag, it) then return t.bag, table.remove(t.free, 1) end
    end
    return nil
end

-- Can this bag be emptied now? Returns the number of items, or nil and why not.
function M.Check(bag)
    if bag == B.BACKPACK or bag == B.KeyRing() then return nil, "This bag can't be swapped." end
    if B.NumSlots(bag) == 0 then return nil, "There's no bag in that slot." end
    local items = ItemsIn(bag)
    if #items == 0 then return nil, B.BagName(bag) .. " is already empty." end
    if ns.InCombat() then return nil, "Bags can't be emptied in combat." end
    if CursorBusy() then return nil, "Put down what you're holding, or finish the spell, first." end
    local targets, left = Targets(bag), 0
    for _, it in ipairs(items) do
        if it.locked then return nil, it.name .. " is in use. Finish that first (a trade, a mail, an auction)." end
        if not TakeSlot(targets, it) then left = left + 1 end
    end
    if left > 0 then
        return nil, string.format("Not enough room to empty %s: %d of its %s would have no place. " ..
            "Free %d more, or sort your bags to join stacks.", B.BagName(bag), left, Items(#items), left)
    end
    return #items
end

local function Finish(text, ok)
    M.run = nil
    M.message, M.messageOk = text, ok
    ns.Print(text)
    Changed()
end

-- Stops an emptying that's under way. Whatever has been moved stays where it is now.
function M.Stop(why)
    local run = M.run
    if not run then return end
    Finish(string.format("Stopped emptying %s: %s %s moved.", B.BagName(run.bag), why, Items(run.moved)), false)
end

local function Moved(run)
    local m = run.move
    local there, still = B.ReadSlot(m.bag, m.slot), B.ReadSlot(run.bag, m.item.slot)
    return there and there.id == m.item.id and not there.locked and (not still or still.id ~= m.item.id)
end

-- One step: check the last move, or make the next. Called on a timer and when the bags change.
function M.Step()
    local run = M.run
    if not run then return end
    local now = GetTime()
    if ns.InCombat() then return M.Stop("a fight started.") end
    if run.move then
        if Moved(run) then
            run.move, run.waiting = nil, nil
            run.moved = run.moved + 1
            Changed()
        elseif now - run.move.since > GIVE_UP then
            return M.Stop("the game didn't move " .. run.move.item.name .. ".")
        else
            return
        end
    end
    if CursorBusy() then return M.Stop("you're holding something or using a spell on an item.") end
    local it = ItemsIn(run.bag)[1]
    if not it then
        return Finish(string.format("%s is empty: %s moved. You can swap it now.", B.BagName(run.bag), Items(run.moved)),
            true)
    end
    if it.locked then
        run.waiting = run.waiting or now
        if now - run.waiting > GIVE_UP then return M.Stop(it.name .. " is in use.") end
        return
    end
    run.waiting = nil
    if run.moved >= run.limit then return M.Stop("new items keep arriving in it.") end
    local bag, slot = TakeSlot(Targets(run.bag), it)
    if not bag then return M.Stop("there's no more room for " .. it.name .. ".") end
    run.move = { item = it, bag = bag, slot = slot, since = now }
    C_Container.PickupContainerItem(it.bag, it.slot)
    if not C.Ask(CursorHasItem) then return end -- not picked up: the wait above gives up on it, nothing has moved
    C_Container.PickupContainerItem(bag, slot)
    if C.Ask(CursorHasItem) then
        ClearCursor() -- not put down: back to its own slot
        return M.Stop(it.name .. " couldn't be moved.")
    end
end

local function SafeStep()
    local ok, err = pcall(M.Step)
    if not ok then
        ns.Report("emptying a bag", err)
        M.run = nil
        Changed()
    end
end

local function Tick(run)
    if M.run ~= run then return end
    SafeStep()
    if M.run == run then C_Timer.After(TICK, function() Tick(run) end) end
end

-- Moves everything in one bag to the others. Returns true, or nil and why not.
function M.Empty(bag)
    if M.run or M.selling then return nil, "Still busy with your bags." end
    local n, why = M.Check(bag)
    if not n then
        M.message, M.messageOk = why, false
        Changed()
        return nil, why
    end
    M.message = nil
    M.run = { bag = bag, moved = 0, total = n, limit = 2 * B.NumSlots(bag) }
    Tick(M.run)
    Changed()
    return true
end

---------------------------------------------------------------------------
-- Selling junk
---------------------------------------------------------------------------

local function AtVendor()
    return MerchantFrame ~= nil and MerchantFrame:IsShown() and true or false
end
M.AtVendor = AtVendor

-- Grey, worth something, not for a quest, and not moved to another group by you.
local function IsJunk(it)
    return it.quality == 0 and not it.quest and not it.noValue and it.price > 0 and not it.locked and B.GroupOf(it) == "junk"
end

-- What there is to sell, and what it's worth.
function M.Junk(items)
    local list, worth = {}, 0
    for _, it in ipairs(items or B.Scan().items) do
        if it.bag ~= B.KeyRing() and IsJunk(it) then
            list[#list + 1] = it
            worth = worth + it.price * it.count
        end
    end
    return list, worth
end

function M.Money(copper)
    local fn = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or GetCoinTextureString or GetMoneyString
    local ok, text = pcall(fn, copper)
    return ok and text or (tostring(copper) .. " copper")
end

function M.SellJunk()
    if M.run or M.selling or not AtVendor() or ns.InCombat() then return false end
    local list = M.Junk()
    if #list == 0 then return false end
    M.selling = true
    local sold, worth = 0, 0
    local function Done()
        M.selling = false
        if sold > 0 then ns.Print("Sold " .. Items(sold) .. " of junk for " .. M.Money(worth) .. ".") end
        Changed()
    end
    local function Next(i)
        local was = list[i]
        -- using an item away from a vendor would use it, so look again right before every single one
        if not was or not AtVendor() or ns.InCombat() or CursorBusy() then return Done() end
        local it = B.ReadSlot(was.bag, was.slot)
        if it and it.id == was.id and IsJunk(it) then
            C_Container.UseContainerItem(it.bag, it.slot)
            sold, worth = sold + 1, worth + it.price * it.count
        end
        C_Timer.After(0.15, function()
            local ok, err = pcall(Next, i + 1)
            if not ok then ns.Report("selling junk", err); M.selling = false; Changed() end
        end)
    end
    Next(1)
    Changed()
    return true
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

ns.On("PLAYER_REGEN_DISABLED", function() if M.run then M.Stop("a fight started.") end end)
ns.On("BAG_UPDATE_DELAYED", function() if M.run then SafeStep() end end)
