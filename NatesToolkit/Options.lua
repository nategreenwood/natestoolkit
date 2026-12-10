-- Nate's Toolkit options: one panel under Options > AddOns with a tab per feature, the addon-compartment entry,
-- and ns.OpenOptions(tab).
--
-- Each tab is built from columns that stack their controls top to bottom with even spacing (Column below),
-- inside a scroll frame so nothing is cut off at any UI scale. An option that only matters while another one is
-- on (enabledIf) is greyed out while that one is off. Every setting lives on exactly one tab.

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
        o.t()[o.key] = self:GetChecked() and true or false
        if o.onChange then o.onChange() else Changed(true) end
        RefreshPage(page.key) -- options that depend on this one
    end)
    function cb:Refresh()
        self:SetChecked(o.t()[o.key] and true or false)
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
    if o.tip then Tooltip(s, o.label, o.tip) end

    local function Snap(v) return math.floor(v / o.step + 0.5) * o.step end
    s:SetScript("OnValueChanged", function(_, v)
        v = Snap(v)
        valueText:SetText(fmt(v))
        if not holder.updating and o.t()[o.key] ~= v then
            o.t()[o.key] = v
            if o.onChange then o.onChange() else Changed() end
        end
    end)
    s:SetScript("OnMouseWheel", function(self, delta)
        if not holder.active then return end
        self:SetValue(math.max(o.min, math.min(o.max, self:GetValue() + delta * o.step)))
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
        Text(self.page, "GameFontHighlight", x, self.y - 4, o.label)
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

-- A labelled text box. Saved on Enter or when it loses focus; Escape puts the saved text back.
function Col:Input(o)
    local x = self.x + 4 + (o.indent or 0)
    local label
    if o.label then
        label = Text(self.page, "GameFontHighlight", x, self.y - 4, o.label)
        self.y = self.y - 20
    end
    local box = Th.Input(self.page, o.width or (self.w - 30 - (o.indent or 0)), 22)
    box:SetPoint("TOPLEFT", x, self.y - 2)
    box:SetMaxLetters(o.max or 120)
    if o.tip then Tooltip(box, o.label or "", o.tip) end
    local function Save(b)
        local v = b:GetText() or ""
        if o.t()[o.key] == v then return end
        o.t()[o.key] = v
        if o.onChange then o.onChange() else Changed(true) end
    end
    box:SetScript("OnEnterPressed", function(b) Save(b); b:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(b) b:SetText(o.t()[o.key] or ""); b:ClearFocus() end)
    box:SetScript("OnEditFocusLost", Save)
    function box:Refresh()
        if not self:HasFocus() then self:SetText(o.t()[o.key] or "") end
        local on = Active(o)
        if self.SetEnabled then pcall(self.SetEnabled, self, on) end
        local c = on and Th.C.text or Th.C.off
        self:SetTextColor(c[1], c[2], c[3])
        if label then label:SetTextColor(c[1], c[2], c[3]) end
    end
    self.y = self.y - 28
    self.used = true
    return Register(self.page, box)
end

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

local TAB_LIST = {
    { key = "general",    label = "General",        width = 66,  scroll = true },
    { key = "alerts",     label = "Alerts",         width = 56 },
    { key = "reminders",  label = "Buff Reminders", width = 104, scroll = true },
    { key = "frames",     label = "Unit Frames",    width = 86,  scroll = true },
    { key = "nameplates", label = "Nameplates",     width = 84,  scroll = true },
    { key = "tooltips",   label = "Tooltips",       width = 66,  scroll = true },
    { key = "attack",     label = "Attack",         width = 58,  scroll = true },
    { key = "about",      label = "About",          width = 54,  scroll = true },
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

local tx = 16
for _, t in ipairs(TAB_LIST) do
    tabs[t.key] = Th.Tab(panel, t.width + 2, 24, t.label, function() SelectTab(t.key) end)
    tabs[t.key]:SetPoint("TOPLEFT", tx, -40)
    tx = tx + t.width + 2 + 3
    pages[t.key] = NewPage(t)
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

---------------------------------------------------------------------------
-- General: positions, how alerts look, sound, overlay art, button glow, execute range
---------------------------------------------------------------------------

do
    local page = pages.general
    local function gen() return ns.db.general end
    local function artOn() return ns.db.general.art end
    local L, R = Column(page, 16, -6, 310), Column(page, 340, -6, 290)

    L:Header("Look")
    L:Choice{ label = "Unit frames, tooltips, alerts and totems", t = gen, key = "look", step = 96,
        choices = { { "Modern", "modern" }, { "Classic", "classic" } },
        onChange = function() Th.ApplyLook(ns.db.general.look) end }
    L:Note("Modern: flat bars and thin black borders. Classic: Blizzard-style bars, the golden proc ring and " ..
        "round portraits. Switching sets the unit frame and tooltip look; your sizes and positions are kept.")

    L:Header("Positions")
    L:Check{ label = "Lock positions", t = gen, key = "locked",
        tip = "Untick to show every Nate's Toolkit box (alerts, overlay art, buff reminders, totem bar, attack " ..
            "indicator) and drag it into place. Right-click a box to open its options. /ntk lock and /ntk unlock do the same." }
    L:Buttons({ { "Reset positions", 130, function() ns.ResetPositions() end,
        "Puts every box, the attack indicator included, back in its default place." } })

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
    function soundButton:Refresh() self:SetText("Sound: " .. ns.SoundById(ns.db.general.soundKey).label) end
    Register(page, soundButton)

    R:Header("Overlay art")
    R:Check{ label = "Show overlay art", t = gen, key = "art",
        tip = "Blizzard's spell-activation artwork around the middle of the screen, for procs that have it." }
    R:Slider{ label = "Size", t = gen, key = "artScale", min = 0.5, max = 2, step = 0.05, fmt = Pct, enabledIf = artOn }
    R:Slider{ label = "Opacity", t = gen, key = "artAlpha", min = 0.1, max = 1, step = 0.05, fmt = Pct, enabledIf = artOn }

    R:Header("Button glow")
    R:Check{ label = "Glow the button of the spell to press", t = gen, key = "glow",
        tip = "For procs, reactive and execute alerts. Buff reminders have their own switch on the Buff Reminders tab." }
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
            wipe(ns.db.general)
            ns.CopyDefaults(ns.GENERAL_DEFAULTS, ns.db.general)
            Changed(true)
            RefreshPage("general")
        end, "Resets this tab. Your alert choices and positions are kept." },
    })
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
            -- each part is greyed out while it's off for every alert of this kind (General / Buff Reminders tab)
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
        "Remind you when this buff is missing (Buff Reminders).")
    Button(page, 520, -384, 100, "List my buffs", function() ns.ListBuffs() end,
        "Prints your current buffs and their spell IDs in chat (out of combat).")
    Text(page, "GameFontDisableSmall", 16, -414,
        "Your alerts are added to your current class. Procs WoW Forever reworked are learned by name the first time you " ..
        "see them out of combat.", 620)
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
        tip = "Out of combat, or as soon as the fight ends if it dropped during it. The sound is chosen on the General tab." }
    L:Check{ label = "Glow the button that recasts it", t = rem, key = "glow", enabledIf = on,
        tip = "The glow style is chosen on the General tab." }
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
    B:Note("Red with MISSING: recast it. Yellow countdown: about to run out. To move the row, untick Lock positions " ..
        "on the General tab. /ntk status explains why a reminder isn't showing.")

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
    local function ApplyUF() if ns.UF then ns.UF.Apply() end end

    local T = Column(page, 16, -6, 610)
    T:Note("Modern player and target frames you lay out yourself: portrait, health and power bars, texts, cast bar, " ..
        "target debuffs, status icons and combo points.")
    T:Check{ label = "Use Nate's Toolkit unit frames", t = uf, key = "enabled", onChange = ApplyUF,
        tip = "Replaces the player and target frames with Nate's Toolkit's own." }
    T:Check{ label = "Hide Blizzard's player and target frames", t = uf, key = "hideBlizzard", indent = 20,
        onChange = ApplyUF, enabledIf = on, tip = "Turning this off brings Blizzard's frames back after a /reload." }
    T:Gap(4)
    local open = T:Buttons({ { "Open the frame editor", 220, function()
        if ns.UFEditor then ns.UFEditor.Open() end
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
    T:Note("The DoT marker, kill skull and range mark are on the Nameplates tab, under Your target.")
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
        tip = "A flat bar with the name above, level and health % inside, a light border on your target and a cast " ..
            "bar. Off: the game (or your nameplate addon) draws the plates." }
    T:Check{ label = "Give way to another nameplate addon while it's loaded", t = sty, key = "giveWay",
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
        if ns.PlateEditor then ns.PlateEditor.Open() end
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
    L:Check{ label = "Only on your target", t = buf, key = "targetOnly", indent = 20,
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
    L:Check{ label = "Title under their plate", t = ply, key = "title" }
    L:Check{ label = "Guild under their plate", t = ply, key = "guild" }

    local function tgt() return ns.db.nameplates.targettarget end
    L:Header("Who they're targeting")
    L:Check{ label = "Show who an enemy is targeting", t = tgt, key = "enabled",
        tip = "\194\187 Name under the plate, in class colours for players, or a red \194\187 YOU when it's you." }
    L:Check{ label = "Only on your target", t = tgt, key = "targetOnly", indent = 20,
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
        "plate on screen). Hidden: shown nowhere; SipCheck still learns.")
    L:Input{ label = "Text", t = sip, key = "format", enabledIf = sipOn, onChange = sipChanged,
        tip = "Placeholders: " .. ns.SipTokenHelp() .. ". Leave it empty to show only the Drink / OK word." }
    L:Note("For example ~{cost} mana ({source}), or {cost}/{max}. Empty: just the word.", nil, 0)
    L:Check{ label = "Drink / OK word in front", t = sip, key = "words", enabledIf = sipOn, onChange = sipChanged,
        tip = "Drink or OK (the game picks which, since your mana is hidden from addons), or Learning." }
    local _, sipOptions = L:Buttons({
        { "Default text", 100, function()
            sip().format, sip().words = "~{cost} mana ({source})", true
            sipChanged(); RefreshPage("nameplates")
        end, "~{cost} mana ({source}) with the Drink / OK word." },
        { "SipCheck options", 130, function()
            if type(SipCheck) == "table" and type(SipCheck.OpenOptions) == "function" then pcall(SipCheck.OpenOptions) end
        end, "Turn SipCheck on or off, its safety margin, and its own box." } }, 4)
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
        tip = "Beside enemies at or below the execute threshold (General tab). Only if you know Execute or Hammer of Wrath." }
    R:Check{ label = "Interruptible casts (cast icon)", t = function() return np().interrupt end, key = "enabled",
        tip = "Beside enemies casting something you can interrupt. Only if your class has an interrupt." }
    R:Slider{ label = "Marker size", t = function() return np().badges end, key = "size", min = 10, max = 36, step = 1,
        fmt = Px, enabledIf = markersOn }

    R:Header("Your target")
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
        tip = "Beside the target frame while the target has no nameplate on screen." }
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
    Slider(page, 20, y - 2, { label = "Horizontal offset", t = np, key = "offsetX", min = -60, max = 60, step = 1 })
    Slider(page, 344, y - 2, { label = "Vertical offset", t = np, key = "offsetY", min = -40, max = 60, step = 1 })
    B.y = y - SLIDER_ROW
    B:Note("Debuffs, execute range and interruptible casts are drawn by the game from data it hides from addons, so " ..
        "they keep working in combat. To move the totem bar, untick Lock positions on the General tab.")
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
        if ns.TooltipEditor then ns.TooltipEditor.Open() end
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
    B:Note("To move the sword, untick Lock positions on the General tab. /aa opens this tab.")
    Finish(page, B.y)
end

---------------------------------------------------------------------------
-- About
---------------------------------------------------------------------------

do
    local page = pages.about
    local T = Column(page, 16, -6, 610)
    local function Para(text)
        local fs = Text(page, "GameFontHighlight", T.x, T.y, text, T.w)
        local h = fs:GetStringHeight()
        if type(h) ~= "number" or h < 10 then
            local _, breaks = text:gsub("\n", "")
            h = 14 * (breaks + 1)
        end
        T.y = T.y - math.ceil(h) - 10
    end

    Para("|cff40c0ffNate's Toolkit|r (formerly SpellBeacon) is a combat toolkit for Classic-style clients, built first " ..
        "for |cffffffffWoW Forever|r.")
    T:Header("What's where")
    Para(table.concat({
        "|cff40c0ffGeneral|r  positions, how alerts look, sound, overlay art, button glow, execute range",
        "|cff40c0ffAlerts|r  procs, reactive, execute alerts and buff reminders for each class; add your own",
        "|cff40c0ffBuff Reminders|r  the row of buffs to keep up",
        "|cff40c0ffUnit Frames|r  player and target frames and their editor",
        "|cff40c0ffNameplates|r  the plates' look and its editor, your debuffs, dispellable buffs, markers, totem timers",
        "|cff40c0ffTooltips|r  the game tooltip's look, position, bars and lines, and its editor",
        "|cff40c0ffAttack|r  the auto-attack sword",
    }, "\n"))
    T:Header("How it works in combat")
    Para("WoW Forever hides buff and health data from addons during a fight. Nate's Toolkit never reads those values: " ..
        "it asks the game to draw your procs (its native aura display) and to fade execute alerts by a health curve, " ..
        "so they keep working in combat. /ntk status shows what your client allows.")
    T:Header("Slash commands")
    Para(table.concat({
        "/ntk  options          /ntk test  preview everything          /ntk frames  unit frame editor",
        "/ntk tips  tooltip editor          /ntk plates  nameplate editor",
        "/ntk lock | unlock  move things          /ntk reset  default positions",
        "/ntk add | addreactive | addreminder <spell>          /ntk custom          /ntk remove <name>",
        "/ntk buffs          /ntk status          /ntk dots          /aa  attack indicator",
    }, "\n"))
    T:Header("Credits and inspiration")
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
    local ver = Text(page, "GameFontDisableSmall", T.x, T.y, "")
    Register(page, { Refresh = function() ver:SetText("Version " .. (ns.VERSION or "")) end })
    Finish(page, T.y - 14)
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
