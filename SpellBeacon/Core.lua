-- SpellBeacon core: saved settings, the alert list for this character, the event hub and slash commands.

local ADDON_NAME, ns = ...
local C = ns.C

ns.VERSION = C.Meta("Version") or ""

ns.GENERAL_DEFAULTS = {
    locked     = true,
    size       = 56,         -- alert icon size (px)
    spacing    = 20,
    grow       = "RIGHT",    -- RIGHT | LEFT | UP | DOWN
    duration   = 0,          -- max seconds an alert stays on screen; 0 = while the proc lasts
    alpha      = 1,
    showName   = true,
    showTimer  = true,
    ring       = true,       -- golden proc ring around the icon
    pop        = true,       -- pop-in animation
    sound      = true,
    soundKey   = "raidwarning",
    art        = true,       -- Retail-style overlay art around the screen centre
    artScale   = 1,
    artAlpha   = 0.75,
    glow       = true,       -- glow action buttons
    glowStyle  = "blizzard", -- blizzard | border
    combatOnly = false,
    executePct = 20,
}

ns.REMINDER_DEFAULTS = {
    enabled      = true,
    size         = 40,
    spacing      = 8,
    grow         = "RIGHT",
    showActive   = true,       -- also show buffs that are up (timer, charges); always on in combat
    showNames    = true,
    expireWarn   = 60,         -- seconds; warn when a buff is about to run out (0 = off)
    sound        = true,       -- sound when a buff drops (out of combat)
    glow         = true,       -- glow the button that recasts it
    when         = "always",   -- always | combat | nocombat
    hideResting  = false,
    hideMounted  = true,
}

ns.ANCHOR_DEFAULTS = {
    alerts    = { "CENTER", "UIParent", "CENTER", 0, 160 },
    art       = { "CENTER", "UIParent", "CENTER", 0, 30 },
    reminders = { "CENTER", "UIParent", "CENTER", 0, -240 },
}

local DB_VERSION = 1

local function CopyDefaults(src, dst)
    for k, v in pairs(src) do
        if dst[k] == nil then
            if type(v) == "table" then dst[k] = CopyDefaults(v, {}) else dst[k] = v end
        end
    end
    return dst
end
ns.CopyDefaults = CopyDefaults

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff40c0ffSpell|r|cffffd200Beacon|r: " .. tostring(msg))
end

---------------------------------------------------------------------------
-- Event hub (modules register handlers with ns.On)
---------------------------------------------------------------------------

local hub = CreateFrame("Frame")
local handlers = {}

function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        hub:RegisterEvent(event)
    end
    table.insert(handlers[event], fn)
end

hub:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], event, ...)
        if not ok and ns.debug then ns.Print("|cffff5555" .. event .. ": " .. tostring(err) .. "|r") end
    end
end)

function ns.InCombat()
    return C.Ask(InCombatLockdown) == true or C.Ask(UnitAffectingCombat, "player") == true
end

---------------------------------------------------------------------------
-- Alerts for this character
---------------------------------------------------------------------------

ns.alerts = {}       -- ordered list of normalized alerts for the player's class
ns.alertsByKey = {}

local function Normalize(def, isCustom)
    local a = {}
    for k, v in pairs(def) do a[k] = v end
    a.custom = isCustom or nil
    a.names = a.names or { a.name }
    a.ids = a.ids or {}
    if not a.glow and (a.kind == "usable" or a.kind == "execute") then a.glow = { a.name } end
    if not a.glow and (a.kind == "buff" or a.kind == "weapon") then a.glow = a.cast or (a.kind == "buff" and a.names) end
    a.reminder = (a.kind == "buff" or a.kind == "weapon") or nil
    a.glow = a.glow or {}
    return a
end

-- Per-alert user settings with defaults.
function ns.Pref(alert, field)
    local p = ns.db.alerts[alert.key]
    if p and p[field] ~= nil then return p[field] end
    if field == "enabled" then return not alert.off end
    return true -- sound, glow, art
end

function ns.SetPref(alert, field, value)
    ns.db.alerts[alert.key] = ns.db.alerts[alert.key] or {}
    ns.db.alerts[alert.key][field] = value
end

-- Every spell ID an aura alert should match: listed IDs, IDs learned by name, and the spellbook ID of the name.
function ns.AlertIdSet(alert)
    local set, any = {}, false
    for _, id in ipairs(alert.ids) do set[id] = true; any = true end
    local learned = ns.db.learned[alert.key]
    if learned then for id in pairs(learned) do set[id] = true; any = true end end
    for _, name in ipairs(alert.names) do
        local id = C.SpellIdByName(name)
        if type(id) == "number" then set[id] = true; any = true end
    end
    return set, any
