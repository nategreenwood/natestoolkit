-- Nate's Toolkit unit frames: modern player and target frames, configured in the WYSIWYG editor (UFEditor.lua).
--
-- WoW Forever hides unit health and power from addons (secret values). These frames never read them:
--   * bars fill natively from UnitHealth / UnitHealthMax (StatusBar accepts secret values);
--   * texts are built by the client's own formatters (AbbreviateNumbers, UnitHealthPercent with
--     CurveConstants.ScaleTo100, string.format("%s")) and handed straight to SetText;
--   * "health" coloring is evaluated by the client through a color curve;
--   * cast bars use the client's cast duration objects (UnitCastingDuration + SetTimerDuration);
--   * target auras use the native aura display (AuraContainer), like proc alerts.
-- The frames themselves are secure unit buttons (click to target, right-click menu), so they are only
-- created, moved or resized out of combat.

local _, ns = ...
local C = ns.C

local UF = {}
ns.UF = UF

UF.frames = {}
local pendingApply = false

---------------------------------------------------------------------------
-- Defaults
---------------------------------------------------------------------------

local function Text(attach, anchor, x, y, size, colorMode, extra)
    local t = { enabled = true, attach = attach, anchor = anchor, x = x, y = y, size = size,
        outline = "OUTLINE", colorMode = colorMode, color = { r = 1, g = 1, b = 1 } }
    for k, v in pairs(extra or {}) do t[k] = v end
    return t
end

local function Icon(attach, anchor, x, y, size, enabled)
    return { enabled = enabled ~= false, attach = attach, anchor = anchor, x = x, y = y, size = size }
end

local function FrameDefaults(unit)
    local isPlayer = unit == "player"
    return {
        enabled = true,
        point = { "CENTER", "UIParent", "CENTER", isPlayer and -300 or 300, -200 },
        width = 240, height = 54, scale = 1,
        bgAlpha = 0.85, border = "thin",
        portrait = { enabled = true, style = "3d", side = isPlayer and "LEFT" or "RIGHT", shape = "square", border = true },
        health = { pct = 70, texture = "flat", colorMode = "class", color = { r = 0.2, g = 0.8, b = 0.3 },
            bgAlpha = 0.35, reverse = false,
            incoming = true, incColor = { r = 0.35, g = 1, b = 0.45 },
            absorbs = true, absorbColor = { r = 0.6, g = 0.9, b = 1 } },
        feedback = { enabled = true, attach = isPlayer and "portrait" or "health", anchor = "CENTER", x = 0, y = 0,
            size = 22, damage = true, heals = true, misses = true },
        power = { enabled = true, texture = "flat", colorMode = "power", color = { r = 0.3, g = 0.5, b = 1 } },
        name = Text("health", "TOPLEFT", 5, -3, 12, isPlayer and "white" or "reaction", { maxLen = 0 }),
        healthText = Text("health", "BOTTOMRIGHT", -5, 3, 11, "white", { format = "curpct" }),
        powerText = Text("power", "RIGHT", -5, 0, 9, "white", { format = "current" }),
        level = Text("health", "BOTTOMLEFT", 5, 3, 10, "difficulty"),
        castbar = { enabled = not isPlayer, height = 14, position = "below", gap = 4, icon = true, text = true,
            color = { r = 1, g = 0.72, b = 0.1 } },
        auras = { enabled = not isPlayer, filter = "debuffs", size = 22, max = 8, position = "above", gap = 4 },
        combat = Icon("frame", isPlayer and "TOPRIGHT" or "TOPLEFT", isPlayer and 6 or -6, 6, 18),
        resting = Icon("frame", "TOPLEFT", -6, 6, 18, isPlayer),
        leader = Icon("frame", "TOP", -14, 8, 14),
        raidmark = Icon("frame", "TOP", 8, 10, 20),
        combo = Icon("frame", "BOTTOM", 0, -8, 10, not isPlayer),
    }
end

UF.DEFAULTS = {
    enabled = false,
    hideBlizzard = true,
    font = "default",
    frames = { player = FrameDefaults("player"), target = FrameDefaults("target") },
}
UF.FrameDefaults = FrameDefaults

-- Elements shown in the editor, in order. type decides the controls.
UF.ELEMENTS = {
    { key = "frame",      label = "Frame",          type = "frame" },
    { key = "portrait",   label = "Portrait",       type = "portrait" },
    { key = "health",     label = "Health bar",     type = "health" },
    { key = "power",      label = "Power bar",      type = "power" },
    { key = "name",       label = "Name",           type = "text" },
    { key = "healthText", label = "Health text",    type = "text", format = "health" },
    { key = "powerText",  label = "Power text",     type = "text", format = "power" },
    { key = "level",      label = "Level",          type = "text", level = true },
    { key = "feedback",   label = "Damage/heal numbers", type = "feedback" },
    { key = "castbar",    label = "Cast bar",       type = "castbar" },
    { key = "auras",      label = "Auras",          type = "auras" },
    { key = "combat",     label = "Combat icon",    type = "icon" },
    { key = "resting",    label = "Resting icon",   type = "icon", only = "player" },
    { key = "leader",     label = "Leader icon",    type = "icon" },
    { key = "raidmark",   label = "Raid marker",    type = "icon" },
    { key = "combo",      label = "Combo points",   type = "icon", only = "target" },
}

UF.TEXTURES = {
    flat     = "Interface\\Buttons\\WHITE8X8",
    gradient = "Interface\\Buttons\\WHITE8X8",
    smooth   = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill",
    blizzard = "Interface\\TargetingFrame\\UI-StatusBar",
}

UF.FONTS = {
    default = nil, -- the game's standard font
    friz    = "Fonts\\FRIZQT__.TTF",
    arial   = "Fonts\\ARIALN.TTF",
    morpheus = "Fonts\\MORPHEUS.TTF",
    skurri  = "Fonts\\skurri.ttf",
}

local function DeepDefaults(src, dst)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            DeepDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end
UF.DeepDefaults = DeepDefaults

local function Cfg() return ns.db.unitframes end
function UF.FrameCfg(key) return Cfg().frames[key] end

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()

local function FontPath()
    local f = UF.FONTS[Cfg().font]
    if f then return f end
    return (GameFontNormal:GetFont())
end

local function SetFont(fs, size, outline)
    fs:SetFont(FontPath(), size, outline or "")
end

local function Plain(v) if C.IsSecret(v) then return nil end return v end

local function Edges(frame, layer)
    local t = {}
    for i = 1, 4 do t[i] = frame:CreateTexture(nil, layer or "BORDER", nil, 7) end
    return t
end

local function PlaceEdges(edges, region, size, r, g, b, a, outset)
    outset = outset or size
    local e = edges
    for i = 1, 4 do e[i]:ClearAllPoints(); e[i]:SetColorTexture(r, g, b, a); e[i]:Show() end
    e[1]:SetPoint("TOPLEFT", region, "TOPLEFT", -outset, outset)
    e[1]:SetPoint("TOPRIGHT", region, "TOPRIGHT", outset, outset)
    e[1]:SetHeight(size)
    e[2]:SetPoint("BOTTOMLEFT", region, "BOTTOMLEFT", -outset, -outset)
    e[2]:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", outset, -outset)
    e[2]:SetHeight(size)
    e[3]:SetPoint("TOPLEFT", region, "TOPLEFT", -outset, outset)
    e[3]:SetPoint("BOTTOMLEFT", region, "BOTTOMLEFT", -outset, -outset)
    e[3]:SetWidth(size)
    e[4]:SetPoint("TOPRIGHT", region, "TOPRIGHT", outset, outset)
    e[4]:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", outset, -outset)
    e[4]:SetWidth(size)
