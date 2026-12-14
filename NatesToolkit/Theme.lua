-- Nate's Toolkit theme: the modern look shared by every window (options, editors) and the "look" switch for the
-- things drawn in the game world (unit frames, tooltips, alerts, buff reminders, totems).
--
-- Settings windows always use it: dark flat panels, thin borders, one blue accent, flat buttons, square check
-- boxes and thin sliders. In the game world general.look picks "modern" (flat icons with thin borders, flat bars)
-- or "classic" (the Blizzard-style proc ring, textured bars). T.ApplyLook writes the matching unit frame and
-- tooltip settings; alerts and totems read the switch live.

local _, ns = ...

local T = {}
ns.Theme = T

local WHITE = "Interface\\Buttons\\WHITE8X8"
T.WHITE = WHITE
T.FONT = "Fonts\\ARIALN.TTF"

T.C = {
    bg     = { 0.067, 0.067, 0.075, 0.97 }, -- window background
    panel  = { 0.10, 0.10, 0.112, 1 },      -- title bar, side list, sample area
    field  = { 0.15, 0.15, 0.17, 1 },       -- buttons, boxes, slider tracks
    edge   = { 0.26, 0.26, 0.30, 1 },       -- borders of controls
    border = { 0, 0, 0, 1 },                -- window and icon borders
    line   = { 1, 1, 1, 0.07 },             -- separators
    accent = { 0.25, 0.75, 1, 1 },          -- Nate's Toolkit blue
    select = { 0.11, 0.31, 0.43, 1 },       -- selected button / list row
    text   = { 0.92, 0.92, 0.94, 1 },
    muted  = { 0.56, 0.57, 0.62, 1 },
    off    = { 0.42, 0.42, 0.46, 1 },
}
local C = T.C

T.ACCENT_HEX = "40c0ff"
-- "Nate's Toolkit" in the accent colour, then the window's name in white
function T.TitleText(name)
    return "|cff" .. T.ACCENT_HEX .. "Nate's Toolkit|r" .. (name and ("  |cffeeeeee" .. name .. "|r") or "")
end

function T.Modern()
    return not (ns.db and ns.db.general and ns.db.general.look == "classic")
end

---------------------------------------------------------------------------
-- Building blocks
---------------------------------------------------------------------------

function T.Font(fs, size, color, flags)
    local ok = pcall(fs.SetFont, fs, T.FONT, size or 13, flags or "")
    if not ok or not fs:GetFont() then pcall(fs.SetFontObject, fs, GameFontHighlight) end
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.7)
    if color then fs:SetTextColor(color[1], color[2], color[3], color[4] or 1) end
    return fs
end

-- A font string with the theme font. Created from a template so it always has a font, even before SetFont.
function T.Text(parent, size, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontHighlight")
    T.Font(fs, size, color or C.text)
    fs:SetJustifyH("LEFT")
    return fs
end

function T.Fill(f, c, layer, sub)
    local t = f:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
    t:SetAllPoints()
    t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    return t
end

function T.SetBorderColor(edges, c, a)
    for _, e in ipairs(edges) do e:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1) end
end

-- Four thin edges inside f (out > 0 puts them outside, by that many pixels).
function T.Border(f, c, size, layer, out)
    size, out = size or 1, out or 0
    local e = {}
    for i = 1, 4 do e[i] = f:CreateTexture(nil, layer or "BORDER", nil, 7) end
    e[1]:SetPoint("TOPLEFT", -out, out); e[1]:SetPoint("TOPRIGHT", out, out); e[1]:SetHeight(size)
    e[2]:SetPoint("BOTTOMLEFT", -out, -out); e[2]:SetPoint("BOTTOMRIGHT", out, -out); e[2]:SetHeight(size)
    e[3]:SetPoint("TOPLEFT", -out, out); e[3]:SetPoint("BOTTOMLEFT", -out, -out); e[3]:SetWidth(size)
    e[4]:SetPoint("TOPRIGHT", out, out); e[4]:SetPoint("BOTTOMRIGHT", out, -out); e[4]:SetWidth(size)
    T.SetBorderColor(e, c or C.border)
    return e
end

function T.ShowEdges(edges, shown)
    for _, e in ipairs(edges) do e:SetShown(shown) end
end

-- A dark panel with a thin border: windows, the sample area, the options page.
function T.Panel(f, bg, border)
    f.ntkBg = T.Fill(f, bg or C.bg, "BACKGROUND", -8)
    f.ntkEdges = T.Border(f, border or C.border)
    return f
end

-- A thin line, horizontal unless vertical is true.
function T.Line(parent, c, vertical)
    local t = parent:CreateTexture(nil, "ARTWORK")
    c = c or C.line
    t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    if vertical then t:SetWidth(1) else t:SetHeight(1) end
    return t
end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------

