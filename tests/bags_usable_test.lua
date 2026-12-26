-- Bags: items you can't use are greyed out.

local function Icon(bag, slot) return F.looks[PlacedAt(bag, slot).button].icon end
local function Grey(bag, slot)
    local i = Icon(bag, slot)
    local c = i._.vertex or { 1, 1, 1 }
    eq(i._.desaturated and true or false, c[1] < 1, "grey and darker go together")
    return i._.desaturated and true or false
end
local function Wait() Game.Advance(0.5) end

T("a weapon or armour type you can't use is grey, other items aren't", function()
    Game.tips[100] = { Line("One-Hand", "!Sword") }
    Game.tips[101] = { Line("Head", "Mail"), Line("40 Armor") }
    Open()
    ok(Grey(0, 2), "the sword")
    ok(not Grey(1, 1), "the helm")
    ok(not Grey(0, 3), "a potion")
end)

T("too low a level, another class or a missing skill counts too, on any item", function()
    Game.tips[101] = { Line("!Requires Level 40") }
    Game.tips[110] = { Line("!Classes: Mage") }
    Game.tips[160] = { Line("!Requires Cooking (200)"), Line("Use: Teaches you how to make a pie.") }
    Open()
    ok(Grey(1, 1)); ok(Grey(0, 3)); ok(Grey(2, 1))
end)

T("red text that isn't about you doesn't count", function()
    Game.tips[130] = { Line("!Locked"), Line("!Requires Lockpicking (25)") } -- a lockbox, which may be opened any time
    Game.tips[100] = { Line("!Durability 0 / 40"), Line("!Cannot unequip in combat") }
    Game.tips[101] = { Line("!Cannot be disenchanted") }
    Game.tips[102] = { Line("!Disenchanting requires Enchanting (25)") }
    Game.bags[0][7] = { id = 102 }
    Game.tips[140] = { Line("!You can't use that here") }
    -- the item a recipe makes is in the recipe's tooltip
    Game.tips[160] = { Line("Requires Cooking (20)"), Line("Use: Teaches you how to make a helm."), Line("Head", "!Plate") }
    Open()
    ok(not Grey(0, 4), "locked"); ok(not Grey(0, 6), "not here"); ok(not Grey(2, 1), "recipe")
    ok(not Grey(0, 2), "broken"); ok(not Grey(1, 1), "not disenchantable"); ok(not Grey(0, 7), "disenchanting skill")
end)

T("a broken weapon you can't use is still grey", function()
    Game.tips[100] = { Line("One-Hand", "!Sword"), Line("!Durability 0 / 40") }
    Open(); ok(Grey(0, 2))
end)

T("a tooltip that hasn't loaded yet is read again", function()
    Game.tips[100] = { Line("!Retrieving item information") }
    Open(); Wait(); ok(not Grey(0, 2))
    Game.tips[100] = { Line("One-Hand", "!Sword") }
    Wait(); ok(Grey(0, 2))
end)

T("a tooltip is read once while the window is open", function()
    Open(); Wait()
    local n = Game.tipsRead
    Game.Fire("BAG_UPDATE_DELAYED"); Wait(); W.Refresh(true)
    eq(Game.tipsRead, n)
end)

T("not grey any more after a level or a new skill, or when opened again", function()
    for _, event in ipairs({ "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED" }) do
        Game.tips[100] = { Line("!Requires Level 20") }
        Open(); ok(Grey(0, 2), event)
        Game.tips[100] = { Line("Requires Level 20") }
        Game.Fire(event); Game.Advance(2)
        ok(not Grey(0, 2), event)
        W.Close(); Frame()
    end
    Game.tips[100] = { Line("!Requires Honored") }
    Open(); ok(Grey(0, 2))
    W.Close(); Frame()
    Game.tips[100] = nil
    Open(); ok(not Grey(0, 2))
end)

T("the setting turns it off", function()
    Game.tips[100] = { Line("One-Hand", "!Sword") }
    ns.db.bags.unusable = false
    Open(); ok(not Grey(0, 2)); eq(Game.tipsRead, 0)
    ns.db.bags.unusable = true
    W.Refresh(true); ok(Grey(0, 2))
end)

T("an item on the cursor is still shown as picked up", function()
    Game.bags[0][3].locked = true
    Open()
    ok(Icon(0, 3)._.desaturated)
    Game.bags[0][3].locked = nil
    Game.Fire("ITEM_LOCK_CHANGED"); Frame()
    ok(not Grey(0, 3))
end)

T("another item in the slot starts afresh", function()
    Game.tips[100] = { Line("One-Hand", "!Sword") }
    Open(); ok(Grey(0, 2))
    Game.bags[0][2] = { id = 111 }
    Game.Fire("BAG_UPDATE_DELAYED"); Frame(); W.Refresh(true)
    ok(not Grey(0, 2))
end)

T("works in combat, with a hidden colour, and without tooltip data", function()
    Game.combat = true
    local secret = C_TooltipInfo.GetBagItem
    local isSecret = ns.C.IsSecret
    ns.C.IsSecret = function(v) return v == "hidden" or isSecret(v) end
    Game.tips[100] = { { leftText = "hidden", leftColor = "hidden" } }
    local good, err = pcall(function()
        Open(); ok(not Grey(0, 2)); CheckWindow()
        W.Close(); Frame()
        Game.tips[100] = { "hidden" }
        Open(); ok(not Grey(0, 2)); CheckWindow()
        W.Close(); Frame()
        C_TooltipInfo.GetBagItem = function() error("no") end
        Open(); ok(not Grey(0, 2)); CheckWindow()
        W.Close(); Frame()
        C_TooltipInfo.GetBagItem = nil
        Open(); Wait(); ok(not Grey(0, 2)); CheckWindow()
    end)
    C_TooltipInfo.GetBagItem, ns.C.IsSecret = secret, isSecret
    if not good then error(err, 0) end
end)

Done()
