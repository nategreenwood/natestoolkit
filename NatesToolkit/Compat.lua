-- Nate's Toolkit compatibility layer.
--
-- WoW Forever runs on the modern (Midnight-era) client: in a fight many values handed to addons are
-- "secret" (unit health, aura data). Secret values may be passed on to widgets (SetAlpha, SetText, ...) but
-- must never be compared or branched on. Every read in this file is wrapped so a secret or missing API
-- comes back as nil ("unknown") instead of raising an error.

local ADDON_NAME, ns = ...
ns.ADDON_NAME = ADDON_NAME

local C = {}
ns.C = C

function C.IsSecret(v)
    if type(issecretvalue) ~= "function" then return false end
    local ok, secret = pcall(issecretvalue, v)
    return ok and secret == true
end

-- true / false, or nil when the call failed or the answer is hidden.
function C.Ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    -- a secret must not be compared with anything, not even nil: test for it first
    if not ok or C.IsSecret(v) or v == nil then return nil end
    return v and true or false
end

local function Plain(v)
    if C.IsSecret(v) then return nil end
    return v
end

function C.Meta(field)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if not get then return nil end
    local ok, v = pcall(get, ADDON_NAME, field)
    return ok and v or nil
end

function C.HasTemplate(name)
    if not (C_XMLUtil and C_XMLUtil.GetTemplateInfo) then return nil end
    local ok, info = pcall(C_XMLUtil.GetTemplateInfo, name)
    return ok and info ~= nil
end

---------------------------------------------------------------------------
-- Spells
---------------------------------------------------------------------------

function C.SpellInfo(spell)
    if spell == nil then return nil end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, spell)
        if ok and type(info) == "table" then
            return Plain(info.name), Plain(info.iconID), Plain(info.spellID)
        end
    end
    if GetSpellInfo then
        local ok, name, _, icon, _, _, _, id = pcall(GetSpellInfo, spell)
        if ok then return Plain(name), Plain(icon), Plain(id) end
    end
    return nil
end

function C.SpellName(id)
    local name = C.SpellInfo(id)
    return name
end

function C.SpellIcon(id)
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, tex = pcall(C_Spell.GetSpellTexture, id)
        if ok and Plain(tex) then return tex end
    end
    local _, icon = C.SpellInfo(id)
    return icon
end

-- Spell ID for a name: only resolves spells the character knows (spellbook) on most clients.
function C.SpellIdByName(name)
    local _, _, id = C.SpellInfo(name)
    return id
end

function C.IsKnown(id)
    if type(id) ~= "number" then return false end
    if C.Ask(IsPlayerSpell, id) then return true end
    if C.Ask(IsSpellKnown, id) then return true end
    if C_SpellBook and C_SpellBook.IsSpellKnown and C.Ask(C_SpellBook.IsSpellKnown, id) then return true end
    return false
end

-- usable, noPower — or nil when the client won't say.
function C.IsUsable(id)
    local fn = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
    if type(fn) ~= "function" then return nil end
    local ok, usable, noPower = pcall(fn, id)
    if not ok or C.IsSecret(usable) or usable == nil then return nil end
    if C.IsSecret(noPower) then noPower = nil end
    return usable and true or false, noPower and true or false
end

-- true when the spell is on a real cooldown (not just the global cooldown), false if ready, nil unknown.
function C.OnCooldown(id)
    local start, duration
    if C_Spell and C_Spell.GetSpellCooldown then
        local ok, info = pcall(C_Spell.GetSpellCooldown, id)
        if ok and type(info) == "table" then start, duration = info.startTime, info.duration end
    elseif GetSpellCooldown then
        local ok, s, d = pcall(GetSpellCooldown, id)
        if ok then start, duration = s, d end
    end
    start, duration = Plain(start), Plain(duration)
    if type(start) ~= "number" or type(duration) ~= "number" then return nil end
    if start == 0 or duration <= 1.6 then return false end
    return (start + duration - GetTime()) > 0.2
end

---------------------------------------------------------------------------
-- Player buffs (only readable out of combat on Forever)
---------------------------------------------------------------------------

-- Returns a list of { name, spellId, icon, count, duration, expires } or nil when unreadable.
function C.PlayerBuffs()
    local list = {}
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok then return nil end
            if not a then break end
            local name, id = Plain(a.name), Plain(a.spellId)
            if not name or not id then return nil end -- hidden in combat
            list[#list + 1] = {
                name = name, spellId = id, icon = Plain(a.icon), instance = Plain(a.auraInstanceID),
                count = Plain(a.applications) or 0,
                duration = Plain(a.duration) or 0, expires = Plain(a.expirationTime) or 0,
            }
        end
        return list
    end
    if UnitBuff then
        for i = 1, 40 do
            local ok, name, icon, count, _, duration, expires, _, _, _, id = pcall(UnitBuff, "player", i)
            if not ok then return nil end
            if C.IsSecret(name) or C.IsSecret(id) then return nil end
            if not name then break end
            list[#list + 1] = {
                name = name, spellId = id, icon = Plain(icon), count = Plain(count) or 0,
                duration = Plain(duration) or 0, expires = Plain(expires) or 0,
            }
        end
        return list
    end
    return nil
