-- Nate's Toolkit proc (aura) alerts.
--
-- Native mode (WoW Forever and other modern clients):
--   Aura data is hidden from addons in combat, but the client will *display* auras for us through a
--   CustomAuraContainerTemplate "AuraContainer". Nate's Toolkit builds one container on the player with one
--   aura group per alert (filter: that alert's spell IDs, at most one frame). The client decides when each
--   group's frame is shown and paints the icon, timer and stack count into it. Because every group belongs
--   to exactly one alert, the frame can carry that alert's name, overlay art, sound and button glows
--   without Nate's Toolkit ever reading the hidden data.
--   Rules (learned from HealBot's and DandersFrames' use of the same widget):
--     * never create, change or enable a container in combat - all rebuilds wait for the end of the fight;
--     * build order: CreateFrame -> anchor -> SetUnit -> AddAuraGroup -> SetEnabled last;
--     * Show/Hide is fine in combat, then poke UpdateAllAuras.
--
-- Fallback mode (no AuraContainer): buffs are scanned on UNIT_AURA and drawn as ordinary beacons.
--
-- Learning: auras are readable out of combat, so Nate's Toolkit matches buffs by name there and remembers new
-- spell IDs (Forever's reworked procs), then rebuilds the container.

local _, ns = ...
local C = ns.C

local A = {}
ns.Auras = A

A.native = nil      -- nil = not probed yet, true/false after
A.groups = 0
A.decos = {}

local container
local spare
local pendingRebuild = false
local shown = true

local function G() return ns.db.general end

function A.Probe()
    if A.native ~= nil then return A.native end
    if ns.InCombat() then return nil end
    -- the native aura widgets live in a load-on-demand Blizzard addon; don't rely on another addon loading it
    if C_AddOns and C_AddOns.IsAddOnLoaded and not C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") then
        pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer")
    end
    local ok, f = pcall(CreateFrame, "AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
    A.native = (ok and type(f) == "table" and type(f.AddAuraGroup) == "function") or false
    if ok and type(f) == "table" then
        pcall(f.Hide, f)
        if A.native then spare = f end
    end
    return A.native
end

---------------------------------------------------------------------------
-- Native container
---------------------------------------------------------------------------

local FLOW = {
    RIGHT = { point = "TOPLEFT",    h = "Right", v = "Down", axis = "Horizontal" },
    LEFT  = { point = "TOPRIGHT",   h = "Left",  v = "Down", axis = "Horizontal" },
    DOWN  = { point = "TOPLEFT",    h = "Right", v = "Down", axis = "Vertical" },
    UP    = { point = "BOTTOMLEFT", h = "Right", v = "Up",   axis = "Vertical" },
}

local function LayoutTable()
    local g = G()
    local size, gap = g.size, g.spacing
    local labelH = g.showName and math.max(12, math.floor(size * 0.24)) + 4 or 0
    local vertical = (g.grow == "UP" or g.grow == "DOWN")
    local step = vertical and (gap + labelH) or gap
    return {
        elementWidth = size, elementHeight = size,
        elementSpacing = step, lineSpacing = step, groupSpacing = step,
        elementSpacingX = gap, elementSpacingY = gap + labelH, gapX = 0,
    }
end

local function MakeInit(alert)
    local size = G().size
    local showTimer = G().showTimer
    local template = C.HasTemplate("DisableUntrustedLayoutScriptsTemplate") and "DisableUntrustedLayoutScriptsTemplate" or nil
    return function(btn)
        local ok, err = pcall(function()
            if btn.sbDone then return end
            btn:SetSize(size, size)
            if btn.SetMouseClickEnabled then pcall(btn.SetMouseClickEnabled, btn, false) end
            if btn.SetMouseMotionEnabled then pcall(btn.SetMouseMotionEnabled, btn, false) end

            local icon = btn:CreateTexture(nil, "ARTWORK")
            icon:SetAllPoints(btn)
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            btn:SetIcon(icon)

            local extra = {}
            if btn.SetDurationCooldown then
                local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
                cd:SetAllPoints(btn)
                cd:SetReverse(true)
                cd:SetDrawEdge(false)
                if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(not showTimer) end
                ns.RefontCooldown(cd, ns.SharedFont())
                btn:SetDurationCooldown(cd)
                extra[#extra + 1] = cd
            end
            if btn.SetApplicationCount then
                local count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
                ns.Refont(count, ns.SharedFont())
                count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
                pcall(btn.SetApplicationCount, btn, count, {})
                extra[#extra + 1] = count
            end

            local deco = ns.Visuals.Decorate(btn, alert, icon, template)
            deco.fadeExtra = extra
            ns.Glow.Attach(deco, alert)
            A.decos[#A.decos + 1] = deco
            btn.sbDone = true
        end)
        if not ok then A.lastError = tostring(err) end
    end
end

local function Retire()
    if not container then return end
    pcall(container.SetEnabled, container, false)
    pcall(container.Hide, container)
    for _, deco in ipairs(A.decos) do ns.Glow.ForgetAttached(deco) end
    wipe(A.decos)
    container = nil
end

local function WantedAlerts()
    local list = {}
    for _, alert in ipairs(ns.alerts) do
        if alert.kind == "aura" and ns.Pref(alert, "enabled") then
            local set, any = ns.AlertIdSet(alert)
            if any then list[#list + 1] = { alert = alert, set = set } end
        end
    end
    return list
end

function A.Rebuild()
    if not ns.db then return end
    if ns.InCombat() then pendingRebuild = true; return end
    pendingRebuild = false

    if A.Probe() ~= true or A.failed then
        Retire()
        A.groups = 0
        A.ScanFallback()
        ns.Visuals.Layout()
        return
    end

    -- Containers can't be destroyed, so only rebuild when something that shapes it changed.
    local list = WantedAlerts()
    local g0 = G()
    local parts = { g0.size, g0.spacing, g0.grow, tostring(g0.showName), tostring(g0.showTimer),
        tostring(g0.glow), g0.glowStyle, g0.font or "default" }
    for _, entry in ipairs(list) do
        local ids = {}
        for id in pairs(entry.set) do ids[#ids + 1] = id end
        table.sort(ids)
        parts[#parts + 1] = entry.alert.key .. ":" .. table.concat(ids, ",") .. ":" .. tostring(ns.Pref(entry.alert, "glow"))
    end
    local signature = table.concat(parts, "|")
    if container and signature == A.signature then
        container:SetAlpha(g0.alpha)
        for _, deco in ipairs(A.decos) do ns.Visuals.StyleDeco(deco) end
        return
    end
    A.signature = signature

    Retire()
    A.groups = #list
    if #list == 0 then ns.Visuals.Layout(); return end

    local f = spare
    spare = nil
    if not f then
        local ok, made = pcall(CreateFrame, "AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
        if not ok then A.lastError = tostring(made); A.failed = true; return A.Rebuild() end
        f = made
    end

    local g = G()
    local flow = FLOW[g.grow] or FLOW.RIGHT
    local built, err = pcall(function()
        f:Hide()
        f:ClearAllPoints()
        f:SetPoint(flow.point, ns.Visuals.anchor, flow.point, 0, 0)
        f:SetSize(g.size, g.size)
        pcall(f.SetFrameStrata, f, "MEDIUM")
        if f.SetMouseClickEnabled then pcall(f.SetMouseClickEnabled, f, false) end
        if f.SetMouseMotionEnabled then pcall(f.SetMouseMotionEnabled, f, false) end
        if f.SetFlowLayoutAnchorPoint then pcall(f.SetFlowLayoutAnchorPoint, f, flow.point) end
        if f.SetFlowLayoutGrowthDirection and AnchorUtil and AnchorUtil.FlowDirection then
            local h, v = AnchorUtil.FlowDirection[flow.h], AnchorUtil.FlowDirection[flow.v]
            if h ~= nil and v ~= nil then pcall(f.SetFlowLayoutGrowthDirection, f, h, v) end
        end
        if f.SetFlowLayoutAxis and AnchorUtil and AnchorUtil.FlowLayoutAxis then
            pcall(f.SetFlowLayoutAxis, f, AnchorUtil.FlowLayoutAxis[flow.axis])
        end
        f:SetUnit("player")
        local layout = LayoutTable()
        for i, entry in ipairs(list) do
            f:AddAuraGroup("spellbeacon" .. i, "HELPFUL", {
                maxFrameCount = 1,
                initializeFrame = MakeInit(entry.alert),
                layout = layout,
                candidateFilters = { includeSpellIDs = entry.set },
            })
        end
        f:SetEnabled(true)
    end)
    if not built then
        pcall(f.Hide, f)
        A.lastError = tostring(err)
        A.failed = true -- use the fallback for the rest of this session
        ns.Print("native aura display unavailable (" .. A.lastError .. "); using the fallback.")
        return A.Rebuild()
    end
    container = f
    f:SetAlpha(g.alpha)
    A.SetShown(shown)
    ns.Visuals.Layout()
end

function A.SetShown(show)
    shown = show
    if not container then return end
    pcall(show and container.Show or container.Hide, container)
    if show then pcall(container.UpdateAllAuras, container) end
end

---------------------------------------------------------------------------
-- Fallback scanner (clients without AuraContainer)
---------------------------------------------------------------------------

function A.ScanFallback()
    if container or not ns.db or ns.Visuals.IsTesting() then return end
    local buffs = C.PlayerBuffs()
    if not buffs then return end -- unreadable right now; keep what is shown
    for _, alert in ipairs(ns.alerts) do
        if alert.kind == "aura" then
            local found
            if ns.Pref(alert, "enabled") then
                local set = ns.AlertIdSet(alert)
                for _, b in ipairs(buffs) do
                    if set[b.spellId] or tContains(alert.names, b.name) then found = b; break end
                end
            end
            if found then
                ns.Visuals.ShowBeacon(alert, {
                    icon = found.icon, count = found.count, order = 10,
                    start = found.duration > 0 and (found.expires - found.duration) or nil,
                    duration = found.duration > 0 and found.duration or nil,
                })
                ns.Glow.Set(alert.key, alert.glow, ns.Pref(alert, "glow"))
            else
                ns.Visuals.HideBeacon(alert)
                ns.Glow.Set(alert.key, nil, false)
            end
        end
    end
end

---------------------------------------------------------------------------
-- Learning spell IDs by name (out of combat)
---------------------------------------------------------------------------

function A.Learn()
    if not ns.db or ns.InCombat() then return end
    local buffs = C.PlayerBuffs()
    if not buffs then return end
    local changed = false
    for _, alert in ipairs(ns.alerts) do
        if alert.kind == "aura" or alert.kind == "buff" then
            local set = ns.AlertIdSet(alert)
            for _, b in ipairs(buffs) do
                if not set[b.spellId] and tContains(alert.names, b.name) then
                    ns.db.learned[alert.key] = ns.db.learned[alert.key] or {}
                    ns.db.learned[alert.key][b.spellId] = true
                    changed = true
                    if ns.debug then ns.Print("learned " .. b.name .. " = " .. b.spellId) end
                end
            end
        end
    end
    if changed then
        if A.native and not A.failed then A.Rebuild() end
        if ns.Reminders and ns.Reminders.Rebuild then ns.Reminders.Rebuild() end
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

ns.On("UNIT_AURA", function(_, unit)
    if unit ~= "player" then return end
    if not container then A.ScanFallback() end
    if not ns.InCombat() then A.Learn() end
end)

ns.On("PLAYER_REGEN_ENABLED", function()
    if pendingRebuild then A.Rebuild() end
    A.Learn()
end)

ns.On("PLAYER_ENTERING_WORLD", function()
    A.Learn()
    if container then A.SetShown(shown) end
end)

function A.Reload()
    A.Rebuild()
    if container then container:SetAlpha(G().alpha) end
end
