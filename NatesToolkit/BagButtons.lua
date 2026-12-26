-- Nate's Toolkit bags: the item buttons.
--
-- Using, equipping, selling and dragging an item has to be done by Blizzard's own code, or the game blocks it (in
-- combat above all). So each button is Blizzard's ContainerFrameItemButtonTemplate, and:
--   * every bag slot has one button for good. Its ID is the slot and its parent's ID is the bag, which is where the
--     template's click code looks. They never change; the window only moves, shows and hides buttons, which is
--     allowed in combat because the template isn't a protected frame;
--   * its click scripts aren't touched, and nothing they read is ever written. What this file needs to know about a
--     button is kept in `looks`.

local _, ns = ...
local C = ns.C
local Th = ns.Theme
local B = ns.Bags

local F = {}
ns.BagButtons = F

local holders = {} -- [bag] = the frame that carries the bag's number
local buttons = {} -- [bag] = { [slot] = button }
local looks = {}   -- [button] = the textures and texts added to it, and the item it shows
F.looks = looks

-- One colour per bag, for "colour by bag" and the bag bar.
local BAG_COLORS = {
    [0] = { 0.35, 0.62, 0.96 }, { 0.96, 0.58, 0.20 }, { 0.36, 0.80, 0.42 }, { 0.88, 0.42, 0.82 }, { 0.95, 0.86, 0.30 },
    { 0.30, 0.84, 0.86 },
}
local KEY_COLOR = { 0.72, 0.72, 0.75 }
function F.BagColor(bag) return BAG_COLORS[bag] or KEY_COLOR end

local function Plain(v) if C.IsSecret(v) then return nil end return v end

local function QualityColor(q)
    local fn = (C_Item and C_Item.GetItemQualityColor) or GetItemQualityColor
    if fn then
        local ok, r, g, b = pcall(fn, q)
        if ok and type(Plain(r)) == "number" then return r, g, b end
    end
    return 1, 1, 1
end
F.QualityColor = QualityColor

local function Part(b, key, suffix)
    return b[key] or (suffix and _G[(b:GetName() or "") .. suffix]) or nil
end

