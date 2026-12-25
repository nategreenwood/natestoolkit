-- Nate's Toolkit nameplates: class tracking on enemy nameplates, plus totem timers.
--
--   * Your debuffs on each enemy plate: a native aura container per plate (filter HARMFUL|PLAYER, optionally
--     only your class's key debuffs), so they show with timers in combat while aura data is hidden.
--   * Buffs on friendly plates (players and NPCs): all of them or only yours, in the same kind of container.
--   * Execute marker: a red skull beside plates in execute range. Health is hidden, so the client evaluates
--     a curve against it and the result goes straight into SetAlpha.
--   * Interrupt marker: beside plates that are casting something you can interrupt. Whether a cast can be
--     interrupted may be hidden too; SetAlphaFromBoolean lets the client decide visibility.
--   * Combo points under your target's plate (rogues, druids).
--   * Your focus: its plate gets what your target's gets (everything but the totem bar, which there is one of).
--   * Totem timers: your four totems with countdowns, in a movable bar or above your target's plate.
--     Right-click a totem in the movable bar to cancel it (secure "destroytotem" buttons).
--   * SipCheck (a separate addon): its Drink / OK mana advice under your target's plate, out of combat. Its
--     settings live in SipCheck's own options; NP only owns whether the plate line is used.
-- The plates' own look (bar, name, level, cast bar) is PlateStyle.lua; with it drawn, everything here hangs on
-- its bar. While another nameplate addon draws the plates, everything hangs on Blizzard's nameplate frame with
-- adjustable offsets.

local _, ns = ...
local C = ns.C

local NP = {}
ns.Nameplates = NP

NP.DEFAULTS = {
    enabled = true, -- the old master switch: no longer in the options (2.4), always true; the SipCheck line reads it
    offsetX = 0, offsetY = 4,
    debuffs = { enabled = true, mode = "mine", size = 20, max = 6 },
    buffs = { enabled = true, targetOnly = true, size = 22, max = 4 }, -- dispellable buffs (Purge, Dispel Magic, ...)
    -- buffs on friendly plates (players and NPCs): "all" of them, or only the ones you cast ("mine")
    friendBuffs = { enabled = true, mode = "all", size = 18, max = 6 },
    badges = { size = 18 },
    execute = { enabled = true },
    interrupt = { enabled = true },
    combo = { enabled = true },
    focus = { enabled = true }, -- your focus's plate gets everything your target's does
    players = { title = true, guild = true, size = 9 }, -- title and <guild> under player plates
    targettarget = { enabled = true, targetOnly = true, size = 10 }, -- "» who they're targeting" under enemy plates
    -- SipCheck's advice under the target's plate. mode (set on first use, from the old on/off): "plate", "box"
    -- (SipCheck's own box) or "hide" (nowhere). How it reads (icon or word, the details) is set in SipCheck.
    sipcheck = { enabled = true, size = 10, iconSize = 16, offsetX = 0, offsetY = 0 },
    totems = { enabled = true, where = "frame", size = 28, click = true, timer = true },
}

local plates = {}      -- unit token -> decor
local function Cfg() return ns.db.nameplates end
local function Report(where, err) if ns.Report then ns.Report(where, err) end end

function NP.FocusOn()
    local f = ns.db and Cfg() and Cfg().focus
    return f and f.enabled and true or false
end

-- Whether a unit is your focus, while focus plates are on.
function NP.IsFocus(unit) return NP.FocusOn() and C.Ask(UnitIsUnit, unit, "focus") == true end

local function SetMarks(d)
    d.isTarget = C.Ask(UnitIsUnit, d.unit, "target") == true
    d.isFocus = NP.IsFocus(d.unit)
end

-- The focus's plate and our part of it; nil when it has none on screen or is your target too (that plate already
-- has everything).
function NP.FocusPlate()
    for _, d in pairs(plates) do
        if d.isFocus and not d.isTarget and d.unit and d:IsShown() then return d.plate, d end
    end
end

local function KnowsAny(names)
    for _, name in ipairs(names or {}) do
        if C.SpellIdByName(name) then return true end
    end
    return false
end

local function PlayerClass()
    local _, class = UnitClass("player")
    return class
end

---------------------------------------------------------------------------
-- Debuff container per plate
---------------------------------------------------------------------------

local function DebuffIds()
    local set, any = {}, false
    for _, name in ipairs(ns.PLATE_DEBUFFS[PlayerClass()] or {}) do
        local id = C.SpellIdByName(name)
        if type(id) == "number" then set[id] = true; any = true end
    end
    return set, any
end

-- The nameplate font (Nameplate Editor > Font), for everything drawn around a plate.
local function FontKey() return Cfg().style and Cfg().style.font or "default" end
local function PlateFont()
    return ns.FontFile(FontKey()) or STANDARD_TEXT_FONT or (GameFontNormalSmall:GetFont())
end

local function DebuffInit(size, edge)
    return function(btn)
        pcall(function()
            if btn.ntkDone then return end
            btn:SetSize(size, size)
            if btn.SetMouseClickEnabled then pcall(btn.SetMouseClickEnabled, btn, false) end
            if btn.SetMouseMotionEnabled then pcall(btn.SetMouseMotionEnabled, btn, false) end
            local bg = btn:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints(btn)
            if edge then bg:SetColorTexture(edge[1], edge[2], edge[3], 1) else bg:SetColorTexture(0, 0, 0, 1) end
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
                ns.RefontCooldown(cd, ns.FontFile(FontKey()))
                btn:SetDurationCooldown(cd)
            end
            if btn.SetApplicationCount then
                local count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
                ns.Refont(count, ns.FontFile(FontKey()))
                count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 1, 0)
                pcall(btn.SetApplicationCount, btn, count, {})
            end
            btn.ntkDone = true
        end)
    end
end

local function DebuffSignature()
    local s = Cfg().debuffs
    local ids = {}
    if s.mode == "class" then
        for id in pairs((DebuffIds())) do ids[#ids + 1] = id end
        table.sort(ids)
    end
    return table.concat({ s.mode, s.size, s.max, FontKey(), table.concat(ids, ",") }, ":")
end

local function BuildDebuffs(d)
    local s = Cfg().debuffs
    local sig = DebuffSignature()
    if d.debuffs and d.debuffSig == sig then return true end
    if d.debuffs then pcall(d.debuffs.SetEnabled, d.debuffs, false); pcall(d.debuffs.Hide, d.debuffs); d.debuffs = nil end
    if not (ns.Auras and ns.Auras.Probe() == true) then return false end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, d, "CustomAuraContainerTemplate")
    if not ok or type(c) ~= "table" then return false end
    local candidate
    if s.mode == "class" then
        local set, any = DebuffIds()
        if any then candidate = { includeSpellIDs = set } end
    end
    local built, err = pcall(function()
        c:Hide()
        c:SetPoint("BOTTOMLEFT", d, "TOPLEFT", 0, 2)
        c:SetSize(s.size, s.size)
        if c.SetMouseClickEnabled then pcall(c.SetMouseClickEnabled, c, false) end
        if c.SetMouseMotionEnabled then pcall(c.SetMouseMotionEnabled, c, false) end
        if c.SetFlowLayoutAnchorPoint then pcall(c.SetFlowLayoutAnchorPoint, c, "BOTTOMLEFT") end
        if c.SetFlowLayoutGrowthDirection and AnchorUtil and AnchorUtil.FlowDirection then
            pcall(c.SetFlowLayoutGrowthDirection, c, AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Up)
        end
        c:SetUnit(d.unit or "target")
        c:AddAuraGroup("ntkplate", "HARMFUL|PLAYER", {
            maxFrameCount = s.max,
            initializeFrame = DebuffInit(s.size),
            layout = { elementWidth = s.size, elementHeight = s.size, elementSpacing = 2, lineSpacing = 2,
                groupSpacing = 2, elementSpacingX = 2, elementSpacingY = 2, gapX = 0 },
            candidateFilters = candidate,
        })
        c:SetEnabled(true)
        c:Show()
    end)
    if not built then
        pcall(c.Hide, c)
        Report("nameplate debuffs", err)
        return false
    end
    d.debuffs, d.debuffSig = c, sig
    return true
