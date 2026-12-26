-- Nate's Toolkit bags: settings, what's in the bags, item groups, sorting and searching.
--
-- The tool is six files:
--   Bags.lua       this one: reads the bags, puts items into groups, sorts and searches. Draws nothing.
--   BagLayout.lua  where each group goes in the window, pinned ones included. Plain arithmetic.
--   BagMover.lua   emptying a bag into the others, and selling junk: the only code that moves items by itself.
--   BagButtons.lua the item buttons.
--   BagWindow.lua  the window.
--   BagHooks.lua   taking over from the game's own bags, the events and /ntk bags.
--
-- An item's group comes from its class, subclass or ID, unless you moved it: cfg.items[itemID] = group key.

local _, ns = ...
local C = ns.C

local B = {}
ns.Bags = B

B.DEFAULTS = {
    enabled = false,
    giveWay = true,       -- while another bag addon is loaded, leave the bags to it
    columns = 12,         -- items per row
    size = 36,            -- item size (px)
    spacing = 4,
    scale = 1,
    sort = "quality",     -- quality | name | type | ilvl | bag
    reverse = false,
    empty = "stack",      -- stack (one tile with the number of free slots) | all (every free slot)
    ilvl = true,          -- item level on equipment
    quality = true,       -- border in the item's quality colour
    pawn = true,          -- Pawn's arrow on upgrades, with that addon
    unusable = true,      -- grey out what your character can't use
    new = true,           -- glow on items you just got
    byBag = "off",        -- off | fill | outline: colour every item by the bag it's in
    bagBar = true,
    autoSell = false,     -- sell junk when a vendor opens
    pins = {},            -- [group] = { side, x, vert, y, seq }, see BagLayout.lua
    items = {},           -- [itemID] = group you moved it to
    custom = {},          -- groups you made: { { key, name }, ... }
    collapsed = {},       -- [group] = true
    nextId = 1,           -- for the next group you make
    -- pos: { point, x, y }, set when you move the window
}

local function Cfg() return ns.db.bags end
B.Cfg = Cfg

local function Plain(v) if C.IsSecret(v) then return nil end return v end

function B.Init()
    ns.db.bags = ns.CopyDefaults(B.DEFAULTS, ns.db.bags or {})
end

-- Keeps the switch, the window's place, and the groups you made with what's in them.
function B.RestoreDefaults()
    local old = Cfg()
    local new = ns.CopyDefaults(B.DEFAULTS, {})
    for _, k in ipairs({ "enabled", "pos", "pins", "items", "custom", "collapsed", "nextId", "toldGiveWay" }) do
        new[k] = old[k]
    end
    ns.db.bags = new
    ns.Reload()
end

---------------------------------------------------------------------------
-- Giving way to another bag addon
---------------------------------------------------------------------------

local OTHERS = {
    { "Baganator", "Baganator" }, { "Bagnon", "Bagnon" }, { "AdiBags", "AdiBags" }, { "ArkInventory", "ArkInventory" },
    { "BetterBags", "BetterBags" }, { "Combuctor", "Combuctor" }, { "Inventorian", "Inventorian" },
    { "LiteBag", "LiteBag" }, { "OneBag3", "OneBag3" }, { "TBag", "TBag" }, { "Sorted", "Sorted" },
    { "Bagshui", "Bagshui" }, { "cargBags_Nivaya", "cargBags Nivaya" },
    { "ElvUI", "ElvUI", function() -- only if its bags are on
        local E = ElvUI[1]
        return E.private.bags.enable
    end },
}

function B.OtherBagAddon()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not loaded then return nil end
    for _, o in ipairs(OTHERS) do
        local ok, yes = pcall(loaded, o[1])
        if ok and yes then
            local ok2, on = true, true
            if o[3] then ok2, on = pcall(o[3]) end
            if ok2 and on then return o[2] end
        end
    end
    return nil
end

function B.GivingWayTo()
    if not ns.db or not Cfg().giveWay then return nil end
    return B.OtherBagAddon()
end

-- Our bags are used: switched on, and not giving way.
function B.Active()
    return ns.db ~= nil and ns.db.bags ~= nil and Cfg().enabled and not B.GivingWayTo() or false
end

---------------------------------------------------------------------------
-- Which bags there are
---------------------------------------------------------------------------

