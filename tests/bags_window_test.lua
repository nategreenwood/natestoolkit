-- Bags: what the window shows.

-- Which bag ----------------------------------------------------------------

T("colour by bag, and hovering a bag", function()
    Open()
    local look = F.looks[PlacedAt(1, 1).button]
    ok(not look.tile:IsShown())
    ns.db.bags.byBag = "fill"; W.Refresh(true)
    ok(look.tile:IsShown() and look.wash:IsShown())
    local c = F.BagColor(1)
    eq(look.tile._.color[1], c[1])
    local other = F.looks[PlacedAt(0, 1).button]
    ok(other.tile._.color[1] ~= c[1], "another bag has another colour")
    ns.db.bags.byBag = "outline"; W.Refresh(true)
    ok(not look.tile:IsShown())
    local bagButton = W.frame.bagButtons[1]
    Game.Run(bagButton, "OnEnter")
    ok(not look.dim:IsShown() and other.dim:IsShown(), "only bag 1 is lit")
    Game.Run(bagButton, "OnLeave")
    ok(not other.dim:IsShown())
end)

-- The window ---------------------------------------------------------------

T("used items leave a hole while the mouse is there, and it closes up after", function()
    Bags({ [0] = { size = 12, 1001, 1002, 1003, 1004 } })
    Open()
    Mouse(W.frame.body)
    local _, _, _, top = Game.Rect(PlacedAt(0, 3).button)
    local left = Game.Rect(PlacedAt(0, 3).button)
    Game.bags[0][2] = nil
    Game.Fire("BAG_UPDATE_DELAYED"); Frame()
    eq(Game.Rect(PlacedAt(0, 3).button), left, "the next item doesn't move under the mouse")
    ok(PlacedAt(0, 2).empty)
    Game.mouse = { 0, 0 }
    Game.Advance(0.5)
    ok(Game.Rect(PlacedAt(0, 3).button) < left, "closed up")
    CheckWindow()
end)

T("new items show up, glow, and stop glowing once seen", function()
    Open()
    Mouse(W.frame.body)
    Game.bags[1][6] = { id = 1005 }; Game.new["1:6"] = true
    Game.Fire("BAG_UPDATE_DELAYED"); Frame()
    CheckWindow()
    local look = F.looks[PlacedAt(1, 6).button]
    ok(look.glow:IsShown())
    W.Close(); Frame()
    eq(Game.new["1:6"], nil)
end)

T("a bag is swapped for a bigger and a smaller one", function()
    Open()
    Game.bags[1] = { size = 14, name = "Big", { id = 110 } }
    Game.Fire("BAG_UPDATE_DELAYED"); Frame(); CheckWindow()
    Game.bags[1] = nil
    Game.Fire("BAG_UPDATE_DELAYED"); Frame(); CheckWindow()
end)

T("works in combat: opening, new items, closing", function()
    Game.combat = true
    ToggleAllBags(); Frame(); ok(W.IsShown()); CheckWindow()
    Game.bags[0][9] = { id = 1009 }; Game.Fire("BAG_UPDATE_DELAYED"); Frame(); CheckWindow()
    ToggleAllBags(); Frame(); ok(not W.IsShown())
end)

T("clicks are the template's own: nothing is written on an item button", function()
    Open()
    ns.db.bags.byBag = "fill"; W.Refresh(true)
    for b, keys in pairs(Game.written) do eq(keys[1], nil, b:GetName() .. " got a field") end
    Game.Run(PlacedAt(1, 2).button, "OnClick", "RightButton")
    eq(Game.uses[1][1], 1); eq(Game.uses[1][2], 2); eq(Game.uses[1][3], 111)
end)

