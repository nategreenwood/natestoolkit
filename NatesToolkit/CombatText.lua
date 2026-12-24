-- Nate's Toolkit scrolling combat text: three areas you can move (Visuals.MakeAnchor boxes), each a column of
-- texts that scroll up or down and fade.
--
--   incoming   damage, heals and misses on you                          (UNIT_COMBAT "player")
--   outgoing   damage and misses on your target, heals if it's friendly (UNIT_COMBAT "target")
--   status     buffs and debuffs gained and lost (COMBAT_TEXT_UPDATE), entering / leaving combat, experience, loot
--
-- What WoW Forever allows (measured with /ntk sctprobe on 1.60.1):
--   * every amount and every buff name is hidden. They can be formatted and shown, never compared, added up or
--     measured, so there is no "hide small hits", no merging, and the texts are placed by their own edge
--     (left, centre or right), which needs no width;
--   * what happened (WOUND, HEAL, DODGE, ...), the damage school and CRITICAL can be read;
--   * nothing says who hit your target, so outgoing shows every hit on it: yours, your pet's and your totems',
--     and in a group other players' too (area.groups switches it off there).

local _, ns = ...
local C = ns.C

local CT = {}
ns.CombatText = CT

CT.DEFAULTS = {
    enabled = false,
    font = "default",      -- a key of UF.FONTS; default: the General tab's font
    short = true,          -- 1.2K rather than 1,240
    schools = true,        -- colour damage by its school (fire, frost, ...)
    critScale = 1.5,
    areas = {
        -- distance: how far a text scrolls (px); time: how long that takes (s)
        incoming = { enabled = true, size = 18, distance = 180, time = 2.5, grow = "DOWN", align = "RIGHT",
            damage = true, heals = true, misses = true },
        outgoing = { enabled = true, size = 18, distance = 180, time = 2.5, grow = "UP", align = "LEFT",
            damage = true, heals = true, misses = true, groups = true },
        status = { enabled = true, size = 16, distance = 100, time = 3, grow = "UP", align = "CENTER",
            buffs = true, debuffs = true, combat = true, xp = true, loot = false },
    },
}

local WIDTH = 150           -- of the box you drag; the texts may be wider
local FADE = 0.3            -- the last part of the way, where a text fades out
local MAX_TEXTS = 40        -- per area, waiting ones included
local LINE = 1.15           -- line height, in text sizes

local function Cfg() return ns.db.combattext end
local function Plain(v) if C.IsSecret(v) then return nil end return v end
local function Report(where, err) if ns.Report then ns.Report(where, err) end end

---------------------------------------------------------------------------
-- Areas and the scrolling
---------------------------------------------------------------------------

local ORDER = { "incoming", "outgoing", "status" }
local areas = {}
for _, a in ipairs({ { "incoming", "sctIncoming", "Incoming" }, { "outgoing", "sctOutgoing", "Outgoing" },
    { "status", "sctStatus", "Status" } }) do
    areas[a[1]] = {
        anchor = ns.Visuals.MakeAnchor(a[2], a[3] .. " combat text", WIDTH, 100, "combattext"),
        texts = {},  -- the texts in use, oldest first: { fs, y = how far it has come, h = line height }
        spare = {},  -- finished ones, to use again
    }
end
CT.areas = areas

local testing, testToken = false, 0

local function FontPath()
    local path = ns.UF and ns.UF.FONTS and ns.UF.FONTS[Cfg().font]
    return path or ns.SharedFont((GameFontNormal:GetFont()))
end