local BACKPACK, LAST_BAG = 0, 4
local REAGENT_BAG = 5 -- on clients with a reagent bag slot (WoW Forever has one)
B.BACKPACK = BACKPACK

-- The key ring's bag number, or nil. It differs between clients (-1 on WoW Forever, -2 on Classic).
function B.KeyRing()
    return KEYRING_CONTAINER or (Enum and Enum.BagIndex and Enum.BagIndex.Keyring) or nil
end

local function HasReagentSlot()
    return (NUM_REAGENTBAG_FRAMES or NUM_REAGENTBAG_SLOTS or 0) > 0
end

-- Bag slots in order: the backpack, the four bags, the reagent bag where there is one.
function B.HeldBags()
    local list = {}
    for bag = BACKPACK, LAST_BAG do list[#list + 1] = bag end
    if HasReagentSlot() then list[#list + 1] = REAGENT_BAG end
    return list
end

-- true for the bags the window shows.
function B.IsHeld(bag)
    if type(bag) ~= "number" then return false end
    return (bag >= BACKPACK and bag <= LAST_BAG) or (bag == REAGENT_BAG and HasReagentSlot()) or bag == B.KeyRing()
end

function B.NumSlots(bag)
    local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
    n = ok and Plain(n) or 0
    return type(n) == "number" and n or 0
end

-- The kinds of items a special bag takes, as a bit field; 0 = a normal bag. The reagent bag may not say what it
-- is, so it counts as special either way (see B.BagTakes).
function B.BagFamily(bag)
    if bag == BACKPACK then return 0 end
    local ok, _, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
    family = ok and Plain(family)
    return type(family) == "number" and family or 0
end

function B.IsSpecial(bag)
    return bag == REAGENT_BAG or bag == B.KeyRing() or B.BagFamily(bag) ~= 0
end

function B.BagName(bag)
    if bag == B.KeyRing() then return KEYRING or "Key ring" end
    local ok, name = pcall(C_Container.GetBagName, bag)
    name = ok and Plain(name)
    if type(name) == "string" and name ~= "" then return name end
    return bag == BACKPACK and (BACKPACK_TOOLTIP or "Backpack") or ("Bag " .. bag)
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------

local CLASS = { CONSUMABLE = 0, CONTAINER = 1, WEAPON = 2, GEM = 3, ARMOR = 4, REAGENT = 5, PROJECTILE = 6,
    TRADE = 7, ENHANCEMENT = 8, RECIPE = 9, QUIVER = 11, QUEST = 12, KEY = 13, MISC = 15 }
B.CLASS = CLASS

local function ItemInfo(item)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not fn then return false end
    return pcall(fn, item)
end

-- What doesn't change about an item, by its link: class, type names, item level, sell price, ... Kept once the
-- client has all of it; until then `complete` is nil and GET_ITEM_INFO_RECEIVED brings a refresh.
local static = {}
function B.Static(link, id)
    local key = link or id
    if static[key] then return static[key] end
    local s = {}
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if instant then
        local ok, _, itype, subtype, loc, _, classID, subID = pcall(instant, id)
        if ok then
            s.type, s.subtype, s.loc, s.classID, s.subID = Plain(itype), Plain(subtype), Plain(loc), Plain(classID),
                Plain(subID)
        end
    end
    local ok, name, _, quality, ilvl, _, _, _, maxStack, _, _, price, _, _, _, _, _, reagent = ItemInfo(key)
    name = ok and Plain(name)
    if name then
        s.name, s.quality, s.ilvl, s.maxStack = name, Plain(quality), Plain(ilvl), Plain(maxStack)
        s.price, s.reagent = Plain(price), Plain(reagent) and true or false
        local detailed = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
        if detailed and link then
            local ok2, real = pcall(detailed, link)
            real = ok2 and Plain(real)
            if type(real) == "number" then s.ilvl = real end
        end
        s.complete = true
        static[key] = s
    end
    return s
end

-- One slot's item, or nil when it's empty.
function B.ReadSlot(bag, slot)
    local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
    if not ok or type(info) ~= "table" then return nil end
    local id = Plain(info.itemID)
    if not id then return nil end
    local link = Plain(info.hyperlink)
    local s = B.Static(link, id)
    local it = {
        bag = bag, slot = slot, id = id, link = link, icon = Plain(info.iconFileID),
        count = Plain(info.stackCount) or 1, locked = Plain(info.isLocked) and true or false,
        bound = Plain(info.isBound) and true or false, noValue = Plain(info.hasNoValue) and true or false,
        name = Plain(info.itemName) or s.name or (link and link:match("%[(.-)%]")) or "",
        quality = Plain(info.quality) or s.quality or 1, readable = Plain(info.isReadable) and true or false,
        type = s.type or "", subtype = s.subtype or "", loc = s.loc or "", classID = s.classID or -1,
        subID = s.subID or -1, ilvl = s.ilvl or 0, price = s.price or 0, reagent = s.reagent, complete = s.complete,
    }
    if C_Container.GetContainerItemQuestInfo then
        local ok2, q = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
        if ok2 and type(q) == "table" then
            local questID = Plain(q.questID)
            it.quest = (Plain(q.isQuestItem) or questID) and true or false
            it.startsQuest = questID and not Plain(q.isActive) or false
        end
    end
    return it
end

---------------------------------------------------------------------------
-- Can your character use an item?
---------------------------------------------------------------------------

-- The game writes what stops you in red in the item's tooltip: your class or level, a weapon or armour type you haven't
-- learned, a missing profession. That covers every class without a list of who can wear what.
local usable = {} -- [link] = true or false

local function IsRed(color)
    if C.IsSecret(color) or type(color) ~= "table" then return false end
    local r, g, b = Plain(color.r), Plain(color.g), Plain(color.b)
    return type(r) == "number" and type(g) == "number" and type(b) == "number" and r > 0.95 and g < 0.2 and b < 0.2
end

-- Red text that's about the item, the place or the moment, not about you. By the names of the game's own texts, so it
-- works in every language; of a text with a number in it, the part before the number.
local NOT_YOU = { "SPELL_FAILED_NOT_HERE", "CANNOT_UNEQUIP_COMBAT", "ITEM_DISENCHANT_NOT_DISENCHANTABLE",
    "ITEM_SCRAPABLE_NOT", "ITEM_DISENCHANT_MIN_SKILL", "DURABILITY_TEMPLATE" }

local function IsAboutYou(text)
    if type(text) ~= "string" then return true end
    for _, name in ipairs(NOT_YOU) do
        local known = _G[name]
        if type(known) == "string" then
            local start = known:match("^[^%%]+")
            if text == known or (start and start ~= known and text:find(start, 1, true) == 1) then return false end
        end
    end
    return true
end

-- true, false, or nil while the tooltip hasn't loaded: ask again a bit later.
local function ReadUsable(it)
    if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return true end
    local ok, data = pcall(C_TooltipInfo.GetBagItem, it.bag, it.slot)
    if not ok or C.IsSecret(data) or type(data) ~= "table" then return true end
    local lines = data.lines
    if C.IsSecret(lines) or type(lines) ~= "table" then return true end
    local red = false
    for _, line in ipairs(lines) do
        if C.IsSecret(line) or type(line) ~= "table" then return true end
        local text = Plain(line.leftText)
        if text and text == RETRIEVING_ITEM_INFO then return nil end
        -- a lockbox: what it asks for is to open it, and once it's open anyone can use it
        if text and text == LOCKED then return true end
        -- under a recipe's "Use:" comes the item it makes, with that item's own red lines
        if it.classID == B.CLASS.RECIPE and type(text) == "string" and ITEM_SPELL_TRIGGER_ONUSE
            and text:find(ITEM_SPELL_TRIGGER_ONUSE, 1, true) == 1 then break end
        if (IsRed(line.leftColor) and IsAboutYou(text)) or IsRed(line.rightColor) then red = true end
    end
    return not red
end

function B.IsUsable(it)
    if not it.link then return true end
    local known = usable[it.link]
    if known == nil then
        known = ReadUsable(it)
        usable[it.link] = known
    end
    return known
end

function B.ForgetUsable() wipe(usable) end

---------------------------------------------------------------------------
-- Pawn: is an item an upgrade?
---------------------------------------------------------------------------

-- The Pawn addon puts its green arrow only on the game's own bag buttons, so this window asks it about each item.
-- Pawn's own option for arrows in bags isn't looked at: it's off by default on this client. cfg.pawn is ours.
local upgrades = {} -- [link] = what Pawn said

-- true or false, or nil while Pawn can't tell yet (it limits how much it works out at a time): ask again a bit later.
function B.IsUpgrade(link)
    if not link or type(PawnShouldItemLinkHaveUpgradeArrow) ~= "function" then return false end
    if PawnIsReady and not PawnIsReady() then return nil end
    local known = upgrades[link]
    if known ~= nil then return known end
    local ok, up = pcall(PawnShouldItemLinkHaveUpgradeArrow, link, true) -- true: not what you're too low level for
    if not ok then
        ns.Report("Pawn", up)
        up = false
    end
    if up ~= nil then upgrades[link] = up and true or false end
    return up
end

function B.ForgetUpgrades() wipe(upgrades) end

-- Everything in the bags: items, a list; free, [bag] = { slot, ... }; counts, [bag] = { used, size }.
function B.Scan()
    local data = { items = {}, free = {}, counts = {} }
    local function Read(bag, keepFree)
        local size, used, free = B.NumSlots(bag), 0, {}
        for slot = 1, size do
            local it = B.ReadSlot(bag, slot)
            if it then
                used = used + 1
                data.items[#data.items + 1] = it
            else
                free[#free + 1] = slot
            end
        end
        data.counts[bag] = { used = used, size = size }
        if keepFree and size > 0 then data.free[bag] = free end
    end
    for _, bag in ipairs(B.HeldBags()) do Read(bag, true) end
    if B.KeyRing() then Read(B.KeyRing(), false) end -- its free slots aren't room for anything but keys
    return data
end

---------------------------------------------------------------------------
-- Groups
---------------------------------------------------------------------------

-- The built-in groups, in the order they fill the window.
B.GROUPS = {
    { key = "equipment", label = "Equipment" },
    { key = "consumable", label = "Consumables" },
    { key = "quest",     label = "Quest" },
    { key = "trade",     label = "Trade Goods" },
    { key = "reagent",   label = "Reagents" },
    { key = "recipe",    label = "Recipes" },
    { key = "ammo",      label = "Ammo and Shards" },
    { key = "tools",     label = "Tools" },
    { key = "mounts",    label = "Mounts and Pets" },
    { key = "keys",      label = "Keys" },
    { key = "bags",      label = "Bags" },
    { key = "misc",      label = "Other" },
    { key = "junk",      label = "Junk" },
    { key = "hearth",    label = "Hearthstones" },
    { key = "free",      label = "Free Space" },
}

-- Your own groups first, then the built-in ones: { { key, label, custom }, ... }
function B.GroupList()
    local list = {}
    for _, g in ipairs(Cfg().custom) do list[#list + 1] = { key = g.key, label = g.name, custom = true } end
    for _, g in ipairs(B.GROUPS) do list[#list + 1] = g end
    return list
end

function B.Group(key)
    for _, g in ipairs(B.GroupList()) do if g.key == key then return g end end
    return nil
end

-- The Hearthstone and other items that take you somewhere.
local HEARTH = {}
for _, id in ipairs({ 6948, 18984, 18986, 28585, 30542, 30544, 32757, 37863 }) do HEARTH[id] = true end
local HEARTH_SPELL = 8690

-- Profession tools, which the game lists as weapons, trade goods or odds and ends.
local TOOLS = {}
for _, id in ipairs({ 2901, 4471, 5956, 6218, 6219, 6339, 7005, 9149, 10498, 11130, 11145, 12709, 16207, 20815, 20824,
    22461, 22462, 22463 }) do TOOLS[id] = true end
local SOUL_SHARD = 6265

local hearthCache = {}
local function IsHearth(it)
    if HEARTH[it.id] then return true end
    if hearthCache[it.id] ~= nil then return hearthCache[it.id] end
    -- another look of the Hearthstone: the client says which one you carry, or the item casts the same spell
    local yes = false
    if C_Container.PlayerHasHearthstone then
        local ok, id = pcall(C_Container.PlayerHasHearthstone)
        yes = ok and Plain(id) == it.id
    end
    local getSpell = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not yes and getSpell then
        local ok, name, spell = pcall(getSpell, it.id)
        name, spell = ok and Plain(name), ok and Plain(spell)
        yes = spell == HEARTH_SPELL or (name and name == C.SpellName(HEARTH_SPELL)) or false
    end
    if it.complete then hearthCache[it.id] = yes end
    return yes
end

-- The group an item belongs to by itself.
function B.AutoGroup(it)
    local class, sub = it.classID, it.subID
    if it.bag == B.KeyRing() or class == CLASS.KEY then return "keys" end
    if IsHearth(it) then return "hearth" end
    if it.quest or class == CLASS.QUEST then return "quest" end
    if it.quality == 0 then return "junk" end
    if TOOLS[it.id] then return "tools" end
    if it.id == SOUL_SHARD or class == CLASS.PROJECTILE then return "ammo" end
    if class == CLASS.WEAPON then return (sub == 14 or sub == 20) and "tools" or "equipment" end -- 20: fishing poles
    if class == CLASS.ARMOR then return "equipment" end
    if class == CLASS.CONSUMABLE or class == CLASS.ENHANCEMENT then return "consumable" end
    if class == CLASS.TRADE or class == CLASS.GEM then return "trade" end
    if class == CLASS.REAGENT then return "reagent" end
    if class == CLASS.RECIPE then return "recipe" end
    if class == CLASS.CONTAINER or class == CLASS.QUIVER then return "bags" end
    if class == CLASS.MISC then
        if sub == 1 then return "reagent" end
        if sub == 2 or sub == 5 then return "mounts" end
    end
    return "misc"
end

-- The group it's shown in: the one you moved it to, while that still exists.
function B.GroupOf(it)
    local key = Cfg().items[it.id]
    if key and key ~= "free" and B.Group(key) then return key end
    return B.AutoGroup(it)
end

-- Moves every item with this ID to a group (nil: back to its own).
function B.MoveToGroup(id, key)
    if key == "free" then return end
    Cfg().items[id] = key
end

-- The name without spaces around it, or nil and what's wrong with it. key: the group that's getting it.
local function CheckName(name, key)
    name = strtrim(name or "")
    if name == "" then return nil, "Type a name first." end
    for _, g in ipairs(B.GroupList()) do
        if g.key ~= key and g.label:lower() == name:lower() then
            return nil, "You already have a group called " .. g.label .. "."
        end
    end
    return name
end

function B.AddGroup(name)
    local why
    name, why = CheckName(name)
    if not name then return nil, why end
    local cfg = Cfg()
    local key = "user" .. cfg.nextId
    cfg.nextId = cfg.nextId + 1
    table.insert(cfg.custom, { key = key, name = name })
    return key
end

function B.RenameGroup(key, name)
    local why
    name, why = CheckName(name, key)
    if not name then return false, why end
    for _, g in ipairs(Cfg().custom) do
        if g.key == key then g.name = name; return true end
    end
    return false
end

-- Deletes a group you made. Its items go back to their own groups.
function B.RemoveGroup(key)
    local cfg = Cfg()
    for i, g in ipairs(cfg.custom) do
        if g.key == key then
            table.remove(cfg.custom, i)
            for id, k in pairs(cfg.items) do if k == key then cfg.items[id] = nil end end
            cfg.pins[key], cfg.collapsed[key] = nil, nil
            return true
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Sorting
---------------------------------------------------------------------------

B.SORTS = { { "quality", "Quality" }, { "name", "Name" }, { "type", "Type" }, { "ilvl", "Item level" }, { "bag", "Bag" } }

-- Fields to compare, one after the other; a minus sign means highest first. Every order ends with the slot, so two
-- items never tie and an unchanged bag never shuffles.
local ORDER = {
    quality = { "-quality", "classID", "subID", "-ilvl", "lower", "id", "-count" },
    name = { "lower", "-quality", "-ilvl", "id", "-count" },
    type = { "classID", "subID", "loc", "-quality", "-ilvl", "lower", "id", "-count" },
    ilvl = { "-ilvl", "-quality", "lower", "id", "-count" },
    bag = {},
}

function B.Sort(items, how, reverse)
    local order = {}
    for _, f in ipairs(ORDER[how] or ORDER.quality) do
        local down = f:sub(1, 1) == "-"
        order[#order + 1] = { down and f:sub(2) or f, down }
    end
    for _, it in ipairs(items) do it.lower = it.name:lower() end
    table.sort(items, function(a, b)
        if reverse then a, b = b, a end
        for _, f in ipairs(order) do
            local x, y = a[f[1]], b[f[1]]
            if x ~= y then
                if f[2] then return x > y end
                return x < y
            end
        end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    return items
end

-- The items by group, sorted: { [key] = { item, ... } }. "free" holds the free slots: a tile for the normal bags
-- and one for each special bag, or every slot with the "all" setting. free = how many slots a tile stands for.
function B.Arrange(data)
    local cfg = Cfg()
    local groups = {}
    for _, it in ipairs(data.items) do
        local key = B.GroupOf(it)
        it.group = key
        groups[key] = groups[key] or {}
        table.insert(groups[key], it)
    end
    for _, list in pairs(groups) do B.Sort(list, cfg.sort, cfg.reverse) end
    local free, normal = {}, nil
    for _, bag in ipairs(B.HeldBags()) do
        local slots = data.free[bag] or {}
        if cfg.empty == "all" then
            for _, slot in ipairs(slots) do free[#free + 1] = { bag = bag, slot = slot, empty = true } end
        elseif slots[1] then
            if B.IsSpecial(bag) then
                free[#free + 1] = { bag = bag, slot = slots[1], empty = true, free = #slots }
            elseif normal then
                normal.free, normal.several = normal.free + #slots, true
            else
                normal = { bag = bag, slot = slots[1], empty = true, free = #slots }
                table.insert(free, 1, normal)
            end
        end
    end
    for _, t in ipairs(free) do t.group = "free" end
    if #free > 0 then groups.free = free end
    return groups
end

---------------------------------------------------------------------------
-- Searching
---------------------------------------------------------------------------

local function QualityName(q)
    local name = _G["ITEM_QUALITY" .. tostring(q) .. "_DESC"]
    return type(name) == "string" and name or ""
end

-- Every word must be found in the item's name, type, slot, quality or group. "ilvl>30", "ilvl<30" and "ilvl=30"
-- compare the item level; "bound" and "unbound" look at soulbinding.
function B.Matches(it, text)
    text = strtrim(text or ""):lower()
    if text == "" then return true end
    if it.empty then return false end
    local group = B.Group(it.group or B.GroupOf(it))
    local slotName = it.loc ~= "" and _G[it.loc]
    local hay = table.concat({ it.name, it.type, it.subtype, type(slotName) == "string" and slotName or "",
        QualityName(it.quality), group and group.label or "" }, "\n"):lower()
    for word in text:gmatch("%S+") do
        local op, level = word:match("^ilvl([<>=])(%d+)$")
        local ok
        if op then
            level = tonumber(level)
            ok = (it.classID == CLASS.WEAPON or it.classID == CLASS.ARMOR)
                and ((op == ">" and it.ilvl > level) or (op == "<" and it.ilvl < level) or (op == "=" and it.ilvl == level))
        elseif word == "bound" or word == "soulbound" then ok = it.bound
        elseif word == "unbound" then ok = not it.bound
        else ok = hay:find(word, 1, true) ~= nil end
        if not ok then return false end
    end
    return true
end

---------------------------------------------------------------------------
-- What fits where
---------------------------------------------------------------------------

-- The kinds of special bag an item can go in, as a bit field. For a bag the game answers with what the bag holds,
-- not where the bag itself fits, so a bag counts as an ordinary item.
local function ItemFamily(it)
    if it.classID == CLASS.CONTAINER or it.classID == CLASS.QUIVER then return 0 end
    local fn = (C_Item and C_Item.GetItemFamily) or GetItemFamily
    if not fn then return 0 end
    local ok, family = pcall(fn, it.id)
    family = ok and Plain(family)
    return type(family) == "number" and family or 0
end

-- true when the bag accepts the item (whether or not it has room).
function B.BagTakes(bag, it)
    if bag == B.KeyRing() then return false end
    local family = B.BagFamily(bag)
    if family ~= 0 then return bit.band(family, ItemFamily(it)) ~= 0 end
    if bag == REAGENT_BAG then return it.reagent == true end
    return true
end
