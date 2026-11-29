-- SpellBeacon buff reminders: a HUD of buffs you should keep up (Lightning Shield, Battle Shout, Arcane
-- Intellect, poisons, ...).
--
-- Out of combat buffs are readable, so a reminder shows when the buff is missing (red, "MISSING", sound,
-- button glow), when it is about to run out (yellow countdown) and - if wanted - while it is up.
--
-- In combat Forever hides buff data. Each buff reminder therefore draws its red "missing" look underneath,
-- and a native aura container (the same widget Auras.lua uses) paints the live buff - icon, timer and
-- charges - on top of it. While the buff is up the native icon covers the reminder; when it drops, the
-- client removes the native icon and the red reminder shows through. No hidden value is ever read.

local _, ns = ...
local C = ns.C

local R = {}
ns.Reminders = R

local slots = {}      -- alert key -> slot frame
local order = {}      -- keys of the reminders in use, in display order
local pending = false
local testing, testToken = false, 0

local function RD() return ns.db.reminders end

R.anchor = ns.Visuals.MakeAnchor("reminders", "Buff reminders", 40, 40)

---------------------------------------------------------------------------
-- What the character can use
---------------------------------------------------------------------------

local function PlayerLevel()
    local ok, lvl = pcall(UnitLevel, "player")
    if ok and not C.IsSecret(lvl) and type(lvl) == "number" then return lvl end
    return 0
end

local function HasWeapon(slot)
    local ok, id = pcall(GetInventoryItemID, "player", slot)
    if not ok or C.IsSecret(id) or not id then return false end
    if slot == 16 then return true end
    local getInfo = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not getInfo then return true end
    local ok2, _, _, _, _, _, classID = pcall(getInfo, id)
    return ok2 and classID == 2 -- off hand holds a weapon (not a shield or off-hand item)
end

function R.Known(alert)
    if alert.custom then return true end
    if alert.minLevel and PlayerLevel() < alert.minLevel then return false end
    if alert.kind == "weapon" then
        if not alert.cast then return true end
        for _, name in ipairs(alert.cast) do
            if C.SpellIdByName(name) then return true end
        end
        return false
    end
    for _, id in ipairs(alert.ids) do
        if C.IsKnown(id) then return true end
    end
    for _, name in ipairs(alert.cast or alert.names) do
        if C.SpellIdByName(name) then return true end
    end
    return false
end

local function SpellIconFor(alert)
    if alert.kind == "weapon" then
        local ok, tex = pcall(GetInventoryItemTexture, "player", alert.slot)
        if ok and not C.IsSecret(tex) and tex then return tex end
    end
    for _, name in ipairs(alert.cast or alert.names or {}) do
        local _, icon = C.SpellInfo(name)
        if icon then return icon end
    end
    for _, id in ipairs(alert.ids or {}) do
        local icon = C.SpellIcon(id)
        if icon then return icon end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

---------------------------------------------------------------------------
-- Reading state (returns nil when the client won't say)
---------------------------------------------------------------------------

local function WeaponEnchant(slot)
    if type(GetWeaponEnchantInfo) ~= "function" then return nil end
    local ok, hasMH, mhExp, mhCharges, _, hasOH, ohExp, ohCharges = pcall(GetWeaponEnchantInfo)
    if not ok then return nil end
    local has, exp, charges = hasMH, mhExp, mhCharges
    if slot == 17 then has, exp, charges = hasOH, ohExp, ohCharges end
    if C.IsSecret(has) then return nil end
    if not has then return false end
    if C.IsSecret(exp) or type(exp) ~= "number" then exp = nil end
    if C.IsSecret(charges) or type(charges) ~= "number" then charges = nil end
    return true, { remaining = exp and exp / 1000, count = charges }
end

local function FindBuff(alert, buffs)
    local set = ns.AlertIdSet(alert)
    for _, b in ipairs(buffs) do
        if set[b.spellId] or tContains(alert.names, b.name) then
            local remaining = (b.expires and b.expires > 0) and (b.expires - GetTime()) or nil
            return { icon = b.icon, count = b.count, remaining = remaining,
                start = b.duration > 0 and (b.expires - b.duration) or nil,
                duration = b.duration > 0 and b.duration or nil }
        end
    end
end

---------------------------------------------------------------------------
-- Slot frames
---------------------------------------------------------------------------

local function FormatTime(s)
    if not s then return "" end
    if s >= 120 then return math.floor(s / 60 + 0.5) .. "m" end
    return string.format("%d:%02d", math.floor(s / 60), math.floor(s % 60))
end

local function NewSlot()
    local f = CreateFrame("Frame", nil, R.anchor)
    f:Hide()

    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0, 0, 0, 0.7)

    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT", 1, -1)
    f.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    f.cd:SetAllPoints(f.icon)
    f.cd:SetReverse(true)
    f.cd:SetDrawEdge(false)
    f.cd:Hide()

    f.red = f:CreateTexture(nil, "OVERLAY", nil, 1)
    f.red:SetAllPoints(f.icon)
    f.red:SetColorTexture(1, 0.05, 0.05, 0.45)
    f.red:SetBlendMode("ADD")
    pcall(function()
        local ag = f.red:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(0.2); a:SetDuration(0.6); a:SetSmoothing("IN_OUT")
        f.redPulse = ag
    end)

    f.edges = {}
    for i = 1, 4 do f.edges[i] = f:CreateTexture(nil, "OVERLAY", nil, 2) end
    local e = f.edges
    e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(2)
    e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(2)
    e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(2)
    e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(2)

    f.missing = f:CreateFontString(nil, "OVERLAY")
    f.missing:SetPoint("CENTER", 0, 0)
    f.missing:SetText("MISSING")

    f.count = f:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    f.count:SetPoint("BOTTOMRIGHT", -2, 2)

    f.label = f:CreateFontString(nil, "OVERLAY")
    f.label:SetPoint("TOP", f, "BOTTOM", 0, -2)
    f.label:SetWordWrap(false)
    return f