end

-- Dispellable buffs: the client's own "dispellable" aura filter (evaluated by the game, so it keeps working
-- when aura data is hidden). Older clients without that filter fall back to "stealable" buffs.
local DISPELLABLE = AuraUtil and AuraUtil.AuraFilters and AuraUtil.AuraFilters.Dispellable
local BUFF_EDGE = { 0.25, 0.65, 1 } -- a blue edge, like the game's magic color

local function BuffSignature()
    local s = Cfg().buffs
    return table.concat({ s.size, s.max, FontKey(), tostring(DISPELLABLE) }, ":")
end

local function BuildBuffs(d)
    local s = Cfg().buffs
    local sig = BuffSignature()
    if d.buffs and d.buffSig == sig then return true end
    if d.buffs then pcall(d.buffs.SetEnabled, d.buffs, false); pcall(d.buffs.Hide, d.buffs); d.buffs = nil end
    if not (ns.Auras and ns.Auras.Probe() == true) then return false end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, d, "CustomAuraContainerTemplate")
    if not ok or type(c) ~= "table" then return false end
    local filter = "HELPFUL|INCLUDE_NAME_PLATE_ONLY" .. (DISPELLABLE and ("|" .. DISPELLABLE) or "")
    local built, err = pcall(function()
        c:Hide()
        c:SetPoint("BOTTOMRIGHT", d, "TOPRIGHT", 0, 2)
        c:SetSize(s.size, s.size)
        if c.SetMouseClickEnabled then pcall(c.SetMouseClickEnabled, c, false) end
        if c.SetMouseMotionEnabled then pcall(c.SetMouseMotionEnabled, c, false) end
        if c.SetFlowLayoutAnchorPoint then pcall(c.SetFlowLayoutAnchorPoint, c, "BOTTOMRIGHT") end
        if c.SetFlowLayoutGrowthDirection and AnchorUtil and AnchorUtil.FlowDirection then
            pcall(c.SetFlowLayoutGrowthDirection, c, AnchorUtil.FlowDirection.Left, AnchorUtil.FlowDirection.Up)
        end
        c:SetUnit(d.unit or "target")
        c:AddAuraGroup("ntkplatebuffs", filter, {
            maxFrameCount = s.max,
            initializeFrame = DebuffInit(s.size, BUFF_EDGE),
            layout = { elementWidth = s.size, elementHeight = s.size, elementSpacing = 2, lineSpacing = 2,
                groupSpacing = 2, elementSpacingX = 2, elementSpacingY = 2, gapX = 0 },
            candidateFilters = (not DISPELLABLE) and { isStealable = true } or nil,
        })
        c:SetEnabled(true)
        c:Show()
    end)
    if not built then
        pcall(c.Hide, c)
        Report("nameplate buffs", err)
        return false
    end
    d.buffs, d.buffSig = c, sig
    return true
end

-- Buffs on friendly plates: every buff, or only yours, above the left end of the plate (above the name on a
-- friendly NPC's simpler plate). A native container too, so timers keep running in combat.
local function FriendBuffSignature()
    local s = Cfg().friendBuffs
    return table.concat({ s.mode, s.size, s.max, FontKey() }, ":")
end

local function BuildFriendBuffs(d)
    local s = Cfg().friendBuffs
    local sig = FriendBuffSignature()
    if d.fbuffs and d.fbuffSig == sig then return true end
    if d.fbuffs then pcall(d.fbuffs.SetEnabled, d.fbuffs, false); pcall(d.fbuffs.Hide, d.fbuffs); d.fbuffs = nil end
    if not (ns.Auras and ns.Auras.Probe() == true) then return false end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, d, "CustomAuraContainerTemplate")
    if not ok or type(c) ~= "table" then return false end
    local filter = s.mode == "mine" and "HELPFUL|PLAYER" or "HELPFUL"
    local built, err = pcall(function()
        c:Hide()
        c:SetPoint("BOTTOMLEFT", d, "TOPLEFT", 0, 2)
        c:SetSize(s.size, s.size)
        if c.SetMouseClickEnabled then pcall(c.SetMouseClickEnabled, c, false) end
        if c.SetMouseMotionEnabled then pcall(c.SetMouseMotionEnabled, c, false) end
        if c.SetFlowLayoutAnchorPoint then pcall(c.SetFlowLayoutAnchorPoint, c, "BOTTOMLEFT") end
        if c.SetFlowLayoutGrowthDirection and AnchorUtil and AnchorUtil.FlowDirection then
            pcall(c.SetFlowLayoutGrowthDirection, c, AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Up)
        end
        c:SetUnit(d.unit or "target")
        c:AddAuraGroup("ntkplatefriendbuffs", filter, {
            maxFrameCount = s.max,
            initializeFrame = DebuffInit(s.size),
            layout = { elementWidth = s.size, elementHeight = s.size, elementSpacing = 2, lineSpacing = 2,
                groupSpacing = 2, elementSpacingX = 2, elementSpacingY = 2, gapX = 0 },
        })
        c:SetEnabled(true)
        c:Show()
    end)
    if not built then
        pcall(c.Hide, c)
        Report("nameplate friendly buffs", err)
        return false
    end
    d.fbuffs, d.fbuffSig = c, sig
    return true
end

---------------------------------------------------------------------------
-- Decor per Blizzard nameplate frame (plates are pooled, so decor is reused)
---------------------------------------------------------------------------

local function Pulse(region, from, to)
    pcall(function()
        local ag = region:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(from); a:SetToAlpha(to); a:SetDuration(0.45)
        ag:Play()
    end)
end

