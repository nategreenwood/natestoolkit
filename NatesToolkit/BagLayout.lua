-- Nate's Toolkit bags: where each group goes in the bag window.
--
-- Everything is counted in units of half an item cell, so all of it is whole numbers. A group is a block: one unit
-- for its header, two for each row of items, and one unit of space on its right:
--
--     width = 2 * columns + 1        height = 1 + 2 * rows
--
-- The window is as wide as a full row (2 * columns + 1) and as tall as it needs to be. Pinned groups are placed
-- first, then the others fill what's left from the top.
--
-- A pin remembers the corner it's nearest to and how far it is from it: { side = "LEFT" | "RIGHT", x, vert = "TOP" |
-- "BOTTOM", y, seq }. So a group pinned at the bottom right stays there when the window changes size, and grows
-- away from that corner. Two pinned groups that would overlap: the one you placed last keeps its place and the other
-- moves to the nearest free spot, until there's room again (its saved place doesn't change).

local _, ns = ...

local L = {}
ns.BagLayout = L

local max, min, ceil, floor, abs = math.max, math.min, math.ceil, math.floor, math.abs

local function Free(rects, x, y, w, h)
    for _, r in ipairs(rects) do
        if x < r.x + r.w and r.x < x + w and y < r.y + r.h and r.y < y + h then return false end
    end
    return true
end

-- A group's size in units when its items are `cols` wide.
local function Size(g, cols)
    local rows = g.collapsed and 0 or max(1, ceil(g.count / cols))
    return 2 * cols + 1, 1 + 2 * rows
end

-- As wide as its items need, but no narrower than its header and no wider than the window.
local function Columns(g, columns)
    local want = g.collapsed and 1 or g.count
    return min(columns, max(want, g.minCols or 1, 1))
end

-- The fewest items per row a flowing block may be drawn with: beside a pinned group a narrower, taller block may end
-- higher up than a full row under it.
local function Narrowest(g, full)
    if g.collapsed or g.pin then return full end
    return min(full, max(g.minCols or 1, ceil(full / 2)))
end

local function Clamp(v, low, high) return max(low, min(high, v)) end

