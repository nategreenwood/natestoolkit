-- Nate's Toolkit tooltips: the game tooltip restyled and laid out your way.
--
--   * Look: background, border (by class, reaction or item quality), font, size and scale.
--   * Position: world units and other tooltips each at the game's spot, following the cursor, or at a fixed spot.
--   * Unit tooltips are rewritten as a list of lines you order and switch on and off in the editor: name (title,
--     raid icon, AFK / dead), guild or NPC title, level / race / class, reaction, their target, who in your group
--     targets them, SipCheck's mana advice (with the SipCheck addon), quest and other addons' lines, NPC ID.
--   * Friendly players (party members, your own faction: players you can't attack) set up on their own: which
--     lines they get, their name colour, guild rank and border.
--   * Health and power bars under unit tooltips.
--   * Item level, item ID and icon on item tooltips; spell IDs on spell and aura tooltips.
--   * Hide tooltips in combat (hold Shift to see them anyway).
-- Every part has its own switch. While another tooltip addon is loaded, the look, position,
-- layout, bars and item lines are left to it and only the lines it doesn't have are added ("giveWay"); with that
-- addon turned off, everything comes back on its own.
--
-- WoW Forever hides names, health and more from addons (secret values). Such values are never compared or
-- joined with `..` here: they are put into text with string.format and handed to SetText, or go straight to a
-- StatusBar (SetMinMaxValues / SetValue). Hooks are post-hooks only (TooltipDataProcessor post-calls,
-- hooksecurefunc, HookScript); nothing of Blizzard's is replaced, and nothing is written into its tables.

local _, ns = ...
local C = ns.C

local TT = {}
ns.Tooltip = TT

-- The unit tooltip's lines, in their default order. `added` lines are ones the game doesn't have: they are the
-- only ones shown (appended) when the layout is left to the game or another addon.
TT.LINES = {
    { key = "name",       label = "Name",                    players = true, npcs = true },
    { key = "guild",      label = "Guild / NPC title",       players = true, npcs = true },
    { key = "level",      label = "Level, race and class",   players = true, npcs = true },
    { key = "reaction",   label = "Reaction",                players = true, npcs = true, added = true },
    { key = "target",     label = "Their target",            players = true, npcs = true, added = true },
    { key = "targetedBy", label = "Targeted by your group",  players = true, npcs = true, added = true },
    { key = "sipcheck",   label = "SipCheck mana",           npcs = true, added = true },
    { key = "extra",      label = "Quests and other addons", players = true, npcs = true },
    { key = "npcId",      label = "NPC ID",                  npcs = true, added = true },
}
local LINE_DEF = {}
for _, d in ipairs(TT.LINES) do LINE_DEF[d.key] = d end
TT.LINE_DEF = LINE_DEF

TT.DEFAULTS = {
    enabled = true,
    giveWay = true,   -- while another tooltip addon is loaded, leave it all but the added lines
    -- parts: off leaves that part to the game (or another tooltip addon)
    skin = true,      -- background, border, font, scale
    anchor = true,    -- position
    layout = true,    -- rewrite unit tooltips as the line list below (off: only the added lines are appended)
    bars = true,      -- health and power bars under unit tooltips
    items = true,     -- item level, item ID, icon, quality border
    -- position: "default" (the game's spot), "cursor", "fixed"
    anchorWorld = "cursor", anchorFrames = "default",
    cursorPoint = "BOTTOM", cursorX = 0, cursorY = 24,
    fixed = { x = -90, y = 130 }, -- the tooltip's bottom-right corner, from the screen's bottom-right
    -- look
    scale = 1, font = "default", fontSize = 12, outline = "",
    bg = { r = 0.06, g = 0.06, b = 0.07, a = 0.94 },  -- the modern look (Theme.lua); classic is a little lighter
    border = { r = 0, g = 0, b = 0, a = 1 },
    borderSize = 1,
    borderClass = true, borderReaction = false, borderQuality = true,
    gradient = true,
    -- combat
    hideWorld = false, hideFrames = false, hideOther = false, shiftShows = true,
    -- unit lines
    order = { "name", "guild", "level", "reaction", "target", "targetedBy", "sipcheck", "extra", "npcId" },
    lines = {
        name = { enabled = true, color = "class", title = true, raidIcon = true, status = true },
        guild = { enabled = true, rank = false, color = { r = 0.55, g = 0.95, b = 0.55 } },
        level = { enabled = true, difficulty = true, classColor = true, race = true, ctype = true },
        reaction = { enabled = false },
        target = { enabled = true },
        targetedBy = { enabled = false },
        -- how it reads (icon or word on the right, the details instead of "Mana") is set in SipCheck's options
        sipcheck = { enabled = true },
        extra = { enabled = true },
        npcId = { enabled = false },
    },
    -- friendly players (players you can't attack): their own lines, name colour, guild rank and border.
    -- lines: on or off for them, in place of the line's own tick (order and the lines' other settings are shared).
    -- border: "class", "reaction" or "default" (the border colour under Background and border).
    friendly = {
        enabled = true,
        lines = { name = true, guild = true, level = true, reaction = false, target = true, targetedBy = false,
            extra = true },
        nameColor = "class", rank = true, border = "class",
    },
    health = { enabled = true, height = 10, color = "class", text = "both", texture = "flat" },
    power = { enabled = true, height = 4, manaOnly = false, text = "none", texture = "flat" },
    item = { ilvl = true, id = false, icon = true },
    spellId = false,
}

local function Cfg() return ns.db.tooltip end
local function Plain(v) if C.IsSecret(v) then return nil end return v end
local function Report(where, err) if ns.Report then ns.Report(where, err) end end
local function Safe(where, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then Report(where, err) end
end

-- Lines and bars only for the tooltips people see (not other addons' hidden scanning tooltips).
local function Visible(tip)
    return tip ~= nil and (tip == GameTooltip or tip == ItemRefTooltip or tip == ShoppingTooltip1
        or tip == ShoppingTooltip2)
end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------

local function Deep(src, dst)
    for k, v in pairs(src) do
        if type(v) == "table" and k ~= "order" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            Deep(v, dst[k])
        elseif dst[k] == nil then
            if type(v) == "table" then
                local copy = {}
                for i, x in ipairs(v) do copy[i] = x end
                dst[k] = copy
            else
                dst[k] = v
            end
        end
    end
    return dst
end

-- Every known line exactly once, in the saved order; new lines go where the default order has them.
function TT.FixOrder(cfg)
    local seen, order = {}, {}
    for _, key in ipairs(type(cfg.order) == "table" and cfg.order or {}) do
        if LINE_DEF[key] and not seen[key] then order[#order + 1] = key; seen[key] = true end
    end
    -- a missing line goes right after the line before it in the default order
    local defaults = TT.DEFAULTS.order
    for i, key in ipairs(defaults) do
        if not seen[key] then
            local pos = 1
            for j = i - 1, 1, -1 do
                local found
                for n, k in ipairs(order) do if k == defaults[j] then found = n; break end end
                if found then pos = found + 1; break end
            end
            table.insert(order, pos, key)
            seen[key] = true
        end
    end
    cfg.order = order
end

function TT.Init()
    local db = ns.db
    if type(db.tooltip) ~= "table" then db.tooltip = {} end
    local cfg = db.tooltip
    -- test builds before giving way was automatic saved "alongside" (every part off) on the first login with
    -- another tooltip addon; that is now done while the addon is loaded, so the parts come back on
    if cfg.firstRun ~= nil or (cfg.v == nil and cfg.skin == false and cfg.anchor == false and cfg.layout == false
            and cfg.bars == false and cfg.items == false) then
        cfg.skin, cfg.anchor, cfg.layout, cfg.bars, cfg.items = true, true, true, true, true
    end
    cfg.firstRun, cfg.v = nil, 2
    -- saved before friendly players had their own setup: start it from the lines and colours already chosen
    -- (less reaction and targeted by, which say little about a friend)
    if type(cfg.friendly) ~= "table" and type(cfg.lines) == "table" then
        local f = { lines = {} }
        for key, on in pairs(TT.DEFAULTS.friendly.lines) do
            local s = cfg.lines[key]
            if on and type(s) == "table" and type(s.enabled) == "boolean" then f.lines[key] = s.enabled end
        end
        local name = cfg.lines.name
        if type(name) == "table" and (name.color == "class" or name.color == "reaction" or name.color == "white") then
            f.nameColor = name.color
        end
        if cfg.borderClass == false then f.border = cfg.borderReaction and "reaction" or "default" end
        cfg.friendly = f
    end
    Deep(TT.DEFAULTS, cfg)
    TT.FixOrder(cfg)
end

function TT.RestoreDefaults()
    wipe(ns.db.tooltip)
    Deep(TT.DEFAULTS, ns.db.tooltip)
    TT.FixOrder(ns.db.tooltip)
    -- the defaults are the modern look: keep the chosen one
    if ns.Theme and ns.Theme.WriteTooltipLook then ns.Theme.WriteTooltipLook(ns.db.tooltip) end
    TT.Reload()
end

-- Look, position and layout off for good (whatever else is loaded): only the lines the game doesn't have are added.
function TT.Alongside()
    local cfg = Cfg()
    cfg.enabled, cfg.skin, cfg.anchor, cfg.layout, cfg.bars, cfg.items = true, false, false, false, false, false
    TT.Reload()
end

-- The other tooltip addon NTK gives way to right now, or nil.
function TT.GivingWayTo()
    if not ns.db or not Cfg().giveWay then return nil end
    if TT.other == nil then TT.other = TT.OtherTooltipAddon() or false end
    return TT.other or nil
end

function TT.OtherTooltipAddon()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    for _, name in ipairs({ "TipTac", "TinyTooltip", "TipTop", "CowTip", "ElvUI" }) do
        if loaded then
            local ok, yes = pcall(loaded, name)
            if ok and yes then return name end
        end
    end
    return nil
end

function TT.MoveLine(key, delta)
    local order = Cfg().order
    for i, k in ipairs(order) do
        if k == key then
            local j = math.max(1, math.min(#order, i + delta))
            table.remove(order, i)
            table.insert(order, j, key)
            return j
        end
    end
end

-- Puts `key` at position `pos` of the order.
function TT.PlaceLine(key, pos)
    local order = Cfg().order
    for i, k in ipairs(order) do
        if k == key then table.remove(order, i); break end
    end
    table.insert(order, math.max(1, math.min(#order + 1, pos)), key)
end

---------------------------------------------------------------------------
-- Colours and words
---------------------------------------------------------------------------

local REACTION = {
    { 1, 0.25, 0.2, "Hostile" }, { 1, 0.25, 0.2, "Hostile" }, { 1, 0.5, 0.2, "Unfriendly" },
    { 1, 0.85, 0.2, "Neutral" }, { 0.3, 1, 0.3, "Friendly" }, { 0.3, 1, 0.3, "Friendly" },
    { 0.3, 1, 0.3, "Friendly" }, { 0.3, 1, 0.3, "Friendly" },
}
local GREY = { 0.6, 0.6, 0.6 }
local MANA_TEXT = { 0.7, 0.75, 0.85 }
local DRINK, OK = { 1, 0.3, 0.25 }, { 0.35, 1, 0.35 }
local CLASSIFICATION = { elite = "Elite", rare = "Rare", rareelite = "Rare Elite", worldboss = "Boss" }

local function Hex(r, g, b)
    local function c(v) return math.floor(math.max(0, math.min(1, tonumber(v) or 1)) * 255 + 0.5) end
    return string.format("%02x%02x%02x", c(r), c(g), c(b))
end
TT.Hex = Hex

local function ClassColor(token)
    local c = type(token) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
    if c then return c.r, c.g, c.b end
    return nil
end

local function ReactionColor(reaction)
    local c = type(reaction) == "number" and REACTION[reaction]
    if c then return c[1], c[2], c[3] end
    return 1, 0.85, 0.2
end

local function DifficultyColor(level)
    if type(level) ~= "number" then return nil end
    local fn = GetCreatureDifficultyColor or GetQuestDifficultyColor
    if type(fn) ~= "function" then return nil end
    local ok, c = pcall(fn, level > 0 and level or 999)
    if ok and type(c) == "table" and type(c.r) == "number" then return c.r, c.g, c.b end
    return nil
end

-- Name colour for a unit: class for players (mode "class"), reaction otherwise; grey when tapped or dead.
local function NameColor(i, mode)
    if i.dead or i.tapped then return GREY[1], GREY[2], GREY[3] end
    if mode == "white" then return 1, 1, 1 end
    if mode == "class" and i.player then
        local r, g, b = ClassColor(i.classToken)
        if r then return r, g, b end
    end
    return ReactionColor(i.reaction)
end
TT.NameColor = NameColor

-- The friendly player settings when they apply to this unit (a friendly player, with the setup switched on), or nil.
local function FriendlyCfg(cfg, i)
    local f = cfg.friendly
    if type(i) == "table" and i.friendly and type(f) == "table" and f.enabled then return f end
    return nil
end
TT.FriendlyCfg = FriendlyCfg

-- The border colour for a unit tooltip ({ r, g, b }), or nil for the border under Background and border.
function TT.UnitBorder(i, cfg)
    local mode
    local f = FriendlyCfg(cfg, i)
    if f then
        mode = f.border
    elseif cfg.borderClass and i.player and ClassColor(i.classToken) then
        mode = "class"
    elseif cfg.borderReaction then
        mode = "reaction"
    end
    if mode == "class" then
        local r, g, b = ClassColor(i.classToken)
        if r then return { r = r, g = g, b = b } end
    elseif mode == "reaction" then
        local r, g, b = NameColor(i, "reaction")
        return { r = r, g = g, b = b }
    end
    return nil
end

---------------------------------------------------------------------------
-- What can be read about a unit. Any field may be a secret value (WoW Forever): those only ever go to
-- string.format and SetText. Plain fields (numbers, tokens, flags) are tested only after C.IsSecret.
---------------------------------------------------------------------------

local function Call(fn, ...)
    if type(fn) ~= "function" then return false end
    return pcall(fn, ...)
end

local function NpcIdFrom(guid)
    if type(guid) ~= "string" then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
    return nil
end
TT.NpcIdFrom = NpcIdFrom

local function GroupUnits()
    local list = {}
    local inRaid = C.Ask(IsInRaid) == true
    if inRaid then
        local ok, n = Call(GetNumGroupMembers)
        n = ok and Plain(n) or 0
        for i = 1, math.min(40, type(n) == "number" and n or 0) do list[#list + 1] = "raid" .. i end
    elseif C.Ask(IsInGroup) == true then
        for i = 1, 4 do list[#list + 1] = "party" .. i end
    end
    return list
end

-- SipCheck's advice for a unit: GetAdviceFor (SipCheck 2.4.0 and later) works for any unit; older versions only know
-- your target, so the line only shows when you hover your target.
function TT.SipAdvice(unit)
    if type(SipCheck) ~= "table" or type(unit) ~= "string" then return nil end
    if type(SipCheck.GetAdviceFor) == "function" then
        local ok, a = pcall(SipCheck.GetAdviceFor, unit)
        return ok and type(a) == "table" and a or nil
    end
    if type(SipCheck.GetAdvice) == "function" and (unit == "target" or C.Ask(UnitIsUnit, unit, "target") == true) then
        local ok, a = pcall(SipCheck.GetAdvice)
        return ok and type(a) == "table" and a or nil
    end
    return nil
end

-- Whether a line shows for this unit: a friendly player's own tick when there is one, else the line's.
local function On(cfg, key, i)
    local f = FriendlyCfg(cfg, i)
    if f and type(f.lines) == "table" and type(f.lines[key]) == "boolean" then return f.lines[key] end
    return cfg.lines[key] and cfg.lines[key].enabled
end
TT.LineOn = On

function TT.GatherUnit(unit, cfg)
    local i = { unit = unit }
    i.player = C.Ask(UnitIsPlayer, unit) == true
    -- a friendly player: one you can't attack (party members, your own faction). Unknown counts as not friendly,
    -- so the tooltip falls back to the settings for everyone. The other faction's players can't be attacked while
    -- neither of you is flagged for PvP, so "can't attack" alone isn't enough: they must also be friendly.
    i.friendly = i.player and C.Ask(UnitCanAttack, "player", unit) == false
        and C.Ask(UnitIsFriend, "player", unit) ~= false
    local ok, name = Call(UnitName, unit)
    i.name = ok and name or nil
    if i.player then
        local okP, full = Call(UnitPVPName, unit)
        -- on WoW Forever this is title + name + surname; elsewhere title + name
        if okP and type(full) ~= "nil" then i.fullName = full end
        local okG, guild, rank = Call(GetGuildInfo, unit)
        if okG then
            if C.IsSecret(guild) or (type(guild) == "string" and guild ~= "") then i.guild, i.rank = guild, rank end
        end
        local okR, race = Call(UnitRace, unit)
        if okR and type(race) ~= "nil" then i.race = race end
        i.afk = C.Ask(UnitIsAFK, unit) == true
        i.dnd = C.Ask(UnitIsDND, unit) == true
        i.offline = C.Ask(UnitIsConnected, unit) == false
    else
        local okT, ctype = Call(UnitCreatureType, unit)
        if okT and (C.IsSecret(ctype) or (type(ctype) == "string" and ctype ~= "")) then i.ctype = ctype end
        local okC, class = Call(UnitClassification, unit)
        i.classification = okC and Plain(class) or nil
        i.tapped = C.Ask(UnitIsTapDenied, unit) == true
        local okGu, guid = Call(UnitGUID, unit)
        i.npcId = okGu and NpcIdFrom(Plain(guid)) or nil
    end
    local okCl, className, token = Call(UnitClass, unit)
    if okCl then
        i.className = className
        i.classToken = Plain(token)
    end
    local okL, level = Call(UnitLevel, unit)
    if okL then
        if C.IsSecret(level) then i.levelText = level else i.level = type(level) == "number" and level or nil end
    end
    local okRe, reaction = Call(UnitReaction, unit, "player")
    i.reaction = okRe and Plain(reaction) or nil
    i.dead = C.Ask(UnitIsDeadOrGhost, unit) == true
    local okI, icon = Call(GetRaidTargetIndex, unit)
    icon = okI and Plain(icon)
    i.raidIcon = type(icon) == "number" and icon or nil

    if On(cfg, "target", i) and type(unit) == "string" then
        local tu = unit .. "target"
        if C.Ask(UnitExists, tu) == true then
            local t = {}
            if C.Ask(UnitIsUnit, tu, "player") == true then
                t.you = true
            else
                local okN, tname = Call(UnitName, tu)
                t.name = okN and tname or nil
                t.player = C.Ask(UnitIsPlayer, tu) == true
                local okC2, _, ttoken = Call(UnitClass, tu)
                t.classToken = okC2 and Plain(ttoken) or nil
                local okR2, treaction = Call(UnitReaction, tu, "player")
                t.reaction = okR2 and Plain(treaction) or nil
            end
            if t.you or type(t.name) ~= "nil" then i.target = t end
        end
    end
    if On(cfg, "targetedBy", i) then
        local by = {}
        for _, gu in ipairs(GroupUnits()) do
            if C.Ask(UnitIsUnit, gu .. "target", unit) == true then
                local okN, gname = Call(UnitName, gu)
                gname = okN and Plain(gname)
                if type(gname) == "string" and gname ~= "" then
                    local okC3, _, gtoken = Call(UnitClass, gu)
                    by[#by + 1] = { name = gname, classToken = okC3 and Plain(gtoken) or nil }
                end
            end
        end
        if #by > 0 then i.targetedBy = by end
    end
    if On(cfg, "sipcheck", i) and not i.player then i.sip = TT.SipAdvice(unit) end
    return i
end

---------------------------------------------------------------------------
-- Lines: a list of { key, left, lr, lg, lb, right, rr, rg, rb, hasRight, sip }. Pure: no UI calls, so the editor's
-- sample and the real tooltip are built the same way.
---------------------------------------------------------------------------

local function Line(key, left, r, g, b)
    return { key = key, left = left, lr = r or 1, lg = g or 1, lb = b or 1 }
end

local function Right(line, text, r, g, b)
    line.right, line.rr, line.rg, line.rb, line.hasRight = text, r or 1, g or 1, b or 1, true
    return line
end

TT.SIP_ICON_SIZE = 14
-- An icon inside a line of text, with a spell / item icon's border trimmed.
function TT.IconTag(path, size)
    size = size or TT.SIP_ICON_SIZE
    if path:find("\\Icons\\", 1, true) then
        return string.format("|T%s:%d:%d:0:0:64:64:5:59:5:59|t", path, size, size)
    end
    return string.format("|T%s:%d:%d|t", path, size, size)
end

local function SipLine(a)
    local look, details = ns.SipStyle()
    -- "Mana", or the details ("~420 mana (8 kills)") when they're on, and always with no mark on the right
    local left = (details or look == "none") and ns.SipDetails(a) or ""
    if left == "" then left = "Mana" end
    local line = Line("sipcheck", left, MANA_TEXT[1], MANA_TEXT[2], MANA_TEXT[3])
    line.sip = a
    line.look = look
    if look == "none" then
        -- no mark: just the text
    elseif look == "icon" then
        if a.kind == "CHECK" then
            -- the game decides which icon shows (see the verdict overlay); this reserves the room
            Right(line, TT.IconTag(ns.SipIcons().DRINK))
            line.verdict = true
        else
            local path = ns.SipIconFor(a)
            if path then Right(line, TT.IconTag(path)) end
        end
    elseif a.kind == "CHECK" then
        -- the game decides which word shows (see the verdict overlay); this reserves the room
        Right(line, "Drink", DRINK[1], DRINK[2], DRINK[3])
        line.verdict = true
    elseif a.kind == "LEARNING" then
        Right(line, "Learning", 1, 0.82, 0)
    elseif type(a.title) == "string" and a.title ~= "" and a.kind ~= "COST" then
        Right(line, a.title, a.r, a.g, a.b)
    end
    return line
end

-- color: the colour mode ("class", "reaction", "white"); a friendly player's own, or the line's.
local function NameLine(i, s, color)
    local text = i.name
    if i.player and s.title and type(i.fullName) ~= "nil" then text = i.fullName end
    if type(text) == "nil" then text = "" end
    if s.raidIcon and i.raidIcon then
        text = string.format("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_%d:0|t %s", i.raidIcon, text)
    end
    if s.status then
        local tag = (i.offline and "Offline") or (i.dead and "Dead") or (i.afk and "AFK") or (i.dnd and "DND") or nil
        if tag then text = string.format("%s |cff999999<%s>|r", text, tag) end
    end
    return Line("name", text, NameColor(i, color or s.color))
end

local function LevelLine(i, s)
    local level
    if i.level then level = i.level > 0 and tostring(i.level) or "??" else level = i.levelText end
    if type(level) == "nil" then level = "" end
    if s.difficulty and i.level then
        local r, g, b = DifficultyColor(i.level)
        if r then level = string.format("|cff%s%s|r", Hex(r, g, b), level) end
    end
    local text = string.format("Level %s", level)
    if i.player then
        if s.race and type(i.race) ~= "nil" then text = string.format("%s %s", text, i.race) end
        if type(i.className) ~= "nil" then
            local r, g, b = ClassColor(i.classToken)
            if s.classColor and r then
                text = string.format("%s |cff%s%s|r", text, Hex(r, g, b), i.className)
            else
                text = string.format("%s %s", text, i.className)
            end
        end
    else
        local word = CLASSIFICATION[i.classification or ""]
        if word then text = string.format("%s %s", text, word) end
        if s.ctype and type(i.ctype) ~= "nil" then text = string.format("%s %s", text, i.ctype) end
    end
    return Line("level", text, 1, 1, 1)
end

local function TargetLine(t)
    if t.you then return Line("target", "Target: |cffff4040YOU|r", 1, 1, 1) end
    local r, g, b
    if t.player then r, g, b = ClassColor(t.classToken) end
    if not r then r, g, b = ReactionColor(t.reaction) end
    return Line("target", string.format("Target: |cff%s%s|r", Hex(r, g, b), t.name), 1, 1, 1)
end

local function TargetedByLine(list)
    local parts = {}
    for n, who in ipairs(list) do
        if n > 6 then parts[#parts + 1] = "+" .. (#list - 6); break end
        local r, g, b = ClassColor(who.classToken)
        parts[#parts + 1] = string.format("|cff%s%s|r", Hex(r or 1, g or 1, b or 1), who.name)
    end
    return Line("targetedBy", "Targeted by: " .. table.concat(parts, ", "), 1, 1, 1)
end

-- The lines for one key (none, one, or several for "extra").
local function LinesFor(key, i, cfg, extras, out)
    local s = cfg.lines[key]
    if not (s and On(cfg, key, i)) then return end
    local def = LINE_DEF[key]
    if (i.player and not def.players) or (not i.player and not def.npcs) then return end
    local f = FriendlyCfg(cfg, i)
    if key == "name" then
        out[#out + 1] = NameLine(i, s, f and f.nameColor)
    elseif key == "guild" then
        if i.player and type(i.guild) ~= "nil" then
            local text
            local rank = s.rank
            if f then rank = f.rank end
            if rank and type(i.rank) ~= "nil" then text = string.format("<%s> %s", i.guild, i.rank)
            else text = string.format("<%s>", i.guild) end
            out[#out + 1] = Line("guild", text, s.color.r, s.color.g, s.color.b)
        elseif not i.player and type(i.npcTitle) ~= "nil" then
            out[#out + 1] = Line("guild", i.npcTitle, 1, 1, 1)
        end
    elseif key == "level" then
        out[#out + 1] = LevelLine(i, s)
    elseif key == "reaction" then
        if i.reaction then
            local r, g, b = ReactionColor(i.reaction)
            out[#out + 1] = Line("reaction", REACTION[i.reaction] and REACTION[i.reaction][4] or "", r, g, b)
        end
    elseif key == "target" then
        if i.target then out[#out + 1] = TargetLine(i.target) end
    elseif key == "targetedBy" then
        if i.targetedBy then out[#out + 1] = TargetedByLine(i.targetedBy) end
    elseif key == "sipcheck" then
        if i.sip then out[#out + 1] = SipLine(i.sip) end
    elseif key == "extra" then
        for _, e in ipairs(extras or {}) do
            e.key = "extra"
            out[#out + 1] = e
        end
    elseif key == "npcId" then
        if i.npcId then out[#out + 1] = Line("npcId", "NPC ID: " .. i.npcId, GREY[1], GREY[2], GREY[3]) end
    end
end

-- mode "all": the whole tooltip in the saved order. mode "added": only the lines the game doesn't have.
function TT.BuildUnitLines(i, cfg, extras, mode)
    local out = {}
    for _, key in ipairs(cfg.order) do
        if mode ~= "added" or LINE_DEF[key].added then LinesFor(key, i, cfg, extras, out) end
    end
    return out
end

-- Item tooltips: our lines after the game's. info = { ilvl, id }.
function TT.ItemLines(info, cfg, hasLevelLine)
    local out = {}
    if cfg.item.ilvl and type(info.ilvl) == "number" and info.ilvl > 1 and not hasLevelLine then
        out[#out + 1] = Line("itemLevel", "Item Level " .. info.ilvl, 1, 0.82, 0)
    end
    if cfg.item.id and type(info.id) == "number" then
        out[#out + 1] = Line("itemId", "Item ID: " .. info.id, GREY[1], GREY[2], GREY[3])
    end
    return out
end

---------------------------------------------------------------------------
-- Samples for the editor: an enemy player, a friendly player, a mob and an item, built by the same functions as
-- real tooltips. healthMax / powerMax: the numbers the sample bars show.
---------------------------------------------------------------------------

TT.SAMPLES = {
    -- an enemy player (the "player" kind: hostile, can be attacked)
    player = {
        player = true, name = "Vorgash", fullName = "Stone Guard Vorgash Grimtusk", guild = "Bloodfang Raiders",
        rank = "Raider", race = "Orc", className = "Warrior", classToken = "WARRIOR", level = 60, reaction = 2,
        raidIcon = 8,
        target = { you = true },
        targetedBy = { { name = "Mira", classToken = "MAGE" }, { name = "Torvald", classToken = "WARRIOR" } },
        health = 0.85, healthMax = 4890, power = 0.35, powerMax = 100, powerColor = { 1, 0, 0 },
    },
    -- a friendly player: a party member healing your group's warrior
    friendly = {
        player = true, friendly = true, name = "Elowen", fullName = "Corporal Elowen Brightleaf", guild = "Hearthguard",
        rank = "Veteran", race = "Night Elf", className = "Druid", classToken = "DRUID", level = 58, reaction = 5,
        target = { name = "Torvald", player = true, classToken = "WARRIOR", reaction = 5 },
        targetedBy = { { name = "Mira", classToken = "MAGE" } },
        health = 0.92, healthMax = 3270, power = 0.75, powerMax = 4410, powerColor = { 0, 0.55, 1 },
    },
    mob = {
        name = "Kobold Geomancer", level = 10, ctype = "Humanoid", reaction = 2, npcId = 476, npcTitle = nil,
        className = "Mage", classToken = "MAGE",
        target = { you = true },
        sip = { kind = "CHECK", estimate = 300, kills = 3, text = "~300 mana (3 kills)", sample = true },
        health = 0.7, healthMax = 198, power = 1, powerMax = 245, powerColor = { 0, 0.55, 1 },
    },
}
TT.SAMPLE_EXTRAS = {
    mob = { Line("extra", "Kobold Geomancer slain: 3/8", 1, 1, 1) },
}
TT.SAMPLE_ITEM = {
    name = "Ironbark Staff", quality = 3, ilvl = 47, id = 19004, icon = "Interface\\Icons\\INV_Staff_08",
    lines = {
        { "Binds when equipped" },
        { "Two-Hand", "Staff" },
        { "52 - 79 Damage", "Speed 3.20" },
        { "(20.5 damage per second)" },
        { "+9 Intellect" }, { "+8 Spirit" },
        { "Requires Level 42" },
    },
}

-- Lines for an editor sample: "player" (an enemy player), "friendly", "mob" or "item".
function TT.SampleLines(kind)
    local cfg = Cfg()
    if kind == "item" then
        local it = TT.SAMPLE_ITEM
        local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
        local out = { Line("item", it.name, q and q.r or 0, q and q.g or 0.44, q and q.b or 0.87) }
        for _, l in ipairs(it.lines) do
            local line = Line("item", l[1], 1, 1, 1)
            if l[2] then Right(line, l[2], 1, 1, 1) end
            out[#out + 1] = line
        end
        for _, l in ipairs(TT.ItemLines(it, cfg, false)) do out[#out + 1] = l end
        return out
    end
    local i = TT.SAMPLES[kind]
    if not cfg.layout then
        -- the game's own lines, then ours
        local out = {
            Line("game", i.name, ReactionColor(i.reaction)),
            Line("game", i.player and string.format("Level %d %s %s (Player)", i.level, i.race, i.className)
                or string.format("Level %d %s", i.level, i.ctype or ""), 1, 1, 1),
        }
        for _, l in ipairs(TT.SAMPLE_EXTRAS[kind] or {}) do out[#out + 1] = Line("game", l.left, l.lr, l.lg, l.lb) end
        for _, l in ipairs(TT.BuildUnitLines(i, cfg, nil, "added")) do out[#out + 1] = l end
        return out
    end
    return TT.BuildUnitLines(i, cfg, TT.SAMPLE_EXTRAS[kind], "all")
end

---------------------------------------------------------------------------
-- Skin and bars, shared by the real tooltips and the editor's sample
---------------------------------------------------------------------------

function TT.MakeSkin(f)
    local s = { f = f, edges = {} }
    s.bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    s.grad = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    for n = 1, 4 do s.edges[n] = f:CreateTexture(nil, "BORDER", nil, 7) end
    return s
end

-- ext: extra room below the frame (the bars). border: { r, g, b } to override the border colour, or nil.
function TT.PlaceSkin(s, cfg, ext, border)
    local f, size = s.f, cfg.borderSize
    ext = ext or 0
    s.bg:ClearAllPoints()
    s.bg:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    s.bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, -ext)
    s.bg:SetColorTexture(cfg.bg.r, cfg.bg.g, cfg.bg.b, cfg.bg.a)
    s.bg:Show()
    s.grad:ClearAllPoints()
    s.grad:SetPoint("TOPLEFT", f, "TOPLEFT", size, -size)
    s.grad:SetPoint("TOPRIGHT", f, "TOPRIGHT", -size, -size)
    s.grad:SetHeight(24)
    s.grad:SetColorTexture(1, 1, 1, 1)
    local shaded = false
    if cfg.gradient then
        if CreateColor and s.grad.SetGradient then
            shaded = pcall(s.grad.SetGradient, s.grad, "VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.07))
        end
        if not shaded and s.grad.SetGradientAlpha then
            shaded = pcall(s.grad.SetGradientAlpha, s.grad, "VERTICAL", 1, 1, 1, 0, 1, 1, 1, 0.07)
        end
    end
    s.grad:SetShown(shaded)
    local c = border or cfg.border
    local a = border and 1 or cfg.border.a
    local e = s.edges
    for n = 1, 4 do e[n]:ClearAllPoints(); e[n]:SetColorTexture(c.r or c[1], c.g or c[2], c.b or c[3], a); e[n]:SetShown(size > 0) end
    e[1]:SetPoint("TOPLEFT", f, "TOPLEFT"); e[1]:SetPoint("TOPRIGHT", f, "TOPRIGHT"); e[1]:SetHeight(size)
    e[2]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, -ext); e[2]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, -ext)
    e[2]:SetHeight(size)
    e[3]:SetPoint("TOPLEFT", f, "TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, -ext); e[3]:SetWidth(size)
    e[4]:SetPoint("TOPRIGHT", f, "TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, -ext); e[4]:SetWidth(size)
end

function TT.HideSkin(s)
    s.bg:Hide(); s.grad:Hide()
    for n = 1, 4 do s.edges[n]:Hide() end
end

local function Texture(key)
    local list = ns.UF and ns.UF.TEXTURES
    return (list and list[key]) or "Interface\\Buttons\\WHITE8X8"
end

local function MakeBar(parent)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    bar.bg:SetColorTexture(0, 0, 0, 0.5)
    bar.text = bar:CreateFontString(nil, "OVERLAY")
    bar.text:SetPoint("CENTER", 0, 0)
    return bar
end

-- The bars hang below their parent (inside the skin's extra room). Returns the holder.
function TT.MakeBars(parent)
    local b = CreateFrame("Frame", nil, parent)
    b.plate = b:CreateTexture(nil, "BACKGROUND") -- a backing for when the game's own border is used
    b.plate:SetAllPoints()
    b.health = MakeBar(b)
    b.power = MakeBar(b)
    b:Hide()
    return b
end

-- Lays the bars out for the settings. showPower: whether this unit gets a power bar. Returns the room needed.
function TT.LayoutBars(b, cfg, showHealth, showPower)
    local h, p = cfg.health, cfg.power
    showHealth = showHealth and h.enabled
    showPower = showPower and p.enabled
    if not (showHealth or showPower) then b:Hide(); return 0 end
    local inset = math.max(cfg.borderSize, 0) + 4
    local y = 2
    local function place(bar, show, height, tex)
        bar:SetShown(show)
        if not show then return end
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", b, "TOPLEFT", inset, -y)
        bar:SetPoint("TOPRIGHT", b, "TOPRIGHT", -inset, -y)
        bar:SetHeight(height)
        bar:SetStatusBarTexture(Texture(tex))
        local font = cfg.skin and ns.FontFile(cfg.font) -- the font belongs to the "Look" part, like the lines'
            or (GameFontHighlightSmall and GameFontHighlightSmall:GetFont()) or "Fonts\\FRIZQT__.TTF"
        bar.text:SetFont(font, math.max(8, math.min(12, height + 3)), "OUTLINE")
        y = y + height + 2
    end
    place(b.health, showHealth, h.height, h.texture)
    place(b.power, showPower, p.height, p.texture)
    local room = y + inset - 2
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", b:GetParent(), "BOTTOMLEFT", 0, 0)
    b:SetPoint("TOPRIGHT", b:GetParent(), "BOTTOMRIGHT", 0, 0)
    b:SetHeight(room)
    b.plate:SetColorTexture(cfg.bg.r, cfg.bg.g, cfg.bg.b, cfg.skin and 0 or cfg.bg.a)
    b:Show()
    return room
end

local function BarText(mode)
    return (mode == "percent" and "percent") or (mode == "value" and "current") or (mode == "both" and "curpct") or nil
end

-- Health and power from the game; the values may be secret and go straight to the bars and the formatter.
function TT.UpdateBars(b, unit, cfg, info)
    if not b:IsShown() then return end
    local h, p = cfg.health, cfg.power
    local fmt = ns.UF and ns.UF.FormatValue
    if b.health:IsShown() then
        pcall(function()
            b.health:SetMinMaxValues(0, UnitHealthMax(unit))
            b.health:SetValue(UnitHealth(unit))
        end)
        local r, g, bl = 0.15, 0.8, 0.25
        if h.color == "class" then r, g, bl = NameColor(info, "class")
        elseif h.color == "reaction" then r, g, bl = NameColor(info, "reaction") end
        if info.dead then r, g, bl = 0.5, 0.5, 0.5 end
        b.health:SetStatusBarColor(r, g, bl)
        local mode = BarText(h.text)
        if info.dead then
            b.health.text:SetText("Dead")
        elseif mode and fmt then
            local ok, text = pcall(function()
                local pct = UnitHealthPercent and CurveConstants and UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
                if type(pct) == "nil" then
                    local cur, max = UnitHealth(unit), UnitHealthMax(unit)
                    if not C.IsSecret(cur) and not C.IsSecret(max) and type(max) == "number" and max > 0 then
                        pct = math.floor(cur / max * 100 + 0.5)
                    end
                end
                return fmt(mode, UnitHealth(unit), UnitHealthMax(unit), pct, nil)
            end)
            b.health.text:SetText(ok and text or "")
        else
            b.health.text:SetText("")
        end
    end
    if b.power:IsShown() then
        local okT, ptype, ptoken = pcall(UnitPowerType, unit)
        ptype, ptoken = okT and Plain(ptype) or nil, okT and Plain(ptoken) or nil
        pcall(function()
            b.power:SetMinMaxValues(0, UnitPowerMax(unit, ptype))
            b.power:SetValue(UnitPower(unit, ptype))
        end)
        local c = (ptoken and PowerBarColor and PowerBarColor[ptoken]) or (ptype and PowerBarColor and PowerBarColor[ptype])
        if c then b.power:SetStatusBarColor(c.r, c.g, c.b) else b.power:SetStatusBarColor(0, 0.55, 1) end
        local mode = BarText(p.text)
        if mode and fmt then
            local ok, text = pcall(function()
                local pct = UnitPowerPercent and CurveConstants and UnitPowerPercent(unit, ptype, true, CurveConstants.ScaleTo100)
                return fmt(mode, UnitPower(unit, ptype), UnitPowerMax(unit, ptype), pct, nil)
            end)
            b.power.text:SetText(ok and text or "")
        else
            b.power.text:SetText("")
        end
    end
end

-- Whether a unit gets a power bar: no bar for units without power (a max of 0 that can be read), and only mana
-- users with "mana only".
function TT.HasPower(unit, cfg)
    local okT, _, ptoken = pcall(UnitPowerType, unit)
    ptoken = okT and Plain(ptoken)
    if cfg.power.manaOnly and ptoken ~= "MANA" then return false end
    local okM, max = pcall(UnitPowerMax, unit)
    if okM and not C.IsSecret(max) and (type(max) ~= "number" or max <= 0) then return false end
    return true
end

---------------------------------------------------------------------------
-- The real tooltips
---------------------------------------------------------------------------

local state = {}     -- [tooltip] = { skin, bars, ext, border, unit, info, anchor, owner, sipFS, overlay, icon }
local hooked = false
local savedFonts      -- the game's tooltip fonts before we changed them

local function Active() return ns.db and Cfg().enabled end
-- A part is ours when it's switched on and we're not giving way to another tooltip addon.
local function Part(key) return Active() and Cfg()[key] and not TT.GivingWayTo() end
TT.Part = Part

local function State(tip)
    local st = state[tip]
    if not st then
        st = { ext = 0 }
        state[tip] = st
    end
    return st
end

TT.State = State -- for the checks outside the game

local function TipName(tip)
    local ok, name = pcall(tip.GetName, tip)
    return ok and name or nil
end

local function LineFS(tip, side, n)
    local name = TipName(tip)
    return name and _G[name .. "Text" .. side .. n] or nil
end

local function NineSlice(tip, alpha)
    local ns9 = tip.NineSlice
    if type(ns9) == "table" and ns9.SetAlpha then pcall(ns9.SetAlpha, ns9, alpha) end
end

-- Draw (or remove) our background and border on a tooltip, sized for its bars.
local function Restyle(tip)
    local st = State(tip)
    if Part("skin") then
        st.skin = st.skin or TT.MakeSkin(tip)
        NineSlice(tip, 0)
        if tip.SetBackdropColor and not tip.NineSlice then
            pcall(tip.SetBackdropColor, tip, 0, 0, 0, 0)
            pcall(tip.SetBackdropBorderColor, tip, 0, 0, 0, 0)
        end
        TT.PlaceSkin(st.skin, Cfg(), st.ext, st.border)
        local scale = Cfg().scale
        if tip:GetScale() ~= scale then tip:SetScale(scale) end
    else
        if st.skin then TT.HideSkin(st.skin) end
        NineSlice(tip, 1)
    end
end

local function Fixed(tip)
    local f, st = Cfg().fixed, State(tip)
    tip:ClearAllPoints()
    tip:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", f.x, f.y + (st.ext or 0))
end

local function AtCursor(tip)
    local cfg, st = Cfg(), State(tip)
    local x, y = GetCursorPosition()
    local scale = tip:GetEffectiveScale()
    local point = cfg.cursorPoint or "BOTTOM"
    local up = point:find("^BOTTOM") and (st.ext or 0) or 0
    tip:ClearAllPoints()
    tip:SetPoint(point, UIParent, "BOTTOMLEFT", x / scale + cfg.cursorX, y / scale + cfg.cursorY + up)
end

local function Reposition(tip)
    local st = state[tip]
    if not st or not st.anchor then return end
    if st.owner and tip:GetOwner() ~= st.owner then st.anchor = nil; return end
    if st.anchor == "fixed" then Fixed(tip) else AtCursor(tip) end
end

-- After the game picks the default spot for a tooltip (world units, unit frames, action buttons, ...).
local function OnDefaultAnchor(tip, parent)
    if tip ~= GameTooltip then return end
    local st = State(tip)
    st.anchor, st.owner = nil, nil
    if not Part("anchor") then return end
    local world = parent == UIParent or parent == WorldFrame
    local mode = world and Cfg().anchorWorld or Cfg().anchorFrames
    if mode ~= "cursor" and mode ~= "fixed" then return end
    -- the game normally anchors with ANCHOR_NONE already; points of ours only stick with it
    local okA, kind = pcall(tip.GetAnchorType, tip)
    if not okA or kind ~= "ANCHOR_NONE" then tip:SetOwner(parent, "ANCHOR_NONE") end
    st.anchor, st.owner = mode, parent
    Reposition(tip)
end

-- Combat hiding. kind: "world" (units in the world), "frames" (unit frames), "other".
local function HiddenInCombat(tip)
    local cfg = Cfg()
    if not (cfg.hideWorld or cfg.hideFrames or cfg.hideOther) or not ns.InCombat() then return false end
    if cfg.shiftShows and C.Ask(IsShiftKeyDown) == true then return false end
    local okU, _, unit = pcall(tip.GetUnit, tip)
    local hasUnit = okU and type(unit) ~= "nil"
    if not hasUnit then return cfg.hideOther end
    local owner = tip:GetOwner()
    if owner == UIParent or owner == WorldFrame then return cfg.hideWorld end
    return cfg.hideFrames
end

-- A right-hand text that is there to show (an empty one makes a line one-sided).
local function HasRightText(ln)
    if not ln.hasRight then return false end
    if C.IsSecret(ln.right) then return true end
    return type(ln.right) == "string" and ln.right ~= "" or (ln.right ~= nil and type(ln.right) ~= "string")
end

-- Right-hand texts we placed in a line the game laid out one-sided: the game neither places them nor counts
-- them in the width, so they're anchored here once the tooltip has its size, and put back when it's cleared.
local function PutBackRights(tip)
    local st = state[tip]
    if not st or not st.movedRights then return end
    for fs, pts in pairs(st.movedRights) do
        fs:ClearAllPoints()
        for _, p in ipairs(pts) do pcall(fs.SetPoint, fs, unpack(p)) end
    end
    st.movedRights = nil
    if st.minWidth then
        if tip.SetMinimumWidth then pcall(tip.SetMinimumWidth, tip, 0) end
        st.minWidth = nil
    end
end

local function Num(v) return type(v) == "number" and not C.IsSecret(v) and v or nil end

local function PlaceMovedRights(tip)
    local st = state[tip]
    if not st or not st.movedRights then return end
    local inner = Num(tip:GetWidth()) and tip:GetWidth() - 20 or 0
    for idx = 1, tip:NumLines() or 0 do
        local L, R = LineFS(tip, "Left", idx), LineFS(tip, "Right", idx)
        if L and R and R:IsShown() then
            local okL, lw = pcall(L.GetStringWidth, L)
            local okR, rw = pcall(R.GetStringWidth, R)
            lw, rw = okL and Num(lw), okR and Num(rw)
            if lw and rw then inner = math.max(inner, lw + 16 + rw) end
        end
    end
    for fs in pairs(st.movedRights) do
        local idx = fs.ntkLine
        local L = idx and LineFS(tip, "Left", idx)
        if L then
            fs:ClearAllPoints()
            fs:SetPoint("RIGHT", L, "LEFT", inner, 0)
        end
    end
    if tip.SetMinimumWidth and (not Num(tip:GetWidth()) or tip:GetWidth() < inner + 20) then
        st.minWidth = inner + 20
        pcall(tip.SetMinimumWidth, tip, st.minWidth)
        tip:Show()
    end
end

-- Writes lines over the tooltip's own (in place), adds the rest, blanks the ones left over.
-- Other addons' lines (ln.at) stay untouched on their own line when ours fit above them, and always on players:
-- an addon that inspects fills its line in later, by line number. Ours that don't fit then go at the end.
local function WriteLines(tip, lines, isPlayer)
    PutBackRights(tip)
    local st = State(tip)
    local n = tip:NumLines() or 0
    local first, above
    for i, ln in ipairs(lines) do
        if ln.at then first, above = ln.at, i - 1; break end
    end
    local stay = first and (isPlayer or above < first)
    local room, used, added, after = stay and first - 1 or n, 0, 0, false
    for _, ln in ipairs(lines) do
        if stay and ln.at then ln.slot, after = ln.at, true
        elseif used < room and not after then used = used + 1; ln.slot = used
        else added = added + 1; ln.slot = n + added end
    end
    for _, ln in ipairs(lines) do
        local idx = ln.slot
        if stay and ln.at then
            -- left as the other addon wrote it
        elseif idx <= n then
            local L, R = LineFS(tip, "Left", idx), LineFS(tip, "Right", idx)
            if L then
                L:SetText(ln.left); L:SetTextColor(ln.lr, ln.lg, ln.lb, 1); L:Show()
            end
            if R then
                if HasRightText(ln) then
                    -- the game only places (and sizes for) the right text of a line it added two-sided
                    if not R:IsShown() then
                        st.movedRights = st.movedRights or {}
                        if not st.movedRights[R] then
                            local pts = {}
                            for p = 1, tonumber((R:GetNumPoints())) or 0 do pts[p] = { R:GetPoint(p) } end
                            st.movedRights[R] = pts
                        end
                        R.ntkLine = idx
                    end
                    R:SetText(ln.right); R:SetTextColor(ln.rr, ln.rg, ln.rb, 1); R:Show()
                else R:SetText(""); R:Hide() end
            end
        elseif HasRightText(ln) then
            tip:AddDoubleLine(ln.left, ln.right, ln.lr, ln.lg, ln.lb, ln.rr, ln.rg, ln.rb)
        else
            tip:AddLine(ln.left, ln.lr, ln.lg, ln.lb)
        end
    end
    for idx = used + 1, room do
        local L, R = LineFS(tip, "Left", idx), LineFS(tip, "Right", idx)
        if L then L:SetText(""); L:Hide() end
        if R then R:SetText(""); R:Hide() end
    end
end

local function AppendLines(tip, lines)
    local first = (tip:NumLines() or 0) + 1
    for _, ln in ipairs(lines) do
        if HasRightText(ln) then tip:AddDoubleLine(ln.left, ln.right, ln.lr, ln.lg, ln.lb, ln.rr, ln.rg, ln.rb)
        else tip:AddLine(ln.left, ln.lr, ln.lg, ln.lb) end
    end
    return first
end

local function ColorOf(color)
    if type(color) ~= "table" or type(color.GetRGB) ~= "function" then return 1, 1, 1 end
    local ok, r, g, b = pcall(color.GetRGB, color)
    if not ok or C.IsSecret(r) or C.IsSecret(g) or C.IsSecret(b) or type(r) ~= "number" then return 1, 1, 1 end
    return r, g, b
end

-- The lines to keep from a unit tooltip for the "Quests and other addons" slot: the game's quest and owner lines
-- (typed in the tooltip data), and lines other addons added before us.
local function KeptLines(tip, data)
    local T = (Enum and Enum.TooltipDataLineType) or {}
    local drop = {}
    for _, k in ipairs({ "None", "Blank", "UnitName" }) do if T[k] then drop[T[k]] = true end end
    local out, npcTitle = {}, nil
    for idx, l in ipairs(data.lines) do
        local kind = Plain(l.type)
        if type(kind) == "number" and not drop[kind] and idx > 1 then
            local line = Line("extra", l.leftText, ColorOf(l.leftColor))
            if type(l.rightText) ~= "nil" then Right(line, l.rightText, ColorOf(l.rightColor)) end
            out[#out + 1] = line
        elseif idx == 2 and not npcTitle then
            local text = Plain(l.leftText)
            if type(text) == "string" and text:match("^<.+>$") then npcTitle = text end
        end
    end
    for idx = #data.lines + 1, tip:NumLines() or 0 do
        local L, R = LineFS(tip, "Left", idx), LineFS(tip, "Right", idx)
        if L then
            local okT, text = pcall(L.GetText, L)
            local line = Line("extra", okT and text or "", 1, 1, 1)
            line.at = idx
            local okC, r, g, b = pcall(L.GetTextColor, L)
            if okC and not C.IsSecret(r) and type(r) == "number" then line.lr, line.lg, line.lb = r, g, b end
            if R and R:IsShown() then
                local okR, rt = pcall(R.GetText, R)
                Right(line, okR and rt or "", 1, 1, 1)
                local okRC, rr, rg, rb = pcall(R.GetTextColor, R)
                if okRC and not C.IsSecret(rr) and type(rr) == "number" then line.rr, line.rg, line.rb = rr, rg, rb end
            end
            out[#out + 1] = line
        end
    end
    return out, npcTitle
end

-- SipCheck's Drink / OK: two words (or icons) of ours over the line's right side; the game sets which one shows.
local function SipVerdict(tip, idx, advice, look)
    local st = State(tip)
    local R = LineFS(tip, "Right", idx)
    if not R then return end
    if not st.overlay then
        local o = CreateFrame("Frame", nil, tip)
        o:SetAllPoints(tip)
        o.drink = o:CreateFontString(nil, "OVERLAY")
        o.ok = o:CreateFontString(nil, "OVERLAY")
        o.drinkIcon = o:CreateTexture(nil, "OVERLAY")
        o.okIcon = o:CreateTexture(nil, "OVERLAY")
        st.overlay = o
    end
    local o = st.overlay
    o:SetFrameLevel((tip:GetFrameLevel() or 1) + 2)
    if look == "icon" then
        o.drink:Hide(); o.ok:Hide()
        local icons = ns.SipIcons()
        for _, w in ipairs({ { o.drinkIcon, icons.DRINK }, { o.okIcon, icons.OK } }) do
            ns.SipIcon(w[1], w[2], TT.SIP_ICON_SIZE)
            w[1]:ClearAllPoints()
            w[1]:SetPoint("RIGHT", R, "RIGHT", 0, 0)
        end
        local shown = type(SipCheck) == "table" and type(SipCheck.ApplyVerdict) == "function"
            and SipCheck.ApplyVerdict(advice, o.drinkIcon, o.okIcon) == true
        if shown then
            -- the line keeps the Drink icon for its width but doesn't draw it; our icons do
            R:SetAlpha(0)
            st.sipFS, st.sipHidden = R, true
            o.drinkIcon:Show(); o.okIcon:Show(); o:Show()
        else
            R:SetText("")
            o:Hide()
        end
        return
    end
    o.drinkIcon:Hide(); o.okIcon:Hide()
    local font, size, flags = R:GetFont()
    local colors = type(SipCheck) == "table" and type(SipCheck.COLORS) == "table" and SipCheck.COLORS or {}
    local dc, oc = colors.DRINK or DRINK, colors.OK or OK
    for _, w in ipairs({ { o.drink, "Drink", dc }, { o.ok, "OK", oc } }) do
        local fs = w[1]
        if font then fs:SetFont(font, size, flags) end
        fs:SetText(w[2])
        fs:SetTextColor(w[3][1], w[3][2], w[3][3], 1)
        fs:ClearAllPoints()
        fs:SetPoint("RIGHT", R, "RIGHT", 0, 0)
    end
    local shown = type(SipCheck) == "table" and type(SipCheck.ApplyVerdict) == "function"
        and SipCheck.ApplyVerdict(advice, o.drink, o.ok) == true
    if shown then
        -- the line keeps "Drink" for its width but doesn't draw it; our words do
        R:SetTextColor(dc[1], dc[2], dc[3], 0)
        st.sipFS = R
        o.drink:Show(); o.ok:Show(); o:Show()
    else
        R:SetText("")
        o:Hide()
    end
end

local function ClearSip(st)
    if st.overlay then st.overlay:Hide() end
    if st.sipFS and st.sipHidden then
        pcall(st.sipFS.SetAlpha, st.sipFS, 1)
        st.sipFS, st.sipHidden = nil, nil
    end
    if st.sipFS then
        local r, g, b = st.sipFS:GetTextColor()
        pcall(st.sipFS.SetTextColor, st.sipFS, r, g, b, 1)
        st.sipFS = nil
    end
end

local function UnitOf(tip)
    local ok, _, unit = pcall(tip.GetUnit, tip)
    if ok and not C.IsSecret(unit) and type(unit) == "string" and unit ~= "" then return unit end
    if C.Ask(UnitExists, "mouseover") == true then return "mouseover" end
    return nil
end

local function OnUnit(tip, data)
    if tip ~= GameTooltip or not Active() then return end
    if HiddenInCombat(tip) then tip:Hide(); return end
    local unit = UnitOf(tip)
    if not unit then return end
    local cfg, st = Cfg(), State(tip)
    ClearSip(st)
    local info = TT.GatherUnit(unit, cfg)
    st.unit, st.info = unit, info
    local lines, first
    if Part("layout") and type(data) == "table" and type(data.lines) == "table" then
        local extras, npcTitle = KeptLines(tip, data)
        info.npcTitle = npcTitle
        lines = TT.BuildUnitLines(info, cfg, extras, "all")
        WriteLines(tip, lines, info.player)
        first = 1
    else
        lines = TT.BuildUnitLines(info, cfg, nil, "added")
        first = AppendLines(tip, lines)
    end
    -- border by class or reaction (a friendly player's own choice when set up)
    st.border = TT.UnitBorder(info, cfg)
    -- bars
    st.ext = 0
    if Part("bars") then
        st.bars = st.bars or TT.MakeBars(tip)
        st.ext = TT.LayoutBars(st.bars, cfg, true, TT.HasPower(unit, cfg))
        TT.UpdateBars(st.bars, unit, cfg, info)
        if GameTooltipStatusBar and cfg.health.enabled then pcall(GameTooltipStatusBar.Hide, GameTooltipStatusBar) end
    elseif st.bars then
        st.bars:Hide()
    end
    tip:Show()
    PlaceMovedRights(tip)
    for n, ln in ipairs(lines) do
        if ln.verdict then SipVerdict(tip, ln.slot or first + n - 1, ln.sip, ln.look) end
    end
    Restyle(tip)
    Reposition(tip)
end

local function HasItemLevelLine(tip)
    local pattern = type(ITEM_LEVEL) == "string" and ITEM_LEVEL:gsub("%%d", "%%d+") or "^Item Level %d+"
    for idx = 1, tip:NumLines() or 0 do
        local L = LineFS(tip, "Left", idx)
        local ok, text = pcall(L and L.GetText, L)
        text = ok and Plain(text)
        if type(text) == "string" and text:find(pattern) then return true end
    end
    return false
end

local function ItemInfo(link, id)
    local info = { id = id }
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(link) == "string" then
        local lvl = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
        local ok, l = Call(lvl, link)
        info.ilvl = ok and Plain(l) or nil
        local okI, _, _, quality, baseLevel, _, _, _, _, equipLoc, icon = Call(get, link)
        if okI then
            info.quality = Plain(quality)
            info.ilvl = info.ilvl or Plain(baseLevel)
            info.icon = Plain(icon)
            equipLoc = Plain(equipLoc)
            info.equip = type(equipLoc) == "string" and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE"
        end
    end
    if not info.equip then info.ilvl = nil end -- item level only means something on gear
    if not info.icon and type(id) == "number" then
        local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
        local ok, icon = Call(fn, id)
        info.icon = ok and Plain(icon) or nil
    end
    return info
end

local function OnItem(tip, data)
    if not Visible(tip) or not Part("items") then return end
    local okL, _, link = pcall(tip.GetItem, tip)
    link = okL and Plain(link) or nil
    local id = type(data) == "table" and Plain(data.id) or nil
    if type(id) ~= "number" and type(link) == "string" then id = tonumber(link:match("item:(%d+)")) end
    local cfg, st = Cfg(), State(tip)
    local info = ItemInfo(link, id)
    local lines = TT.ItemLines(info, cfg, HasItemLevelLine(tip))
    if #lines > 0 then AppendLines(tip, lines) end
    st.border = nil
    local q = type(info.quality) == "number" and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.quality]
    if cfg.borderQuality and q and info.quality ~= 1 then st.border = { r = q.r, g = q.g, b = q.b } end
    if cfg.item.icon and info.icon then
        if not st.icon then
            local f = CreateFrame("Frame", nil, tip)
            f:SetSize(32, 32)
            f:SetPoint("TOPRIGHT", tip, "TOPLEFT", -2, 0)
            f.tex = f:CreateTexture(nil, "ARTWORK")
            f.tex:SetAllPoints()
            f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            st.icon = f
        end
        st.icon.tex:SetTexture(info.icon)
        st.icon:Show()
    elseif st.icon then
        st.icon:Hide()
    end
    if #lines > 0 then tip:Show() end
    Restyle(tip)
end

local function OnSpell(tip, data)
    if not Visible(tip) or not Active() or not Cfg().spellId then return end
    local id = type(data) == "table" and Plain(data.id) or nil
    if type(id) ~= "number" then
        local ok, _, sid = pcall(tip.GetSpell, tip)
        id = ok and Plain(sid) or nil
    end
    if type(id) == "number" then
        tip:AddLine("Spell ID: " .. id, GREY[1], GREY[2], GREY[3])
        tip:Show()
    end
end

local function OnShow(tip)
    if not Active() then return end
    if tip == GameTooltip and HiddenInCombat(tip) then tip:Hide(); return end
    Restyle(tip)
end

local function OnCleared(tip)
    local st = state[tip]
    if not st then return end
    PutBackRights(tip)
    ClearSip(st)
    st.unit, st.info, st.border, st.ext = nil, nil, nil, 0
    if st.bars then st.bars:Hide() end
    if st.icon then st.icon:Hide() end
    if Active() then Restyle(tip) end
end

local function OnHide(tip)
    local st = state[tip]
    if st then st.anchor, st.owner, st.unit = nil, nil, nil end
end

-- Keeps cursor-following tooltips on the cursor and the unit bars current.
local driver = CreateFrame("Frame")
local acc = 0
driver:SetScript("OnUpdate", function(_, elapsed)
    local tip = GameTooltip
    local st = tip and state[tip]
    if not st or not tip:IsShown() then return end
    if st.anchor == "cursor" then Reposition(tip) end
    acc = acc + elapsed
    if acc < 0.2 then return end
    acc = 0
    if st.unit and st.bars and st.bars:IsShown() and Active() then
        if C.Ask(UnitExists, st.unit) == true then
            local ok, err = pcall(TT.UpdateBars, st.bars, st.unit, Cfg(), st.info)
            if not ok then Report("tooltip bars", err) end
        end
    end
end)

local function Hook(tip, script, fn)
    if tip and tip.HookScript then
        pcall(tip.HookScript, tip, script, function(...) Safe("tooltip", fn, ...) end)
    end
end

local function InstallHooks()
    if hooked then return end
    hooked = true
    local P, T = TooltipDataProcessor, Enum and Enum.TooltipDataType
    if type(P) == "table" and type(P.AddTooltipPostCall) == "function" and type(T) == "table" then
        local function post(kind, fn)
            if T[kind] then
                P.AddTooltipPostCall(T[kind], function(tip, data) Safe("tooltip", fn, tip, data) end)
            end
        end
        post("Unit", OnUnit)
        post("Item", OnItem)
        post("Spell", OnSpell)
        post("UnitAura", OnSpell)
    else
        -- older clients: the script hooks (the unit layout then appends lines, since there is no line data)
        Hook(GameTooltip, "OnTooltipSetUnit", function(tip) OnUnit(tip, nil) end)
        for _, tip in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
            Hook(tip, "OnTooltipSetItem", function(t) OnItem(t, nil) end)
            Hook(tip, "OnTooltipSetSpell", function(t) OnSpell(t, nil) end)
        end
    end
    if type(hooksecurefunc) == "function" and type(GameTooltip_SetDefaultAnchor) == "function" then
        hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tip, parent) Safe("tooltip anchor", OnDefaultAnchor, tip, parent) end)
    end
    for _, tip in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
        Hook(tip, "OnShow", OnShow)
        Hook(tip, "OnHide", OnHide)
        Hook(tip, "OnTooltipCleared", OnCleared)
    end
end
TT.InstallHooks = InstallHooks

-- The game's tooltip fonts, changed in place (other tooltip addons do the same). Put back exactly when unchanged.
local function FontObjects()
    return { { GameTooltipHeaderText, 2 }, { GameTooltipText, 0 }, { GameTooltipTextSmall, -2 } }
end

function TT.ApplyFonts()
    local cfg = Cfg()
    local custom = Part("skin") and (cfg.font ~= "default" or cfg.fontSize ~= 12 or (cfg.outline or "") ~= "")
    if not custom and not savedFonts then return end
    if not savedFonts then
        savedFonts = {}
        for n, f in ipairs(FontObjects()) do
            if f[1] and f[1].GetFont then savedFonts[n] = { f[1]:GetFont() } end
        end
    end
    for n, f in ipairs(FontObjects()) do
        local obj, orig = f[1], savedFonts[n]
        if obj and orig then
            if custom then
                local path = (ns.UF and ns.UF.FONTS and ns.UF.FONTS[cfg.font]) or orig[1]
                pcall(obj.SetFont, obj, path, math.max(6, cfg.fontSize + f[2]), cfg.outline or "")
            else
                pcall(obj.SetFont, obj, orig[1], orig[2], orig[3] or "")
            end
        end
    end
end

function TT.Reload()
    if not ns.db then return end
    if Active() then InstallHooks() end
    pcall(TT.ApplyFonts)
    for tip, st in pairs(state) do
        if not Part("skin") then
            if st.skin then TT.HideSkin(st.skin) end
            NineSlice(tip, 1)
            if tip:GetScale() ~= 1 then tip:SetScale(1) end
        end
        if not Part("bars") and st.bars then st.bars:Hide() end
        if not Part("items") and st.icon then st.icon:Hide() end
        if not Active() then ClearSip(st) end
    end
    if TT.Editor and TT.Editor.Refresh then pcall(TT.Editor.Refresh) end
end

-- At login: is another tooltip addon loaded? While one is, only our added lines go on the tooltips (said once).
ns.On("PLAYER_LOGIN", function()
    if not ns.db or not ns.db.tooltip then return end
    local cfg = ns.db.tooltip
    TT.other = TT.OtherTooltipAddon() or false
    local other = TT.GivingWayTo()
    if other and cfg.enabled and cfg.toldGiveWay ~= other then
        ns.Print(other .. " is loaded, so Nate's Toolkit leaves the tooltip's look, position and layout to it and " ..
            "only adds its lines (SipCheck, target, IDs). Turn " .. other .. " off to use yours; /ntk tips to set them up.")
    end
    cfg.toldGiveWay = other or nil
    TT.Reload()
end)
