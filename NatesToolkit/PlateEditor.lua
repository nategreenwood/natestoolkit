-- Nate's Toolkit nameplate editor (WYSIWYG), in the style of the tooltip and unit frame editors.
--
-- Three sample plates (your target casting a spell, another enemy under the mouse, a friendly NPC) are drawn with
-- the same code as the real ones and redrawn on every change. Click a part of a sample to edit it: the bar, the
-- name, the level, the health text, the cast bar or the target's border. Drag the name, level or health text to
-- move it. The list on the left has every part; real plates on screen change along with the samples.

local _, ns = ...

local E = {}
ns.PlateEditor = E

E.element = "general"

local panel
local containers = {}
local listButtons = {}
local samples = {}
local PS = ns.PlateStyle

local function Cfg() return ns.db.nameplates.style end
local function Controls() return ns.UFEditor.Controls end

local function Changed()
    if ns.Nameplates and ns.Nameplates.Reload then
        local ok, err = pcall(ns.Nameplates.Reload)
        if not ok and ns.Report then ns.Report("nameplate editor", err) end
    end
    E.Refresh()
end

---------------------------------------------------------------------------
-- Elements
---------------------------------------------------------------------------

local ELEMENTS = {
    { key = "general", label = "General" },
    { key = "bar",     label = "Health bar" },
    { key = "colors",  label = "Bar colours" },
    { key = "target",  label = "Target and mouseover" },
    { key = "name",    label = "Name" },
    { key = "level",   label = "Level" },
    { key = "hp",      label = "Health text" },
    { key = "cast",    label = "Cast bar" },
    { key = "raid",    label = "Raid target icon" },
    { key = "friendly", label = "Friendly NPCs" },
    { key = "font",    label = "Font" },
}

local function Label(key)
    for _, d in ipairs(ELEMENTS) do if d.key == key then return d.label end end
    return key
end

---------------------------------------------------------------------------
-- Settings for each element
---------------------------------------------------------------------------