local function Style(b)
    local look = {}
    looks[b] = look
    look.icon = Part(b, "icon", "IconTexture")
    look.count = Part(b, "Count", "Count")
    look.cooldown = Part(b, "Cooldown", "Cooldown")
    look.coin = b.JunkIcon
    -- the template's own decorations: this window draws its own
    for _, key in ipairs({ "IconBorder", "IconOverlay", "IconOverlay2", "NewItemTexture", "BattlepayItemTexture",
        "IconQuestTexture", "UpgradeIcon", "JunkIcon", "EmptyBagIcon", "searchOverlay" }) do
        if b[key] and b[key].Hide then b[key]:Hide() end
    end
    local normal = b:GetNormalTexture()
    if normal then normal:SetAlpha(0) end
    look.icon:ClearAllPoints()
    look.icon:SetAllPoints(b)
    look.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if b.Mask and look.icon.RemoveMaskTexture then pcall(look.icon.RemoveMaskTexture, look.icon, b.Mask) end

    -- behind the icon: the bag's colour, reaching into the gap between items; then the empty slot
    look.tile = b:CreateTexture(nil, "BACKGROUND", nil, -8)
    look.tile:SetPoint("TOPLEFT", -2, 2)
    look.tile:SetPoint("BOTTOMRIGHT", 2, -2)
    look.slot = Th.Fill(b, Th.C.field, "BACKGROUND", -7)
    -- over the icon, under the numbers
    look.wash = b:CreateTexture(nil, "ARTWORK", nil, -8)
    look.wash:SetAllPoints()
    look.glow = b:CreateTexture(nil, "OVERLAY", nil, 3)
    look.glow:SetAllPoints()
    look.glow:SetBlendMode("ADD")
    local anim = look.glow:CreateAnimationGroup()
    anim:SetLooping("BOUNCE")
    local fade = anim:CreateAnimation("Alpha")
    fade:SetFromAlpha(0.15)
    fade:SetToAlpha(1)
    fade:SetDuration(0.7)
    look.anim = anim
    look.edges = Th.Border(b, Th.C.edge, 1, "OVERLAY")
    look.outline = Th.Border(b, Th.C.edge, 2, "OVERLAY", 2)
    look.level = Th.Text(b, 11, Th.C.text, "ARTWORK")
    Th.Font(look.level, 11, nil, "OUTLINE")
    look.level:SetPoint("TOPLEFT", 2, -2)
    look.mark = Th.Text(b, 16, { 1, 0.82, 0 }, "ARTWORK")
    Th.Font(look.mark, 16, { 1, 0.82, 0 }, "OUTLINE")
    look.mark:SetPoint("TOPRIGHT", -3, -1)
    look.mark:SetText("!")
    look.upgrade = b:CreateTexture(nil, "OVERLAY", nil, 5)
    look.upgrade:SetTexture("Interface\\AddOns\\Pawn\\Textures\\UpgradeArrow")
    look.upgrade:SetPoint("BOTTOMLEFT", 1, 1)
    look.upgrade:Hide()
    look.free = Th.Text(b, 13, Th.C.muted, "ARTWORK")
    look.free:SetPoint("CENTER")
    look.dim = b:CreateTexture(nil, "OVERLAY", nil, 7)
    look.dim:SetPoint("TOPLEFT", -2, 2)
    look.dim:SetPoint("BOTTOMRIGHT", 2, -2)
    look.dim:SetColorTexture(Th.C.bg[1], Th.C.bg[2], Th.C.bg[3], 0.8)
    look.dim:Hide()
    if look.count then
        look.count:ClearAllPoints()
        look.count:SetPoint("BOTTOMRIGHT", -2, 2)
    end
    -- the template marks the item as seen when you point at it; our glow goes with it
    b:HookScript("OnEnter", function() look.glow:Hide(); anim:Stop() end)
end

-- The button of a bag slot, made the first time it's needed. body: the window's item area.
function F.Get(body, bag, slot)
    local list = buttons[bag]
    if not list then
        list = {}
        buttons[bag] = list
        local holder = CreateFrame("Frame", nil, body)
        holder:SetAllPoints(body)
        holder:SetID(bag)
        holders[bag] = holder
    end
    local b = list[slot]
    if b then return b end
    local holder = holders[bag]
    local name = "NatesToolkitBag" .. (bag < 0 and "Keys" or bag) .. "Slot" .. slot
    local ok
    ok, b = pcall(CreateFrame, "ItemButton", name, holder, "ContainerFrameItemButtonTemplate")
    if not ok then b = CreateFrame("Button", name, holder, "ContainerFrameItemButtonTemplate") end
    b:SetID(slot)
    b:SetFrameLevel(holder:GetFrameLevel() + 1)
    list[slot] = b
    Style(b)
    return b
end

function F.IsNew(it)
    return C_NewItems ~= nil and C_NewItems.IsNewItem ~= nil and C.Ask(C_NewItems.IsNewItem, it.bag, it.slot) == true
end

function F.UpdateCooldown(b)
    local look = looks[b]
    local it, cd = look.it, look.cooldown
    if not cd then return end
    if not it or it.empty then cd:Hide() return end
    local ok, start, duration, enable = pcall(C_Container.GetContainerItemCooldown, it.bag, it.slot)
    if not ok then cd:Hide() return end
    if C.IsSecret(start) or C.IsSecret(duration) then
        cd:Show()
        pcall(cd.SetCooldown, cd, start, duration) -- hidden from us, but the game can draw it
        return
    end
    enable = Plain(enable)
    if type(start) == "number" and type(duration) == "number" and duration > 0 and enable ~= 0 and enable ~= false then
        cd:Show()
        cd:SetCooldown(start, duration)
    else
        cd:Hide()
    end
end

