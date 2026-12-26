-- Bags: Pawn's green arrow on items that are an upgrade.

local function Arrow(bag, slot) return F.looks[PlacedAt(bag, slot).button].upgrade:IsShown() end
local function Wait() Game.Advance(0.5) end

T("an upgrade has Pawn's arrow and other items don't", function()
    Game.pawn.up[101] = true
    Open()
    ok(Arrow(1, 1), "the helm is an upgrade")
    ok(not Arrow(0, 2), "the sword isn't")
    ok(not Arrow(0, 3), "a potion isn't")
    local tex = F.looks[PlacedAt(1, 1).button].upgrade
    has(tex._.texture, "Pawn")
end)

T("Pawn isn't sure yet: asked again until it is", function()
    Game.pawn.up[100], Game.pawn.unsure[100] = true, true
    Open()
    ok(not Arrow(0, 2))
    Wait(); ok(not Arrow(0, 2))
    Game.pawn.unsure[100] = nil
    Wait(); ok(Arrow(0, 2))
end)

T("an answer is kept, so Pawn isn't asked over and over", function()
    Open(); Wait()
    local n = Game.pawn.asked
    Game.Fire("BAG_UPDATE_DELAYED"); Wait()
    W.Refresh(true)
    eq(Game.pawn.asked, n)
end)

T("the arrow follows Pawn when it works things out again", function()
    Game.pawn.up[101] = true
    Open(); ok(Arrow(1, 1))
    Game.pawn.up[101], Game.pawn.up[100] = nil, true
    PawnResetBags(); Wait()
    ok(not Arrow(1, 1)); ok(Arrow(0, 2))
    Game.pawn.up[101] = true
    PawnResetTooltips(); Wait()
    ok(Arrow(1, 1), "after a change in Pawn's settings")
end)

T("no flicker: an arrow stays while Pawn thinks about the same item", function()
    Game.pawn.up[101] = true
    Open(); ok(Arrow(1, 1))
    Game.pawn.unsure[101] = true
    PawnResetBags(); Wait()
    ok(Arrow(1, 1))
    Game.bags[1][1] = { id = 100 }; Game.pawn.unsure[100] = true -- another item in that slot
    Game.Fire("BAG_UPDATE_DELAYED"); W.Refresh(true)
    ok(not Arrow(1, 1), "another item doesn't get the old one's arrow")
end)

T("our own setting turns it off, whatever Pawn's option for the game's bags says", function()
    Game.pawn.up[101] = true
    ns.db.bags.pawn = false
    Open(); Wait(); ok(not Arrow(1, 1)); eq(Game.pawn.asked, 0)
    ns.db.bags.pawn = true
    for _, on in ipairs({ true, false }) do
        Game.pawn.on = on
        PawnBags:RefreshAll(); W.Refresh(true)
        ok(Arrow(1, 1))
    end
end)

T("equipping something in combat, when Pawn itself doesn't look again", function()
    Game.pawn.up[101], Game.combat = true, true
    Open(); ok(Arrow(1, 1))
    Game.pawn.up[101] = nil
    Game.Fire("PLAYER_EQUIPMENT_CHANGED", 1, false); Wait()
    ok(not Arrow(1, 1))
end)

T("a new level can make an item an upgrade", function()
    Open(); ok(not Arrow(1, 1))
    Game.pawn.up[101] = true
    Game.Fire("PLAYER_LEVEL_UP", 20)
    Game.Advance(2)
    ok(Arrow(1, 1))
end)

T("used up or moved away: no arrow on the empty slot", function()
    Game.pawn.up[101] = true
    Open(); ok(Arrow(1, 1))
    Mouse(W.frame.body)
    Game.bags[1][1] = nil
    Game.Fire("BAG_UPDATE_DELAYED"); Frame()
    ok(PlacedAt(1, 1).empty); ok(not Arrow(1, 1))
end)

T("Pawn still starting up is waited for", function()
    Game.pawn.up[101], Game.pawn.ready = true, false
    Open(); Wait(); ok(not Arrow(1, 1))
    Game.pawn.ready = true
    Wait(); ok(Arrow(1, 1))
end)

T("an error in Pawn doesn't break the bags or come back every moment", function()
    Game.pawn.broken = true
    local report, said = ns.Report, nil
    ns.Report = function(where, err) said = where .. ": " .. err end
    local good, err = pcall(function()
        Open(); Wait(); CheckWindow()
        ok(not Arrow(1, 1))
        has(said, "Pawn broke")
        local n = Game.pawn.asked
        Wait(); eq(Game.pawn.asked, n)
    end)
    ns.Report = report
    if not good then error(err, 0) end
end)

T("works in combat, and writes nothing on an item button", function()
    Game.pawn.up[101], Game.combat = true, true
    Open(); ok(Arrow(1, 1))
    for b, keys in pairs(Game.written) do eq(keys[1], nil, b:GetName() .. " got a field") end
end)

T("without Pawn there are no arrows and no errors", function()
    local ask, bags = PawnShouldItemLinkHaveUpgradeArrow, PawnBags
    PawnShouldItemLinkHaveUpgradeArrow, PawnBags = nil, nil
    local good, err = pcall(function() Open(); Wait(); ok(not Arrow(1, 1)); CheckWindow() end)
    PawnShouldItemLinkHaveUpgradeArrow, PawnBags = ask, bags
    if not good then error(err, 0) end
end)

Done()
