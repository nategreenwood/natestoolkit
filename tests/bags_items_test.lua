-- Bags: groups, sorting and searching.

-- Grouping -----------------------------------------------------------------

T("items go to the group of their kind", function()
    local want = { [6948] = "hearth", [190] = "hearth", [100] = "equipment", [101] = "equipment", [110] = "consumable",
        [120] = "trade", [130] = "junk", [140] = "quest", [150] = "keys", [160] = "recipe", [170] = "bags",
        [180] = "ammo", [6265] = "ammo", [2901] = "tools", [195] = "mounts" }
    local ids = {}
    for id in pairs(want) do ids[#ids + 1] = id end
    ids.size = #ids
    Bags({ [0] = ids })
    for _, it in ipairs(B.Scan().items) do eq(B.GroupOf(it), want[it.id], it.name) end
end)

T("a quest item by its slot, and the start of a quest", function()
    Bags({ [0] = { size = 4, { 110, 1, quest = true }, { 111, 1, questID = 5 } } })
    local items = B.Scan().items
    eq(B.GroupOf(items[1]), "quest"); eq(B.GroupOf(items[2]), "quest")
    ok(items[2].startsQuest and not items[1].startsQuest)
end)

T("the key ring's keys are in the Keys group", function()
    Game.bags[-1] = { size = 4, name = "Keys", { id = 150 } }
    Open(); CheckWindow()
    eq(PlacedAt(-1, 1).group, "keys")
    eq(W.Placed()["-1:2"], nil, "its free slots aren't shown")
    has(W.frame.free:GetText(), "19 of 30")
end)

T("moving an item to another group, and back", function()
    Open()
    W.Assign(110, "quest")
    eq(PlacedAt(0, 3).group, "quest"); eq(PlacedAt(1, 3).group, "quest", "every stack of it")
    eq(ns.db.bags.items[110], "quest")
    CheckWindow()
    W.Assign(110, "consumable")
    eq(ns.db.bags.items[110], nil, "its own group isn't saved")
    eq(PlacedAt(0, 3).group, "consumable")
end)

T("your own groups: make, fill, rename, delete", function()
    Open()
    local key = B.AddGroup("  Raid stuff ")
    ok(key)
    local dup, why = B.AddGroup("raid STUFF")
    ok(not dup); has(why, "already")
    ok(not B.AddGroup("  "))
    W.Refresh(true)
    ok(W.layout.rects[key], "an empty group of yours is shown, so you can drop items on it")
    W.Assign(100, key)
    eq(PlacedAt(0, 2).group, key)
    ok(B.RenameGroup(key, "Raid"))
    eq(B.Group(key).label, "Raid")
    local taken, says = B.RenameGroup(key, "junk")
    ok(not taken); has(says, "already have a group called Junk")
    ok(B.RenameGroup(key, "RAID") and B.RenameGroup(key, "Raid"), "its own name in other letters is fine")
    W.Pin(key, { side = "LEFT", x = 0, vert = "TOP", y = 0, seq = 1 })
    ok(B.RemoveGroup(key))
    W.Refresh(true)
    eq(PlacedAt(0, 2).group, "equipment")
    eq(ns.db.bags.pins[key], nil)
    ok(B.AddGroup("Another") ~= key, "a new group never gets an old one's items")
end)

T("dropping an item on a group's name only changes its group", function()
    Open()
    local key = B.AddGroup("Mine"); W.Refresh(true)
    local header
    for _, k in ipairs({ key }) do
        local r = W.layout.rects[k]
        local bl, _, _, bt = Game.Rect(W.frame.body)
        Game.mouse = { bl + r.x * W.layout.unit + 5, bt - r.y * W.layout.unit - 5 }
    end
    C_Container.PickupContainerItem(0, 2)
    ok(CursorHasItem())
    for _, f in ipairs(Game.Frames()) do
        if f._.scripts.OnReceiveDrag and f:GetParent() == W.frame.body and f:IsMouseOver() then header = f end
    end
    ok(header, "found the header under the mouse")
    Game.Run(header, "OnReceiveDrag")
    ok(not CursorHasItem())
    eq(Game.bags[0][2].id, 100, "the item stays in its slot")
    eq(PlacedAt(0, 2).group, key)
end)

-- Sorting ------------------------------------------------------------------

local function Order(how, reverse)
    local names = {}
    for _, it in ipairs(B.Sort(B.Scan().items, how, reverse)) do names[#names + 1] = it.name end
    return table.concat(names, ",")
end

T("sorting", function()
    Bags({ [0] = { size = 6, 102, 100, 101, 110 }, [1] = { size = 4, { 110, 9 } } })
    eq(Order("quality"), "Blue Helm,Old Sword,Healing Potion,Healing Potion,Cloth Robe")
    eq(Order("name"), "Blue Helm,Cloth Robe,Healing Potion,Healing Potion,Old Sword")
    eq(Order("ilvl"), "Blue Helm,Old Sword,Cloth Robe,Healing Potion,Healing Potion")
    eq(Order("type"), "Healing Potion,Healing Potion,Old Sword,Cloth Robe,Blue Helm")
    eq(Order("bag"), "Cloth Robe,Old Sword,Blue Helm,Healing Potion,Healing Potion")
    eq(Order("name", true), "Old Sword,Healing Potion,Healing Potion,Cloth Robe,Blue Helm")
    eq(B.Sort(B.Scan().items, "name")[3].count, 9, "the bigger stack first")
end)

T("the Sort button uses the game's own sort", function()
    Open()
    W.SortBags(); eq(Game.sorted, 1)
    C_Container.PickupContainerItem(0, 1)
    W.SortBags(); eq(Game.sorted, 1, "not with an item on the cursor")
end)

-- Searching ----------------------------------------------------------------

T("searching by name, type, quality, item level and binding", function()
    Bags({ [0] = { size = 10, 100, { 101, 1, bound = true }, 110, 120, 102, 130 } })
    B.Arrange(B.Scan())
    local function Find(text)
        local names = {}
        for _, it in ipairs(B.Scan().items) do if B.Matches(it, text) then names[#names + 1] = it.name end end
        return table.concat(names, ",")
    end
    eq(Find("POTION"), "Healing Potion")
    eq(Find("cloth"), "Linen Cloth,Cloth Robe")
    eq(Find("rare"), "Blue Helm")
    eq(Find("uncommon sword"), "Old Sword")
    eq(Find("head"), "Blue Helm")
    eq(Find("junk"), "Broken Tooth")
    eq(Find("ilvl>24"), "Old Sword,Blue Helm")
    eq(Find("ilvl<30 armor"), "Cloth Robe")
    eq(Find("bound"), "Blue Helm")
    eq(Find("unbound sword"), "Old Sword"); eq(Find("unbound helm"), "")
    eq(Find("ilvl=25"), "Old Sword")
    eq(Find("100%"), "", "no pattern characters")
    eq(Find("("), "")
    eq(#Find(""), #"Old Sword,Blue Helm,Healing Potion,Linen Cloth,Cloth Robe,Broken Tooth")
end)

T("the search box dims what doesn't match, and clears when the window closes", function()
    Open()
    W.frame.search:SetText("potion")
    local function Dimmed(bag, slot) return F.looks[PlacedAt(bag, slot).button].dim:IsShown() end
    ok(not Dimmed(0, 3)); ok(Dimmed(0, 1)); ok(not Dimmed(1, 3))
    W.Close(); Frame(); Open()
    ok(not Dimmed(0, 1))
end)

Done()