end

local function StyleSlot(f)
    local rd = RD()
    local size = rd.size
    f:SetSize(size, size)
    local font = GameFontNormal:GetFont()
    f.missing:SetFont(font, math.max(7, math.floor(size * 0.2)), "OUTLINE")
    f.label:SetFont(font, math.max(8, math.floor(size * 0.24)), "OUTLINE")
    f.label:SetWidth(size + rd.spacing + 24)
end

local function EdgeColor(f, r, g, b)
    for _, e in ipairs(f.edges) do e:SetColorTexture(r, g, b, 1) end
end

-- state: "missing" | "present" | "expiring" | "combat"
local function SetState(f, state, info)
    local rd = RD()
    local alert = f.alert
    local missingLook = (state == "missing" or state == "combat")
    f.icon:SetTexture((info and info.icon) or SpellIconFor(alert))
    f.icon:SetDesaturated(state == "missing")
    f.red:SetShown(missingLook)
    f.missing:SetShown(missingLook)
    if f.redPulse then
        if missingLook then f.redPulse:Play() else f.redPulse:Stop() end
    end
    if missingLook then EdgeColor(f, 1, 0.1, 0.1)
    elseif state == "expiring" then EdgeColor(f, 1, 0.82, 0.1)
    else EdgeColor(f, 0.3, 0.3, 0.3) end

    if not missingLook and info and info.start and info.duration then
        f.cd:SetCooldown(info.start, info.duration)
        f.cd:Show()
    else
        f.cd:Hide()
    end
    f.count:SetText((not missingLook and info and info.count and info.count > 1) and info.count or "")

    f.label:SetShown(rd.showNames or state == "expiring")
    if state == "missing" then
        f.label:SetText(alert.name)
        f.label:SetTextColor(1, 0.25, 0.25)
    elseif state == "expiring" then
        f.label:SetText(alert.name .. " " .. FormatTime(info and info.remaining))
        f.label:SetTextColor(1, 0.82, 0.1)
    else
        f.label:SetText(alert.name)
        f.label:SetTextColor(1, 1, 1)
    end
    f.state = state
end

---------------------------------------------------------------------------
-- Native cover (in-combat display of the live buff)
---------------------------------------------------------------------------

local function CoverInit(size)
    return function(btn)
        pcall(function()
            if btn.sbDone then return end
            btn:SetSize(size, size)
            if btn.SetMouseClickEnabled then pcall(btn.SetMouseClickEnabled, btn, false) end
            if btn.SetMouseMotionEnabled then pcall(btn.SetMouseMotionEnabled, btn, false) end
            local bg = btn:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints(btn)
            bg:SetColorTexture(0, 0, 0, 1) -- opaque: hides the red reminder underneath while the buff is up
            local icon = btn:CreateTexture(nil, "ARTWORK")
            icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
            icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            btn:SetIcon(icon)
            if btn.SetDurationCooldown then
                local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
                cd:SetAllPoints(icon)
                cd:SetReverse(true)
                cd:SetDrawEdge(false)
                btn:SetDurationCooldown(cd)
            end
            if btn.SetApplicationCount then
                local count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
                count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
                pcall(btn.SetApplicationCount, btn, count, {})
            end
            btn.sbDone = true
        end)
    end