local function NewDecor(plate)
    local d = CreateFrame("Frame", nil, plate)
    d:SetSize(1, 1)

    -- execute marker
    d.execute = CreateFrame("Frame", nil, d)
    d.execute.tex = d.execute:CreateTexture(nil, "OVERLAY")
    d.execute.tex:SetAllPoints()
    d.execute.tex:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
    d.execute.tex:SetVertexColor(1, 0.25, 0.2)
    Pulse(d.execute.tex, 1, 0.55)
    d.execute:Hide()

    -- interrupt marker: the cast's icon with a pulsing gold edge
    d.interrupt = CreateFrame("Frame", nil, d)
    d.interrupt.icon = d.interrupt:CreateTexture(nil, "ARTWORK")
    d.interrupt.icon:SetAllPoints()
    d.interrupt.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    d.interrupt.glow = d.interrupt:CreateTexture(nil, "OVERLAY")
    d.interrupt.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    d.interrupt.glow:SetBlendMode("ADD")
    d.interrupt.glow:SetVertexColor(1, 0.85, 0.2)
    d.interrupt.glow:SetPoint("CENTER")
    Pulse(d.interrupt.glow, 1, 0.3)
    d.interrupt:Hide()

    -- combo points
    d.combo = CreateFrame("Frame", nil, d)
    d.combo.pips = {}
    for i = 1, 5 do
        local p = d.combo:CreateTexture(nil, "OVERLAY")
        p:SetTexture("Interface\\Buttons\\WHITE8X8")
        d.combo.pips[i] = p
    end
    d.combo:Hide()

    -- a player's title and guild, under the plate
    d.title = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    d.title:SetWordWrap(false)
    d.title:Hide()
    d.guild = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    d.guild:SetWordWrap(false)
    d.guild:Hide()
    -- who this enemy is targeting, under everything else
    d.tt = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    d.tt:SetWordWrap(false)
    d.tt:Hide()
    -- SipCheck's mana advice, under the target's plate
    d.sip = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    d.sip:SetWordWrap(false)
    d.sip:Hide()
    -- "Drink" and "OK" in the same spot, left of the cost: on WoW Forever the game decides which one is visible
    d.sipDrink = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    d.sipDrink:SetPoint("RIGHT", d.sip, "LEFT", -4, 0)
    d.sipDrink:Hide()
    d.sipOK = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    d.sipOK:SetPoint("RIGHT", d.sip, "LEFT", -4, 0)
    d.sipOK:Hide()
    -- or as icons, in the same spot: the game picks between the Drink and OK icons the same way; sipIcon is a
    -- fixed one (the ? while learning, or a verdict SipCheck could decide itself on other clients)
    for _, k in ipairs({ "sipDrinkIcon", "sipOKIcon", "sipIcon" }) do
        local t = d:CreateTexture(nil, "OVERLAY")
        t:SetPoint("RIGHT", d.sip, "LEFT", -4, 0)
        t:Hide()
        d[k] = t
    end
    return d
end

local function LayoutDecor(d, plate)
    local cfg = Cfg()
    local bs = cfg.badges.size
    d:ClearAllPoints()
    local box = ns.PlateStyle and ns.PlateStyle.Box(d)
    if box then
        -- our own look: the decor box is its health bar plus the name above it
        d:SetPoint("TOPLEFT", box, "TOPLEFT", 0, ns.PlateStyle.NameSpace(d))
        d:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
    else
        -- the decor box covers the plate, shifted by the user's offset; everything is placed around it
        d:SetPoint("TOPLEFT", plate, "TOPLEFT", cfg.offsetX, cfg.offsetY)
        d:SetPoint("BOTTOMRIGHT", plate, "BOTTOMRIGHT", cfg.offsetX, cfg.offsetY)
    end
    d.execute:ClearAllPoints()
    d.execute:SetPoint("LEFT", d, "RIGHT", 2, 0)
    d.execute:SetSize(bs, bs)
    d.interrupt:ClearAllPoints()
    d.interrupt:SetPoint("LEFT", d.execute, "RIGHT", 3, 0)
    d.interrupt:SetSize(bs, bs)
    d.interrupt.glow:SetSize(bs * 1.8, bs * 1.8)
    d.combo:ClearAllPoints()
    d.combo:SetPoint("TOP", d, "BOTTOM", 0, -2)
    d.combo:SetSize(5 * 10 + 4 * 3, 5)
    for i, p in ipairs(d.combo.pips) do
        p:ClearAllPoints()
        p:SetSize(10, 5)
        p:SetPoint("LEFT", d.combo, "LEFT", (i - 1) * 13, 0)
    end
    if d.debuffs then
        d.debuffs:ClearAllPoints()
        d.debuffs:SetPoint("BOTTOMLEFT", d, "TOPLEFT", 0, 2)
    end
    if d.buffs then
        d.buffs:ClearAllPoints()
        d.buffs:SetPoint("BOTTOMRIGHT", d, "TOPRIGHT", 0, 2)
    end
    if d.fbuffs then
        d.fbuffs:ClearAllPoints()
        d.fbuffs:SetPoint("BOTTOMLEFT", d, "TOPLEFT", 0, 2)
    end
end

---------------------------------------------------------------------------
-- Per-plate updates
---------------------------------------------------------------------------

local function Hostile(unit)
    return C.Ask(UnitCanAttack, "player", unit) == true
end

local function UpdateExecute(d)
    local s = Cfg().execute
    if not (s.enabled and d.hostile and NP.hasExecute) then d.execute:Hide() return end
    local curveOk = false
    if C_CurveUtil and C_CurveUtil.CreateCurve and UnitHealthPercent then
        -- reuse the compat helper's curve logic for this unit
        curveOk = pcall(function()
            if not NP.execCurve or NP.execCurvePct ~= ns.db.general.executePct then
                local c = C_CurveUtil.CreateCurve()
                if c.SetType and Enum and Enum.LuaCurveType then c:SetType(Enum.LuaCurveType.Linear) end
                local edge = ns.db.general.executePct / 100
                c:AddPoint(0, 1); c:AddPoint(edge, 1); c:AddPoint(math.min(1, edge + 0.003), 0)
                if edge + 0.003 < 1 then c:AddPoint(1, 0) end
                NP.execCurve, NP.execCurvePct = c, ns.db.general.executePct
            end
            d.execute:SetAlpha(UnitHealthPercent(d.unit, false, NP.execCurve))
        end)
    end
    if not curveOk then
        local ok1, h = pcall(UnitHealth, d.unit)
        local ok2, m = pcall(UnitHealthMax, d.unit)
        if ok1 and ok2 and not C.IsSecret(h) and not C.IsSecret(m) and type(m) == "number" and m > 0 then
            d.execute:SetAlpha((h / m * 100 <= ns.db.general.executePct) and 1 or 0)
        else
            d.execute:Hide()
            return
        end
    end
    d.execute:Show()
end

local function UpdateInterrupt(d)
    local s = Cfg().interrupt
    if not (s.enabled and d.hostile and NP.hasInterrupt) then d.interrupt:Hide() return end
    local ok, name, _, tex, _, _, _, _, notInterruptible = pcall(UnitCastingInfo, d.unit)
    local casting = ok and (C.IsSecret(name) or name ~= nil)
    if not casting then
        local _
        ok, name, _, tex, _, _, _, notInterruptible = pcall(UnitChannelInfo, d.unit)
        casting = ok and (C.IsSecret(name) or name ~= nil)
    end
    if not casting then d.interrupt:Hide() return end
    pcall(d.interrupt.icon.SetTexture, d.interrupt.icon, tex)
    if C.IsSecret(notInterruptible) then
        -- the client decides: visible when it can be interrupted
        if d.interrupt.SetAlphaFromBoolean then
            pcall(d.interrupt.SetAlphaFromBoolean, d.interrupt, notInterruptible, 0, 1)
        else
            d.interrupt:SetAlpha(1)
        end
    else
        d.interrupt:SetAlpha(notInterruptible and 0 or 1)
    end
    d.interrupt:Show()
end