-- Grey and darker for what you can't use. An item on the cursor (locked) is only grey, as in the game's own bags.
local function UpdateUsable(look)
    local it = look.it
    if it.empty then return end
    local usable = true
    if B.Cfg().unusable then
        usable = B.IsUsable(it)
        if usable == nil then F.unsure, usable = true, true end
    end
    local shade = usable and 1 or 0.5
    look.icon:SetDesaturated(it.locked or not usable)
    look.icon:SetVertexColor(shade, shade, shade)
end

-- What other code has to work out about the item: can you use it, and Pawn's arrow. F.unsure: for some item that isn't
-- known yet, so the window calls this again soon.
function F.UpdateAnswers(b)
    local look = looks[b]
    UpdateUsable(look)
    local link = not look.it.empty and look.it.link or nil
    local up = B.Cfg().pawn and B.IsUpgrade(link)
    if up == nil then
        F.unsure = true
        if link == look.upgradeOf then return end -- keep what it said about this item until it knows
    end
    look.upgradeOf = link
    look.upgrade:SetShown(up or false)
end

-- Puts an item, a free slot or a free-space tile on its button.
function F.Update(b, it, cfg)
    local look = looks[b]
    look.it = it
    local item = not it.empty
    if item then
        look.icon:SetTexture(it.icon)
        look.icon:Show()
    else
        look.icon:SetTexture(nil)
        look.icon:Hide()
    end
    if look.count then
        look.count:SetText(item and it.count > 1 and it.count or "")
        look.count:Show()
    end
    look.free:SetText(it.free or "")
    local equip = item and (it.classID == B.CLASS.WEAPON or it.classID == B.CLASS.ARMOR)
    look.level:SetText(cfg.ilvl and equip and it.ilvl > 1 and it.ilvl or "")
    if item and cfg.quality and it.quality > 1 then
        local r, g, bl = QualityColor(it.quality)
        look.level:SetTextColor(r, g, bl)
        Th.SetBorderColor(look.edges, { r, g, bl }, 1)
    else
        look.level:SetTextColor(1, 1, 1)
        Th.SetBorderColor(look.edges, Th.C.edge)
    end
    look.mark:SetShown(item and it.startsQuest or false)
    look.upgrade:SetSize(cfg.size * 0.42, cfg.size * 0.42)
    F.UpdateAnswers(b)
    if look.coin then look.coin:SetShown(item and it.quality == 0 and not it.noValue and ns.BagMover.AtVendor()) end
    -- a free-space tile that stands for several bags has no colour of its own
    local color = F.BagColor(it.bag)
    local colored = cfg.byBag ~= "off" and not it.several
    look.tile:SetShown(colored and cfg.byBag == "fill")
    look.wash:SetShown(colored and cfg.byBag == "fill")
    look.tile:SetColorTexture(color[1], color[2], color[3], 1)
    look.wash:SetColorTexture(color[1], color[2], color[3], item and 0.3 or 0.45)
    Th.ShowEdges(look.outline, colored and cfg.byBag == "outline")
    Th.SetBorderColor(look.outline, color, 1)
    if item and cfg.new and F.IsNew(it) then
        local r, g, bl = QualityColor(it.quality)
        look.glow:SetColorTexture(r, g, bl, 0.35)
        look.glow:Show()
        if not look.anim:IsPlaying() then look.anim:Play() end
    else
        look.glow:Hide()
        look.anim:Stop()
    end
    -- for the cursor over it (a magnifying glass on a letter); the click code doesn't look at these
    if b.SetHasItem then b:SetHasItem(item and it.icon or nil) end
    if b.SetReadable then b:SetReadable(item and it.readable or nil) end
    -- the game's own dark cover on items that don't go with what's open (the bank, an enchant): the item has changed
    if b.UpdateItemContextMatching then pcall(b.UpdateItemContextMatching, b) end
    F.UpdateCooldown(b)
end

function F.Dim(b, on) looks[b].dim:SetShown(on and true or false) end
