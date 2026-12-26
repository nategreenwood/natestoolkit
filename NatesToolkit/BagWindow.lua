-- Nate's Toolkit bags: the window.
--
--     title bar                                  X
--     search            Sort  View  Groups
--     bag bar: one icon per bag (hover: its items, click: empty it, drop a bag: swap)
--     the groups, laid out by BagLayout.lua
--     a line for what's going on: emptying a bag, junk to sell, a message
--     free slots                             money
--
-- Drag a group's name to pin the group somewhere; right-click it for the rest. The window keeps still while the
-- mouse is over it: an item that goes leaves a hole, so a second click never lands on another item. It closes up
-- when the mouse leaves.

local _, ns = ...
local C = ns.C
local Th = ns.Theme
local B, L, F, M = ns.Bags, ns.BagLayout, ns.BagButtons, ns.BagMover

local W = {}
ns.BagWindow = W

local NAME = "NatesToolkitBags"
local PAD, TITLE, TOOLS, BAR, FOOT = 10, 30, 30, 36, 26
local MIN_WIDTH = 310         -- room for the search box and the buttons
W.MIN_COLUMNS, W.MAX_COLUMNS = 8, 24

local frame                   -- made when it's first opened
local headers = {}            -- [group] = its header
local placed = {}             -- ["bag:slot"] = the item shown there
local layout                  -- { rects, W, H, columns, unit }
local held, dirty = false, false
local hoverBag, search = nil, ""

local Cfg = B.Cfg

local function Key(it) return it.bag .. ":" .. it.slot end
local function CursorItem()
    local ok, kind, id = pcall(GetCursorInfo)
    if ok and not C.IsSecret(kind) and kind == "item" and not C.IsSecret(id) then return id end
    return nil
end

function W.IsShown() return frame ~= nil and frame:IsShown() end

---------------------------------------------------------------------------
-- A small menu, and a box to type a name in
---------------------------------------------------------------------------

local menu, prompt

local function Catcher(level)
    local c = CreateFrame("Button", nil, UIParent)
    c:SetFrameStrata("FULLSCREEN_DIALOG")
    c:SetFrameLevel(level)
    c:SetAllPoints(UIParent)
    c:RegisterForClicks("AnyDown")
    c:Hide()
    return c
end

local function PlaceAtCursor(f)
    local x, y = GetCursorPosition()
    local s = f:GetEffectiveScale()
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
end

function W.CloseMenu() if menu then menu.catcher:Hide() end end

