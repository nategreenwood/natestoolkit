-- Nate's Toolkit core: saved settings, the alert list for this character, the event hub and slash commands.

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
    glow       = true,       -- glow action buttons for alerts (buff reminders have their own switch)
    glowStyle  = "blizzard", -- blizzard | border
    combatOnly = false,
    executePct = 20,
    look       = "modern",   -- modern (flat, thin borders) | classic (Blizzard-style ring and bars); Theme.lua
    -- font: the General tab's font, a key of UF.FONTS. Not here, so ns.InitFont can tell it was never set.
}

ns.REMINDER_DEFAULTS = {
    enabled      = true,
    size         = 40,
    spacing      = 8,
    grow         = "RIGHT",
    showActive   = false,      -- also show buffs that are up (timer, charges)
    showNames    = true,
    expireWarn   = 60,         -- seconds; warn when a buff is about to run out (0 = off)
    sound        = true,       -- sound when a buff drops (out of combat)
    glow         = true,       -- glow the button that recasts it
    when         = "always",   -- always | combat | nocombat
    hideResting  = false,
    hideMounted  = true,
    untracked    = "show",     -- in combat with no working watch: show (live icon over the reminder) | hide
}

ns.ANCHOR_DEFAULTS = {
    alerts    = { "CENTER", "UIParent", "CENTER", 0, 160 },
    art       = { "CENTER", "UIParent", "CENTER", 0, 30 },
    reminders = { "CENTER", "UIParent", "CENTER", 0, -240 },
    totems    = { "CENTER", "UIParent", "CENTER", -300, -260 },
    sctIncoming = { "CENTER", "UIParent", "CENTER", -230, 0 },
    sctOutgoing = { "CENTER", "UIParent", "CENTER", 230, 0 },
    sctStatus   = { "CENTER", "UIParent", "CENTER", 0, 270 },
}

local DB_VERSION = 4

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
    DEFAULT_CHAT_FRAME:AddMessage("|cff40c0ffNate's|r |cffffd200Toolkit|r: " .. tostring(msg))
end

-- Errors are caught so one problem can't break the rest, but each distinct one is reported once in chat.
local reported = {}
function ns.Report(where, err)
    local msg = tostring(err)
    if reported[msg] then return end
    reported[msg] = true
    ns.Print("|cffff5555error (" .. tostring(where) .. "): " .. msg .. "|r")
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
        if not ok then ns.Report(event, err) end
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
    for _, mod in ipairs({ ns.Visuals, ns.Glow, ns.Auras, ns.Reactive, ns.Reminders, ns.Nameplates, ns.TargetInfo,
        ns.Attack, ns.Tooltip, ns.CombatText, ns.Bags }) do
        if mod and mod.Reload then
            local ok, err = pcall(mod.Reload)
            if not ok then ns.Report("reload", err) end
        end
    end
    if ns.RefreshOptions then ns.RefreshOptions() end
end

-- One lock for everything that can be dragged: the alert, overlay-art, buff-reminder, totem and combat text boxes
-- and the attack indicator. (Unit frames move with Alt + drag or in their editor.)
function ns.SetLocked(locked)
    ns.db.general.locked = locked and true or false
    ns.Reload()
    ns.Print(ns.db.general.locked and "Positions locked."
        or "Positions unlocked: drag the blue boxes, then /ntk lock. Right-click a box for its options.")
end

function ns.ResetPositions()
    for k, v in pairs(ns.ANCHOR_DEFAULTS) do ns.db.anchors[k] = CopyDefaults(v, {}) end
    if ns.Attack and ns.Attack.ResetPosition then ns.Attack.ResetPosition() end
    if ns.BagWindow then ns.BagWindow.ResetPosition() end
    ns.Reload()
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