local function PaintButton(b)
    local enabled = b:IsEnabled()
    local bg = (b.selected and enabled) and C.select or C.field
    b.bg:SetColorTexture(bg[1], bg[2], bg[3], bg[4])
    T.SetBorderColor(b.edges, b.selected and enabled and C.accent or C.edge, b.selected and 0.9 or 1)
    b.mark:SetShown(b.selected and enabled and b.underline or false)
    local fs = b:GetFontString()
    if fs then
        local c = (not enabled) and C.off or (b.selected and { 1, 1, 1 } or C.text)
        fs:SetTextColor(c[1], c[2], c[3])
    end
end
T.PaintButton = PaintButton

-- A flat button. b:SetSelected(on) marks it as the chosen one (tabs, choices). LockHighlight / UnlockHighlight
-- do the same, so code written for Blizzard's buttons keeps working.
function T.Button(parent, width, height, text, onClick, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 100, height or 22)
    b.bg = T.Fill(b, C.field)
    b.edges = T.Border(b, C.edge)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetColorTexture(1, 1, 1, 0.07)
    b:SetHighlightTexture(hl)
    hl:ClearAllPoints()
    hl:SetPoint("TOPLEFT", 1, -1)
    hl:SetPoint("BOTTOMRIGHT", -1, 1)
    b.mark = b:CreateTexture(nil, "ARTWORK")
    b.mark:SetPoint("BOTTOMLEFT", 1, 1)
    b.mark:SetPoint("BOTTOMRIGHT", -1, 1)
    b.mark:SetHeight(2)
    b.mark:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    b.mark:Hide()
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    T.Font(fs, 13, C.text)
    fs:SetPoint("LEFT", 4, 0)
    fs:SetPoint("RIGHT", -4, 0)
    fs:SetWordWrap(false)
    b:SetFontString(fs)
    b:SetText(text or "")
    b:SetPushedTextOffset(0, -1)
    if onClick then b:SetScript("OnClick", onClick) end
    if tip then
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(text)
            GameTooltip:AddLine(tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    b:HookScript("OnEnable", PaintButton)
    b:HookScript("OnDisable", PaintButton)
    function b:SetSelected(on) self.selected = on and true or false; PaintButton(self) end
    function b:LockHighlight() self:SetSelected(true) end
    function b:UnlockHighlight() self:SetSelected(false) end
    PaintButton(b)
    return b
end

-- A tab: a flat button with an accent line under it while it's the open one.
function T.Tab(parent, width, height, text, onClick)
    local b = T.Button(parent, width, height or 24, text, onClick)
    b.underline = true
    return b
end

-- A small square close button with an X.
function T.CloseButton(parent, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(22, 22)
    local lines = {}
    for i, angle in ipairs({ math.pi / 4, -math.pi / 4 }) do
        local l = b:CreateTexture(nil, "ARTWORK")
        l:SetColorTexture(1, 1, 1, 1)
        l:SetSize(13, 2)
        l:SetPoint("CENTER")
        if not pcall(l.SetRotation, l, angle) then l:Hide() end
        lines[i] = l
    end
    local function Paint(hover)
        local c = hover and { 1, 0.35, 0.3 } or C.muted
        for _, l in ipairs(lines) do l:SetVertexColor(c[1], c[2], c[3], 1) end
    end
    if not lines[1]:IsShown() then
        local x = T.Text(b, 16, C.muted)
        x:SetPoint("CENTER")
        x:SetText("X")
    end
    Paint(false)
    b:SetScript("OnEnter", function() Paint(true) end)
    b:SetScript("OnLeave", function() Paint(false) end)
    b:SetScript("OnClick", onClick or function() parent:Hide() end)
    return b
end

---------------------------------------------------------------------------
-- Check boxes, sliders, text boxes
---------------------------------------------------------------------------

-- A square check box: an accent square inside while ticked. radio = a smaller square (one of a group).
function T.Check(parent, size, radio)
    size = size or 16
    local cb = CreateFrame("CheckButton", nil, parent)
    cb:SetSize(size, size)
    cb.bg = T.Fill(cb, C.field)
    cb.edges = T.Border(cb, C.edge)
    -- textures handed to the button first, placed after (a button may re-anchor a texture it's given)
    local inset = radio and 4 or 3
    local function Place(tex)
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", inset, -inset)
        tex:SetPoint("BOTTOMRIGHT", -inset, inset)
    end
    local tick = cb:CreateTexture(nil, "ARTWORK")
    tick:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    cb:SetCheckedTexture(tick)
    Place(tick)
    local dtick = cb:CreateTexture(nil, "ARTWORK")
    dtick:SetColorTexture(C.off[1], C.off[2], C.off[3], 1)
    cb:SetDisabledCheckedTexture(dtick)
    Place(dtick)
    local hl = cb:CreateTexture(nil, "HIGHLIGHT")
    hl:SetColorTexture(1, 1, 1, 0.1)
    cb:SetHighlightTexture(hl)
    hl:ClearAllPoints()
    hl:SetPoint("TOPLEFT", 1, -1)
    hl:SetPoint("BOTTOMRIGHT", -1, 1)
    cb:HookScript("OnEnable", function(self) self:SetAlpha(1) end)
    cb:HookScript("OnDisable", function(self) self:SetAlpha(0.6) end)
    return cb
end

-- A thin slider: a dark track, filled in the accent colour up to a small light thumb.
function T.Slider(parent, width)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(width or 250, 14)
    s:SetHitRectInsets(0, 0, -4, -4)
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(4)
    track:SetColorTexture(C.field[1], C.field[2], C.field[3], 1)
    s:SetThumbTexture(WHITE)
    local thumb = s:GetThumbTexture()
    thumb:SetSize(8, 14)
    thumb:SetVertexColor(0.92, 0.92, 0.95, 1)
    local fill = s:CreateTexture(nil, "BORDER")
    fill:SetPoint("LEFT", track, "LEFT")
    fill:SetPoint("RIGHT", thumb, "CENTER")
    fill:SetHeight(4)
    fill:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    s.track, s.fill = track, fill
    s:HookScript("OnEnable", function(self) self.fill:SetAlpha(1); self:GetThumbTexture():SetAlpha(1) end)
    s:HookScript("OnDisable", function(self) self.fill:SetAlpha(0.35); self:GetThumbTexture():SetAlpha(0.5) end)
    return s
end

-- A flat text box.
function T.Input(parent, width, height)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetSize(width or 200, height or 22)
    box:SetAutoFocus(false)
    T.Fill(box, C.field)
    box.edges = T.Border(box, C.edge)
    box:SetFontObject(ChatFontNormal)
    pcall(box.SetFont, box, T.FONT, 13, "")
    box:SetTextInsets(6, 6, 0, 0)
    box:SetTextColor(C.text[1], C.text[2], C.text[3])
    box:SetScript("OnEditFocusGained", function(self) T.SetBorderColor(self.edges, C.accent) end)
    box:SetScript("OnEditFocusLost", function(self) T.SetBorderColor(self.edges, C.edge) end)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    return box
end

-- The scroll bar of a UIPanelScrollFrameTemplate scroll frame: no arrows, a thin flat thumb.
function T.SkinScroll(scroll)
    pcall(function()
        local name = scroll:GetName()
        local sb = scroll.ScrollBar or (name and _G[name .. "ScrollBar"])
        if not sb then return end
        local up = sb.ScrollUpButton or (name and _G[name .. "ScrollBarScrollUpButton"])
        local down = sb.ScrollDownButton or (name and _G[name .. "ScrollBarScrollDownButton"])
        for _, btn in ipairs({ up, down }) do
            if btn then btn:SetAlpha(0); btn:EnableMouse(false); btn:SetSize(1, 1) end
        end
        for _, r in ipairs({ sb:GetRegions() }) do
            if r.IsObjectType and r:IsObjectType("Texture") then r:SetAlpha(0) end
        end
        sb:SetThumbTexture(WHITE)
        local th = sb:GetThumbTexture()
        th:SetAlpha(1)
        th:SetSize(5, 40)
        th:SetVertexColor(0.38, 0.38, 0.44, 1)
        sb:SetWidth(8)
        sb:ClearAllPoints()
        sb:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 8, 0)
        sb:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 8, 0)
        local track = sb:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("TOP")
        track:SetPoint("BOTTOM")
        track:SetWidth(5)
        track:SetColorTexture(1, 1, 1, 0.05)
    end)
end

---------------------------------------------------------------------------
-- Windows (the editors)
---------------------------------------------------------------------------

-- A movable dark window with a title bar, the title in the accent colour and a close button.
-- Returns the frame; f.titleBar, f.title, f.sub, f.close.
function T.Window(name, width, height, title, sub)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(width, height)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    T.Panel(f, C.bg, C.border)
    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetHeight(30)
    T.Fill(bar, C.panel)
    local acc = T.Line(bar, { C.accent[1], C.accent[2], C.accent[3], 0.55 })
    acc:SetPoint("BOTTOMLEFT")
    acc:SetPoint("BOTTOMRIGHT")
    f.titleBar = bar
    f.title = T.Text(bar, 15)
    f.title:SetPoint("LEFT", 10, 0)
    f.title:SetText(T.TitleText(title))
    if sub then
        f.sub = T.Text(f, 12, C.muted)
        f.sub:SetPoint("TOPLEFT", 12, -38)
        f.sub:SetText(sub)
    end
    f.close = T.CloseButton(f)
    f.close:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    return f
end

-- A row in a window's side list: flat, accent bar on the left while selected.
function T.ListButton(parent, width, height, text)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height or 22)
    b.bg = T.Fill(b, { 0, 0, 0, 0 })
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.06)
    b:SetHighlightTexture(hl)
    b.bar = b:CreateTexture(nil, "ARTWORK")
    b.bar:SetPoint("TOPLEFT")
    b.bar:SetPoint("BOTTOMLEFT")
    b.bar:SetWidth(2)
    b.bar:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    b.bar:Hide()
    b.text = T.Text(b, 13, C.text)
    b.text:SetPoint("LEFT", 10, 0)
    b.text:SetPoint("RIGHT", -4, 0)
    b.text:SetWordWrap(false)
    b.text:SetText(text or "")
    function b:SetSelected(on)
        self.bar:SetShown(on and true or false)
        if on then self.bg:SetColorTexture(C.select[1], C.select[2], C.select[3], 0.55)
        else self.bg:SetColorTexture(0, 0, 0, 0) end
        local c = on and { 1, 1, 1 } or C.text
        self.text:SetTextColor(c[1], c[2], c[3])
    end
    return b
