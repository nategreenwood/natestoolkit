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
-- SipCheck's advice in your own words (nameplate line and tooltip line)
---------------------------------------------------------------------------

-- Drink / OK as icons: a water bottle for Drink, a green tick for OK, a yellow ? while SipCheck is still learning.
ns.SIP_ICONS = {
    DRINK = "Interface\\Icons\\INV_Drink_07",
    OK = "Interface\\RaidFrame\\ReadyCheck-Ready",
    LEARNING = "Interface\\RaidFrame\\ReadyCheck-Waiting",
}

-- How the verdict shows: "icon", "word" or "none". Before 2.7 there was only the word, on or off (words).
function ns.SipLook(s)
    if type(s) ~= "table" then return "icon" end
    if s.look ~= "icon" and s.look ~= "word" and s.look ~= "none" then
        s.look = s.words == false and "none" or "icon"
    end
    return s.look
end

-- Puts an icon on a texture, trimming the border of a spell / item icon.
function ns.SipIcon(tex, path, size)
    tex:SetTexture(path)
    if path:find("\\Icons\\", 1, true) then tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) else tex:SetTexCoord(0, 1, 0, 1) end
    if size then tex:SetSize(size, size) end
end

-- Placeholders for the text templates, with what each becomes.
ns.SIP_TOKENS = {
    { "{cost}", "expected mana, 420" },
    { "{source}", "where it comes from: 8 kills, guess" },
    { "{need}", "mana wanted with your margin, 504" },
    { "{max}", "your max mana, 1100" },
    { "{percent}", "that share of your max, 46%" },
    { "{name}", "the mob's name" },
}

function ns.SipTokenHelp()
    local parts = {}
    for _, t in ipairs(ns.SIP_TOKENS) do parts[#parts + 1] = t[1] .. " " .. t[2] end
    return table.concat(parts, ", ")
end

-- The advice (SipCheck's table) through a template such as "~{cost} mana ({source})". With no estimate yet the
-- text before the first placeholder is kept and SipCheck's own words follow ("Mana: no kills yet"). An empty
-- template gives "" (the line shows only the Drink / OK word, if that's on). Unknown placeholders stay as typed.
function ns.SipFormat(template, a)
    if type(template) ~= "string" or type(a) ~= "table" then return "" end
    if template:match("^%s*$") then return "" end
    local est = type(a.estimate) == "number" and a.estimate or nil
    if not est then
        local prefix = (template:match("^(.-){") or template):gsub("[%s~]+$", "")
        local words = type(a.text) == "string" and a.text ~= "" and a.text or "no kills yet"
        return prefix ~= "" and (prefix .. " " .. words) or words
    end
    local source = type(a.text) == "string" and a.text:match("%((.+)%)%s*$")
    if not source then
        local n = tonumber(a.kills) or 0
        source = n .. (n == 1 and " kill" or " kills")
        if a.similar then source = "similar mobs, " .. source end
    end
    local want, max = tonumber(a.want), tonumber(a.maxMana)
    local percent = ""
    if type(a.threshold) == "number" and not a.tight then
        percent = math.floor(a.threshold * 100 + 0.5) .. "%"
    elseif want and max and max > 0 then
        percent = math.floor(want / max * 100 + 0.5) .. "%"
    end
    local values = {
        cost = tostring(math.floor(est + 0.5)), source = source,
        need = want and tostring(want) or "", max = max and tostring(max) or "", percent = percent,
        name = type(a.name) == "string" and a.name or "",
    }
    local out = template:gsub("{(%a+)}", function(k) return values[k] end)
    out = out:gsub("%(%s*%)", ""):gsub("%s%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return out
end
