-- Nate's Toolkit bags: taking over from the game's own bags, and the events.
--
-- The game's functions for opening and closing bags (the B key, the bag buttons, vendors, mail, the bank and auctions
-- all use them) are hooked, never replaced: replacing one would spread taint into everything that calls it.
-- The game's own bag frames are parented to a hidden frame while ours are used, so they never show, and closed again
-- after each call, so as far as the game knows no bag is ever open.
--
-- These functions call each other (B: ToggleAllBags, which calls OpenBackpack, which may call ToggleBackpack), and
-- each has a hook. So the hooks only note what was asked for, and it's done on the next frame: the outermost
-- function's hook runs last, and it's the one that counts. Esc needs the wait too: the game closes the bags first
-- and then asks whether there was any window to close, and finding none it would open the game menu.

local _, ns = ...
local C = ns.C
local B, W, M = ns.Bags, ns.BagWindow, ns.BagMover

local H = {}
ns.BagHooks = H

local on, hooked = false, false
local opener              -- the game window that opened ours (a vendor, ...): it closes ours again when it goes
local base, pending       -- this frame: was our window open at first, and should it be at the end

---------------------------------------------------------------------------
-- The game's bag frames
---------------------------------------------------------------------------

local hider = CreateFrame("Frame")
hider:Hide()
local parents = {}        -- [frame] = the parent it had

local function GameFrames()
    local list = {}
    if ContainerFrameCombinedBags then list[1] = ContainerFrameCombinedBags end
    for i = 1, math.max(NUM_CONTAINER_FRAMES or 0, 13) do
        local f = _G["ContainerFrame" .. i]
        if f then list[#list + 1] = f end
    end
    return list
end

local function Reparent(f, parent)
    if f:GetParent() == parent then return end
    local strata, level = f:GetFrameStrata(), f:GetFrameLevel()
    f:SetParent(parent)
    f:SetFrameStrata(strata)
    f:SetFrameLevel(level)
end

-- Hides the game's frames for the bags we show. On Classic the same frames also show the bags in the bank, which we
-- don't: those are let through.
local function Settle()
    for _, f in ipairs(GameFrames()) do
        parents[f] = parents[f] or (f:GetParent() ~= hider and f:GetParent()) or UIParent
        if f == ContainerFrameCombinedBags or B.IsHeld(f:GetID()) then
            Reparent(f, hider)
            if f:IsShown() then f:Hide() end
        else
            Reparent(f, parents[f])
        end
    end
end

---------------------------------------------------------------------------
-- Opening and closing
---------------------------------------------------------------------------

local function Allowed()
    return type(ContainerFrame_AllowedToOpenBags) ~= "function" or C.Ask(ContainerFrame_AllowedToOpenBags) ~= false
end

local function Flush()
    local show = pending
    base, pending = nil, nil
    if not on then return end
    if show then W.Open() else W.Close() end
end

local function Request(what, from)
    if not on then return end
    -- the game's function did nothing either, such as with the whole UI hidden (Alt+Z)
    if what ~= "close" and not Allowed() then return end
    if base == nil then
        base = W.IsShown()
        pending = base
        C_Timer.After(0, Flush)
    end
    if what == "toggle" then
        pending = not base
    elseif what == "open" then
        pending = true
        if from and not base then opener = from end
    elseif what == "close" and (not from or from == opener) then
        base, pending, opener = false, false, nil -- open again in the same frame (vendor to mailbox): a new opening
    end
end

local function Hook(name, fn)
    if type(_G[name]) ~= "function" then return end
    hooksecurefunc(name, function(...)
        if not on then return end
        local ok, err = pcall(fn, ...)
        if not ok then ns.Report("bags", err) end
        ok, err = pcall(Settle)
        if not ok then ns.Report("bags", err) end
    end)
end

local function InstallHooks()
    if hooked then return end
    hooked = true
    Hook("ToggleAllBags", function() Request("toggle") end)
    Hook("ToggleBackpack", function() Request("toggle") end)
    Hook("ToggleBag", function(bag) if B.IsHeld(bag) then Request("toggle") end end)
    Hook("OpenAllBags", function(from) Request("open", from) end)
    Hook("OpenBackpack", function() Request("open") end)
    Hook("OpenBag", function(bag) if B.IsHeld(bag) then Request("open") end end)
    -- opens only the bags with something that matches, through OpenBag: so only if one of those came by
    Hook("OpenAllBagsMatchingContext", function(from) if pending and not base then opener = from end end)
    Hook("CloseAllBags", function(from) Request("close", from) end)
end

W.OnClosed = function()
    if not W.frame:IsShown() then opener = nil end -- not when the whole UI is hidden (Alt+Z)
end

function H.Toggle()
    if W.IsShown() then W.Close() elseif Allowed() then W.Open() end
end

---------------------------------------------------------------------------
-- On and off
---------------------------------------------------------------------------

function B.Reload()
    if not ns.db or not ns.db.bags then return end
    if B.Active() then
        on = true
        InstallHooks()
        Settle()
        W.ApplyPosition()
        W.Refresh(true)
    elseif on then
        W.Close()
        on = false
        opener, base, pending = nil, nil, nil
        for f, parent in pairs(parents) do
            if f:IsShown() then f:Hide() end
            Reparent(f, parent)
        end
        wipe(parents)
    end
end

ns.On("PLAYER_LOGIN", function()
    if not ns.db or not ns.db.bags then return end
    local cfg = B.Cfg()
    local other = B.GivingWayTo()
    if other and cfg.enabled and cfg.toldGiveWay ~= other then
        ns.Print(other .. " is loaded, so Nate's Toolkit leaves the bags to it. Turn " .. other ..
            " off to use Nate's Toolkit's bags.")
    end
    cfg.toldGiveWay = other or nil
end)

-- Pawn works its answers out again after a change of equipment, scale or settings, and after a level its "too low level"
-- answers may be wrong. Not PawnRegisterThirdPartyBag, which is made for this: it would also turn off Pawn's arrows on
-- the game's own bags, which still show the bank and are back when this tool is off.
local function AskPawnAgain()
    B.ForgetUpgrades()
    ns.BagButtons.unsure = true
end
ns.On("PLAYER_LOGIN", function()
    if type(PawnBags) == "table" and PawnBags.RefreshAll then hooksecurefunc(PawnBags, "RefreshAll", AskPawnAgain) end
    if type(PawnResetTooltips) == "function" then hooksecurefunc("PawnResetTooltips", AskPawnAgain) end
end)
ns.On("PLAYER_EQUIPMENT_CHANGED", AskPawnAgain) -- in combat Pawn doesn't notice this itself

-- a level, a weapon skill or a profession changes what you can use
local function AskUsableAgain()
    B.ForgetUsable()
    ns.BagButtons.unsure = true
end
ns.On("PLAYER_LEVEL_UP", function() C_Timer.After(1, function() AskPawnAgain(); AskUsableAgain() end) end)
ns.On("SKILL_LINES_CHANGED", AskUsableAgain)

local function Dirty() W.MarkDirty() end
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "PLAYER_MONEY", "QUEST_ACCEPTED", "MERCHANT_CLOSED",
    "PLAYER_EQUIPMENT_CHANGED" }) do
    ns.On(event, Dirty)
