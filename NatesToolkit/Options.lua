-- Nate's Toolkit options: one panel under Options > AddOns with a tab per feature, the addon-compartment entry,
-- and ns.OpenOptions(tab).
--
-- Each tab is built from columns that stack their controls top to bottom with even spacing (Column below),
-- inside a scroll frame so nothing is cut off at any UI scale. An option that only matters while another one is
-- on (enabledIf) is greyed out while that one is off. Every setting has one home tab; the General tab (the
-- landing page) repeats the most used ones: the editors, each feature's on/off switch, the look, one font for
-- everything and the main sizes. Controls read the saved settings on every refresh, so the copies always agree.

local _, ns = ...
local C = ns.C
local Th = ns.Theme -- the modern look (Theme.lua); every widget here is built from it

local panel = CreateFrame("Frame", "NatesToolkitOptionsPanel")
panel.name = "Nate's Toolkit"
panel:Hide()
Th.Fill(panel, Th.C.bg, "BACKGROUND", -8)

local pages, tabs = {}, {}
local controls = {}       -- [page] = { control, ... } each with :Refresh()
local currentTab = "general"

local function RefreshPage(key)
    if not ns.db then return end
    for _, c in ipairs(controls[key] or {}) do c:Refresh() end
end

function ns.RefreshOptions()
    if panel:IsShown() then RefreshPage(currentTab) end
end

-- Settings changes are applied after a short pause so dragging a slider doesn't rebuild on every tick.
local applyToken = 0
local function Changed(now)
    applyToken = applyToken + 1
    local token = applyToken
    local function run()
        if token ~= applyToken then return end
        ns.Reload()
    end
    if now then run() else C_Timer.After(0.25, run) end
end

---------------------------------------------------------------------------
-- Widgets. Option tables: label, t (returns the settings table; it can be swapped by "Restore defaults"),
-- key, tip, onChange (default: apply everything), enabledIf (greyed out while it returns false).
-- A check for a setting that isn't true / false has the values it stands for: on (ticked) and off.
---------------------------------------------------------------------------

local function Register(page, c)
    controls[page.key] = controls[page.key] or {}
    table.insert(controls[page.key], c)
    return c
end

-- Text styles by the Blizzard font object name the code was written with: { size, colour }
local STYLES = {
    GameFontNormalLarge = { 18, Th.C.text },
    GameFontNormal = { 14, Th.C.accent },            -- headers
    GameFontHighlight = { 13, Th.C.text },
    GameFontHighlightSmall = { 12, Th.C.text },
    GameFontDisableSmall = { 12, Th.C.muted },       -- help text
}

local function Styled(fs, template)
    local st = STYLES[template] or STYLES.GameFontHighlight
    return Th.Font(fs, st[1], st[2])
end

local function Text(parent, template, x, y, text, width)
    local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    Styled(fs, template)
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetJustifyH("LEFT")
    if width then fs:SetWidth(width) end
    fs:SetText(text)
    return fs
end

local function Tooltip(widget, title, body)
    widget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(title)
        if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function AddLabel(button, text, template)
    local fs = button:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    Styled(fs, template or "GameFontHighlight")
    fs:SetPoint("LEFT", button, "RIGHT", 7, 0)
    fs:SetText(text)
    button:SetHitRectInsets(0, -(fs:GetStringWidth() + 10), -3, -3)
    button.label = fs
    return fs
end

-- Greys a check or radio button out (no clicks) while the option it depends on is off.
local function SetActive(w, on)
    on = on and true or false
    if w.SetEnabled then pcall(w.SetEnabled, w, on) end
    if w.label then
        local c = on and Th.C.text or Th.C.off
        w.label:SetTextColor(c[1], c[2], c[3])
    end
end

local function Active(o) return not o.enabledIf or o.enabledIf() end

local function Checkbox(page, x, y, o)
    local cb = Th.Check(page, 16)
    cb:SetPoint("TOPLEFT", x + 4, y - 4)
    AddLabel(cb, o.label)
    if o.tip then Tooltip(cb, o.label, o.tip) end
    cb:SetScript("OnClick", function(self)
        local on = self:GetChecked() and true or false
        if o.on ~= nil then o.t()[o.key] = on and o.on or o.off else o.t()[o.key] = on end
        if o.onChange then o.onChange() else Changed(true) end
        RefreshPage(page.key) -- options that depend on this one
    end)
    function cb:Refresh()
        local v = o.t()[o.key]
        if o.on ~= nil then v = v == o.on end
        self:SetChecked(v and true or false)
        SetActive(self, Active(o))
    end
    return Register(page, cb)
end

local function Radio(page, x, y, o)
    local r = Th.Check(page, 14, true)
    r:SetPoint("TOPLEFT", x + 1, y - 1)
    AddLabel(r, o.label)
    if o.tip then Tooltip(r, o.label, o.tip) end
    r:SetScript("OnClick", function()
        o.t()[o.key] = o.value
        if o.onChange then o.onChange() else Changed(true) end
        RefreshPage(page.key)
    end)
    function r:Refresh()
        self:SetChecked(o.t()[o.key] == o.value)
        SetActive(self, Active(o))
    end
    return Register(page, r)
end