-- Custom alerts for a class, sorted by name: { {key, name, kind}, ... }
function ns.CustomList(class)
    local list = {}
    for key, def in pairs(ns.db.custom) do
        if not class or def.class == class or def.class == "ALL" then list[#list + 1] = def end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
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
    NatesToolkitDB = NatesToolkitDB or {}
    local db = NatesToolkitDB
    db.version = db.version or DB_VERSION
    db.general = CopyDefaults(ns.GENERAL_DEFAULTS, db.general or {})
    db.anchors = db.anchors or {}
    for k, v in pairs(ns.ANCHOR_DEFAULTS) do
        if type(db.anchors[k]) ~= "table" then db.anchors[k] = CopyDefaults(v, {}) end
    end
    db.reminders = CopyDefaults(ns.REMINDER_DEFAULTS, db.reminders or {})
    if db.version < 2 then
        -- 1.1.0 showed buffs that are up by default, which made reminders look stuck on screen
        db.reminders.showActive = false
        db.version = 2
    end
    db.alerts  = db.alerts or {}
    db.custom  = db.custom or {}
    db.learned = db.learned or {}
    db.attack  = db.attack or {}
    ns.db = db
    if ns.Attack and ns.Attack.Init then ns.Attack.Init() end
    if ns.UF and ns.UF.Init then ns.UF.Init() end
    if ns.Nameplates and ns.Nameplates.Init then ns.Nameplates.Init() end
    if ns.TargetInfo and ns.TargetInfo.Init then ns.TargetInfo.Init() end
    if ns.Tooltip and ns.Tooltip.Init then ns.Tooltip.Init() end
    if ns.CombatText and ns.CombatText.Init then ns.CombatText.Init() end
    if ns.Bags then ns.Bags.Init() end
    if db.version < 3 then
        ns.MigrateV3(db)
        db.version = 3
    end
    if db.version < 4 then
        -- 2.7 (DB version 4): everyone gets the modern look once; the General tab switches back to classic
        if ns.Theme then pcall(ns.Theme.WriteLook, "modern") end
        db.version = 4
    end
    ns.InitFont(db)
end)

-- Up to 2.10.0 the General tab's font covered the unit frames, nameplates and tooltips only, each with its own
-- setting. If those agree on a font, that's the one picked, so the rest of the text now follows it.
function ns.InitFont(db)
    if db.general.font ~= nil then return end
    local font = db.unitframes.font or "default"
    local same = font == (db.nameplates.style.font or "default") and font == (db.tooltip.font or "default")
    db.general.font = same and font or "default"
end

-- One font for all the addon's text on the game screen (the General tab). The editors can still change one part.
function ns.SetSharedFont(font)
    local db = ns.db
    db.general.font = font
    db.unitframes.font, db.nameplates.style.font, db.tooltip.font = font, font, font
    db.combattext.font = "default" -- follows general.font
end

-- The font everything uses, or nil while the parts differ.
function ns.GetSharedFont()
    local db = ns.db
    local font = db.general.font or "default"
    local ct = db.combattext.font or "default"
    for _, home in ipairs({ db.unitframes, db.nameplates.style, db.tooltip }) do
        if (home.font or "default") ~= font then return nil end
    end
    if ct ~= "default" and ct ~= font then return nil end
    return font
end

-- 2.4 (DB version 3) put each setting in one place. Older settings carry over:
--   * the attack indicator's own lock (attack.locked) joins the one lock (general.locked); if either was
--     unlocked, things stay unlocked so they can be placed and locked again;
--   * General's button-glow switch used to switch buff-reminder glows off too; reminders now have their own,
--     so it starts off where the General one was off;
--   * the nameplate master switch (nameplates.enabled) is gone: if it was off, each nameplate feature it covered
--     is switched off instead. The key stays, always true, because the SipCheck line still reads it.
function ns.MigrateV3(db)
    local atk = db.attack
    if type(atk) == "table" and atk.locked ~= nil then
        if atk.locked == false then db.general.locked = false end
        atk.locked = nil
    end
    if db.general.glow == false and type(db.reminders) == "table" then db.reminders.glow = false end
    local np = db.nameplates
    if type(np) == "table" and np.enabled == false then
        for _, k in ipairs({ "debuffs", "buffs", "execute", "interrupt", "combo", "totems", "sipcheck" }) do
            if type(np[k]) == "table" then np[k].enabled = false end
        end
        if type(np.players) == "table" then np.players.title, np.players.guild = false, false end
        np.enabled = true
    end
