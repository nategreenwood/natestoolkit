-- Nate's Toolkit options: one panel under Options > AddOns with tabs General / Alerts / Attack / About,
-- the addon-compartment entry, and ns.OpenOptions(tab).

local _, ns = ...
local C = ns.C

local panel = CreateFrame("Frame", "NatesToolkitOptionsPanel")
panel.name = "Nate's Toolkit"
panel:Hide()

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
        if ns.Attack then ns.Attack.Apply() end
    end
    if now then run() else C_Timer.After(0.25, run) end
end

---------------------------------------------------------------------------
-- Widget helpers (parent = a page, tbl/key = where the value lives)
---------------------------------------------------------------------------

local function Register(page, c)
    controls[page.key] = controls[page.key] or {}
    table.insert(controls[page.key], c)
    return c
end

local function Text(parent, template, x, y, text, width)
    local fs = parent:CreateFontString(nil, "ARTWORK", template)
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
    local fs = button:CreateFontString(nil, "ARTWORK", template or "GameFontHighlight")
    fs:SetPoint("LEFT", button, "RIGHT", 2, 1)
    fs:SetText(text)
    button:SetHitRectInsets(0, -(fs:GetStringWidth() + 6), 0, 0)
    return fs
end

-- getTable: function returning the settings table (it can be swapped by "restore defaults")
local function Checkbox(page, x, y, label, getTable, key, tip, onChange)
    local cb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", x, y)
    AddLabel(cb, label)
    if tip then Tooltip(cb, label, tip) end
    cb:SetScript("OnClick", function(self)
        getTable()[key] = self:GetChecked() and true or false
        if onChange then onChange() else Changed(true) end
    end)
    function cb:Refresh() self:SetChecked(getTable()[key]) end
    return Register(page, cb)
end

local function Radio(page, x, y, label, getTable, key, value, onChange)
    local r = CreateFrame("CheckButton", nil, page, "UIRadioButtonTemplate")
    r:SetPoint("TOPLEFT", x, y)
    AddLabel(r, label)
    r:SetScript("OnClick", function()
        getTable()[key] = value
        if onChange then onChange() else Changed(true) end
        RefreshPage(page.key)
    end)
    function r:Refresh() self:SetChecked(getTable()[key] == value) end
    return Register(page, r)
end

local function Slider(page, x, y, label, getTable, key, minV, maxV, step, fmt, onChange, tip)
    local holder = CreateFrame("Frame", nil, page)
    holder:SetSize(250, 40)
    holder:SetPoint("TOPLEFT", x, y)
    local title = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    title:SetPoint("TOPLEFT")
    title:SetText(label)
    local valueText = holder:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    valueText:SetPoint("TOPRIGHT")

    local s = CreateFrame("Slider", nil, holder)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(250, 18)
    s:SetPoint("TOPLEFT", 0, -18)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:GetThumbTexture():SetSize(32, 32)
    s:EnableMouseWheel(true)
    local edge = s:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("LEFT", -1, 0); edge:SetPoint("RIGHT", 1, 0); edge:SetHeight(8)
    edge:SetColorTexture(0.45, 0.45, 0.5, 0.6)
    local track = s:CreateTexture(nil, "BORDER")
    track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(6)
    track:SetColorTexture(0.1, 0.1, 0.12, 0.95)
    if tip then Tooltip(s, label, tip) end

    local function Snap(v) return math.floor(v / step + 0.5) * step end
    s:SetScript("OnValueChanged", function(_, v)
        v = Snap(v)
        valueText:SetText(fmt(v))
        if not holder.updating and getTable()[key] ~= v then
            getTable()[key] = v
            if onChange then onChange() else Changed() end
        end
    end)
    s:SetScript("OnMouseWheel", function(self, delta)
        self:SetValue(math.max(minV, math.min(maxV, self:GetValue() + delta * step)))
    end)
    function holder:Refresh()
        self.updating = true
        s:SetValue(getTable()[key])
        valueText:SetText(fmt(getTable()[key]))
        self.updating = false
    end
    return Register(page, holder)
end

local function Button(parent, x, y, width, label, onClick, tip)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    if tip then Tooltip(b, label, tip) end
    return b
end

local function Pct(v) return math.floor(v * 100 + 0.5) .. "%" end

---------------------------------------------------------------------------
-- Frame, title and tabs
---------------------------------------------------------------------------

local title = Text(panel, "GameFontNormalLarge", 16, -14, "|cff40c0ffNate's|r |cffffd200Toolkit|r")
local version = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)