local function Slider(page, x, y, o)
    local fmt = o.fmt or tostring
    local holder = CreateFrame("Frame", nil, page)
    holder:SetSize(250, 36)
    holder:SetPoint("TOPLEFT", x, y)
    local title = Th.Text(holder, 13, Th.C.text, "ARTWORK")
    title:SetPoint("TOPLEFT")
    title:SetText(o.label)
    local valueText = Th.Text(holder, 13, Th.C.accent, "ARTWORK")
    valueText:SetPoint("TOPRIGHT")
    valueText:SetJustifyH("RIGHT")

    local s = Th.Slider(holder, 250)
    s:SetPoint("TOPLEFT", 0, -19)
    s:SetMinMaxValues(o.min, o.max)
    s:SetValueStep(o.step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:EnableMouseWheel(true)
    if o.tip then Tooltip(s, o.label, o.tip .. "\n\n|cff999999Shift + mouse wheel nudges it.|r")
    else Tooltip(s, o.label, "|cff999999Shift + mouse wheel nudges it.|r") end

    local function Snap(v) return math.floor(v / o.step + 0.5) * o.step end
    s:SetScript("OnValueChanged", function(_, v)
        v = Snap(v)
        valueText:SetText(fmt(v))
        if not holder.updating and o.t()[o.key] ~= v then
            o.t()[o.key] = v
            if o.onChange then o.onChange() else Changed() end
        end
    end)
    -- The wheel scrolls the page; Shift + wheel nudges the slider (so scrolling never changes a setting).
    s:SetScript("OnMouseWheel", function(self, delta)
        if IsShiftKeyDown() then
            if holder.active then
                self:SetValue(math.max(o.min, math.min(o.max, self:GetValue() + delta * o.step)))
            end
            return
        end
        local scroll = page:GetParent()
        local wheel = scroll and scroll.IsObjectType and scroll:IsObjectType("ScrollFrame") and scroll:GetScript("OnMouseWheel")
        if wheel then wheel(scroll, delta) end
    end)
    function holder:Refresh()
        self.updating = true
        s:SetValue(o.t()[o.key])
        valueText:SetText(fmt(o.t()[o.key]))
        self.updating = false
        self.active = Active(o)
        if self.active then pcall(s.Enable, s) else pcall(s.Disable, s) end
        self:SetAlpha(self.active and 1 or 0.5)
    end
    return Register(page, holder)
end

local function Button(parent, x, y, width, label, onClick, tip)
    local b = Th.Button(parent, width, 22, label, onClick, tip)
    b:SetPoint("TOPLEFT", x, y)
    return b
end

local function Pct(v) return math.floor(v * 100 + 0.5) .. "%" end
local function Px(v) return v .. " px" end
local GROW = { { "Right", "RIGHT" }, { "Left", "LEFT" }, { "Up", "UP" }, { "Down", "DOWN" } }

---------------------------------------------------------------------------
-- Columns: controls stacked top to bottom with even spacing
---------------------------------------------------------------------------

local ROW, RADIO_ROW, SLIDER_ROW, BUTTON_ROW, SECTION_GAP = 24, 22, 44, 30, 12

local Col = {}
Col.__index = Col

local function Column(page, x, y, width)
    return setmetatable({ page = page, x = x, y = y or -6, w = width or 300, used = false }, Col)
end

function Col:Header(text)
    if self.used then self.y = self.y - SECTION_GAP end
    Text(self.page, "GameFontNormal", self.x, self.y, text)
    local line = Th.Line(self.page)
    line:SetPoint("TOPLEFT", self.x, self.y - 17)
    line:SetWidth(self.w - 12)
    self.y = self.y - 24
    self.used = true
end

function Col:Check(o)
    local cb = Checkbox(self.page, self.x + (o.indent or 0), self.y, o)
    self.y = self.y - ROW
    self.used = true
    return cb
end

function Col:Radio(o)
    local r = Radio(self.page, self.x + 4 + (o.indent or 0), self.y - 3, o)
    self.y = self.y - RADIO_ROW
    self.used = true
    return r
end

-- A label and a row of radio buttons. o.choices: { { "Right", "RIGHT" }, ... }
function Col:Choice(o)
    local x = self.x + 4 + (o.indent or 0)
    if o.label then
        local fs = Text(self.page, "GameFontHighlight", x, self.y - 4, o.label)
        if o.enabledIf then
            Register(self.page, { Refresh = function()
                local c = o.enabledIf() and Th.C.text or Th.C.off
                fs:SetTextColor(c[1], c[2], c[3])
            end })
        end
        self.y = self.y - 20
    end
    for i, c in ipairs(o.choices) do
        Radio(self.page, x + (i - 1) * (o.step or 70), self.y - 2, { label = c[1], value = c[2], t = o.t, key = o.key,
            onChange = o.onChange, enabledIf = o.enabledIf })
    end
    self.y = self.y - RADIO_ROW - 2
    self.used = true
end

function Col:Slider(o)
    local s = Slider(self.page, self.x + 4 + (o.indent or 0), self.y - 2, o)
    self.y = self.y - SLIDER_ROW
    self.used = true
    return s
end

-- A row of buttons: { { label, width, onClick, tip }, ... }. Returns the buttons.
function Col:Buttons(list, indent)
    local x = self.x + (indent or 0)
    local made = {}
    for _, b in ipairs(list) do
        made[#made + 1] = Button(self.page, x, self.y - 2, b[2], b[1], b[3], b[4])
        x = x + b[2] + 6
    end
    self.y = self.y - BUTTON_ROW
    self.used = true
    return unpack(made)
end

-- Small grey help text. lines: reserve that many lines (for text set later).
function Col:Note(text, lines, indent)
    local x = self.x + 4 + (indent or 0)
    local width = self.w - 8 - (indent or 0)
    local fs = Text(self.page, "GameFontDisableSmall", x, self.y - 2, text, width)
    local h = lines and lines * 12 or fs:GetStringHeight()
    if type(h) ~= "number" or h < 10 then
        local _, breaks = text:gsub("\n", "")
        h = 12 * (breaks + math.max(1, math.ceil(#text * 5 / width)))
    end
    self.y = self.y - math.ceil(h) - 8
    self.used = true
    return fs
end

function Col:Gap(n) self.y = self.y - (n or 8) end

local function Below(...)
    local y = 0
    for _, col in ipairs({ ... }) do y = math.min(y, col.y) end
    return y
end

-- The page's height, for its scroll frame.
local function Finish(page, y) page:SetHeight(math.max(1, -y + 12)) end

---------------------------------------------------------------------------
-- Frame, title and tabs
---------------------------------------------------------------------------

local title = Text(panel, "GameFontNormalLarge", 16, -14, Th.TitleText())
local version = Text(panel, "GameFontDisableSmall", 0, 0, "")
version:ClearAllPoints()
version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)

-- width: a fallback, used only if the label can't be measured yet
local TAB_LIST = {
    { key = "general",    label = "General",     width = 62, scroll = true },
    { key = "alerts",     label = "Alerts",      width = 52 },
    { key = "style",      label = "Alert Style", width = 78, scroll = true },
    { key = "reminders",  label = "Reminders",   width = 72, scroll = true },
    { key = "frames",     label = "Unit Frames", width = 80, scroll = true },
    { key = "nameplates", label = "Nameplates",  width = 78, scroll = true },
    { key = "tooltips",   label = "Tooltips",    width = 62, scroll = true },
    { key = "attack",     label = "Attack",      width = 54, scroll = true },
    { key = "combattext", label = "Combat Text", width = 82, scroll = true },
    { key = "bags",       label = "Bags",        width = 42, scroll = true },
}

-- The open tab gets the accent line under it; the others stay clickable.
local function SelectTab(key)
    currentTab = key
    for k, page in pairs(pages) do page.holder:SetShown(k == key) end
    for k, tab in pairs(tabs) do tab:SetSelected(k == key) end
    RefreshPage(key)
end

local function NewPage(t)
    local holder = CreateFrame("Frame", nil, panel)
    holder:SetPoint("TOPLEFT", 0, -74)
    holder:SetPoint("BOTTOMRIGHT", 0, 6)
    holder:Hide()
    local page
    if t.scroll then
        local scroll = CreateFrame("ScrollFrame", "NatesToolkitOptions_" .. t.key, holder, "UIPanelScrollFrameTemplate")
        scroll.scrollBarHideable = true
        scroll:SetPoint("TOPLEFT", 0, 0)
        scroll:SetPoint("BOTTOMRIGHT", -24, 0)
        Th.SkinScroll(scroll)
        page = CreateFrame("Frame", nil, scroll)
        page:SetSize(640, 1)
        scroll:SetScrollChild(page)
    else
        page = CreateFrame("Frame", nil, holder)
        page:SetAllPoints()
    end
    page.key, page.holder = t.key, holder
    return page
end

-- Each tab is as wide as its label plus padding; all tabs share the padding that makes the row fit the page.
local TAB_ROW, TAB_GAP = 636, 3
local labels, labelWidth = {}, 0
for _, t in ipairs(TAB_LIST) do
    local tab = Th.Tab(panel, t.width, 24, t.label, function() SelectTab(t.key) end)
    local fs = tab:GetFontString()
    local w = fs and fs:GetStringWidth()
    labels[t.key] = type(w) == "number" and w > 10 and math.ceil(w) or t.width - 18
    labelWidth = labelWidth + labels[t.key] + TAB_GAP
    tabs[t.key] = tab
    pages[t.key] = NewPage(t)
end
local tabPad = math.max(6, math.min(18, math.floor((TAB_ROW - labelWidth) / #TAB_LIST)))
local tx = 16
for _, t in ipairs(TAB_LIST) do
    local tab = tabs[t.key]
    tab:SetWidth(labels[t.key] + tabPad)
    tab:SetPoint("TOPLEFT", tx, -40)
    tx = tx + labels[t.key] + tabPad + TAB_GAP
end

local sep = panel:CreateTexture(nil, "ARTWORK")
sep:SetPoint("TOPLEFT", 12, -68)
sep:SetPoint("TOPRIGHT", -12, -68)
sep:SetHeight(1)
sep:SetColorTexture(Th.C.accent[1], Th.C.accent[2], Th.C.accent[3], 0.35)

panel:SetScript("OnShow", function()
    version:SetText("v" .. (ns.VERSION or ""))
    SelectTab(currentTab)
end)

-- The one position lock, repeated on each tab that has a box to drag (same setting as on the General tab).
local function LockCheck(col, enabledIf)
    return col:Check{ label = "Lock positions", t = function() return ns.db.general end, key = "locked",
        enabledIf = enabledIf,
        onChange = function() ns.SetLocked(ns.db.general.locked) end,
        tip = "Untick to show a blue box for the alerts, overlay art, buff reminders, totem bar, attack " ..
            "indicator and combat text areas: drag them into place, right-click one for its settings, then tick it again. The same " ..
            "switch as on the General tab; /ntk lock and /ntk unlock do the same." }
end

---------------------------------------------------------------------------
-- General: the landing page. The editors, quick actions, each feature's switch, the look, one font for
-- everything, the main sizes, then help and credits.
---------------------------------------------------------------------------

do
    local page = pages.general
    local function gen() return ns.db.general end
    local function rem() return ns.db.reminders end
    local function uf() return ns.db.unitframes end
    local function sty() return ns.db.nameplates.style end
    local function tt() return ns.db.tooltip end
    local function atk() return ns.Attack.db end

    local T = Column(page, 16, -6, 610)
    T:Note("The things you change most, in one place. Each part's tab has the rest of its settings.")

    -- Editors: a card each; the whole card is the button.
    T:Header("Editors")
    local CARD_W, CARD_H, CARD_GAP = 196, 100, 11
    local function Card(i, o)
        local card = CreateFrame("Button", nil, page)
        card:SetSize(CARD_W, CARD_H)
        card:SetPoint("TOPLEFT", T.x + (i - 1) * (CARD_W + CARD_GAP), T.y - 2)
        Th.Fill(card, Th.C.panel)
        local edges = Th.Border(card, Th.C.edge)
        local hl = card:CreateTexture(nil, "HIGHLIGHT")
        hl:SetPoint("TOPLEFT", 1, -1)
        hl:SetPoint("BOTTOMRIGHT", -1, 1)
        hl:SetColorTexture(1, 1, 1, 0.05)
        local stripe = card:CreateTexture(nil, "ARTWORK")
        stripe:SetPoint("TOPLEFT", 1, -1)
        stripe:SetPoint("BOTTOMLEFT", 1, 1)
        stripe:SetWidth(2)
        stripe:SetColorTexture(Th.C.accent[1], Th.C.accent[2], Th.C.accent[3], 1)
        local name = Th.Text(card, 15, Th.C.text, "ARTWORK")
        name:SetPoint("TOPLEFT", 12, -10)
        name:SetText(o.title)
        local state = Th.Text(card, 12, Th.C.muted, "ARTWORK")
        state:SetPoint("TOPRIGHT", -10, -12)
        state:SetJustifyH("RIGHT")
        local desc = Th.Text(card, 12, Th.C.muted, "ARTWORK")
        desc:SetPoint("TOPLEFT", 12, -32)
        desc:SetWidth(CARD_W - 22)
        desc:SetText(o.desc)
        local go = Th.Text(card, 13, Th.C.accent, "ARTWORK")
        go:SetPoint("BOTTOMLEFT", 12, 10)
        go:SetText("Open the editor  \194\187")
        card:SetScript("OnClick", o.open)
        card:SetScript("OnEnter", function(self)
            Th.SetBorderColor(edges, Th.C.accent)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(o.title)
            GameTooltip:AddLine(o.tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        card:SetScript("OnLeave", function()
            Th.SetBorderColor(edges, Th.C.edge)
            GameTooltip:Hide()
        end)
        function card:Refresh() state:SetText(o.state()) end
        return Register(page, card)
    end
    local ON, OFF, AWAY = "|cff66dd66On|r", "Off", "|cffffd200Given way|r"

    Card(1, { title = "Unit Frames",
        desc = "Your player and target frames. Click a part to change it; drag to move or resize.",
        tip = "Opens the unit frame editor (/ntk frames). If the frames are off, opening it turns them on. " ..
            "Not in combat.",
        state = function() return uf().enabled and ON or OFF end,
        open = function() if ns.UFEditor then ns.UFEditor.Open("general") end end })
    Card(2, { title = "Nameplates",
        desc = "Bars, names, cast bars, and friendly NPC and player plates, on live samples.",
        tip = "Opens the nameplate editor (/ntk plates). The extras on plates (your debuffs, markers, totems) " ..
            "are on the Nameplates tab.",
        state = function()
            if not sty().enabled then return OFF end
            local PS = ns.PlateStyle
            return (PS and PS.GivingWayTo and PS.GivingWayTo()) and AWAY or ON
        end,
        open = function() if ns.PlateEditor then ns.PlateEditor.Open("general") end end })
    Card(3, { title = "Tooltips",
        desc = "Lines and their order, border, bars and position, on a sample tooltip.",
        tip = "Opens the tooltip editor (/ntk tips).",
        state = function()
            if not tt().enabled then return OFF end
            return (ns.Tooltip and ns.Tooltip.GivingWayTo and ns.Tooltip.GivingWayTo()) and AWAY or ON
        end,
        open = function() if ns.TooltipEditor then ns.TooltipEditor.Open("general") end end })
    T.y = T.y - CARD_H - 8

    T:Header("Quick actions")
    local _, lockButton = T:Buttons({
        { "Preview everything", 150, function() ns.Test(6) end,
            "Shows your alerts, button glows, buff reminders, the attack indicator and combat text (if it's on) " ..
            "for 6 seconds (/ntk test)." },
        { "Unlock positions", 150, function() ns.SetLocked(not ns.db.general.locked) end },
        { "Reset positions", 130, function() ns.ResetPositions() end,
            "Puts every box, the attack indicator included, back in its default place." },
    })
    Tooltip(lockButton, "Move things", "Shows a blue box for the alerts, overlay art, buff reminders, totem bar, " ..
        "attack indicator and combat text areas: drag them into place, right-click one for its settings, then lock again. " ..
        "/ntk lock and /ntk unlock do the same.")
    local lockNote = T:Note("", 1)
    Register(page, { Refresh = function()
        local locked = ns.db.general.locked
        lockButton:SetText(locked and "Unlock positions" or "Lock positions")
        lockButton:SetSelected(not locked)
        lockNote:SetText(locked and "Unit frames move any time with |cffffd200Alt + drag|r, out of combat."
            or "|cffffd200Unlocked:|r drag the blue boxes, then lock again. Unit frames move with Alt + drag.")
    end })

    local L, R = Column(page, 16, T.y, 310), Column(page, 340, T.y, 290)

    -- Features: each part's on/off switch, and a button to its tab.
    L:Header("Features")
    local function Feature(o)
        local y = L.y
        if o.key then
            L:Check{ label = o.label, t = o.t, key = o.key, tip = o.tip, onChange = o.onChange }
        else
            Text(page, "GameFontHighlight", L.x + 27, y - 5, o.label)
            L.y, L.used = L.y - ROW, true
        end
        local b = Th.Button(page, 64, 20, "Settings", function() SelectTab(o.tab) end)
        b:SetPoint("TOPLEFT", L.x + L.w - 72, y - 2)
        Tooltip(b, o.label, "Opens the " .. o.tabName .. " tab.")
    end
    Feature{ label = "Alerts for your class", tab = "alerts", tabName = "Alerts" }
    Feature{ label = "Buff reminders", t = rem, key = "enabled", tab = "reminders", tabName = "Reminders" }
    Feature{ label = "Unit frames", t = uf, key = "enabled", tab = "frames", tabName = "Unit Frames",
        onChange = function() if ns.UF then ns.UF.Apply() end; Changed(true) end,
        tip = "Nate's Toolkit's player and target frames. In combat the change waits until the fight ends." }
    Feature{ label = "Nameplate look", t = sty, key = "enabled", tab = "nameplates", tabName = "Nameplates",
        tip = "Nate's Toolkit's own plates. The extras (your debuffs, markers, totems) have their own switches " ..
            "on the Nameplates tab." }
    Feature{ label = "Tooltips", t = tt, key = "enabled", tab = "tooltips", tabName = "Tooltips" }
    Feature{ label = "Attack indicator", t = atk, key = "enabled", tab = "attack", tabName = "Attack",
        onChange = function() ns.Attack.Apply() end }
    Feature{ label = "Scrolling combat text", t = function() return ns.db.combattext end, key = "enabled",
        tab = "combattext", tabName = "Combat Text",
        tip = "Damage, heals and misses on you and on your target, and status messages, in three areas you can move." }
    Feature{ label = "Bags", t = function() return ns.db.bags end, key = "enabled", tab = "bags", tabName = "Bags",
        tip = "All your bags in one window, in groups you can move." }
    Feature{ label = "Overlay art", t = gen, key = "art", tab = "style", tabName = "Alert Style" }
    Feature{ label = "Button glow", t = gen, key = "glow", tab = "style", tabName = "Alert Style" }
    Feature{ label = "Alert sound", t = gen, key = "sound", tab = "style", tabName = "Alert Style" }

    L:Header("Look")
    L:Choice{ label = "Unit frames, tooltips, alerts and totems", t = gen, key = "look", step = 96,
        choices = { { "Modern", "modern" }, { "Classic", "classic" } },
        onChange = function() Th.ApplyLook(ns.db.general.look) end }
    L:Note("Modern: flat bars and thin black borders. Classic: Blizzard-style bars, the golden proc ring and " ..
        "round portraits. Switching sets the unit frame and tooltip look; your sizes and positions are kept.")

    -- One font for everything on the game screen. The unit frames, nameplates, tooltips and combat text keep their own
    -- settings too (each editor can change just that part): this reads nil while they differ, and writes them all.
    R:Header("Font")
    local fonts = setmetatable({}, {
        __index = function() return ns.GetSharedFont() end,
        __newindex = function(_, _, v) ns.SetSharedFont(v) end,
    })
    R:Choice{ label = "All of the addon's text in the game", t = function() return fonts end, key = "font", step = 70,
        choices = { { "Default", "default" }, { "Friz", "friz" }, { "Arial", "arial" }, { "Morpheus", "morpheus" } },
        onChange = function() if ns.UF then ns.UF.Apply() end; Changed(true) end }
    local fontNote = R:Note("", 2)
    Register(page, { Refresh = function()
        fontNote:SetText(fonts.font == nil
            and "|cffffd200Mixed:|r some parts have their own font (set in their editors). Pick one to use it everywhere."
            or "Default: the game's own font (Arial for alerts in the Modern look). Sizes and outlines are in each editor.")
    end })

    -- The main sizes. The unit frame one sets both frames (the editor sizes each on its own).
    R:Header("Sizes")
    local ufScale = setmetatable({}, {
        __index = function()
            local f = uf().frames
            return (f and f.player and f.player.scale) or 1
        end,
        __newindex = function(_, _, v)
            if not ns.UF or ns.InCombat() then return end
            ns.UF.SetScale("player", v)
            ns.UF.SetScale("target", v)
        end,
    })
    R:Slider{ label = "Alert icons", t = gen, key = "size", min = 32, max = 128, step = 2, fmt = Px }
    R:Slider{ label = "Buff reminder icons", t = rem, key = "size", min = 24, max = 80, step = 2, fmt = Px,
        enabledIf = function() return rem().enabled end }
    R:Slider{ label = "Unit frames (both)", t = function() return ufScale end, key = "scale", min = 0.5, max = 2.5,
        step = 0.05, fmt = Pct,
        -- SetScale has applied it already; in combat it can't, so the slider snaps back to the saved size
        onChange = function() if ns.InCombat() then RefreshPage("general") end end,
        enabledIf = function() return uf().enabled and not ns.InCombat() end,
        tip = "The player and target frames together, out of combat. The unit frame editor sizes each one." }
    R:Slider{ label = "Tooltips", t = tt, key = "scale", min = 0.5, max = 2, step = 0.05, fmt = Pct,
        enabledIf = function() return tt().enabled and tt().skin end,
        tip = "Needs Look on (tooltip editor, Basics)." }
    R:Slider{ label = "Attack indicator", t = atk, key = "size", min = 24, max = 160, step = 2, fmt = Px,
        onChange = function() ns.Attack.Apply() end, enabledIf = function() return atk().enabled end }

    -- Help and credits (what used to be the About tab)
    local B = Column(page, 16, Below(L, R) - 4, 610)
    local function Para(text)
        local fs = Text(page, "GameFontHighlight", B.x, B.y, text, B.w)
        local h = fs:GetStringHeight()
        if type(h) ~= "number" or h < 10 then
            local _, breaks = text:gsub("\n", "")
            h = 14 * (breaks + 1)
        end
        B.y = B.y - math.ceil(h) - 10
        B.used = true
    end
    B:Header("Slash commands")
    Para(table.concat({
        "/ntk  this page          /ntk test  preview everything          /ntk frames  unit frame editor",
        "/ntk tips  tooltip editor          /ntk plates  nameplate editor",
        "/ntk lock | unlock  move things          /ntk reset  default positions",
        "/ntk add | addreactive | addreminder <spell>          /ntk custom          /ntk remove <name>",
        "/ntk buffs          /ntk status          /ntk dots          /aa  attack indicator          /ntk sct  combat text",
        "/ntk bags  your bags",
    }, "\n"))
    B:Header("How it works in combat")
    Para("WoW Forever hides buff and health data from addons during a fight. Nate's Toolkit never reads those values: " ..
        "it asks the game to draw your procs (its native aura display) and to fade execute alerts by a health curve, " ..
        "so they keep working in combat. /ntk status shows what your client allows.")
    B:Header("About")
    Para("|cff40c0ffNate's Toolkit|r (formerly SpellBeacon) is a combat toolkit for Classic-style clients, built first " ..
        "for |cffffffffWoW Forever|r.")
    Para(table.concat({
        "Blizzard's Spell Activation Overlay and action-button proc glow (Retail): the look this addon recreates.",
        "SpellActivationOverlay: Blizzard's proc overlays on Classic, and overlay art per proc.",
        "ProcDoc: big pulsing proc alerts for WoW Forever.",
        "TriggerGlow (UsefulPlatesAndTooltips, by Ironship): health-curve alpha for execute range under hidden health.",
        "HealBot and DandersFrames: the native AuraContainer technique for auras in combat.",
        "Proc Alerts by KodeMan, ProcGlow and WeakAuras: the wider family of proc-alert addons.",
        "ShadowedUnitFrames, ElvUI and EnhanceQoL: unit frame layout and edit-mode ideas.",
        "No code from these addons is included.",
    }, "\n"))
    local ver = Text(page, "GameFontDisableSmall", B.x, B.y, "")
    Register(page, { Refresh = function() ver:SetText("Version " .. (ns.VERSION or "")) end })
    Finish(page, B.y - 14)
end

---------------------------------------------------------------------------
-- Alert Style: how alerts look, sound, overlay art, button glow, execute range
---------------------------------------------------------------------------

do
    local page = pages.style
    local function gen() return ns.db.general end
    local function artOn() return ns.db.general.art end
    local L, R = Column(page, 16, -6, 310), Column(page, 340, -6, 290)

    L:Header("Alerts")
    L:Check{ label = "Spell names", t = gen, key = "showName" }
    L:Check{ label = "Timer numbers", t = gen, key = "showTimer" }
    L:Check{ label = "Highlight around the icon", t = gen, key = "ring",
        tip = "Modern look: a pulsing border in the accent colour. Classic look: the golden proc ring and marching ants." }
    L:Check{ label = "Pop-in animation", t = gen, key = "pop" }
    L:Check{ label = "Only in combat", t = gen, key = "combatOnly",
        tip = "Hides alerts out of combat. They still show while positions are unlocked." }
    L:Choice{ label = "Grow direction", t = gen, key = "grow", choices = GROW }
    L:Slider{ label = "Icon size", t = gen, key = "size", min = 32, max = 128, step = 2, fmt = Px }
    L:Slider{ label = "Spacing", t = gen, key = "spacing", min = 0, max = 40, step = 1, fmt = Px }
    L:Slider{ label = "Max time on screen", t = gen, key = "duration", min = 0, max = 30, step = 1,
        fmt = function(v) return v == 0 and "while active" or (v .. " s") end,
        tip = "How long an alert stays. 'While active' keeps it until the proc is used or runs out." }
    L:Slider{ label = "Opacity", t = gen, key = "alpha", min = 0.2, max = 1, step = 0.05, fmt = Pct }

    R:Header("Sound")
    R:Check{ label = "Sound when an alert appears", t = gen, key = "sound" }
    local soundButton = R:Buttons({ { "", 200, function(self)
        local g = ns.db.general
        local idx = 1
        for i, s in ipairs(ns.SOUNDS) do if s.key == g.soundKey then idx = i end end
        idx = idx % #ns.SOUNDS + 1
        g.soundKey = ns.SOUNDS[idx].key
        self:Refresh()
        local s = ns.SOUNDS[idx]
        pcall(PlaySound, (SOUNDKIT and SOUNDKIT[s.kit]) or s.id, "Master")
    end, "Click to hear the next sound. Buff reminders use the same one." } }, 4)
    function soundButton:Refresh()
        self:SetText("Sound: " .. ns.SoundById(ns.db.general.soundKey).label)
        if ns.db.general.sound then self:Enable() else self:Disable() end
    end
    Register(page, soundButton)

    R:Header("Overlay art")
    R:Check{ label = "Show overlay art", t = gen, key = "art",
        tip = "Blizzard's spell-activation artwork around the middle of the screen, for procs that have it." }
    R:Slider{ label = "Size", t = gen, key = "artScale", min = 0.5, max = 2, step = 0.05, fmt = Pct, enabledIf = artOn }
    R:Slider{ label = "Opacity", t = gen, key = "artAlpha", min = 0.1, max = 1, step = 0.05, fmt = Pct, enabledIf = artOn }

    R:Header("Button glow")
    R:Check{ label = "Glow the button of the spell to press", t = gen, key = "glow",
        tip = "For procs, reactive and execute alerts. Buff reminders have their own switch on the Reminders tab." }
    R:Radio{ label = "Blizzard proc glow", t = gen, key = "glowStyle", value = "blizzard", indent = 4,
        tip = "The style of every Nate's Toolkit button glow, buff reminders included." }
    R:Radio{ label = "Pulsing border", t = gen, key = "glowStyle", value = "border", indent = 4,
        tip = "The style of every Nate's Toolkit button glow, buff reminders included." }

    R:Header("Execute range")
    R:Slider{ label = "Execute threshold", t = gen, key = "executePct", min = 10, max = 35, step = 1,
        fmt = function(v) return v .. "% health" end,
        tip = "Execute and Hammer of Wrath alerts, and the red skull on nameplates, light up at or below this health." }

    local B = Column(page, 16, Below(L, R) - 8, 610)
    B:Buttons({
        { "Preview", 110, function() ns.Test(6) end,
            "Shows your alerts, button glows, buff reminders and the attack indicator for 6 seconds (/ntk test)." },
        { "Restore defaults", 130, function()
            -- the look, the font and the lock live on the General tab: keep them
            local g = ns.db.general
            local look, font, locked = g.look, g.font, g.locked
            wipe(g)
            ns.CopyDefaults(ns.GENERAL_DEFAULTS, g)
            g.look, g.font, g.locked = look, font, locked
            Changed(true)
            RefreshPage("style")
        end, "Resets this tab. Your alert choices, positions, look, font and lock are kept." },
    })
    LockCheck(B)
    Finish(page, B.y)
end

---------------------------------------------------------------------------
-- Alerts: each class's list, and your own alerts
---------------------------------------------------------------------------

do
    local page = pages.alerts
    local viewClass
    local KIND_TAG = {
        aura = "|cff66ccffproc|r", usable = "|cffffd200reactive|r", execute = "|cffff6666execute|r",
        buff = "|cff88ff88reminder|r", weapon = "|cff88ff88reminder|r",
    }

    local classButtons = {}
    local x = 16
    for _, class in ipairs(ns.CLASS_ORDER) do
        local b = CreateFrame("Button", nil, page)
        b:SetSize(66, 20)
        b:SetPoint("TOPLEFT", x, -4)
        x = x + 68
        b.bg = Th.Fill(b, Th.C.field)
        b.edges = Th.Border(b, Th.C.edge)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        b.mark = b:CreateTexture(nil, "ARTWORK")
        b.mark:SetPoint("BOTTOMLEFT", 1, 1)
        b.mark:SetPoint("BOTTOMRIGHT", -1, 1)
        b.mark:SetHeight(2)
        local fs = Th.Text(b, 12)
        fs:SetPoint("CENTER")
        local color = (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]) or { r = 1, g = 1, b = 1 }
        local label = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class
        fs:SetText(label)
        fs:SetTextColor(color.r, color.g, color.b)
        b.mark:SetColorTexture(color.r, color.g, color.b, 1)
        b.class = class
        b:SetScript("OnClick", function() viewClass = class; RefreshPage("alerts") end)
        classButtons[#classButtons + 1] = b
    end

    Text(page, "GameFontDisableSmall", 16, -30,
        "Tick the alerts you want. Sound, Glow and Art turn that part off for one alert (greyed out while it's off for " ..
        "all of them). Other classes' lists are kept for your alts.", 620)

    local scroll = CreateFrame("ScrollFrame", "NatesToolkitAlertScroll", page, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -56)
    scroll:SetSize(610, 296)
    Th.SkinScroll(scroll)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(610, 296)
    scroll:SetScrollChild(child)
    local scrollBg = page:CreateTexture(nil, "BACKGROUND")
    scrollBg:SetPoint("TOPLEFT", scroll, -4, 4)
    scrollBg:SetPoint("BOTTOMRIGHT", scroll, 20, -4)
    scrollBg:SetColorTexture(Th.C.panel[1], Th.C.panel[2], Th.C.panel[3], 1)

    local ROW_H = 34
    local rows = {}

    local function SmallCheck(row, x, label, field)
        local cb = Th.Check(row, 14)
        cb:SetPoint("LEFT", x + 3, 0)
        AddLabel(cb, label, "GameFontHighlightSmall")
        cb:SetScript("OnClick", function(self)
            ns.SetPref(row.alert, field, self:GetChecked() and true or false)
            Changed(true)
        end)
        return cb
    end

    local function NewRow(i)
        local row = CreateFrame("Frame", nil, child)
        row:SetSize(600, ROW_H)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
        if i % 2 == 0 then
            local stripe = row:CreateTexture(nil, "BACKGROUND")
            stripe:SetAllPoints()
            stripe:SetColorTexture(1, 1, 1, 0.03)
        end
        row.enabled = Th.Check(row, 16)
        row.enabled:SetPoint("LEFT", 8, 0)
        row.enabled:SetScript("OnClick", function(self)
            ns.SetPref(row.alert, "enabled", self:GetChecked() and true or false)
            Changed(true)
        end)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(26, 26)
        row.icon:SetPoint("LEFT", 32, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = Th.Text(row, 14, Th.C.text, "ARTWORK")
        row.name:SetPoint("TOPLEFT", 64, -3)
        row.name:SetWidth(270)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.note = Th.Text(row, 12, Th.C.muted, "ARTWORK")
        row.note:SetPoint("BOTTOMLEFT", 64, 4)
        row.note:SetWidth(270)
        row.note:SetJustifyH("LEFT")
        row.note:SetWordWrap(false)
        row.sound = SmallCheck(row, 340, "Sound", "sound")
        row.glow = SmallCheck(row, 404, "Glow", "glow")
        row.art = SmallCheck(row, 462, "Art", "art")
        row.remove = Th.Button(row, 70, 22, "Remove")
        row.remove:SetPoint("RIGHT", -4, 0)
        row.remove:SetScript("OnClick", function()
            local name = row.alert.name
            ns.RemoveCustom(row.alert.key)
            RefreshPage("alerts")
            ns.Print("Removed " .. name .. ".")
        end)
        Tooltip(row.remove, "Remove", "Deletes this alert you added. Built-in alerts can't be deleted; untick them instead.")
        row.enabled:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(row.alert.name)
            if row.alert.note then GameTooltip:AddLine(row.alert.note, 1, 1, 1, true) end
            local ids = {}
            for id in pairs((ns.AlertIdSet(row.alert))) do ids[#ids + 1] = id end
            table.sort(ids)
            GameTooltip:AddLine("Spell IDs: " .. (#ids > 0 and table.concat(ids, ", ") or "learned by name"), 0.6, 0.6, 0.6, true)
            GameTooltip:Show()
        end)
        row.enabled:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return row
    end

    local function AlertIcon(alert)
        for _, id in ipairs(alert.ids) do
            local icon = C.SpellIcon(id)
            if icon then return icon end
        end
        local _, icon = C.SpellInfo(alert.name)
        return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
    end

    local list = { Refresh = function()
        viewClass = viewClass or ns.playerClass or "WARRIOR"
        for _, b in ipairs(classButtons) do
            local on = b.class == viewClass
            local c = on and Th.C.select or Th.C.field
            b.bg:SetColorTexture(c[1], c[2], c[3], 1)
            b.mark:SetShown(on)
        end
        local g, rd = ns.db.general, ns.db.reminders
        local alerts = ns.AlertsForClass(viewClass)
        for i, alert in ipairs(alerts) do
            local row = rows[i] or NewRow(i)
            rows[i] = row
            row.alert = alert
            row.icon:SetTexture(AlertIcon(alert))
            row.name:SetText(alert.name .. "  " .. (KIND_TAG[alert.kind] or "") .. (alert.custom and "  |cff88ff88custom|r" or ""))
            row.note:SetText(alert.note or "")
            row.enabled:SetChecked(ns.Pref(alert, "enabled"))
            -- each part is greyed out while it's off for every alert of this kind (Alert Style / Reminders tab)
            row.sound:SetChecked(ns.Pref(alert, "sound"))
            SetActive(row.sound, alert.reminder and rd.sound or (not alert.reminder and g.sound))
            row.glow:SetChecked(ns.Pref(alert, "glow"))
            SetActive(row.glow, #alert.glow > 0 and (alert.reminder and rd.glow or (not alert.reminder and g.glow)))
            row.art:SetChecked(ns.Pref(alert, "art"))
            SetActive(row.art, alert.art ~= nil and g.art)
            row.remove:SetShown(alert.custom and true or false)
            row:Show()
        end
        for i = #alerts + 1, #rows do rows[i]:Hide() end
        child:SetHeight(math.max(296, #alerts * ROW_H))
    end }
    Register(page, list)

    -- Custom alerts
    Text(page, "GameFontNormal", 16, -364, "Add your own alert")
    local input = Th.Input(page, 156, 22)
    input:SetPoint("TOPLEFT", 16, -384)
    Tooltip(input, "Spell name or ID",
        "A buff that procs on you (a trinket or enchant proc, say), an ability that becomes usable, or a buff to " ..
        "keep up. 'List my buffs' shows your buffs' IDs.")
    local status = Text(page, "GameFontHighlightSmall", 16, -440, "", 620)

    local function Add(kind)
        local name, err = ns.AddCustom(input:GetText(), kind)
        status:SetText(name and ("|cff88ff88Added " .. name .. ".|r") or ("|cffff8080" .. err .. "|r"))
        if name then input:SetText(""); input:ClearFocus() end
        RefreshPage("alerts")
    end
    Button(page, 180, -384, 100, "Add as proc", function() Add("aura") end,
        "Alert while this buff is on you.")
    Button(page, 284, -384, 112, "Add as reactive", function() Add("usable") end,
        "Alert while this ability can be used (like Overpower).")
    Button(page, 400, -384, 116, "Add as reminder", function() Add("buff") end,
        "Remind you when this buff is missing (Reminders tab).")
    Button(page, 520, -384, 100, "List my buffs", function() ns.ListBuffs() end,
        "Prints your current buffs and their spell IDs in chat (out of combat).")
    local addNote = Text(page, "GameFontDisableSmall", 16, -414,
        "Your alerts are added to your current class. Procs WoW Forever reworked are learned by name the first time you " ..
        "see them out of combat.", 610)
    -- under the note, however many lines it wraps to
    status:ClearAllPoints()
    status:SetPoint("TOPLEFT", addNote, "BOTTOMLEFT", 0, -8)
end

---------------------------------------------------------------------------
-- Buff reminders
---------------------------------------------------------------------------

do
    local page = pages.reminders
    local function rem() return ns.db.reminders end
    local function on() return ns.db.reminders.enabled end

    local T = Column(page, 16, -6, 610)
    T:Note("A row of buffs to keep up: Lightning Shield, Battle Shout, Arcane Intellect, poisons and so on. Choose " ..
        "which ones on the Alerts tab.")
    T:Check{ label = "Show buff reminders", t = rem, key = "enabled" }

    local L, R = Column(page, 16, T.y, 310), Column(page, 340, T.y, 290)
    L:Header("What shows")
    L:Check{ label = "Also show buffs that are up", t = rem, key = "showActive", enabledIf = on,
        tip = "Off: a reminder only shows when the buff is missing or about to run out. On: buffs that are up show " ..
            "too, with their timer and charges (Lightning Shield's 3 charges, say)." }
    L:Check{ label = "Names", t = rem, key = "showNames", enabledIf = on }
    L:Check{ label = "Sound when a buff drops", t = rem, key = "sound", enabledIf = on,
        tip = "Out of combat, or as soon as the fight ends if it dropped during it. The sound is chosen on the Alert Style tab." }
    L:Check{ label = "Glow the button that recasts it", t = rem, key = "glow", enabledIf = on,
        tip = "The glow style is chosen on the Alert Style tab." }
    L:Slider{ label = "Warn before it runs out", t = rem, key = "expireWarn", min = 0, max = 300, step = 5,
        fmt = function(v) return v == 0 and "off" or (v .. " s") end, enabledIf = on,
        tip = "Shows the buff with a yellow countdown when it has this long left (out of combat)." }

    L:Header("Hide")
    L:Check{ label = "While resting (inns, cities)", t = rem, key = "hideResting", enabledIf = on }
    L:Check{ label = "While mounted", t = rem, key = "hideMounted", enabledIf = on }

    R:Header("When")
    R:Radio{ label = "Always", t = rem, key = "when", value = "always", enabledIf = on }
    R:Radio{ label = "Only in combat", t = rem, key = "when", value = "combat", enabledIf = on }
    R:Radio{ label = "Only out of combat", t = rem, key = "when", value = "nocombat", enabledIf = on }

    R:Header("Layout")
    R:Choice{ t = rem, key = "grow", choices = GROW, step = 66, enabledIf = on }
    R:Slider{ label = "Icon size", t = rem, key = "size", min = 24, max = 80, step = 2, fmt = Px, enabledIf = on }
    R:Slider{ label = "Spacing", t = rem, key = "spacing", min = 0, max = 30, step = 1, fmt = Px, enabledIf = on }

    local B = Column(page, 16, Below(L, R) - 8, 610)
    B:Buttons({
        { "Preview", 110, function() if ns.Reminders then ns.Reminders.ShowTest(6) end end,
            "Shows your ticked reminders for 6 seconds." },
        { "Restore defaults", 130, function()
            wipe(ns.db.reminders)
            ns.CopyDefaults(ns.REMINDER_DEFAULTS, ns.db.reminders)
            Changed(true)
            RefreshPage("reminders")
        end, "Resets this tab. Which buffs you remind yourself of (Alerts tab) is kept." },
    })
    B:Note("Red with MISSING: recast it. Yellow countdown: about to run out. /ntk status explains why a reminder " ..
        "isn't showing.")
    LockCheck(B)

    B:Header("In combat, when the game won't let a buff be tracked")
    B:Radio{ label = "Show the live buff over the reminder: a drop always shows, but so does the buff while it's up",
        t = rem, key = "untracked", value = "show", enabledIf = on }
    B:Radio{ label = "Hide it until the fight ends: nothing while it's up, but a drop mid-fight doesn't show",
        t = rem, key = "untracked", value = "hide", enabledIf = on }
    B:Note("Only for buffs /ntk status lists as 'watch blocked'.")
    Finish(page, B.y)
end

---------------------------------------------------------------------------
-- Unit frames
---------------------------------------------------------------------------

do
    local page = pages.frames
    local function uf() return ns.db.unitframes end
    local function on() return ns.db.unitframes.enabled end
    local function ApplyUF() if ns.UF then ns.UF.Apply() end; Changed(true) end

    local T = Column(page, 16, -6, 610)
    T:Note("Modern player and target frames you lay out yourself: portrait, health and power bars, texts, cast bar, " ..
        "target debuffs, status icons and combo points.")
    T:Check{ label = "Use Nate's Toolkit unit frames", t = uf, key = "enabled", onChange = ApplyUF,
        tip = "Replaces the player and target frames with Nate's Toolkit's own." }
    T:Check{ label = "Hide Blizzard's player and target frames", t = uf, key = "hideBlizzard", indent = 20,
        onChange = ApplyUF, enabledIf = on, tip = "Turning this off brings Blizzard's frames back after a /reload." }
    T:Gap(4)
    local open = T:Buttons({ { "Open the frame editor", 220, function()
        if ns.UFEditor then ns.UFEditor.Open("frames") end
    end, "Click any part of a frame to change it, and drag parts and frames to move them. /ntk frames opens it too." } })
    open:SetHeight(26)
    T:Gap(4)

    T:Header("Quick styles")
    local styles = {}
    for _, p in ipairs({ { "modern", "Modern" }, { "minimal", "Minimal" }, { "classic", "Classic" } }) do
        styles[#styles + 1] = { p[2], 100, function()
            if ns.UF then ns.UF.ApplyPreset("player", p[1]); ns.UF.ApplyPreset("target", p[1]) end
        end, "Applies to both frames. Their positions are kept." }
    end
    styles[#styles + 1] = { "Reset both frames", 140, function()
        if ns.UF then ns.UF.Reset("player"); ns.UF.Reset("target") end
    end, "Back to the defaults, position included." }
    T:Buttons(styles)

    T:Header("Good to know")
    T:Note("Move a frame any time out of combat with |cffffd200Alt + drag|r. In the editor, drag a frame to move it " ..
        "and use the mouse wheel or the corner grip to resize it.")
    T:Note("The frames are Blizzard-secure: click to target, right-click for the unit menu. They can only be moved " ..
        "or edited out of combat.")
    T:Note("Health and power numbers are formatted by the game itself, so they keep working in combat even though " ..
        "WoW Forever hides those values from addons.")
    T:Note("The DoT marker, kill skull and range mark are on the Nameplates tab, under Your target and focus.")
    Finish(page, T.y)
end

---------------------------------------------------------------------------
-- Nameplates (and your target's extras, which sit on its nameplate)
---------------------------------------------------------------------------

do
    local page = pages.nameplates
    local function np() return ns.db.nameplates end
    local function deb() return ns.db.nameplates.debuffs end
    local function buf() return ns.db.nameplates.buffs end
    local function tot() return ns.db.nameplates.totems end
    local function ply() return ns.db.nameplates.players end
    local function dots() return ns.db.targetinfo.dots end
    local function rng() return ns.db.targetinfo.range end
    local function debOn() return deb().enabled end
    local function markersOn() return np().execute.enabled or np().interrupt.enabled end
    local function dotsOn() return dots().enabled end
    local function rngOn() return rng().enabled end
    local function totOn() return tot().enabled end

    local function sty() return ns.db.nameplates.style end
    local T = Column(page, 16, -6, 610)
    T:Note("Nate's Toolkit's own plate look, and extras on enemy plates (turn nameplates on with V). The extras " ..
        "also work alongside other nameplate addons.")
    T:Header("Look")
    T:Check{ label = "Use Nate's Toolkit nameplates", t = sty, key = "enabled",
        tip = "A flat bar with the name above, level and health % inside, a border on your target and focus and a cast " ..
            "bar. Off: the game (or your nameplate addon) draws the plates." }
    local function lvl() return ns.db.nameplates.style.level end
    T:Check{ label = "Show the level", t = lvl, key = "enabled", indent = 20,
        enabledIf = function() return sty().enabled end,
        tip = "The unit's level, inside the left end of the bar. Its size and place are in the nameplate editor." }
    T:Check{ label = "Colour it by difficulty", t = lvl, key = "color", on = "difficulty", off = "white", indent = 40,
        enabledIf = function() return sty().enabled and lvl().enabled end,
        tip = "Compared with your level: grey far below you, green lower, yellow about the same, orange 3 or 4 " ..
            "above, red 5 or more above and for bosses (??). Off: white. In combat, a plate that first appears " ..
            "during the fight may have a white level until the fight is over." }
    T:Check{ label = "Give way to another nameplate addon while it's loaded", t = sty, key = "giveWay", indent = 20,
        enabledIf = function() return sty().enabled end,
        tip = "While EUI Nameplates, Plater or another nameplate addon is loaded, it draws the plates and only the " ..
            "extras below are added." }
    local lookNote = T:Note("", 2)
    Register(page, { Refresh = function()
        local PS = ns.PlateStyle
        local other = PS and PS.OtherPlateAddon()
        if not other then lookNote:SetText("")
        elseif PS.GivingWayTo() then
            lookNote:SetText("|cffffd200" .. other .. " is loaded|r and draws your plates. Turn it off to use the look " ..
                "set up in the editor.")
        else
            lookNote:SetText("|cffffd200" .. other .. " is loaded too.|r Two addons drawing the same plates fight over them.")
        end
    end })
    local editPlates = T:Buttons({ { "Open the nameplate editor", 220, function()
        if ns.PlateEditor then ns.PlateEditor.Open("nameplates") end
    end, "Sample plates you click to edit: the bar, name, level, health text, cast bar and target border. " ..
        "/ntk plates opens it too." } })
    editPlates:SetHeight(26)
    T:Gap(4)

    local L, R = Column(page, 16, T.y, 310), Column(page, 340, T.y, 290)

    L:Header("Your debuffs")
    L:Check{ label = "Show your debuffs with timers", t = deb, key = "enabled" }
    L:Radio{ label = "All of them", t = deb, key = "mode", value = "mine", indent = 16, enabledIf = debOn }
    L:Radio{ label = "Only your class's key debuffs", t = deb, key = "mode", value = "class", indent = 16, enabledIf = debOn }
    local keyList = L:Note("", 2, 36)
    Register(page, { Refresh = function()
        local _, class = UnitClass("player")
        keyList:SetText(table.concat(ns.PLATE_DEBUFFS[class] or {}, ", "))
    end })
    L:Slider{ label = "Icon size", t = deb, key = "size", min = 12, max = 36, step = 1, fmt = Px, enabledIf = debOn }
    L:Slider{ label = "How many", t = deb, key = "max", min = 1, max = 12, step = 1, enabledIf = debOn }

    L:Header("Buffs you can dispel")
    L:Check{ label = "Show buffs you can dispel or purge", t = buf, key = "enabled",
        tip = "Magic buffs and enrages, with a blue edge, above the right end of the plate." }
    L:Check{ label = "Only on your target and focus", t = buf, key = "targetOnly", indent = 20,
        enabledIf = function() return buf().enabled end }

    local function fbuf() return ns.db.nameplates.friendBuffs end
    local function fbufOn() return fbuf().enabled end
    L:Header("Buffs on friendly plates")
    L:Check{ label = "Show buffs on friendly players and NPCs", t = fbuf, key = "enabled",
        tip = "With timers, above the left end of the plate (above the name on a friendly NPC). Friendly plates " ..
            "show while the game's friendly nameplates are on (Shift+V)." }
    L:Radio{ label = "All of them", t = fbuf, key = "mode", value = "all", indent = 16, enabledIf = fbufOn }
    L:Radio{ label = "Only the ones you cast", t = fbuf, key = "mode", value = "mine", indent = 16, enabledIf = fbufOn }
    L:Slider{ label = "Icon size", t = fbuf, key = "size", min = 12, max = 36, step = 1, fmt = Px, enabledIf = fbufOn }
    L:Slider{ label = "How many", t = fbuf, key = "max", min = 1, max = 12, step = 1, enabledIf = fbufOn }

    L:Header("Players")
    L:Check{ label = "Title under their plate", t = ply, key = "title",
        tip = "Friendly players have their own title and guild settings, under Friendly players in the nameplate editor." }
    L:Check{ label = "Guild under their plate", t = ply, key = "guild",
        tip = "Friendly players have their own title and guild settings, under Friendly players in the nameplate editor." }

    local function tgt() return ns.db.nameplates.targettarget end
    L:Header("Who they're targeting")
    L:Check{ label = "Show who an enemy is targeting", t = tgt, key = "enabled",
        tip = "\194\187 Name under the plate, in class colours for players, or a red \194\187 YOU when it's you." }
    L:Check{ label = "Only on your target and focus", t = tgt, key = "targetOnly", indent = 20,
        enabledIf = function() return tgt().enabled end }

    L:Header("SipCheck")
    -- SipCheck's own settings (on/off, margin, ...) live in SipCheck's options; here where its advice goes and how
    -- it reads on the plate
    local function sip() return ns.db.nameplates.sipcheck end
    local function sipOn() return ns.Nameplates.SipMode() == "plate" end
    local function sipChanged() Changed(true); ns.Nameplates.SipSettingsChanged() end
    L:Choice{ label = "Your target's mana advice", t = sip, key = "mode", step = 96, onChange = sipChanged,
        choices = { { "Under plate", "plate" }, { "Own box", "box" }, { "Hidden", "hide" } } }
    L:Note("Needs the SipCheck addon. Own box: SipCheck's box beside the target frame (also when the target has no " ..
        "plate on screen). Hidden: shown nowhere; SipCheck still learns. Your focus only has it under its plate, " ..
        "with SipCheck 2.4 or later.")
    L:Note("How it reads (a water bottle or green tick, the word, and the cost after it) is set in SipCheck's " ..
        "options, for everywhere it shows.", nil, 0)
    L:Slider{ label = "Icon size", t = sip, key = "iconSize", min = 10, max = 32, step = 1, fmt = Px,
        onChange = sipChanged, enabledIf = function() return sipOn() and ns.SipStyle() == "icon" end }
    local sipOptions = L:Buttons({
        { "SipCheck options", 130, function()
            if type(SipCheck) == "table" and type(SipCheck.OpenOptions) == "function" then pcall(SipCheck.OpenOptions) end
        end, "Turn SipCheck on or off, its safety margin, how its advice reads, and its own box." } }, 4)
    L:Slider{ label = "Move left / right", t = sip, key = "offsetX", min = -150, max = 150, step = 1, fmt = Px,
        enabledIf = sipOn }
    L:Slider{ label = "Move up / down", t = sip, key = "offsetY", min = -100, max = 100, step = 1, fmt = Px,
        enabledIf = sipOn }
    Register(page, { Refresh = function()
        local has = type(SipCheck) == "table" and type(SipCheck.OpenOptions) == "function"
        if has then sipOptions:Enable() else sipOptions:Disable() end
    end })

    R:Header("Markers beside the plate")
    R:Check{ label = "Execute range (red skull)", t = function() return np().execute end, key = "enabled",
        tip = "Beside enemies at or below the execute threshold (Alert Style tab). Only if you know Execute or Hammer of Wrath." }
    R:Check{ label = "Interruptible casts (cast icon)", t = function() return np().interrupt end, key = "enabled",
        tip = "Beside enemies casting something you can interrupt. Only if your class has an interrupt." }
    R:Slider{ label = "Marker size", t = function() return np().badges end, key = "size", min = 10, max = 36, step = 1,
        fmt = Px, enabledIf = markersOn }

    R:Header("Your target and focus")
    R:Check{ label = "Your focus gets what your target gets", t = function() return np().focus end, key = "enabled",
        tip = "On its nameplate: a border in its own colour, the settings below, the extras that only show on your " ..
            "target, and SipCheck's advice. The nameplate editor has the colour and size. Your totems stay with " ..
            "your target." }
    R:Check{ label = "Combo points under the plate", t = function() return np().combo end, key = "enabled",
        tip = "Rogues and druids." }
    R:Check{ label = "Damage your DoTs will still do", t = dots, key = "enabled",
        tip = "A highlighted stretch at the end of the health bar. If it reaches the left end, your DoTs will kill " ..
            "the target. Shows on Nate's Toolkit's target frame, and on the nameplate with the option below. " ..
            "/ntk dots shows what's tracked." }
    R:Check{ label = "On the nameplate too", t = dots, key = "plate", indent = 20, enabledIf = dotsOn }
    R:Check{ label = "Skull when they will kill it", t = dots, key = "skull", indent = 20, enabledIf = dotsOn,
        tip = "In the middle of the plate's health bar, and on the target frame's portrait." }
    R:Check{ label = "Range mark (red X when out of range)", t = rng, key = "enabled",
        tip = "Measured with your class's main attack (Lightning Bolt for shamans). /ntk dots shows which spell." }
    R:Check{ label = "Green check when in range", t = rng, key = "showIn", indent = 20, enabledIf = rngOn }
    R:Radio{ label = "Beside the nameplate", t = rng, key = "where", value = "plate", indent = 20, enabledIf = rngOn,
        tip = "Beside the target frame while the target has no nameplate on screen. Your focus only has one here." }
    R:Radio{ label = "Beside the target frame", t = rng, key = "where", value = "frame", indent = 20, enabledIf = rngOn }

    R:Header("Totem timers (shaman)")
    R:Check{ label = "Show your totems", t = tot, key = "enabled" }
    R:Radio{ label = "In a movable bar", t = tot, key = "where", value = "frame", indent = 16, enabledIf = totOn }
    R:Radio{ label = "Above your target's nameplate", t = tot, key = "where", value = "plate", indent = 16, enabledIf = totOn }
    R:Check{ label = "Time left on each totem", t = tot, key = "timer", indent = 20, enabledIf = totOn }
    R:Check{ label = "Right-click a totem to cancel it", t = tot, key = "click", indent = 20,
        enabledIf = function() return tot().enabled and tot().where == "frame" end,
        tip = "In the movable bar, while positions are locked. The bar above your target's nameplate only shows " ..
            "timers, because the game doesn't let addons move clickable buttons during a fight." }
    R:Slider{ label = "Totem size", t = tot, key = "size", min = 16, max = 48, step = 1, fmt = Px, enabledIf = totOn }

    local B = Column(page, 16, Below(L, R) - 4, 610)
    B:Header("Position on the plate")
    local y = B.y
    Slider(page, 20, y - 2, { label = "Horizontal offset", t = np, key = "offsetX", min = -60, max = 60, step = 1, fmt = Px })
    Slider(page, 344, y - 2, { label = "Vertical offset", t = np, key = "offsetY", min = -40, max = 60, step = 1, fmt = Px })
    B.y = y - SLIDER_ROW
    B:Note("Debuffs, execute range and interruptible casts are drawn by the game from data it hides from addons, so " ..
        "they keep working in combat.")
    LockCheck(B)
    Finish(page, B.y)
end

---------------------------------------------------------------------------
-- Tooltips (the editor has every setting; the common ones are here too)
---------------------------------------------------------------------------

do
    local page = pages.tooltips
    local function tt() return ns.db.tooltip end
    local function on() return ns.db.tooltip.enabled end
    local function sip() return ns.db.tooltip.lines.sipcheck end

    local T = Column(page, 16, -6, 610)
    T:Note("The game tooltip your way: its look, where it shows, health and power bars, and the lines on units in " ..
        "the order you choose, including SipCheck's mana advice on mobs. Item level and ID on items.")
    T:Check{ label = "Use Nate's Toolkit tooltips", t = tt, key = "enabled",
        tip = "Off: the game's tooltips (or another tooltip addon's) are left alone." }
    T:Gap(4)
    local open = T:Buttons({ { "Open the tooltip editor", 220, function()
        if ns.TooltipEditor then ns.TooltipEditor.Open("tooltips") end
    end, "A sample tooltip you click to edit: lines, border, bars. Drag lines to reorder them. /ntk tips opens it too." } })
    open:SetHeight(26)
    T:Gap(4)

    local L, R = Column(page, 16, T.y, 310), Column(page, 340, T.y, 290)
    L:Header("Parts")
    L:Check{ label = "Look: background, border, font", t = tt, key = "skin", enabledIf = on }
    L:Check{ label = "Position", t = tt, key = "anchor", enabledIf = on }
    L:Check{ label = "Unit tooltips laid out as your line list", t = tt, key = "layout", enabledIf = on,
        tip = "Off: the game keeps its own lines and only the lines it doesn't have are added (reaction, target, " ..
            "targeted by, SipCheck, NPC ID)." }
    L:Check{ label = "Health and power bars", t = tt, key = "bars", enabledIf = on }
    L:Check{ label = "Item level, ID and icon", t = tt, key = "items", enabledIf = on }
    L:Check{ label = "Give way to another tooltip addon", t = tt, key = "giveWay", enabledIf = on,
        tip = "While another tooltip addon is loaded, it keeps the look, position, layout and bars, and only " ..
            "Nate's Toolkit's own lines are added. Turn that addon off and the parts above are used again." }
    local other = L:Note("", 3)
    Register(page, { Refresh = function()
        local name = ns.Tooltip.OtherTooltipAddon()
        if not name then other:SetText("")
        elseif ns.Tooltip.GivingWayTo() then
            other:SetText("|cffffd200" .. name .. " is loaded|r, so only Nate's Toolkit's lines are added. Turn it off " ..
                "to use the parts above.")
        else
            other:SetText("|cffffd200" .. name .. " is loaded too.|r Two addons styling the same tooltip fight over it.")
        end
    end })

    L:Header("SipCheck")
    L:Check{ label = "Mana cost and Drink / OK on mobs", t = sip, key = "enabled", enabledIf = on,
        tip = "Needs the SipCheck addon: its estimate of the mana a mob costs you, out of combat. With SipCheck 2.3 " ..
            "and older only on your target." }

    R:Header("Position")
    R:Choice{ label = "Units in the world", t = tt, key = "anchorWorld", step = 92, enabledIf = on,
        choices = { { "Game's spot", "default" }, { "Cursor", "cursor" }, { "Fixed", "fixed" } } }
    R:Choice{ label = "Everything else", t = tt, key = "anchorFrames", step = 92, enabledIf = on,
        choices = { { "Game's spot", "default" }, { "Cursor", "cursor" }, { "Fixed", "fixed" } } }
    R:Note("Move the fixed spot in the editor (Position).")

    R:Header("In combat")
    R:Check{ label = "Hide units in the world", t = tt, key = "hideWorld", enabledIf = on }
    R:Check{ label = "Hide unit frame tooltips", t = tt, key = "hideFrames", enabledIf = on }
    R:Check{ label = "Hide all other tooltips", t = tt, key = "hideOther", enabledIf = on }
    R:Check{ label = "Hold Shift to see them anyway", t = tt, key = "shiftShows", indent = 20, enabledIf = function()
        local c = ns.db.tooltip
        return c.enabled and (c.hideWorld or c.hideFrames or c.hideOther)
    end }

    local B = Column(page, 16, Below(L, R) - 8, 610)
    B:Buttons({
        { "Restore defaults", 130, function()
            ns.Tooltip.RestoreDefaults()
            RefreshPage("tooltips")
        end, "Resets every tooltip setting, the line order included." },
    })
    Finish(page, B.y)
end

---------------------------------------------------------------------------
-- Attack indicator
---------------------------------------------------------------------------

do
    local page = pages.attack
    local function atk() return ns.Attack.db end
    local function on() return ns.Attack.db.enabled end
    local function Apply() ns.Attack.Apply(); RefreshPage("attack") end

    local T = Column(page, 16, -6, 610)
    T:Note("A sword that stays silver while idle and turns red while you auto-attack (melee, Auto Shot or wand).")
    T:Check{ label = "Show the attack indicator", t = atk, key = "enabled", onChange = Apply }

    T:Header("Sword")
    local TILE_W, TILE_H, GAP = 76, 84, 6
    for i, style in ipairs(ns.STYLES) do
        local tile = CreateFrame("Button", nil, page)
        tile:SetSize(TILE_W, TILE_H)
        tile:SetPoint("TOPLEFT", T.x + (i - 1) * (TILE_W + GAP), T.y - 2)
        Th.Fill(tile, Th.C.panel)
        local edges = Th.Border(tile, Th.C.edge)
        local sel = tile:CreateTexture(nil, "BORDER")
        sel:SetAllPoints()
        sel:SetColorTexture(Th.C.select[1], Th.C.select[2], Th.C.select[3], 0.6)
        local hl = tile:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        local preview = ns.CreateSword(tile)
        preview:SetStyle(style.key)
        preview:SetSize(44)
        preview.frame:SetPoint("TOP", 0, -9)
        local label = Th.Text(tile, 12, Th.C.text, "ARTWORK")
        label:SetJustifyH("CENTER")
        label:SetPoint("BOTTOM", 0, 6)
        label:SetWidth(TILE_W - 4)
        label:SetText(style.name)
        tile:SetScript("OnClick", function() atk().style = style.key; Apply() end)
        tile:SetScript("OnEnter", function(self)
            preview:SetAttacking(true)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(style.name)
            GameTooltip:AddLine("Click to use this sword", 1, 1, 1)
            GameTooltip:Show()
        end)
        tile:SetScript("OnLeave", function(self) GameTooltip:Hide(); self:Refresh() end)
        function tile:Refresh()
            local picked = atk().style == style.key
            sel:SetShown(picked)
            Th.SetBorderColor(edges, picked and Th.C.accent or Th.C.edge)
            preview:SetAttacking(picked)
            self:SetAlpha(on() and 1 or 0.5)
        end
        Register(page, tile)
    end
    T.y = T.y - TILE_H - 8

    local L, R = Column(page, 16, T.y, 310), Column(page, 340, T.y, 290)
    L:Header("Behavior")
    L:Check{ label = "Pulse the red glow while attacking", t = atk, key = "pulse", onChange = Apply, enabledIf = on }
    L:Check{ label = "Count Auto Shot and wand Shoot", t = atk, key = "includeRanged", onChange = Apply, enabledIf = on }
    L:Check{ label = "Sound when you start attacking", t = atk, key = "sound", onChange = Apply, enabledIf = on }
    L:Slider{ label = "Size", t = atk, key = "size", min = 24, max = 160, step = 2, fmt = Px, onChange = Apply, enabledIf = on }
    L:Slider{ label = "Idle opacity", t = atk, key = "idleAlpha", min = 0.1, max = 1, step = 0.05, fmt = Pct,
        onChange = Apply, enabledIf = on }

    R:Header("When")
    R:Radio{ label = "Always (silver while idle)", t = atk, key = "visibility", value = "always", onChange = Apply, enabledIf = on }
    R:Radio{ label = "Only in combat", t = atk, key = "visibility", value = "combat", onChange = Apply, enabledIf = on }
    R:Radio{ label = "Only while attacking", t = atk, key = "visibility", value = "attacking", onChange = Apply, enabledIf = on }

    local B = Column(page, 16, Below(L, R) - 8, 610)
    B:Buttons({
        { "Preview", 110, function() ns.Attack.StartTest(5) end, "Shows the sword attacking for 5 seconds (/aa test)." },
        { "Restore defaults", 130, function()
            ns.Attack.RestoreDefaults()
            RefreshPage("attack")
        end, "Resets this tab. The sword's position is kept." },
    })
    LockCheck(B)
    B:Note("/aa opens this tab.")
    Finish(page, B.y)
end

---------------------------------------------------------------------------
-- Scrolling combat text
---------------------------------------------------------------------------

do
    local page = pages.combattext
    local function ct() return ns.db.combattext end
    local function on() return ns.db.combattext.enabled end

    local T = Column(page, 16, -6, 610)
    T:Note("Damage, heals and messages that scroll past in three areas: what happens to you, what happens to your " ..
        "target, and status messages. Drag each one where you like.")
    T:Check{ label = "Show scrolling combat text", t = ct, key = "enabled" }
    LockCheck(T, on) -- its boxes only show while it's on
    T:Buttons({
        { "Preview", 110, function() ns.CombatText.ShowTest(6) end,
            "Scrolls sample texts through the areas that are on, for 6 seconds (/ntk sct test)." },
        { "Restore defaults", 130, function()
            ns.CombatText.RestoreDefaults()
            RefreshPage("combattext")
        end, "Resets this tab. The on / off switch and the positions are kept." },
    })

    -- One area: its switch, what it shows, then how it scrolls.
    local function Area(col, key, title, checks)
        local function area() return ns.db.combattext.areas[key] end
        local function areaOn() return on() and area().enabled end
        col:Header(title)
        col:Check{ label = "Show this area", t = area, key = "enabled", enabledIf = on }
        for _, c in ipairs(checks) do
            col:Check{ label = c[2], t = area, key = c[1], indent = 20, enabledIf = areaOn, tip = c[3] }
        end
        col:Choice{ label = "Scroll", t = area, key = "grow", enabledIf = areaOn,
            choices = { { "Up", "UP" }, { "Down", "DOWN" } } }
        col:Choice{ label = "Line up", t = area, key = "align", enabledIf = areaOn,
            choices = { { "Left", "LEFT" }, { "Center", "CENTER" }, { "Right", "RIGHT" } } }
        col:Slider{ label = "Text size", t = area, key = "size", min = 10, max = 40, step = 1, fmt = Px, enabledIf = areaOn }
        col:Slider{ label = "Scroll distance", t = area, key = "distance", min = 60, max = 400, step = 10, fmt = Px,
            enabledIf = areaOn }
        col:Slider{ label = "Time on screen", t = area, key = "time", min = 1, max = 5, step = 0.25,
            fmt = function(v) return string.format("%.2f s", v) end, enabledIf = areaOn,
            tip = "Lower is faster. When many texts arrive at once they speed up by themselves." }
    end

    local L, R = Column(page, 16, T.y - 4, 310), Column(page, 340, T.y - 4, 290)
    Area(L, "incoming", "Incoming (you)", {
        { "damage", "Damage" },
        { "heals", "Heals" },
        { "misses", "Dodges, parries, misses" },
    })
    Area(R, "outgoing", "Outgoing (your target)", {
        { "damage", "Damage" },
        { "heals", "Heals on a friendly target" },
        { "misses", "Dodges, parries, misses" },
        { "groups", "Also in a group (everyone's hits)",
            "The game doesn't tell addons who hit your target, so in a group this shows the whole group's hits on it. " ..
            "Untick to leave this area out while you're in a group." },
    })

    local y = Below(L, R) - 6
    L, R = Column(page, 16, y, 310), Column(page, 340, y, 290)
    Area(L, "status", "Status", {
        { "buffs", "Buffs gained and lost" },
        { "debuffs", "Debuffs gained and lost" },
        { "combat", "Entering and leaving combat" },
        { "xp", "Experience" },
        { "loot", "Items you loot" },
    })

    R:Header("Text")
    R:Choice{ label = "Font", t = ct, key = "font", step = 70, enabledIf = on,
        choices = { { "General", "default" }, { "Friz", "friz" }, { "Arial", "arial" }, { "Skurri", "skurri" } } }
    R:Check{ label = "Colour damage by school", t = ct, key = "schools", enabledIf = on,
        tip = "Fire orange, frost blue, nature green, shadow purple, arcane pink, holy pale yellow. Off: every spell " ..
            "is yellow. Physical damage is red on you and white on your target." }
    R:Check{ label = "Short numbers (1.2K)", t = ct, key = "short", enabledIf = on }
    R:Slider{ label = "Size of critical hits", t = ct, key = "critScale", min = 1, max = 2.5, step = 0.1, fmt = Pct,
        enabledIf = on }

    R:Header("The game's own numbers")
    local gameNumbers = setmetatable({}, {
        __index = function() return ns.CombatText.GameNumbers() end,
        __newindex = function(_, _, v) ns.CombatText.SetGameNumbers(v) end,
    })
    R:Check{ label = "Show them over enemies too", t = function() return gameNumbers end, key = "shown",
        onChange = function() end,
        enabledIf = function() return ns.CombatText.GameNumbers() ~= nil and not ns.InCombat() end,
        tip = "The game's own damage and healing numbers, which are a game setting. Untick it if you see every hit twice." }
    R:Note("The unit frames float numbers on your portrait too. Turn those off in the unit frame editor if it's too much.")

    local B = Column(page, 16, Below(L, R) - 8, 610)
    B:Note("WoW Forever hides the amounts from addons: they can be shown, but not added up, compared or filtered by " ..
        "size. It also doesn't say who hit your target, so outgoing shows every hit on it.")
    Finish(page, B.y)
end

---------------------------------------------------------------------------
-- Bags
---------------------------------------------------------------------------

do
    local page = pages.bags
    local function bags() return ns.db.bags end
    local function on() return ns.db.bags.enabled end

    local T = Column(page, 16, -6, 610)
    T:Note("All your bags in one window, sorted into groups you can pin where you like: drag a group's name. " ..
        "Replaces the game's bags; the bank window stays the game's own.")
    T:Check{ label = "Use Nate's Toolkit bags", t = bags, key = "enabled",
        tip = "Off: the game's own bags (or your bag addon's) come back." }
    T:Check{ label = "Give way to another bag addon while it's loaded", t = bags, key = "giveWay", indent = 20,
        enabledIf = on, tip = "While Baganator, Bagnon or another bag addon is loaded, it keeps the bags." }
    local away = T:Note("", 1)
    Register(page, { Refresh = function()
        local other = ns.Bags.OtherBagAddon()
        away:SetText(not other and "" or ns.Bags.GivingWayTo()
            and "|cffffd200" .. other .. " is loaded|r and shows your bags. Turn it off to use this window."
            or "|cffffd200" .. other .. " is loaded too.|r Two addons replacing the bags fight over them.")
    end })
    T:Buttons({
        { "Open the bags", 130, function()
            if ns.Bags.Active() then ns.BagWindow.Open() else ns.Print("Nate's Toolkit's bags are off.") end
        end, "The same as the B key (/ntk bags)." },
        { "Unpin all groups", 130, function() ns.BagWindow.ResetLayout() end, "Every group goes back to its own place." },
        { "Restore defaults", 130, function()
            ns.Bags.RestoreDefaults()
            RefreshPage("bags")
        end, "Resets this tab. The on / off switch, your groups, what's in them and the pins are kept." },
    })

    local L, R = Column(page, 16, T.y - 4, 310), Column(page, 340, T.y - 4, 290)
    L:Header("Window")
    L:Slider{ label = "Items per row", t = bags, key = "columns", min = ns.BagWindow.MIN_COLUMNS,
        max = ns.BagWindow.MAX_COLUMNS, step = 1, enabledIf = on, tip = "Or drag the side of the window." }
    L:Slider{ label = "Item size", t = bags, key = "size", min = 28, max = 52, step = 1, fmt = Px, enabledIf = on }
    L:Slider{ label = "Spacing", t = bags, key = "spacing", min = 2, max = 10, step = 1, fmt = Px, enabledIf = on }
    L:Slider{ label = "Scale", t = bags, key = "scale", min = 0.6, max = 1.5, step = 0.05, fmt = Pct, enabledIf = on }
    L:Check{ label = "Bag bar", t = bags, key = "bagBar", enabledIf = on,
        tip = "One icon per bag. Hover one to see its items; click it to empty it into the others." }
    L:Check{ label = "Show every free slot", t = bags, key = "empty", on = "all", off = "stack", enabledIf = on,
        tip = "Off: one tile with the number of free slots, and one for each special bag." }

    R:Header("Items")
    R:Check{ label = "Quality colours", t = bags, key = "quality", enabledIf = on }
    R:Check{ label = "Item level on equipment", t = bags, key = "ilvl", enabledIf = on }
    R:Check{ label = "Grey out what you can't use", t = bags, key = "unusable", enabledIf = on,
        tip = "Items for another class or a higher level, and weapons, armour or recipes you haven't the skill for or already know." }
    R:Check{ label = "Pawn's arrow on upgrades", t = bags, key = "pawn", enabledIf = on,
        tip = "Needs the Pawn addon, which works out what's an upgrade for you." }
    R:Check{ label = "Glow on new items", t = bags, key = "new", enabledIf = on }
    R:Check{ label = "Sell junk when a vendor opens", t = bags, key = "autoSell", enabledIf = on,
        tip = "Only grey items, and not the ones you moved to another group. Off: a button in the window sells them." }

    R:Header("Sort the groups by")
    for _, s in ipairs(ns.Bags.SORTS) do
        R:Radio{ label = s[2], t = bags, key = "sort", value = s[1], enabledIf = on }
    end
    R:Check{ label = "The other way round", t = bags, key = "reverse", enabledIf = on }

    R:Header("Which bag it's in")
    R:Choice{ label = "Colour every item by its bag", t = bags, key = "byBag", step = 92, enabledIf = on,
        choices = { { "Off", "off" }, { "Background", "fill" }, { "Outline", "outline" } } }

    local B = Column(page, 16, Below(L, R) - 8, 610)
    B:Header("Good to know")
    B:Note("Right-click a group's name to unpin, fold, rename or delete it. Drop an item on a group's name to move it " ..
        "there, or on the Groups button to choose from a list.")
    B:Note("Emptying a bag moves its items one by one into the free slots of the others, and tells you if there isn't " ..
        "enough room. It works out of combat.")
    Finish(page, B.y)
end

---------------------------------------------------------------------------
-- Registration and opening
---------------------------------------------------------------------------

if Settings and Settings.RegisterCanvasLayoutCategory then
    local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)
    ns.settingsCategory = category
elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
end

function ns.OpenOptions(tab)
    if tab and pages[tab] then currentTab = tab end
    if panel:IsShown() then SelectTab(currentTab) end
    local category = ns.settingsCategory
    if category and Settings and Settings.OpenToCategory then
        local id = (category.GetID and category:GetID()) or category.ID
        Settings.OpenToCategory(id)
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel)
    end
end

-- An editor opened from a tab hands you back to that tab when it closes. A frame later, so closing the editor
-- with Esc doesn't close the options again in the same key press; never in combat.
function ns.ReturnToOptions(tab)
    if not tab or not pages[tab] or ns.InCombat() then return end
    C_Timer.After(0, function()
        -- not while the UI is hidden (Alt+Z, a cinematic): hiding UIParent also closes the editor
        if not ns.InCombat() and UIParent:IsShown() then ns.OpenOptions(tab) end
    end)
end

-- Controls that can't be used in combat (the unit frame size) grey out as a fight starts and come back after it.
ns.On("PLAYER_REGEN_DISABLED", function() ns.RefreshOptions() end)
ns.On("PLAYER_REGEN_ENABLED", function() ns.RefreshOptions() end)

function NatesToolkit_OnAddonCompartmentClick()
    ns.OpenOptions()
end

function NatesToolkit_OnAddonCompartmentEnter(_, owner)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:AddLine("|cff40c0ffNate's|r |cffffd200Toolkit|r")
    GameTooltip:AddLine("Click to open the options", 1, 1, 1)
    GameTooltip:Show()
end

function NatesToolkit_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end