end

ns.On("PLAYER_LOGIN", function()
    ns.Reload()
    ns.Print("v" .. ns.VERSION .. " loaded. |cffffd200/ntk|r for options.")
end)

---------------------------------------------------------------------------
-- Test mode and diagnostics
---------------------------------------------------------------------------

function ns.Test(seconds)
    if ns.Visuals and ns.Visuals.ShowTest then ns.Visuals.ShowTest(seconds or 6) end
    if ns.Glow and ns.Glow.ShowTest then ns.Glow.ShowTest(seconds or 6) end
    if ns.Reminders and ns.Reminders.ShowTest then ns.Reminders.ShowTest(seconds or 6) end
    if ns.Attack and ns.Attack.StartTest then ns.Attack.StartTest(seconds or 6) end
    if ns.CombatText and ns.db.combattext.enabled then ns.CombatText.ShowTest(seconds or 6) end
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
    ns.Print("alerts:")
    for _, a in ipairs(ns.alerts) do
        if not a.reminder then
            local state
            if a.kind == "aura" then
                local _, any = ns.AlertIdSet(a)
                state = any and "watching" or "|cffffaa00waiting to learn its ID (see it once out of combat)|r"
            else
                state = ns.Reactive and ns.Reactive.KnownId(a) and "known" or "|cff888888not learned|r"
            end
            ns.Print(string.format("  %s %s [%s%s] %s", ns.Pref(a, "enabled") and "+" or "-", a.name, a.kind,
                a.custom and ", custom" or "", state))
        end
    end
    if ns.Reminders and ns.Reminders.StatusLines then
        for _, line in ipairs(ns.Reminders.StatusLines()) do ns.Print(line) end
    end
end

function ns.ListBuffs()
    local buffs = C.PlayerBuffs()
    if not buffs then
        ns.Print("Buffs can't be read right now (in combat). Try again out of combat.")
        return
    end
    ns.Print("Your buffs (add one with /ntk add <ID>):")
    for _, b in ipairs(buffs) do ns.Print(string.format("  %s  |cffffd200%d|r", b.name, b.spellId)) end
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local function Help()
    ns.Print("Commands:")
    ns.Print("  /ntk - options")
    ns.Print("  /ntk test - preview alerts, button glows, buff reminders, the attack indicator and combat text")
    ns.Print("  /ntk frames - unit frame editor")
    ns.Print("  /ntk tips - tooltip editor")
    ns.Print("  /ntk plates - nameplate editor")
    ns.Print("  /ntk sct [on | off | test] - scrolling combat text: options, switch, preview")
    ns.Print("  /ntk bags [on | off | sort | reset | options] - your bags in one window")
    ns.Print("  /ntk lock | unlock - lock or move everything you can drag")
    ns.Print("  /ntk reset - put everything back in its default place")
    ns.Print("  /ntk add <spell name or ID> - add a proc alert")
    ns.Print("  /ntk addreactive <spell> - add a 'usable now' alert")
    ns.Print("  /ntk addreminder <spell> - add a buff reminder")
    ns.Print("  /ntk custom - list the alerts you added")
    ns.Print("  /ntk remove <name or number> - remove one of them")
    ns.Print("  /ntk buffs - your buffs and their spell IDs")
    ns.Print("  /ntk status - what Nate's Toolkit can see on this client")
    ns.Print("  /ntk dots - DoTs tracked on your target and focus, and the range mark")
    ns.Print("  /ntk sctprobe [seconds] - test what this client tells addons in a fight (for combat text)")
    ns.Print("  /aa - attack indicator options")
