-- Bags: emptying a bag, and selling junk.

-- Emptying a bag -----------------------------------------------------------

local function Total()
    local n, stacks = 0, 0
    for _, b in pairs(Game.bags) do for s = 1, b.size do if b[s] then stacks = stacks + 1; n = n + (b[s].count or 1) end end end
    return n, stacks
end
local function Used(bag) local n = 0 for s = 1, Game.bags[bag].size do if Game.bags[bag][s] then n = n + 1 end end return n end

T("emptying a bag with enough room", function()
    Open()
    local n, stacks = Total()
    ok(M.Empty(1))
    eq(Used(1), 3, "nothing is gone before the server answers")
    Game.Advance(5)
    eq(Used(1), 0); eq(M.run, nil)
    local n2, stacks2 = Total()
    eq(n2, n); eq(stacks2, stacks)
    has(LastChat(), "3 items moved"); has(LastChat(), "swap")
    eq(Game.pickups, 6, "one pick up and one put down per item")
    CheckWindow()
end)

T("one at a time, at the server's pace", function()
    Game.latency = 1
    Open(); M.Empty(1)
    Game.Advance(0.9)
    eq(Game.pickups, 2)
    Game.Advance(0.5)
    eq(Game.pickups, 4)
end)

T("not enough room: nothing moves and it says so", function()
    for s = 7, 16 do Game.bags[0][s] = { id = 1000 + s } end
    for s = 3, 5 do Game.bags[2][s] = { id = 1020 + s } end -- one free slot left for 3 items
    Open()
    local good, why = M.Empty(1)
    ok(not good)
    has(why, "Not enough room"); has(why, "2 of its 3 items")
    eq(Game.pickups, 0)
    Frame()
    has(W.noteText, "Not enough room")
end)

T("a special bag only gets what belongs in it", function()
    Bags({ [0] = { size = 2, 6948 }, [1] = { size = 4, 110, 121, 122 }, [2] = { size = 8, family = 0x20 } })
    eq(M.Check(1), 3)
    Open(); M.Empty(1); Game.Advance(4)
    eq(Used(1), 0); eq(Game.bags[0][2].id, 110); eq(Used(2), 2, "the herbs are in the herb bag")
    -- and a potion doesn't count on its room
    Bags({ [0] = { size = 1, 6948 }, [1] = { size = 4, 110 }, [2] = { size = 8, family = 0x20 } })
    local good, why = M.Check(1)
    ok(not good); has(why, "Not enough room")
    -- nor does a herb bag kept inside: its family is what it holds
    Bags({ [0] = { size = 1, 6948 }, [1] = { size = 4, 171 }, [2] = { size = 8, family = 0x20 } })
    ok(not M.Check(1))
end)

T("the reagent bag takes only reagents, and can be emptied too", function()
    Bags({ [0] = { size = 1, 6948 }, [1] = { size = 4, 120 }, [5] = { size = 6 } })
    eq(M.Check(1), 1)
    Game.bags[1][2] = { id = 110 }
    ok(not M.Check(1), "a potion doesn't go in it")
    Bags({ [0] = { size = 5, 6948 }, [5] = { size = 6, 120, 121 } })
    Open(); ok(M.Empty(5)); Game.Advance(3)
    eq(Used(5), 0); eq(Used(0), 3)
end)

T("a locked item", function()
    Game.bags[1][2].locked = true
    local good, why = M.Check(1)
    ok(not good); has(why, "Bread is in use")
    eq(Game.pickups, 0)
end)

T("an item that gets locked on the way: waits, then stops", function()
    Open(); M.Empty(1)
    Game.bags[1][2].locked = true
    Game.Advance(3)
    ok(M.run, "still waiting")
    eq(Used(1), 2)
    Game.bags[1][2].locked = false
    Game.Advance(3)
    eq(Used(1), 0, "carries on when it's free")
end)