end

function ns.AlertsForClass(class)
    local list = {}
    for _, def in ipairs(ns.DEFAULT_ALERTS[class] or {}) do list[#list + 1] = Normalize(def) end
    for _, def in ipairs(ns.DEFAULT_REMINDERS[class] or {}) do list[#list + 1] = Normalize(def) end
    for _, def in pairs(ns.db.custom) do
        if def.class == class or def.class == "ALL" then list[#list + 1] = Normalize(def, true) end
    end
    return list
end

function ns.BuildAlerts()
    local _, class = UnitClass("player")
    ns.playerClass = class
    ns.alerts = ns.AlertsForClass(class)
    wipe(ns.alertsByKey)
    for _, a in ipairs(ns.alerts) do ns.alertsByKey[a.key] = a end
end

-- Re-apply everything after a settings change.
function ns.Reload()
    if not ns.db then return end
    ns.BuildAlerts()
    for _, mod in ipairs({ ns.Visuals, ns.Glow, ns.Auras, ns.Reactive, ns.Reminders }) do
        if mod and mod.Reload then
            local ok, err = pcall(mod.Reload)
            if not ok and ns.debug then ns.Print("reload: " .. tostring(err)) end
        end
    end
    if ns.RefreshOptions then ns.RefreshOptions() end
end

---------------------------------------------------------------------------
-- Custom alerts
---------------------------------------------------------------------------

-- Adds a custom alert from a spell name or ID. kind = "aura" | "usable" | "buff" (reminder).
function ns.AddCustom(input, kind)
    input = strtrim(input or "")
    if input == "" then return nil, "Type a spell name or ID first." end
    local id = tonumber(input)
    local name, _, resolved = C.SpellInfo(id or input)
    name = name or input
    id = id or resolved
    local key = "custom_" .. kind .. "_" .. name:lower():gsub("[^%w]", "")
    if ns.db.custom[key] then return nil, name .. " is already in your list." end
    ns.db.custom[key] = {
        key = key, kind = kind, name = name, ids = id and { id } or {},
        class = ns.playerClass or "ALL",
        note = (kind == "aura" and "Your custom proc.") or (kind == "buff" and "Your custom buff reminder.")
            or "Your custom reactive ability.",
    }
    ns.Reload()
    return name
end

function ns.RemoveCustom(key)
    ns.db.custom[key] = nil
    ns.db.alerts[key] = nil
    ns.db.learned[key] = nil
    ns.Reload()
end

---------------------------------------------------------------------------
-- Sound
---------------------------------------------------------------------------

function ns.SoundById(key)
    for _, s in ipairs(ns.SOUNDS) do if s.key == key then return s end end
    return ns.SOUNDS[1]
end

local lastSound = 0
function ns.PlayAlertSound(alert)
    local g = ns.db.general
    if not g.sound or (alert and not ns.Pref(alert, "sound")) then return end
    local now = GetTime()
    if now - lastSound < 0.4 then return end -- several alerts at once make one sound
    lastSound = now
    local s = ns.SoundById(g.soundKey)
    local kit = (SOUNDKIT and SOUNDKIT[s.kit]) or s.id
    pcall(PlaySound, kit, "Master")
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------

ns.On("ADDON_LOADED", function(_, name)
    if name ~= ADDON_NAME then return end
    SpellBeaconDB = SpellBeaconDB or {}
    local db = SpellBeaconDB
    db.version = db.version or DB_VERSION
    db.general = CopyDefaults(ns.GENERAL_DEFAULTS, db.general or {})
    db.anchors = db.anchors or {}
    for k, v in pairs(ns.ANCHOR_DEFAULTS) do
        if type(db.anchors[k]) ~= "table" then db.anchors[k] = CopyDefaults(v, {}) end
    end
    db.reminders = CopyDefaults(ns.REMINDER_DEFAULTS, db.reminders or {})
    db.alerts  = db.alerts or {}
    db.custom  = db.custom or {}
    db.learned = db.learned or {}
    db.attack  = db.attack or {}
    ns.db = db
    if ns.Attack and ns.Attack.Init then ns.Attack.Init() end
end)

ns.On("PLAYER_LOGIN", function()
    ns.Reload()
    ns.Print("v" .. ns.VERSION .. " loaded - |cffffd200/beacon|r for options.")
end)

---------------------------------------------------------------------------
-- Test mode and diagnostics
---------------------------------------------------------------------------

function ns.Test(seconds)
    if ns.Visuals and ns.Visuals.ShowTest then ns.Visuals.ShowTest(seconds or 6) end
    if ns.Glow and ns.Glow.ShowTest then ns.Glow.ShowTest(seconds or 6) end
    if ns.Reminders and ns.Reminders.ShowTest then ns.Reminders.ShowTest(seconds or 6) end
end

function ns.Status()
    local yes = function(v) return v and "|cff40ff40yes|r" or "|cffff4040no|r" end
    ns.Print("v" .. ns.VERSION .. ", class " .. tostring(ns.playerClass) .. ", " .. #ns.alerts .. " alerts")
    ns.Print("native aura display: " .. yes(ns.Auras and ns.Auras.native) ..
        (ns.Auras and ns.Auras.groups and (" (" .. ns.Auras.groups .. " groups)") or "") ..
        (ns.Auras and ns.Auras.lastError and (" |cffff8080" .. ns.Auras.lastError .. "|r") or ""))
    ns.Print("secret values: " .. yes(type(issecretvalue) == "function") ..
        ", health curves: " .. yes(C_CurveUtil and C_CurveUtil.CreateCurve) ..
        ", IsSpellUsable: " .. yes((C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell) ..
        ", proc glow template: " .. yes(C.HasTemplate("ActionButtonSpellAlertTemplate")))
    for _, a in ipairs(ns.alerts) do
        local state
        if a.kind == "aura" or a.kind == "buff" then
            local _, any = ns.AlertIdSet(a)
            state = any and "watching" or "|cffffaa00waiting to learn its ID (see it once out of combat)|r"
            if a.kind == "buff" and ns.Reminders and not ns.Reminders.Known(a) then state = "|cff888888not learned|r" end
        elseif a.kind == "weapon" then
            state = ns.Reminders and ns.Reminders.Known(a) and "watching weapon" or "|cff888888not available|r"
        else
            state = ns.Reactive and ns.Reactive.KnownId(a) and "known" or "|cff888888not learned|r"
        end
        ns.Print(string.format("  %s %s [%s] %s", ns.Pref(a, "enabled") and "+" or "-", a.name, a.kind, state))
    end
end

function ns.ListBuffs()
    local buffs = C.PlayerBuffs()
    if not buffs then
        ns.Print("Buffs can't be read right now (in combat). Try again out of combat.")
        return
    end
    ns.Print("Your buffs (add one with /beacon add <ID>):")
    for _, b in ipairs(buffs) do ns.Print(string.format("  %s  |cffffd200%d|r", b.name, b.spellId)) end
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local function Help()
    ns.Print("/beacon - options")
    ns.Print("/beacon test - preview alerts, button glows and buff reminders")
    ns.Print("/beacon lock | unlock - move the alert and overlay anchors")
    ns.Print("/beacon add <spell name or ID> - add a custom proc (buff) alert")
    ns.Print("/beacon addreactive <spell> - add a custom 'usable now' alert")
    ns.Print("/beacon buffs - list your current buffs with IDs")
    ns.Print("/beacon status - what SpellBeacon can see on this client")
    ns.Print("/beacon reset - reset positions")
    ns.Print("/aa - attack indicator options")
end

SLASH_SPELLBEACON1 = "/beacon"
SLASH_SPELLBEACON2 = "/spellbeacon"
SLASH_SPELLBEACON3 = "/sbeacon"
SlashCmdList.SPELLBEACON = function(input)
    if not ns.db then return end
    local cmd, arg = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "" or cmd == "options" or cmd == "config" then
        ns.OpenOptions("general")
    elseif cmd == "test" then
        ns.Test(6)
    elseif cmd == "lock" or cmd == "unlock" then
        ns.db.general.locked = (cmd == "lock")
        ns.Reload()
        ns.Print(cmd == "lock" and "anchors locked" or "anchors unlocked - drag the boxes, then /beacon lock")
    elseif cmd == "add" or cmd == "addreactive" then
        local name, err = ns.AddCustom(arg, cmd == "add" and "aura" or "usable")
        ns.Print(name and ("added " .. name) or err)
    elseif cmd == "buffs" then
        ns.ListBuffs()
    elseif cmd == "status" then
        ns.Status()
    elseif cmd == "reset" then
        for k, v in pairs(ns.ANCHOR_DEFAULTS) do ns.db.anchors[k] = CopyDefaults(v, {}) end
        ns.Reload()
        ns.Print("positions reset")
    elseif cmd == "debug" then
        ns.debug = not ns.debug
        ns.Print("debug " .. (ns.debug and "on" or "off"))
    else
        Help()
    end
end
