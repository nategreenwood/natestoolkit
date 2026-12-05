-- Nate's Toolkit unit frame editor (WYSIWYG).
--
-- While editing, every part of the player and target frames gets an outline. Hover to highlight, click to
-- select it, and the editor panel shows that part's settings; changes show on the frames immediately.
-- Drag texts and icons to move them, drag the portrait across to switch sides, drag the cast bar or auras
-- above/below the frame, and drag the frame itself anywhere. The target frame previews your own
-- character when you have no target. Editing is only possible out of combat (the frames are secure).

local _, ns = ...
local C = ns.C

local E = {}
ns.UFEditor = E

E.active = false
E.frameKey = "player"
E.element = "frame"

local panel
local overlays = {}        -- list of overlay buttons
local containers = {}      -- [frameKey .. ":" .. element] = controls container
local listButtons = {}
local frameTabs = {}

local function UF() return ns.UF end
local function FrameCfg() return UF().FrameCfg(E.frameKey) end
local function ElemCfg(frameKey, element)
    local f = UF().FrameCfg(frameKey)
    if element == "frame" then return f end
    return f[element]
end

local function ElementDef(key)
    for _, e in ipairs(UF().ELEMENTS) do if e.key == key then return e end end
end

local function Apply()
    UF().ApplyFrame(E.frameKey)
    E.RefreshOverlays()
end

---------------------------------------------------------------------------
-- Controls
---------------------------------------------------------------------------

local W = 270 -- control width

local function Label(parent, text, template)
    local fs = parent:CreateFontString(nil, "ARTWORK", template or "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

local function NewControl(parent, height)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(W, height)
    return f
end

local function CheckControl(parent, label, get, set)
    local f = NewControl(parent, 22)
    local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    cb:SetPoint("LEFT")
    local fs = Label(f, label, "GameFontHighlight")
    fs:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cb:SetHitRectInsets(0, -(fs:GetStringWidth() + 4), 0, 0)
    cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    function f:Refresh() cb:SetChecked(get() and true or false) end
    return f
end

local function SliderControl(parent, label, get, set, minV, maxV, step, fmt)
    local f = NewControl(parent, 36)
    local title = Label(f, label)
    title:SetPoint("TOPLEFT")
    local value = f:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    value:SetPoint("TOPRIGHT")
    local s = CreateFrame("Slider", nil, f)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(W, 16)
    s:SetPoint("TOPLEFT", 0, -16)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:GetThumbTexture():SetSize(28, 28)
    s:EnableMouseWheel(true)
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(5)
    track:SetColorTexture(0.25, 0.25, 0.3, 0.9)
    fmt = fmt or function(v) return tostring(v) end
    local function Snap(v) return math.floor(v / step + 0.5) * step end
    s:SetScript("OnValueChanged", function(_, v)
        v = Snap(v)
        value:SetText(fmt(v))
        if not f.updating and get() ~= v then set(v) end
    end)
    s:SetScript("OnMouseWheel", function(self, delta)
        self:SetValue(math.max(minV, math.min(maxV, self:GetValue() + delta * step)))
    end)
    function f:Refresh()
        self.updating = true
        local v = get() or minV
        s:SetValue(v)
        value:SetText(fmt(v))
        self.updating = false
    end
    return f
end

-- options: { { value, label }, ... } shown as a row of buttons
local function ChoiceControl(parent, label, get, set, options)
    local f = NewControl(parent, 40)
    local title = Label(f, label)
    title:SetPoint("TOPLEFT")
    local n = #options
    local bw = math.floor((W - (n - 1) * 3) / n)
    f.buttons = {}
    for i, opt in ipairs(options) do
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(bw, 20)
        b:SetPoint("TOPLEFT", (i - 1) * (bw + 3), -15)
        b:SetText(opt[2])
        local fs = b:GetFontString()
        if fs then fs:SetFontObject("GameFontHighlightSmall") end
        b:SetScript("OnClick", function() set(opt[1]) end)
        b.value = opt[1]
        f.buttons[i] = b
    end
    function f:Refresh()
        local v = get()
        for _, b in ipairs(self.buttons) do
            if b.value == v then b:LockHighlight(); b:GetFontString():SetTextColor(1, 0.82, 0)
            else b:UnlockHighlight(); b:GetFontString():SetTextColor(1, 1, 1) end
        end
    end
    return f
end

local function OpenColorPicker(get, set)
    local c = get()
    local orig = { r = c.r, g = c.g, b = c.b }
    local function apply()
        local r, g, b = ColorPickerFrame:GetColorRGB()
        set(r, g, b)
    end
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = c.r, g = c.g, b = c.b, hasOpacity = false,
            swatchFunc = apply,
            cancelFunc = function() set(orig.r, orig.g, orig.b) end,
        })
    else
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.func = apply
        ColorPickerFrame.cancelFunc = function() set(orig.r, orig.g, orig.b) end
        ColorPickerFrame.previousValues = { orig.r, orig.g, orig.b }
        ColorPickerFrame:SetColorRGB(c.r, c.g, c.b)
        ShowUIPanel(ColorPickerFrame)
    end