end

local function HideEdges(edges) for i = 1, 4 do edges[i]:Hide() end end

local function ApplyBorder(edges, shadow, region, style)
    HideEdges(edges)
    if shadow then HideEdges(shadow) end
    if style == "thin" then
        PlaceEdges(edges, region, 1, 0, 0, 0, 1)
    elseif style == "thick" then
        PlaceEdges(edges, region, 2, 0, 0, 0, 1)
    elseif style == "shadow" then
        PlaceEdges(edges, region, 1, 0, 0, 0, 1)
        if shadow then PlaceEdges(shadow, region, 4, 0, 0, 0, 0.35, 5) end
    end
end

-- The unit whose data a frame shows (the editor previews the target frame with your own data).
local function DataUnit(fr)
    if fr.preview and fr.unit == "target" and C.Ask(UnitExists, "target") ~= true then return "player" end
    return fr.unit
end

local healthCurve
local function HealthColorCurve()
    if healthCurve ~= nil then return healthCurve or nil end
    healthCurve = false
    if C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor then
        local ok, curve = pcall(function()
            local c = C_CurveUtil.CreateColorCurve()
            c:AddPoint(0, CreateColor(0.9, 0.1, 0.1, 1))
            c:AddPoint(0.5, CreateColor(0.95, 0.85, 0.1, 1))
            c:AddPoint(1, CreateColor(0.15, 0.8, 0.25, 1))
            return c
        end)
        if ok then healthCurve = curve end
    end
    return healthCurve or nil
end