end

-- Built out of combat only (native containers can't be created or changed in a fight).
local function BuildCover(f)
    f.coverable = false
    if f.alert.kind ~= "buff" or not ns.Auras or ns.Auras.Probe() ~= true or ns.Auras.failed then return end
    local set, any = ns.AlertIdSet(f.alert)
    if not any then return end
    local size = RD().size
    local ids = {}
    for id in pairs(set) do ids[#ids + 1] = id end
    table.sort(ids)
    local sig = size .. ":" .. table.concat(ids, ",")
    if f.cover and f.coverSig == sig then f.coverable = true; return end
    if f.cover then
        pcall(f.cover.SetEnabled, f.cover, false)
        pcall(f.cover.Hide, f.cover)
        f.cover = nil
    end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, f, "CustomAuraContainerTemplate")
    if not ok or type(c) ~= "table" then return end
    local built = pcall(function()
        c:Hide()
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        c:SetSize(size, size)
        local okL, level = pcall(f.GetFrameLevel, f)
        if okL and not C.IsSecret(level) and type(level) == "number" then c:SetFrameLevel(level + 10) end
        if c.SetMouseClickEnabled then pcall(c.SetMouseClickEnabled, c, false) end
        if c.SetMouseMotionEnabled then pcall(c.SetMouseMotionEnabled, c, false) end
        if c.SetFlowLayoutAnchorPoint then pcall(c.SetFlowLayoutAnchorPoint, c, "TOPLEFT") end
        c:SetUnit("player")
        c:AddAuraGroup("spellbeaconreminder", "HELPFUL", {
            maxFrameCount = 1,
            initializeFrame = CoverInit(size),
            layout = { elementWidth = size, elementHeight = size, elementSpacing = 0, lineSpacing = 0,
                groupSpacing = 0, elementSpacingX = 0, elementSpacingY = 0, gapX = 0 },
            candidateFilters = { includeSpellIDs = set },
        })
        c:SetEnabled(true)
        c:Show()
    end)
    if not built then pcall(c.Hide, c); return end
    f.cover, f.coverSig, f.coverable = c, sig, true
    pcall(c.UpdateAllAuras, c)
end

---------------------------------------------------------------------------
-- Layout, sound, glow
---------------------------------------------------------------------------

local function Layout()
    local rd = RD()
    local size, gap = rd.size, rd.spacing
    local labelH = rd.showNames and (math.max(8, math.floor(size * 0.24)) + 6) or 0
    local point, dx, dy = "TOPLEFT", size + gap, 0
    if rd.grow == "LEFT" then point, dx, dy = "TOPRIGHT", -(size + gap), 0
    elseif rd.grow == "UP" then point, dx, dy = "BOTTOMLEFT", 0, size + gap + labelH
    elseif rd.grow == "DOWN" then point, dx, dy = "TOPLEFT", 0, -(size + gap + labelH) end
    local i = 0
    for _, key in ipairs(order) do
        local f = slots[key]
        if f and f:IsShown() then
            f:ClearAllPoints()
            f:SetPoint(point, R.anchor, point, dx * i, dy * i)
            i = i + 1
        end
    end
end

local lastSound = 0
local function DropSound(alert)
    if not RD().sound or not ns.Pref(alert, "sound") then return end
    local now = GetTime()
    if now - lastSound < 1 then return end
    lastSound = now
    local s = ns.SoundById(ns.db.general.soundKey)
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT[s.kit]) or s.id, "Master")
end

local function SetGlow(alert, on)
    ns.Glow.Set("reminder:" .. alert.key, alert.glow, on and RD().glow and ns.Pref(alert, "glow"))
end

local function ShowSlot(f)
    if not f:IsShown() then
        f:Show()
        if f.cover then pcall(f.cover.UpdateAllAuras, f.cover) end
    end
end

---------------------------------------------------------------------------
-- Update
---------------------------------------------------------------------------

local function HiddenNow()
    local rd = RD()
    if not rd.enabled then return true end
    if not ns.db.general.locked then return false end -- unlocked: show so the HUD can be placed
    local inCombat = ns.InCombat()
    if rd.when == "combat" and not inCombat then return true end
    if rd.when == "nocombat" and inCombat then return true end
    if rd.hideResting and C.Ask(IsResting) == true then return true end
    if rd.hideMounted and C.Ask(IsMounted) == true then return true end
    if C.Ask(UnitIsDeadOrGhost, "player") == true then return true end
    return false
end

