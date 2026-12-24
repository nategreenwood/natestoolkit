-- Nate's Toolkit visuals: the movable anchors, the alert "beacon" look (proc ring, marching ants, label,
-- Retail-style overlay art, pop-in, fade-out) and the row of alerts Nate's Toolkit draws itself.
--
-- The same decoration is put on two kinds of host:
--   * aura buttons the client creates for the native aura display (Auras.lua) - the client paints the
--     icon, timer and stacks there, and the decoration shows and hides with them;
--   * beacons drawn here, for reactive/execute alerts, the preview, and clients without native auras.

local _, ns = ...
local C = ns.C

local V = {}
ns.Visuals = V

local ICON_ALERT = "Interface\\SpellActivationOverlay\\IconAlert"
local ICON_ANTS  = "Interface\\SpellActivationOverlay\\IconAlertAnts"
local QUESTION   = "Interface\\Icons\\INV_Misc_QuestionMark"

V.decos = {}     -- every decoration made, so a settings change restyles them all
V.beacons = {}   -- alert key -> beacon drawn by us
local testing = false
local testToken = 0

local function G() return ns.db.general end

---------------------------------------------------------------------------
-- Anchors
---------------------------------------------------------------------------

-- A box that shows while positions are unlocked: drag it to move what hangs on it, right-click for the options
-- tab that belongs to it (`tab`, default Alert Style).
local function MakeAnchor(key, label, w, h, tab)
    local f = CreateFrame("Frame", "NatesToolkit" .. key .. "Anchor", UIParent)
    f:SetSize(w, h)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f.key = key

    local box = f:CreateTexture(nil, "BACKGROUND")
    box:SetAllPoints()
    box:SetColorTexture(0.25, 0.6, 1, 0.25)
    local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint("CENTER")
    text:SetText(label .. "\n|cffffffffdrag to move|r")
    f.box, f.text = box, text

    f:SetScript("OnDragStart", function(self) if not G().locked then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        ns.db.anchors[key] = { p, "UIParent", rp, x, y }
    end)
    f:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" and ns.OpenOptions then ns.OpenOptions(tab or "style") end
    end)
    return f
end

V.MakeAnchor = MakeAnchor
V.anchor = MakeAnchor("alerts", "Alerts", 56, 56)
V.artAnchor = MakeAnchor("art", "Overlay art", 256, 128)

local function PlaceAnchor(f)
    local p = ns.db.anchors[f.key]
    f:ClearAllPoints()
    f:SetPoint(p[1], UIParent, p[3], p[4], p[5])
    local unlocked = not G().locked
    f.box:SetShown(unlocked)
    f.text:SetShown(unlocked)
    f:EnableMouse(unlocked)
    -- While unlocked the box sits above the action bars and other addons' frames, which would otherwise take the
    -- mouse first (the buff reminder box often sits just above the bars). Locked, it goes back under them.
    f:SetFrameStrata(unlocked and "HIGH" or "MEDIUM")
    if unlocked then f:Raise() end
end
V.PlaceAnchor = PlaceAnchor

-- Grow direction -> (anchor point, step x/y between alerts, offset for a second row)
function V.Geometry()
    local g = G()
    local size, gap = g.size, g.spacing
    local labelH = g.showName and math.max(12, math.floor(size * 0.24)) + 4 or 0
    local across = size + gap
    local down = size + labelH + gap
    -- corner points, matching the native aura container's flow layout (Auras.lua)
    if g.grow == "LEFT" then return "TOPRIGHT", -across, 0, 0, -down end
    if g.grow == "UP" then return "BOTTOMLEFT", 0, down, across, 0 end
    if g.grow == "DOWN" then return "TOPLEFT", 0, -down, across, 0 end
    return "TOPLEFT", across, 0, 0, -down
end

---------------------------------------------------------------------------
-- Decoration
---------------------------------------------------------------------------

local function TryAnimate(fn) pcall(fn) end

local function AntsOnUpdate(self, elapsed)
    if self.ants:IsShown() and AnimateTexCoords then
        AnimateTexCoords(self.ants, 256, 256, 48, 48, 22, elapsed, 0.01)
    end
end

