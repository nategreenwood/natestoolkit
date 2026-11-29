-- Sword widget: draws one of several sword styles, silver while idle and glowing red while attacking.
-- Used for the on-screen indicator and for the previews in the options panel.

local _, ns = ...

local CURSOR_SWORD = "Interface\\Cursor\\Attack"

ns.STYLES = {
    { key = "blade",      name = "Blade",          kind = "silhouette", tex = CURSOR_SWORD },
    { key = "crossed",    name = "Crossed Blades", kind = "silhouette", tex = CURSOR_SWORD, mirrored = true },
    { key = "shortsword", name = "Shortsword",     kind = "icon", tex = "Interface\\Icons\\INV_Sword_04" },
    { key = "broadsword", name = "Broadsword",     kind = "icon", tex = "Interface\\Icons\\INV_Sword_27" },
    { key = "runeblade",  name = "Runeblade",      kind = "icon", tex = "Interface\\Icons\\INV_Sword_39" },
    { key = "dualwield",  name = "Dual Wield",     kind = "icon", tex = "Interface\\Icons\\Ability_DualWield" },
    { key = "strike",     name = "Strike",         kind = "icon", tex = "Interface\\Icons\\Ability_MeleeDamage" },
}
ns.STYLE_BY_KEY = {}
for i, style in ipairs(ns.STYLES) do
    style.index = i
    ns.STYLE_BY_KEY[style.key] = style
end
ns.DEFAULT_STYLE = "blade"

local SILVER      = { 0.82, 0.84, 0.90 }
local SILVER_EDGE = { 0.55, 0.57, 0.62 }
local RED         = { 1.00, 0.25, 0.18 }
local RED_GLOW    = { 1.00, 0.08, 0.04 }

local Sword = {}
Sword.__index = Sword

function ns.CreateSword(parent, name)
    local f = CreateFrame("Frame", name, parent)
    local self = setmetatable({ frame = f, size = 64, attacking = false, pulse = true }, Sword)

    -- Glows live on their own child frame so one animation can pulse all of them,
    -- and the sword art sits on a frame above that.
    local glowFrame = CreateFrame("Frame", nil, f)
    glowFrame:SetAllPoints()
    glowFrame:SetFrameLevel(f:GetFrameLevel() + 1)
    local art = CreateFrame("Frame", nil, f)
    art:SetAllPoints()
    art:SetFrameLevel(f:GetFrameLevel() + 2)
    self.glowFrame, self.art = glowFrame, art

    -- Icon styles: dark backing, thin border, action-button glow
    self.iconBg = art:CreateTexture(nil, "BACKGROUND")
    self.iconBg:SetAllPoints()
    self.iconBg:SetColorTexture(0, 0, 0, 0.7)

    self.edges = {}
    for i = 1, 4 do self.edges[i] = art:CreateTexture(nil, "OVERLAY") end
    local e = self.edges
    e[1]:SetPoint("TOPLEFT");    e[1]:SetPoint("TOPRIGHT")
    e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT")
    e[3]:SetPoint("TOPLEFT");    e[3]:SetPoint("BOTTOMLEFT")
    e[4]:SetPoint("TOPRIGHT");   e[4]:SetPoint("BOTTOMRIGHT")

    self.iconGlow = glowFrame:CreateTexture(nil, "ARTWORK")
    self.iconGlow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    self.iconGlow:SetBlendMode("ADD")
    self.iconGlow:SetPoint("CENTER")

    -- Up to two blades (the second is mirrored for "Crossed Blades").
    -- base = the sword itself, illum = additive red light on top, glow = red halo behind.
    self.blades = {}
    for i = 1, 2 do
        local b = {}
        b.glow = glowFrame:CreateTexture(nil, "ARTWORK")
        b.glow:SetBlendMode("ADD")
        b.glow:SetPoint("CENTER")
        b.base = art:CreateTexture(nil, "ARTWORK", nil, 1)
        b.base:SetPoint("CENTER")
        b.illum = art:CreateTexture(nil, "ARTWORK", nil, 2)
        b.illum:SetBlendMode("ADD")
        b.illum:SetPoint("CENTER")
        self.blades[i] = b
    end

    local anim = glowFrame:CreateAnimationGroup()
    anim:SetLooping("BOUNCE")
    local fade = anim:CreateAnimation("Alpha")
    fade:SetFromAlpha(0.25)
    fade:SetToAlpha(1.0)
    fade:SetDuration(0.5)
    fade:SetSmoothing("IN_OUT")
    self.anim = anim

    self:SetStyle(ns.DEFAULT_STYLE)
    return self