end

-- A section header: accent text with a faint line under it.
function T.Header(parent, text, width)
    local fs = T.Text(parent, 14, C.accent)
    fs:SetText(text)
    local line = T.Line(parent)
    line:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -4)
    line:SetWidth(width or 280)
    return fs, line
end

---------------------------------------------------------------------------
-- Icons in the game world (alerts, totems): a thin black frame around a cropped icon
---------------------------------------------------------------------------

function T.IconFrame(host, icon)
    if icon then pcall(icon.SetTexCoord, icon, 0.08, 0.92, 0.08, 0.92) end
    local edges = T.Border(host, C.border, 1, "OVERLAY", 1)
    host.ntkIconEdges = edges
    return edges
end

---------------------------------------------------------------------------
-- The look switch
---------------------------------------------------------------------------

-- Unit frame settings each look sets (only the look: sizes, positions and texts stay yours).
local UF_LOOK = {
    modern = { border = "thin", bgAlpha = 0.85, health = "flat", power = "flat", portraitStyle = "3d", shape = "square" },
    classic = { border = "shadow", bgAlpha = 0.75, health = "blizzard", power = "blizzard", portraitStyle = "2d",
        shape = "round" },
}

local function LookKey(look)
    if look == nil then look = ns.db and ns.db.general and ns.db.general.look end
    return look == "classic" and "classic" or "modern"