end

SLASH_NATESTOOLKIT1 = "/ntk"
SLASH_NATESTOOLKIT2 = "/natestoolkit"
-- the addon's old name (SpellBeacon) keeps working
SLASH_NATESTOOLKIT3 = "/beacon"
SLASH_NATESTOOLKIT4 = "/sbeacon"
SLASH_NATESTOOLKIT5 = "/spellbeacon"
SlashCmdList.NATESTOOLKIT = function(input)
    if not ns.db then return end
    local cmd, arg = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "" or cmd == "options" or cmd == "config" then
        ns.OpenOptions("general")
    elseif cmd == "test" then
        ns.Test(6)
    elseif cmd == "frames" or cmd == "uf" then
        if ns.UFEditor then ns.UFEditor.Open() end
    elseif cmd == "tips" or cmd == "tip" or cmd == "tooltip" or cmd == "tooltips" then
        if ns.TooltipEditor then ns.TooltipEditor.Open() end
    elseif cmd == "plates" or cmd == "plate" or cmd == "np" or cmd == "nameplates" then
        if ns.PlateEditor then ns.PlateEditor.Open() end
    elseif cmd == "lock" or cmd == "unlock" then
        ns.SetLocked(cmd == "lock")
    elseif cmd == "add" or cmd == "addproc" or cmd == "addreactive" then
        local name, err = ns.AddCustom(arg, cmd == "addreactive" and "usable" or "aura")
        ns.Print(name and ("Added " .. name .. ".") or err)
    elseif cmd == "addreminder" then
        local name, err = ns.AddCustom(arg, "buff")
        ns.Print(name and ("Added the reminder " .. name .. ".") or err)
    elseif cmd == "custom" or cmd == "remove" then
        local list = ns.CustomList()
        if cmd == "remove" and arg ~= "" then
            local n = tonumber(arg)
            local target = n and list[n]
            if not target then
                for _, def in ipairs(list) do
                    if def.name:lower() == arg:lower() then target = def; break end
                end
            end
            if target then
                ns.RemoveCustom(target.key)
                ns.Print("Removed " .. target.name .. ".")
            else
                ns.Print("You haven't added an alert called '" .. arg .. "'. /ntk custom lists them.")
            end
            return
        end
        if #list == 0 then ns.Print("You haven't added any alerts.") return end
        ns.Print("Alerts you added (remove one with /ntk remove <number>):")
        for i, def in ipairs(list) do
            ns.Print(string.format("  %d. %s [%s, %s]", i, def.name,
                def.kind == "buff" and "reminder" or def.kind == "usable" and "reactive" or "proc", def.class))
        end
    elseif cmd == "buffs" then
        ns.ListBuffs()
    elseif cmd == "status" then
        ns.Status()
    elseif cmd == "dots" or cmd == "range" then
        if ns.TargetInfo then ns.TargetInfo.Status() end
    elseif cmd == "sct" then
        local what = arg:lower()
        if what == "on" or what == "off" then
            ns.db.combattext.enabled = what == "on"
            ns.Reload()
            ns.Print("Scrolling combat text " .. what .. ".")
        elseif what == "test" then
            ns.CombatText.ShowTest(6)
        else
            ns.OpenOptions("combattext")
        end
    elseif cmd == "bags" or cmd == "bag" then
        if ns.Bags then ns.Bags.Command(arg) end
    elseif cmd == "sctprobe" then
        if ns.CombatProbe then ns.CombatProbe.Command(arg) end
    elseif cmd == "reset" then
        ns.ResetPositions()
        ns.Print("Everything is back in its default place.")
    elseif cmd == "debug" then
        ns.debug = not ns.debug
        ns.Print("Debug " .. (ns.debug and "on." or "off."))
    else
        Help()
    end
end