end

local function ColorControl(parent, label, get, set)
    local f = NewControl(parent, 22)
    local sw = CreateFrame("Button", nil, f)
    sw:SetSize(30, 18)
    sw:SetPoint("LEFT")
    local border = sw:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(1, 1, 1, 0.8)
    local fill = sw:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    local fs = Label(f, label, "GameFontHighlight")
    fs:SetPoint("LEFT", sw, "RIGHT", 6, 0)
    sw:SetScript("OnClick", function() OpenColorPicker(get, set) end)
    function f:Refresh()
        local c = get()
        fill:SetColorTexture(c.r, c.g, c.b, 1)
    end
    return f
end

-- the tooltip editor builds its settings from the same controls
E.Controls = { Label = Label, Check = CheckControl, Slider = SliderControl, Choice = ChoiceControl, Color = ColorControl,
    WIDTH = W }

local POINTS = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }
local function AnchorControl(parent, label, get, set)
    local f = NewControl(parent, 58)
    local title = Label(f, label)
    title:SetPoint("TOPLEFT")
    local hint = Label(f, "where it sits on the part it's attached to", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", 70, -20)
    hint:SetWidth(W - 70)
    f.cells = {}
    for i, point in ipairs(POINTS) do
        local b = CreateFrame("Button", nil, f)
        b:SetSize(18, 12)
        local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
        b:SetPoint("TOPLEFT", col * 20, -15 - row * 14)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b:SetScript("OnClick", function() set(point) end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(point:lower()); GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b.point = point
        f.cells[i] = b
    end
    function f:Refresh()
        local v = get()
        for _, b in ipairs(self.cells) do
            if b.point == v then b.tex:SetColorTexture(1, 0.82, 0, 1) else b.tex:SetColorTexture(0.35, 0.35, 0.4, 0.9) end
        end
    end
    return f
end

---------------------------------------------------------------------------
-- What each kind of element can change
---------------------------------------------------------------------------

local function Pct(v) return math.floor(v * 100 + 0.5) .. "%" end
local function Px(v) return v .. " px" end

local ATTACH = { { "frame", "Frame" }, { "health", "Health" }, { "power", "Power" }, { "portrait", "Portrait" } }

local function Schema(frameKey, element)
    local def = ElementDef(element)
    local t = def.type
    local function get(field) return function() return ElemCfg(frameKey, element)[field] end end
    local function set(field) return function(v) ElemCfg(frameKey, element)[field] = v; Apply() end end
    local function getColor(field) return function() return ElemCfg(frameKey, element)[field] end end
    local function setColor(field) return function(r, g, b)
        local c = ElemCfg(frameKey, element)[field]; c.r, c.g, c.b = r, g, b; Apply()
    end end
    local function showIf(field, value) return function() return ElemCfg(frameKey, element)[field] == value end end
    local function showIfNot(field, value) return function() return ElemCfg(frameKey, element)[field] ~= value end end

    local list = {}
    local function add(ctl, visible) ctl.visibleFn = visible; list[#list + 1] = ctl end
    return function(parent)
        if t == "frame" then
            add(CheckControl(parent, "Show this frame", get("enabled"), set("enabled")))
            add(SliderControl(parent, "Width", get("width"), set("width"), 80, 420, 1, Px))
            add(SliderControl(parent, "Height", get("height"), set("height"), 20, 120, 1, Px))
            add(SliderControl(parent, "Scale (or mouse wheel / corner grip)", get("scale"),
                function(v) UF().SetScale(frameKey, v); E.RefreshOverlays() end, 0.5, 2.5, 0.05, Pct))
            add(SliderControl(parent, "Background opacity", get("bgAlpha"), set("bgAlpha"), 0, 1, 0.05, Pct))
            add(ChoiceControl(parent, "Border", get("border"), set("border"),
                { { "none", "None" }, { "thin", "Thin" }, { "thick", "Thick" }, { "shadow", "Shadow" } }))
            add(ChoiceControl(parent, "Font (both frames)", function() return ns.db.unitframes.font end,
                function(v) ns.db.unitframes.font = v; UF().Apply(); E.RefreshOverlays() end,
                { { "default", "Default" }, { "friz", "Friz" }, { "arial", "Arial" }, { "morpheus", "Morpheus" } }))
        elseif t == "portrait" then
            add(CheckControl(parent, "Show portrait", get("enabled"), set("enabled")))
            add(ChoiceControl(parent, "Style", get("style"), set("style"),
                { { "3d", "3D model" }, { "2d", "Picture" }, { "class", "Class icon" } }))
            add(ChoiceControl(parent, "Side", get("side"), set("side"),
                { { "LEFT", "Left" }, { "RIGHT", "Right" } }))
            add(ChoiceControl(parent, "Shape", get("shape"), set("shape"),
                { { "square", "Square" }, { "round", "Round" } }), showIfNot("style", "3d"))
            add(CheckControl(parent, "Border", get("border"), set("border")))
        elseif t == "health" then
            add(SliderControl(parent, "Height (share of the frame)", get("pct"), set("pct"), 30, 100, 1,
                function(v) return v .. "%" end))
            add(ChoiceControl(parent, "Texture", get("texture"), set("texture"),
                { { "flat", "Flat" }, { "gradient", "Gradient" }, { "smooth", "Smooth" }, { "blizzard", "Blizzard" } }))
            add(ChoiceControl(parent, "Color", get("colorMode"), set("colorMode"),
                { { "class", "Class" }, { "reaction", "Reaction" }, { "health", "By health" }, { "custom", "Custom" } }))
            add(ColorControl(parent, "Custom color", getColor("color"), setColor("color")), showIf("colorMode", "custom"))
            add(SliderControl(parent, "Background opacity", get("bgAlpha"), set("bgAlpha"), 0, 1, 0.05, Pct))
            add(CheckControl(parent, "Fill right to left", get("reverse"), set("reverse")))
            add(CheckControl(parent, "Show incoming heals", get("incoming"), set("incoming")))
            add(ColorControl(parent, "Incoming heal color", getColor("incColor"), setColor("incColor")), showIf("incoming", true))
            add(CheckControl(parent, "Show absorb shields", get("absorbs"), set("absorbs")))
            add(ColorControl(parent, "Absorb color", getColor("absorbColor"), setColor("absorbColor")), showIf("absorbs", true))
        elseif t == "power" then
            add(CheckControl(parent, "Show power bar", get("enabled"), set("enabled")))
            add(ChoiceControl(parent, "Texture", get("texture"), set("texture"),
                { { "flat", "Flat" }, { "gradient", "Gradient" }, { "smooth", "Smooth" }, { "blizzard", "Blizzard" } }))
            add(ChoiceControl(parent, "Color", get("colorMode"), set("colorMode"),
                { { "power", "Power type" }, { "class", "Class" }, { "custom", "Custom" } }))
            add(ColorControl(parent, "Custom color", getColor("color"), setColor("color")), showIf("colorMode", "custom"))
        elseif t == "text" then
            add(CheckControl(parent, "Show", get("enabled"), set("enabled")))
            if def.format == "health" then
                add(ChoiceControl(parent, "Shows", get("format"), set("format"),
                    { { "percent", "%" }, { "current", "Value" }, { "curmax", "Val/Max" }, { "curpct", "Val | %" }, { "deficit", "Missing" } }))
            elseif def.format == "power" then
                add(ChoiceControl(parent, "Shows", get("format"), set("format"),
                    { { "percent", "%" }, { "current", "Value" }, { "curmax", "Val/Max" }, { "curpct", "Val | %" } }))
            end
            add(SliderControl(parent, "Font size", get("size"), set("size"), 7, 28, 1))
            add(ChoiceControl(parent, "Outline", get("outline"), set("outline"),
                { { "", "None" }, { "OUTLINE", "Thin" }, { "THICKOUTLINE", "Thick" } }))
            local colors = { { "white", "White" }, { "class", "Class" }, { "reaction", "Reaction" }, { "custom", "Custom" } }
            if def.level then colors[#colors + 1] = { "difficulty", "Difficulty" } end
            add(ChoiceControl(parent, "Color", get("colorMode"), set("colorMode"), colors))
            add(ColorControl(parent, "Custom color", getColor("color"), setColor("color")), showIf("colorMode", "custom"))
            add(ChoiceControl(parent, "Attached to", get("attach"), set("attach"), ATTACH))
            add(AnchorControl(parent, "Position", get("anchor"), set("anchor")))
            add(SliderControl(parent, "Horizontal offset (or drag it)", get("x"), set("x"), -200, 200, 1))
            add(SliderControl(parent, "Vertical offset", get("y"), set("y"), -100, 100, 1))
            if element == "name" then
                add(SliderControl(parent, "Shorten to (letters, 0 = never)", get("maxLen"), set("maxLen"), 0, 30, 1))
            end
        elseif t == "feedback" then
            add(CheckControl(parent, "Show damage and healing numbers", get("enabled"), set("enabled")))
            add(CheckControl(parent, "Damage taken", get("damage"), set("damage")))
            add(CheckControl(parent, "Healing (and mana gains)", get("heals"), set("heals")))
            add(CheckControl(parent, "Dodge, parry, miss, block...", get("misses"), set("misses")))
            add(SliderControl(parent, "Font size (crits show larger)", get("size"), set("size"), 10, 40, 1))
            add(ChoiceControl(parent, "Attached to", get("attach"), set("attach"), ATTACH))
            add(AnchorControl(parent, "Position", get("anchor"), set("anchor")))
            add(SliderControl(parent, "Horizontal offset (or drag it)", get("x"), set("x"), -200, 200, 1))
            add(SliderControl(parent, "Vertical offset", get("y"), set("y"), -100, 100, 1))
        elseif t == "castbar" then
            add(CheckControl(parent, "Show cast bar", get("enabled"), set("enabled")))
            add(SliderControl(parent, "Height", get("height"), set("height"), 6, 30, 1, Px))
            add(ChoiceControl(parent, "Position (or drag it)", get("position"), set("position"),
                { { "below", "Below" }, { "above", "Above" } }))
            add(SliderControl(parent, "Gap", get("gap"), set("gap"), 0, 30, 1, Px))
            add(CheckControl(parent, "Spell icon", get("icon"), set("icon")))
            add(CheckControl(parent, "Spell name", get("text"), set("text")))
            add(ColorControl(parent, "Bar color", getColor("color"), setColor("color")))
        elseif t == "auras" then
            add(CheckControl(parent, "Show auras", get("enabled"), set("enabled")))
            add(ChoiceControl(parent, "Which", get("filter"), set("filter"),
                { { "debuffs", "Debuffs" }, { "mydebuffs", "My debuffs" }, { "buffs", "Buffs" } }))
            add(SliderControl(parent, "Icon size", get("size"), set("size"), 12, 40, 1, Px))
            add(SliderControl(parent, "How many", get("max"), set("max"), 1, 16, 1))
            add(ChoiceControl(parent, "Position (or drag it)", get("position"), set("position"),
                { { "above", "Above" }, { "below", "Below" } }))
            add(SliderControl(parent, "Gap", get("gap"), set("gap"), 0, 30, 1, Px))
        elseif t == "icon" then
            add(CheckControl(parent, "Show", get("enabled"), set("enabled")))
            add(SliderControl(parent, element == "combo" and "Pip size" or "Size", get("size"), set("size"), 6, 40, 1, Px))
            add(ChoiceControl(parent, "Attached to", get("attach"), set("attach"), ATTACH))
            add(AnchorControl(parent, "Position", get("anchor"), set("anchor")))
            add(SliderControl(parent, "Horizontal offset (or drag it)", get("x"), set("x"), -200, 200, 1))
            add(SliderControl(parent, "Vertical offset", get("y"), set("y"), -100, 100, 1))
        end
        return list
    end
end

local function GetContainer(frameKey, element)
    local id = frameKey .. ":" .. element
    if containers[id] then return containers[id] end
    local box = CreateFrame("Frame", nil, panel.right)
    box:SetPoint("TOPLEFT")
    box:SetSize(W, 400)
    box.controls = Schema(frameKey, element)(box)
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
    containers[id] = box
    return box
end

---------------------------------------------------------------------------
-- Overlays on the frames
---------------------------------------------------------------------------

local function RegionFor(fr, key)
    if key == "frame" then return fr end
    if key == "portrait" then return fr.portraitHolder end
    if key == "auras" then return fr.auraHolder end
    return fr[key]
end

local function ElementShown(fr, key)
    if not fr:IsShown() then return false end
    if key == "frame" then return true end
    local s = fr.cfg[key]
    if key == "resting" and fr.key ~= "player" then return false end
    if key == "combo" and fr.key ~= "target" then return false end
    if key == "power" then return fr.power:IsShown() end
    if key == "portrait" then return fr.portraitHolder:IsShown() end
    if key == "health" then return true end
    return s and s.enabled
end

local function SetOutline(o, r, g, b, a, fillA)
    for _, e in ipairs(o.edges) do e:SetColorTexture(r, g, b, a) end
    o.fill:SetColorTexture(r, g, b, fillA or 0)
end

local function StyleOverlay(o)
    if E.frameKey == o.fr.key and E.element == o.key then
        SetOutline(o, 1, 0.82, 0, 1, 0.12)
    elseif o.hover then
        SetOutline(o, 1, 1, 1, 0.9, 0.08)
    else
        SetOutline(o, 0.4, 0.75, 1, o.key == "frame" and 0.6 or 0.35, 0)
    end
end

local function CursorInFrameUnits(fr)
    local x, y = GetCursorPosition()
    local scale = fr:GetEffectiveScale()
    return x / scale, y / scale
end

local DRAG_OFFSET = { name = true, healthText = true, powerText = true, level = true, combat = true,
    resting = true, leader = true, raidmark = true, combo = true, feedback = true }
-- dragging these big parts moves the whole frame (they cover it, so the frame itself is hard to grab)
local DRAG_FRAME = { frame = true, health = true, power = true, portrait = true }

local function WheelScale(fr, delta)
    if ns.InCombat() then return end
    UF().SetScale(fr.key, (fr.cfg.scale or 1) + delta * 0.05)
    E.RefreshOverlays()
    E.RefreshControls()
end

local function MakeOverlay(fr, key)
    local o = CreateFrame("Button", nil, UIParent)
    o.fr, o.key = fr, key
    o:SetFrameStrata("DIALOG")
    o:SetFrameLevel(key == "frame" and 100 or (DRAG_OFFSET[key] and 130 or 115))
    o.fill = o:CreateTexture(nil, "BACKGROUND")
    o.fill:SetAllPoints()
    o.edges = {}
    for i = 1, 4 do o.edges[i] = o:CreateTexture(nil, "OVERLAY") end
    local e = o.edges
    e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(1)
    e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(1)
    e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(1)
    e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(1)
    o:RegisterForDrag("LeftButton")
    o:RegisterForClicks("LeftButtonUp")

    o:SetScript("OnEnter", function(self)
        self.hover = true
        StyleOverlay(self)
        local def = ElementDef(key)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine((fr.key == "player" and "Player" or "Target") .. ": " .. def.label)
        if DRAG_FRAME[key] then
            GameTooltip:AddLine("Click to edit, drag to move the frame", 1, 1, 1)
            GameTooltip:AddLine("Mouse wheel or the corner grip to resize", 0.7, 0.7, 0.7)
        elseif DRAG_OFFSET[key] then GameTooltip:AddLine("Click to edit, drag to move", 1, 1, 1)
        elseif key == "castbar" or key == "auras" then GameTooltip:AddLine("Click to edit, drag above/below the frame", 1, 1, 1)
        else GameTooltip:AddLine("Click to edit", 1, 1, 1) end
        GameTooltip:Show()
    end)
    o:SetScript("OnLeave", function(self)
        self.hover = false
        StyleOverlay(self)
        GameTooltip:Hide()
    end)
    o:SetScript("OnClick", function() E.Select(fr.key, key) end)

    if DRAG_FRAME[key] then
        o:EnableMouseWheel(true)
        o:SetScript("OnMouseWheel", function(_, delta) WheelScale(fr, delta) end)
    end

    o:SetScript("OnDragStart", function(self)
        if ns.InCombat() then return end
        E.Select(fr.key, key)
        if DRAG_FRAME[key] then
            fr:StartMoving()
            self.moving = true
        elseif DRAG_OFFSET[key] then
            local s = fr.cfg[key]
            local cx, cy = CursorInFrameUnits(fr)
            self.drag = { cx = cx, cy = cy, x = s.x, y = s.y }
            self:SetScript("OnUpdate", function()
                local nx, ny = CursorInFrameUnits(fr)
                s.x = math.floor(self.drag.x + (nx - self.drag.cx) + 0.5)
                s.y = math.floor(self.drag.y + (ny - self.drag.cy) + 0.5)
                UF().LayoutElement(fr, key)
            end)
        else
            self.drag = {}
        end
    end)
    o:SetScript("OnDragStop", function(self)
        if self.moving then
            fr:StopMovingOrSizing()
            UF().SavePosition(fr)
            self.moving = nil
        elseif self.drag then
            self:SetScript("OnUpdate", nil)
            local s = fr.cfg[key]
            local cx, cy = CursorInFrameUnits(fr)
            local _, bottom, _, height = fr:GetRect()
            if (key == "castbar" or key == "auras") and bottom then
                s.position = (cy > bottom + height / 2) and "above" or "below"
            end
            self.drag = nil
            Apply()
        end
        E.RefreshControls()
    end)
    o:Hide()
    overlays[#overlays + 1] = o
    return o
end

local function PlaceOverlay(o)
    local fr, key = o.fr, o.key
    local region = RegionFor(fr, key)
    o:ClearAllPoints()
    o:SetScale(fr:GetEffectiveScale() / UIParent:GetEffectiveScale())
    if key == "frame" or key == "health" or key == "power" or key == "portrait" or key == "castbar" then
        o:SetAllPoints(region)
    else
        local w, h = region:GetSize()
        if C.IsSecret(w) or C.IsSecret(h) then w, h = 0, 0 end
        o:SetPoint("CENTER", region, "CENTER")
        o:SetSize(math.max(w or 0, 24) + 4, math.max(h or 0, 12) + 4)
    end
end

-- Resize grip on a frame's bottom-right corner: drag away from the frame's centre to grow it.
local grips = {}
local function CursorDistance(cx, cy)
    local mx, my = GetCursorPosition()
    local dx, dy = mx - cx, my - cy
    return math.max(1, math.sqrt(dx * dx + dy * dy))
end

local function MakeGrip(fr)
    local g = CreateFrame("Button", nil, UIParent)
    g.fr = fr
    g:SetSize(18, 18)
    g:SetFrameStrata("DIALOG")
    g:SetFrameLevel(150)
    g:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    g:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    g:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    g:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Drag to resize the " .. (fr.key == "player" and "player" or "target") .. " frame")
        GameTooltip:Show()
    end)
    g:SetScript("OnLeave", function() GameTooltip:Hide() end)
    g:SetScript("OnMouseDown", function(self)
        if ns.InCombat() then return end
        E.Select(fr.key, "frame")
        local cx, cy = fr:GetCenter()
        if not cx then return end
        -- the frame's centre in screen pixels, fixed for the whole drag
        local es = fr:GetEffectiveScale()
        self.cx, self.cy = cx * es, cy * es
        self.startScale = fr.cfg.scale or 1
        self.startDist = CursorDistance(self.cx, self.cy)
        self:SetScript("OnUpdate", function()
            UF().SetScale(fr.key, self.startScale * CursorDistance(self.cx, self.cy) / self.startDist)
        end)
    end)
    g:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
        E.RefreshOverlays()
        E.RefreshControls()
    end)
    g:Hide()
    grips[#grips + 1] = g
end

local overlaysFor = {}
local function EnsureOverlays()
    for _, key in ipairs({ "player", "target" }) do
        local fr = UF().frames[key]
        if fr and not overlaysFor[key] then
            overlaysFor[key] = true
            for _, def in ipairs(UF().ELEMENTS) do
                if not def.only or def.only == key then MakeOverlay(fr, def.key) end
            end
            MakeGrip(fr)
        end
    end
end

function E.RefreshOverlays()
    if not E.active then return end
    EnsureOverlays() -- a frame switched on in the editor gets its outlines too
    for _, o in ipairs(overlays) do
        local show = ElementShown(o.fr, o.key)
        if show then PlaceOverlay(o) end
        o:SetShown(show)
        StyleOverlay(o)
    end
    for _, g in ipairs(grips) do
        local show = g.fr:IsShown()
        if show then
            g:ClearAllPoints()
            g:SetPoint("BOTTOMRIGHT", g.fr, "BOTTOMRIGHT", 0, 0)
        end
        g:SetShown(show)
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

local function Build()
    if panel then return end
    local ok, f = pcall(CreateFrame, "Frame", "NatesToolkitUFEditor", UIParent, "BackdropTemplate")
    if not ok then f = CreateFrame("Frame", "NatesToolkitUFEditor", UIParent) end
    panel = f
    f:SetSize(470, 600)
    f:SetPoint("RIGHT", UIParent, "RIGHT", -60, 40)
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
    tinsert(UISpecialFrames, "NatesToolkitUFEditor") -- Esc closes it
    f:SetScript("OnHide", function() E.Close() end)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("|cff40c0ffNate's|r |cffffd200Toolkit|r  Unit Frame Editor")
    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("TOPLEFT", 12, -30)
    sub:SetText("Click a part of a frame to edit it. Drag parts and frames to move them.")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)

    -- frame tabs
    local x = 12
    for _, key in ipairs({ "player", "target" }) do
        local b = SmallButton(f, 80, key == "player" and "Player" or "Target", function() E.Select(key, E.element) end)
        b:SetPoint("TOPLEFT", x, -48)
        frameTabs[key] = b
        x = x + 84
    end

    -- element list
    local list = CreateFrame("Frame", nil, f)
    list:SetPoint("TOPLEFT", 12, -80)
    list:SetSize(150, 420)
    for i, def in ipairs(ns.UF.ELEMENTS) do
        local b = CreateFrame("Button", nil, list)
        b:SetSize(150, 20)
        b:SetPoint("TOPLEFT", 0, -(i - 1) * 22)
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.text:SetPoint("LEFT", 6, 0)
        b.text:SetText(def.label)
        b.def = def
        b:SetScript("OnClick", function() E.Select(E.frameKey, def.key) end)
        listButtons[#listButtons + 1] = b
    end

    -- settings area
    local header = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    header:SetPoint("TOPLEFT", 180, -82)
    f.header = header
    local right = CreateFrame("Frame", nil, f)
    right:SetPoint("TOPLEFT", 180, -104)
    right:SetSize(W, 430)
    f.right = right

    -- bottom row
    local presetLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    presetLabel:SetPoint("BOTTOMLEFT", 12, 44)
    presetLabel:SetText("Style preset for this frame:")
    local px = 170
    for _, p in ipairs({ { "modern", "Modern" }, { "minimal", "Minimal" }, { "classic", "Classic" } }) do
        local b = SmallButton(f, 80, p[2], function()
            ns.UF.ApplyPreset(E.frameKey, p[1]); E.RefreshOverlays(); E.RefreshControls()
        end)
        b:SetPoint("BOTTOMLEFT", px, 38)
        px = px + 84
    end
    local resetEl = SmallButton(f, 110, "Reset this part", function()
        ns.UF.Reset(E.frameKey, E.element); E.RefreshOverlays(); E.RefreshControls()
    end)
    resetEl:SetPoint("BOTTOMLEFT", 12, 10)
    local resetFr = SmallButton(f, 110, "Reset frame", function()
        ns.UF.Reset(E.frameKey); E.RefreshOverlays(); E.RefreshControls()
    end)
    resetFr:SetPoint("BOTTOMLEFT", 126, 10)
    local done = SmallButton(f, 100, "Done", function() E.Close() end)
    done:SetPoint("BOTTOMRIGHT", -12, 10)

    -- keep outlines matching the frames (sizes change as texts change)
    local acc = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc > 0.25 then acc = 0; E.RefreshOverlays() end
    end)
end

function E.RefreshControls()
    if not panel then return end
    for _, box in pairs(containers) do box:Hide() end
    local box = GetContainer(E.frameKey, E.element)
    box:Show()
    box:Refresh()
end

function E.Select(frameKey, element)
    local def = ElementDef(element)
    if def and def.only and def.only ~= frameKey then element = "frame" end
    E.frameKey, E.element = frameKey, element
    for key, b in pairs(frameTabs) do
        if key == frameKey then b:LockHighlight(); b:GetFontString():SetTextColor(1, 0.82, 0)
        else b:UnlockHighlight(); b:GetFontString():SetTextColor(1, 1, 1) end
    end
    for _, b in ipairs(listButtons) do
        local available = not b.def.only or b.def.only == frameKey
        b:SetShown(available)
        b.bg:SetColorTexture(1, 0.82, 0, b.def.key == element and 0.25 or 0)
    end
    -- keep the list compact when an element doesn't apply to this frame
    local y = 0
    for _, b in ipairs(listButtons) do
        if b:IsShown() then b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -y); y = y + 22 end
    end
    panel.header:SetText((frameKey == "player" and "Player" or "Target") .. " - " .. ElementDef(element).label)
    E.RefreshControls()
    E.RefreshOverlays()
end

function E.Open()
    if ns.InCombat() then ns.Print("Leave combat to edit unit frames.") return end
    local cfg = ns.db.unitframes
    if not cfg.enabled then
        cfg.enabled = true
        ns.Print("Unit frames turned on. You can turn them off on the Unit Frames tab (/ntk).")
    end
    ns.UF.Apply()
    ns.UF.SetPreview(true)
    if SettingsPanel and SettingsPanel:IsShown() then pcall(HideUIPanel, SettingsPanel) end
    Build()
    EnsureOverlays()
    E.active = true
    panel:Show()
    E.Select(E.frameKey, E.element)
end

function E.Close()
    if not E.active then return end
    E.active = false
    for _, o in ipairs(overlays) do o:Hide() end
    for _, g in ipairs(grips) do g:SetScript("OnUpdate", nil); g:Hide() end
    if panel and panel:IsShown() then panel:Hide() end
    if ColorPickerFrame and ColorPickerFrame:IsShown() then ColorPickerFrame:Hide() end
    if not ns.InCombat() then
        ns.UF.SetPreview(false)
        ns.UF.Apply()
    end
end

ns.On("PLAYER_REGEN_DISABLED", function()
    if E.active then
        E.Close()
        ns.Print("Unit frame editor closed - you entered combat.")
    end
end)