T("free space: one tile for the normal bags, one per special bag", function()
    Game.bags[3] = { size = 10, family = 0x20, name = "Herbs" }
    Open()
    local n, special = 0, nil
    for _, it in pairs(W.Placed()) do if it.empty then n = n + 1; if it.bag == 3 then special = it end end end
    eq(n, 2); eq(special.free, 10)
    has(W.frame.free:GetText(), "29 of 40")
    ns.db.bags.empty = "all"; W.Refresh(true)
    n = 0
    for _, it in pairs(W.Placed()) do if it.empty then n = n + 1 end end
    eq(n, 29)
end)

T("items the client doesn't know yet are filled in later", function()
    Game.items[1050].uncached = true
    Game.bags[2][3] = { id = 1050 }
    Open(); ok(W.incomplete)
    Game.items[1050].uncached = nil
    Game.Fire("GET_ITEM_INFO_RECEIVED", 1050, true); Frame()
    ok(not W.incomplete)
end)

T("secret values don't break it", function()
    local real = C_Container.GetContainerItemInfo
    local secret = setmetatable({}, { __lt = function() error("compared a secret") end, __le = function() error("secret") end,
        __concat = function() error("secret") end, __add = function() error("secret") end })
    issecretvalue = function(v) return v == secret end
    C_Container.GetContainerItemInfo = function(b, s)
        local i = real(b, s)
        if i then i.stackCount, i.quality, i.isLocked = secret, secret, secret end
        return i
    end
    local good, err = pcall(function() Open(); CheckWindow() end)
    C_Container.GetContainerItemInfo, issecretvalue = real, nil
    ok(good, err)
end)

T("the menus and the options page open without errors", function()
    Open()
    Game.Run(HeaderOf("consumable"), "OnClick", "RightButton")
    Game.Run(W.frame.view, "OnClick", "LeftButton")
    Game.Run(W.frame.groups, "OnClick", "LeftButton")
    Game.Run(W.frame.bagButtons[1], "OnClick", "LeftButton")
    ns.OpenOptions("bags")
    B.RestoreDefaults()
    ok(ns.db.bags.enabled, "Restore defaults keeps the switch")
end)

T("a free-space tile is never on a slot with an item in it", function()
    Open()
    W.ToggleFold("consumable")
    Mouse(W.frame.body)
    ok(PlacedAt(0, 7).free, "the tile stands for the first free slot")
    Game.bags[0][7] = { id = 110 }
    Game.Fire("BAG_UPDATE_DELAYED"); Frame()
    for _, it in pairs(W.Placed()) do
        if it.empty then ok(not Game.bags[it.bag][it.slot], it.bag .. ":" .. it.slot .. " looks empty but isn't") end
    end
end)

T("the game's dark cover follows the item in the slot", function()
    Open()
    local b = PlacedAt(0, 2).button
    eq(b._.contextFor, 100)
    Game.bags[0][2], Game.bags[0][1] = Game.bags[0][1], Game.bags[0][2]
    Game.Fire("BAG_UPDATE_DELAYED"); Frame()
    eq(b._.contextFor, 6948)
end)

local function CheckWindowFits(width)
    local l, _, r = Game.Rect(W.frame)
    ok(r - l <= width, "the window is " .. (r - l) .. " wide")
end

T("never wider than the screen", function()
    Bags({ [0] = { size = 40 }, [1] = { size = 40 } })
    ns.db.bags.size, ns.db.bags.scale, ns.db.bags.empty = 52, 1.2, "all"
    UIParent._.w, UIParent._.h = 1365, 768
    local good, err = pcall(function()
        Open(); CheckWindowFits(1365)
        ns.db.bags.size, ns.db.bags.scale, ns.db.bags.columns, ns.db.bags.spacing = 52, 1.5, 24, 10
        W.Refresh(true); CheckWindowFits(1365)
    end)
    UIParent._.w, UIParent._.h = 1920, 1080
    ok(good, err)
end)

T("the bag under the mouse stays put when the bags change", function()
    Open()
    local hidden = 0
    W.frame.bagButtons[1]:HookScript("OnHide", function() hidden = hidden + 1 end)
    Game.Fire("BAG_UPDATE_DELAYED"); Frame()
    eq(hidden, 0)
end)

Done()