end

---------------------------------------------------------------------------
-- Target / health
---------------------------------------------------------------------------

function C.HostileTarget()
    if C.Ask(UnitExists, "target") ~= true then return false end
    if C.Ask(UnitIsDead, "target") == true then return false end
    return C.Ask(UnitCanAttack, "player", "target") ~= false
end

local curves = {}
-- A curve the client evaluates against the target's health share: `level` at or below pct, 0 above.
local function CurveFor(pct, level)
    if not (C_CurveUtil and C_CurveUtil.CreateCurve) then return nil end
    local key = pct .. "/" .. level
    if curves[key] then return curves[key] end
    local ok, c = pcall(C_CurveUtil.CreateCurve)
    if not ok or type(c) ~= "table" then return nil end
    if c.SetType and Enum and Enum.LuaCurveType then pcall(c.SetType, c, Enum.LuaCurveType.Linear) end
    local edge = pct / 100
    pcall(c.AddPoint, c, 0, level)
    pcall(c.AddPoint, c, edge, level)
    pcall(c.AddPoint, c, math.min(1, edge + 0.003), 0)
    if edge + 0.003 < 1 then pcall(c.AddPoint, c, 1, 0) end
    curves[key] = c
    return c
end

-- Opacity for "target at or below pct% health". Returns ok, alpha: alpha is a number or a secret value
-- and may only be handed to SetAlpha, never compared. ok is false when it can't be worked out.
function C.TargetHealthAlpha(pct, level)
    local curve = CurveFor(pct, level)
    if curve and type(UnitHealthPercent) == "function" then
        local ok, a = pcall(UnitHealthPercent, "target", false, curve)
        if ok and (C.IsSecret(a) or type(a) == "number") then return true, a end
    end
    local ok1, h = pcall(UnitHealth, "target")
    local ok2, m = pcall(UnitHealthMax, "target")
    if ok1 and ok2 and not C.IsSecret(h) and not C.IsSecret(m) and type(h) == "number"
        and type(m) == "number" and m > 0 then
        return true, (h / m * 100 <= pct) and level or 0
    end
    return false
end

---------------------------------------------------------------------------
-- Action buttons
---------------------------------------------------------------------------

local BAR_PREFIXES = {
    "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarLeftButton",
    "MultiBarRightButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button", "BonusActionButton",
    "OverrideActionBarButton",
}