local TAB_LIST = {
    { key = "general",    label = "General", width = 74 },
    { key = "alerts",     label = "Alerts", width = 64 },
    { key = "reminders",  label = "Reminders", width = 86 },
    { key = "frames",     label = "Unit Frames", width = 92 },
    { key = "nameplates", label = "Nameplates", width = 90 },
    { key = "attack",     label = "Attack", width = 66 },
    { key = "about",      label = "About", width = 62 },
}

local function SelectTab(key)
    currentTab = key
    for k, page in pairs(pages) do page:SetShown(k == key) end
    for k, tab in pairs(tabs) do
        if k == key then tab:Disable() else tab:Enable() end
    end
    RefreshPage(key)
end

local tx = 16
for _, t in ipairs(TAB_LIST) do
    local width = t.width
    local b = Button(panel, tx, -40, width, t.label, function() SelectTab(t.key) end)
    tabs[t.key] = b
    tx = tx + width + 4

    local page = CreateFrame("Frame", nil, panel)
    page:SetPoint("TOPLEFT", 0, -68)
    page:SetPoint("BOTTOMRIGHT", 0, 0)
    page.key = t.key
    page:Hide()
    pages[t.key] = page
end

local sep = panel:CreateTexture(nil, "ARTWORK")
sep:SetPoint("TOPLEFT", 12, -66)
sep:SetPoint("TOPRIGHT", -12, -66)
sep:SetHeight(1)
sep:SetColorTexture(1, 1, 1, 0.15)

panel:SetScript("OnShow", function()
    version:SetText("v" .. (ns.VERSION or ""))
    SelectTab(currentTab)
end)

---------------------------------------------------------------------------
-- General
---------------------------------------------------------------------------

do
    local page = pages.general
    local function gen() return ns.db.general end

    Text(page, "GameFontNormal", 16, -6, "Alerts")
    Checkbox(page, 16, -24, "Lock positions", gen, "locked",
        "Untick to show the alert and overlay-art anchors as blue boxes you can drag.")
    Checkbox(page, 16, -48, "Show spell names", gen, "showName")
    Checkbox(page, 16, -72, "Show timer numbers", gen, "showTimer")
    Checkbox(page, 16, -96, "Proc ring and marching ants", gen, "ring",
        "The golden Blizzard-style glow around each alert icon.")
    Checkbox(page, 16, -120, "Pop-in animation", gen, "pop")
    Checkbox(page, 16, -144, "Only show alerts in combat", gen, "combatOnly")
    Checkbox(page, 16, -168, "Play a sound when an alert appears", gen, "sound")

    local soundButton = Button(page, 40, -194, 200, "", function(self)
        local g = ns.db.general
        local idx = 1
        for i, s in ipairs(ns.SOUNDS) do if s.key == g.soundKey then idx = i end end
        idx = idx % #ns.SOUNDS + 1
        g.soundKey = ns.SOUNDS[idx].key
        self:Refresh()
        local s = ns.SOUNDS[idx]
        pcall(PlaySound, (SOUNDKIT and SOUNDKIT[s.kit]) or s.id, "Master")
    end, "Click to cycle through the sounds (plays a preview).")
    function soundButton:Refresh() self:SetText("Sound: " .. ns.SoundById(ns.db.general.soundKey).label) end
    Register(page, soundButton)

    Text(page, "GameFontNormal", 340, -6, "Grow direction")
    Radio(page, 344, -26, "Right", gen, "grow", "RIGHT")
    Radio(page, 424, -26, "Left", gen, "grow", "LEFT")
    Radio(page, 504, -26, "Up", gen, "grow", "UP")
    Radio(page, 574, -26, "Down", gen, "grow", "DOWN")

    Text(page, "GameFontNormal", 340, -56, "Overlay art (Retail style)")
    Checkbox(page, 340, -74, "Show overlay art around the screen centre", gen, "art",
        "Blizzard's spell-activation artwork beside your character, for procs that have it.")

    Text(page, "GameFontNormal", 340, -106, "Action button glow")
    Checkbox(page, 340, -124, "Glow the buttons of spells to press", gen, "glow")
    Radio(page, 344, -150, "Blizzard proc glow", gen, "glowStyle", "blizzard")
    Radio(page, 494, -150, "Pulsing border", gen, "glowStyle", "border")

    Slider(page, 20, -236, "Icon size", gen, "size", 32, 128, 2, function(v) return v .. " px" end)
    Slider(page, 344, -236, "Spacing", gen, "spacing", 0, 40, 1, function(v) return v .. " px" end)
    Slider(page, 20, -286, "Max time on screen", gen, "duration", 0, 30, 1,
        function(v) return v == 0 and "while active" or (v .. " s") end, nil,
        "How long an alert stays visible. 'While active' keeps it until the proc is used or expires.")
    Slider(page, 344, -286, "Alert opacity", gen, "alpha", 0.2, 1, 0.05, Pct)
    Slider(page, 20, -336, "Overlay art size", gen, "artScale", 0.5, 2, 0.05, Pct)
    Slider(page, 344, -336, "Overlay art opacity", gen, "artAlpha", 0.1, 1, 0.05, Pct)
    Slider(page, 20, -386, "Execute threshold", gen, "executePct", 10, 35, 1,
        function(v) return v .. "% health" end, nil, "When Execute / Hammer of Wrath alerts light up.")

    Button(page, 16, -440, 150, "Preview alerts", function() ns.Test(6) end,
        "Shows your class's enabled alerts and glows for 6 seconds.")
    Button(page, 172, -440, 130, "Reset positions", function()
        for k, v in pairs(ns.ANCHOR_DEFAULTS) do ns.db.anchors[k] = ns.CopyDefaults(v, {}) end
        Changed(true)
    end)
    Button(page, 308, -440, 130, "Restore defaults", function()
        wipe(ns.db.general)
        ns.CopyDefaults(ns.GENERAL_DEFAULTS, ns.db.general)
        Changed(true)
        RefreshPage("general")
    end, "Resets the General tab (alert choices are kept).")

    Text(page, "GameFontDisableSmall", 16, -472,
        "Right-click an anchor box while unlocked to come back here.  /ntk for this window, /ntk status for diagnostics.", 620)