-- Deeper reaction colors for health bars (Blizzard's are light, e.g. a salmon red for hostile).
-- Name texts keep Blizzard's lighter ones so they stay readable on top of the bars.
local BAR_REACTION = {
    [1] = { 0.55, 0.05, 0.05 }, -- hated
    [2] = { 0.55, 0.05, 0.05 }, -- hostile
    [3] = { 0.70, 0.25, 0.04 }, -- unfriendly
    [4] = { 0.78, 0.66, 0.08 }, -- neutral
    [5] = { 0.10, 0.52, 0.14 }, -- friendly
    [6] = { 0.10, 0.52, 0.14 },
    [7] = { 0.10, 0.52, 0.14 },
    [8] = { 0.10, 0.52, 0.14 },
}

local function ReactionColor(unit, forBar)
    if C.Ask(UnitIsTapDenied, unit) == true then return 0.5, 0.5, 0.5 end
    local ok, reaction = pcall(UnitReaction, unit, "player")
    reaction = ok and Plain(reaction)
    if forBar and reaction and BAR_REACTION[reaction] then return unpack(BAR_REACTION[reaction]) end
    local c = reaction and FACTION_BAR_COLORS and FACTION_BAR_COLORS[reaction]
    if c then return c.r, c.g, c.b end
    return 0.8, 0.8, 0.2
end

local function ClassColor(unit, forBar)
    if C.Ask(UnitIsPlayer, unit) == true then
        local ok, _, class = pcall(UnitClass, unit)
        class = ok and Plain(class)
        local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then return c.r, c.g, c.b end
    end
    return ReactionColor(unit, forBar)
end

local function ColorBar(bar, texKey, r, g, b)
    local tex = bar:GetStatusBarTexture()
    if texKey == "gradient" and not (C.IsSecret(r) or C.IsSecret(g) or C.IsSecret(b)) and CreateColor and tex.SetGradient then
        bar:SetStatusBarColor(1, 1, 1)
        pcall(tex.SetGradient, tex, "VERTICAL", CreateColor(r * 0.6, g * 0.6, b * 0.6, 1), CreateColor(r, g, b, 1))
    else
        bar:SetStatusBarColor(r, g, b)
    end
end

---------------------------------------------------------------------------
-- Building a frame
---------------------------------------------------------------------------

local function NewBar(parent)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    return bar
end

local function NewText(parent)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetWordWrap(false)
    return fs
end

local function NewIcon(parent, layer)
    local t = parent:CreateTexture(nil, layer or "OVERLAY", nil, 6)
    t:Hide()
    return t
end

local function Create(key)
    local unit = key
    local fr = CreateFrame("Button", "NatesToolkit" .. (key == "player" and "Player" or "Target") .. "Frame", UIParent,
        "SecureUnitButtonTemplate")
    fr.key, fr.unit = key, unit
    fr:SetAttribute("unit", unit)
    fr:SetAttribute("*type1", "target")
    fr:SetAttribute("*type2", "togglemenu")
    fr:RegisterForClicks("AnyUp")
    fr:SetMovable(true)
    fr:SetClampedToScreen(true)
    fr:SetFrameStrata("LOW")
    -- Alt + drag moves the frame any time out of combat (normal clicks still target)
    fr:RegisterForDrag("LeftButton")
    fr:SetScript("OnDragStart", function(self)
        if IsAltKeyDown() and not ns.InCombat() then
            self:StartMoving()
            self.sbMoving = true
        end
    end)
    fr:SetScript("OnDragStop", function(self)
        if self.sbMoving then
            self:StopMovingOrSizing()
            self.sbMoving = nil
            UF.SavePosition(self)
        end
    end)
    fr:SetScript("OnEnter", function(self)
        if UnitFrame_OnEnter then pcall(UnitFrame_OnEnter, self) else
            GameTooltip_SetDefaultAnchor(GameTooltip, self)
            GameTooltip:SetUnit(self.unit)
            GameTooltip:Show()
        end
    end)
    fr:SetScript("OnLeave", function(self)
        if UnitFrame_OnLeave then pcall(UnitFrame_OnLeave, self) else GameTooltip:Hide() end
    end)

    -- everything visual lives on an insecure child
    local c = CreateFrame("Frame", nil, fr)
    c:SetAllPoints()
    fr.content = c

    fr.bg = c:CreateTexture(nil, "BACKGROUND", nil, -8)
    fr.bg:SetAllPoints()
    fr.edges = Edges(c)
    fr.shadow = Edges(c, "BACKGROUND")

    -- portrait: 3D model, or a texture (2D portrait / class icon)
    fr.portraitHolder = CreateFrame("Frame", nil, c)
    fr.model = CreateFrame("PlayerModel", nil, fr.portraitHolder)
    fr.model:SetAllPoints()
    fr.portraitTex = fr.portraitHolder:CreateTexture(nil, "ARTWORK")
    fr.portraitTex:SetAllPoints()
    fr.portraitMask = fr.portraitHolder:CreateMaskTexture()
    fr.portraitMask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    fr.portraitMask:SetAllPoints()
    fr.portraitBg = fr.portraitHolder:CreateTexture(nil, "BACKGROUND")
    fr.portraitBg:SetAllPoints()
    fr.portraitBg:SetColorTexture(0, 0, 0, 0.6)
    fr.portraitEdges = Edges(fr.portraitHolder)

    fr.health = NewBar(c)
    fr.power = NewBar(c)

    -- heal prediction: bars that start where the health fill ends, clipped to the health bar
    fr.healClip = CreateFrame("Frame", nil, fr.health)
    fr.healClip:SetAllPoints(fr.health)
    fr.healClip:SetClipsChildren(true)
    fr.incHeal = CreateFrame("StatusBar", nil, fr.healClip)
    fr.incHeal:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    fr.incHeal:SetMinMaxValues(0, 1)
    fr.incHeal:SetValue(0)
    fr.absorb = CreateFrame("StatusBar", nil, fr.healClip)
    fr.absorb:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    fr.absorb:SetMinMaxValues(0, 1)
    fr.absorb:SetValue(0)

    -- text layer above the bars
    fr.textLayer = CreateFrame("Frame", nil, c)
    fr.textLayer:SetAllPoints()
    fr.textLayer:SetFrameLevel(c:GetFrameLevel() + 5)
    fr.name = NewText(fr.textLayer)
    fr.healthText = NewText(fr.textLayer)
    fr.powerText = NewText(fr.textLayer)
    fr.level = NewText(fr.textLayer)

    -- floating damage / heal numbers
    fr.feedback = fr.textLayer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fr.feedback:SetWordWrap(false)
    fr.feedback:Hide()
    fr.feedbackAnim = CreateFrame("Frame", nil, fr.textLayer)

    fr.combat = NewIcon(fr.textLayer)
    fr.combat:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
    fr.combat:SetTexCoord(0.5, 1, 0, 0.49)
    fr.resting = NewIcon(fr.textLayer)
    fr.resting:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
    fr.resting:SetTexCoord(0, 0.5, 0, 0.421875)
    fr.leader = NewIcon(fr.textLayer)
    fr.leader:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
    fr.raidmark = NewIcon(fr.textLayer)
    fr.raidmark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")

    -- combo points: a row of pips
    fr.combo = CreateFrame("Frame", nil, fr.textLayer)
    fr.combo.pips = {}
    for i = 1, 5 do
        local p = fr.combo:CreateTexture(nil, "OVERLAY")
        p:SetTexture("Interface\\Buttons\\WHITE8X8")
        fr.combo.pips[i] = p
    end
    fr.combo:Hide()

    -- cast bar
    local cb = CreateFrame("StatusBar", nil, c)
    cb:SetStatusBarTexture(UF.TEXTURES.smooth)
    cb.bg = cb:CreateTexture(nil, "BACKGROUND")
    cb.bg:SetAllPoints()
    cb.bg:SetColorTexture(0, 0, 0, 0.6)
    cb.icon = cb:CreateTexture(nil, "ARTWORK")
    cb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cb.text:SetPoint("LEFT", 4, 0)
    cb.text:SetPoint("RIGHT", -4, 0)
    cb.text:SetJustifyH("LEFT")
    cb.text:SetWordWrap(false)
    cb.edges = Edges(cb)
    cb:Hide()
    fr.castbar = cb

    -- auras: a frame the native container is anchored in
    fr.auraHolder = CreateFrame("Frame", nil, c)
    fr.auraHolder:SetSize(1, 1)

    fr:Hide()
    return fr
end

---------------------------------------------------------------------------
-- Layout (settings -> positions/sizes)
---------------------------------------------------------------------------

local function AttachRegion(fr, attach)
    if attach == "health" then return fr.health end
    if attach == "power" and fr.power:IsShown() then return fr.power end
    if attach == "portrait" and fr.portraitHolder:IsShown() then return fr.portraitHolder end
    return fr
end

local JUSTIFY = { TOPLEFT = "LEFT", LEFT = "LEFT", BOTTOMLEFT = "LEFT", TOP = "CENTER", CENTER = "CENTER",
    BOTTOM = "CENTER", TOPRIGHT = "RIGHT", RIGHT = "RIGHT", BOTTOMRIGHT = "RIGHT" }

local function LayoutText(fr, key)
    local s = fr.cfg[key]
    local fs = fr[key]
    fs:ClearAllPoints()
    fs:SetPoint(s.anchor, AttachRegion(fr, s.attach), s.anchor, s.x, s.y)
    fs:SetJustifyH(JUSTIFY[s.anchor] or "LEFT")
    SetFont(fs, s.size, s.outline)
    fs:SetShown(s.enabled)
end

local function LayoutIcon(fr, key)
    local s = fr.cfg[key]
    local t = fr[key]
    t:ClearAllPoints()
    t:SetPoint("CENTER", AttachRegion(fr, s.attach), s.anchor, s.x, s.y)
    t:SetSize(s.size, s.size)
end

function UF.LayoutElement(fr, key)
    local s = fr.cfg
    if key == "name" or key == "healthText" or key == "powerText" or key == "level" then
        LayoutText(fr, key)
    elseif key == "combat" or key == "resting" or key == "leader" or key == "raidmark" then
        LayoutIcon(fr, key)
    elseif key == "feedback" then
        local fs = s.feedback
        fr.feedback:ClearAllPoints()
        fr.feedback:SetPoint(fs.anchor, AttachRegion(fr, fs.attach), fs.anchor, fs.x, fs.y)
        fr.feedback:SetJustifyH(JUSTIFY[fs.anchor] or "CENTER")
        fr.feedbackBase = { fs.anchor, fs.attach, fs.x, fs.y }
    elseif key == "combo" then
        local cs = s.combo
        local w = cs.size * 5 + 3 * 4
        fr.combo:ClearAllPoints()
        fr.combo:SetPoint("CENTER", AttachRegion(fr, cs.attach), cs.anchor, cs.x, cs.y)
        fr.combo:SetSize(w, cs.size * 0.6)
        for i, p in ipairs(fr.combo.pips) do
            p:ClearAllPoints()
            p:SetSize(cs.size, cs.size * 0.6)
            p:SetPoint("LEFT", fr.combo, "LEFT", (i - 1) * (cs.size + 3), 0)
        end
    end
end

function UF.Layout(fr)
    local s = fr.cfg
    fr:SetSize(s.width, s.height)
    fr:SetScale(s.scale)
    fr.bg:SetColorTexture(0.04, 0.04, 0.06, s.bgAlpha)
    ApplyBorder(fr.edges, fr.shadow, fr, s.border)

    -- portrait
    local p = s.portrait
    local showPortrait = p.enabled and p.style ~= "none"
    local pw = showPortrait and s.height or 0
    fr.portraitHolder:SetShown(showPortrait)
    if showPortrait then
        fr.portraitHolder:ClearAllPoints()
        if p.side == "RIGHT" then
            fr.portraitHolder:SetPoint("TOPRIGHT", fr, "TOPRIGHT")
        else
            fr.portraitHolder:SetPoint("TOPLEFT", fr, "TOPLEFT")
        end
        fr.portraitHolder:SetSize(pw, s.height)
        local round = p.shape == "round" and p.style ~= "3d"
        fr.model:SetShown(p.style == "3d")
        fr.portraitTex:SetShown(p.style ~= "3d")
        if round and not fr.masked then
            fr.portraitTex:AddMaskTexture(fr.portraitMask)
            fr.masked = true
        elseif not round and fr.masked then
            fr.portraitTex:RemoveMaskTexture(fr.portraitMask)
            fr.masked = false
        end
        fr.portraitBg:SetShown(not round)
        if p.border and not round then
            PlaceEdges(fr.portraitEdges, fr.portraitHolder, 1, 0, 0, 0, 1, 0)
        else
            HideEdges(fr.portraitEdges)
        end
    end

    -- bars
    local gap = showPortrait and 1 or 0
    local barW = s.width - pw - gap
    local power = s.power.enabled and s.health.pct < 100
    local healthH = power and math.max(4, math.floor(s.height * s.health.pct / 100 + 0.5)) or s.height
    local x0 = (showPortrait and p.side ~= "RIGHT") and (pw + gap) or 0
    fr.health:ClearAllPoints()
    fr.health:SetPoint("TOPLEFT", fr, "TOPLEFT", x0, 0)
    fr.health:SetSize(barW, healthH)
    fr.health:SetStatusBarTexture(UF.TEXTURES[s.health.texture] or UF.TEXTURES.flat)
    fr.health:SetReverseFill(s.health.reverse and true or false)
    fr.health.bg:SetColorTexture(0, 0, 0, s.health.bgAlpha)

    -- incoming heals start at the end of the health fill; absorbs start at the end of the incoming heals
    local hs = s.health
    local function After(bar, anchorTex)
        bar:ClearAllPoints()
        if hs.reverse then
            bar:SetPoint("TOPRIGHT", anchorTex, "TOPLEFT")
            bar:SetPoint("BOTTOMRIGHT", anchorTex, "BOTTOMLEFT")
        else
            bar:SetPoint("TOPLEFT", anchorTex, "TOPRIGHT")
            bar:SetPoint("BOTTOMLEFT", anchorTex, "BOTTOMRIGHT")
        end
        bar:SetWidth(barW)
        bar:SetReverseFill(hs.reverse and true or false)
    end
    After(fr.incHeal, fr.health:GetStatusBarTexture())
    After(fr.absorb, hs.incoming and fr.incHeal:GetStatusBarTexture() or fr.health:GetStatusBarTexture())
    fr.incHeal:SetStatusBarColor(hs.incColor.r, hs.incColor.g, hs.incColor.b, 0.6)
    fr.absorb:SetStatusBarColor(hs.absorbColor.r, hs.absorbColor.g, hs.absorbColor.b, 0.65)
    fr.incHeal:SetShown(hs.incoming)
    fr.absorb:SetShown(hs.absorbs)

    fr.power:SetShown(power)
    if power then
        fr.power:ClearAllPoints()
        fr.power:SetPoint("TOPLEFT", fr.health, "BOTTOMLEFT", 0, -1)
        fr.power:SetSize(barW, math.max(2, s.height - healthH - 1))
        fr.power:SetStatusBarTexture(UF.TEXTURES[s.power.texture] or UF.TEXTURES.flat)
        fr.power:SetReverseFill(s.health.reverse and true or false)
        fr.power.bg:SetColorTexture(0, 0, 0, 0.5)
    end

    for _, key in ipairs({ "name", "healthText", "powerText", "level", "combat", "resting", "leader", "raidmark", "combo",
        "feedback" }) do
        UF.LayoutElement(fr, key)
    end

    -- cast bar
    local cs = s.castbar
    local cb = fr.castbar
    cb:ClearAllPoints()
    local iconW = cs.icon and cs.height or 0
    if cs.position == "above" then
        cb:SetPoint("BOTTOMRIGHT", fr, "TOPRIGHT", 0, cs.gap)
    else
        cb:SetPoint("TOPRIGHT", fr, "BOTTOMRIGHT", 0, -cs.gap)
    end
    cb:SetSize(s.width - iconW - (cs.icon and 1 or 0), cs.height)
    cb:SetStatusBarColor(cs.color.r, cs.color.g, cs.color.b)
    cb.icon:ClearAllPoints()
    cb.icon:SetPoint("RIGHT", cb, "LEFT", -1, 0)
    cb.icon:SetSize(cs.height, cs.height)
    cb.icon:SetShown(cs.icon)
    cb.text:SetShown(cs.text)
    SetFont(cb.text, math.max(8, math.floor(cs.height * 0.7)), "OUTLINE")
    PlaceEdges(cb.edges, cb, 1, 0, 0, 0, 1)

    -- aura holder: above/below the frame (and the cast bar on that side)
    local as = s.auras
    fr.auraHolder:ClearAllPoints()
    local castSameSide = cs.enabled and cs.position == as.position
    local extra = castSameSide and (cs.height + cs.gap) or 0
    if as.position == "above" then
        fr.auraHolder:SetPoint("BOTTOMLEFT", fr, "TOPLEFT", 0, as.gap + extra)
    else
        fr.auraHolder:SetPoint("TOPLEFT", fr, "BOTTOMLEFT", 0, -(as.gap + extra))
    end
    fr.auraHolder:SetSize(s.width, as.size)
end

---------------------------------------------------------------------------
-- Updates (data -> widgets)
---------------------------------------------------------------------------

local function RoundPct(v)
    if C_StringUtil and C_StringUtil.RoundToNearestString then
        local ok, s = pcall(C_StringUtil.RoundToNearestString, v)
        if ok then return s end
    end
    return AbbreviateLargeNumbers(v)
end

local function FormatValue(fmt, cur, max, pct, missing)
    if fmt == "percent" then return string.format("%s%%", RoundPct(pct)) end
    if fmt == "current" then return AbbreviateNumbers(cur) end
    if fmt == "curmax" then return string.format("%s / %s", AbbreviateNumbers(cur), AbbreviateNumbers(max)) end
    if fmt == "curpct" then return string.format("%s | %s%%", AbbreviateNumbers(cur), RoundPct(pct)) end
    if fmt == "deficit" and missing ~= nil then return string.format("-%s", AbbreviateNumbers(missing)) end
    return ""
end
UF.FormatValue = FormatValue -- the tooltip bars use the same formats

local function TextColor(fs, s, unit)
    local mode = s.colorMode
    if mode == "class" then fs:SetTextColor(ClassColor(unit))
    elseif mode == "reaction" then fs:SetTextColor(ReactionColor(unit))
    elseif mode == "custom" then fs:SetTextColor(s.color.r, s.color.g, s.color.b)
    elseif mode == "difficulty" then
        local ok, lvl = pcall(UnitLevel, unit)
        lvl = ok and Plain(lvl)
        local get = GetCreatureDifficultyColor or GetQuestDifficultyColor
        local c = type(lvl) == "number" and lvl > 0 and get and get(lvl)
        if c then fs:SetTextColor(c.r, c.g, c.b) else fs:SetTextColor(1, 0.2, 0.2) end
    else fs:SetTextColor(1, 1, 1) end
end

-- Incoming heals and absorb shields. The client's heal-prediction calculator works out the (hidden) amounts,
-- clamped to the missing health so they never run past the end of the bar; the bars fill from them natively.
local function UpdatePrediction(fr, u)
    local hs = fr.cfg.health
    if not (hs.incoming or hs.absorbs) then return end
    if fr.calc == nil then
        fr.calc = false
        if CreateUnitHealPredictionCalculator and UnitGetDetailedHealPrediction then
            local ok, calc = pcall(function()
                local c = CreateUnitHealPredictionCalculator()
                if Enum.UnitIncomingHealClampMode then
                    c:SetIncomingHealClampMode(Enum.UnitIncomingHealClampMode.MissingHealth)
                end
                if c.SetIncomingHealOverflowPercent then c:SetIncomingHealOverflowPercent(1) end
                return c
            end)
            if ok then fr.calc = calc end
        end
    end
    fr.incHeal:SetValue(0)
    fr.absorb:SetValue(0)
    if fr.calc then
        pcall(function()
            local calc = fr.calc
            UnitGetDetailedHealPrediction(u, "player", calc)
            if calc.SetDamageAbsorbClampMode and Enum.UnitDamageAbsorbClampMode then
                calc:SetDamageAbsorbClampMode(hs.incoming and Enum.UnitDamageAbsorbClampMode.MissingHealth
                    or Enum.UnitDamageAbsorbClampMode.MissingHealthWithoutIncomingHeals)
            end
            local maxH = calc:GetMaximumHealth()
            local heals = calc:GetIncomingHeals()
            fr.incHeal:SetMinMaxValues(0, maxH)
            fr.incHeal:SetValue(heals)
            if calc.GetDamageAbsorbs then
                local absorbs = calc:GetDamageAbsorbs()
                fr.absorb:SetMinMaxValues(0, maxH)
                fr.absorb:SetValue(absorbs)
            end
        end)
    else
        -- older clients: plain totals (the clip frame keeps any overflow inside the bar)
        pcall(function()
            local maxH = UnitHealthMax(u)
            fr.incHeal:SetMinMaxValues(0, maxH)
            if UnitGetIncomingHeals then fr.incHeal:SetValue(UnitGetIncomingHeals(u)) end
            fr.absorb:SetMinMaxValues(0, maxH)
            if UnitGetTotalAbsorbs then fr.absorb:SetValue(UnitGetTotalAbsorbs(u)) end
        end)
    end
end

-- Floating damage / heal numbers (UNIT_COMBAT). The amount may be hidden: it is only formatted by the
-- client (AbbreviateNumbers) and handed to SetText, never compared.
local FEEDBACK_HOLD, FEEDBACK_FADE, FEEDBACK_RISE = 0.7, 0.6, 14

local function FeedbackOnUpdate(anim)
    local fr = anim.fr
    local t = GetTime() - (anim.start or 0)
    local base = fr.feedbackBase
    if t >= FEEDBACK_HOLD + FEEDBACK_FADE then
        fr.feedback:Hide()
        anim:SetScript("OnUpdate", nil)
        return
    end
    if base then
        fr.feedback:ClearAllPoints()
        fr.feedback:SetPoint(base[1], AttachRegion(fr, base[2]), base[1], base[3],
            base[4] + FEEDBACK_RISE * math.min(1, t / (FEEDBACK_HOLD + FEEDBACK_FADE)))
    end
    fr.feedback:SetAlpha(t <= FEEDBACK_HOLD and 1 or (1 - (t - FEEDBACK_HOLD) / FEEDBACK_FADE))
end

local function ShowFeedback(fr, text, size, r, g, b, persistent)
    local fs = fr.feedback
    SetFont(fs, size, "OUTLINE")
    fs:SetText(text)
    fs:SetTextColor(r, g, b)
    fs:SetAlpha(1)
    fs:Show()
    UF.LayoutElement(fr, "feedback")
    local anim = fr.feedbackAnim
    anim.fr = fr
    if persistent then
        anim:SetScript("OnUpdate", nil)
    else
        anim.start = GetTime()
        anim:SetScript("OnUpdate", FeedbackOnUpdate)
    end
end

function UF.CombatFeedback(fr, event, flags, amount, school)
    local s = fr.cfg.feedback
    if not s.enabled or C.IsSecret(event) then return end
    if C.IsSecret(flags) then flags = nil end
    local size = s.size
    if event == "WOUND" or event == "HEAL" or event == "ENERGIZE" then
        if event == "WOUND" and not s.damage then return end
        if (event == "HEAL" or event == "ENERGIZE") and not s.heals then return end
        if not C.IsSecret(amount) and amount == nil then return end -- test for hidden before comparing
        if flags == "CRITICAL" or flags == "CRUSHING" then size = size * 1.4
        elseif flags == "GLANCING" then size = size * 0.8 end
        local r, g, b
        if event == "HEAL" then r, g, b = 0.25, 1, 0.3
        elseif event == "ENERGIZE" then r, g, b = 0.4, 0.75, 1
        elseif not C.IsSecret(school) and school and school ~= 1 then r, g, b = 1, 0.85, 0.2 -- spell damage
        else r, g, b = 1, 0.25, 0.25 end
        local ok, text = pcall(function()
            return string.format(event == "WOUND" and "-%s" or "+%s", AbbreviateNumbers(amount))
        end)
        if ok then ShowFeedback(fr, text, math.floor(size), r, g, b) end
    else
        if not s.misses then return end
        local label = CombatFeedbackText and CombatFeedbackText[event]
        if not label then return end
        ShowFeedback(fr, label, math.floor(size * 0.8), 1, 1, 1)
    end
end

function UF.UpdateHealth(fr)
    local s, u = fr.cfg, DataUnit(fr)
    UpdatePrediction(fr, u)
    pcall(function()
        fr.health:SetMinMaxValues(0, UnitHealthMax(u))
        fr.health:SetValue(UnitHealth(u))
    end)
    if s.health.colorMode == "health" then
        local curve = HealthColorCurve()
        -- the curve's color object carries hidden values: only pass them on, never test them
        local colored = false
        if curve and UnitHealthPercent then
            colored = pcall(function()
                local color = UnitHealthPercent(u, true, curve)
                fr.health:SetStatusBarColor(color:GetRGB())
            end)
        end
        if not colored then fr.health:SetStatusBarColor(0.15, 0.8, 0.25) end
    end
    -- text
    local ts = s.healthText
    if ts.enabled then
        if C.Ask(UnitIsDeadOrGhost, u) == true then
            fr.healthText:SetText(C.Ask(UnitIsGhost, u) and "Ghost" or "Dead")
        elseif C.Ask(UnitIsPlayer, u) == true and C.Ask(UnitIsConnected, u) == false then
            fr.healthText:SetText("Offline")
        else
            local ok, text = pcall(function()
                local pct = UnitHealthPercent and CurveConstants and UnitHealthPercent(u, true, CurveConstants.ScaleTo100)
                local missing = UnitHealthMissing and UnitHealthMissing(u) or nil
                return FormatValue(ts.format, UnitHealth(u), UnitHealthMax(u), pct, missing)
            end)
            fr.healthText:SetText(ok and text or "")
        end
        TextColor(fr.healthText, ts, u)
    end
end

function UF.UpdatePower(fr)
    local s, u = fr.cfg, DataUnit(fr)
    if not fr.power:IsShown() and not s.powerText.enabled then return end
    local okT, ptype, ptoken = pcall(UnitPowerType, u)
    ptype, ptoken = okT and Plain(ptype), okT and Plain(ptoken)
    pcall(function()
        fr.power:SetMinMaxValues(0, UnitPowerMax(u, ptype))
        fr.power:SetValue(UnitPower(u, ptype))
    end)
    local ps = s.power
    if ps.colorMode == "custom" then
        ColorBar(fr.power, ps.texture, ps.color.r, ps.color.g, ps.color.b)
    elseif ps.colorMode == "class" then
        ColorBar(fr.power, ps.texture, ClassColor(u, true))
    else
        local c = (ptoken and PowerBarColor and PowerBarColor[ptoken]) or (ptype and PowerBarColor and PowerBarColor[ptype])
        if c then ColorBar(fr.power, ps.texture, c.r, c.g, c.b) else ColorBar(fr.power, ps.texture, 0.2, 0.4, 1) end
    end
    local ts = s.powerText
    if ts.enabled then
        local ok, text = pcall(function()
            local pct = UnitPowerPercent and CurveConstants and UnitPowerPercent(u, ptype, true, CurveConstants.ScaleTo100)
            return FormatValue(ts.format, UnitPower(u, ptype), UnitPowerMax(u, ptype), pct, nil)
        end)
        fr.powerText:SetText(ok and text or "")
        TextColor(fr.powerText, ts, u)
    end
end

function UF.UpdateName(fr)
    local s, u = fr.cfg, DataUnit(fr)
    local ns_ = s.name
    if ns_.enabled then
        local ok, name = pcall(UnitName, u)
        if fr.preview and u ~= fr.unit then name = "Target (preview)" end
        if not ok then name = "" end
        -- shorten only a readable name; a hidden one goes to SetText as it is
        if not C.IsSecret(name) and type(name) == "string" and ns_.maxLen and ns_.maxLen > 0 and #name > ns_.maxLen then
            name = name:sub(1, ns_.maxLen) .. "..."
        end
        fr.name:SetText(name)
        TextColor(fr.name, ns_, u)
    end
    local ls = s.level
    if ls.enabled then
        local ok, lvl = pcall(UnitLevel, u)
        lvl = ok and Plain(lvl)
        local okC, class = pcall(UnitClassification, u)
        class = okC and Plain(class)
        local suffix = (class == "elite" and "+") or (class == "rareelite" and "R+") or (class == "rare" and "R")
            or (class == "worldboss" and " Boss") or ""
        if type(lvl) == "number" then
            fr.level:SetText((lvl > 0 and lvl or "??") .. suffix)
        else
            fr.level:SetText("")
        end
        TextColor(fr.level, ls, u)
    end
end

function UF.UpdatePortrait(fr)
    local p, u = fr.cfg.portrait, DataUnit(fr)
    if not (p.enabled and p.style ~= "none") then return end
    if p.style == "3d" then
        pcall(function()
            fr.model:ClearModel()
            fr.model:SetUnit(u)
            fr.model:SetPortraitZoom(1)
            fr.model:SetCamDistanceScale(1)
        end)
    elseif p.style == "class" and C.Ask(UnitIsPlayer, u) == true then
        local ok, _, class = pcall(UnitClass, u)
        class = ok and Plain(class)
        local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
        if coords then
            fr.portraitTex:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
            fr.portraitTex:SetTexCoord(unpack(coords))
        else
            pcall(SetPortraitTexture, fr.portraitTex, u)
            fr.portraitTex:SetTexCoord(0, 1, 0, 1)
        end
    else
        pcall(SetPortraitTexture, fr.portraitTex, u)
        fr.portraitTex:SetTexCoord(p.shape == "round" and 0 or 0.12, p.shape == "round" and 1 or 0.88,
            p.shape == "round" and 0 or 0.12, p.shape == "round" and 1 or 0.88)
    end
end

function UF.UpdateColors(fr)
    local s, u = fr.cfg, DataUnit(fr)
    local hs = s.health
    if hs.colorMode == "class" then ColorBar(fr.health, hs.texture, ClassColor(u, true))
    elseif hs.colorMode == "reaction" then ColorBar(fr.health, hs.texture, ReactionColor(u, true))
    elseif hs.colorMode == "custom" then ColorBar(fr.health, hs.texture, hs.color.r, hs.color.g, hs.color.b) end
end

function UF.UpdateIndicators(fr)
    local s, u = fr.cfg, DataUnit(fr)
    local preview = fr.preview
    fr.combat:SetShown(s.combat.enabled and (preview or C.Ask(UnitAffectingCombat, u) == true))
    if fr.key == "player" then
        fr.resting:SetShown(s.resting.enabled and (preview or C.Ask(IsResting) == true))
    else
        fr.resting:Hide()
    end
    fr.leader:SetShown(s.leader.enabled and (preview or C.Ask(UnitIsGroupLeader, u) == true))
    local okR, idx = pcall(GetRaidTargetIndex, u)
    idx = okR and Plain(idx)
    if preview and not idx then idx = 8 end
    if s.raidmark.enabled and idx and SetRaidTargetIconTexture then
        SetRaidTargetIconTexture(fr.raidmark, idx)
        fr.raidmark:Show()
    else
        fr.raidmark:Hide()
    end
end

function UF.UpdateCombo(fr)
    local s = fr.cfg.combo
    local _, playerClass = UnitClass("player")
    if fr.key ~= "target" or not s.enabled or (playerClass ~= "ROGUE" and playerClass ~= "DRUID") then
        fr.combo:Hide()
        return
    end
    local n
    if fr.preview then n = 3 else
        local ok, v = pcall(GetComboPoints, "player", "target")
        if ok and not C.IsSecret(v) then n = v end
        if n == nil and UnitPower and Enum and Enum.PowerType then
            local ok2, v2 = pcall(UnitPower, "player", Enum.PowerType.ComboPoints)
            if ok2 and not C.IsSecret(v2) then n = v2 end
        end
    end
    if type(n) ~= "number" then fr.combo:Hide() return end
    for i, p in ipairs(fr.combo.pips) do
        if i <= n then p:SetVertexColor(1, 0.85, 0.1, 1) else p:SetVertexColor(0.2, 0.2, 0.2, 0.7) end
    end
    fr.combo:Show()
end

-- Cast bar ---------------------------------------------------------------

local function CastFallbackOnUpdate(cb)
    local now = GetTime() * 1000
    if not cb.startMS or not cb.endMS or cb.endMS <= cb.startMS then return end
    local p = (now - cb.startMS) / (cb.endMS - cb.startMS)
    if cb.channel then p = 1 - p end
    cb:SetValue(math.max(0, math.min(1, p)))
end

function UF.UpdateCast(fr)
    local s, cb = fr.cfg.castbar, fr.castbar
    if not s.enabled then cb:Hide() return end
    if fr.preview and not (C.Ask(UnitExists, fr.unit) == true) then
        cb:SetScript("OnUpdate", nil)
        cb:SetMinMaxValues(0, 1); cb:SetValue(0.6)
        cb.text:SetText("Frostbolt")
        cb.icon:SetTexture("Interface\\Icons\\Spell_Frost_FrostBolt02")
        cb:Show()
        return
    end
    local u = fr.unit
    local channel = false
    local ok, name, _, tex, startMS, endMS = pcall(UnitCastingInfo, u)
    local casting = ok and (C.IsSecret(name) or name ~= nil)
    if not casting then
        ok, name, _, tex, startMS, endMS = pcall(UnitChannelInfo, u)
        casting = ok and (C.IsSecret(name) or name ~= nil)
        channel = casting
    end
    if not casting then
        cb:SetScript("OnUpdate", nil)
        cb:Hide()
        return
    end
    cb.text:SetText(name)
    pcall(cb.icon.SetTexture, cb.icon, tex)
    local timed = false
    if cb.SetTimerDuration and UnitCastingDuration then
        timed = pcall(function()
            local dur = channel and UnitChannelDuration(u) or UnitCastingDuration(u)
            local dir = Enum and Enum.StatusBarTimerDirection
            cb:SetTimerDuration(dur, nil, dir and (channel and dir.RemainingTime or dir.ElapsedTime) or nil)
        end)
    end
    if timed then
        cb:SetScript("OnUpdate", nil)
    elseif not C.IsSecret(startMS) and not C.IsSecret(endMS) and type(startMS) == "number" then
        cb.startMS, cb.endMS, cb.channel = startMS, endMS, channel
        cb:SetMinMaxValues(0, 1)
        cb:SetScript("OnUpdate", CastFallbackOnUpdate)
    end
    cb:Show()
end

-- Auras (native display) ---------------------------------------------------

local AURA_FILTERS = { debuffs = "HARMFUL", mydebuffs = "HARMFUL|PLAYER", buffs = "HELPFUL" }

local function AuraInit(size)
    return function(btn)
        pcall(function()
            if btn.sbDone then return end
            btn:SetSize(size, size)
            if btn.SetMouseClickEnabled then pcall(btn.SetMouseClickEnabled, btn, false) end
            local bg = btn:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints(btn)
            bg:SetColorTexture(0, 0, 0, 1)
            local icon = btn:CreateTexture(nil, "ARTWORK")
            icon:SetPoint("TOPLEFT", 1, -1)
            icon:SetPoint("BOTTOMRIGHT", -1, 1)
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            btn:SetIcon(icon)
            if btn.SetDurationCooldown then
                local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
                cd:SetAllPoints(icon)
                cd:SetReverse(true)
                cd:SetDrawEdge(false)
                if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end
                btn:SetDurationCooldown(cd)
            end
            if btn.SetApplicationCount then
                local count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
                ns.Refont(count, ns.FontFile(Cfg().font))
                count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 1)
                pcall(btn.SetApplicationCount, btn, count, {})
            end
            btn.sbDone = true
        end)
    end