end

function Sword:SetStyle(key)
    local style = ns.STYLE_BY_KEY[key] or ns.STYLE_BY_KEY[ns.DEFAULT_STYLE]
    self.style = style
    local isIcon = style.kind == "icon"

    for i, b in ipairs(self.blades) do
        for _, tex in pairs(b) do
            tex:SetTexture(style.tex)
            tex:SetDesaturated(true)
            if isIcon then
                tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            elseif i == 2 then
                tex:SetTexCoord(1, 0, 0, 1) -- mirrored horizontally
            else
                tex:SetTexCoord(0, 1, 0, 1)
            end
        end
    end

    self:Layout()
    self:UpdateLook()
end

function Sword:SetSize(n)
    self.size = n
    self.frame:SetSize(n, n)
    self:Layout()
end

function Sword:Layout()
    local n = self.size
    self.frame:SetSize(n, n)
    if self.style.kind == "icon" then
        local edge = math.max(1, math.floor(n / 32 + 0.5))
        local inner = n - edge * 2
        for _, b in ipairs(self.blades) do
            b.base:SetSize(inner, inner)
            b.illum:SetSize(inner, inner)
            b.glow:SetSize(n, n)
        end
        self.edges[1]:SetHeight(edge); self.edges[2]:SetHeight(edge)
        self.edges[3]:SetWidth(edge);  self.edges[4]:SetWidth(edge)
        self.iconGlow:SetSize(n * 1.8, n * 1.8)
    else
        for _, b in ipairs(self.blades) do
            b.base:SetSize(n, n)
            b.illum:SetSize(n, n)
            b.glow:SetSize(n * 1.3, n * 1.3)
        end
    end
end

function Sword:SetAttacking(on)
    on = on and true or false
    if on == self.attacking then return end
    self.attacking = on
    self:UpdateLook()
end

function Sword:SetPulse(on)
    self.pulse = on and true or false
    self:UpdateLook()
end

function Sword:UpdateLook()
    local on = self.attacking
    local isIcon = self.style.kind == "icon"
    local col = on and RED or SILVER

    for i, b in ipairs(self.blades) do
        local used = (i == 1) or self.style.mirrored
        b.base:SetShown(used)
        b.base:SetVertexColor(col[1], col[2], col[3])
        b.illum:SetShown(used and on)
        b.illum:SetVertexColor(RED_GLOW[1], RED_GLOW[2], RED_GLOW[3])
        b.illum:SetAlpha(isIcon and 0.45 or 0.8)
        b.glow:SetShown(used and on and not isIcon)
        b.glow:SetVertexColor(RED_GLOW[1], RED_GLOW[2], RED_GLOW[3])
    end

    self.iconBg:SetShown(isIcon)
    local edgeCol = on and RED or SILVER_EDGE
    for _, edge in ipairs(self.edges) do
        edge:SetShown(isIcon)
        edge:SetColorTexture(edgeCol[1], edgeCol[2], edgeCol[3], 1)
    end
    self.iconGlow:SetShown(isIcon and on)
    self.iconGlow:SetVertexColor(RED_GLOW[1], RED_GLOW[2], RED_GLOW[3])

    if on and self.pulse then
        if not self.anim:IsPlaying() then self.anim:Play() end
    else
        self.anim:Stop()
        self.glowFrame:SetAlpha(0.85)
    end
end