local function UpdateCombo(d)
    local s = Cfg().combo
    local class = PlayerClass()
    if not (s.enabled and (d.isTarget or d.isFocus) and (class == "ROGUE" or class == "DRUID")) then d.combo:Hide() return end
    local n
    local ok, v = pcall(GetComboPoints, "player", d.isTarget and "target" or "focus")
    if ok and not C.IsSecret(v) then n = v end
    if type(n) ~= "number" or n == 0 then d.combo:Hide() return end
    for i, p in ipairs(d.combo.pips) do
        if i <= n then p:SetVertexColor(1, 0.85, 0.1, 1) else p:SetVertexColor(0.15, 0.15, 0.15, 0.8) end
    end
    d.combo:Show()
end

-- Title and guild under player plates (below the combo pips when they show).
local function PlaceInfo(d)
    local y = d.combo:IsShown() and -9 or -2
    local PS = ns.PlateStyle
    local s = d.styled and d.style
    if s and s.kind == "friendlyPlayer" then
        -- a friendly player's lines may sit between the name and the bar; the plate's look places them
        s.infoTitle, s.infoGuild, s.infoY = d.title, d.guild, y
        PS.PlaceInfo(s)
        local box = PS.Box(d)
        if box then d:SetPoint("TOPLEFT", box, "TOPLEFT", 0, PS.NameSpace(d)) end
    else
        d.title:ClearAllPoints()
        d.title:SetPoint("TOP", d, "BOTTOM", 0, y)
        d.guild:ClearAllPoints()
        if d.title:IsShown() then
            d.guild:SetPoint("TOP", d.title, "BOTTOM", 0, -1)
        else
            d.guild:SetPoint("TOP", d, "BOTTOM", 0, y)
        end
    end
    -- SipCheck advice only shows on mobs, which have no title or guild. With a Drink / OK word in front, the cost
    -- text moves right by half the word's width so the whole line stays centred under the plate.
    d.sip:ClearAllPoints()
    -- the user can move the SipCheck line (Nameplates tab); the target-of-target line keeps its own place
    local sc = Cfg().sipcheck
    d.sip:SetPoint("TOP", d, "BOTTOM", (d.sipShift or 0) + (tonumber(sc.offsetX) or 0), y + (tonumber(sc.offsetY) or 0))
    -- target of target: under the lowest line that shows
    d.tt:ClearAllPoints()
    if d.guild:IsShown() then
        d.tt:SetPoint("TOP", d.guild, "BOTTOM", 0, -1)
    elseif d.title:IsShown() then
        d.tt:SetPoint("TOP", d.title, "BOTTOM", 0, -1)
    elseif d.sip:IsShown() and (tonumber(sc.offsetX) or 0) == 0 and (tonumber(sc.offsetY) or 0) == 0 then
        d.tt:SetPoint("TOP", d.sip, "BOTTOM", -(d.sipShift or 0), -1)
    else
        d.tt:SetPoint("TOP", d, "BOTTOM", 0, y)
    end
end

