-- A stand-in for the parts of the WoW client the addon uses, for tests/run.js. Written from Blizzard's public API
-- docs; only what the tests look at really works, any other widget method does nothing.
--
-- Game is the pretend game: Game.bags is what's in the bags, Game.Advance(seconds) lets time pass (timers, OnUpdate
-- and the server's answers), Game.Fire sends an event.

unpack = table.unpack
bit = { band = function(a, b) return a & b end, bor = function(a, b) return a | b end }
tinsert, tremove, format = table.insert, table.remove, string.format
strlower, strupper, strmatch, strfind, strsub, gsub = string.lower, string.upper, string.match, string.find, string.sub, string.gsub
floor, ceil, max, min, abs = math.floor, math.ceil, math.max, math.min, math.abs
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function strsplit(sep, s) local o = {} for p in (s .. sep):gmatch("(.-)" .. sep) do o[#o + 1] = p end return unpack(o) end
function tContains(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
function CopyTable(t) local o = {} for k, v in pairs(t) do o[k] = type(v) == "table" and CopyTable(v) or v end return o end
function nop() end
function hooksecurefunc(a, b, c)
    local t, name, fn = _G, a, b
    if type(a) == "table" then t, name, fn = a, b, c end
    local old = t[name]
    t[name] = function(...)
        local r = table.pack(old(...))
        fn(...)
        return unpack(r, 1, r.n)
    end
end

Game = { time = 100, chat = {}, combat = false, money = 12345, uses = {}, sounds = 0, latency = 0.2, mouse = { 0, 0 } }
function GetTime() return Game.time end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) Game.chat[#Game.chat + 1] = m end }
function print(...) end

---------------------------------------------------------------------------
-- Widgets
---------------------------------------------------------------------------

local frames = {}
local events = {}
local R = {}            -- the methods that really do something
local noop = function() end

-- methods that do nothing here; anything else that's missing is nil, like a field the frame doesn't have
local VERBS = { "^Set%u", "^Get%u", "^Is%u", "^Register", "^Unregister", "^Enable", "^Disable", "^Clear", "^Start", "^Stop",
    "^Add", "^Remove", "^Raise$", "^Lower$", "^Create", "^Highlight", "^Lock", "^Unlock", "^Insert", "^Update" }
local known = {}
local function Method(k)
    if known[k] == nil then
        known[k] = false
        for _, v in ipairs(VERBS) do if k:match(v) then known[k] = noop end end
    end
    return known[k] or nil
end
local meta = { __index = function(_, k) return R[k] or (type(k) == "string" and Method(k)) or nil end }

local function New(kind, name, parent)
    local f = setmetatable({}, meta)
    rawset(f, "_", { kind = kind, name = name, parent = parent, shown = true, scripts = {}, points = {}, w = 0, h = 0,
        scale = 1, id = 0, level = parent and parent._ and parent._.level + 1 or 0, strata = "MEDIUM", enabled = true })
    if name then _G[name] = f end
    return f
end

local function Visible(f)
    while f do
        if not f._.shown then return false end
        f = f._.parent
    end
    return true
end

local function RunScript(f, script, ...)
    for _, fn in ipairs(f._.scripts[script] or {}) do fn(f, ...) end
end
Game.Run = RunScript
function Game.Frames() return frames end

-- Changes something, then runs OnShow / OnHide on every frame whose visibility changed with it.
local function WithVisibility(f, change)
    local list = {}
    for _, g in ipairs(frames) do
        if g._.scripts.OnShow or g._.scripts.OnHide then
            local p = g
            while p and p ~= f do p = p._.parent end
            if p then list[#list + 1] = { g, Visible(g) } end
        end
    end
    change()
    for _, e in ipairs(list) do
        local now = Visible(e[1])
        if now ~= e[2] then RunScript(e[1], now and "OnShow" or "OnHide") end
    end
end

function R:GetName() return self._.name end
function R:GetParent() return self._.parent end
function R:SetParent(p)
    WithVisibility(self, function() self._.parent = p end)
    if p then self._.strata, self._.level = p._.strata, p._.level + 1 end -- as the client does
end
function R:GetObjectType() return self._.kind end
function R:IsObjectType(k) return self._.kind == k end
function R:Show() if not self._.shown then WithVisibility(self, function() self._.shown = true end) end end
function R:Hide() if self._.shown then WithVisibility(self, function() self._.shown = false end) end end
function R:SetShown(on) if on then self:Show() else self:Hide() end end
function R:IsShown() return self._.shown end
function R:IsVisible() return Visible(self) end
function R:SetScript(s, fn) self._.scripts[s] = fn and { fn } or nil end
function R:HookScript(s, fn) local l = self._.scripts[s] or {}; self._.scripts[s] = l; l[#l + 1] = fn end
function R:GetScript(s) return self._.scripts[s] and self._.scripts[s][1] end
function R:HasScript() return true end
function R:SetID(id) self._.id = id end
function R:GetID() return self._.id end
function R:SetSize(w, h) self._.w, self._.h = w, h or w end
function R:SetWidth(w) self._.w = w end
function R:SetHeight(h) self._.h = h end
function R:SetScale(s) self._.scale = s end
function R:GetScale() return self._.scale end
function R:GetEffectiveScale() local s, f = 1, self while f do s = s * f._.scale; f = f._.parent end return s end
function R:SetFrameStrata(s) self._.strata = s end
function R:GetFrameStrata() return self._.strata end
function R:SetFrameLevel(l) self._.level = l end
function R:GetFrameLevel() return self._.level end
function R:SetAlpha(a) self._.alpha = a end
function R:GetAlpha() return self._.alpha or 1 end
function R:Enable() self._.enabled = true; RunScript(self, "OnEnable") end
function R:Disable() self._.enabled = false; RunScript(self, "OnDisable") end
function R:SetEnabled(on) if on then self:Enable() else self:Disable() end end
function R:IsEnabled() return self._.enabled end
function R:RegisterEvent(e) events[e] = events[e] or {}; events[e][self] = true end
function R:UnregisterEvent(e) if events[e] then events[e][self] = nil end end
function R:GetRegions() return end
function R:GetChildren() return end
function R:IsForbidden() return false end

function R:ClearAllPoints() self._.points = {} end
function R:SetPoint(point, a, b, c, d)
    local rel, relPoint, x, y = self._.parent, point, 0, 0
    if type(a) == "number" then x, y = a, b
    elseif a ~= nil then
        rel = type(a) == "string" and _G[a] or a
        if type(b) == "number" then x, y = b, c else relPoint, x, y = b or point, c or 0, d or 0 end
    end
    self._.points[point] = { rel, relPoint, x or 0, y or 0 }
end
function R:SetAllPoints(f)
    f = type(f) == "table" and f or self._.parent
    self._.points = { TOPLEFT = { f, "TOPLEFT", 0, 0 }, BOTTOMRIGHT = { f, "BOTTOMRIGHT", 0, 0 } }
end

-- left, bottom, right, top of a region, in screen pixels
local function Rect(f)
    if f == UIParent then return 0, 0, f._.w, f._.h end
    local s = f:GetEffectiveScale()
    local l, b, r, t, cx, cy
    for point, p in pairs(f._.points) do
        local rl, rb, rr, rt = Rect(p[1] or UIParent)
        local rp = p[2]
        local px = (rp:find("LEFT") and rl or rp:find("RIGHT") and rr or (rl + rr) / 2) + p[3] * s
        local py = (rp:find("TOP") and rt or rp:find("BOTTOM") and rb or (rb + rt) / 2) + p[4] * s
        if point:find("LEFT") then l = px elseif point:find("RIGHT") then r = px else cx = px end
        if point:find("TOP") then t = py elseif point:find("BOTTOM") then b = py else cy = py end
    end
    local w, h = f._.w * s, f._.h * s
    if not l and not r then l = (cx or 0) - w / 2 end
    if not t and not b then b = (cy or 0) - h / 2 end
    l = l or r - w
    r = r or l + w
    t = t or b + h
    b = b or t - h
    return l, b, r, t
end
Game.Rect = Rect
function R:GetLeft() local l = Rect(self) return l / self:GetEffectiveScale() end
function R:GetBottom() local _, b = Rect(self) return b / self:GetEffectiveScale() end
function R:GetRight() local _, _, r = Rect(self) return r / self:GetEffectiveScale() end
function R:GetTop() local _, _, _, t = Rect(self) return t / self:GetEffectiveScale() end
function R:GetWidth() local l, _, r = Rect(self) return (r - l) / self:GetEffectiveScale() end
function R:GetHeight() local _, b, _, t = Rect(self) return (t - b) / self:GetEffectiveScale() end
function R:GetSize() return self:GetWidth(), self:GetHeight() end
function R:IsMouseOver()
    local l, b, r, t = Rect(self)
    return Game.mouse[1] >= l and Game.mouse[1] <= r and Game.mouse[2] >= b and Game.mouse[2] <= t
end
function GetCursorPosition() return Game.mouse[1], Game.mouse[2] end

local function Region(kind)
    return function(self, name) return New(kind, name, self) end
end
R.CreateTexture, R.CreateFontString, R.CreateMaskTexture = Region("Texture"), Region("FontString"), Region("MaskTexture")
function R:CreateAnimationGroup() return New("AnimationGroup", nil, self) end
function R:CreateAnimation() return New("Animation", nil, self) end
function R:Play() self._.playing = true end
function R:Stop() self._.playing = false end
function R:IsPlaying() return self._.playing or false end
function R:SetText(t)
    self._.text = t == nil and "" or tostring(t)
    if self._.kind == "EditBox" then RunScript(self, "OnTextChanged") end
end
function R:GetText() return self._.text or "" end
function R:GetStringWidth() return #(self._.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") * 6 end
function R:GetStringHeight() return 14 end
function R:SetFont(file, size, flags) self._.font = { file, size, flags } end
function R:GetFont() local f = self._.font or { "Fonts\\FRIZQT__.TTF", 12, "" } return f[1], f[2], f[3] end
function R:SetTexture(t) self._.texture = t end
function R:GetTexture() return self._.texture end
function R:SetDesaturated(on) self._.desaturated = on end
function R:SetVertexColor(...) self._.vertex = { ... } end
function R:SetColorTexture(r, g, b, a) self._.color = { r, g, b, a } end
function R:SetFontString(fs) self._.fs = fs end
function R:GetFontString() return self._.fs end
function R:SetNormalTexture(t) self._.normal = t end
function R:GetNormalTexture() return self._.normal end
function R:SetThumbTexture() self._.thumb = New("Texture", nil, self) end
function R:GetThumbTexture() return self._.thumb end
function R:SetChecked(on) self._.checked = on end
function R:GetChecked() return self._.checked end
function R:SetValue(v) self._.value = v; RunScript(self, "OnValueChanged", v) end
function R:GetValue() return self._.value or 0 end
function R:SetMinMaxValues(a, b) self._.min, self._.max = a, b end
function R:GetMinMaxValues() return self._.min, self._.max end
function R:SetCooldown(s, d) self._.cooldown = { s, d } end
function R:SetAttribute(k, v) self._.attributes = self._.attributes or {}; self._.attributes[k] = v end
function R:GetAttribute(k) return self._.attributes and self._.attributes[k] end
-- a button's text goes to its font string
local setText = R.SetText
function R:SetText(t) setText(self, t); if self._.fs then setText(self._.fs, t) end end

-- what an addon wrote on an item button: [button] = { key, ... }
Game.written = {}

function CreateFrame(kind, name, parent, template)
    local f = New(kind, name, parent)
    frames[#frames + 1] = f
    if template == "ContainerFrameItemButtonTemplate" then
        f._.shown = false
        for _, k in ipairs({ "icon", "Count", "IconBorder", "IconOverlay", "NewItemTexture", "BattlepayItemTexture",
            "IconQuestTexture", "UpgradeIcon", "JunkIcon", "EmptyBagIcon", "searchOverlay", "Mask" }) do
            rawset(f, k, New("Texture", nil, f))
        end
        rawset(f, "Cooldown", New("Cooldown", nil, f))
        f._.normal = New("Texture", nil, f)
        rawset(f, "SetHasItem", function() end)
        rawset(f, "SetReadable", function() end)
        rawset(f, "UpdateItemContextMatching", function(self) -- the item its dark cover was worked out for
            local s = Game.bags[self:GetParent():GetID()][self:GetID()]
            self._.contextFor = s and s.id
        end)
        -- the bag is the parent's ID and the slot is the button's, like the template's own code
        f._.scripts.OnClick = { function(self, button)
            local bag, slot = self:GetParent():GetID(), self:GetID()
            if button == "RightButton" then C_Container.UseContainerItem(bag, slot)
            else C_Container.PickupContainerItem(bag, slot) end
        end }
        local log = {}
        Game.written[f] = log
        setmetatable(f, { __index = meta.__index, __newindex = function(t, k, v) log[#log + 1] = k; rawset(t, k, v) end })
    end
    return f
end

UIParent = New("Frame", "UIParent")
UIParent._.w, UIParent._.h = 1920, 1080
frames[1] = UIParent
GameTooltip = CreateFrame("GameTooltip", "GameTooltip", UIParent)
UISpecialFrames, SlashCmdList, StaticPopupDialogs = {}, {}, {}
for _, n in ipairs({ "GameFontNormal", "GameFontHighlight", "ChatFontNormal", "GameFontDisableSmall", "NumberFontNormal" }) do
    New("Font", n)
end

function Game.Fire(event, ...)
    local list = {}
    for f in pairs(events[event] or {}) do list[#list + 1] = f end
    for _, f in ipairs(list) do RunScript(f, "OnEvent", event, ...) end
end

local timers = {}
C_Timer = { After = function(d, fn) timers[#timers + 1] = { Game.time + d, fn } end,
    NewTicker = function() return { Cancel = noop } end, NewTimer = function() return { Cancel = noop } end }

-- Lets time pass in steps of a frame.
function Game.Advance(seconds)
    local stop = Game.time + (seconds or 0.02)
    repeat
        Game.time = Game.time + 0.02
        local due = {}
        for i = #timers, 1, -1 do
            if timers[i][1] <= Game.time then table.insert(due, 1, table.remove(timers, i)) end
        end
        for _, t in ipairs(due) do t[2]() end
        for _, f in ipairs(frames) do
            if f._.scripts.OnUpdate and Visible(f) then RunScript(f, "OnUpdate", 0.02) end
        end
    until Game.time >= stop - 0.001
end

---------------------------------------------------------------------------
-- The rest of the API
---------------------------------------------------------------------------

function InCombatLockdown() return Game.combat end
function UnitAffectingCombat() return Game.combat end
function UnitClass() return "Shaman", "SHAMAN" end
function UnitExists() return false end
function GetMoney() return Game.money end
function GetMoneyString(c) return c .. "c" end
function PlaySound() Game.sounds = Game.sounds + 1 end
function IsShiftKeyDown() return false end
SOUNDKIT = { IG_BACKPACK_OPEN = 1, IG_BACKPACK_CLOSE = 2 }
RAID_CLASS_COLORS, LOCALIZED_CLASS_NAMES_MALE = {}, {}
ITEM_QUALITY0_DESC, ITEM_QUALITY1_DESC, ITEM_QUALITY2_DESC, ITEM_QUALITY3_DESC, ITEM_QUALITY4_DESC =
    "Poor", "Common", "Uncommon", "Rare", "Epic"
INVTYPE_HEAD, INVTYPE_WEAPON, INVTYPE_CHEST = "Head", "One-Hand", "Chest"
C_AddOns = { GetAddOnMetadata = function() return "test" end,
    IsAddOnLoaded = function(n) return Game.addons ~= nil and Game.addons[n] or false end }
C_Spell = { GetSpellInfo = function(id) if id == 8690 then return { name = "Hearthstone", spellID = 8690 } end end }
Settings = nil
function InterfaceOptions_AddCategory(p) Game.panel = p end
function InterfaceOptionsFrame_OpenToCategory(p) Game.optionsOpened = true; p:Show() end
setmetatable(_G, { __index = function(_, k) return nil end })

---------------------------------------------------------------------------
-- Items and bags
---------------------------------------------------------------------------

KEYRING_CONTAINER = -1
NUM_REAGENTBAG_FRAMES = 1
NUM_CONTAINER_FRAMES = 7

Game.items = {}   -- [id] = { name, quality, ilvl, classID, subID, type, subtype, loc, price, family, reagent, spell }
Game.bags = {}    -- [bag] = { size, family, name, [slot] = { id, count, locked, bound, noValue, quest } }
Game.new = {}
Game.cursor = nil -- { bag, slot } of the item on the cursor
Game.pickups = 0

local function Link(id) return "|cffffffff|Hitem:" .. id .. "|h[" .. Game.items[id].name .. "]|h|r" end
local function Item(x) return Game.items[tonumber(x) or tonumber(tostring(x):match("item:(%d+)"))], tonumber(x) or tonumber(tostring(x):match("item:(%d+)")) end

C_Item = {
    GetItemInfoInstant = function(x)
        local i, id = Item(x)
        if i then return id, i.type or "", i.subtype or "", i.loc or "", 1, i.classID, i.subID or 0 end
    end,
    GetItemInfo = function(x)
        local i, id = Item(x)
        if not i or i.uncached then return nil end
        return i.name, Link(id), i.quality, i.ilvl or 1, 1, i.type or "", i.subtype or "", 20, i.loc or "", 1,
            i.price or 0, i.classID, i.subID or 0, 0, 0, nil, i.reagent or false
    end,
    GetItemFamily = function(x) local i = Item(x) return i and i.family or 0 end,
    GetItemSpell = function(x) local i = Item(x) if i and i.spell then return "Hearthstone", i.spell end end,
    GetItemQualityColor = function(q) return q / 5, 1, 0.5, "" end,
}

local function Slot(bag, slot) return Game.bags[bag] and Game.bags[bag][slot] end

local function CheckedBag(bag)
    -- the real client raises an error for a bag number that isn't one
    if type(bag) ~= "number" then error("bad bag") end
    return Game.bags[bag]
end

C_Container = {
    GetContainerNumSlots = function(bag) local b = CheckedBag(bag) return b and b.size or 0 end,
    GetContainerNumFreeSlots = function(bag)
        local b = CheckedBag(bag)
        if not b then return 0, nil end
        local n = 0
        for s = 1, b.size do if not b[s] then n = n + 1 end end
        return n, b.family or 0
    end,
    GetBagName = function(bag) return Game.bags[bag] and Game.bags[bag].name end,
    GetContainerItemInfo = function(bag, slot)
        local s = Slot(bag, slot)
        if not s then return nil end
        local i = Game.items[s.id]
        return { itemID = s.id, hyperlink = Link(s.id), iconFileID = 1000 + s.id, stackCount = s.count or 1,
            isLocked = s.locked or false, quality = i.quality, isBound = s.bound or false, hasNoValue = s.noValue or false,
            isReadable = false, itemName = i.name }
    end,
    GetContainerItemQuestInfo = function(bag, slot)
        local s = Slot(bag, slot)
        return { isQuestItem = s and s.quest or false, questID = s and s.questID, isActive = false }
    end,
    GetContainerItemCooldown = function() return 0, 0, 1 end,
    ContainerIDToInventoryID = function(bag) if bag < 1 then error("no slot") end return 30 + bag end,
    SortBags = function() Game.sorted = (Game.sorted or 0) + 1 end,
    PlayerHasHearthstone = function() return nil end,
    -- Picks an item up, or puts the one on the cursor down. The server does it `Game.latency` later.
    PickupContainerItem = function(bag, slot)
        Game.pickups = Game.pickups + 1
        local s = Slot(bag, slot)
        if Game.targeting or Game.repairing then error("a waiting spell or repair was used on an item") end
        if not Game.cursor then
            if s and not s.locked and not Game.refusePickup then s.locked = true; Game.cursor = { bag, slot } end
            return
        end
        if Game.refuseDrop then return end
        local from = Game.cursor
        local item = Slot(from[1], from[2])
        local b = Game.bags[bag]
        if (b.family or 0) ~= 0 and (Game.items[item.id].family or 0) & b.family == 0 then
            error("put " .. Game.items[item.id].name .. " in a special bag that doesn't take it")
        end
        if s and s ~= item then error("dropped on another item: a swap") end
        Game.cursor = nil
        local time = Game.time
        C_Timer.After(Game.latency, function()
            if Game.lost then return end -- the server never answers
            item.locked = false
            Game.bags[from[1]][from[2]] = nil
            Game.bags[bag][slot] = item
            Game.Fire("BAG_UPDATE_DELAYED")
        end)
    end,
    UseContainerItem = function(bag, slot)
        local s = Slot(bag, slot)
        Game.uses[#Game.uses + 1] = { bag, slot, s and s.id, MerchantFrame:IsShown() }
        if s and MerchantFrame:IsShown() then Game.bags[bag][slot] = nil; Game.Fire("BAG_UPDATE_DELAYED") end
    end,
}
C_NewItems = { IsNewItem = function(b, s) return Game.new[b .. ":" .. s] or false end,
    RemoveNewItem = function(b, s) Game.new[b .. ":" .. s] = nil end }

function CursorHasItem() return Game.cursor ~= nil end
function GetCursorInfo()
    if not Game.cursor then return nil end
    local s = Slot(Game.cursor[1], Game.cursor[2])
    return "item", s.id, Link(s.id)
end
function ClearCursor()
    if Game.cursor then Slot(Game.cursor[1], Game.cursor[2]).locked = false end
    Game.cursor = nil
end
function DeleteCursorItem() error("an item was deleted") end
function SpellIsTargeting() return Game.targeting or false end
function InRepairMode() return Game.repairing or false end
function GetInventoryItemTexture(_, slot) return Game.bags[slot - 30] and Game.bags[slot - 30].size > 0 and 5 or nil end
function PutItemInBag(slot) Game.putIn = slot - 30; ClearCursor() end
function PutItemInBackpack() Game.putIn = 0; ClearCursor() end
function PickupBagFromSlot(slot) Game.pickedBag = slot - 30 end

---------------------------------------------------------------------------
-- The game's own bags: who calls whom is as in Blizzard's ContainerFrame.lua for 1.60.1
---------------------------------------------------------------------------

Game.combined = false
ContainerFrameContainer = CreateFrame("Frame", "ContainerFrameContainer", UIParent)
ContainerFrameCombinedBags = CreateFrame("Frame", "ContainerFrameCombinedBags", UIParent)
ContainerFrameCombinedBags:Hide()
for i = 1, 7 do CreateFrame("Frame", "ContainerFrame" .. i, ContainerFrameContainer):Hide() end
for _, n in ipairs({ "MerchantFrame", "MailFrame", "BankFrame" }) do CreateFrame("Frame", n, UIParent):Hide() end

local allBags = { 0, 1, 2, 3, 4, 5, -1 }
local openedBy

local function FrameFor(id)
    for i = 1, 7 do
        local f = _G["ContainerFrame" .. i]
        if f:IsShown() and f:GetID() == id then return f end
    end
end
function ContainerFrame_AllowedToOpenBags() return UIParent:IsShown() end
function IsBagOpen(id)
    if Game.combined and id >= 0 and id <= 4 then return ContainerFrameCombinedBags:IsShown() end
    return FrameFor(id) ~= nil
end
local function AnyOpen() for _, b in ipairs(allBags) do if IsBagOpen(b) then return true end end return false end
local function Generate(id)
    if Game.combined and id >= 0 and id <= 4 then ContainerFrameCombinedBags:Show() return end
    if C_Container.GetContainerNumSlots(id) == 0 or FrameFor(id) then return end
    for i = 1, 7 do
        local f = _G["ContainerFrame" .. i]
        if not f:IsShown() then f:SetID(id); f:Show(); return end
    end
end
function OpenBag(id) Generate(id) end
function ToggleBag(id)
    if IsBagOpen(id) then
        if id == 0 then CloseAllBags() elseif Game.combined and id > 0 and id <= 4 then ContainerFrameCombinedBags:Hide()
        else FrameFor(id):Hide() end
    else Generate(id) end
end
function ToggleBackpack()
    if Game.combined then
        if IsBagOpen(0) then ContainerFrameCombinedBags:Hide() else OpenBackpack() end
    elseif IsBagOpen(0) then CloseAllBags() else ToggleBag(0) end
end
function OpenBackpack()
    if Game.combined then OpenBag(0) elseif not IsBagOpen(0) then ToggleBackpack() end
end
function CloseBackpack()
    local was = IsBagOpen(0)
    if Game.combined then ContainerFrameCombinedBags:Hide() elseif was then FrameFor(0):Hide() end
    return was
end
function CloseBag(id)
    if Game.combined and id >= 0 and id <= 4 then return CloseBackpack() end
    local f = FrameFor(id)
    if f then f:Hide() end
    return f ~= nil
end
local function OpenAll() OpenBackpack(); for i = 1, 5 do OpenBag(i) end end
function OpenAllBags(from)
    if not ContainerFrame_AllowedToOpenBags() then return end
    if AnyOpen() then return end
    if from and not openedBy then openedBy = from:GetName() end
    OpenAll()
end
function CloseAllBags(from)
    if from and from:GetName() ~= openedBy then return false end
    openedBy = nil
    local closed = CloseBackpack()
    for i = 1, 5 do closed = CloseBag(i) or closed end
    return CloseBag(-1) or closed
end
function ToggleAllBags()
    if not ContainerFrame_AllowedToOpenBags() then return end
    local open, total = 0, 1
    if IsBagOpen(0) then open = open + 1; CloseBackpack() end
    if IsBagOpen(-1) then open = open + 1; CloseBag(-1) end
    for i = 1, 5 do
        if not (Game.combined and i <= 4) then
            if C_Container.GetContainerNumSlots(i) > 0 then total = total + 1 end
            if IsBagOpen(i) then open = open + 1; CloseBag(i) end
        end
    end
    if open < total then OpenAll() return end
    assert(not AnyOpen(), "a bag is still open")
end
function OpenAllBagsMatchingContext(from)
    if Game.context then OpenBag(1) end
    if from and not openedBy then openedBy = from:GetName() end
end

-- Esc: closes the bags, then the windows in UISpecialFrames; with nothing to close the game menu opens.
function Game.Escape()
    local closed = CloseAllBags()
    for _, name in ipairs(UISpecialFrames) do
        local f = _G[name]
        if f and f:IsShown() then f:Hide(); closed = true end
    end
    if not closed then Game.menuOpened = true end
    Game.Advance(0.04)
end

for name, frame in pairs({ Merchant = MerchantFrame, Mail = MailFrame, Bank = BankFrame }) do
    Game["Open" .. name] = function()
        frame:Show()
        if name == "Merchant" then Game.Fire("MERCHANT_SHOW") end
        OpenAllBags(frame)
    end
    Game["Close" .. name] = function()
        frame:Hide()
        if name == "Merchant" then Game.Fire("MERCHANT_CLOSED") end
        CloseAllBags(frame)
    end
end