end

function UF.BuildAuras(fr)
    local s = fr.cfg.auras
    local want = Cfg().enabled and fr.cfg.enabled and s.enabled
    if fr.auras then pcall(fr.auras.SetShown, fr.auras, want) end
    if not want then return end
    local sig = table.concat({ s.filter, s.size, s.max, fr.unit, Cfg().font or "default" }, ":")
    if fr.auras and fr.auraSig == sig then return end
    if ns.InCombat() then pendingApply = true return end
    if not (ns.Auras and ns.Auras.Probe() == true) then return end
    if fr.auras then pcall(fr.auras.SetEnabled, fr.auras, false); pcall(fr.auras.Hide, fr.auras); fr.auras = nil end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, fr.auraHolder, "CustomAuraContainerTemplate")
    if not ok or type(c) ~= "table" then return end
    local built = pcall(function()
        c:Hide()
        c:SetPoint("TOPLEFT", fr.auraHolder, "TOPLEFT")
        c:SetSize(s.size, s.size)
        if c.SetMouseClickEnabled then pcall(c.SetMouseClickEnabled, c, false) end
        if c.SetMouseMotionEnabled then pcall(c.SetMouseMotionEnabled, c, false) end
        if c.SetFlowLayoutAnchorPoint then pcall(c.SetFlowLayoutAnchorPoint, c, "TOPLEFT") end
        if c.SetFlowLayoutGrowthDirection and AnchorUtil and AnchorUtil.FlowDirection then
            pcall(c.SetFlowLayoutGrowthDirection, c, AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
        end
        c:SetUnit(fr.unit)
        c:AddAuraGroup("spellbeaconuf", AURA_FILTERS[s.filter] or "HARMFUL", {
            maxFrameCount = s.max,
            initializeFrame = AuraInit(s.size),
            layout = { elementWidth = s.size, elementHeight = s.size, elementSpacing = 2, lineSpacing = 2,
                groupSpacing = 2, elementSpacingX = 2, elementSpacingY = 2, gapX = 0 },
        })
        c:SetEnabled(true)
        c:Show()
    end)
    if not built then pcall(c.Hide, c) return end
    fr.auras, fr.auraSig = c, sig
    pcall(c.UpdateAllAuras, c)
end

-- Everything -----------------------------------------------------------------

function UF.UpdateAll(fr)
    if not fr or not fr.cfg then return end
    for _, fn in ipairs({ UF.UpdateColors, UF.UpdateHealth, UF.UpdatePower, UF.UpdateName, UF.UpdatePortrait,
        UF.UpdateIndicators, UF.UpdateCombo, UF.UpdateCast }) do
        local ok, err = pcall(fn, fr)
        if not ok and ns.Report then ns.Report("unit frame " .. fr.key, err) end
    end
    if fr.auras then pcall(fr.auras.UpdateAllAuras, fr.auras) end
    -- the editor shows a sample number so it can be placed
    if fr.preview and fr.cfg.feedback.enabled then
        ShowFeedback(fr, "-1,234", fr.cfg.feedback.size, 1, 0.25, 0.25, true)
    elseif fr.feedbackAnim:GetScript("OnUpdate") == nil then
        fr.feedback:Hide()
    end
end

---------------------------------------------------------------------------
-- Blizzard frames
---------------------------------------------------------------------------

local BLIZZ = { player = "PlayerFrame", target = "TargetFrame" }
local hooked = {}

local function ShouldHideBlizz(key)
    local cfg = Cfg()
    return cfg.enabled and cfg.hideBlizzard and cfg.frames[key].enabled
end

local function HideBlizz(key)
    local f = _G[BLIZZ[key]]
    if not f then return end
    if not hooked[key] then
        hooked[key] = true
        f:HookScript("OnShow", function(self)
            if ShouldHideBlizz(key) then
                if ns.InCombat() then pcall(self.SetAlpha, self, 0) else self:Hide() end
            end
        end)
    end
    if ShouldHideBlizz(key) then
        pcall(f.SetAlpha, f, 0)
        if not ns.InCombat() then pcall(f.Hide, f) end
        if key == "target" and ComboFrame then pcall(ComboFrame.SetAlpha, ComboFrame, 0) end
    else
        pcall(f.SetAlpha, f, 1)
        if key == "target" and ComboFrame then pcall(ComboFrame.SetAlpha, ComboFrame, 1) end
        if key == "player" and not ns.InCombat() then pcall(f.Show, f) end
        if key == "target" and not ns.InCombat() and C.Ask(UnitExists, "target") == true then pcall(f.Show, f) end
    end
end

---------------------------------------------------------------------------
-- Apply settings
---------------------------------------------------------------------------

local function Watch(fr, on)
    if on and not fr.watched then
        RegisterUnitWatch(fr)
        fr.watched = true
    elseif not on and fr.watched then
        UnregisterUnitWatch(fr)
        fr.watched = false
    end
end

function UF.ApplyFrame(key)
    if ns.InCombat() then pendingApply = true return end
    local cfg = Cfg()
    local s = cfg.frames[key]
    local fr = UF.frames[key]
    local want = cfg.enabled and s.enabled
    if not fr then
        if not want then HideBlizz(key) return end
        fr = Create(key)
        UF.frames[key] = fr
    end
    fr.cfg = s
    local p = s.point
    fr:ClearAllPoints()
    fr:SetPoint(p[1], UIParent, p[3], p[4], p[5])
    UF.Layout(fr)
    if want then
        if key == "target" and not fr.preview then
            Watch(fr, true)
        else
            Watch(fr, false)
            fr:Show()
        end
    else
        Watch(fr, false)
        fr:Hide()
    end
    UF.BuildAuras(fr)
    UF.UpdateAll(fr)
    HideBlizz(key)
end

function UF.Apply()
    if not ns.db then return end
    pendingApply = false
    UF.ApplyFrame("player")
    UF.ApplyFrame("target")
end

-- Preview (editor): show the target frame without a target and fill in sample data.
function UF.SetPreview(on)
    if ns.InCombat() then return end
    for key, fr in pairs(UF.frames) do
        fr.preview = on or nil
        if key == "target" then
            if on then Watch(fr, false); if Cfg().enabled and fr.cfg.enabled then fr:Show() end
            else UF.ApplyFrame(key) end
        end
        UF.UpdateAll(fr)
    end
end

function UF.SavePosition(fr)
    local point, _, rel, x, y = fr:GetPoint()
    fr.cfg.point = { point, "UIParent", rel, x, y }
end

-- Change a frame's scale without it jumping: position offsets are in the frame's own scale, so convert
-- them to keep the frame's anchor point where it is on screen.
function UF.SetScale(key, scale)
    if ns.InCombat() then return end
    scale = math.max(0.5, math.min(2.5, math.floor(scale * 100 + 0.5) / 100))
    local s = Cfg().frames[key]
    local old = s.scale or 1
    if old == scale then return end
    local p = s.point
    p[4], p[5] = p[4] * old / scale, p[5] * old / scale
    s.scale = scale
    local fr = UF.frames[key]
    if fr then
        fr:SetScale(scale)
        fr:ClearAllPoints()
        fr:SetPoint(p[1], UIParent, p[3], p[4], p[5])
    end
end

function UF.Reset(key, element)
    local def = FrameDefaults(key)
    local s = Cfg().frames[key]
    if element and element ~= "frame" then
        s[element] = def[element]
    else
        for k in pairs(s) do s[k] = nil end
        DeepDefaults(def, s)
    end
    -- the defaults are the modern look: keep the chosen one (General tab)
    if ns.Theme and ns.Theme.WriteFrameLook then ns.Theme.WriteFrameLook(s, nil, element) end
    UF.ApplyFrame(key)
end

-- Presets: change the look, keep position.
UF.PRESETS = {
    modern = function(s)
        s.border, s.bgAlpha, s.height, s.width = "thin", 0.85, 54, 240
        s.portrait.enabled, s.portrait.style, s.portrait.shape = true, "3d", "square"
        s.health.texture, s.power.texture, s.health.pct = "flat", "flat", 70
    end,
    minimal = function(s)
        s.border, s.bgAlpha, s.height, s.width = "thin", 0.4, 34, 200
        s.portrait.enabled = false
        s.health.texture, s.power.texture, s.health.pct = "flat", "flat", 82
        s.level.enabled = false
        s.powerText.enabled = false
        s.name.anchor, s.name.x, s.name.y, s.name.size = "LEFT", 5, 0, 11
        s.healthText.anchor, s.healthText.x, s.healthText.y, s.healthText.format = "RIGHT", -5, 0, "percent"
    end,
    classic = function(s)
        s.border, s.bgAlpha, s.height, s.width = "shadow", 0.75, 60, 250
        s.portrait.enabled, s.portrait.style, s.portrait.shape = true, "2d", "round"
        s.health.texture, s.power.texture, s.health.pct = "blizzard", "blizzard", 66
    end,
}

function UF.ApplyPreset(key, name)
    local fn = UF.PRESETS[name]
    if not fn then return end
    fn(Cfg().frames[key])
    UF.ApplyFrame(key)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local ev = CreateFrame("Frame")
local UNIT_EVENTS = {
    UNIT_HEALTH = "health", UNIT_MAXHEALTH = "health", UNIT_HEAL_PREDICTION = "health",
    UNIT_ABSORB_AMOUNT_CHANGED = "health", UNIT_HEAL_ABSORB_AMOUNT_CHANGED = "health",
    UNIT_COMBAT = "combat",
    UNIT_POWER_FREQUENT = "power", UNIT_MAXPOWER = "power", UNIT_DISPLAYPOWER = "power", UNIT_POWER_UPDATE = "power",
    UNIT_NAME_UPDATE = "name", UNIT_LEVEL = "name", UNIT_CLASSIFICATION_CHANGED = "name",
    UNIT_PORTRAIT_UPDATE = "portrait", UNIT_MODEL_CHANGED = "portrait",
    UNIT_FACTION = "all", UNIT_FLAGS = "indicators", UNIT_CONNECTION = "all",
    UNIT_SPELLCAST_START = "cast", UNIT_SPELLCAST_STOP = "cast", UNIT_SPELLCAST_FAILED = "cast",
    UNIT_SPELLCAST_INTERRUPTED = "cast", UNIT_SPELLCAST_DELAYED = "cast", UNIT_SPELLCAST_CHANNEL_START = "cast",
    UNIT_SPELLCAST_CHANNEL_STOP = "cast", UNIT_SPELLCAST_CHANNEL_UPDATE = "cast",
}
for e in pairs(UNIT_EVENTS) do pcall(ev.RegisterUnitEvent, ev, e, "player", "target") end
for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_ENTERING_WORLD", "RAID_TARGET_UPDATE", "GROUP_ROSTER_UPDATE",
    "PARTY_LEADER_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_UPDATE_RESTING" }) do
    ev:RegisterEvent(e)
