-- Nate's Toolkit reactive and execute alerts.
--   usable:  the game unlocks the ability (Overpower, Revenge, Riposte, ...). C_Spell.IsSpellUsable is still
--            answered in combat, so these are plain show/hide with sound, timer-less icon and button glow.
--   execute: the enemy is at or below a share of its health. Health is hidden from addons in a fight, so the
--            client evaluates a curve against it and the result goes straight into SetAlpha: the alert is
--            "shown" whenever you have a hostile target, but only visible in the execute range.

local _, ns = ...
local C = ns.C

local R = {}
ns.Reactive = R

local knownIds = {}   -- alert key -> spell id the character knows (or false)
local active = {}     -- alert key -> true while shown

local function G() return ns.db.general end

function R.KnownId(alert)
    local cached = knownIds[alert.key]
    if cached ~= nil then return cached or nil end
    local found = false
    for _, id in ipairs(alert.ids) do
        if C.IsKnown(id) then found = id end -- later entries are higher ranks
    end
    if not found then
        local id = C.SpellIdByName(alert.name)
        if type(id) == "number" then found = id end
    end
    knownIds[alert.key] = found
    return found or nil
end

local function Off(alert)
    if active[alert.key] then
        active[alert.key] = nil
        ns.Visuals.HideBeacon(alert)
    end
    ns.Glow.Set(alert.key, nil, false)
end

local function UpdateUsable(alert)
    local id = R.KnownId(alert)
    if not id then return Off(alert) end
    local usable, noPower = C.IsUsable(id)
    local open = (usable == true or noPower == true) and C.OnCooldown(id) ~= true
    if open then
        active[alert.key] = true
        ns.Visuals.ShowBeacon(alert, { icon = C.SpellIcon(id), order = 20 })
        ns.Glow.Set(alert.key, alert.glow, ns.Pref(alert, "glow"))
    else
        Off(alert)
    end
end

local function UpdateExecute(alert)
    local id = R.KnownId(alert)
    if not id or not C.HostileTarget() then return Off(alert) end
    local pct = alert.pct or G().executePct
    if alert.pct == 20 then pct = G().executePct end
    local ok, alpha = C.TargetHealthAlpha(pct, 1)
    if not ok then return Off(alert) end
    active[alert.key] = true
    ns.Visuals.ShowBeacon(alert, { icon = C.SpellIcon(id), order = 90, alpha = alpha, hasAlpha = true, silent = true })
    ns.Glow.Set(alert.key, alert.glow, ns.Pref(alert, "glow"), alpha, true)
end

function R.Update(force)
    if not ns.db or ns.Visuals.IsTesting() then return end
    for _, alert in ipairs(ns.alerts) do
        if alert.kind == "usable" or alert.kind == "execute" then
            if not ns.Pref(alert, "enabled") then
                Off(alert)
            elseif alert.kind == "usable" then
                UpdateUsable(alert)
            else
                UpdateExecute(alert)
            end
        end
    end
end

function R.Reload()
    wipe(knownIds)
    for key in pairs(active) do
        local alert = ns.alertsByKey[key]
        if not alert then active[key] = nil end
    end
    R.Update(true)
end

-- Events that can open or close a window
for _, e in ipairs({ "SPELL_UPDATE_USABLE", "ACTIONBAR_UPDATE_USABLE", "SPELL_UPDATE_COOLDOWN",
    "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "UNIT_POWER_FREQUENT" }) do
    ns.On(e, function() R.Update() end)
end
ns.On("UNIT_HEALTH", function(_, unit) if unit == "target" then R.Update() end end)
ns.On("SPELLS_CHANGED", function() wipe(knownIds); R.Update() end)
ns.On("LEARNED_SPELL_IN_TAB", function() wipe(knownIds); R.Update() end)

-- A light heartbeat in combat: some windows (Overpower, Victory Rush) close on a timer.
local ticker = CreateFrame("Frame")
local acc = 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.25 then return end
    acc = 0
    if next(active) or ns.InCombat() then R.Update() end
end)