-- Where a name stands in the full name as words of its own (not the "Champ" in "Champion Champ").
local function FindName(full, name)
    local from = 1
    while true do
        local first, last = full:find(name, from, true)
        if not first then return nil end
        if (first == 1 or full:find("^[%s,]", first - 1)) and (last == #full or full:find("^[%s,]", last + 1)) then
            return first, last
        end
        from = first + 1
    end
end

-- The title part of a player's full name ("Sergeant Bob" -> "Sergeant", "Bob the Patient" -> "the Patient").
-- On WoW Forever UnitName's second value is the surname, and UnitPVPName includes it ("Kimi Todoke"): the surname
-- is part of the name the plate already shows, not a title, so it is taken out too.
-- Also returns its parts as they stand before and after the name ("", ", Champion of the Naaru").
local function TitleOf(unit)
    local okP, full = pcall(UnitPVPName, unit)
    local okN, name, extra = pcall(UnitName, unit)
    if not okP or not okN or C.IsSecret(full) or C.IsSecret(name) then return nil end
    if type(full) ~= "string" or type(name) ~= "string" or name == "" or full == name then return nil end
    if C.IsSecret(extra) then return nil end
    local first, last
    if type(extra) == "string" and extra ~= "" then first, last = FindName(full, name .. " " .. extra) end
    if not first then first, last = FindName(full, name) end
    if not first then return nil end
    local before = full:sub(1, first - 1):gsub("^%s+", ""):gsub("%s+$", "")
    local after = full:sub(last + 1):gsub("^%s+", ""):gsub("%s+$", "")
    local title = (before .. " " .. after):gsub("^[%s,]+", ""):gsub("[%s,]+$", ""):gsub("%s%s+", " ")
    if title == "" then return nil end
    return title, before, after
end
NP.TitleOf = TitleOf

local function UpdateInfo(d)
    local s = Cfg().players
    -- friendly players with their own look use its title, guild and text size
    if d.styled and d.style and d.style.kind == "friendlyPlayer" then
        local f = Cfg().style.friendlyPlayer
        -- with "name" the title is part of the name (PS.UpdateName), not a line of its own
        s = { title = f.title and f.titlePlace ~= "name", guild = f.guild, size = f.infoSize }
    end
    d.title:Hide(); d.guild:Hide()
    if not (s.title or s.guild) or C.Ask(UnitIsPlayer, d.unit) ~= true then PlaceInfo(d) return end
    local font = PlateFont()
    if s.title then
        local title = TitleOf(d.unit)
        if title then
            d.title:SetFont(font, s.size, "OUTLINE")
            d.title:SetTextColor(1, 0.82, 0)
            d.title:SetText(title)
            d.title:Show()
        end
    end
    if s.guild then
        local ok, guild = pcall(GetGuildInfo, d.unit)
        -- a hidden guild name can't be tested, only passed on: the client formats and shows it
        local text
        if ok and C.IsSecret(guild) then
            local okF, formatted = pcall(string.format, "<%s>", guild)
            if okF then text = formatted end
        elseif ok and type(guild) == "string" and guild ~= "" then
            text = "<" .. guild .. ">"
        end
        if text then
            d.guild:SetFont(font, s.size, "OUTLINE")
            d.guild:SetTextColor(0.55, 0.95, 0.55)
            if pcall(d.guild.SetText, d.guild, text) then d.guild:Show() end
        end
    end
    PlaceInfo(d)
end

-- "» Name" under an enemy's plate: who it is targeting. Red "» YOU" when it's you, class colours for players.
-- In combat the name may be hidden from addons: it can't be tested then, only handed to the client to show.
local function UpdateTargetTarget(d)
    local s = Cfg().targettarget
    d.tt:Hide()
    if s.enabled and d.hostile and (not s.targetOnly or d.isTarget or d.isFocus) then
        local tu = d.unit .. "target"
        if C.Ask(UnitExists, tu) ~= false then
            local text, r, g, b
            if C.Ask(UnitIsUnit, tu, "player") == true then
                text, r, g, b = "» YOU", 1, 0.25, 0.2
            else
                local okN, name = pcall(UnitName, tu)
                if okN and C.IsSecret(name) then
                    local okF, formatted = pcall(string.format, "» %s", name)
                    if okF then text = formatted end
                elseif okN and type(name) == "string" and name ~= "" then
                    text = "» " .. name
                end
                r, g, b = 0.9, 0.9, 0.9
                local okC, _, class = pcall(UnitClass, tu)
                if okC and C.Ask(UnitIsPlayer, tu) == true and not C.IsSecret(class) then
                    local color = type(class) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
                    if color then r, g, b = color.r, color.g, color.b end
                end
            end
            if text then
                d.tt:SetFont(PlateFont(), s.size, "OUTLINE")
                d.tt:SetTextColor(r, g, b)
                if pcall(d.tt.SetText, d.tt, text) then d.tt:Show() end
            end
        end
    end
    PlaceInfo(d)
end

local function UpdateDebuffs(d)
    local s = Cfg().debuffs
    local want = s.enabled and d.hostile
    if want then BuildDebuffs(d) end -- keeps the one it has unless the settings changed (a reused plate)
    if d.debuffs then
        pcall(d.debuffs.SetShown, d.debuffs, want)
        if want then
            pcall(d.debuffs.SetUnit, d.debuffs, d.unit)
            pcall(d.debuffs.UpdateAllAuras, d.debuffs)
        end
    end
end

local function UpdateBuffs(d)
    local s = Cfg().buffs
    local want = s.enabled and d.hostile and (not s.targetOnly or d.isTarget or d.isFocus) and true or false
    if want then BuildBuffs(d) end
    if d.buffs then
        pcall(d.buffs.SetShown, d.buffs, want)
        if want then
            pcall(d.buffs.SetUnit, d.buffs, d.unit)
            pcall(d.buffs.UpdateAllAuras, d.buffs)
        end
    end
end

local function UpdateFriendBuffs(d)
    local s = Cfg().friendBuffs
    -- not your own plate (the personal resource display), nor a unit the game won't say is friendly or hostile
    local want = s.enabled and not d.hostile and C.Ask(UnitIsUnit, d.unit, "player") ~= true and true or false
    if want then BuildFriendBuffs(d) end
    if d.fbuffs then
        pcall(d.fbuffs.SetShown, d.fbuffs, want)
        if want then
            pcall(d.fbuffs.SetUnit, d.fbuffs, d.unit)
            pcall(d.fbuffs.UpdateAllAuras, d.fbuffs)
        end
    end
end

local function UpdatePlate(d)
    if not d or not d.unit then return end
    d.hostile = Hostile(d.unit)
    SetMarks(d)
    UpdateDebuffs(d)
    UpdateBuffs(d)
    UpdateFriendBuffs(d)
    UpdateExecute(d)
    UpdateInterrupt(d)
    UpdateCombo(d)
    UpdateInfo(d)
    UpdateTargetTarget(d)
end

local function Attach(unit)
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or not plate then return end
    if plate.IsForbidden and plate:IsForbidden() then return end
    local d = plate.ntkDecor
    if not d then
        d = NewDecor(plate)
        plate.ntkDecor = d
    end
    d.unit, d.plate = unit, plate
    if ns.PlateStyle then ns.PlateStyle.Attach(plate, d, unit) end
    LayoutDecor(d, plate)
    d:Show()
    plates[unit] = d
    if C.Ask(UnitIsUnit, unit, "target") == true then NP.targetDecor = d end
    local okU, err = pcall(UpdatePlate, d)
    if not okU then Report("nameplate", err) end
end

local function Detach(unit)
    local d = plates[unit]
    if not d then return end
    plates[unit] = nil
    if NP.targetDecor == d then NP.targetDecor = nil end
    d.unit, d.isTarget, d.isFocus = nil, false, false
    if ns.PlateStyle then ns.PlateStyle.Detach(d) end
    d:Hide()
    d.execute:Hide(); d.interrupt:Hide(); d.combo:Hide(); d.title:Hide(); d.guild:Hide(); d.tt:Hide(); d.sip:Hide()
    d.sipDrink:Hide(); d.sipOK:Hide(); d.sipDrinkIcon:Hide(); d.sipOKIcon:Hide(); d.sipIcon:Hide()
    if d.debuffs then pcall(d.debuffs.Hide, d.debuffs) end
    if d.buffs then pcall(d.buffs.Hide, d.buffs) end
    if d.fbuffs then pcall(d.fbuffs.Hide, d.fbuffs) end
end

---------------------------------------------------------------------------
-- SipCheck (a separate addon, optional): it learns how much mana each mob costs you and works out "Drink" or "OK"
-- for your target out of combat (on WoW Forever the game itself makes that call, see ShowSipCheck). It hands that
-- advice to us through its public API; we show it under the target's plate. When we can't (no plate on screen for
-- the target, option off) we return false and SipCheck shows its own box instead.
-- One line, centred: [Drink|OK] ~300 mana (3 kills), or "Learning  no kills yet". The word is coloured, the cost
-- light grey, both outlined like the rest of the plate text.
---------------------------------------------------------------------------

local sipRegistered = false

local function TargetDecor()
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
    local d = ok and plate and plate.ntkDecor
    if d and d.unit and d:IsShown() and C.Ask(UnitIsUnit, d.unit, "target") == true then return d end
    return nil
end

local function Hex(v) return math.floor(math.max(0, math.min(1, tonumber(v) or 1)) * 255 + 0.5) end

local function Word(fs, text, color, font, size)
    fs:SetFont(font, size, "OUTLINE")
    fs:SetText(text)
    if type(color) == "table" then fs:SetTextColor(color[1], color[2], color[3]) end
end

-- advice: SipCheck's table ({ kind = "CHECK", title, text = "~420 mana (8 kills)", r, g, b, ... }) or nil to hide.
-- kind "CHECK" (WoW Forever hides your mana): SipCheck.ApplyVerdict lets the game show "Drink" or "OK";
-- other kinds carry their word in advice.title.
-- Where SipCheck's advice goes: "plate", "box" or "hide". Before 2.5 there was only on (plate) or off (box).
function NP.SipMode()
    local s = Cfg().sipcheck
    if s.mode ~= "plate" and s.mode ~= "box" and s.mode ~= "hide" then
        s.mode = s.enabled == false and "box" or "plate"
    end
    return s.mode
end

local function SipShown() return ns.db and Cfg().enabled and NP.SipMode() == "plate" end


local function HideSip(d)
    d.sip:Hide(); d.sipDrink:Hide(); d.sipOK:Hide(); d.sipDrinkIcon:Hide(); d.sipOKIcon:Hide(); d.sipIcon:Hide()
end

-- One line, centred under a plate: the Drink / OK mark (an icon or a word), then the details if they're on. Kind
-- "CHECK" (WoW Forever hides your mana): SipCheck.ApplyVerdict has the game pick which of the two marks shows.
-- Other kinds carry their verdict in advice.kind / advice.title.
local function DrawSip(d, advice)
    local s = Cfg().sipcheck
    local look, details = ns.SipStyle()
    local text = details and ns.SipDetails(advice) or ""
    local font, size = PlateFont(), s.size
    d.sip:SetFont(font, size, "OUTLINE")
    d.sip:SetTextColor(0.85, 0.85, 0.85)
    local game = advice.kind == "CHECK" and type(SipCheck.ApplyVerdict) == "function"
    local marks, w = {}, 0
    if look == "icon" then
        local isz = tonumber(s.iconSize) or 16
        if game then
            local icons = ns.SipIcons()
            ns.SipIcon(d.sipDrinkIcon, icons.DRINK, isz)
            ns.SipIcon(d.sipOKIcon, icons.OK, isz)
            if SipCheck.ApplyVerdict(advice, d.sipDrinkIcon, d.sipOKIcon) == true then
                marks, w = { d.sipDrinkIcon, d.sipOKIcon }, isz
            end
        else
            local path = ns.SipIconFor(advice)
            if path then
                ns.SipIcon(d.sipIcon, path, isz)
                d.sipIcon:SetAlpha(1)
                marks, w = { d.sipIcon }, isz
            end
        end
    elseif look == "word" then
        if game then
            local colors = type(SipCheck.COLORS) == "table" and SipCheck.COLORS or {}
            Word(d.sipDrink, "Drink", colors.DRINK, font, size)
            Word(d.sipOK, "OK", colors.OK, font, size)
            if SipCheck.ApplyVerdict(advice, d.sipDrink, d.sipOK) == true then
                marks = { d.sipDrink, d.sipOK }
                w = math.max(tonumber(d.sipDrink:GetStringWidth()) or 0, tonumber(d.sipOK:GetStringWidth()) or 0)
            end
        elseif (advice.title or "") ~= "" then
            local word = string.format("|cff%02x%02x%02x%s|r", Hex(advice.r), Hex(advice.g), Hex(advice.b),
                tostring(advice.title))
            text = text ~= "" and (word .. "  " .. text) or word
        end
    end
    if #marks == 0 and text == "" then
        text = ns.SipDetails(advice) -- no mark (None, or nothing to compare on this client): the details show
    end
    d.sip:SetText(text)
    d.sipShift = 0
    if #marks > 0 then
        -- the mark sits left of the text: shift the pair so it stays centred (a mark alone: centre the mark)
        d.sipShift = math.floor((text ~= "" and (w + 4) / 2 or w / 2 + 4) + 0.5)
    end
    d.sip:Show()
    for _, m in ipairs(marks) do m:Show() end
    PlaceInfo(d)
end

-- The target's advice, as SipCheck hands it over. Returns whether we took it (else SipCheck shows its own box).
local function ShowTargetSip(advice)
    for _, d in pairs(plates) do HideSip(d); PlaceInfo(d) end
    if not ns.db or not Cfg().enabled then return false end
    if NP.SipMode() == "hide" then return advice ~= nil end -- taken, and shown nowhere: SipCheck's box stays hidden
    if not (advice and SipShown()) then return false end
    local d = TargetDecor()
    if not d then return false end
    DrawSip(d, advice)
    return true
end

-- The same line under your focus's plate. SipCheck only hands over the target's advice, so the focus's is asked for
-- here (SipCheck.GetAdviceFor, 2.4 or later) whenever it may have changed, also on each mana tick.
local function ShowFocusSip(hideOnly)
    if not ns.db or not next(plates) then return end
    local target = TargetDecor()
    for _, d in pairs(plates) do
        if d ~= target and d.sip:IsShown() then HideSip(d); PlaceInfo(d) end
    end
    if hideOnly or not SipShown() or InCombatLockdown() then return end
    if type(SipCheck) ~= "table" or type(SipCheck.GetAdviceFor) ~= "function" then return end
    local _, d = NP.FocusPlate()
    local advice = d and SipCheck.GetAdviceFor("focus")
    if advice then DrawSip(d, advice) end
end

local function ShowSipCheck(advice)
    local taken = ShowTargetSip(advice)
    local ok, err = pcall(ShowFocusSip)
    if not ok then Report("SipCheck on your focus", err) end
    return taken
end

local function RegisterWithSipCheck(again)
    if sipRegistered and not again then return end
    if type(SipCheck) ~= "table" or type(SipCheck.RegisterDisplay) ~= "function" then return end
    ns.SipMoveOldLook() -- once: a text customised in 2.5 or 2.6 moves to SipCheck's options
    -- the third argument (ignored by SipCheck 2.0.0 and older) lets SipCheck's options say where its advice
    -- goes and link back to our Nameplates tab
    local hidden = ns.db and NP.SipMode() == "hide"
    local ok, done = pcall(SipCheck.RegisterDisplay, "Nate's Toolkit", ShowSipCheck, {
        where = hidden and "nowhere (hidden on Nate's Toolkit's Nameplates tab)" or "under your target's nameplate",
        shows = function() return (SipShown() or (ns.db and NP.SipMode() == "hide")) and true or false end,
        options = function() if ns.OpenOptions then ns.OpenOptions("nameplates") end end,
    })
    sipRegistered = ok and done == true
end

-- Ask SipCheck to hand its advice over again: the target or its plate changed, or our settings did.
function NP.RefreshSipCheck()
    if sipRegistered and not InCombatLockdown() then pcall(SipCheck.Refresh) end
end

-- Where the advice goes, its text or its word changed: tell SipCheck (its options say where it shows) and redraw.
function NP.SipSettingsChanged()
    if not ns.db then return end
    NP.SipMode()
    pcall(RegisterWithSipCheck, true)
    NP.RefreshSipCheck()
end

ns.On("PLAYER_LOGIN", function() pcall(RegisterWithSipCheck) end)
ns.On("ADDON_LOADED", function(_, name)
    if name == "SipCheck" then pcall(RegisterWithSipCheck) end
end)

---------------------------------------------------------------------------
-- Totem timers
---------------------------------------------------------------------------

local TOTEM_ORDER = { 2, 1, 3, 4 } -- earth, fire, water, air

local totemBar = CreateFrame("Frame", "NatesToolkitTotemBar", UIParent)
totemBar:SetSize(1, 1)
totemBar.slots = {}
for i = 1, 4 do
    local f = CreateFrame("Frame", nil, totemBar)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0, 0, 0, 0.8)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT", 1, -1)
    f.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    f.cd:SetAllPoints(f.icon)
    f.cd:SetReverse(true)
    f.cd:SetDrawEdge(false)
    if f.cd.SetHideCountdownNumbers then f.cd:SetHideCountdownNumbers(true) end -- we draw our own
    -- time left, on the icon above the cooldown swipe
    f.over = CreateFrame("Frame", nil, f)
    f.over:SetAllPoints()
    f.over:SetFrameLevel(f.cd:GetFrameLevel() + 2)
    f.time = f.over:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    f.time:SetPoint("CENTER", f, "CENTER", 0, 0)
    f:Hide()
    totemBar.slots[i] = f