local function NoteControl(parent, text)
    local f = CreateFrame("Frame", nil, parent)
    local W = Controls().WIDTH
    f:SetSize(W, 14)
    local fs = Controls().Label(f, "", "GameFontDisableSmall")
    fs:SetPoint("TOPLEFT")
    fs:SetWidth(W)
    function f:Refresh()
        local t = type(text) == "function" and text() or text
        fs:SetText(t)
        local h = fs:GetStringHeight()
        if type(h) ~= "number" or h < 10 then h = 12 * math.max(1, math.ceil(#t * 5 / W)) end
        self:SetHeight(math.ceil(h))
    end
    return f
end

local function Pct(v) return math.floor(v * 100 + 0.5) .. "%" end
local function Px(v) return v .. " px" end

local function GiveWayStatus()
    local other = PS.OtherPlateAddon()
    if not other then return "No other nameplate addon is loaded, so the look set up here is drawn." end
    if PS.GivingWayTo() then
        return "|cffffd200" .. other .. " is loaded|r and draws your plates; Nate's Toolkit only adds its extras. Turn " ..
            other .. " off (or untick the box) to use the look set up here."
    end
    return "|cffffd200" .. other .. " is loaded too.|r Two addons drawing the same plates fight over them: tick the " ..
        "box above, or turn " .. other .. " off."
end

local function Schema(key)
    local K = Controls()
    local list = {}
    local function add(ctl, visible) ctl.visibleFn = visible; list[#list + 1] = ctl end
    local function t(sub) return function() return sub and Cfg()[sub] or Cfg() end end
    local function get(tf, field) return function() return tf()[field] end end
    local function set(tf, field) return function(v) tf()[field] = v; Changed() end end
    local function setColor(tf, field) return function(r, g, b)
        local c = tf()[field]; c.r, c.g, c.b = r, g, b; Changed()
    end end

    return function(p)
        local cfg = t()
        if key == "general" then
            add(K.Check(p, "Use Nate's Toolkit nameplates", get(cfg, "enabled"), set(cfg, "enabled")))
            add(K.Check(p, "Give way to another nameplate addon while it's loaded", get(cfg, "giveWay"), set(cfg, "giveWay")))
            add(NoteControl(p, GiveWayStatus))
            add(K.Slider(p, "Width", get(cfg, "width"), set(cfg, "width"), 60, 260, 1, Px))
            add(K.Slider(p, "Height", get(cfg, "height"), set(cfg, "height"), 4, 32, 1, Px))
            add(K.Slider(p, "Move up / down", get(cfg, "offsetY"), set(cfg, "offsetY"), -40, 40, 1, Px))
            add(NoteControl(p, "Debuffs, markers, the totem bar, the range mark and the SipCheck line move with " ..
                "the bar (their own settings are on the Nameplates tab)."))
        elseif key == "bar" then
            add(K.Choice(p, "Texture", get(cfg, "texture"), set(cfg, "texture"),
                { { "flat", "Flat" }, { "smooth", "Smooth" }, { "blizzard", "Blizzard" } }))
            add(K.Color(p, "Background", get(cfg, "bg"), setColor(cfg, "bg")))
            add(K.Slider(p, "Background opacity", function() return Cfg().bg.a end,
                function(v) Cfg().bg.a = v; Changed() end, 0, 1, 0.05, Pct))
            add(K.Color(p, "Border", get(cfg, "border"), setColor(cfg, "border")))
            add(K.Slider(p, "Border size", get(cfg, "borderSize"), set(cfg, "borderSize"), 0, 3, 1, Px))
        elseif key == "colors" then
            add(K.Color(p, "Hostile", get(cfg, "hostile"), setColor(cfg, "hostile")))
            add(K.Color(p, "Neutral", get(cfg, "neutral"), setColor(cfg, "neutral")))
            add(K.Color(p, "Friendly", get(cfg, "friendly"), setColor(cfg, "friendly")))
            add(K.Color(p, "Tapped by someone else", get(cfg, "tapped"), setColor(cfg, "tapped")))
            add(K.Check(p, "Enemy players in class colours", get(cfg, "classColors"), set(cfg, "classColors")))
        elseif key == "target" then
            local tg = t("target")
            add(K.Color(p, "Border colour", get(tg, "border"), setColor(tg, "border")))
            add(K.Check(p, "Soft glow around your target", get(tg, "glow"), set(tg, "glow")))
            add(K.Slider(p, "Your target's size", get(tg, "scale"), set(tg, "scale"), 0.8, 1.6, 0.05, Pct))
            add(K.Check(p, "Dimmer border on the plate under the mouse", get(tg, "hover"), set(tg, "hover")))
        elseif key == "name" then
            local n = t("name")
            add(K.Check(p, "Show the name", get(n, "enabled"), set(n, "enabled")))
            add(K.Slider(p, "Text size", get(n, "size"), set(n, "size"), 6, 20, 1))
            add(K.Choice(p, "Place", get(n, "align"), set(n, "align"), { { "LEFT", "Left" }, { "CENTER", "Centre" } }))
            add(K.Choice(p, "Colour", get(n, "color"), set(n, "color"),
                { { "white", "White" }, { "reaction", "Reaction" }, { "class", "Class" } }))
            add(K.Slider(p, "Move left / right", get(n, "x"), set(n, "x"), -60, 60, 1, Px))
            add(K.Slider(p, "Move up / down", get(n, "y"), set(n, "y"), -30, 30, 1, Px))
            add(NoteControl(p, "Long names end in \"...\" at the bar's width. Drag the name in a sample to move it."))
        elseif key == "level" then
            local l = t("level")
            add(K.Check(p, "Show the level", get(l, "enabled"), set(l, "enabled")))
            add(K.Slider(p, "Text size", get(l, "size"), set(l, "size"), 6, 20, 1))
            add(K.Check(p, "In difficulty colours", get(l, "difficulty"), set(l, "difficulty")))
            add(K.Slider(p, "Move left / right", get(l, "x"), set(l, "x"), -60, 120, 1, Px))
            add(K.Slider(p, "Move up / down", get(l, "y"), set(l, "y"), -30, 30, 1, Px))
            add(NoteControl(p, "\"??\" for bosses. In combat on WoW Forever the level is shown in white."))
        elseif key == "hp" then
            local h = t("hp")
            add(K.Choice(p, "Show", get(h, "mode"), set(h, "mode"),
                { { "none", "Nothing" }, { "percent", "Percent" }, { "value", "Health" } }))
            add(K.Slider(p, "Text size", get(h, "size"), set(h, "size"), 6, 20, 1))
            add(K.Slider(p, "Move left / right", get(h, "x"), set(h, "x"), -120, 60, 1, Px))
            add(K.Slider(p, "Move up / down", get(h, "y"), set(h, "y"), -30, 30, 1, Px))
            add(NoteControl(p, "The game fills in the numbers, so they work in combat on WoW Forever too."))
        elseif key == "cast" then
            local c = t("cast")
            add(K.Check(p, "Show a cast bar", get(c, "enabled"), set(c, "enabled")))
            add(K.Slider(p, "Height", get(c, "height"), set(c, "height"), 4, 24, 1, Px))
            add(K.Slider(p, "Gap under the health bar", get(c, "gap"), set(c, "gap"), 0, 10, 1, Px))
            add(K.Check(p, "Spell icon", get(c, "icon"), set(c, "icon")))
            add(K.Check(p, "Spell name", get(c, "text"), set(c, "text")))
            add(K.Slider(p, "Text size", get(c, "size"), set(c, "size"), 6, 16, 1))
            add(K.Color(p, "Cast colour", get(c, "color"), setColor(c, "color")))
            add(K.Color(p, "Can't be interrupted", get(c, "shield"), setColor(c, "shield")))
        elseif key == "raid" then
            local r = t("raid")
            add(K.Check(p, "Show raid target icons (skull, star, ...)", get(r, "enabled"), set(r, "enabled")))
            add(K.Slider(p, "Size", get(r, "size"), set(r, "size"), 10, 32, 1, Px))
        elseif key == "friendly" then
            local f = t("friendlyNpc")
            add(K.Check(p, "Simpler plates for friendly NPCs", get(f, "enabled"), set(f, "enabled")))
            add(NoteControl(p, "Their name with their <title> under it (Innkeeper, Trade Supplies), in the same font " ..
                "and outline, coloured like the bar colours. Off: they get the full plate."))
            add(K.Slider(p, "Name size", get(f, "size"), set(f, "size"), 6, 20, 1))
            add(K.Check(p, "Show their title", get(f, "title"), set(f, "title")))
            add(K.Slider(p, "Title size", get(f, "titleSize"), set(f, "titleSize"), 6, 16, 1))
            add(K.Choice(p, "Slim health bar", get(f, "bar"), set(f, "bar"),
                { { "never", "Never" }, { "target", "Your target" }, { "always", "Always" } }))
            add(K.Slider(p, "Bar width", get(f, "width"), set(f, "width"), 40, 200, 1, Px))
            add(K.Slider(p, "Bar height", get(f, "barHeight"), set(f, "barHeight"), 2, 12, 1, Px))
            add(NoteControl(p, "The game may also write NPC names over their heads (Interface options, Names); " ..
                "that text isn't a nameplate and isn't changed here."))
        elseif key == "font" then
            add(K.Choice(p, "Font", get(cfg, "font"), set(cfg, "font"),
                { { "default", "Default" }, { "friz", "Friz" }, { "arial", "Arial" }, { "morpheus", "Morpheus" } }))
            add(K.Choice(p, "Outline", get(cfg, "outline"), set(cfg, "outline"),
                { { "", "None" }, { "OUTLINE", "Thin" }, { "THICKOUTLINE", "Thick" } }))
            add(NoteControl(p, "Text sizes are with each part (Name, Level, Health text, Cast bar)."))
        end
        return list
    end
end

local function GetContainer(key)
    if containers[key] then return containers[key] end
    local box = CreateFrame("Frame", nil, panel.right)
    box:SetPoint("TOPLEFT")
    box:SetSize(Controls().WIDTH, 440)
    box.controls = Schema(key)(box)
    function box:Refresh()
        local y = 0
        for _, ctl in ipairs(self.controls) do
            local visible = not ctl.visibleFn or ctl.visibleFn()
            ctl:SetShown(visible)
            if visible then
                ctl:ClearAllPoints()
                ctl:SetPoint("TOPLEFT", 0, -y)
                ctl:Refresh()
                y = y + ctl:GetHeight() + 7
            end
        end
    end
    box:Hide()
    containers[key] = box
    return box
end

---------------------------------------------------------------------------
-- Sample plates
---------------------------------------------------------------------------

local SAMPLE_SCALE = 1.7
local SAMPLES = {
    { label = "Your target, casting", data = { name = "Bael'dun Excavator", level = 22, pct = 39, max = 980,
        reaction = "hostile", target = true, raid = 8,
        cast = { name = "Shoot", icon = 135489, progress = 0.6 } } },
    { label = "Under the mouse", data = { name = "Bael'dun Foreman", level = 23, pct = 100, max = 1100,
        reaction = "hostile", hover = true } },
    { label = "Friendly NPC", data = { name = "Jandia", title = "Trade Supplies", level = 30, pct = 100, max = 1600,
        reaction = "friendly", friendlyNpc = true } },
    { label = "Friendly NPC, your target", data = { name = "Innkeeper Abegwa", title = "Innkeeper", level = 30,
        pct = 100, max = 1600, reaction = "friendly", friendlyNpc = true, target = true } },
}

local function Outline(parent)
    local o = CreateFrame("Frame", nil, parent)
    o.e = {}
    for i = 1, 4 do
        local tex = o:CreateTexture(nil, "OVERLAY", nil, 7)
        tex:SetColorTexture(1, 0.82, 0, 0.9)
        o.e[i] = tex
    end
    o.e[1]:SetPoint("TOPLEFT"); o.e[1]:SetPoint("TOPRIGHT"); o.e[1]:SetHeight(1)
    o.e[2]:SetPoint("BOTTOMLEFT"); o.e[2]:SetPoint("BOTTOMRIGHT"); o.e[2]:SetHeight(1)
    o.e[3]:SetPoint("TOPLEFT"); o.e[3]:SetPoint("BOTTOMLEFT"); o.e[3]:SetWidth(1)
    o.e[4]:SetPoint("TOPRIGHT"); o.e[4]:SetPoint("BOTTOMRIGHT"); o.e[4]:SetWidth(1)
    o:Hide()
    return o
end

-- Cursor position in the sample's own units.
local function Cursor(frame)
    local x, y = GetCursorPosition()
    local scale = frame:GetEffectiveScale()
    return x / scale, y / scale
end

-- A click (and, for texts, drag) area over one part of a sample.
-- On a friendly NPC sample (while their simpler plates are on) every part opens the Friendly NPCs settings.
local function FriendlySample(sample)
    return sample.def.data.friendlyNpc and Cfg().friendlyNpc.enabled
end

local function KeyOf(sample, b)
    return FriendlySample(sample) and "friendly" or b.key
end

local function HitArea(sample, region, key, level, dragKey)
    local b = CreateFrame("Button", nil, sample.holder)
    b:SetFrameLevel(level)
    b.region, b.key = region, key
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnClick", function(self)
        if self.dragged then self.dragged = nil; return end
        E.Select(KeyOf(sample, self))
    end)
    b:SetScript("OnEnter", function(self)
        if not self.region:IsShown() then return end
        sample.hover:ClearAllPoints()
        sample.hover:SetPoint("TOPLEFT", self, "TOPLEFT", -1, 1)
        sample.hover:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 1, -1)
        sample.hover:Show()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        local friendly = FriendlySample(sample)
        GameTooltip:AddLine(Label(KeyOf(sample, self)), 1, 0.82, 0)
        GameTooltip:AddLine((dragKey and not friendly) and "Click to edit, drag to move." or "Click to edit.", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() sample.hover:Hide(); GameTooltip:Hide() end)
    if dragKey then
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart", function(self)
            if FriendlySample(sample) then return end
            local c = Cfg()[dragKey]
            local cx, cy = Cursor(sample.plate)
            self.drag = { x = cx, y = cy, ox = c.x, oy = c.y }
            E.Select(key)
            self:SetScript("OnUpdate", function()
                local nx, ny = Cursor(sample.plate)
                local cfg = Cfg()[dragKey]
                cfg.x = math.floor(self.drag.ox + (nx - self.drag.x) + 0.5)
                cfg.y = math.floor(self.drag.oy + (ny - self.drag.y) + 0.5)
                E.RenderSamples()
            end)
        end)
        b:SetScript("OnDragStop", function(self)
            if not self.drag then return end
            self:SetScript("OnUpdate", nil)
            self.dragged = true
            self.drag = nil
            Changed()
        end)
    end
    return b
end

local function BuildSample(parent, def, index)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(260, 80)
    holder:SetScale(SAMPLE_SCALE)
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    local plate = PS.New(holder)
    plate:SetPoint("CENTER", holder, "CENTER", 0, 2)
    local sample = { holder = holder, plate = plate, label = label, def = def, index = index }
    sample.hover = Outline(holder)
    sample.hover:SetFrameLevel(holder:GetFrameLevel() + 40)
    sample.sel = Outline(holder)
    sample.sel:SetFrameLevel(holder:GetFrameLevel() + 41)
    for _, tex in ipairs(sample.hover.e) do tex:SetColorTexture(1, 1, 1, 0.5) end
    local base = holder:GetFrameLevel() + 20
    sample.areas = {
        HitArea(sample, plate, "target", base, nil),  -- the ring around the bar (the bar's area covers the middle)
        HitArea(sample, plate, "bar", base + 1, nil),
        HitArea(sample, plate.castBox, "cast", base + 2, nil),
        HitArea(sample, plate.raid, "raid", base + 3, nil),
        HitArea(sample, plate.name, "name", base + 4, "name"),
        HitArea(sample, plate.level, "level", base + 5, "level"),
        HitArea(sample, plate.hp, "hp", base + 6, "hp"),
    }
    label:SetText(def.label)
    return sample
end

local function PlaceAreas(sample)
    for _, b in ipairs(sample.areas) do
        local r = b.region
        b:ClearAllPoints()
        if b.key == "target" then
            b:SetPoint("TOPLEFT", r, "TOPLEFT", -6, 6)
            b:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 6, -6)
        elseif b.key == "cast" then
            local icon = r.icon:IsShown() and r.icon or r
            b:SetPoint("TOPLEFT", icon, "TOPLEFT")
            b:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT")
        elseif b.key == "name" or b.key == "level" or b.key == "hp" then
            -- the text itself, not its whole width
            local w = math.max(12, (r:GetStringWidth() or 12) + 4)
            local h = math.max(8, (r:GetStringHeight() or 8) + 2)
            local jh = r:GetJustifyH()
            if b.key == "name" and jh == "CENTER" then b:SetPoint("CENTER", r, "CENTER")
            elseif b.key == "hp" then b:SetPoint("RIGHT", r, "RIGHT", 2, 0)
            else b:SetPoint("LEFT", r, "LEFT", -2, 0) end
            b:SetSize(w, h)
        else
            b:SetAllPoints(r)
        end
        local shown = r:IsShown() and (b.key ~= "target" or sample.def.data.target)
        b:SetShown(shown and true or false)
    end
end

local function PlaceSelection(sample)
    sample.sel:Hide()
    for _, b in ipairs(sample.areas) do
        if KeyOf(sample, b) == E.element and b:IsShown()
            and (not FriendlySample(sample) or b.key == "name" or (b.key == "bar" and not b.region.name:IsShown())) then
            sample.sel:ClearAllPoints()
            sample.sel:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
            sample.sel:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
            sample.sel:Show()
            return
        end
    end
end

function E.RenderSamples()
    if not panel or not panel:IsShown() then return end
    for _, sample in ipairs(samples) do
        local ok, err = pcall(PS.FillSample, sample.plate, sample.def.data)
        if not ok and ns.Report then ns.Report("nameplate editor", err) end
        PlaceAreas(sample)
        PlaceSelection(sample)
    end
end

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------

local function SmallButton(parent, width, text, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

local HINT = "Click a part of a sample plate to edit it. Drag the name, level or health text to move it."

local function Build()
    if panel then return end
    local ok, f = pcall(CreateFrame, "Frame", "NatesToolkitPlateEditor", UIParent, "BackdropTemplate")
    if not ok then f = CreateFrame("Frame", "NatesToolkitPlateEditor", UIParent) end
    panel = f
    f:SetSize(980, 560)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(200)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        f:SetBackdropColor(0.05, 0.05, 0.07, 0.96)
        f:SetBackdropBorderColor(0.35, 0.35, 0.4, 1)
    else
        local bg = f:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.05, 0.05, 0.07, 0.96)
    end
    tinsert(UISpecialFrames, "NatesToolkitPlateEditor") -- Esc closes it
    f:SetScript("OnHide", function() E.Close() end)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("|cff40c0ffNate's|r |cffffd200Toolkit|r  Nameplate Editor")
    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("TOPLEFT", 12, -30)
    sub:SetPoint("RIGHT", -40, 0)
    sub:SetJustifyH("LEFT")
    panel.sub = sub
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)

    -- element list
    local y = -52
    for _, el in ipairs(ELEMENTS) do
        local b = CreateFrame("Button", nil, f)
        b:SetSize(176, 22)
        b:SetPoint("TOPLEFT", 12, y)
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        b.bg:SetColorTexture(1, 1, 1, 0.06)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        b.text:SetPoint("LEFT", 8, 0)
        b.text:SetText(el.label)
        b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
        b:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.08)
        b:SetScript("OnClick", function() E.Select(el.key) end)
        b.key = el.key
        listButtons[#listButtons + 1] = b
        y = y - 24
    end

    -- settings
    local header = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    header:SetPoint("TOPLEFT", 204, -54)
    f.header = header
    local right = CreateFrame("Frame", nil, f)
    right:SetPoint("TOPLEFT", 204, -76)
    right:SetSize(Controls().WIDTH, 440)
    f.right = right

    -- samples
    local area = CreateFrame("Frame", nil, f)
    area:SetPoint("TOPLEFT", 492, -52)
    area:SetPoint("BOTTOMRIGHT", -12, 44)
    local areaBg = area:CreateTexture(nil, "BACKGROUND")
    areaBg:SetAllPoints()
    areaBg:SetColorTexture(0.22, 0.15, 0.1, 0.9) -- a dusty ground, roughly what plates are seen against
    f.area = area
    local slot = 112
    for i, def in ipairs(SAMPLES) do
        local sample = BuildSample(area, def, i)
        sample.holder:SetPoint("TOP", area, "TOP", 0, -((i - 1) * slot + 22) / SAMPLE_SCALE)
        sample.label:SetPoint("TOPLEFT", area, "TOPLEFT", 10, -((i - 1) * slot + 8))
        samples[i] = sample
    end
    local hint = area:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 8, 8)
    hint:SetPoint("BOTTOMRIGHT", -8, 8)
    hint:SetJustifyH("LEFT")
    hint:SetText("Samples, shown larger. Real plates also carry your debuffs, markers and the SipCheck line.")

    -- bottom row
    local resetAll = SmallButton(f, 150, "Restore defaults", function()
        PS.RestoreDefaults()
        ns.Print("The nameplate look is back to its defaults.")
    end)
    resetAll:SetPoint("BOTTOMLEFT", 12, 12)
    local extras = SmallButton(f, 170, "Extras (Nameplates tab)", function()
        E.Close()
        if ns.OpenOptions then ns.OpenOptions("nameplates") end
    end)
    extras:SetPoint("LEFT", resetAll, "RIGHT", 8, 0)
    local done = SmallButton(f, 100, "Done", function() E.Close() end)
    done:SetPoint("BOTTOMRIGHT", -12, 12)