T("an item that stays locked", function()
    Open(); M.Empty(1)
    Game.bags[1][2].locked = true
    Game.Advance(8)
    eq(M.run, nil); has(LastChat(), "Bread is in use"); has(LastChat(), "1 item moved")
end)

T("a fight halfway", function()
    Open(); M.Empty(1)
    Game.Advance(0.3)
    Game.combat = true; Game.Fire("PLAYER_REGEN_DISABLED")
    eq(M.run, nil); has(LastChat(), "fight")
    local moves = Game.pickups
    Game.Advance(3)
    eq(Game.pickups, moves, "nothing moves after it stopped")
    eq(Game.cursor, nil)
    ok(not M.Empty(1), "and it doesn't start in combat")
end)

T("you pick something up halfway", function()
    Open(); M.Empty(1)
    Game.Advance(0.1)
    C_Container.PickupContainerItem(0, 1)
    local held = Game.cursor
    Game.Advance(2)
    eq(M.run, nil); has(LastChat(), "holding something")
    eq(Game.cursor, held, "it stays on your cursor")
end)

T("the window closes halfway", function()
    Open(); M.Empty(1)
    Game.Advance(0.1)
    W.Close()
    eq(M.run, nil); has(LastChat(), "window closed")
    local moves = Game.pickups
    Game.Advance(2)
    eq(Game.pickups, moves)
    eq(select(2, Total()), 11, "every item is still there")
end)

T("the bags fill up halfway", function()
    Bags({ [0] = { size = 3, 6948 }, [1] = { size = 4, 110, 111 } })
    Open(); M.Empty(1)
    Game.bags[0][3] = { id = 1001 }
    Game.Advance(3)
    eq(M.run, nil); has(LastChat(), "no more room"); eq(Used(1), 1)
end)

T("the server never answers", function()
    Game.lost = true
    Open(); M.Empty(1); Game.Advance(8)
    eq(M.run, nil); has(LastChat(), "didn't move"); eq(Game.pickups, 2, "no second try")
end)

T("the game refuses the put-down: the item goes back", function()
    Game.refuseDrop = true
    Open(); M.Empty(1); Game.Advance(1)
    eq(M.run, nil); eq(Game.cursor, nil); eq(Game.bags[1][1].id, 101); ok(not Game.bags[1][1].locked)
end)

T("the game refuses the pick-up", function()
    Game.refusePickup = true
    Open(); M.Empty(1); Game.Advance(8)
    eq(M.run, nil); eq(Game.pickups, 1, "never puts down what it doesn't hold"); eq(Used(1), 3)
end)

T("what can't be emptied", function()
    local _, a = M.Check(0); has(a, "can't be swapped")
    local _, b = M.Check(3); has(b, "no bag")
    Bags({ [0] = { size = 4 }, [1] = { size = 4 } })
    local _, c = M.Check(1); has(c, "already empty")
end)

T("two identical stacks", function()
    Bags({ [0] = { size = 8 }, [1] = { size = 4, { 110, 5 }, { 110, 5 }, { 110, 5 } } })
    Open(); M.Empty(1); Game.Advance(4)
    eq(Used(1), 0); eq(Used(0), 3)
end)

-- Junk ---------------------------------------------------------------------