end
totemBar:Hide()

local totemAnchor = ns.Visuals.MakeAnchor("totems", "Totem timers", 120, 28, "nameplates")

local function TotemsWanted()
    local s = Cfg().totems
    return s.enabled and PlayerClass() == "SHAMAN" and type(GetTotemInfo) == "function"
end

-- Right-click to cancel. Destroying a totem is protected, so it goes through secure buttons using the
-- client's "destroytotem" action. Secure buttons can't be shown, hidden or moved in combat, so they sit
-- in their own bar over the movable totem bar (whose totems keep fixed places), positioned against
-- UIParent rather than the anchor so dragging the anchor never touches them.
local clickBar = CreateFrame("Frame", "NatesToolkitTotemClicks", UIParent)
clickBar:SetSize(1, 1)
clickBar:SetFrameStrata("MEDIUM")
clickBar.buttons = {}
for i, slot in ipairs(TOTEM_ORDER) do
    local b = CreateFrame("Button", nil, clickBar, "SecureActionButtonTemplate")
    b:RegisterForClicks("RightButtonUp", "RightButtonDown")
    b:SetAttribute("type2", "destroytotem")
    b:SetAttribute("totem-slot", slot)
    b.place = i - 1
    b:SetScript("OnEnter", function(self)
        if not GameTooltip.SetTotem then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        local ok = pcall(GameTooltip.SetTotem, GameTooltip, slot)
        if ok and GameTooltip:NumLines() > 0 then
            GameTooltip:AddLine("Right-click to cancel", 0.6, 0.8, 1)
            GameTooltip:Show()
        else
            GameTooltip:Hide()
        end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    clickBar.buttons[i] = b
end
clickBar:Hide()

local function ClicksWanted()
    local s = Cfg().totems
    return TotemsWanted() and s.where == "frame" and s.click and ns.db.general.locked
end

-- Out of combat only. `all` shows every slot (done as combat starts, so a totem dropped mid-fight can
-- still be cancelled); otherwise only slots with a totem take the mouse.
local function PlaceClicks(all)
    if InCombatLockdown() then return end
    if not (ns.db and ClicksWanted()) then clickBar:Hide() return end
    local size = Cfg().totems.size
    local x, y = totemAnchor:GetCenter()
    if not x then clickBar:Hide() return end
    clickBar:ClearAllPoints()
    clickBar:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    clickBar:SetSize(4 * (size + 3) - 3, size)
    for _, b in ipairs(clickBar.buttons) do
        b:SetSize(size, size)
        b:ClearAllPoints()
        b:SetPoint("LEFT", clickBar, "LEFT", b.place * (size + 3), 0)
        local f = totemBar.slots[b:GetAttribute("totem-slot")]
        b:SetShown(all or f:IsShown())
    end
    clickBar:Show()
end
NP.PlaceClicks = PlaceClicks
totemAnchor:HookScript("OnDragStop", function() PlaceClicks() end)

function NP.UpdateTotems()
    if not ns.db then return end
    local s = Cfg().totems
    if not TotemsWanted() then totemBar:Hide() PlaceClicks() return end
    local size = s.size
    local parent, point, rel, relPoint, x, y
    if s.where == "plate" then
        local d = NP.targetDecor
        if not (d and d.unit) then
            -- target has no plate: fall back to the movable bar
            parent = totemAnchor
        else
            parent = d
        end
    else
        parent = totemAnchor
    end
    totemBar:ClearAllPoints()
    if parent == totemAnchor then
        totemBar:SetParent(UIParent)
        totemBar:SetPoint("CENTER", totemAnchor, "CENTER")
    else
        totemBar:SetParent(parent)
        local up = Cfg().debuffs.enabled and (Cfg().debuffs.size + 4) or 0
        if Cfg().buffs.enabled then up = math.max(up, Cfg().buffs.size + 4) end
        totemBar:SetPoint("BOTTOM", parent, "TOP", 0, 4 + up)
    end
    local shown = 0
    -- over the target's plate they use the plate's font, on their own bar the General one
    local font = ns.SharedFont(ns.Theme.Modern() and ns.Theme.FONT or GameFontNormal:GetFont())
    if parent ~= totemAnchor then font = ns.FontFile(FontKey()) or font end
    for _, slot in ipairs(TOTEM_ORDER) do
        local f = totemBar.slots[slot]
        local ok, have, name, start, duration, icon = pcall(GetTotemInfo, slot)
        f:SetSize(size, size)
        f.slot = slot
        f.time:SetFont(font, math.max(9, math.floor(size * 0.4)), "OUTLINE")
        f.time:SetShown(s.timer ~= false)
        -- The client keeps reporting a slot as "have totem" after the totem expires or is destroyed,
        -- with no name, icon or duration, so check those too (like Blizzard's own totem frame does).
        local present
        if not ok or (not C.IsSecret(have) and not have) then
            present = false
        elseif C.IsSecret(have) or C.IsSecret(name) or C.IsSecret(duration) or C.IsSecret(icon) then
            present = "hidden" -- can't check: draw the icon only, so an empty slot shows nothing
        else
            present = type(duration) == "number" and duration > 0 and icon ~= nil and icon ~= "" and icon ~= 0
                and name ~= "" and (type(start) ~= "number" or start + duration > GetTime())
        end
        if present then
            f.bg:SetShown(present == true)
            pcall(f.icon.SetTexture, f.icon, icon)
            local okCd = pcall(f.cd.SetCooldown, f.cd, start, duration)
            if not okCd then f.cd:Clear() end
            if C.IsSecret(have) and f.SetAlphaFromBoolean then pcall(f.SetAlphaFromBoolean, f, have, 1, 0) else f:SetAlpha(1) end
            f.start, f.duration = start, duration
            f:Show()
            shown = shown + 1
        else
            f:Hide()
        end
    end
    -- Movable bar: each element keeps its place, so the right-click buttons line up even in combat.
    -- Above the plate: the visible ones in a row.
    local fixed = parent == totemAnchor
    local i = 0
    for n, slot in ipairs(TOTEM_ORDER) do
        local f = totemBar.slots[slot]
        if fixed then
            f:ClearAllPoints()
            f:SetPoint("LEFT", totemBar, "LEFT", (n - 1) * (size + 3), 0)
            i = n
        elseif f:IsShown() then
            f:ClearAllPoints()
            f:SetPoint("LEFT", totemBar, "LEFT", i * (size + 3), 0)
            i = i + 1
        end
    end
    totemBar:SetSize(math.max(1, i * (size + 3) - 3), size)
    totemBar:SetShown(shown > 0)
    PlaceClicks()
end

-- Time left on each totem. Readable times are formatted here (1:45, 12, red for the last 5 seconds).
-- When the client hides them (in combat), it's asked for the time left directly and the hidden number goes
-- straight into the text, which the client allows; it then shows as whole seconds.
local function TimeText(left)
    left = math.ceil(left)
    if left >= 60 then return string.format("%d:%02d", math.floor(left / 60), left % 60) end
    return tostring(left)
end

local acc = 0
totemBar:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.2 then return end
    acc = 0
    local now = GetTime()
    for _, f in ipairs(totemBar.slots) do
        if f:IsShown() and f.time:IsShown() then
            if not C.IsSecret(f.start) and not C.IsSecret(f.duration)
                and type(f.start) == "number" and type(f.duration) == "number" and f.duration > 0 then
                local left = f.start + f.duration - now
                if left > 0 then
                    f.time:SetText(TimeText(left))
                    if left <= 5 then f.time:SetTextColor(1, 0.25, 0.2) else f.time:SetTextColor(1, 1, 1) end
                else
                    -- ran out: drop it now rather than waiting for the client's totem event
                    f.time:SetText("")
                    f.start, f.duration = nil, nil
                    pcall(NP.UpdateTotems)
                end
            elseif GetTotemTimeLeft and f.slot then
                f.time:SetTextColor(1, 1, 1)
                local ok, left = pcall(GetTotemTimeLeft, f.slot)
                local okF, text = false, nil
                if ok and C.IsSecret(left) then
                    okF, text = pcall(string.format, "%d", left)
                elseif ok and type(left) == "number" and left > 0 then
                    okF, text = true, TimeText(left)
                end
                if not (okF and pcall(f.time.SetText, f.time, text)) then f.time:SetText("") end
            else
                f.time:SetText("")
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Settings and events
---------------------------------------------------------------------------

function NP.Init()
    ns.db.nameplates = ns.UF.DeepDefaults(NP.DEFAULTS, ns.db.nameplates or {})
    NP.SipMode() -- older settings (on / off) become a choice before the options read it
    if ns.PlateStyle then ns.PlateStyle.Init() end
end

-- All plates on screen, for the look's mouseover border and the editor.
function NP.Plates() return plates end

function NP.Reload()
    if not ns.db then return end
    NP.hasExecute = KnowsAny(ns.EXECUTES)
    NP.hasInterrupt = KnowsAny(ns.INTERRUPTS[PlayerClass()])
    ns.Visuals.PlaceAnchor(totemAnchor)
    totemAnchor:SetSize(4 * (Cfg().totems.size + 3), Cfg().totems.size)
    totemAnchor:SetShown(TotemsWanted() and Cfg().totems.where == "frame")
    -- rebuild debuff containers whose settings changed, re-place everything
    for unit, d in pairs(plates) do
        if d.debuffs and d.debuffSig ~= DebuffSignature() then
            pcall(d.debuffs.SetEnabled, d.debuffs, false); pcall(d.debuffs.Hide, d.debuffs); d.debuffs = nil
        end
        if d.buffs and d.buffSig ~= BuffSignature() then
            pcall(d.buffs.SetEnabled, d.buffs, false); pcall(d.buffs.Hide, d.buffs); d.buffs = nil
        end
        if d.fbuffs and d.fbuffSig ~= FriendBuffSignature() then
            pcall(d.fbuffs.SetEnabled, d.fbuffs, false); pcall(d.fbuffs.Hide, d.fbuffs); d.fbuffs = nil
        end
        Attach(unit)
    end
    -- catch plates that were already up
    if C_NamePlate and C_NamePlate.GetNamePlates then
        for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
            local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
            if unit and not plates[unit] then Attach(unit) end
        end
    end
    NP.UpdateTotems()
    NP.RefreshSipCheck()
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
    "PLAYER_FOCUS_CHANGED", "UNIT_HEALTH",
    "UNIT_MAXHEALTH", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
    "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "UNIT_POWER_FREQUENT",
    "PLAYER_TOTEM_UPDATE", "UNIT_FACTION", "UNIT_NAME_UPDATE", "UNIT_TARGET", "SPELLS_CHANGED", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED", "UNIT_HEALTH_FREQUENT", "UNIT_LEVEL", "UNIT_FLAGS", "RAID_TARGET_UPDATE",
    "UPDATE_MOUSEOVER_UNIT", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_SUCCEEDED",
    "PLAYER_LEVEL_UP" }) do
    pcall(ev.RegisterEvent, ev, e)