-- The free spot nearest to (x, y) for a pinned block, or nil when it fits nowhere in a window H units tall.
local function Nearest(rects, x, y, w, h, W, H)
    if h > H then return nil end
    x, y = Clamp(x, 0, W - w), Clamp(y, 0, H - h)
    if Free(rects, x, y, w, h) then return x, y end
    local xs, ys = { x, 0, W - w }, { y, 0, H - h }
    for _, r in ipairs(rects) do
        xs[#xs + 1] = r.x - w
        xs[#xs + 1] = r.x + r.w
        ys[#ys + 1] = r.y - h
        ys[#ys + 1] = r.y + r.h
    end
    local best, bx, by
    for _, cy in ipairs(ys) do
        if cy >= 0 and cy + h <= H then
            for _, cx in ipairs(xs) do
                if cx >= 0 and cx + w <= W then
                    local d = abs(cx - x) + abs(cy - y)
                    if (not best or d < best) and Free(rects, cx, cy, w, h) then best, bx, by = d, cx, cy end
                end
            end
        end
    end
    return bx, by
end

-- The highest free spot, leftmost first. The top of the window or right under another block: nothing else can be it.
local function Highest(rects, w, h, W)
    local bx, by
    local ys, xs = { 0 }, { 0 }
    for _, r in ipairs(rects) do
        ys[#ys + 1] = r.y + r.h
        xs[#xs + 1] = r.x + r.w
    end
    for _, y in ipairs(ys) do
        if not by or y <= by then
            for _, x in ipairs(xs) do
                if x + w <= W and (not by or y < by or x < bx) and Free(rects, x, y, w, h) then bx, by = x, y end
            end
        end
    end
    return bx, by
end

-- Where a pin asks for its block to go, before anything is in its way.
local function PinnedSpot(pin, w, h, W, H)
    local x = pin.side == "RIGHT" and W - w - pin.x or pin.x
    local y = pin.vert == "BOTTOM" and H - h - pin.y or pin.y
    return x, y
end
L.PinnedSpot = PinnedSpot

-- Places everything in a window H units tall. Returns the blocks and the height they really need, or nil when a
-- pinned one doesn't fit.
local function Place(pinned, flowing, columns, W, H)
    local rects, need = {}, 0
    local function Add(g, x, y, w, h, cols)
        rects[#rects + 1] = { key = g.key, x = x, y = y, w = w, h = h, cols = cols }
        need = max(need, y + h)
    end
    for _, g in ipairs(pinned) do
        local cols = Columns(g, columns)
        local w, h = Size(g, cols)
        local x, y = PinnedSpot(g.pin, w, h, W, H)
        x, y = Nearest(rects, x, y, w, h, W, H)
        if not x then return nil end
        Add(g, x, y, w, h, cols)
    end
    for _, g in ipairs(flowing) do
        local full = Columns(g, columns)
        local best
        for cols = full, #pinned > 0 and Narrowest(g, full) or full, -1 do
            local w, h = Size(g, cols)
            local x, y = Highest(rects, w, h, W)
            if x and (not best or y + h < best[2] + best[4]) then best = { x, y, w, h, cols } end
        end
        Add(g, unpack(best))
    end
    return rects, need
end

-- groups: { { key, count, minCols, pin, collapsed }, ... } in the order they fill the window. columns: items per row.
-- Returns { [key] = { x, y, w, h, cols } }, the width and the height, all in units.
function L.Arrange(groups, columns)
    local W = 2 * columns + 1
    local pinned, flowing, area, H = {}, {}, 0, 1
    for _, g in ipairs(groups) do
        table.insert(g.pin and pinned or flowing, g)
        local full = Columns(g, columns)
        local w, h = Size(g, full)
        if g.pin then H = max(H, h) end
        local smallest = w * h
        for cols = Narrowest(g, full), full - 1 do
            w, h = Size(g, cols)
            smallest = min(smallest, w * h)
        end
        area = area + smallest
    end
    -- the one placed last first
    table.sort(pinned, function(a, b)
        local p, q = a.pin.seq or 0, b.pin.seq or 0
        if p ~= q then return p > q end
        return a.key < b.key
    end)
    -- The height decides where groups pinned to the bottom go, and they decide how much room the others need: grow
    -- the window until it all fits. Far below the last pinned block there's always room, so this ends.
    H = max(H, ceil(area / W)) -- it can't be lower than this
    local rects, need
    for _ = 1, 500 do
        rects, need = Place(pinned, flowing, columns, W, H)
        if rects and need <= H then break end
        H = H + 1
    end
    local out = {}
    for _, r in ipairs(rects or {}) do out[r.key] = r end
    return out, W, H
end

-- The pin for a block dropped with its top left corner at (x, y), in a W x H window. Close to an edge it goes to the
-- edge.
function L.MakePin(x, y, w, h, W, H, seq)
    x, y = Clamp(floor(x + 0.5), 0, max(0, W - w)), Clamp(floor(y + 0.5), 0, max(0, H - h))
    local right, bottom = W - w - x, H - h - y
    local pin = { seq = seq }
    if right < x then pin.side, pin.x = "RIGHT", right else pin.side, pin.x = "LEFT", x end
    if bottom < y then pin.vert, pin.y = "BOTTOM", bottom else pin.vert, pin.y = "TOP", y end
    if pin.x <= 1 then pin.x = 0 end
    if pin.y <= 1 then pin.y = 0 end
    return pin
end

-- An item's place in its block, in units from the window's top left: i counts from 1.
function L.ItemSpot(rect, i)
    local col, row = (i - 1) % rect.cols, floor((i - 1) / rect.cols)
    return rect.x + 2 * col, rect.y + 1 + 2 * row
end