-- entries: { { text, func, header, checked, disabled }, ... }
function W.OpenMenu(entries)
    if not menu then
        local catcher = Catcher(10)
        menu = CreateFrame("Frame", nil, catcher)
        menu:SetFrameLevel(12)
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        Th.Panel(menu, Th.C.panel, Th.C.edge)
        menu.catcher, menu.rows = catcher, {}
        catcher:SetScript("OnClick", W.CloseMenu)
    end
    local width, y = 120, 5
    for i, e in ipairs(entries) do
        local row = menu.rows[i]
        if not row then
            row = Th.ListButton(menu, 100, 20)
            menu.rows[i] = row
        end
        row.text:SetText(e.text)
        local color = (e.header and Th.C.accent) or (e.disabled and Th.C.off) or Th.C.text
        row:SetSelected(e.checked)
        if not e.checked then row.text:SetTextColor(color[1], color[2], color[3]) end
        row:EnableMouse(not e.header and not e.disabled)
        row:SetScript("OnClick", function()
            W.CloseMenu()
            local ok, err = pcall(e.func)
            if not ok then ns.Report("bags", err) end
        end)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 1, -y)
        row:Show()
        local w = row.text:GetStringWidth()
        width = math.max(width, (type(w) == "number" and w or #e.text * 7) + 28)
        y = y + 20
    end
    for i = #entries + 1, #menu.rows do menu.rows[i]:Hide() end
    for i = 1, #entries do menu.rows[i]:SetWidth(width - 2) end
    menu:SetSize(width, y + 5)
    menu.entries = entries
    menu.catcher:Show()
    PlaceAtCursor(menu)
end

-- done(text) returns nil when it's fine, or what's wrong with the name.
local function AskName(title, text, done)
    if not prompt then
        local catcher = Catcher(20)
        prompt = CreateFrame("Frame", nil, catcher)
        prompt:SetFrameLevel(22)
        prompt:SetClampedToScreen(true)
        prompt:EnableMouse(true)
        prompt:SetSize(250, 86)
        Th.Panel(prompt, Th.C.panel, Th.C.edge)
        prompt.catcher = catcher
        prompt.title = Th.Text(prompt, 13, Th.C.accent)
        prompt.title:SetPoint("TOPLEFT", 10, -8)
        prompt.box = Th.Input(prompt, 230, 22)
        prompt.box:SetPoint("TOPLEFT", 10, -28)
        prompt.box:SetMaxLetters(24)
        prompt.error = Th.Text(prompt, 11, { 1, 0.5, 0.5 })
        prompt.error:SetPoint("TOPLEFT", 10, -60)
        prompt.error:SetWidth(160)
        local function OK()
            local wrong = prompt.done(prompt.box:GetText())
            if wrong then prompt.error:SetText(wrong) else catcher:Hide() end
        end
        prompt.ok = Th.Button(prompt, 60, 22, "OK", OK)
        prompt.ok:SetPoint("BOTTOMRIGHT", -10, 6)
        prompt.box:SetScript("OnEnterPressed", OK)
        prompt.box:SetScript("OnEscapePressed", function() catcher:Hide() end)
        catcher:SetScript("OnClick", function(self) self:Hide() end)
    end
    prompt.title:SetText(title)
    prompt.error:SetText("")
    prompt.box:SetText(text or "")
    prompt.done = done
    prompt.catcher:Show()
    PlaceAtCursor(prompt)
    prompt.box:SetFocus()
    W.prompt = prompt
end

---------------------------------------------------------------------------
-- Groups: assigning items, pinning, the menus
---------------------------------------------------------------------------

local function LastSeq()
    local n = 0
    for _, p in pairs(Cfg().pins) do n = math.max(n, p.seq or 0) end
    return n
end

-- Puts every item with this ID in a group; nil, or the group it belongs to anyway: back to its own.
function W.Assign(id, key)
    for _, it in pairs(placed) do
        if it.id == id and B.AutoGroup(it) == key then key = nil end
    end
    B.MoveToGroup(id, key)
    W.Refresh(true)
end

local function NewGroup(id)
    AskName("Name of the new group", "", function(text)
        local key, err = B.AddGroup(text)
        if not key then return err end
        if id then W.Assign(id, key) else W.Refresh(true) end
    end)
end

-- An item dropped on a group's name goes into that group.
local function DropOn(key)
    local id = CursorItem()
    if not id then return false end
    ClearCursor() -- back to its slot; only its group changes
    if key ~= "free" then W.Assign(id, key) end
    return true
end

local function ItemGroupMenu(id)
    ClearCursor()
    local now = Cfg().items[id]
    local list = { { text = "Move it to", header = true },
        { text = "Its own group", checked = now == nil, func = function() W.Assign(id, nil) end } }
    for _, g in ipairs(B.GroupList()) do
        if g.key ~= "free" then
            list[#list + 1] = { text = g.label, checked = now == g.key, func = function() W.Assign(id, g.key) end }
        end
    end
    list[#list + 1] = { text = "New group...", func = function() NewGroup(id) end }
    W.OpenMenu(list)
end

function W.Pin(key, pin)
    Cfg().pins[key] = pin
    W.Refresh(true)
end

-- Unpins every group.
function W.ResetLayout()
    wipe(Cfg().pins)
    W.Refresh(true)
end

local function GroupMenu(key)
    local cfg, g, rect = Cfg(), B.Group(key), layout.rects[key]
    if not g then return end
    local list = { { text = g.label, header = true } }
    local function Add(text, func) list[#list + 1] = { text = text, func = func } end
    if cfg.pins[key] then Add("Unpin", function() W.Pin(key, nil) end)
    elseif rect then
        Add("Pin here", function()
            W.Pin(key, L.MakePin(rect.x, rect.y, rect.w, rect.h, layout.W, layout.H, LastSeq() + 1))
        end)
    end
    Add(cfg.collapsed[key] and "Unfold" or "Fold", function() W.ToggleFold(key) end)
    local moved = false
    for _, k in pairs(cfg.items) do moved = moved or k == key end
    if moved then
        Add("Send back the items you moved here", function()
            for id, k in pairs(cfg.items) do if k == key then cfg.items[id] = nil end end
            W.Refresh(true)
        end)
    end
    if g.custom then
        Add("Rename...", function()
            AskName("New name for " .. g.label, g.label, function(text)
                local ok, why = B.RenameGroup(key, text)
                if not ok then return why end
                W.Refresh(true)
            end)
        end)
        Add("Delete this group", function() B.RemoveGroup(key); W.Refresh(true) end)
    end
    Add("New group...", function() NewGroup() end)
    W.OpenMenu(list)
end

function W.ToggleFold(key)
    Cfg().collapsed[key] = not Cfg().collapsed[key] or nil
    W.Refresh(true)
end

---------------------------------------------------------------------------
-- Dragging a group
---------------------------------------------------------------------------

local ghost -- the outline that shows where the group will go

-- The cursor in units from the top left of the item area.
local function CursorUnits()
    local x, y = GetCursorPosition()
    local s = frame.body:GetEffectiveScale()
    return (x / s - frame.body:GetLeft()) / layout.unit, (frame.body:GetTop() - y / s) / layout.unit
end

local function DragPin()
    local d = ghost.drag
    local x, y = CursorUnits()
    return L.MakePin(x - d.x, y - d.y, d.rect.w, d.rect.h, layout.W, layout.H, LastSeq() + 1)
end

local function MoveGhost()
    local d = ghost.drag
    if not d then return end
    local x, y = L.PinnedSpot(DragPin(), d.rect.w, d.rect.h, layout.W, layout.H)
    ghost:SetPoint("TOPLEFT", frame.body, "TOPLEFT", x * layout.unit, -y * layout.unit)
    ghost:SetShown(frame:IsMouseOver())
end

local function StartDrag(key)
    local rect = layout and layout.rects[key]
    if not rect or CursorItem() then return end
    if not ghost then
        ghost = CreateFrame("Frame", nil, frame.body)
        ghost:SetFrameLevel(frame.body:GetFrameLevel() + 20)
        Th.Fill(ghost, { Th.C.accent[1], Th.C.accent[2], Th.C.accent[3], 0.18 })
        Th.Border(ghost, Th.C.accent, 1)
        ghost.name = Th.Text(ghost, 13, { 1, 1, 1 })
        ghost.name:SetPoint("TOPLEFT", 6, -3)
        ghost.driver = CreateFrame("Frame", nil, frame) -- the ghost itself is hidden while the cursor is outside
        ghost.driver:SetScript("OnUpdate", MoveGhost)
    end
    local x, y = CursorUnits()
    ghost.drag = { key = key, rect = rect, x = x - rect.x, y = y - rect.y }
    ghost.name:SetText(B.Group(key).label)
    ghost:SetSize((rect.w - 1) * layout.unit - Cfg().spacing, rect.h * layout.unit)
    ghost.driver:Show()
    MoveGhost()
end

local function StopDrag(cancel)
    local d = ghost and ghost.drag
    if not d then return end
    local pin = not cancel and frame:IsMouseOver() and DragPin() or nil
    ghost.drag = nil
    ghost.driver:Hide()
    ghost:Hide()
    if pin then W.Pin(d.key, pin) end -- dropped outside the window: nothing changes
end
W.StartDrag, W.StopDrag = StartDrag, StopDrag

local function Header(key)
    local h = headers[key]
    if h then return h end
    h = CreateFrame("Button", nil, frame.body)
    headers[key] = h
    h:SetFrameLevel(frame.body:GetFrameLevel() + 2)
    h.pin = h:CreateTexture(nil, "ARTWORK")
    h.pin:SetSize(5, 5)
    h.pin:SetPoint("LEFT", 0, 0)
    h.pin:SetColorTexture(Th.C.accent[1], Th.C.accent[2], Th.C.accent[3], 1)
    h.text = Th.Text(h, 12, Th.C.muted)
    h.text:SetPoint("RIGHT")
    h.text:SetWordWrap(false)
    h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() StartDrag(key) end)
    h:SetScript("OnDragStop", function() StopDrag() end)
    h:SetScript("OnReceiveDrag", function() DropOn(key) end)
    h:SetScript("OnClick", function(_, button)
        if DropOn(key) then return end
        if button == "RightButton" then GroupMenu(key) else W.ToggleFold(key) end
    end)
    h:SetScript("OnEnter", function(self)
        self.text:SetTextColor(1, 1, 1)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:AddLine(B.Group(key) and B.Group(key).label or "")
        GameTooltip:AddLine("Drag to pin it somewhere else. Click to fold. Right-click for more.", 1, 1, 1, true)
        if key ~= "free" then GameTooltip:AddLine("Drop an item here to put it in this group.", 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    h:SetScript("OnLeave", function(self)
        self.text:SetTextColor(Th.C.muted[1], Th.C.muted[2], Th.C.muted[3])
        GameTooltip:Hide()
    end)
    return h
end

---------------------------------------------------------------------------
-- The bag bar
---------------------------------------------------------------------------

local function InvSlot(bag)
    local ok, slot = pcall(C_Container.ContainerIDToInventoryID, bag)
    return ok and not C.IsSecret(slot) and slot or nil
end

local function SetHover(bag)
    hoverBag = bag
    W.ApplyDim()
end

local function BagMenu(bag)
    local cfg = Cfg()
    local list = { { text = B.BagName(bag), header = true } }
    if bag ~= B.BACKPACK and bag ~= B.KeyRing() then
        list[#list + 1] = { text = "Empty it into the other bags", disabled = B.NumSlots(bag) == 0 or M.run ~= nil,
            func = function() M.Empty(bag) end }
    end
    list[#list + 1] = { text = "Colour items by their bag", checked = cfg.byBag ~= "off", func = function()
        cfg.byBag = cfg.byBag == "off" and "fill" or "off"
        W.Refresh(true)
    end }
    W.OpenMenu(list)
end

local function PutBag(bag)
    if not C.Ask(CursorHasItem) or bag == B.KeyRing() then return false end
    if bag == B.BACKPACK then PutItemInBackpack()
    elseif InvSlot(bag) then PutItemInBag(InvSlot(bag)) end
    return true
end

local function BagButton(bag)
    local b = frame.bagButtons[bag]
    if b then return b end
    b = CreateFrame("Button", nil, frame.bar)
    frame.bagButtons[bag] = b
    b:SetSize(28, 28)
    Th.Fill(b, Th.C.field)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edges = Th.Border(b, Th.C.edge, 2, "OVERLAY")
    b.free = Th.Text(b, 11, { 1, 1, 1 })
    Th.Font(b.free, 11, { 1, 1, 1 }, "OUTLINE")
    b.free:SetPoint("BOTTOMRIGHT", -3, 3)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", function() if not PutBag(bag) then BagMenu(bag) end end)
    b:SetScript("OnReceiveDrag", function() PutBag(bag) end)
    b:SetScript("OnDragStart", function()
        if bag == B.BACKPACK or bag == B.KeyRing() or ns.InCombat() or M.run or not InvSlot(bag) then return end
        PickupBagFromSlot(InvSlot(bag))
    end)
    b:SetScript("OnEnter", function(self)
        SetHover(bag)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        local size = B.NumSlots(bag)
        GameTooltip:AddLine(size > 0 and B.BagName(bag) or "Empty bag slot")
        if size > 0 then GameTooltip:AddLine(string.format("%d of %d slots free", self.freeSlots or 0, size), 1, 1, 1) end
        if bag == B.BACKPACK or bag == B.KeyRing() then
            GameTooltip:AddLine("Click for options.", 1, 1, 1, true)
        else
            GameTooltip:AddLine("Click for options, such as emptying it. Drop a bag here to equip it.", 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() SetHover(nil); GameTooltip:Hide() end)
    return b
end

local function UpdateBar(data)
    local cfg, x, used = Cfg(), 0, {}
    if not cfg.bagBar then return end
    local bags = B.HeldBags()
    if B.KeyRing() and B.NumSlots(B.KeyRing()) > 0 then bags[#bags + 1] = B.KeyRing() end
    for _, bag in ipairs(bags) do
        local b, count = BagButton(bag), data.counts[bag] or { used = 0, size = 0 }
        local icon
        if bag == B.BACKPACK then icon = "Interface\\Buttons\\Button-Backpack-Up"
        elseif bag == B.KeyRing() then icon = "Interface\\Icons\\INV_Misc_Key_04"
        else
            local ok, tex = pcall(GetInventoryItemTexture, "player", InvSlot(bag))
            icon = ok and not C.IsSecret(tex) and tex or nil
        end
        b.icon:SetTexture(icon or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
        b.freeSlots = count.size - count.used
        b.free:SetText(count.size > 0 and bag ~= B.KeyRing() and b.freeSlots or "")
        -- the key to the colours, while items are coloured by bag
        local color = cfg.byBag ~= "off" and count.size > 0 and F.BagColor(bag) or Th.C.edge
        Th.SetBorderColor(b.edges, color, 1)
        b:ClearAllPoints()
        b:SetPoint("LEFT", x, 0)
        b:Show()
        used[b] = true
        x = x + 32
    end
    -- only the ones that are gone: hiding the one under the mouse would end the highlight of its items
    for _, b in pairs(frame.bagButtons) do if not used[b] then b:Hide() end end
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

-- The corner of the screen the window is nearest to is the one that stays put when its size changes.
local function SavePosition()
    local s = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left, right, top, bottom = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
    if not (left and right and top and bottom) then return end
    local w, h = UIParent:GetWidth() / s, UIParent:GetHeight() / s
    local isRight, isTop = (left + right) / 2 > w / 2, (top + bottom) / 2 > h / 2
    Cfg().pos = { point = (isTop and "TOP" or "BOTTOM") .. (isRight and "RIGHT" or "LEFT"),
        x = isRight and right - w or left, y = isTop and top - h or bottom }
    W.ApplyPosition()
end

function W.ApplyPosition()
    if not frame then return end
    local p = Cfg().pos or { point = "BOTTOMRIGHT", x = -60, y = 130 }
    frame:ClearAllPoints()
    frame:SetPoint(p.point, UIParent, p.point, p.x, p.y)
    -- the edge you drag to change the width is the one that moves
    local right = p.point:find("RIGHT") ~= nil
    frame.grip:ClearAllPoints()
    frame.grip:SetPoint("TOP" .. (right and "LEFT" or "RIGHT"), 0, -TITLE)
    frame.grip:SetPoint("BOTTOM" .. (right and "LEFT" or "RIGHT"))
    frame.grip.sign = right and -1 or 1
end

function W.ResetPosition()
    if not ns.db.bags then return end
    Cfg().pos = nil
    W.ApplyPosition()
end

local function ViewMenu()
    local cfg = Cfg()
    local function Set(key, value) return function() cfg[key] = value; W.Refresh(true) end end
    local list = { { text = "Sort the groups by", header = true } }
    for _, s in ipairs(B.SORTS) do
        list[#list + 1] = { text = s[2], checked = cfg.sort == s[1], func = Set("sort", s[1]) }
    end
    list[#list + 1] = { text = "The other way round", checked = cfg.reverse, func = Set("reverse", not cfg.reverse) }
    list[#list + 1] = { text = "Colour items by their bag", header = true }
    for _, m in ipairs({ { "off", "Off" }, { "fill", "Background" }, { "outline", "Outline" } }) do
        list[#list + 1] = { text = m[2], checked = cfg.byBag == m[1], func = Set("byBag", m[1]) }
    end
    list[#list + 1] = { text = "Show", header = true }
    list[#list + 1] = { text = "Bag bar", checked = cfg.bagBar, func = Set("bagBar", not cfg.bagBar) }
    list[#list + 1] = { text = "Every free slot", checked = cfg.empty == "all",
        func = Set("empty", cfg.empty == "all" and "stack" or "all") }
    list[#list + 1] = { text = "All settings...", func = function() ns.OpenOptions("bags") end }
    W.OpenMenu(list)
end

local function GroupsMenu()
    local id = CursorItem()
    if id then return ItemGroupMenu(id) end
    W.OpenMenu({ { text = "Groups", header = true }, { text = "New group...", func = function() NewGroup() end },
        { text = "Unpin all groups", func = W.ResetLayout } })
end

-- The game's own sort: joins stacks and moves the items to the front of the bags.
function W.SortBags()
    if not C_Container.SortBags then return end
    if M.run or M.selling then ns.Print("Still busy with your bags.") return end
    if C.Ask(CursorHasItem) then ns.Print("Put down what you're holding first.") return end
    if SOUNDKIT and SOUNDKIT.UI_BAG_SORTING_01 then pcall(PlaySound, SOUNDKIT.UI_BAG_SORTING_01) end
    C_Container.SortBags()
end

local function SearchBox(parent)
    local box = Th.Input(parent, 120, 22)
    box.hint = Th.Text(box, 13, Th.C.off)
    box.hint:SetPoint("LEFT", 7, 0)
    box.hint:SetText("Search")
    box:SetScript("OnTextChanged", function(self)
        search = self:GetText() or ""
        self.hint:SetShown(search == "")
        W.ApplyDim()
    end)
    box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:AddLine("Search")
        GameTooltip:AddLine("A name, type, slot, quality or group: \"cloth\", \"rare sword\", \"potion\".", 1, 1, 1, true)
        GameTooltip:AddLine("Also: ilvl>30, ilvl<30, bound, unbound.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return box
end

local function Grip()
    local grip = CreateFrame("Frame", nil, frame)
    grip:SetWidth(6)
    grip:SetFrameLevel(frame:GetFrameLevel() + 30)
    grip:EnableMouse(true)
    local line = Th.Fill(grip, { Th.C.accent[1], Th.C.accent[2], Th.C.accent[3], 0.5 }, "ARTWORK")
    line:Hide()
    local function Update(self)
        local x = GetCursorPosition() / frame:GetEffectiveScale()
        local cell = Cfg().size + Cfg().spacing
        local n = math.floor(self.columns + (x - self.x) * self.sign / cell + 0.5)
        n = math.max(W.MIN_COLUMNS, math.min(W.MAX_COLUMNS, n))
        if n ~= Cfg().columns then
            Cfg().columns = n
            W.Refresh(true)
            ns.RefreshOptions()
        end
    end
    grip:SetScript("OnMouseDown", function(self)
        self.x, self.columns = GetCursorPosition() / frame:GetEffectiveScale(), layout and layout.columns or Cfg().columns
        self:SetScript("OnUpdate", Update)
    end)
    local function Stop(self) self:SetScript("OnUpdate", nil) end
    grip:SetScript("OnMouseUp", Stop)
    grip:SetScript("OnHide", Stop)
    grip:SetScript("OnEnter", function(self)
        line:Show()
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:AddLine("Drag to change the width")
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() line:Hide(); GameTooltip:Hide() end)
    return grip
end

local function Create()
    frame = Th.Window(NAME, 400, 300, "Bags")
    W.frame = frame
    frame:Hide()
    frame:SetFrameStrata("MEDIUM") -- like the game's bags, so its windows and dialogs can go over it
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePosition() end)
    tinsert(UISpecialFrames, NAME) -- Esc closes it
    frame.bagButtons = {}

    frame.groups = Th.Button(frame, 56, 22, "Groups", GroupsMenu,
        "Make a group, or unpin them all. Click it with an item on the cursor to choose that item's group.")
    frame.groups:SetPoint("TOPRIGHT", -PAD, -(TITLE + 5))
    frame.groups:SetScript("OnReceiveDrag", GroupsMenu)
    frame.view = Th.Button(frame, 44, 22, "View", ViewMenu, "Order, colours by bag, and what the window shows.")
    frame.view:SetPoint("RIGHT", frame.groups, "LEFT", -4, 0)
    local last = frame.view
    if C_Container.SortBags then
        frame.sort = Th.Button(frame, 44, 22, "Sort", W.SortBags,
            "The game's own bag sort: joins stacks and closes the gaps. The groups look the same afterwards.")
        frame.sort:SetPoint("RIGHT", frame.view, "LEFT", -4, 0)
        last = frame.sort
    end
    frame.search = SearchBox(frame)
    frame.search:SetPoint("TOPLEFT", PAD, -(TITLE + 5))
    frame.search:SetPoint("RIGHT", last, "LEFT", -6, 0)

    frame.bar = CreateFrame("Frame", nil, frame)
    frame.bar:SetPoint("TOPLEFT", PAD, -(TITLE + TOOLS + 2))
    frame.bar:SetPoint("RIGHT", -PAD, 0)
    frame.bar:SetHeight(BAR - 6)

    frame.body = CreateFrame("Frame", nil, frame)

    frame.note = CreateFrame("Frame", nil, frame)
    frame.note:SetPoint("BOTTOMLEFT", PAD, FOOT)
    frame.note:SetPoint("BOTTOMRIGHT", -PAD, FOOT)
    frame.note.text = Th.Text(frame.note, 12)
    frame.note.text:SetPoint("LEFT")
    frame.note.button = Th.Button(frame.note, 70, 20, "", function() frame.note.action() end)
    frame.note.button:SetPoint("RIGHT")

    frame.free = Th.Text(frame, 12, Th.C.muted)
    frame.free:SetPoint("BOTTOMLEFT", PAD, 7)
    frame.money = Th.Text(frame, 12)
    frame.money:SetPoint("BOTTOMRIGHT", -PAD, 7)
    frame.money:SetJustifyH("RIGHT")

    frame.grip = Grip()
    W.ApplyPosition()

    local wait = 0
    frame:SetScript("OnUpdate", function(_, elapsed)
        if dirty then W.Refresh() end
        wait = wait + elapsed
        if wait < 0.2 then return end
        wait = 0
        if held and not frame:IsMouseOver() then W.Refresh(true) end
        if F.unsure then
            F.unsure = false
            for _, it in pairs(placed) do F.UpdateAnswers(it.button) end
        end
    end)
    frame:SetScript("OnShow", function()
        B.ForgetUsable() -- a reputation or anything else may have changed
        W.Refresh(true)
    end)
    frame:SetScript("OnHide", function()
        StopDrag(true)
        W.CloseMenu()
        if prompt then prompt.catcher:Hide() end
        M.Stop("the bag window closed.")
        M.message = nil
        hoverBag = nil
        frame.search:SetText("")
        frame.search:ClearFocus()
        -- closing the bags means you've seen what's in them, as with the game's own
        if C_NewItems and C_NewItems.RemoveNewItem then
            for _, it in pairs(placed) do if not it.empty then pcall(C_NewItems.RemoveNewItem, it.bag, it.slot) end end
        end
        if W.OnClosed then W.OnClosed() end
    end)
end

---------------------------------------------------------------------------
-- Filling it
---------------------------------------------------------------------------

-- Dims what the search or the bag under the mouse leaves out.
function W.ApplyDim()
    if not W.IsShown() then return end
    for key, it in pairs(placed) do
        local on = B.Matches(it, search) and (hoverBag == nil or it.bag == hoverBag)
        F.Dim(placed[key].button, not on)
    end
end

local measure
local function HeaderColumns(text, cell)
    if not measure then measure = Th.Text(frame, 12); measure:Hide() end
    measure:SetText(text)
    local w = measure:GetStringWidth()
    if type(w) ~= "number" or w < 1 then w = #text * 6 end
    return math.min(5, math.ceil((w + 12) / cell))
end

-- While the mouse is over the window everything keeps its place, as long as nothing new came in.
local function KeepStill(groups)
    if not layout or not frame:IsMouseOver() then return false end
    for key, list in pairs(groups) do
        if key ~= "free" then
            local folded = Cfg().collapsed[key]
            for _, it in ipairs(list) do
                local was = placed[Key(it)]
                if folded then
                    -- not on screen, but it may have come into the slot that a free-space tile stands for
                    if was and was.free then return false end
                elseif not was or was.empty or was.id ~= it.id or was.group ~= it.group then
                    return false
                end
            end
        end
    end
    return true
end

local function UpdateInPlace(groups)
    local now, tiles = {}, {}
    for _, list in pairs(groups) do
        for _, it in ipairs(list) do now[Key(it)] = it end
    end
    for _, t in ipairs(groups.free or {}) do
        if t.free then tiles[B.IsSpecial(t.bag) and t.bag or "normal"] = t end
    end
    local used = {}
    for key, was in pairs(placed) do
        local it = now[key]
        if was.free then
            local t = tiles[B.IsSpecial(was.bag) and was.bag or "normal"]
            it = { bag = was.bag, slot = was.slot, empty = true, group = "free", several = was.several,
                free = t and t.free or 0 }
        elseif not it or it.empty then
            it = { bag = was.bag, slot = was.slot, empty = true, group = was.group }
        end
        it.button = was.button
        used[key] = it
    end
    placed = used
    for _, it in pairs(placed) do F.Update(it.button, it, Cfg()) end
    held = true
end

local function PlaceAll(groups)
    local cfg = Cfg()
    local cell = cfg.size + cfg.spacing
    local list = {}
    for _, g in ipairs(B.GroupList()) do
        local items = groups[g.key]
        if items or g.custom then
            local count = items and #items or 0
            list[#list + 1] = { key = g.key, count = count, label = g.label, pin = cfg.pins[g.key],
                collapsed = cfg.collapsed[g.key], minCols = HeaderColumns(g.label .. "  " .. count, cell) }
        end
    end
    -- wide enough for the buttons on top, and wider still when it would be taller than the screen, but never wider
    -- than the screen
    local widest = math.max(1, math.floor((UIParent:GetWidth() * 0.98 / cfg.scale - 2 * PAD) / cell))
    local columns = math.min(widest, math.max(cfg.columns, math.ceil((MIN_WIDTH - 2 * PAD) / cell)))
    local tallest = UIParent:GetHeight() * 0.95 / cfg.scale - TITLE - TOOLS - BAR - FOOT - 2 * PAD
    local rects, width, height
    repeat
        rects, width, height = L.Arrange(list, columns)
        columns = columns + 1
    until height * cell / 2 <= tallest or columns > math.min(40, widest)
    layout = { rects = rects, W = width, H = height, columns = columns - 1, unit = cell / 2 }
    W.layout = layout

    local unit, body = layout.unit, frame.body
    for key, h in pairs(headers) do h:SetShown(rects[key] ~= nil) end
    for _, g in ipairs(list) do
        local r, h = rects[g.key], Header(g.key)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", body, "TOPLEFT", r.x * unit, -r.y * unit)
        h:SetSize(2 * r.cols * unit - cfg.spacing, unit)
        h.pin:SetShown(g.pin ~= nil)
        h.text:SetPoint("LEFT", g.pin and 9 or 0, 0)
        h.text:SetText(g.label .. "  |cff6b6b75" .. ((g.key == "free" and "") or (g.collapsed and "+" .. g.count)
            or g.count) .. "|r")
        h:Show()
    end

    local before = placed
    placed = {}
    for key, items in pairs(groups) do
        if not cfg.collapsed[key] then
            for i, it in ipairs(items) do
                local b = F.Get(body, it.bag, it.slot)
                local x, y = L.ItemSpot(rects[key], i)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", body, "TOPLEFT", x * unit, -y * unit)
                b:SetSize(cfg.size, cfg.size)
                it.button = b
                placed[Key(it)] = it
                F.Update(b, it, cfg)
                if not b:IsShown() then b:Show() end
            end
        end
    end
    -- hidden last, and only what isn't used any more: hiding a button closes a stack split that's open on it
    for key, it in pairs(before) do
        if not placed[key] and it.button:IsShown() then it.button:Hide() end
    end
    held = false
end

-- What the line above the footer says, and its button: text, button label, what the button does.
local function Note(junk, worth)
    if M.run then
        return string.format("Emptying %s: %d of %d", B.BagName(M.run.bag), M.run.moved, M.run.total), "Stop",
            function() M.Stop("you stopped it.") end
    end
    if M.message then
        return M.message, "OK", function() M.message = nil; W.Refresh() end, M.messageOk
    end
    if #junk > 0 and M.AtVendor() then
        return "Junk: " .. M.Money(worth), "Sell junk", function() M.SellJunk() end
    end
    return nil
end

local function UpdateFrame(data)
    local cfg = Cfg()
    frame:SetScale(cfg.scale)
    UpdateBar(data)
    local used, size = 0, 0
    for _, bag in ipairs(B.HeldBags()) do
        local c = data.counts[bag]
        used, size = used + c.used, size + c.size
    end
    frame.free:SetText(string.format("%d of %d free", size - used, size))
    local money = GetMoney()
    frame.money:SetText(not C.IsSecret(money) and M.Money(money) or "")

    local width = layout.columns * layout.unit * 2 - cfg.spacing
    local note = frame.note
    local text, label, action, good = Note(M.Junk(data.items))
    local noteHeight = 0
    if text then
        note.text:SetWidth(width - 80)
        note.text:SetText(text)
        local c = good == nil and Th.C.text or (good and { 0.5, 0.95, 0.5 } or { 1, 0.75, 0.3 })
        note.text:SetTextColor(c[1], c[2], c[3])
        note.button:SetText(label)
        note.action = action
        local h = note.text:GetStringHeight()
        noteHeight = math.max(24, (type(h) == "number" and h or 14) + 8)
        note:SetHeight(noteHeight)
    end
    note:SetShown(text ~= nil)
    W.noteText = text

    local top = TITLE + TOOLS + (cfg.bagBar and BAR or 4)
    frame.bar:SetShown(cfg.bagBar)
    frame.body:ClearAllPoints()
    frame.body:SetPoint("TOPLEFT", PAD, -top)
    frame.body:SetSize(width, layout.H * layout.unit)
    frame:SetSize(width + 2 * PAD, top + layout.H * layout.unit + 6 + noteHeight + FOOT)
end

-- Reads the bags and redraws. force: lay everything out again even with the mouse over the window.
function W.Refresh(force)
    if not W.IsShown() then return end
    dirty = false
    local data = B.Scan()
    local groups = B.Arrange(data)
    W.incomplete = false
    for _, it in ipairs(data.items) do if not it.complete then W.incomplete = true end end
    if not force and KeepStill(groups) then UpdateInPlace(groups) else PlaceAll(groups) end
    UpdateFrame(data)
    W.ApplyDim()
end

-- Redraws on the next frame, however many times it's asked before that.
function W.MarkDirty() dirty = true end

function W.Open()
    if not frame then Create() end
    if frame:IsShown() then return end
    if SOUNDKIT and SOUNDKIT.IG_BACKPACK_OPEN then pcall(PlaySound, SOUNDKIT.IG_BACKPACK_OPEN) end
    frame:Show()
end

function W.Close()
    if not W.IsShown() then return end
    if SOUNDKIT and SOUNDKIT.IG_BACKPACK_CLOSE then pcall(PlaySound, SOUNDKIT.IG_BACKPACK_CLOSE) end
    frame:Hide()
end

function W.UpdateCooldowns()
    if not W.IsShown() then return end
    for _, it in pairs(placed) do F.UpdateCooldown(it.button) end
end

-- For tests: what's on screen.
function W.Placed() return placed end

M.OnChange = function() W.MarkDirty() end