end

-- Every plate's level text and colour again.
local function RefreshLevels()
    for _, d in pairs(plates) do
        if d.styled and d.style then
            local ok, err = pcall(ns.PlateStyle.UpdateLevel, d.style)
            if not ok then Report("nameplate levels", err) end
        end
    end
end

-- The same a moment later, once the game's own functions have caught up (with your new level, or with the end of
-- a fight).
local function RefreshLevelsSoon()
    C_Timer.After(0.5, function()
        ns.PlateStyle.PlayerLevelChanged()
        RefreshLevels()
    end)
end

-- Our look's part of each event (PlateStyle.lua), for plates it's drawn on.
local function StyleEvent(event, unit)
    local PS = ns.PlateStyle
    if not PS then return end
    local d = unit and plates[unit]
    local s = d and d.styled and d.style
    if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_HEALTH_FREQUENT" then
        if s then PS.UpdateHealth(s) end
    elseif event:find("^UNIT_SPELLCAST") then
        if s then PS.UpdateCast(s) end
    elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
        for _, pd in pairs(plates) do if pd.styled and pd.style then PS.UpdateTarget(pd.style) end end
    elseif event == "UNIT_FACTION" then
        -- may turn a friendly NPC hostile (or back): its kind of plate changes with it
        if s and s.plate then PS.Attach(s.plate, d, unit); LayoutDecor(d, s.plate) end
    elseif event == "UNIT_FLAGS" then
        if s then PS.UpdateColor(s) end
    elseif event == "UNIT_NAME_UPDATE" then
        if s then PS.UpdateName(s); PS.UpdateNameColor(s) end
    elseif event == "UNIT_LEVEL" then
        if s then PS.UpdateLevel(s) end
        if unit == "player" then PS.PlayerLevelChanged(); RefreshLevels() end -- every colour is relative to yours
    elseif event == "PLAYER_LEVEL_UP" then
        PS.PlayerLevelChanged(unit) -- the event's first argument is the new level
        RefreshLevels()
        RefreshLevelsSoon()
    elseif event == "PLAYER_REGEN_ENABLED" then
        RefreshLevelsSoon() -- levels hidden during the fight can be read again
    elseif event == "RAID_TARGET_UPDATE" then
        for _, pd in pairs(plates) do if pd.styled and pd.style then PS.UpdateRaid(pd.style) end end
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        PS.OnMouseover(plates)
    end
