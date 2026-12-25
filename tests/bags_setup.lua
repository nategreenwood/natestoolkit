-- What the bags tests share: made-up items and bags, a fresh start for every test, and checks on the window.
-- Each *_test.lua runs in its own Lua, after wow_stub.lua, the addon and this file.

ns = NTK_TEST_NS
B, L, M, W, F, H = ns.Bags, ns.BagLayout, ns.BagMover, ns.BagWindow, ns.BagButtons, ns.BagHooks

TEST_FAILED = 0
local passed, errors = 0, {}
local clock = os.clock
function out(s) io.write(s, "\n") end

ns.Report = function(where, err) errors[#errors + 1] = where .. ": " .. tostring(err) end

function eq(a, b, what)
    if a ~= b then error((what or "value") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
end
function ok(v, what) if not v then error(what or "expected true", 2) end end
function has(text, part)
    if not tostring(text):find(part, 1, true) then error("expected '" .. part .. "' in: " .. tostring(text), 2) end
end

---------------------------------------------------------------------------
-- The pretend items
---------------------------------------------------------------------------

local function I(id, name, quality, classID, subID, t)
    t = t or {}
    t.name, t.quality, t.classID, t.subID = name, quality, classID, subID
    Game.items[id] = t
end
I(6948, "Hearthstone", 1, 15, 0, { type = "Miscellaneous" })
I(100, "Old Sword", 2, 2, 7, { type = "Weapon", subtype = "One-Handed Swords", loc = "INVTYPE_WEAPON", ilvl = 25 })
I(101, "Blue Helm", 3, 4, 3, { type = "Armor", subtype = "Mail", loc = "INVTYPE_HEAD", ilvl = 40 })
I(102, "Cloth Robe", 1, 4, 1, { type = "Armor", subtype = "Cloth", loc = "INVTYPE_CHEST", ilvl = 5 })
I(110, "Healing Potion", 1, 0, 1, { type = "Consumable", subtype = "Potion" })
I(111, "Bread", 1, 0, 5, { type = "Consumable", subtype = "Food & Drink" })
I(120, "Linen Cloth", 1, 7, 5, { type = "Trade Goods", subtype = "Cloth", reagent = true })
I(121, "Peacebloom", 1, 7, 9, { type = "Trade Goods", subtype = "Herb", family = 0x20, reagent = true })
I(122, "Silverleaf", 1, 7, 9, { type = "Trade Goods", subtype = "Herb", family = 0x20, reagent = true })
I(130, "Broken Tooth", 0, 15, 0, { type = "Miscellaneous", subtype = "Junk", price = 7 })
I(131, "Grey Pebble", 0, 15, 0, { type = "Miscellaneous", subtype = "Junk", price = 0 })
I(140, "Gnoll Paw", 1, 12, 0, { type = "Quest" })
I(150, "Iron Key", 1, 13, 0, { type = "Key" })
I(160, "Recipe: Pie", 1, 9, 5, { type = "Recipe" })
I(170, "Small Pouch", 1, 1, 0, { type = "Container", family = 0 })
I(171, "Herb Pouch", 1, 1, 2, { type = "Container", family = 0x20 })
I(180, "Rough Arrow", 1, 6, 2, { type = "Projectile" })
I(6265, "Soul Shard", 1, 15, 0, { type = "Miscellaneous" })
I(2901, "Mining Pick", 1, 2, 14, { type = "Weapon", loc = "INVTYPE_WEAPON" })
I(190, "Odd Hearthstone", 3, 15, 0, { spell = 8690 })
I(195, "Brown Horse", 3, 15, 5, {})
for i = 1, 60 do I(1000 + i, "Thing " .. i, 1, 0, 0, { type = "Consumable" }) end

-- bags: { [bag] = { size, ids } }; an id, or { id, count, ... } per slot, false for an empty one.
function Bags(t)
    Game.bags = {}
    for bag, def in pairs(t) do
        local b = { size = def.size, family = def.family, name = def.name or (bag == 0 and "Backpack" or "Pouch " .. bag) }
        for slot, x in ipairs(def) do
            if x then b[slot] = type(x) == "table" and { id = x[1], count = x[2], locked = x.locked, bound = x.bound,
                noValue = x.noValue, quest = x.quest, questID = x.questID } or { id = x } end
        end
        Game.bags[bag] = b
    end
end

function Standard()
    Bags({
        [0] = { size = 16, 6948, 100, 110, 130, 120, 140 },
        [1] = { size = 8, 101, 111, { 110, 5 } },
        [2] = { size = 6, 160, 170 },
    })
end

-- A fresh start for every test: default settings with the tool on, standard bags, everything closed.
function Reset()
    Game.targeting, Game.repairing = nil, nil
    Game.combat, Game.cursor, Game.lost, Game.refuseDrop, Game.refusePickup = false, nil, nil, nil, nil
    Game.latency, Game.addons, Game.combined, Game.context, Game.money = 0.2, nil, false, nil, 12345
    Game.mouse = { 0, 0 }
    MerchantFrame:Hide(); MailFrame:Hide(); BankFrame:Hide()
    if W.IsShown() then W.Close() end
    M.run, M.selling, M.message = nil, false, nil
    ns.db.bags = ns.CopyDefaults(B.DEFAULTS, {})
    ns.db.bags.enabled = true
    Standard()
    ns.Reload()
    CloseAllBags()
    Game.Advance(0.5)
    Game.chat, Game.uses, Game.pickups, Game.menuOpened, Game.new, Game.sorted = {}, {}, 0, nil, {}, nil
    wipe(errors)
end

function T(name, fn)
    local start = clock()
    local good, err = pcall(function()
        Reset()
        fn()
        if errors[1] then error("reported an error: " .. errors[1], 0) end
    end)
    if good then passed = passed + 1 else
        TEST_FAILED = TEST_FAILED + 1
        out("  FAIL " .. name .. "\n       " .. tostring(err))
    end
    if clock() - start > 5 then out(string.format("  slow: %s (%.0f s)", name, clock() - start)) end
end

function LastChat() return Game.chat[#Game.chat] or "" end

function Done() out(string.format("  %d passed, %d failed", passed, TEST_FAILED)) end

function Frame() Game.Advance(0.02) end
function Open() W.Open(); Frame() end
function PlacedAt(bag, slot) return W.Placed()[bag .. ":" .. slot] end
function GameBagsShown()
    if ContainerFrameCombinedBags:IsVisible() then return true end
    for i = 1, 7 do if _G["ContainerFrame" .. i]:IsVisible() then return true end end
    return false
end
function Mouse(f) -- puts the mouse in the middle of a frame
    local l, b, r, t = Game.Rect(f)
    Game.mouse = { (l + r) / 2, (b + t) / 2 }
end

-- Every item in the bags is in the window exactly once, no two blocks overlap and nothing sticks out.
function CheckWindow()
    local lay = W.layout
    for a, r in pairs(lay.rects) do
        ok(r.x >= 0 and r.y >= 0 and r.x + r.w <= lay.W and r.y + r.h <= lay.H, a .. " sticks out")
        for b, s in pairs(lay.rects) do
            if a ~= b then
                ok(r.x + r.w <= s.x or s.x + s.w <= r.x or r.y + r.h <= s.y or s.y + s.h <= r.y, a .. " overlaps " .. b)
            end
        end
    end
    local boxes = {}
    local bl, bb, br, bt = Game.Rect(W.frame.body)
    for key, it in pairs(W.Placed()) do
        ok(it.button:IsVisible(), key .. " isn't visible")
        eq(it.button:GetID(), it.slot, "button slot")
        eq(it.button:GetParent():GetID(), it.bag, "button bag")
        local l, b, r, t = Game.Rect(it.button)
        ok(l >= bl - 0.01 and r <= br + 0.01 and b >= bb - 0.01 and t <= bt + 0.01, key .. " is outside the item area")
        for _, o in ipairs(boxes) do
            ok(r <= o[1] + 0.01 or o[3] <= l + 0.01 or t <= o[2] + 0.01 or o[4] <= b + 0.01, key .. " overlaps " .. o[5])
        end
        boxes[#boxes + 1] = { l, b, r, t, key }
    end
    local n = 0
    for bag, def in pairs(Game.bags) do
        for slot = 1, def.size do
            if def[slot] then
                n = n + 1
                local it = PlacedAt(bag, slot)
                ok(it and it.id == def[slot].id, "item missing: " .. bag .. ":" .. slot)
            end
        end
    end
    local shown = 0
    for _, it in pairs(W.Placed()) do if not it.empty then shown = shown + 1 end end
    eq(shown, n, "items shown")
end

---------------------------------------------------------------------------

Game.Fire("ADDON_LOADED", "NatesToolkit")
Game.Fire("PLAYER_LOGIN")
Game.Advance(1)

-- The header button of a group, by its place.
function HeaderOf(key)
    local r = W.layout.rects[key]
    local bl, _, _, bt = Game.Rect(W.frame.body)
    local x, y = bl + r.x * W.layout.unit, bt - r.y * W.layout.unit
    for _, f in ipairs(Game.Frames()) do
        if f:GetParent() == W.frame.body and f._.scripts.OnReceiveDrag and f:IsVisible() then
            local l, _, _, t = Game.Rect(f)
            if abs(l - x) < 0.01 and abs(t - y) < 0.01 then return f end
        end
    end
    error("no header for " .. key)
end