end

function E.RefreshControls()
    if not panel or not panel:IsShown() then return end
    for _, box in pairs(containers) do box:Hide() end
    local box = GetContainer(E.element)
    box:Show()
    box:Refresh()
end

function E.Refresh()
    if not panel or not panel:IsShown() then return end
    panel.header:SetText(Label(E.element))
    local other = PS.GivingWayTo()
    if other then
        panel.sub:SetText("|cffffd200" .. other .. " is loaded and draws your plates:|r this is how they look once " ..
            "it's off (or untick \"Give way\" in General).")
    elseif not Cfg().enabled then
        panel.sub:SetText("|cffffd200Nate's Toolkit nameplates are off|r (General): the game draws your plates.")
    else
        panel.sub:SetText(HINT)
    end
    for _, b in ipairs(listButtons) do
        if b.key == E.element then
            b.bg:SetColorTexture(1, 0.82, 0, 0.2); b.text:SetTextColor(1, 0.82, 0)
        else
            b.bg:SetColorTexture(1, 1, 1, 0.06); b.text:SetTextColor(1, 1, 1)
        end
    end
    E.RefreshControls()
    E.RenderSamples()
end

function E.Select(key)
    E.element = key
    E.Refresh()
end

function E.Open()
    if not ns.db or not ns.db.nameplates or not ns.db.nameplates.style then return end
    if SettingsPanel and SettingsPanel:IsShown() then pcall(HideUIPanel, SettingsPanel) end
    Build()
    PS.Editor = E
    panel:Show()
    E.Select(E.element)
end

function E.Close()
    if panel and panel:IsShown() then panel:Hide() end
    if ColorPickerFrame and ColorPickerFrame:IsShown() then ColorPickerFrame:Hide() end
end

function E.IsOpen() return panel ~= nil and panel:IsShown() end