end

ev:SetScript("OnEvent", function(_, event, unit)
    if not ns.db then return end
    local okS, errS = pcall(StyleEvent, event, unit)
    if not okS then Report("nameplate look " .. event, errS) end
    local ok, err = pcall(function()
        if event == "NAME_PLATE_UNIT_ADDED" then
            Attach(unit)
            if Cfg().totems.where == "plate" then NP.UpdateTotems() end
            NP.RefreshSipCheck()
        elseif event == "NAME_PLATE_UNIT_REMOVED" then
            Detach(unit)
            if Cfg().totems.where == "plate" then NP.UpdateTotems() end
            NP.RefreshSipCheck()
        elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
            for _, d in pairs(plates) do
                SetMarks(d)
                UpdateCombo(d)
                UpdateBuffs(d)
                UpdateTargetTarget(d)
            end
            if event == "PLAYER_FOCUS_CHANGED" then ShowFocusSip() return end
            -- remember the target's decor for the "above my target's plate" totem bar
            local okT, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
            NP.targetDecor = okT and plate and plate.ntkDecor or nil
            if Cfg().totems.where == "plate" then NP.UpdateTotems() end
            NP.RefreshSipCheck()
        elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
            local d = plates[unit]
            if d then UpdateExecute(d) end
        elseif event:find("^UNIT_SPELLCAST") then
            local d = plates[unit]
            if d then UpdateInterrupt(d) end
        elseif event == "UNIT_POWER_FREQUENT" then
            if unit == "player" then
                for _, d in pairs(plates) do
                    if d.isTarget or d.isFocus then UpdateCombo(d); PlaceInfo(d) end
                end
                ShowFocusSip()
            end
        elseif event == "UNIT_NAME_UPDATE" then
            local d = plates[unit]
            if d then UpdateInfo(d) end
        elseif event == "UNIT_TARGET" then
            local d = plates[unit]
            if d then UpdateTargetTarget(d) end
        elseif event == "PLAYER_TOTEM_UPDATE" then
            NP.UpdateTotems()
        elseif event == "PLAYER_REGEN_DISABLED" then
            -- the last moment secure buttons can change: open every slot for the fight
            PlaceClicks(true)
            ShowFocusSip(true)
        elseif event == "PLAYER_REGEN_ENABLED" then
            PlaceClicks()
            ShowFocusSip()
        elseif event == "UNIT_FACTION" then
            local d = plates[unit]
            if d then UpdatePlate(d) end
        elseif event == "SPELLS_CHANGED" then
            NP.hasExecute = KnowsAny(ns.EXECUTES)
            NP.hasInterrupt = KnowsAny(ns.INTERRUPTS[PlayerClass()])
        end
    end)
    if not ok then Report("nameplates " .. event, err) end
end)