end

---------------------------------------------------------------------------
-- Alerts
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
        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(1, 1, 1, 0.06)
        b.bg = bg
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.1)
        local fs = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        fs:SetPoint("CENTER")
        local color = (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]) or { r = 1, g = 1, b = 1 }
        local label = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class
        fs:SetText(label)
        fs:SetTextColor(color.r, color.g, color.b)
        b.class = class
        b:SetScript("OnClick", function() viewClass = class; RefreshPage("alerts") end)
        classButtons[#classButtons + 1] = b
    end

    local hint = Text(page, "GameFontDisableSmall", 16, -30,
        "Tick the alerts you want; untick to turn one off. Alerts you added (|cff88ff88custom|r) have a Remove button. Other classes' lists are kept for alts.", 620)

    local scroll = CreateFrame("ScrollFrame", "NatesToolkitAlertScroll", page, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -50)
    scroll:SetSize(610, 300)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(610, 300)
    scroll:SetScrollChild(child)
    local scrollBg = page:CreateTexture(nil, "BACKGROUND")
    scrollBg:SetPoint("TOPLEFT", scroll, -4, 4)
    scrollBg:SetPoint("BOTTOMRIGHT", scroll, 26, -4)
    scrollBg:SetColorTexture(0, 0, 0, 0.25)

    local ROW_H = 34
    local rows = {}

    local function SmallCheck(row, x, label, field)
        local cb = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        cb:SetSize(20, 20)
        cb:SetPoint("LEFT", x, 0)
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
        row.enabled = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        row.enabled:SetSize(24, 24)
        row.enabled:SetPoint("LEFT", 4, 0)
        row.enabled:SetScript("OnClick", function(self)
            ns.SetPref(row.alert, "enabled", self:GetChecked() and true or false)
            Changed(true)
        end)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(26, 26)
        row.icon:SetPoint("LEFT", 32, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        row.name:SetPoint("TOPLEFT", 64, -3)
        row.name:SetWidth(270)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.note = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.note:SetPoint("BOTTOMLEFT", 64, 4)
        row.note:SetWidth(270)
        row.note:SetJustifyH("LEFT")
        row.note:SetWordWrap(false)
        row.note:SetTextColor(0.7, 0.7, 0.7)
        row.sound = SmallCheck(row, 340, "Sound", "sound")
        row.glow = SmallCheck(row, 404, "Glow", "glow")
        row.art = SmallCheck(row, 462, "Art", "art")
        row.remove = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.remove:SetSize(70, 22)
        row.remove:SetPoint("RIGHT", -4, 0)
        row.remove:SetText("Remove")
        row.remove:SetScript("OnClick", function()
            local name = row.alert.name
            ns.RemoveCustom(row.alert.key)
            RefreshPage("alerts")
            ns.Print("removed " .. name)
        end)
        Tooltip(row.remove, "Remove", "Delete this alert you added. (Built-in alerts can't be deleted - untick them instead.)")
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
            b.bg:SetColorTexture(1, 1, 1, b.class == viewClass and 0.22 or 0.06)
        end
        local alerts = ns.AlertsForClass(viewClass)
        for i, alert in ipairs(alerts) do
            local row = rows[i] or NewRow(i)
            rows[i] = row
            row.alert = alert
            row.icon:SetTexture(AlertIcon(alert))
            row.name:SetText(alert.name .. "  " .. (KIND_TAG[alert.kind] or "") .. (alert.custom and "  |cff88ff88custom|r" or ""))
            row.note:SetText(alert.note or "")
            row.enabled:SetChecked(ns.Pref(alert, "enabled"))
            row.sound:SetChecked(ns.Pref(alert, "sound"))
            row.glow:SetChecked(ns.Pref(alert, "glow"))
            row.glow:SetEnabled(#alert.glow > 0)
            row.art:SetChecked(ns.Pref(alert, "art"))
            row.art:SetEnabled(alert.art ~= nil)
            row.remove:SetShown(alert.custom and true or false)
            row:Show()
        end
        for i = #alerts + 1, #rows do rows[i]:Hide() end
        child:SetHeight(math.max(300, #alerts * ROW_H))
    end }
    Register(page, list)

    -- Custom alerts
    Text(page, "GameFontNormal", 16, -362, "Add your own alert")
    local input = CreateFrame("EditBox", "NatesToolkitCustomInput", page, "InputBoxTemplate")
    input:SetSize(150, 22)
    input:SetPoint("TOPLEFT", 22, -382)
    input:SetAutoFocus(false)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    Tooltip(input, "Spell name or ID",
        "A buff that procs on you (e.g. a trinket or enchant proc), or an ability that becomes usable. " ..
        "Use /ntk buffs out of combat to see your buffs' IDs.")
    local status = Text(page, "GameFontHighlightSmall", 16, -440, "", 620)

    local function Add(kind)
        local name, err = ns.AddCustom(input:GetText(), kind)
        status:SetText(name and ("|cff88ff88Added " .. name .. ".|r") or ("|cffff8080" .. err .. "|r"))
        if name then input:SetText(""); input:ClearFocus() end
        RefreshPage("alerts")
    end
    Button(page, 180, -382, 100, "Add as proc", function() Add("aura") end,
        "Alert while this buff is on you.")
    Button(page, 284, -382, 112, "Add as reactive", function() Add("usable") end,
        "Alert while this ability is usable (like Overpower).")
    Button(page, 400, -382, 116, "Add as reminder", function() Add("buff") end,
        "Remind you when this buff is missing (Buff Reminders HUD).")
    Button(page, 520, -382, 100, "List my buffs", function() ns.ListBuffs() end,
        "Prints your current buffs and their spell IDs to chat (out of combat).")
    Text(page, "GameFontDisableSmall", 16, -410,
        "Custom alerts are added to your current class. Procs Forever reworked are learned by name the first time you see them out of combat.", 620)
end

---------------------------------------------------------------------------
-- Buff reminders
---------------------------------------------------------------------------

do
    local page = pages.reminders
    local function rem() return ns.db.reminders end

    Text(page, "GameFontHighlightSmall", 16, -4,
        "A HUD of buffs to keep up (Lightning Shield, Battle Shout, Arcane Intellect, poisons, ...). Choose which ones on the Alerts tab.", 620)

    Checkbox(page, 16, -24, "Show buff reminders", rem, "enabled")
    Checkbox(page, 16, -48, "Also show buffs that are up (timer and charges)", rem, "showActive",
        "Off (default): a reminder only appears when the buff is missing or about to run out. " ..
        "On: buffs that are up show too, with their timer and charges (e.g. Lightning Shield's 3 charges).")
    Checkbox(page, 16, -72, "Show names", rem, "showNames")
    Checkbox(page, 16, -96, "Play a sound when a buff drops", rem, "sound",
        "Out of combat, or as soon as a fight ends if a buff ran out during it.")
    Checkbox(page, 16, -120, "Glow the button that recasts it", rem, "glow")
    Checkbox(page, 16, -144, "Hide while resting (inns, cities)", rem, "hideResting")
    Checkbox(page, 16, -168, "Hide while mounted", rem, "hideMounted")

    Text(page, "GameFontNormal", 340, -24, "Show the HUD")
    Radio(page, 344, -44, "Always", rem, "when", "always")
    Radio(page, 344, -68, "Only in combat", rem, "when", "combat")
    Radio(page, 344, -92, "Only out of combat", rem, "when", "nocombat")

    Text(page, "GameFontNormal", 340, -124, "Grow direction")
    Radio(page, 344, -144, "Right", rem, "grow", "RIGHT")
    Radio(page, 424, -144, "Left", rem, "grow", "LEFT")
    Radio(page, 504, -144, "Up", rem, "grow", "UP")
    Radio(page, 574, -144, "Down", rem, "grow", "DOWN")

    Slider(page, 20, -210, "Icon size", rem, "size", 24, 80, 2, function(v) return v .. " px" end)
    Slider(page, 344, -210, "Spacing", rem, "spacing", 0, 30, 1, function(v) return v .. " px" end)
    Slider(page, 20, -260, "Warn before it runs out", rem, "expireWarn", 0, 300, 5,
        function(v) return v == 0 and "off" or (v .. " s") end, nil,
        "Show the buff with a yellow countdown when it has this long left (out of combat).")

    Button(page, 16, -316, 150, "Preview reminders", function()
        if ns.Reminders then ns.Reminders.ShowTest(6) end
    end)
    Button(page, 172, -316, 130, "Reset position", function()
        ns.db.anchors.reminders = ns.CopyDefaults(ns.ANCHOR_DEFAULTS.reminders, {})
        Changed(true)
    end)
    Button(page, 308, -316, 130, "Restore defaults", function()
        wipe(ns.db.reminders)
        ns.CopyDefaults(ns.REMINDER_DEFAULTS, ns.db.reminders)
        Changed(true)
        RefreshPage("reminders")
    end)

    Text(page, "GameFontNormal", 16, -354, "In combat, when the game won't let a buff be tracked (/ntk status says 'watch blocked')")
    Radio(page, 20, -374, "Show the live buff over the reminder: never misses a drop, but the icon shows while it's up",
        rem, "untracked", "show")
    Radio(page, 20, -398, "Hide it until the fight ends: no icon while it's up, but a drop mid-fight isn't shown",
        rem, "untracked", "hide")

    Text(page, "GameFontDisableSmall", 16, -430,
        "To move the HUD, untick Lock positions on the General tab and drag the 'Buff reminders' box.\n" ..
        "Red with MISSING = recast it. Yellow countdown = about to run out. In combat Nate's Toolkit watches the game's own\n" ..
        "buff display, so a buff that drops mid-fight (e.g. Lightning Shield's last charge) still shows. /ntk status explains\n" ..
        "why a reminder isn't showing.\n" ..
        "Add your own reminder (food, flasks, other buffs) with 'Add as reminder' on the Alerts tab.", 620)
end

---------------------------------------------------------------------------
-- Unit frames
---------------------------------------------------------------------------

do
    local page = pages.frames
    local function uf() return ns.db.unitframes end
    local function ApplyUF() if ns.UF then ns.UF.Apply() end end

    Text(page, "GameFontHighlightSmall", 16, -4,
        "Modern player and target frames you design yourself: portrait (3D, picture, class icon or none), health and power " ..
        "bars, texts, cast bar, target debuffs, combat/rest/leader/raid-marker icons and combo points.", 620)

    Checkbox(page, 16, -34, "Use Nate's Toolkit unit frames", uf, "enabled",
        "Replaces the player and target frames with its own.", ApplyUF)
    Checkbox(page, 16, -58, "Hide Blizzard's player and target frames", uf, "hideBlizzard",
        "Turning this back off brings Blizzard's frames back after a /reload.", ApplyUF)

    local open = Button(page, 16, -96, 220, "Open the frame editor", function()
        if ns.UFEditor then ns.UFEditor.Open() end
    end, "Click any part of a frame to change it; drag parts and frames to move them. /ntk frames opens it too.")
    open:SetHeight(28)

    Text(page, "GameFontNormal", 16, -140, "Quick styles")
    local x = 16
    for _, p in ipairs({ { "modern", "Modern" }, { "minimal", "Minimal" }, { "classic", "Classic" } }) do
        Button(page, x, -160, 100, p[2], function()
            if ns.UF then ns.UF.ApplyPreset("player", p[1]); ns.UF.ApplyPreset("target", p[1]) end
        end, "Applies to both frames (positions are kept).")
        x = x + 106
    end

    Button(page, 16, -200, 160, "Reset both frames", function()
        if ns.UF then ns.UF.Reset("player"); ns.UF.Reset("target") end
    end)

    Text(page, "GameFontDisableSmall", 16, -240,
        "Move a frame any time out of combat with |cffffd200Alt + drag|r. In the editor, drag a frame to move it and use the " ..
        "mouse wheel or the corner grip to resize it.\n" ..
        "The frames are Blizzard-secure: click to target, right-click for the unit menu. They can only be moved or " ..
        "edited out of combat.\nHealth and power numbers are formatted by the game itself, so they keep working in " ..
        "combat even though WoW Forever hides those values from addons.", 620)

    local function dots() return ns.db.targetinfo.dots end
    local function rng() return ns.db.targetinfo.range end
    local function ApplyTI() if ns.TargetInfo then ns.TargetInfo.Reload() end end
    Text(page, "GameFontNormal", 16, -306, "Target extras")
    Checkbox(page, 16, -324, "Show what your DoTs will still take off the target's health", dots, "enabled",
        "A highlighted stretch at the end of the target frame's health bar. If it reaches the left end, your DoTs " ..
        "will kill the target. Needs Nate's Toolkit unit frames.", ApplyTI)
    Checkbox(page, 36, -348, "Also on the target's nameplate", dots, "plate",
        "The same marker on the nameplate's health bar, with the skull in its middle.", ApplyTI)
    Checkbox(page, 16, -372, "Skull when your DoTs will kill the target", dots, "skull",
        "On the target's portrait, or beside the target frame when it has no portrait.", ApplyTI)
    Checkbox(page, 16, -396, "Range mark: green check in range, red X out of range", rng, "enabled",
        "Measured with your class's main attack (Lightning Bolt for shamans). /ntk dots shows which spell.", ApplyTI)
    Checkbox(page, 36, -420, "Show the green check too (untick: only the red X)", rng, "showIn", nil, ApplyTI)
    Radio(page, 40, -444, "Beside the target's nameplate (target frame when it has none)", rng, "where", "plate", ApplyTI)
    Radio(page, 40, -468, "Beside the target frame", rng, "where", "frame", ApplyTI)
    Text(page, "GameFontDisableSmall", 16, -496,
        "DoT damage is estimated: from the spell description at first, then from the real tick sizes as they land " ..
        "(remembered between sessions). /ntk dots shows what's tracked.", 620)
end

---------------------------------------------------------------------------
-- Nameplates
---------------------------------------------------------------------------

do
    local page = pages.nameplates
    local function np() return ns.db.nameplates end
    local function deb() return ns.db.nameplates.debuffs end
    local function tot() return ns.db.nameplates.totems end
    local function ex() return ns.db.nameplates.execute end
    local function int() return ns.db.nameplates.interrupt end
    local function cmb() return ns.db.nameplates.combo end

    Text(page, "GameFontHighlightSmall", 16, -4,
        "Class tracking on enemy nameplates (turn nameplates on with V). Works alongside nameplate addons.", 620)
    Checkbox(page, 16, -24, "Use Nate's Toolkit nameplate tracking", np, "enabled")

    Text(page, "GameFontNormal", 16, -56, "Your debuffs on enemy plates")
    Checkbox(page, 16, -74, "Show your debuffs with timers", deb, "enabled")
    Radio(page, 20, -100, "All of my debuffs", deb, "mode", "mine")
    Radio(page, 20, -124, "Only my class's key debuffs", deb, "mode", "class")
    local keyList = Text(page, "GameFontDisableSmall", 40, -144, "", 280)
    Register(page, { Refresh = function()
        local _, class = UnitClass("player")
        keyList:SetText(table.concat(ns.PLATE_DEBUFFS[class] or {}, ", "))
    end })
    Slider(page, 20, -190, "Icon size", deb, "size", 12, 36, 1, function(v) return v .. " px" end)
    Slider(page, 20, -240, "How many", deb, "max", 1, 12, 1)
    Checkbox(page, 16, -270, "Show buffs you can dispel or purge (blue edge)", function() return ns.db.nameplates.buffs end,
        "enabled", "Magic buffs and enrages on enemies, above the right end of the plate. On your target's plate only; " ..
        "untick 'Only on my target' below to show them on every enemy.")
    Checkbox(page, 36, -294, "Only on my target", function() return ns.db.nameplates.buffs end, "targetOnly")
    -- SipCheck's own settings (on/off, margin, ...) live in SipCheck's options; here only where its advice goes
    Checkbox(page, 16, -318, "Show SipCheck's advice under your target", function() return ns.db.nameplates.sipcheck end,
        "enabled", "Needs the SipCheck addon. Drink / OK / Learning and the mana cost, under your target's plate, out " ..
        "of combat. Off, or when the target has no plate on screen, SipCheck uses its own box.")
    local sipOptions = Button(page, 40, -344, 130, "SipCheck options", function()
        if type(SipCheck) == "table" and type(SipCheck.OpenOptions) == "function" then pcall(SipCheck.OpenOptions) end
    end, "Turn SipCheck on or off, its safety margin, and its own box.")
    Register(page, { Refresh = function()
        local has = type(SipCheck) == "table" and type(SipCheck.OpenOptions) == "function"
        if has then sipOptions:Enable() else sipOptions:Disable() end
    end })

    Text(page, "GameFontNormal", 340, -56, "Highlights")
    Checkbox(page, 340, -74, "Execute range (red skull)", ex, "enabled",
        "Beside enemies at or below the execute threshold (General tab). Only if you know Execute or Hammer of Wrath.")
    Checkbox(page, 340, -98, "Interruptible casts (cast icon)", int, "enabled",
        "Beside enemies casting something you can interrupt. Only if your class has an interrupt.")
    Checkbox(page, 340, -122, "Combo points under your target", cmb, "enabled", "Rogues and druids.")
    local function ply() return ns.db.nameplates.players end
    Checkbox(page, 340, -146, "Player titles under their nameplates", ply, "title")
    Checkbox(page, 340, -170, "Player guilds under their nameplates", ply, "guild")
    Slider(page, 344, -200, "Marker size", function() return ns.db.nameplates.badges end, "size", 10, 36, 1,
        function(v) return v .. " px" end)

    Text(page, "GameFontNormal", 340, -244, "Totem timers (shaman)")
    Checkbox(page, 340, -262, "Show your totems with countdowns", tot, "enabled")
    Radio(page, 344, -288, "In a movable bar", tot, "where", "frame")
    Radio(page, 344, -312, "Above my target's nameplate", tot, "where", "plate")
    Slider(page, 344, -340, "Totem icon size", tot, "size", 16, 48, 1, function(v) return v .. " px" end)
    Checkbox(page, 340, -386, "Show time left on each totem", tot, "timer")
    Checkbox(page, 340, -410, "Right-click a totem to cancel it", tot, "click",
        "Works in the movable bar while positions are locked. The bar above your target's nameplate only shows timers, " ..
        "because the game doesn't let addons move clickable buttons during a fight.")

    Text(page, "GameFontNormal", 16, -380, "Position on the plate")
    Slider(page, 20, -400, "Horizontal offset", np, "offsetX", -60, 60, 1)
    Slider(page, 20, -448, "Vertical offset", np, "offsetY", -40, 60, 1)

    Text(page, "GameFontDisableSmall", 16, -496,
        "To move the totem bar, untick Lock positions on the General tab and drag the 'Totem timers' box.\n" ..
        "Debuffs, execute range and interruptible casts are drawn by the game from data it hides from addons, so they work in combat.", 620)
end

---------------------------------------------------------------------------
-- Attack indicator
---------------------------------------------------------------------------

do
    local page = pages.attack
    local function atk() return ns.Attack.db end
    local function Apply() ns.Attack.Apply(); RefreshPage("attack") end

    Text(page, "GameFontHighlightSmall", 16, -4,
        "A sword that stays silver while idle and lights up red while you're auto-attacking (melee, Auto Shot or wand).", 620)
    Checkbox(page, 16, -22, "Show the attack indicator", atk, "enabled", nil, Apply)

    Text(page, "GameFontNormal", 16, -52, "Sword style")
    local TILE_W, TILE_H, GAP = 76, 84, 6
    for i, style in ipairs(ns.STYLES) do
        local tile = CreateFrame("Button", nil, page)
        tile:SetSize(TILE_W, TILE_H)
        tile:SetPoint("TOPLEFT", 16 + (i - 1) * (TILE_W + GAP), -70)
        local bg = tile:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.35)
        local sel = tile:CreateTexture(nil, "BORDER")
        sel:SetAllPoints()
        sel:SetColorTexture(1, 0.15, 0.1, 0.18)
        local hl = tile:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        local preview = ns.CreateSword(tile)
        preview:SetStyle(style.key)
        preview:SetSize(44)
        preview.frame:SetPoint("TOP", 0, -9)
        local label = tile:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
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
            local on = atk().style == style.key
            sel:SetShown(on)
            preview:SetAttacking(on)
        end
        Register(page, tile)
    end

    Text(page, "GameFontNormal", 16, -170, "Behavior")
    Checkbox(page, 16, -188, "Lock position", atk, "locked",
        "When unlocked the sword gets a blue box: drag it, then lock it again.", Apply)
    Checkbox(page, 16, -212, "Pulse the red glow while attacking", atk, "pulse", nil, Apply)
    Checkbox(page, 16, -236, "Count Auto Shot / wand Shoot as attacking", atk, "includeRanged", nil, Apply)
    Checkbox(page, 16, -260, "Play a sound when attacking starts", atk, "sound", nil, Apply)

    Text(page, "GameFontNormal", 340, -170, "Show the sword")
    Radio(page, 344, -190, "Always (silver when idle)", atk, "visibility", "always", Apply)
    Radio(page, 344, -214, "Only while in combat", atk, "visibility", "combat", Apply)
    Radio(page, 344, -238, "Only while attacking", atk, "visibility", "attacking", Apply)

    Slider(page, 20, -300, "Size", atk, "size", 24, 160, 2, function(v) return v .. " px" end, Apply)
    Slider(page, 344, -300, "Idle opacity", atk, "idleAlpha", 0.1, 1, 0.05, Pct, Apply)

    Button(page, 16, -356, 160, "Preview attack (5s)", function() ns.Attack.StartTest(5) end)
    Button(page, 182, -356, 130, "Reset position", function() ns.Attack.ResetPosition() end)
    Button(page, 318, -356, 130, "Restore defaults", function()
        ns.Attack.RestoreDefaults()
        RefreshPage("attack")
    end)
    Text(page, "GameFontDisableSmall", 16, -390, "/aa opens this tab. /aa lock, /aa unlock, /aa test also work.", 620)
end

---------------------------------------------------------------------------
-- About
---------------------------------------------------------------------------

do
    local page = pages.about
    local body = {
        "|cffffd200Nate's Toolkit|r (formerly SpellBeacon) is a combat HUD toolkit for Classic-style clients, built first for |cffffffffWoW Forever|r:",
        "  - proc alerts with the spell icon, timer, stacks, a golden proc ring, its name, a sound and Retail's overlay art",
        "    (overlay art appears for procs whose Blizzard artwork exists in your client)",
        "  - reactive alerts (Overpower, Revenge, Riposte, Mongoose Bite, Counterattack, Victory Rush)",
        "  - execute-range alerts (Execute, Hammer of Wrath) that work even though enemy health is hidden",
        "  - glowing action buttons for the spell to press, and the silver/red attack sword",
        "  - a buff-reminder HUD (Lightning Shield, shouts, armors, poisons, imbues, ...) with charges and expiry warnings",
        "  - modern player and target unit frames with a click-and-drag (WYSIWYG) editor",
        "  - nameplate tracking: your debuffs, execute range, interruptible casts, combo points, and totem timers",
        "  - defaults for all nine classes, your own custom alerts, and Forever's reworked procs learned by name",
        " ",
        "|cffffd200How it works in combat|r: Forever hides buff and health data from addons during a fight. Nate's Toolkit never",
        "reads those values - it asks the client to draw your procs itself (native aura display) and to fade the",
        "execute alerts by a health curve, so alerts keep working in combat. Type /ntk status to see what your client allows.",
        " ",
        "|cffffd200Credits and inspiration|r",
        "  - Blizzard's Spell Activation Overlay and action-button proc glow (Retail) - the look this addon recreates.",
        "  - SpellActivationOverlay (CurseForge) - brought Blizzard's proc overlays to Classic; the idea of overlay art per proc.",
        "  - ProcDoc (CurseForge) - big pulsing proc alerts for WoW Forever; Nate's Toolkit adds glows, execute alerts, class",
        "    defaults, ID learning, custom alerts and the attack sword.",
        "  - TriggerGlow in UsefulPlatesAndTooltips by Ironship - health-curve alpha for execute-range glows under hidden health.",
        "  - HealBot and DandersFrames - the native AuraContainer technique for showing auras in combat.",
        "  - Proc Alerts by KodeMan, ProcGlow and WeakAuras - the wider family of proc-alert addons.",
        "  - Unit frames: ShadowedUnitFrames, ElvUI and EnhanceQoL's unit frames (layout and edit-mode ideas).",
        "  No code from these addons is included; the ideas are credited here.",
        " ",
        "Slash commands: /ntk  /ntk test  /ntk lock|unlock  /ntk add <spell>  /ntk buffs  /ntk status  /aa",
    }
    Text(page, "GameFontHighlight", 16, -6, table.concat(body, "\n"), 630)
    local ver = Text(page, "GameFontDisableSmall", 16, -470, "")
    Register(page, { Refresh = function() ver:SetText("Version " .. (ns.VERSION or "")) end })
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
    GameTooltip:AddLine("Click to open options", 1, 1, 1)
    GameTooltip:Show()
end

function NatesToolkit_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end