T("junk is sold only at a vendor, and only junk", function()
    Bags({ [0] = { size = 10, { 130, 3 }, 131, { 130, 1, noValue = true }, 110, 130 } })
    Open()
    ok(not M.SellJunk()); eq(#Game.uses, 0, "no vendor")
    MerchantFrame:Show(); Game.Fire("MERCHANT_SHOW"); Frame()
    has(W.noteText, "Junk: 28c")
    ok(M.SellJunk()); Game.Advance(2)
    eq(#Game.uses, 2)
    for _, u in ipairs(Game.uses) do eq(u[3], 130); ok(u[4], "vendor open") end
    has(LastChat(), "Sold 2 items of junk for 28c")
end)

T("junk moved to another group is kept, and walking away stops the sale", function()
    Bags({ [0] = { size = 10, 130, 130, 130, 130 } })
    MerchantFrame:Show()
    M.SellJunk(); Game.Advance(0.2)
    MerchantFrame:Hide(); Game.Advance(2)
    ok(#Game.uses < 4); for _, u in ipairs(Game.uses) do ok(u[4]) end
    local n = #Game.uses
    MerchantFrame:Show()
    B.MoveToGroup(130, "misc")
    ok(not M.SellJunk()); eq(#Game.uses, n)
end)

T("selling by itself when a vendor opens is off until you ask", function()
    Game.OpenMerchant(); Game.Advance(1); eq(#Game.uses, 0)
    Game.CloseMerchant(); ns.db.bags.autoSell = true
    Game.OpenMerchant(); Game.Advance(1); eq(#Game.uses, 1)
end)

T("a sale stops when you pick something up, target with a spell, or get into a fight", function()
    for _, stop in ipairs({ function() C_Container.PickupContainerItem(0, 5) end,
        function() Game.targeting = true end, function() Game.combat = true end }) do
        Reset()
        Bags({ [0] = { size = 10, 130, 130, 130, 130, 110 } })
        MerchantFrame:Show()
        ok(M.SellJunk()); eq(#Game.uses, 1)
        stop()
        Game.Advance(2)
        eq(#Game.uses, 1); eq(M.selling, false)
    end
end)

T("doesn't start while you hold something", function()
    C_Container.PickupContainerItem(0, 1)
    local good, why = M.Check(1)
    ok(not good); has(why, "Put down")
end)

T("special bags fill first, so the normal slots are left for the rest", function()
    -- the herb comes first: it has to leave the only normal slot to the potion
    Bags({ [0] = { size = 2, 6948 }, [1] = { size = 4, 121, 110 }, [2] = { size = 2, family = 0x20 } })
    eq(M.Check(1), 2)
    Open(); M.Empty(1); Game.Advance(3)
    eq(Used(1), 0); eq(Game.bags[0][2].id, 110)
end)

T("items that keep arriving in the bag don't keep it going forever", function()
    Bags({ [0] = { size = 30 }, [1] = { size = 2, 110 } })
    Open(); M.Empty(1)
    for _ = 1, 400 do
        for s = 1, 2 do Game.bags[1][s] = Game.bags[1][s] or { id = 111 } end
        Game.Advance(0.02)
    end
    eq(M.run, nil); has(LastChat(), "keep arriving")
end)

T("a move only counts once the item is unlocked in its new slot and gone from the old", function()
    Game.lost = true
    Open(); M.Empty(1)
    local item = Game.bags[1][1]
    Game.bags[0][7] = { id = item.id, locked = true }
    Game.Advance(0.3); eq(Game.pickups, 2, "still in both slots")
    Game.bags[1][1] = nil
    Game.Advance(0.3); eq(Game.pickups, 2, "still locked")
    Game.bags[0][7].locked = false
    Game.Advance(0.3); eq(Game.pickups, 4)
end)

T("a spell or the repair cursor waiting for an item: no item is touched", function()
    for _, what in ipairs({ "targeting", "repairing" }) do
        Reset(); Open()
        Game[what] = true
        local good, why = M.Empty(1)
        ok(not good); has(why, "spell")
        Game[what] = nil
        ok(M.Empty(1)); eq(Game.pickups, 2)
        Game[what] = true
        Game.Advance(3)
        eq(M.run, nil); eq(Game.pickups, 2, "no more after the spell"); has(LastChat(), "spell")
    end
end)

T("a grey quest item isn't junk", function()
    Bags({ [0] = { size = 4, { 130, 1, quest = true } } })
    MerchantFrame:Show()
    ok(not M.SellJunk())
    eq(B.GroupOf(B.Scan().items[1]), "quest")
    B.MoveToGroup(130, "junk")
    ok(not M.SellJunk(), "not even from the Junk group"); eq(#Game.uses, 0)
end)

Done()