function C.ActionButtons()
    local list, seen = {}, {}
    local function add(b)
        if type(b) == "table" and not seen[b] and type(b.GetObjectType) == "function" then
            seen[b] = true
            list[#list + 1] = b
        end
    end
    local prefixes = {}
    if ActionButtonUtil and type(ActionButtonUtil.ActionBarButtonNames) == "table" then
        for _, p in ipairs(ActionButtonUtil.ActionBarButtonNames) do prefixes[#prefixes + 1] = p end
    end
    for _, p in ipairs(BAR_PREFIXES) do prefixes[#prefixes + 1] = p end
    for _, prefix in ipairs(prefixes) do
        for i = 1, 12 do add(_G[prefix .. i]) end
    end
    for i = 1, 180 do add(_G["BT4Button" .. i]) end           -- Bartender4
    for i = 1, 180 do add(_G["DominosActionButton" .. i]) end -- Dominos
    return list
end

local function ButtonSlot(button)
    local slot = Plain(rawget(button, "action")) or Plain(rawget(button, "_state_action"))
    if type(slot) ~= "number" and button.GetAttribute then
        local ok, v = pcall(button.GetAttribute, button, "action")
        if ok then slot = Plain(v) end
    end
    if type(slot) ~= "number" and type(ActionButton_GetPagedID) == "function" then
        local ok, v = pcall(ActionButton_GetPagedID, button)
        if ok then slot = Plain(v) end
    end
    return type(slot) == "number" and slot or nil
end

-- Spell ID on an action button (spells and macros), or nil.
function C.ButtonSpell(button)
    local slot = ButtonSlot(button)
    if not slot or type(GetActionInfo) ~= "function" then return nil end
    local ok, kind, id = pcall(GetActionInfo, slot)
    if not ok then return nil end
    kind, id = Plain(kind), Plain(id)
    if kind == "spell" then return id end
    if kind == "macro" and type(GetMacroSpell) == "function" then
        local ok2, spell = pcall(GetMacroSpell, id)
        if ok2 then return Plain(spell) end
    end
    return nil
end

---------------------------------------------------------------------------
-- SipCheck's advice on the nameplate and tooltip line reads the way it's set in SipCheck's options (Look):
-- Drink / OK as an icon, a word or nothing, and the details text after it. SipCheck 2.4 and older have no Look:
-- then the icon, without details.
---------------------------------------------------------------------------

-- for SipCheck 2.4 and older (newer ones hand over their own): water bottle, green tick, yellow ?
ns.SIP_ICONS = {
    DRINK = "Interface\\Icons\\INV_Drink_07",
    OK = "Interface\\RaidFrame\\ReadyCheck-Ready",
    LEARNING = "Interface\\RaidFrame\\ReadyCheck-Waiting",
}

local function SipAPI(name)
    return type(SipCheck) == "table" and type(SipCheck[name]) == "function" and SipCheck[name] or nil
end

-- "icon", "word" or "none", and whether the details show.
function ns.SipStyle()
    local get = SipAPI("GetLook")
    if get then
        local ok, t = pcall(get)
        if ok and type(t) == "table" then
            local look = (t.look == "icon" or t.look == "word" or t.look == "none") and t.look or "icon"
            return look, t.details == true
        end
    end
    return "icon", false
end

function ns.SipIcons()
    return type(SipCheck) == "table" and type(SipCheck.ICONS) == "table" and SipCheck.ICONS or ns.SIP_ICONS
end

-- The icon for advice SipCheck decided itself (DRINK, OK, TIGHT) or LEARNING; nil for CHECK (two icons, the game
-- picks) and COST.
function ns.SipIconFor(a)
    if type(a) ~= "table" or a.kind == "CHECK" then return nil end
    return ns.SipIcons()[a.kind == "TIGHT" and "OK" or a.kind]
end

-- The details, in the words set in SipCheck's options ("~420 mana (8 kills)" by default).
function ns.SipDetails(a)
    local fmt = SipAPI("FormatAdvice")
    if fmt then
        local ok, out = pcall(fmt, a)
        if ok and type(out) == "string" then return out end
    end
    return type(a) == "table" and type(a.text) == "string" and a.text or ""
end

-- Puts an icon on a texture, trimming the border of a spell / item icon.
function ns.SipIcon(tex, path, size)
    tex:SetTexture(path)
    if path:find("\\Icons\\", 1, true) then tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) else tex:SetTexCoord(0, 1, 0, 1) end
    if size then tex:SetSize(size, size) end
end

-- 2.5 to 2.7 kept their own SipCheck text (format, and the word on / off) for the nameplate and the tooltip. The
-- first time a SipCheck with a Look runs, a customised text moves there (SipCheck takes it only while its own Look
-- is untouched) and our copies go.
function ns.SipMoveOldLook()
    local adopt = SipAPI("AdoptLook")
    if not adopt or not ns.db then return end
    local plate = type(ns.db.nameplates) == "table" and ns.db.nameplates.sipcheck
    local lines = type(ns.db.tooltip) == "table" and ns.db.tooltip.lines
    local tip = type(lines) == "table" and lines.sipcheck
    if type(plate) ~= "table" or plate.lookMoved then return end
    local t = {}
    if plate.words == false then t.look = "none" end
    local custom
    if type(plate.format) == "string" and plate.format ~= "~{cost} mana ({source})" then
        custom = plate.format
    elseif type(tip) == "table" and type(tip.format) == "string" and tip.format ~= "Mana: ~{cost} ({source})" then
        custom = tip.format
    end
    if custom then t.format, t.details = custom, custom:match("%S") ~= nil end
    if next(t) then pcall(adopt, t) end
    plate.lookMoved = true
    plate.format, plate.words, plate.look, plate.details = nil, nil, nil, nil
    if type(tip) == "table" then tip.format, tip.words, tip.look, tip.details = nil, nil, nil, nil end
end

---------------------------------------------------------------------------
-- Fonts
---------------------------------------------------------------------------

-- The file of a font setting ("arial", "friz", ...), or nil for "default".
function ns.FontFile(key)
    local list = ns.UF and ns.UF.FONTS
    return list and key and list[key] or nil
end

-- The font picked on the General tab, for text without a font setting of its own (alerts, reminders, totem timers,
-- and combat text set to "General"). fallback: what to use while that is "Default".
function ns.SharedFont(fallback)
    return ns.db and ns.db.general and ns.FontFile(ns.db.general.font) or fallback
end

-- Puts a font on text that keeps its own size and outline (stack counts). path nil: back to how it was made.
function ns.Refont(fs, path)
    pcall(function()
        if not fs.ntkFont then
            if not path then return end
            fs.ntkFont = { fs:GetFont() }
        end
        local was = fs.ntkFont
        if was[1] then fs:SetFont(path or was[1], was[2], was[3] or "") end
    end)
end

-- The same for the countdown numbers the game draws on a cooldown.
function ns.RefontCooldown(cd, path)
    pcall(function()
        for _, region in ipairs({ cd:GetRegions() }) do
            if region:IsObjectType("FontString") then ns.Refont(region, path) end
        end
    end)
end