-- host: the frame to decorate. alert: the alert. iconTexture: the host's icon (for the pop animation).
-- template: optional frame template (native aura buttons want DisableUntrustedLayoutScriptsTemplate).
function V.Decorate(host, alert, iconTexture, template)
    local ok, deco = pcall(CreateFrame, "Frame", nil, host, template)
    if not ok or type(deco) ~= "table" then deco = CreateFrame("Frame", nil, host) end
    deco:SetAllPoints(host)
    local okL, level = pcall(host.GetFrameLevel, host)
    if okL and not C.IsSecret(level) and type(level) == "number" then
        pcall(deco.SetFrameLevel, deco, level + 5)
    end
    deco.host, deco.alert, deco.icon = host, alert, iconTexture

    local ring = deco:CreateTexture(nil, "OVERLAY", nil, 1)
    ring:SetTexture(ICON_ALERT)
    ring:SetTexCoord(0.00781250, 0.50781250, 0.27734375, 0.52734375)
    ring:SetBlendMode("ADD")
    ring:SetPoint("CENTER", host, "CENTER")
    deco.ring = ring

    local ants = deco:CreateTexture(nil, "OVERLAY", nil, 2)
    ants:SetTexture(ICON_ANTS)
    ants:SetBlendMode("ADD")
    ants:SetPoint("CENTER", host, "CENTER")
    deco.ants = ants
    deco:SetScript("OnUpdate", AntsOnUpdate)

    -- the modern look: a thin black frame around the icon and a pulsing accent border outside it
    local Th = ns.Theme
    deco.frameEdges = Th.Border(deco, Th.C.border, 1, "OVERLAY", 0)
    deco.glowHost = CreateFrame("Frame", nil, deco)
    deco.glowHost:SetAllPoints(deco)
    deco.glowEdges = Th.Border(deco.glowHost, Th.C.accent, 2, "OVERLAY", 3)
    TryAnimate(function()
        local ag = deco.glowHost:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(0.35); a:SetDuration(0.6); a:SetSmoothing("IN_OUT")
        deco.glowPulse = ag
    end)

    local label = deco:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOP", host, "BOTTOM", 0, -3)
    label:SetText(alert.name)
    label:SetWordWrap(false)
    deco.label = label

    -- Retail-style overlay art, anchored around the screen-centre anchor
    deco.art = {}
    if alert.art then
        for i, side in ipairs({ "left", "right" }) do
            local t = deco:CreateTexture(nil, "BACKGROUND")
            local ok = t:SetTexture(ns.ART_PATH .. alert.art)
            t.missing = (ok == false)
            t:SetBlendMode("ADD")
            if side == "right" then t:SetTexCoord(1, 0, 0, 1) end
            t.side = side
            deco.art[i] = t
        end
    end

    -- Ring pulse
    TryAnimate(function()
        local ag = ring:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(0.45); a:SetDuration(0.6); a:SetSmoothing("IN_OUT")
        deco.ringPulse = ag
    end)

    -- Pop-in on the icon
    if iconTexture then
        TryAnimate(function()
            local ag = iconTexture:CreateAnimationGroup()
            local s = ag:CreateAnimation("Scale")
            if s.SetScaleFrom then s:SetScaleFrom(1.7, 1.7); s:SetScaleTo(1, 1) else s:SetScale(0.6, 0.6) end
            s:SetDuration(0.2); s:SetSmoothing("OUT")
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.15)
            deco.pop = ag
        end)
    end

    pcall(deco.SetScript, deco, "OnShow", function(self) V.OnAppear(self) end)

    V.decos[#V.decos + 1] = deco
    V.StyleDeco(deco)
    return deco
end

-- Applies the current settings to one decoration.
function V.StyleDeco(deco)
    local g = G()
    local size = deco.sizeOverride or g.size
    local alert = deco.alert

    -- classic: the golden proc ring and marching ants; modern: a thin frame and a pulsing accent border
    local modern = ns.Theme.Modern()
    local classicRing = g.ring and not modern
    deco.ring:SetSize(size * 1.45, size * 1.45)
    deco.ants:SetSize(size * 1.27, size * 1.27)
    deco.ring:SetShown(classicRing)
    deco.ants:SetShown(classicRing)
    if deco.ringPulse then
        if classicRing then deco.ringPulse:Play() else deco.ringPulse:Stop() end
    end
    ns.Theme.ShowEdges(deco.frameEdges, modern)
    deco.glowHost:SetShown(modern and g.ring)
    if deco.glowPulse then
        if modern and g.ring then deco.glowPulse:Play() else deco.glowPulse:Stop() end
    end
    if modern and deco.icon then pcall(deco.icon.SetTexCoord, deco.icon, 0.08, 0.92, 0.08, 0.92) end

    local font = ns.SharedFont(modern and ns.Theme.FONT or GameFontNormal:GetFont())
    deco.label:SetFont(font, math.max(9, math.floor(size * 0.2)), "OUTLINE")
    deco.label:SetWidth(size + g.spacing - 2)
    deco.label:SetShown(g.showName)

    local showArt = g.art and ns.Pref(alert, "art")
    local scale = g.artScale
    for _, t in ipairs(deco.art) do
        local wanted = showArt and not t.missing
            and (alert.side == nil or alert.side == "both" or alert.side == t.side)
        t:SetShown(wanted)
        t:SetSize(128 * scale, 256 * scale)
        t:SetAlpha(g.artAlpha)
        t:ClearAllPoints()
        if t.side == "left" then
            t:SetPoint("RIGHT", V.artAnchor, "CENTER", -128 * scale, 0)
        else
            t:SetPoint("LEFT", V.artAnchor, "CENTER", 128 * scale, 0)
        end
    end
end

local function SetDecoVisible(deco, alpha)
    deco:SetAlpha(alpha)
    if deco.icon then pcall(deco.icon.SetAlpha, deco.icon, alpha) end
    if deco.fadeExtra then for _, r in ipairs(deco.fadeExtra) do pcall(r.SetAlpha, r, alpha) end end
end

-- Called when a decorated alert appears (OnShow of its host).
function V.OnAppear(deco)
    local g = G()
    SetDecoVisible(deco, 1)
    if g.pop and deco.pop then pcall(deco.pop.Play, deco.pop) end
    if not testing and not deco.silent then ns.PlayAlertSound(deco.alert) end
    if ns.Theme.Modern() then
        if deco.glowPulse and g.ring then deco.glowPulse:Play() end
    elseif deco.ringPulse and g.ring then deco.ringPulse:Play() end

    deco.token = (deco.token or 0) + 1
    if g.duration and g.duration > 0 and deco.alert.kind ~= "execute" and not testing then
        local token = deco.token
        C_Timer.After(g.duration, function()
            if deco.token == token then SetDecoVisible(deco, 0) end
        end)
    end
end

---------------------------------------------------------------------------
-- Beacons drawn by Nate's Toolkit
---------------------------------------------------------------------------

V.row = CreateFrame("Frame", "NatesToolkitRow", V.anchor)
V.row:SetSize(1, 1)

local function FontBeacon(b)
    ns.Refont(b.count, ns.SharedFont())
    ns.RefontCooldown(b.cd, ns.SharedFont())
end

local function NewBeacon(alert)
    local b = CreateFrame("Frame", nil, V.row)
    b:Hide()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints()
    b.cd:SetReverse(true)
    b.cd:SetDrawEdge(false)

    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)

    b.deco = V.Decorate(b, alert, b.icon)
    b.deco.fadeExtra = { b.cd, b.count }
    FontBeacon(b)
    b.alert = alert
    return b