function R.Update()
    if not ns.db or testing then return end
    local rd = RD()
    if HiddenNow() then
        for _, key in ipairs(order) do
            local f = slots[key]
            f:Hide()
            SetGlow(f.alert, false)
        end
        return
    end

    local buffs = C.PlayerBuffs() -- nil while hidden (in combat)
    for _, key in ipairs(order) do
        local f = slots[key]
        local alert = f.alert
        local present, info
        if alert.kind == "weapon" then
            present, info = WeaponEnchant(alert.slot)
        elseif buffs then
            info = FindBuff(alert, buffs)
            present = info ~= nil
        end

        if present == nil then
            -- can't tell: buffs show their live state through the native cover; others keep their last look
            if alert.kind == "buff" and f.coverable then
                SetState(f, "combat")
                ShowSlot(f)
            elseif f.state == nil then
                f:Hide()
            end
        elseif present then
            local remaining = info and info.remaining
            local expiring = rd.expireWarn > 0 and remaining and remaining > 0 and remaining <= rd.expireWarn
            if expiring then
                SetState(f, "expiring", info)
                ShowSlot(f)
            elseif rd.showActive then
                SetState(f, "present", info)
                ShowSlot(f)
            else
                f:Hide()
            end
            SetGlow(alert, false)
            f.lastPresent = true
        else
            if f.lastPresent == true then DropSound(alert) end
            SetState(f, "missing")
            ShowSlot(f)
            SetGlow(alert, true)
            f.lastPresent = false
        end
    end
    Layout()
end

function R.Rebuild()
    if not ns.db then return end
    if ns.InCombat() then pending = true; return end
    pending = false
    local rd = RD()
    ns.Visuals.PlaceAnchor(R.anchor)
    R.anchor:SetSize(rd.size, rd.size)

    local wanted = {}
    for _, alert in ipairs(ns.alerts) do
        if alert.reminder and rd.enabled and ns.Pref(alert, "enabled") and R.Known(alert)
            and (alert.kind ~= "weapon" or HasWeapon(alert.slot)) then
            wanted[#wanted + 1] = alert
        end
    end
    local keep = {}
    wipe(order)
    for _, alert in ipairs(wanted) do
        local f = slots[alert.key] or NewSlot()
        slots[alert.key] = f
        f.alert = alert
        keep[alert.key] = true
        order[#order + 1] = alert.key
        StyleSlot(f)
        BuildCover(f)
    end
    for key, f in pairs(slots) do
        if not keep[key] then
            f:Hide()
            SetGlow(f.alert, false)
        end
    end
    R.Update()
end

R.Reload = R.Rebuild

---------------------------------------------------------------------------
-- Preview
---------------------------------------------------------------------------

function R.ShowTest(seconds)
    if not RD().enabled then return end
    testToken = testToken + 1
    local token = testToken
    testing = true
    wipe(order)
    local n = 0
    for _, alert in ipairs(ns.alerts) do
        if alert.reminder and ns.Pref(alert, "enabled") then
            local f = slots[alert.key] or NewSlot()
            slots[alert.key] = f
            f.alert = alert
            StyleSlot(f)
            order[#order + 1] = alert.key
            n = n + 1
            SetState(f, n == 2 and "expiring" or "missing", n == 2 and { remaining = 42 } or nil)
            f:Show()
        end
    end
    Layout()
    C_Timer.After(seconds, function()
        if token ~= testToken then return end
        testing = false
        R.Rebuild()
    end)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

ns.On("UNIT_AURA", function(_, unit) if unit == "player" then R.Update() end end)
ns.On("UNIT_INVENTORY_CHANGED", function(_, unit) if unit == "player" then R.Update() end end)
ns.On("PLAYER_EQUIPMENT_CHANGED", function() R.Rebuild() end)
ns.On("PLAYER_LEVEL_UP", function() C_Timer.After(1, R.Rebuild) end)
ns.On("SPELLS_CHANGED", function() R.Rebuild() end)
ns.On("PLAYER_REGEN_DISABLED", function() R.Update() end)
ns.On("PLAYER_REGEN_ENABLED", function() if pending then R.Rebuild() else R.Update() end end)
ns.On("PLAYER_UPDATE_RESTING", function() R.Update() end)
ns.On("PLAYER_MOUNT_DISPLAY_CHANGED", function() R.Update() end)
ns.On("PLAYER_DEAD", function() R.Update() end)
ns.On("PLAYER_ALIVE", function() R.Update() end)
ns.On("PLAYER_UNGHOST", function() R.Update() end)

-- Countdown and weapon-enchant expiry tick once a second
local ticker = CreateFrame("Frame")
local acc = 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 1 then return end
    acc = 0
    if ns.db and #order > 0 then R.Update() end
end)