end

local UPDATERS = {
    health = function(fr) UF.UpdateHealth(fr) end,
    power = function(fr) UF.UpdatePower(fr) end,
    name = function(fr) UF.UpdateName(fr) end,
    portrait = function(fr) UF.UpdatePortrait(fr) end,
    indicators = function(fr) UF.UpdateIndicators(fr) end,
    cast = function(fr) UF.UpdateCast(fr) end,
    all = function(fr) UF.UpdateAll(fr) end,
}

ev:SetScript("OnEvent", function(_, event, unit, ...)
    if not ns.db or not Cfg().enabled then return end
    local kind = UNIT_EVENTS[event]
    if kind == "combat" then
        local fr = UF.frames[unit]
        if fr and fr.cfg and fr:IsVisible() then
            local ok, err = pcall(UF.CombatFeedback, fr, ...)
            if not ok and ns.Report then ns.Report("unit frame numbers", err) end
        end
        return
    end
    if kind then
        local fr = UF.frames[unit]
        if fr and fr.cfg then
            local ok, err = pcall(UPDATERS[kind], fr)
            if not ok and ns.Report then ns.Report("unit frame " .. unit, err) end
        end
        -- combo points live on the target frame but change with the player's power
        if unit == "player" and kind == "power" and UF.frames.target then pcall(UF.UpdateCombo, UF.frames.target) end
        -- the preview target frame mirrors the player
        local tf = UF.frames.target
        if unit == "player" and tf and tf.preview and C.Ask(UnitExists, "target") ~= true then
            pcall(UPDATERS[kind], tf)
        end
        return
    end
    if event == "PLAYER_TARGET_CHANGED" then
        if UF.frames.target then UF.UpdateAll(UF.frames.target) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingApply then UF.Apply() end
        for _, fr in pairs(UF.frames) do pcall(UF.UpdateIndicators, fr) end
    else
        for _, fr in pairs(UF.frames) do UF.UpdateAll(fr) end
    end
end)