end

-- One unit frame's look parts (look: nil = the current one). element: only that part ("health", "power",
-- "portrait"); nil = all of them. Used by the switch and when a frame or part is reset to its defaults.
function T.WriteFrameLook(s, look, element)
    if type(s) ~= "table" then return end
    local u = UF_LOOK[LookKey(look)]
    if not element or element == "frame" then s.border, s.bgAlpha = u.border, u.bgAlpha end
    if s.health and (not element or element == "frame" or element == "health") then s.health.texture = u.health end
    if s.power and (not element or element == "frame" or element == "power") then s.power.texture = u.power end
    if s.portrait and (not element or element == "frame" or element == "portrait") then
        s.portrait.style, s.portrait.shape = u.portraitStyle, u.shape
    end
end

-- The tooltip's look parts (look: nil = the current one).
function T.WriteTooltipLook(tt, look)
    if type(tt) ~= "table" then return end
    look = LookKey(look)
    if look == "modern" then
        tt.bg = { r = 0.06, g = 0.06, b = 0.07, a = 0.94 }
        tt.border = { r = 0, g = 0, b = 0, a = 1 }
        tt.borderSize = 1
        for _, k in ipairs({ "health", "power" }) do
            if type(tt[k]) == "table" then tt[k].texture = "flat" end
        end
    else
        tt.bg = { r = 0.05, g = 0.05, b = 0.07, a = 0.92 }
        tt.border = { r = 0.32, g = 0.32, b = 0.36, a = 1 }
        for _, k in ipairs({ "health", "power" }) do
            if type(tt[k]) == "table" then tt[k].texture = "blizzard" end
        end
    end
end

-- Writes the chosen look into the unit frame and tooltip settings (no redraw: settings may still be loading).
function T.WriteLook(look)
    if not ns.db then return end
    look = LookKey(look)
    ns.db.general.look = look
    local uf = ns.db.unitframes
    if uf and uf.frames then
        for _, s in pairs(uf.frames) do T.WriteFrameLook(s, look) end
    end
    T.WriteTooltipLook(ns.db.tooltip, look)
end

-- The General tab's switch: write the look, then redraw everything.
function T.ApplyLook(look)
    if not ns.db then return end
    T.WriteLook(look)
    if ns.UF and ns.UF.Apply and not (ns.InCombat and ns.InCombat()) then pcall(ns.UF.Apply) end
    if ns.Reload then ns.Reload() end
end