end

function V.GetBeacon(alert)
    local b = V.beacons[alert.key]
    if not b then
        b = NewBeacon(alert)
        V.beacons[alert.key] = b
    elseif b.alert ~= alert then
        -- same alert, rebuilt list after a settings change: reuse the frame
        b.alert, b.deco.alert = alert, alert
        b.deco.label:SetText(alert.name)
    end
    return b
end

-- info: { icon, start, duration, count, alpha (may be a secret value), order }
function V.ShowBeacon(alert, info)
    if testing and not info.test then return end
    local b = V.GetBeacon(alert)
    b.icon:SetTexture(info.icon or b.lastIcon or QUESTION)
    b.lastIcon = info.icon or b.lastIcon
    if info.start and info.duration and info.duration > 0 then
        b.cd:SetCooldown(info.start, info.duration)
        b.cd:Show()
    else
        b.cd:Hide()
    end
    if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(not G().showTimer) end
    b.count:SetText(info.count and info.count > 1 and info.count or "")
    b.order = info.order or 50
    b.deco.silent = info.silent
    -- the alpha may be a secret value (execute range): pass it on, never compare it
    if info.hasAlpha then b:SetAlpha(info.alpha) else b:SetAlpha(1) end
    if not b:IsShown() then
        b:Show()
        V.Layout()
    end
