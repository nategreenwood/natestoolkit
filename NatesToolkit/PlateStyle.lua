-- Nate's Toolkit nameplate look: a clean, flat plate drawn over Blizzard's (which is made invisible, not removed).
--
--   * Name above the bar (left or centred, cut short with "..." at the bar's width), a flat health bar with the
--     level inside on the left and the health % on the right, a thin dark border.
--   * Your target gets a light border with a soft glow, your focus the same in its own colour; the plate under the
--     mouse a dimmer one.
--   * A cast bar under the health bar, with the spell's icon and name, grey when it can't be interrupted.
--   * Raid target icon on the left.
-- Every part is set in the nameplate editor (/ntk plates), which draws sample plates with this same code.
--
-- WoW Forever hides health, names and cast details from addons in combat. None of them is read here: they are
-- handed to the game's own setters (status bar values, SetText, SetFormattedText, SetAlphaFromBoolean), which
-- accept hidden values and draw them. Only plain values are ever compared.
--
-- While another nameplate addon is loaded (EUI Nameplates, Plater, ...), this look gives way to it (an option);
-- the extras in Nameplates.lua (debuffs, markers, SipCheck line, ...) work either way.

local _, ns = ...
local C = ns.C

local PS = {}
ns.PlateStyle = PS

local WHITE = "Interface\\Buttons\\WHITE8X8"

PS.DEFAULTS = {
    enabled = true,
    giveWay = true,  -- while another nameplate addon is loaded, leave the look to it
    width = 130, height = 14, offsetY = 0,
    texture = "flat",
    font = "default", outline = "OUTLINE",
    bg = { r = 0.06, g = 0.06, b = 0.07, a = 0.9 },
    border = { r = 0, g = 0, b = 0, a = 1 }, borderSize = 1,
    hostile = { r = 0.80, g = 0.13, b = 0.13 },
    neutral = { r = 0.90, g = 0.72, b = 0.12 },
    friendly = { r = 0.22, g = 0.70, b = 0.25 },
    tapped = { r = 0.50, g = 0.50, b = 0.50 },
    classColors = true, -- enemy players in their class colour
    target = { border = { r = 1, g = 1, b = 1 }, glow = true, scale = 1, hover = true },
    focus = { border = { r = 0.72, g = 0.45, b = 1 }, glow = true, scale = 1 }, -- on/off: nameplates.focus
    -- names: "both" shows a WoW Forever player's first name and surname, "first" only the first name
    name = { enabled = true, size = 11, x = 0, y = 3, align = "LEFT", color = "white", names = "both" },
    -- color: "difficulty" (grey, green, yellow, orange or red, by the level's distance from yours) or "white"
    level = { enabled = true, size = 10, x = 4, y = 0, color = "difficulty" },
    hp = { mode = "percent", size = 10, x = -4, y = 0 },
    cast = { enabled = true, height = 10, gap = 2, icon = true, text = true, size = 9,
        color = { r = 1, g = 0.7, b = 0.1 }, shield = { r = 0.55, g = 0.55, b = 0.6 } },
    raid = { enabled = true, size = 18 },
    -- friendly NPCs: a simpler plate in the same style, the name with the NPC's <title> under it and a slim bar
    -- ("target": only on your target and focus, "always" or "never")
    friendlyNpc = { enabled = true, size = 11, title = true, titleSize = 9, bar = "target", barHeight = 4, width = 90 },
    -- friendly players (players you can't attack): a centred name, their title and <guild> above the bar ("above")
    -- or under it ("below"), and a bar shown "never", on your "target" (and focus) or "always".
    -- titlePlace: "line" gives the title its own line, "name" writes it with the name ("Sergeant Tamsin")
    friendlyPlayer = { enabled = true, size = 11, nameColor = "class", title = true, titlePlace = "line", guild = true,
        infoSize = 9,
        info = "above", bar = "always", barColor = "reaction", barHeight = 10, width = 110, texts = true },
}

local function Cfg() return ns.db.nameplates.style end
local function Report(where, err) if ns.Report then ns.Report(where, err) end end

function PS.Init()
    local style = ns.db.nameplates.style or {}
    -- Up to 2.9.0 the level's colour was a yes / no, "difficulty", off by default. A saved "no" can't be told from
    -- that default, so either answer becomes the new default, level.color = "difficulty".
    if type(style.level) == "table" then style.level.difficulty = nil end
    ns.db.nameplates.style = ns.UF.DeepDefaults(PS.DEFAULTS, style)
end

function PS.RestoreDefaults()
    local keep = ns.db.nameplates.style or {}
    ns.db.nameplates.style = ns.UF.DeepDefaults(PS.DEFAULTS, { toldGiveWay = keep.toldGiveWay })
    if ns.db.nameplates.focus then ns.db.nameplates.focus.enabled = true end -- its switch is in the editor too
    if ns.Nameplates and ns.Nameplates.Reload then ns.Nameplates.Reload() end
    if PS.Editor and PS.Editor.Refresh then PS.Editor.Refresh() end
end

---------------------------------------------------------------------------
-- Giving way to another nameplate addon
---------------------------------------------------------------------------

local OTHERS = {
    { "EUIStandaloneNameplates", "EUI Nameplates" }, { "EllesmereUINameplates", "EllesmereUI Nameplates" },
    { "Plater", "Plater" }, { "Kui_Nameplates", "KuiNameplates" }, { "TidyPlates_ThreatPlates", "Threat Plates" },
    { "TidyPlates", "TidyPlates" }, { "NeatPlates", "NeatPlates" }, { "ElvUI", "ElvUI" },
}

function PS.OtherPlateAddon()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not loaded then return nil end
    for _, o in ipairs(OTHERS) do
        local ok, yes = pcall(loaded, o[1])
        if ok and yes then return o[2] end
    end
    return nil
end

function PS.GivingWayTo()
    if not ns.db or not Cfg().giveWay then return nil end
    if PS.other == nil then
        local other = PS.OtherPlateAddon()
        if not PS.loggedIn then return other end -- addons may still be loading: don't remember yet
        PS.other = other or false
    end
    return PS.other or nil
end

-- Our look is drawn (switched on, and not giving way).
function PS.Active()
    return ns.db and ns.db.nameplates and ns.db.nameplates.style and Cfg().enabled and not PS.GivingWayTo() and true
        or false
end

ns.On("PLAYER_LOGIN", function()
    PS.loggedIn = true
    PS.other = nil
    if not ns.db or not ns.db.nameplates or not ns.db.nameplates.style then return end
    local cfg = Cfg()
    local other = PS.GivingWayTo()
    if other and cfg.enabled and cfg.toldGiveWay ~= other then
        ns.Print(other .. " is loaded, so Nate's Toolkit leaves the nameplates' look to it and only adds its extras " ..
            "(debuffs, markers, SipCheck). Turn " .. other .. " off to use Nate's Toolkit's look; /ntk plates to set it up.")
    end
    cfg.toldGiveWay = other or nil
end)

---------------------------------------------------------------------------
-- Building blocks
---------------------------------------------------------------------------

local function Font(cfg)
    local list = ns.UF and ns.UF.FONTS
    return (list and list[cfg.font]) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end
PS.Font = Font

local function Texture(cfg)
    local list = ns.UF and ns.UF.TEXTURES
    return (list and list[cfg.texture]) or WHITE
end

local function SetFont(fs, cfg, size)
    pcall(fs.SetFont, fs, Font(cfg), size, cfg.outline or "")
    if not fs:GetFont() then fs:SetFont("Fonts\\FRIZQT__.TTF", size, cfg.outline or "") end
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.8)
end

-- Four edge textures; `out` is how far outside the frame the outer side of the edge lies.
local function Edges(parent, layer, sub)
    local e = {}
    for i = 1, 4 do e[i] = parent:CreateTexture(nil, layer, nil, sub or 0) end
    return e
end

local function PlaceEdges(e, f, size, out, r, g, b, a)
    for _, t in ipairs(e) do
        t:ClearAllPoints()
        t:SetColorTexture(r, g, b, a)
        t:SetShown(size > 0)
    end
    if size <= 0 then return end
    e[1]:SetPoint("TOPLEFT", f, "TOPLEFT", -out, out); e[1]:SetPoint("TOPRIGHT", f, "TOPRIGHT", out, out)
    e[1]:SetHeight(size)
    e[2]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", -out, -out); e[2]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", out, -out)
    e[2]:SetHeight(size)
    e[3]:SetPoint("TOPLEFT", f, "TOPLEFT", -out, out - size); e[3]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", -out, size - out)
    e[3]:SetWidth(size)
    e[4]:SetPoint("TOPRIGHT", f, "TOPRIGHT", out, out - size); e[4]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", out, size - out)
    e[4]:SetWidth(size)
end

local function HideEdges(e) for _, t in ipairs(e) do t:Hide() end end

-- One plate's look. s is the size of the health bar (border included); everything else hangs around it.
function PS.New(parent)
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(130, 14)
    s.bg = s:CreateTexture(nil, "BACKGROUND")
    s.bg:SetAllPoints()
    s.health = CreateFrame("StatusBar", nil, s)
    s.health:SetMinMaxValues(0, 1)
    s.health:SetValue(1)
    s.border = Edges(s, "OVERLAY", 1)
    s.ring = Edges(s, "OVERLAY", 2)  -- target / mouseover border, just outside ours
    s.glow = Edges(s, "BACKGROUND", -1)

    -- texts above the bar's fill
    s.text = CreateFrame("Frame", nil, s)
    s.text:SetAllPoints()
    s.text:SetFrameLevel(s.health:GetFrameLevel() + 2)
    s.name = s.text:CreateFontString(nil, "OVERLAY")
    s.name:SetWordWrap(false)
    s.level = s.text:CreateFontString(nil, "OVERLAY")
    s.level:SetWordWrap(false)
    s.hp = s.text:CreateFontString(nil, "OVERLAY")
    s.hp:SetWordWrap(false)
    s.sub = s.text:CreateFontString(nil, "OVERLAY") -- a friendly NPC's <title>
    s.sub:SetWordWrap(false)
    s.sub:Hide()
    s.raid = s.text:CreateTexture(nil, "OVERLAY")
    s.raid:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    s.raid:Hide()

    -- cast bar
    local cb = CreateFrame("Frame", nil, s)
    s.castBox = cb
    cb.bg = cb:CreateTexture(nil, "BACKGROUND")
    cb.bg:SetAllPoints()
    cb.bar = CreateFrame("StatusBar", nil, cb)
    cb.bar:SetMinMaxValues(0, 1)
    cb.shield = CreateFrame("StatusBar", nil, cb) -- the same progress in grey, seen only when it can't be interrupted
    cb.shield:SetMinMaxValues(0, 1)
    cb.shield:SetFrameLevel(cb.bar:GetFrameLevel() + 1)
    cb.border = Edges(cb, "OVERLAY", 1)
    cb.icon = cb:CreateTexture(nil, "ARTWORK")
    cb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cb.iconBorder = Edges(cb, "OVERLAY", 1)
    cb.textHost = CreateFrame("Frame", nil, cb)
    cb.textHost:SetAllPoints()
    cb.textHost:SetFrameLevel(cb.shield:GetFrameLevel() + 2)
    cb.text = cb.textHost:CreateFontString(nil, "OVERLAY")
    cb.text:SetWordWrap(false)
    cb.text:SetJustifyH("LEFT")
    cb:Hide()
    return s
end

-- A plate that is your target and your focus looks like the target.
local function ScaleOf(s)
    local cfg = Cfg()
    return s.isTarget and cfg.target.scale or s.isFocus and cfg.focus.scale or 1
end

-- Size, fonts and places from the settings. Cheap enough to run on every change of target.
function PS.Layout(s)
    local cfg = Cfg()
    local bs = math.max(0, cfg.borderSize or 1)
    local w, h = cfg.width, cfg.height
    s:SetSize(w, h)
    s:SetScale(ScaleOf(s))
    s.bg:SetColorTexture(cfg.bg.r, cfg.bg.g, cfg.bg.b, cfg.bg.a)
    local tex = Texture(cfg)
    s.health:SetStatusBarTexture(tex)
    s.health:ClearAllPoints()
    s.health:SetPoint("TOPLEFT", bs, -bs)
    s.health:SetPoint("BOTTOMRIGHT", -bs, bs)
    PlaceEdges(s.border, s, bs, 0, cfg.border.r, cfg.border.g, cfg.border.b, cfg.border.a)
    PS.Highlight(s)

    -- name
    local n = cfg.name
    s.name:SetShown(n.enabled and true or false)
    SetFont(s.name, cfg, n.size)
    s.name:ClearAllPoints()
    if n.align == "CENTER" then
        s.name:SetJustifyH("CENTER")
        s.name:SetPoint("BOTTOM", s, "TOP", n.x, n.y)
        s.name:SetWidth(w + 20)
    else
        s.name:SetJustifyH("LEFT")
        s.name:SetPoint("BOTTOMLEFT", s, "TOPLEFT", n.x, n.y)
        s.name:SetWidth(math.max(20, w - n.x))
    end
    -- level and health text, inside the bar
    local l = cfg.level
    s.level:SetShown(l.enabled and true or false)
    SetFont(s.level, cfg, l.size)
    s.level:ClearAllPoints()
    s.level:SetPoint("LEFT", s, "LEFT", l.x, l.y)
    local p = cfg.hp
    s.hp:SetShown(p.mode ~= "none")
    SetFont(s.hp, cfg, p.size)
    s.hp:ClearAllPoints()
    s.hp:SetPoint("RIGHT", s, "RIGHT", p.x, p.y)
    -- raid icon, left of the bar
    s.raid:SetSize(cfg.raid.size, cfg.raid.size)
    s.raid:ClearAllPoints()
    s.raid:SetPoint("RIGHT", s, "LEFT", -4, 0)

    -- cast bar under the health bar, its icon at the left
    local c, cb = cfg.cast, s.castBox
    local ch = c.height
    local iconW = c.icon and ch or 0
    cb:ClearAllPoints()
    cb:SetPoint("TOPLEFT", s, "BOTTOMLEFT", iconW, -(c.gap or 2))
    cb:SetPoint("TOPRIGHT", s, "BOTTOMRIGHT", 0, -(c.gap or 2))
    cb:SetHeight(ch)
    cb.bg:SetColorTexture(cfg.bg.r, cfg.bg.g, cfg.bg.b, cfg.bg.a)
    for _, bar in ipairs({ cb.bar, cb.shield }) do
        bar:SetStatusBarTexture(tex)
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", bs, -bs)
        bar:SetPoint("BOTTOMRIGHT", -bs, bs)
    end
    cb.bar:SetStatusBarColor(c.color.r, c.color.g, c.color.b, 1)
    cb.shield:SetStatusBarColor(c.shield.r, c.shield.g, c.shield.b, 1)
    PlaceEdges(cb.border, cb, bs, 0, cfg.border.r, cfg.border.g, cfg.border.b, cfg.border.a)
    cb.icon:ClearAllPoints()
    cb.icon:SetShown(c.icon and true or false)
    if c.icon then
        cb.icon:SetPoint("TOPRIGHT", cb, "TOPLEFT", 0, 0)
        cb.icon:SetSize(ch, ch)
        PlaceEdges(cb.iconBorder, cb.icon, bs, 0, cfg.border.r, cfg.border.g, cfg.border.b, cfg.border.a)
    else
        HideEdges(cb.iconBorder)
    end
    cb.text:SetShown(c.text and true or false)
    SetFont(cb.text, cfg, c.size)
    cb.text:ClearAllPoints()
    cb.text:SetPoint("LEFT", cb, "LEFT", 3, 0)
    cb.text:SetWidth(math.max(20, w - iconW - 6))

    if s.kind == "friendlyNpc" then
        PS.LayoutFriendly(s, cfg, bs)
    elseif s.kind == "friendlyPlayer" then
        PS.LayoutFriendlyPlayer(s, cfg, bs)
    else
        s.sub:Hide()
        s.bg:Show(); s.health:Show()
    end
end

-- A friendly NPC: name and <title> centred over a slim bar, which shows only where the settings say.
function PS.LayoutFriendly(s, cfg, bs)
    local f = cfg.friendlyNpc
    local showBar = f.bar == "always" or (f.bar == "target" and (s.isTarget or s.isFocus)) or false
    s.friendlyBar = showBar
    s:SetSize(f.width, showBar and math.max(f.barHeight, 2 * bs + 1) or 1)
    s.bg:SetShown(showBar)
    s.health:SetShown(showBar)
    if showBar then
        PlaceEdges(s.border, s, bs, 0, cfg.border.r, cfg.border.g, cfg.border.b, cfg.border.a)
    else
        HideEdges(s.border)
    end
    PS.Highlight(s)
    s.level:Hide()
    s.hp:Hide()
    SetFont(s.name, cfg, f.size)
    s.name:SetJustifyH("CENTER")
    s.name:SetWidth(f.width + 60)
    s.name:Show()
    SetFont(s.sub, cfg, f.titleSize)
    s.sub:SetJustifyH("CENTER")
    s.sub:SetWidth(f.width + 60)
    s.sub:SetTextColor(0.8, 0.8, 0.8)
    local showTitle = f.title and s.titleText and true or false
    s.sub:SetShown(showTitle)
    s.name:ClearAllPoints()
    s.sub:ClearAllPoints()
    if showTitle then
        s.sub:SetText("<" .. s.titleText .. ">")
        s.sub:SetPoint("BOTTOM", s, "TOP", 0, 2)
        s.name:SetPoint("BOTTOM", s.sub, "TOP", 0, 1)
    else
        s.name:SetPoint("BOTTOM", s, "TOP", 0, 2)
    end
end

-- A friendly player: a centred name over a bar that shows only where the settings say. Their title and <guild>
-- belong to Nameplates.lua (or the editor's sample); PS.PlaceInfo stacks them above or under the bar.
function PS.LayoutFriendlyPlayer(s, cfg, bs)
    local f = cfg.friendlyPlayer
    local showBar = f.bar == "always" or (f.bar == "target" and (s.isTarget or s.isFocus)) or false
    s.friendlyBar = showBar
    s:SetSize(f.width, showBar and math.max(f.barHeight, 2 * bs + 1) or 1)
    s.bg:SetShown(showBar)
    s.health:SetShown(showBar)
    if showBar then
        PlaceEdges(s.border, s, bs, 0, cfg.border.r, cfg.border.g, cfg.border.b, cfg.border.a)
    else
        HideEdges(s.border)
    end
    PS.Highlight(s)
    local texts = showBar and f.texts and true or false
    s.level:SetShown(texts and cfg.level.enabled and true or false)
    s.hp:SetShown(texts and cfg.hp.mode ~= "none")
    s.sub:Hide()
    SetFont(s.name, cfg, f.size)
    s.name:SetJustifyH("CENTER")
    s.name:SetWidth(f.width + (PS.TitleInName(s) and 200 or 60)) -- cut off with "..." beyond this
    s.name:Show()
    s.name:ClearAllPoints()
    s.name:SetPoint("BOTTOM", s, "TOP", 0, 2)
    PS.PlaceInfo(s)
end

-- A friendly player's title and <guild> lines (s.infoTitle, s.infoGuild, handed over by whoever draws them):
-- between the name and the bar, or under the bar at s.infoY like on other plates. Returns whether it placed them.
function PS.PlaceInfo(s)
    if not (s and s.kind == "friendlyPlayer" and s.infoTitle and s.infoGuild) then return false end
    local title, guild = s.infoTitle, s.infoGuild
    local hasTitle, hasGuild = title:IsShown(), guild:IsShown()
    title:ClearAllPoints()
    guild:ClearAllPoints()
    s.name:ClearAllPoints()
    if Cfg().friendlyPlayer.info == "above" then
        local top = s
        if hasGuild then guild:SetPoint("BOTTOM", s, "TOP", 0, 2); top = guild end
        if hasTitle then title:SetPoint("BOTTOM", top, "TOP", 0, top == s and 2 or 1); top = title end
        s.name:SetPoint("BOTTOM", top, "TOP", 0, top == s and 2 or 1)
    else
        local y = s.infoY or -2
        title:SetPoint("TOP", s, "BOTTOM", 0, y)
        if hasTitle then guild:SetPoint("TOP", title, "BOTTOM", 0, -1) else guild:SetPoint("TOP", s, "BOTTOM", 0, y) end
        s.name:SetPoint("BOTTOM", s, "TOP", 0, 2)
    end
    return true
end

-- A player's class colour, from the unit or (in the editor) the sample's class.
local function ClassColor(s)
    local token = s.sampleClass
    if not token and s.unit then
        local ok, _, t = pcall(UnitClass, s.unit)
        if ok and not C.IsSecret(t) then token = t end
    end
    local c = type(token) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
    if c then return c.r, c.g, c.b end
    return nil
end
PS.ClassColor = ClassColor

-- A friendly NPC's title ("Innkeeper", "Trade Supplies"): the tooltip's second line, unless that's the level line.
function PS.NpcTitle(unit)
    if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
    if not ok or C.IsSecret(data) or type(data) ~= "table" or C.IsSecret(data.lines) or type(data.lines) ~= "table" then
        return nil
    end
    local line = data.lines[2]
    if C.IsSecret(line) or type(line) ~= "table" or C.IsSecret(line.leftText) then return nil end
    local text = line.leftText
    if type(text) ~= "string" or text == "" then return nil end
    local level = type(LEVEL) == "string" and LEVEL or "Level"
    if text:find(level, 1, true) == 1 then return nil end
    text = text:gsub("^<", ""):gsub(">$", "")
    if text == "" then return nil end
    return text
end

-- The target's light border and glow, the focus's in its own colour, the dimmer one under the mouse.
function PS.Highlight(s)
    local cfg = Cfg()
    local t = cfg.target
    local m = s.isTarget and t or s.isFocus and cfg.focus or nil
    local bs = math.max(0, cfg.borderSize or 1)
    if (s.kind == "friendlyNpc" or s.kind == "friendlyPlayer") and not s.friendlyBar then
        -- name only: nothing to put a border round
        HideEdges(s.ring)
        HideEdges(s.glow)
    elseif m then
        PlaceEdges(s.ring, s, 1, 1, m.border.r, m.border.g, m.border.b, 0.95)
        if m.glow then PlaceEdges(s.glow, s, 3, 4, m.border.r, m.border.g, m.border.b, 0.22) else HideEdges(s.glow) end
    elseif s.isHover and t.hover then
        PlaceEdges(s.ring, s, 1, 1, t.border.r, t.border.g, t.border.b, 0.45)
        HideEdges(s.glow)
    else
        HideEdges(s.ring)
        HideEdges(s.glow)
    end
    if bs == 0 then HideEdges(s.border) end
end

---------------------------------------------------------------------------
-- Values (hidden ones only go to the game's setters)
---------------------------------------------------------------------------

local function Plain(v) if C.IsSecret(v) then return nil end return v end

-- Text from a format and values that may be hidden: the client fills it in.
local function SetFormatted(fs, fmt, ...)
    if pcall(fs.SetFormattedText, fs, fmt, ...) then return true end
    local ok, text = pcall(string.format, fmt, ...)
    return ok and pcall(fs.SetText, fs, text) or false
end

local pctCurve
local function HealthPercent(unit)
    if UnitHealthPercent then
        local curve = CurveConstants and CurveConstants.ScaleTo100
        if not curve and C_CurveUtil and C_CurveUtil.CreateCurve then
            if not pctCurve then
                local ok = pcall(function()
                    local c = C_CurveUtil.CreateCurve()
                    if c.SetType and Enum and Enum.LuaCurveType then c:SetType(Enum.LuaCurveType.Linear) end
                    c:AddPoint(0, 0); c:AddPoint(1, 100)
                    pctCurve = c
                end)
                if not ok then pctCurve = false end
            end
            curve = pctCurve or nil
        end
        if curve then
            local ok, v = pcall(UnitHealthPercent, unit, true, curve)
            if ok and type(v) == "number" then return v end
        end
    end
    local ok1, h = pcall(UnitHealth, unit)
    local ok2, m = pcall(UnitHealthMax, unit)
    h, m = ok1 and Plain(h), ok2 and Plain(m)
    if type(h) == "number" and type(m) == "number" and m > 0 then return h / m * 100 end
    return nil
end

local function Rgb(c) return c.r, c.g, c.b end

-- The bar colour: grey when tapped, class colour for enemy players, else by reaction.
function PS.BarColor(unit)
    local cfg = Cfg()
    if C.Ask(UnitIsTapDenied, unit) == true then return Rgb(cfg.tapped) end
    local isPlayer = C.Ask(UnitIsPlayer, unit) == true
    if isPlayer and cfg.classColors then
        local ok, _, token = pcall(UnitClass, unit)
        token = ok and Plain(token)
        local c = type(token) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
        if c and C.Ask(UnitCanAttack, "player", unit) == true then return c.r, c.g, c.b end
    end
    local ok, reaction = pcall(UnitReaction, unit, "player")
    reaction = ok and Plain(reaction)
    if type(reaction) == "number" then
        if reaction <= 3 then return Rgb(cfg.hostile) end
        if reaction == 4 then return Rgb(cfg.neutral) end
        return Rgb(cfg.friendly)
    end
    if C.Ask(UnitCanAttack, "player", unit) == true then return Rgb(cfg.hostile) end
    return Rgb(cfg.friendly)
end

-- Level colours, relative to your own level: grey, green, yellow, orange or red (down to PS.PlayerLevelChanged).

-- Your level, or nil while it was never readable. The highest seen counts: right after a level-up UnitLevel can
-- still give the old one, and it may be hidden in combat.
local playerLevel
local function PlayerLevel()
    local ok, level = pcall(UnitLevel, "player")
    level = ok and Plain(level)
    if type(level) == "number" and level > (playerLevel or 0) then playerLevel = level end
    return playerLevel
end

-- How many levels below you still give experience (green rather than grey).
local function GreenRange(player)
    if type(GetQuestGreenRange) == "function" then
        local ok, range = pcall(GetQuestGreenRange, "player")
        range = ok and Plain(range)
        if type(range) == "number" then return range end
    end
    -- the classic rules: the highest grey level is 0 up to level 5, then falls further behind as you level
    if player <= 5 then return player - 1 end
    if player <= 39 then return math.floor(player / 10) + 4 end
    if player <= 59 then return math.floor(player / 5) end
    return 8
end

-- The game's own colour for a level, when it has a function for it and the answer can be read.
local function ClientColor(level)
    local fn = GetCreatureDifficultyColor or GetQuestDifficultyColor
    if type(fn) ~= "function" then return nil end
    local ok, c = pcall(fn, level)
    if not ok or C.IsSecret(c) or type(c) ~= "table" then return nil end
    local r, g, b = Plain(c.r), Plain(c.g), Plain(c.b)
    if type(r) == "number" and type(g) == "number" and type(b) == "number" then return r, g, b end
    return nil
end

-- The colour for a readable level.
local function DifficultyColor(level)
    if level <= 0 then return 1, 0.3, 0.25 end -- "??": a boss, or far above you
    local r, g, b = ClientColor(level)
    if r then return r, g, b end
    local player = PlayerLevel()
    if not player then return 0.95, 0.95, 0.95 end
    local diff = level - player
    if diff >= 5 then return 1, 0.1, 0.1 end
    if diff >= 3 then return 1, 0.5, 0.25 end
    if diff >= -2 then return 1, 0.82, 0 end
    if -diff <= GreenRange(player) then return 0.25, 0.75, 0.25 end
    return 0.5, 0.5, 0.5
end

-- The same colours as a curve over levels, for the client to look a hidden level up in. Every change of colour
-- gets a point on both sides, so whole levels come out exact however the curve blends between points.
local function BuildLevelCurve(player)
    local curve = C_CurveUtil.CreateColorCurve()
    local r, g, b = DifficultyColor(-1)
    local lastX = -1
    curve:AddPoint(lastX, CreateColor(r, g, b, 1))
    for level = 1, player + 5 do -- red from there on
        local r2, g2, b2 = DifficultyColor(level)
        if r2 ~= r or g2 ~= g or b2 ~= b then
            if level - 1 > lastX then curve:AddPoint(level - 1, CreateColor(r, g, b, 1)) end
            curve:AddPoint(level, CreateColor(r2, g2, b2, 1))
            r, g, b, lastX = r2, g2, b2, level
        end
    end
    return curve
end

local levelCurve, levelCurveFor -- the curve (false: can't be made) and the player level it was built for
local function LevelCurve()
    local player = PlayerLevel()
    if not player then return nil end
    if levelCurveFor ~= player then
        levelCurveFor = player
        levelCurve = false
        if C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor then
            local ok, curve = pcall(BuildLevelCurve, player)
            if ok then levelCurve = curve end
        end
    end
    return levelCurve or nil
end

local function ColorFromCurve(fs, curve, level) fs:SetTextColor(curve:Evaluate(level):GetRGB()) end

-- You gained a level (newLevel, when the game says so): the colours are worked out afresh.
function PS.PlayerLevelChanged(newLevel)
    newLevel = Plain(newLevel)
    if type(newLevel) == "number" and newLevel > (playerLevel or 0) then playerLevel = newLevel end
    levelCurveFor = nil
end

function PS.UpdateColor(s)
    local unit = s.unit
    if not unit then return end
    local r, g, b = PS.BarColor(unit)
    if s.kind == "friendlyPlayer" and Cfg().friendlyPlayer.barColor == "class" then
        local cr, cg, cb = ClassColor(s)
        if cr then r, g, b = cr, cg, cb end
    end
    s.health:SetStatusBarColor(r, g, b, 1)
    s.barR, s.barG, s.barB = r, g, b
    PS.UpdateNameColor(s)
end

function PS.UpdateNameColor(s)
    local mode = Cfg().name.color
    local r, g, b = 0.95, 0.95, 0.95
    if s.kind == "friendlyPlayer" then
        local m = Cfg().friendlyPlayer.nameColor
        if m == "class" then
            local cr, cg, cb = ClassColor(s)
            if cr then r, g, b = cr, cg, cb end
        elseif m == "reaction" then
            local f = Cfg().friendly
            r, g, b = math.min(1, f.r + 0.2), math.min(1, f.g + 0.2), math.min(1, f.b + 0.2)
        end
    elseif s.kind == "friendlyNpc" and s.barR then
        -- like the game's own friendly names: in the bar's (reaction) colour, a little lighter
        r, g, b = math.min(1, s.barR + 0.2), math.min(1, s.barG + 0.2), math.min(1, s.barB + 0.2)
    elseif mode == "reaction" and s.barR then
        r, g, b = math.min(1, s.barR + 0.25), math.min(1, s.barG + 0.25), math.min(1, s.barB + 0.25)
    elseif mode == "class" and (s.sampleClass or (s.unit and C.Ask(UnitIsPlayer, s.unit) == true)) then
        local cr, cg, cb = ClassColor(s)
        if cr then r, g, b = cr, cg, cb end
    end
    s.name:SetTextColor(r, g, b)
end

-- Whether this plate writes the player's title with the name rather than on its own line.
function PS.TitleInName(s)
    local f = Cfg().friendlyPlayer
    return s.kind == "friendlyPlayer" and f.title and f.titlePlace == "name" or false
end

-- "Sergeant" + "Tamsin", "Tamsin" + "the Patient", "Tamsin" + ", Champion of the Naaru": a title goes where the game
-- puts it.
local function WithTitle(name, before, after)
    if before ~= "" then name = before .. " " .. name end
    if after ~= "" then name = name .. (after:sub(1, 1) == "," and "" or " ") .. after end
    return name
end

-- On WoW Forever UnitName's second value is a player's surname. With "both" names it follows the first name;
-- hidden (secret) values can't be tested, only joined by the game's string.format and handed to the font string.
function PS.UpdateName(s)
    local ok, name, surname = pcall(UnitName, s.unit)
    if not ok or (not C.IsSecret(name) and type(name) ~= "string") then s.name:SetText(""); return end
    local text = name
    if Cfg().name.names ~= "first" and C.Ask(UnitIsPlayer, s.unit) == true then
        if C.IsSecret(surname) or C.IsSecret(name) then
            if C.IsSecret(surname) or surname ~= nil then
                local okF, joined = pcall(string.format, "%s %s", name, surname)
                if okF then text = joined end
            end
        elseif type(surname) == "string" and surname ~= "" then
            text = name .. " " .. surname
        end
    end
    if PS.TitleInName(s) then
        local okP, full = pcall(UnitPVPName, s.unit)
        if okP and C.IsSecret(full) then
            -- hidden: it can't be taken apart, but it is the title, first name and surname, ready to show
            if Cfg().name.names ~= "first" then text = full end
        elseif not C.IsSecret(text) then
            local title, before, after = ns.Nameplates.TitleOf(s.unit)
            if title then text = WithTitle(text, before, after) end
        end
    end
    pcall(s.name.SetText, s.name, text)
end

-- In combat the level may be hidden: it's still written, in the colour of the last level read for this unit
-- (s.knownLevel, forgotten when the plate goes to another unit). With none read, the client is asked to pick the
-- colour from a curve; when it won't, the level is white until it can be read.
function PS.UpdateLevel(s)
    local ok, level = pcall(UnitLevel, s.unit)
    local hidden = ok and C.IsSecret(level)
    if not ok or (not hidden and type(level) ~= "number") then s.level:SetText(""); return end
    local known
    if hidden then
        known = s.knownLevel
    else
        known = level
        if level ~= 0 then s.knownLevel = level end -- 0: the game doesn't know it yet
    end
    if known and known <= 0 then
        s.level:SetText("??")
    elseif not hidden then
        s.level:SetText(tostring(level))
    elseif not SetFormatted(s.level, "%d", level) then
        s.level:SetText("")
    end
    if Cfg().level.color == "difficulty" then
        if known then s.level:SetTextColor(DifficultyColor(known)); return end
        local curve = LevelCurve()
        if curve and pcall(ColorFromCurve, s.level, curve, level) then return end
    end
    s.level:SetTextColor(0.95, 0.95, 0.95)
end

function PS.UpdateHealth(s)
    local unit = s.unit
    if not unit then return end
    local ok = pcall(function()
        s.health:SetMinMaxValues(0, UnitHealthMax(unit))
        s.health:SetValue(UnitHealth(unit))
    end)
    if not ok then s.health:SetMinMaxValues(0, 1); s.health:SetValue(1) end
    local mode = Cfg().hp.mode
    s.hp:SetTextColor(0.95, 0.95, 0.95)
    if mode == "percent" then
        local pct = HealthPercent(unit)
        if (not C.IsSecret(pct) and pct == nil) or not SetFormatted(s.hp, "%.0f%%", pct) then s.hp:SetText("") end
    elseif mode == "value" then
        local okH, h = pcall(UnitHealth, unit)
        if not okH then s.hp:SetText("")
        elseif not C.IsSecret(h) and type(h) == "number" and AbbreviateLargeNumbers then
            s.hp:SetText(AbbreviateLargeNumbers(h))
        elseif not SetFormatted(s.hp, "%d", h) then
            s.hp:SetText("")
        end
    else
        s.hp:SetText("")
    end
end

function PS.UpdateRaid(s)
    if not Cfg().raid.enabled then s.raid:Hide(); return end
    local ok, idx = pcall(GetRaidTargetIndex, s.unit)
    if not ok or (not C.IsSecret(idx) and type(idx) ~= "number") then s.raid:Hide(); return end
    if SetRaidTargetIconTexture and pcall(SetRaidTargetIconTexture, s.raid, idx) then s.raid:Show() else s.raid:Hide() end
end

-- Your target or your focus changed: is it this plate?
function PS.UpdateTarget(s)
    local was = s.isTarget or s.isFocus or false
    s.isTarget = s.unit and C.Ask(UnitIsUnit, s.unit, "target") == true or false
    local NP = ns.Nameplates
    s.isFocus = s.unit and NP and NP.IsFocus(s.unit) or false
    s:SetScale(ScaleOf(s))
    if (s.kind == "friendlyNpc" or s.kind == "friendlyPlayer") and was ~= (s.isTarget or s.isFocus) then
        PS.Layout(s) -- the slim bar may come or go with the target or focus
    else
        PS.Highlight(s)
    end
end

---------------------------------------------------------------------------
-- Cast bar: the client runs it from a timer it hands out (cast times on other units are hidden from addons). On a
-- client without those timers, readable times are followed here and hidden ones are copied from Blizzard's own
-- (invisible) cast bar, which keeps running under ours.
---------------------------------------------------------------------------

local function BlizzCastBar(plate)
    local uf = plate and plate.UnitFrame
    if type(uf) ~= "table" then return nil end
    local bc = uf.castBar or uf.CastBar
    if type(bc) == "table" and bc.GetMinMaxValues and not (bc.IsForbidden and bc:IsForbidden()) then return bc end
    return nil
end

local function CastOnUpdate(cb)
    local now = GetTime() * 1000
    if cb.startMS then
        if now >= cb.endMS then cb:Hide(); cb:SetScript("OnUpdate", nil); return end
        local v = cb.channel and (cb.endMS - now) or (now - cb.startMS)
        cb.bar:SetValue(v); cb.shield:SetValue(v)
        return
    end
    local bc = cb.src
    if bc and bc:IsShown() then
        pcall(function()
            local lo, hi = bc:GetMinMaxValues()
            local v = bc:GetValue()
            cb.bar:SetMinMaxValues(lo, hi); cb.bar:SetValue(v)
            cb.shield:SetMinMaxValues(lo, hi); cb.shield:SetValue(v)
        end)
    elseif bc then
        cb:Hide(); cb:SetScript("OnUpdate", nil)
    end
end

-- Lets the client move the bar (and the grey one over it): the times themselves are never read. True when it does.
local function CastTimer(cb, unit, channel)
    local get = channel and UnitChannelDuration or UnitCastingDuration
    if not (get and cb.bar.SetTimerDuration) then return false end
    return (pcall(function()
        local timer = get(unit)
        local dirs = Enum.StatusBarTimerDirection
        local dir = channel and dirs.RemainingTime or dirs.ElapsedTime -- a channel runs empty
        cb.bar:SetTimerDuration(timer, nil, dir)
        cb.shield:SetTimerDuration(timer, nil, dir)
    end))
end

function PS.UpdateCast(s)
    local cb = s.castBox
    if not Cfg().cast.enabled or not s.unit then cb:Hide(); cb:SetScript("OnUpdate", nil); return end
    local unit = s.unit
    local channel = false
    local ok, name, _, tex, startMS, endMS, _, _, notInt = pcall(UnitCastingInfo, unit)
    local casting = ok and (C.IsSecret(name) or name ~= nil)
    if not casting then
        local _
        ok, name, _, tex, startMS, endMS, _, notInt = pcall(UnitChannelInfo, unit)
        casting = ok and (C.IsSecret(name) or name ~= nil)
        channel = true
    end
    if not casting then cb:Hide(); cb:SetScript("OnUpdate", nil); return end
    if not pcall(cb.text.SetText, cb.text, name) then cb.text:SetText("") end
    if not pcall(cb.icon.SetTexture, cb.icon, tex) then cb.icon:SetTexture(136243) end
    -- grey over the colour when it can't be interrupted; the client decides when that's hidden
    if C.IsSecret(notInt) then
        if not (cb.shield.SetAlphaFromBoolean and pcall(cb.shield.SetAlphaFromBoolean, cb.shield, notInt, 1, 0)) then
            cb.shield:SetAlpha(0)
        end
    else
        cb.shield:SetAlpha(notInt and 1 or 0)
    end
    if CastTimer(cb, unit, channel) then
        cb:SetScript("OnUpdate", nil) -- a stop event hides it
        cb:Show()
        return
    end
    cb.channel = channel
    startMS, endMS = Plain(startMS), Plain(endMS)
    if type(startMS) == "number" and type(endMS) == "number" and endMS > startMS then
        cb.startMS, cb.endMS, cb.src = startMS, endMS, nil
        cb.bar:SetMinMaxValues(0, endMS - startMS); cb.shield:SetMinMaxValues(0, endMS - startMS)
    else
        cb.startMS, cb.endMS = nil, nil
        cb.src = BlizzCastBar(s.plate)
        if not cb.src then
            cb.bar:SetMinMaxValues(0, 1); cb.bar:SetValue(1)
            cb.shield:SetMinMaxValues(0, 1); cb.shield:SetValue(1)
        end
    end
    cb:Show()
    cb:SetScript("OnUpdate", CastOnUpdate)
    CastOnUpdate(cb)
end

---------------------------------------------------------------------------
-- Blizzard's plate: made invisible while ours is drawn (alpha 0; it keeps working underneath)
---------------------------------------------------------------------------

local hiddenUF = setmetatable({}, { __mode = "k" })
local hookedUF = setmetatable({}, { __mode = "k" })
local settingUF = false

local function HideBlizz(plate, hide)
    local uf = plate and plate.UnitFrame
    if type(uf) ~= "table" or not uf.SetAlpha or (uf.IsForbidden and uf:IsForbidden()) then return end
    if hide and not hookedUF[uf] then
        hookedUF[uf] = true
        -- the game may set its alpha again (fading, selection): keep it at 0 while ours is drawn
        pcall(hooksecurefunc, uf, "SetAlpha", function(self)
            if hiddenUF[self] and not settingUF then
                settingUF = true
                pcall(self.SetAlpha, self, 0)
                settingUF = false
            end
        end)
    end
    if not hide and not hiddenUF[uf] then return end
    hiddenUF[uf] = hide or nil
    settingUF = true
    pcall(uf.SetAlpha, uf, hide and 0 or 1)
    settingUF = false
end

---------------------------------------------------------------------------
-- Plates (called from Nameplates.lua)
---------------------------------------------------------------------------

function PS.UpdateAll(s)
    PS.UpdateTarget(s)
    PS.Layout(s)
    PS.UpdateColor(s)
    PS.UpdateName(s)
    PS.UpdateLevel(s)
    PS.UpdateHealth(s)
    PS.UpdateRaid(s)
    PS.UpdateCast(s)
end

-- Draw our look on a plate (or take it off). Returns whether it's drawn.
function PS.Attach(plate, d, unit)
    local want = PS.Active() and C.Ask(UnitIsUnit, unit, "player") ~= true
    if not want then
        if d.style then d.style:Hide(); d.style.castBox:SetScript("OnUpdate", nil) end
        HideBlizz(plate, false)
        d.styled = false
        return false
    end
    local s = d.style
    if not s then
        s = PS.New(plate)
        s:SetFrameLevel(plate:GetFrameLevel() + 1)
        d.style = s
    end
    if s.unit ~= unit then s.knownLevel = nil end -- another unit (PS.Detach clears s.unit), another level
    s.unit, s.plate = unit, plate
    local isPlayer = C.Ask(UnitIsPlayer, unit)
    local canAttack = C.Ask(UnitCanAttack, "player", unit)
    s.kind = nil
    if canAttack == false and isPlayer == false and Cfg().friendlyNpc.enabled then
        s.kind = "friendlyNpc"
    elseif canAttack == false and isPlayer == true and Cfg().friendlyPlayer.enabled
        and C.Ask(UnitIsFriend, "player", unit) ~= false then
        -- the other faction can't be attacked while neither side is flagged, but isn't friendly
        s.kind = "friendlyPlayer"
    end
    s.sampleClass = nil
    s.titleText = s.kind and PS.NpcTitle(unit) or nil
    s:ClearAllPoints()
    s:SetPoint("CENTER", plate, "CENTER", 0, Cfg().offsetY or 0)
    HideBlizz(plate, true)
    s:Show()
    d.styled = true
    local ok, err = pcall(PS.UpdateAll, s)
    if not ok then Report("nameplate look", err) end
    return true
end

function PS.Detach(d)
    local s = d.style
    if not s then return end
    s.unit, s.isTarget, s.isFocus, s.isHover = nil, false, false, false
    s:Hide()
    s.castBox:Hide()
    s.castBox:SetScript("OnUpdate", nil)
end

-- The frame other parts hang on: our health bar box while it's drawn, else nil.
function PS.Box(d)
    if d and d.styled and d.style and d.style:IsShown() then return d.style end
    return nil
end

-- Room taken above the bar by the name (for placing the extras above it).
function PS.NameSpace(d)
    local s = d and d.style
    if s and s.kind == "friendlyNpc" then
        local f = Cfg().friendlyNpc
        return f.size + 3 + ((f.title and s.titleText) and (f.titleSize + 1) or 0)
    end
    if s and s.kind == "friendlyPlayer" then
        local f = Cfg().friendlyPlayer
        local room = f.size + 3
        if f.info == "above" then
            if d.title and d.title:IsShown() then room = room + f.infoSize + 1 end
            if d.guild and d.guild:IsShown() then room = room + f.infoSize + 1 end
        end
        return room
    end
    local n = Cfg().name
    if not n.enabled then return 0 end
    return n.size + math.max(0, n.y) + 2
end

---------------------------------------------------------------------------
-- Mouseover border (the game has no event for the mouse leaving a plate, so it's checked while one is lit)
---------------------------------------------------------------------------

local hoverDriver = CreateFrame("Frame")
hoverDriver:Hide()
local lit
local hoverAcc = 0

local function SetHover(s, on)
    if not s or s.isHover == on then return end
    s.isHover = on
    PS.Highlight(s)
end

hoverDriver:SetScript("OnUpdate", function(self, elapsed)
    hoverAcc = hoverAcc + elapsed
    if hoverAcc < 0.1 then return end
    hoverAcc = 0
    if not lit or not lit.unit or C.Ask(UnitIsUnit, lit.unit, "mouseover") ~= true then
        SetHover(lit, false)
        lit = nil
        self:Hide()
    end
end)

function PS.OnMouseover(plates)
    if not Cfg().target.hover then return end
    local now
    for _, d in pairs(plates) do
        if d.styled and d.style and d.unit and C.Ask(UnitIsUnit, d.unit, "mouseover") == true then now = d.style end
    end
    if lit and lit ~= now then SetHover(lit, false) end
    lit = now
    if now then
        SetHover(now, true)
        hoverDriver:Show()
    end
end

---------------------------------------------------------------------------
-- Sample plates for the editor (same code, made-up values)
---------------------------------------------------------------------------

-- The title and <guild> lines of a sample player, drawn like Nameplates.lua draws them on real plates.
local function FillSampleInfo(s, data)
    if not s.sampleTitle then
        s.sampleTitle = s.text:CreateFontString(nil, "OVERLAY")
        s.sampleGuild = s.text:CreateFontString(nil, "OVERLAY")
    end
    local title, guild = s.sampleTitle, s.sampleGuild
    local enemy = s.kind ~= "friendlyPlayer"
    local p = enemy and ns.db.nameplates.players or Cfg().friendlyPlayer
    local size = enemy and p.size or p.infoSize
    local font = Font(Cfg())
    title:SetFont(font, size, "OUTLINE")
    title:SetTextColor(1, 0.82, 0)
    title:SetText(data.title or "")
    title:SetShown((p.title and data.title and not PS.TitleInName(s)) and true or false)
    guild:SetFont(font, size, "OUTLINE")
    guild:SetTextColor(0.55, 0.95, 0.55)
    guild:SetText(data.guild and ("<" .. data.guild .. ">") or "")
    guild:SetShown((p.guild and data.guild) and true or false)
    s.infoTitle, s.infoGuild, s.infoY = title, guild, -2
    if enemy then
        -- the friendly-player look is off: under the plate, as on everyone else's
        title:ClearAllPoints()
        title:SetPoint("TOP", s, "BOTTOM", 0, -2)
        guild:ClearAllPoints()
        if title:IsShown() then guild:SetPoint("TOP", title, "BOTTOM", 0, -1) else guild:SetPoint("TOP", s, "BOTTOM", 0, -2) end
    end
end

function PS.FillSample(s, data)
    local cfg = Cfg()
    s.unit, s.plate = nil, nil
    s.isTarget, s.isHover = data.target and true or false, data.hover and true or false
    s.isFocus = data.focus and ns.Nameplates and ns.Nameplates.FocusOn() or false
    s.kind = nil
    if data.friendlyNpc and cfg.friendlyNpc.enabled then s.kind = "friendlyNpc"
    elseif data.friendlyPlayer and cfg.friendlyPlayer.enabled then s.kind = "friendlyPlayer" end
    s.titleText = s.kind == "friendlyNpc" and data.title or nil
    s.sampleClass = data.class
    if data.friendlyPlayer then FillSampleInfo(s, data) end
    PS.Layout(s)
    s:SetScale(1) -- the editor scales the whole sample
    local c = cfg[data.reaction] or cfg.hostile
    local r, g, b = c.r, c.g, c.b
    if s.kind == "friendlyPlayer" and cfg.friendlyPlayer.barColor == "class" then
        local cr, cg, cb = ClassColor(s)
        if cr then r, g, b = cr, cg, cb end
    end
    s.health:SetStatusBarColor(r, g, b, 1)
    s.barR, s.barG, s.barB = r, g, b
    PS.UpdateNameColor(s)
    local name = data.name
    if data.surname and cfg.name.names ~= "first" then name = name .. " " .. data.surname end
    if data.title and PS.TitleInName(s) then name = WithTitle(name, data.title, "") end
    s.name:SetText(name)
    s.health:SetMinMaxValues(0, 100)
    s.health:SetValue(data.pct)
    -- levels around your own, so the samples show the different colours
    local player = PlayerLevel()
    local level = player and data.levelOffset and math.max(1, player + data.levelOffset) or data.level
    s.level:SetText(tostring(level))
    if cfg.level.color == "difficulty" then
        s.level:SetTextColor(DifficultyColor(level))
    else
        s.level:SetTextColor(0.95, 0.95, 0.95)
    end
    local mode = cfg.hp.mode
    s.hp:SetTextColor(0.95, 0.95, 0.95)
    if mode == "percent" then s.hp:SetText(data.pct .. "%")
    elseif mode == "value" then s.hp:SetText(tostring(math.floor(data.max * data.pct / 100)))
    else s.hp:SetText("") end
    if data.raid and cfg.raid.enabled and SetRaidTargetIconTexture then
        SetRaidTargetIconTexture(s.raid, data.raid); s.raid:Show()
    else
        s.raid:Hide()
    end
    local cb = s.castBox
    cb:SetScript("OnUpdate", nil)
    if data.cast and cfg.cast.enabled then
        cb.text:SetText(data.cast.name)
        cb.icon:SetTexture(data.cast.icon)
        cb.bar:SetMinMaxValues(0, 1); cb.bar:SetValue(data.cast.progress)
        cb.shield:SetMinMaxValues(0, 1); cb.shield:SetValue(data.cast.progress)
        cb.shield:SetAlpha(data.cast.locked and 1 or 0)
        cb:Show()
    else
        cb:Hide()
    end
end