local function Release(area, i)
    local t = table.remove(area.texts, i)
    t.fs:Hide()
    t.fs:SetText("")
    area.spare[#area.spare + 1] = t
end

local function Clear(area)
    for i = #area.texts, 1, -1 do Release(area, i) end
end

-- Moves an area's texts on by `elapsed` seconds. A text with y below 0 is still waiting for room.
local function Scroll(area, cfg, elapsed)
    local texts = area.texts
    local newest = texts[#texts]
    -- texts pile up in a busy fight: the more are waiting, the faster everything scrolls
    local waiting = math.max(0, -newest.y / newest.h)
    local step = cfg.distance / cfg.time * math.min(6, 1 + waiting * 0.35) * elapsed
    local sign = cfg.grow == "UP" and 1 or -1
    for i = #texts, 1, -1 do
        local t = texts[i]
        t.y = t.y + step
        if t.y >= cfg.distance then
            Release(area, i)
        elseif t.y >= 0 then
            t.fs:SetPoint(t.point, area.anchor, t.point, 0, sign * t.y)
            t.fs:SetAlpha(math.min(1, (cfg.distance - t.y) / (cfg.distance * FADE)))
            t.fs:Show()
        end
    end
end

-- Runs only while there is something to scroll.
local driver = CreateFrame("Frame", nil, UIParent)
driver:Hide()
driver:SetScript("OnUpdate", function(self, elapsed)
    local busy = false
    for _, key in ipairs(ORDER) do
        local area = areas[key]
        if #area.texts > 0 then
            local ok, err = pcall(Scroll, area, Cfg().areas[key], elapsed)
            if not ok then
                Report("combat text", err)
                Clear(area)
            end
            busy = busy or #area.texts > 0
        end
    end
    if not busy then self:Hide() end
end)

-- An area shows while it and the whole feature are on; a preview shows the feature's areas even while it's off.
local function Active(key)
    return Cfg().areas[key].enabled and (Cfg().enabled or testing)
end

-- Adds a text to an area. `text` may be hidden: it is only handed to SetText.
local function Show(key, text, r, g, b, scale)
    local area, cfg = areas[key], Cfg().areas[key]
    if not Active(key) or #area.texts >= MAX_TEXTS or not UIParent:IsShown() then return end
    local t = table.remove(area.spare) or { fs = area.anchor:CreateFontString(nil, "ARTWORK") }
    local size = math.floor(cfg.size * (scale or 1) + 0.5)
    t.h = size * LINE
    -- start at the edge, or behind the newest text while that one is still in the way
    local newest = area.texts[#area.texts]
    t.y = newest and math.min(0, newest.y - t.h) or 0
    t.point = (cfg.grow == "UP" and "BOTTOM" or "TOP") .. (cfg.align == "CENTER" and "" or cfg.align)
    local fs = t.fs
    fs:Hide() -- until Scroll places it
    fs:SetFont(FontPath(), size, "OUTLINE")
    fs:SetTextColor(r, g, b)
    fs:ClearAllPoints()
    area.texts[#area.texts + 1] = t
    fs:SetText(text)
    driver:Show()
end

---------------------------------------------------------------------------
-- Damage, heals and misses
---------------------------------------------------------------------------

local HEAL_COLOR = { 0.25, 1, 0.3 }
local MISS_COLOR = { 0.85, 0.85, 0.85 }
local HURT_COLOR = { 1, 0.25, 0.25 }     -- physical damage on you
local HIT_COLOR = { 1, 1, 1 }            -- physical damage on your target
local SPELL_COLOR = { 1, 0.85, 0.2 }     -- any spell, with school colours off

-- Strongest claim first, for damage of two schools at once.
local SCHOOLS = {
    { 64, { 1, 0.55, 1 } },       -- arcane
    { 32, { 0.72, 0.52, 1 } },    -- shadow
    { 16, { 0.45, 0.8, 1 } },     -- frost
    { 8, { 0.7, 0.92, 0.3 } },    -- nature
    { 4, { 1, 0.55, 0.15 } },     -- fire
    { 2, { 1, 0.92, 0.55 } },     -- holy
}

local function DamageColor(key, school)
    if type(school) == "number" and school > 1 then
        if not Cfg().schools then return SPELL_COLOR end
        for _, s in ipairs(SCHOOLS) do
            if school % (s[1] * 2) >= s[1] then return s[2] end
        end
    end
    return key == "incoming" and HURT_COLOR or HIT_COLOR
end

-- The game's own words where it has them (they are translated).
local WORDS = { MISS = "Miss", DODGE = "Dodge", PARRY = "Parry", BLOCK = "Block", RESIST = "Resist", ABSORB = "Absorb",
    IMMUNE = "Immune", EVADE = "Evade", DEFLECT = "Deflect", REFLECT = "Reflect", INTERRUPT = "Interrupt" }
local function Word(action)
    local own = type(CombatFeedbackText) == "table" and Plain(CombatFeedbackText[action])
    return own or WORDS[action]
end

-- An amount as text, by the game's own formatters: they also take hidden numbers (and return hidden text).
local function Amount(amount)
    if Cfg().short and AbbreviateNumbers then return AbbreviateNumbers(amount) end
    if BreakUpLargeNumbers then return BreakUpLargeNumbers(amount) end
    return string.format("%d", amount)
end

local PARTLY = { ABSORB = true, BLOCK = true, RESIST = true }

-- One UNIT_COMBAT for an area. action, flags and school are readable on 1.60.1; amount is hidden.
local function Combat(key, action, flags, amount, school)
    local cfg = Cfg().areas[key]
    action, flags, school = Plain(action), Plain(flags), Plain(school)
    if type(action) ~= "string" then return end
    if action == "WOUND" or action == "HEAL" then
        local heal = action == "HEAL"
        if not cfg[heal and "heals" or "damage"] then return end
        local hidden = C.IsSecret(amount) -- ask first: a hidden value can't even be compared with nil
        if not hidden and type(amount) ~= "number" then return end
        if not hidden and amount == 0 then
            -- a hit that did nothing: say why
            if heal or not cfg.misses then return end
            Show(key, Word(PARTLY[flags] and flags or "MISS"), unpack(MISS_COLOR))
            return
        end
        local scale = (flags == "CRITICAL" or flags == "CRUSHING") and Cfg().critScale or 1
        local text = Amount(amount)
        if heal then text = string.format("+%s", text)
        elseif key == "incoming" then text = string.format("-%s", text) end
        if not heal and PARTLY[flags] then text = string.format("%s (%s)", text, Word(flags)) end
        local color = heal and HEAL_COLOR or DamageColor(key, school)
        Show(key, text, color[1], color[2], color[3], scale)
    elseif cfg.misses and Word(action) then
        Show(key, Word(action), unpack(MISS_COLOR))
    end
end

local function OnUnitCombat(unit, ...)
    unit = Plain(unit)
    if unit == "player" then
        if Active("incoming") then Combat("incoming", ...) end
    elseif unit == "target" and Active("outgoing") then
        -- yourself as target: that's incoming already
        if C.Ask(UnitIsUnit, "target", "player") == true then return end
        if not Cfg().areas.outgoing.groups and C.Ask(IsInGroup) == true then return end
        -- heals only on friends (an enemy healing itself isn't yours), everything else only on enemies
        local friendly = C.Ask(UnitCanAttack, "player", "target") == false
        local heal = Plain((...)) == "HEAL"
        if friendly == heal then Combat("outgoing", ...) end
    end
end

---------------------------------------------------------------------------
-- Status messages
---------------------------------------------------------------------------

-- COMBAT_TEXT_UPDATE kinds: { setting, format, colour }. The buff's name is hidden, so it's only formatted.
local AURAS = {
    SPELL_AURA_START = { "buffs", "+%s", { 0.45, 0.8, 1 } },
    SPELL_AURA_END = { "buffs", "-%s", { 0.6, 0.6, 0.65 } },
    SPELL_AURA_START_HARMFUL = { "debuffs", "+%s", { 1, 0.45, 0.4 } },
    SPELL_AURA_END_HARMFUL = { "debuffs", "-%s", { 0.6, 0.6, 0.65 } },
}

local function ShowAura(kind, name)
    local a = AURAS[kind]
    if not Cfg().areas.status[a[1]] then return end
    if not C.IsSecret(name) and (type(name) ~= "string" or name == "") then return end
    Show("status", string.format(a[2], name), unpack(a[3]))
end

local function OnFeed(kind)
    kind = Plain(kind)
    if not kind or not AURAS[kind] then return end
    -- the details can only be asked for while the event runs
    local get = (C_CombatText and C_CombatText.GetCurrentEventInfo) or GetCurrentCombatTextEventInfo
    if type(get) == "function" then ShowAura(kind, (get())) end
end

local xp, xpMax -- your experience as last seen
local function ReadXP()
    local ok, now, max = pcall(function() return UnitXP("player"), UnitXPMax("player") end)
    now, max = ok and Plain(now), ok and Plain(max)
    if type(now) ~= "number" or type(max) ~= "number" then return nil end
    return now, max
end

local function OnXP()
    local now, max = ReadXP()
    if now and xp then
        local gained = now - xp
        if gained < 0 then gained = gained + xpMax end -- a new level started counting from 0
        if gained > 0 then Show("status", string.format("+%d XP", gained), 0.75, 0.5, 1) end
    end
    xp, xpMax = now, max
end

-- "You receive loot: %s." and its variants, as patterns for the item (and count). Built once, from the game's texts.
local lootPatterns
local function LootPatterns()
    if lootPatterns then return lootPatterns end
    lootPatterns = {}
    -- the ones with a count first: "%sx%d." also fits the plain pattern
    for _, name in ipairs({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_SELF",
        "LOOT_ITEM_PUSHED_SELF" }) do
        local s = _G[name]
        if type(s) == "string" then
            s = s:gsub("%%%d%$", "%%") -- "%1$s" in some languages
            s = s:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
            lootPatterns[#lootPatterns + 1] = "^" .. s .. "$"
        end
    end
    return lootPatterns
end

local function OnLoot(line)
    line = Plain(line)
    if type(line) ~= "string" then return end
    for _, pattern in ipairs(LootPatterns()) do
        local item, count = line:match(pattern)
        if item then
            Show("status", count and (item .. " x" .. count) or item, 1, 1, 1)
            return
        end
    end
end

---------------------------------------------------------------------------
-- Events: only those the settings need
---------------------------------------------------------------------------

local ON = {
    UNIT_COMBAT = OnUnitCombat,
    COMBAT_TEXT_UPDATE = OnFeed,
    PLAYER_REGEN_DISABLED = function() Show("status", "Entering combat", 1, 0.35, 0.3) end,
    PLAYER_REGEN_ENABLED = function() Show("status", "Leaving combat", 0.4, 0.95, 0.45) end,
    PLAYER_XP_UPDATE = OnXP,
    CHAT_MSG_LOOT = OnLoot,
}

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...)
    local ok, err = pcall(ON[event], ...)
    if not ok then Report("combat text", err) end
end)

local function Listen()
    events:UnregisterAllEvents()
    local cfg = Cfg()
    if not cfg.enabled then xp = nil; return end
    local a = cfg.areas
    if a.incoming.enabled or a.outgoing.enabled then
        pcall(events.RegisterUnitEvent, events, "UNIT_COMBAT", "player", "target")
    end
    local s = a.status
    if s.enabled and (s.buffs or s.debuffs) then
        -- the feed reports on one unit, and only once told which
        local setUnit = (C_CombatText and C_CombatText.SetActiveUnit) or CombatTextSetActiveUnit
        if type(setUnit) == "function" then pcall(setUnit, "player") end
        pcall(events.RegisterEvent, events, "COMBAT_TEXT_UPDATE")
    end
    if s.enabled and s.combat then
        pcall(events.RegisterEvent, events, "PLAYER_REGEN_DISABLED")
        pcall(events.RegisterEvent, events, "PLAYER_REGEN_ENABLED")
    end
    if s.enabled and s.xp then
        if not xp then xp, xpMax = ReadXP() end
        pcall(events.RegisterEvent, events, "PLAYER_XP_UPDATE")
    else
        xp = nil
    end
    if s.enabled and s.loot then pcall(events.RegisterEvent, events, "CHAT_MSG_LOOT") end
end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------

-- Shows the areas in use and empties the others. It doesn't place them: one may be on its way with the mouse.
local function ShowAreas()
    for _, key in ipairs(ORDER) do
        local area = areas[key]
        area.anchor:SetShown(Active(key) and true or false)
        if not Active(key) then Clear(area) end
    end
end

local function Layout()
    for _, key in ipairs(ORDER) do
        ns.Visuals.PlaceAnchor(areas[key].anchor)
        areas[key].anchor:SetSize(WIDTH, Cfg().areas[key].distance)
    end
    ShowAreas()
end

function CT.Init()
    ns.db.combattext = ns.UF.DeepDefaults(CT.DEFAULTS, ns.db.combattext or {})
end

-- ns.Reload, after any settings change
local wasOn
function CT.Reload()
    -- switching the feature off ends a preview too
    if wasOn and not Cfg().enabled then testing, testToken = false, testToken + 1 end
    wasOn = Cfg().enabled
    -- texts on their way were laid out with the old direction and size
    for _, key in ipairs(ORDER) do Clear(areas[key]) end
    Layout()
    Listen()
end

-- Settings back to the defaults; the on / off switch and the positions stay.
function CT.RestoreDefaults()
    local on = Cfg().enabled
    ns.db.combattext = ns.UF.DeepDefaults(CT.DEFAULTS, { enabled = on })
    CT.Reload()
end

-- The game's own numbers over enemies: true / false, or nil on a client without that setting. The setting's name
-- got a "_v2" on newer clients.
local GAME_NUMBERS = { "floatingCombatTextCombatDamage", "floatingCombatTextCombatHealing" }

local function GameCVar(name)
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    for _, full in ipairs({ name .. "_v2", name }) do
        local ok, v = pcall(get, full)
        v = ok and Plain(v)
        if v then return full, v end
    end
end

function CT.GameNumbers()
    local _, v = GameCVar(GAME_NUMBERS[1])
    if v == nil then return nil end
    return v ~= "0"
end

function CT.SetGameNumbers(on)
    local set = (C_CVar and C_CVar.SetCVar) or SetCVar
    for _, name in ipairs(GAME_NUMBERS) do
        local full = GameCVar(name)
        if full then pcall(set, full, on and "1" or "0") end
    end
end

---------------------------------------------------------------------------
-- Preview
---------------------------------------------------------------------------

local SAMPLES = {
    { "incoming", "WOUND", "", 86, 1 },
    { "outgoing", "WOUND", "", 214, 8 },
    { "status", "SPELL_AURA_START", "Lightning Shield" },
    { "outgoing", "WOUND", "CRITICAL", 1240, 4 },
    { "incoming", "DODGE", "", 0, 1 },
    { "outgoing", "WOUND", "", 97, 1 },
    { "incoming", "HEAL", "", 480, 8 },
    { "status", "SPELL_AURA_START_HARMFUL", "Curse of Weakness" },
    { "outgoing", "WOUND", "", 163, 16 },
    { "incoming", "WOUND", "CRITICAL", 312, 32 },
    { "outgoing", "PARRY", "", 0, 1 },
    { "status", "SPELL_AURA_END", "Lightning Shield" },
}
local SAMPLE_EVERY = 0.35

-- Shows made-up texts in every area that is on, for about `seconds`, whether or not the feature itself is on.
function CT.ShowTest(seconds)
    local a = Cfg().areas
    if not (a.incoming.enabled or a.outgoing.enabled or a.status.enabled) then
        ns.Print("Combat text: all three areas are off. Tick one on the Combat Text tab (/ntk sct).")
        return
    end
    testToken = testToken + 1
    local token = testToken
    testing = true
    ShowAreas()
    local left = math.floor((seconds or 6) / SAMPLE_EVERY)
    local function Next(i)
        if token ~= testToken then return end
        if i > left then
            -- let the last ones finish
            C_Timer.After(5, function()
                if token ~= testToken then return end
                testing = false
                ShowAreas()
            end)
            return
        end
        local s = SAMPLES[(i - 1) % #SAMPLES + 1]
        local ok, err
        if s[1] == "status" then ok, err = pcall(ShowAura, s[2], s[3])
        else ok, err = pcall(Combat, unpack(s)) end
        if not ok then Report("combat text", err) end
        C_Timer.After(SAMPLE_EVERY, function() Next(i + 1) end)
    end
    Next(1)
end