end

function V.HideBeacon(alert)
    local b = V.beacons[alert.key]
    if b and b:IsShown() then
        b:Hide()
        V.Layout()
    end
end

function V.HideAllBeacons()
    for _, b in pairs(V.beacons) do b:Hide() end
    V.Layout()
end

function V.Layout()
    local g = G()
    local point, dx, dy, rowX, rowY = V.Geometry()
    local shown = {}
    for _, b in pairs(V.beacons) do
        if b:IsShown() then shown[#shown + 1] = b end
    end
    table.sort(shown, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.alert.key < b.alert.key
    end)

    -- Our row sits next to the native aura row when that one is in use.
    local ox, oy = 0, 0
    if ns.Auras and ns.Auras.native and ns.Auras.groups and ns.Auras.groups > 0 and not testing then
        ox, oy = rowX, rowY
    end
    for i, b in ipairs(shown) do
        b:SetSize(g.size, g.size)
        b:ClearAllPoints()
        b:SetPoint(point, V.anchor, point, ox + dx * (i - 1), oy + dy * (i - 1))
    end
end

---------------------------------------------------------------------------
-- Visibility (combat-only option)
---------------------------------------------------------------------------

function V.UpdateVisibility()
    local g = G()
    local show = testing or not g.combatOnly or ns.InCombat() or not g.locked
    V.row:SetShown(show)
    if ns.Auras and ns.Auras.SetShown then ns.Auras.SetShown(show) end
end

ns.On("PLAYER_REGEN_DISABLED", function() V.UpdateVisibility() end)
ns.On("PLAYER_REGEN_ENABLED", function() V.UpdateVisibility() end)

---------------------------------------------------------------------------
-- Preview
---------------------------------------------------------------------------

function V.ShowTest(seconds)
    testToken = testToken + 1
    local token = testToken
    V.HideAllBeacons()
    testing = true
    V.UpdateVisibility()
    local n = 0
    local now = GetTime()
    for _, alert in ipairs(ns.alerts) do
        if ns.Pref(alert, "enabled") and not alert.reminder and n < 6 then
            n = n + 1
            local icon = alert.ids[1] and C.SpellIcon(alert.ids[1])
            if not icon then
                local _, i = C.SpellInfo(alert.name)
                icon = i
            end
            V.ShowBeacon(alert, { test = true, icon = icon, start = now, duration = seconds,
                count = alert.kind == "aura" and n == 2 and 3 or nil, order = n })
        end
    end
    if n == 0 then ns.Print("No alerts are ticked for your class. Tick some on the Alerts tab.") end
    C_Timer.After(seconds, function()
        if token ~= testToken then return end
        testing = false
        V.HideAllBeacons()
        V.UpdateVisibility()
        if ns.Reactive and ns.Reactive.Update then ns.Reactive.Update() end
        if ns.Auras and ns.Auras.ScanFallback then ns.Auras.ScanFallback() end
    end)
end

function V.IsTesting() return testing end

---------------------------------------------------------------------------
-- Settings changed
---------------------------------------------------------------------------

function V.Reload()
    local g = G()
    PlaceAnchor(V.anchor)
    PlaceAnchor(V.artAnchor)
    V.anchor:SetSize(g.size, g.size)
    V.anchor:SetAlpha(1)
    V.row:SetAlpha(g.alpha)
    -- hide beacons whose alert is gone or switched off (kept for reuse)
    for key, b in pairs(V.beacons) do
        local alert = ns.alertsByKey[key]
        if not alert or not ns.Pref(alert, "enabled") then
            b:Hide()
        else
            b.alert, b.deco.alert = alert, alert
        end
        FontBeacon(b)
    end
    for _, deco in ipairs(V.decos) do V.StyleDeco(deco) end
    V.Layout()
    V.UpdateVisibility()
end
