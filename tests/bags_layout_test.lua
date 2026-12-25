-- Bags: where the groups go, pinned ones included.

-- Layout -------------------------------------------------------------------

local function Overlaps(rects)
    for a, r in pairs(rects) do for b, s in pairs(rects) do
        if a ~= b and r.x < s.x + s.w and s.x < r.x + r.w and r.y < s.y + s.h and s.y < r.y + r.h then return a .. "/" .. b end
    end end
end

T("a pinned group is exactly where you put it", function()
    local groups = { { key = "a", count = 20 }, { key = "b", count = 5 }, { key = "h", count = 1 } }
    local rects, W0, H0 = L.Arrange(groups, 10)
    local r = rects.h
    groups[3].pin = L.MakePin(W0 - r.w, H0 - r.h, r.w, r.h, W0, H0, 1)
    eq(groups[3].pin.side, "RIGHT"); eq(groups[3].pin.vert, "BOTTOM")
    local rects2, W2, H2 = L.Arrange(groups, 10)
    eq(rects2.h.x + rects2.h.w, W2); eq(rects2.h.y + rects2.h.h, H2, "bottom right")
    groups[1].count = 57 -- the window grows
    local rects3, W3, H3 = L.Arrange(groups, 10)
    ok(H3 > H2)
    eq(rects3.h.x + rects3.h.w, W3); eq(rects3.h.y + rects3.h.h, H3)
    local rects4, W4, H4 = L.Arrange(groups, 16) -- and gets wider
    eq(rects4.h.x + rects4.h.w, W4); eq(rects4.h.y + rects4.h.h, H4)
end)

T("300 random layouts: no overlaps, nothing outside, room for every item", function()
    math.randomseed(12345)
    local r = math.random
    for n = 1, 300 do
        local columns = r(8, 24)
        local groups = {}
        for i = 1, r(1, 17) do
            local g = { key = "g" .. i, count = r(0, 3) == 0 and r(0, 120) or r(0, 12), minCols = r(1, 5), collapsed = r(8) == 1 }
            if r(3) == 1 then
                g.pin = { side = r(2) == 1 and "LEFT" or "RIGHT", x = r(0, 50), vert = r(2) == 1 and "TOP" or "BOTTOM",
                    y = r(0, 40), seq = r(1, 9) }
            end
            groups[i] = g
        end
        local rects, w, h = L.Arrange(groups, columns)
        local bad = Overlaps(rects)
        if bad then error("run " .. n .. ": overlap " .. bad) end
        for _, g in ipairs(groups) do
            local b = rects[g.key]
            ok(b, "run " .. n .. ": " .. g.key .. " is missing")
            ok(b.x >= 0 and b.y >= 0 and b.x + b.w <= w and b.y + b.h <= h, "run " .. n .. ": sticks out")
            if not g.collapsed then ok(b.cols * (b.h - 1) / 2 >= g.count, "run " .. n .. ": too small") end
        end
    end
end)

T("two pins in the same place: the last one keeps it, the other comes back later", function()
    local pin1 = { side = "RIGHT", x = 0, vert = "BOTTOM", y = 0, seq = 1 }
    local pin2 = { side = "RIGHT", x = 0, vert = "BOTTOM", y = 0, seq = 2 }
    local groups = { { key = "a", count = 30 }, { key = "b", count = 4, pin = pin1 }, { key = "c", count = 4, pin = pin2 } }
    local rects, w, h = L.Arrange(groups, 12)
    eq(rects.c.x + rects.c.w, w); eq(rects.c.y + rects.c.h, h)
    ok(not Overlaps(rects))
    eq(pin1.x, 0); eq(pin1.y, 0, "the saved pin is unchanged")
    table.remove(groups)
    rects, w, h = L.Arrange(groups, 12)
    eq(rects.b.x + rects.b.w, w); eq(rects.b.y + rects.b.h, h)
end)

T("dragging the Hearthstones group to the bottom right corner pins it there", function()
    Open()
    local h = HeaderOf("hearth")
    Mouse(h)
    Game.Run(h, "OnDragStart", "LeftButton")
    local _, bb, br = Game.Rect(W.frame.body)
    Game.mouse = { br - 5, bb + 5 }
    Frame()
    Game.Run(h, "OnDragStop")
    local function AtCorner(what)
        CheckWindow()
        local r = W.layout.rects.hearth
        eq(r.x + r.w, W.layout.W, what .. ": right"); eq(r.y + r.h, W.layout.H, what .. ": bottom")
    end
    AtCorner("after the drag")
    -- the saved settings are all that's left after a /reload
    local saved = CopyTable(ns.db.bags)
    W.Close(); Frame(); ns.db.bags = ns.CopyDefaults(B.DEFAULTS, saved); ns.Reload(); Open()
    AtCorner("after a reload")
    Game.mouse = { 0, 0 }
    for i = 1, 8 do Game.bags[0][6 + i] = { id = 1000 + i } end
    Game.Fire("BAG_UPDATE_DELAYED"); Frame()
    AtCorner("with more items")
    ns.db.bags.columns = 16; ns.Reload(); Frame()
    AtCorner("in a wider window")
    W.Pin("hearth", nil)
    eq(ns.db.bags.pins.hearth, nil)
    CheckWindow()
end)

T("a drag dropped outside the window changes nothing", function()
    Open()
    local h = HeaderOf("hearth")
    Mouse(h)
    Game.Run(h, "OnDragStart", "LeftButton")
    Game.mouse = { 3, 3 }
    Frame()
    Game.Run(h, "OnDragStop")
    eq(next(ns.db.bags.pins), nil)
end)

T("reset unpins every group", function()
    Open()
    W.Pin("junk", { side = "LEFT", x = 0, vert = "TOP", y = 0, seq = 1 })
    W.ToggleFold("equipment")
    eq(PlacedAt(0, 2), nil, "a folded group's items are hidden")
    SlashCmdList.NATESTOOLKIT("bags reset")
    eq(next(ns.db.bags.pins), nil); ok(ns.db.bags.collapsed.equipment, "still folded")
    W.ToggleFold("equipment")
    CheckWindow()
end)

T("many pins in the real window", function()
    Open()
    for i, key in ipairs({ "equipment", "consumable", "junk", "hearth", "free", "quest" }) do
        W.Pin(key, { side = i % 2 == 0 and "LEFT" or "RIGHT", x = i, vert = i % 3 == 0 and "TOP" or "BOTTOM", y = i, seq = i })
        CheckWindow()
    end
    for _, size in ipairs({ 28, 52 }) do
        for _, columns in ipairs({ 8, 13, 24 }) do
            ns.db.bags.size, ns.db.bags.columns = size, columns
            W.Refresh(true)
            CheckWindow()
        end
    end
    ns.db.bags.empty = "all"; W.Refresh(true); CheckWindow()
end)

Done()