-- Called from Core once settings are loaded.
function UF.Init()
    ns.db.unitframes = DeepDefaults(UF.DEFAULTS, ns.db.unitframes or {})
end

ns.On("PLAYER_LOGIN", function() UF.Apply() end)

---------------------------------------------------------------------------
-- DoesItDiePlus (folder UsefulPlatesAndTooltips): hand it our frames through its public Frames API, so its
-- DoT kill marks, kill skull, cast damage, heals and shields go on our health bar and portrait instead of
-- Blizzard's hidden frames. A frame only counts while it is on screen; otherwise it falls back to its own logic.
---------------------------------------------------------------------------

local FRAME_KEY = { Player = "player", Target = "target" }

local function OnScreen(f)
    if type(f) ~= "table" then return false end
    local ok, forbidden = pcall(f.IsForbidden, f)
    if ok and forbidden == true then return false end
    local okV, visible = pcall(f.IsVisible, f)
    return okV and visible == true
end

local function OurFrame(key)
    if not key or not ns.db or not Cfg().enabled then return end
    local fr = UF.frames[key]
    if fr and fr.cfg and fr.cfg.enabled and OnScreen(fr) then return fr end
end

local didRegistered = false
local function RegisterWithDoesItDie()
    if didRegistered then return end
    local api = type(UsefulPlatesAndTooltips_API) == "table" and UsefulPlatesAndTooltips_API
    local ok, frames = pcall(function() return api and api.Get("Frames") end)
    if not ok or type(frames) ~= "table" or type(frames.RegisterUnitFrameSource) ~= "function" then return end
    didRegistered = true
    UF.didPlus = true
    -- (unit, part): part is "Player", "Target", "Focus" or "TargetTarget"; any other unit asks with "Target".
    pcall(frames.RegisterUnitFrameSource, "NatesToolkit", function(_, part)
        local fr = OurFrame(FRAME_KEY[part])
        if not fr then return end
        local portrait = OnScreen(fr.portraitHolder) and fr.portraitHolder or nil
        return fr, fr.health, portrait
    end)
    if type(frames.RegisterPowerBarSource) == "function" then
        pcall(frames.RegisterPowerBarSource, "NatesToolkit", function(unit)
            local fr = OurFrame(unit == "player" and "player" or unit == "target" and "target" or nil)
            if fr and OnScreen(fr.power) then return fr.power end
        end)
    end
end

ns.On("PLAYER_LOGIN", function() pcall(RegisterWithDoesItDie) end)
ns.On("ADDON_LOADED", function(_, name)
    if name == "UsefulPlatesAndTooltips" then pcall(RegisterWithDoesItDie) end
end)