end
-- a name or an item level the client had to ask the server for
ns.On("GET_ITEM_INFO_RECEIVED", function() if W.incomplete then W.MarkDirty() end end)
ns.On("BAG_UPDATE_COOLDOWN", function() W.UpdateCooldowns() end)
ns.On("MERCHANT_SHOW", function()
    W.MarkDirty()
    if on and B.Cfg().autoSell then
        C_Timer.After(0.3, function() if on then M.SellJunk() end end)
    end
end)

---------------------------------------------------------------------------
-- /ntk bags
---------------------------------------------------------------------------

function B.Command(arg)
    arg = strtrim(arg or ""):lower()
    local cfg = B.Cfg()
    if arg == "on" or arg == "off" then
        cfg.enabled = arg == "on"
        ns.Reload()
        local other = cfg.enabled and B.GivingWayTo()
        ns.Print("Bags " .. arg .. "." .. (other and (" " .. other .. " is loaded and keeps the bags; turn it off, or " ..
            "untick giving way on the Bags tab.") or ""))
    elseif arg == "sort" and on then
        W.SortBags()
    elseif arg == "reset" then
        W.ResetPosition()
        W.ResetLayout()
        ns.Print("The bag window is back in its place and every group is unpinned.")
    elseif arg == "" and on then
        H.Toggle()
    else
        ns.OpenOptions("bags")
    end
end
