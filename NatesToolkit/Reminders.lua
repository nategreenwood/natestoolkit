-- Nate's Toolkit buff reminders: a HUD of buffs you should keep up (Lightning Shield, Battle Shout, Arcane
-- Intellect, poisons, ...).
--
-- Out of combat buffs are readable, so a reminder shows when the buff is missing (red, "MISSING", sound,
-- button glow), when it is about to run out (yellow countdown) and - if wanted - while it is up.
--
-- In combat Forever hides buff data. For every buff reminder Nate's Toolkit keeps a native aura container
-- (the widget Auras.lua uses) that watches just that buff. The client shows its one frame while the buff
-- is up and hides it when the buff is gone. Nate's Toolkit never reads the hidden data; it only notices the
-- frame appearing and disappearing (OnShow / OnHide of a frame of its own inside it) and uses that to
-- know "up" or "gone". The same frame also paints the live buff (timer, charges) when "show buffs that are
-- up" is on. Whether that watch works is tracked per reminder (f.watching); a reminder without it falls
-- back to drawing its red look underneath the native icon, so a buff that drops in a fight always shows.

local _, ns = ...
local C = ns.C

local R = {}
ns.Reminders = R

local slots = {}      -- alert key -> slot frame
local order = {}      -- keys of the reminders in use, in display order
local seen = {}       -- alert key -> true/false from the native frame's show/hide (nil = unknown)
local pending = false
local testing, testToken = false, 0
local updateQueued = false

R.sentinelWorks = false

local function RD() return ns.db.reminders end
local function Report(where, err) if ns.Report then ns.Report(where, err) end end

R.anchor = ns.Visuals.MakeAnchor("reminders", "Buff reminders", 40, 40, "reminders")

-- Native containers live here (not inside the slots) so hiding a slot never hides them: their show/hide
-- must only ever mean "buff up / buff gone". Their visibility to the eye is controlled with alpha.
local coverHost = CreateFrame("Frame", nil, UIParent)
coverHost:SetSize(1, 1)
coverHost:SetPoint("CENTER")
coverHost:SetFrameStrata("MEDIUM")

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
R.HasWeapon = HasWeapon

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
-- Reading state (nil = the client won't say)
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
R.WeaponEnchant = WeaponEnchant

local function FindBuff(alert, buffs)
    local set = ns.AlertIdSet(alert)
    for _, b in ipairs(buffs) do
        if set[b.spellId] or tContains(alert.names, b.name) then
            local remaining = (b.expires and b.expires > 0) and (b.expires - GetTime()) or nil
            return { icon = b.icon, count = b.count, remaining = remaining, instance = b.instance, spellId = b.spellId,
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

-- The reminder's look (background, icon, red pulse, edges, MISSING) drawn on `host`.
local function BuildLook(host, t)
    t.bg = host:CreateTexture(nil, "BACKGROUND")
    t.bg:SetAllPoints()
    t.bg:SetColorTexture(0, 0, 0, 0.7)

    t.icon = host:CreateTexture(nil, "ARTWORK")
    t.icon:SetPoint("TOPLEFT", 1, -1)
    t.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    t.red = host:CreateTexture(nil, "OVERLAY", nil, 1)
    t.red:SetAllPoints(t.icon)
    t.red:SetColorTexture(1, 0.05, 0.05, 0.45)
    t.red:SetBlendMode("ADD")
    pcall(function()
        local ag = t.red:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(0.2); a:SetDuration(0.6); a:SetSmoothing("IN_OUT")
        t.redPulse = ag
    end)

    t.edges = {}
    for i = 1, 4 do t.edges[i] = host:CreateTexture(nil, "OVERLAY", nil, 2) end
    local e = t.edges
    e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(2)
    e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(2)
    e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(2)
    e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(2)

    -- font strings get a template so they have a font before any SetText (modern clients error otherwise)
    t.missing = host:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    t.missing:SetPoint("CENTER", 0, 0)
    t.missing:SetTextColor(1, 1, 1)
    t.missing:SetText("MISSING")
    return t
end

local function NewSlot()
    local f = CreateFrame("Frame", nil, R.anchor)
    f:Hide()

    -- the normal look
    f.body = CreateFrame("Frame", nil, f)
    f.body:SetAllPoints()
    BuildLook(f.body, f)

    f.cd = CreateFrame("Cooldown", nil, f.body, "CooldownFrameTemplate")
    f.cd:SetAllPoints(f.icon)
    f.cd:SetReverse(true)
    f.cd:SetDrawEdge(false)
    f.cd:Hide()

    f.count = f.body:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    f.count:SetPoint("BOTTOMRIGHT", -2, 2)

    -- The in-combat look. It sits in a clipping frame the size of the slot, anchored to the right edge of
    -- the native container watching this buff. The client sizes that container to its contents: one icon
    -- wide while the buff is up, which pushes this look out of the clip (invisible); about zero when the
    -- buff is gone, which brings it into view. No hidden value is ever read.
    f.clip = CreateFrame("Frame", nil, f)
    f.clip:SetAllPoints()
    f.clip:SetClipsChildren(true)
    f.track = CreateFrame("Frame", nil, f.clip)
    f.track:SetPoint("TOPLEFT", f, "TOPLEFT")
    f.track:Hide()
    f.track.look = BuildLook(f.track, {})
    for _, e in ipairs(f.track.look.edges) do e:SetColorTexture(1, 0.1, 0.1, 1) end
    f.track.look.icon:SetDesaturated(true)

    f.label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.label:SetPoint("TOP", f, "BOTTOM", 0, -2)
    f.label:SetWordWrap(false)
    return f
end

local function StyleSlot(f)
    local rd = RD()
    local size = rd.size
    f:SetSize(size, size)
    f.track:SetSize(size, size)
    local font = ns.SharedFont(ns.Theme.Modern() and ns.Theme.FONT or GameFontNormal:GetFont())
    ns.Refont(f.count, ns.SharedFont())
    ns.RefontCooldown(f.cd, ns.SharedFont())
    f.missing:SetFont(font, math.max(7, math.floor(size * 0.2)), "OUTLINE")
    f.track.look.missing:SetFont(font, math.max(7, math.floor(size * 0.2)), "OUTLINE")
    f.label:SetFont(font, math.max(8, math.floor(size * 0.24)), "OUTLINE")
    f.label:SetWidth(size + rd.spacing + 24)
end

local function EdgeColor(f, r, g, b)
    for _, e in ipairs(f.edges) do e:SetColorTexture(r, g, b, 1) end
end

local function SetCoverAlpha(f, a)
    if f.cover then pcall(f.cover.SetAlpha, f.cover, a) end
end

-- state: "missing" | "present" | "expiring" | "combat" (unknown: red look under the native icon)
local function SetState(f, state, info)
    local rd = RD()
    local alert = f.alert
    f.body:Show()
    f.track:Hide()
    if f.track.look.redPulse then f.track.look.redPulse:Stop() end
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
    elseif ns.Theme.Modern() then EdgeColor(f, 0, 0, 0)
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
    -- the native icon is only meant to be seen while the buff is up (or when we can't tell)
    SetCoverAlpha(f, (state == "present" or state == "expiring" or state == "combat") and 1 or 0)
    f.state = state
end

-- In combat: the clipped look that the native container's size shows or hides (see NewSlot).
local function SetTracked(f)
    if f.state ~= "tracked" then
        f.track.look.icon:SetTexture(SpellIconFor(f.alert))
        f.body:Hide()
        f.label:Hide() -- it isn't clipped, so it would show while the buff is up
        f.track:Show()
        if f.track.look.redPulse then f.track.look.redPulse:Play() end
        SetCoverAlpha(f, 0)
    end
    f.state = "tracked"
end

---------------------------------------------------------------------------
-- Native watcher per buff reminder
---------------------------------------------------------------------------

local lastSound = 0
local function DropSound(alert)
    if not RD().sound or not ns.Pref(alert, "sound") then return end
    local now = GetTime()
    if now - lastSound < 1 then return end
    lastSound = now
    local s = ns.SoundById(ns.db.general.soundKey)
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT[s.kit]) or s.id, "Master")
end

local function QueueUpdate()
    if updateQueued then return end
    updateQueued = true
    C_Timer.After(0, function()
        updateQueued = false
        R.Update()
    end)
end

-- What actually happens to each reminder's watch, kept in the saved variables (NatesToolkitDB.diag) so it
-- can be read after a session: how attaching went and how many show/hide reports came in and out of combat.
function R.Diag(key, field, value)
    if not ns.db then return end
    ns.db.diag = ns.db.diag or {}
    local d = ns.db.diag[key] or {}
    ns.db.diag[key] = d
    if value == nil then d[field] = (d[field] or 0) + 1 else d[field] = value end
    d.when = date and date("%Y-%m-%d %H:%M") or nil
end

-- The native frame for `key` appeared (buff up) or disappeared (buff gone).
local function Seen(key, up)
    R.Diag(key, (ns.InCombat() and "combat" or "idle") .. (up and "Show" or "Hide"))
    local f = slots[key]
    if not f or f.retired then return end
    if not up and not coverHost:IsVisible() then return end -- whole UI hidden (Alt-Z), not the buff
    R.sentinelWorks = true
    if seen[key] == true and not up and ns.InCombat() then DropSound(f.alert) end
    seen[key] = up
    QueueUpdate()
end

local function CoverInit(size, key)
    return function(btn)
        local ok, err = pcall(function()
            if btn.sbDone then return end
            btn:SetSize(size, size)
            if btn.SetMouseClickEnabled then pcall(btn.SetMouseClickEnabled, btn, false) end
            if btn.SetMouseMotionEnabled then pcall(btn.SetMouseMotionEnabled, btn, false) end
            local bg = btn:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints(btn)
            bg:SetColorTexture(0, 0, 0, 1) -- opaque: covers the red look underneath while the buff is up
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
                ns.RefontCooldown(cd, ns.SharedFont())
                btn:SetDurationCooldown(cd)
            end
            if btn.SetApplicationCount then
                local count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
                ns.Refont(count, ns.SharedFont())
                count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
                pcall(btn.SetApplicationCount, btn, count, {})
            end
            btn.sbDone = true -- the look is done; never build it twice even if the sentinel below fails
            -- our own frame inside the native one: its show/hide tells us the buff came or went.
            -- The client won't let scripts be set on frames inside a native aura button ("blocked by
            -- secret aspects"), so give it its scripts first, while it's ours, then move it inside.
            local sentinel = CreateFrame("Frame", nil, coverHost)
            sentinel:Hide()
            sentinel:SetSize(1, 1)
            sentinel:SetScript("OnShow", function() Seen(key, true) end)
            sentinel:SetScript("OnHide", function() Seen(key, false) end)
            local f = slots[key]
            local moved, perr = pcall(sentinel.SetParent, sentinel, btn)
            R.Diag(key, "attach", moved and (ns.InCombat() and "ok (in combat)" or "ok") or ("blocked: " .. tostring(perr)))
            if moved then
                if f then f.watching = true end
                pcall(sentinel.SetPoint, sentinel, "CENTER", btn, "CENTER")
                pcall(sentinel.Show, sentinel) -- fires OnShow: the buff is up
            else
                -- can't watch this one: in combat it shows its red look under the native icon instead
                if f then f.watching = false end
                R.watchBlocked = true
                sentinel:SetScript("OnShow", nil)
                sentinel:SetScript("OnHide", nil)
            end
        end)
        if not ok then Report("reminder display", err) end
    end
end

-- Built out of combat only (native containers can't be created or changed in a fight).
local function BuildCover(f)
    f.coverable = false
    if f.alert.kind ~= "buff" or not ns.Auras or ns.Auras.Probe() ~= true or ns.Auras.failed then return end
    local set, any = ns.AlertIdSet(f.alert)
    if not any then return end
    local key = f.alert.key
    local size = RD().size
    local ids = {}
    for id in pairs(set) do ids[#ids + 1] = id end
    table.sort(ids)
    local sig = size .. ":" .. (ns.db.general.font or "default") .. ":" .. table.concat(ids, ",")
    if f.cover and f.coverSig == sig then
        f.coverable = true
        f.cover:ClearAllPoints()
        f.cover:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        return
    end
    if f.cover then
        f.retired = true -- ignore the hide events of the old one
        pcall(f.cover.SetEnabled, f.cover, false)
        pcall(f.cover.Hide, f.cover)
        f.cover = nil
        f.retired = nil
    end
    seen[key] = nil
    f.watching = nil -- set once the new container's frame has its sentinel
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, coverHost, "CustomAuraContainerTemplate")
    if not ok or type(c) ~= "table" then return end
    local built, err = pcall(function()
        c:Hide()
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        c:SetSize(1, 1) -- provisional; the client sizes it to its contents on every layout pass
        local okL, level = pcall(f.GetFrameLevel, f)
        if okL and not C.IsSecret(level) and type(level) == "number" then c:SetFrameLevel(level + 10) end
        if c.SetMouseClickEnabled then pcall(c.SetMouseClickEnabled, c, false) end
        if c.SetMouseMotionEnabled then pcall(c.SetMouseMotionEnabled, c, false) end
        if c.SetFlowLayoutAnchorPoint then pcall(c.SetFlowLayoutAnchorPoint, c, "TOPLEFT") end
        c:SetUnit("player")
        c:AddAuraGroup("spellbeaconreminder", "HELPFUL", {
            maxFrameCount = 1,
            initializeFrame = CoverInit(size, key),
            -- 2 px wider than the slot, so a buff that's up pushes the in-combat look fully out of view
            layout = { elementWidth = size + 2, elementHeight = size, elementSpacing = 0, lineSpacing = 0,
                groupSpacing = 0, elementSpacingX = 0, elementSpacingY = 0, gapX = 0 },
            candidateFilters = { includeSpellIDs = set },
        })
        c:SetEnabled(true)
        c:SetAlpha(0)
        c:Show()
    end)
    if not built then
        pcall(c.Hide, c)
        Report("reminder watcher", err)
        return
    end
    f.cover, f.coverSig, f.coverable = c, sig, true
    -- the in-combat look rides the container's right edge
    f.track:ClearAllPoints()
    local okA, errA = pcall(f.track.SetPoint, f.track, "TOPLEFT", c, "TOPRIGHT", 0, 0)
    f.trackAnchored = okA
    if not okA then
        f.track:SetPoint("TOPLEFT", f, "TOPLEFT")
        R.Diag(key, "trackAnchor", "blocked: " .. tostring(errA))
    end
    f.sampleSince = nil
    pcall(c.UpdateAllAuras, c)
end

---------------------------------------------------------------------------
-- Checking the container-size trick out of combat
---------------------------------------------------------------------------

-- The trick only works if the client really sizes the container to its contents. That's checked out of
-- combat, where buffs are readable: the container must be about one icon wide while the buff is up and
-- about zero while it's gone. Only once both have been seen (and nothing contradicted them) is the trick
-- used in combat. The result is kept in the saved variables, since it depends on the client, not on you.
local function TrackStats()
    ns.db.diag = ns.db.diag or {}
    local t = ns.db.diag._track or { full = 0, empty = 0, bad = 0 }
    ns.db.diag._track = t
    return t
end

function R.TrackVerified()
    if not ns.db then return false end
    local t = TrackStats()
    return t.full > 0 and t.empty > 0 and t.bad * 10 <= t.full + t.empty
end

local function SampleTrack(f, present)
    if not (f.coverable and f.trackAnchored and f.cover) then return end
    local now = GetTime()
    if f.samplePresent ~= present or not f.sampleSince then
        f.samplePresent, f.sampleSince = present, now
        return
    end
    if now - f.sampleSince < 1.5 or now - (f.lastSample or 0) < 5 then return end -- settled, and not too often
    f.lastSample = now
    local ok, w = pcall(f.cover.GetWidth, f.cover)
    local t = TrackStats()
    if not ok or C.IsSecret(w) or type(w) ~= "number" then
        t.unreadable = (t.unreadable or 0) + 1
        return
    end
    local size = RD().size
    local good
    if present then good = w >= size * 0.95 else good = w < size * 0.2 end
    local field = good and (present and "full" or "empty") or "bad"
    if t[field] < 1000 then t[field] = t[field] + 1 end
    if not good then t.lastBad = string.format("%s, width %.1f, size %d", present and "up" or "gone", w, size) end
end

---------------------------------------------------------------------------
-- Layout and glow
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

local function SetGlow(alert, on)
    ns.Glow.Set("reminder:" .. alert.key, alert.glow, on and RD().glow and ns.Pref(alert, "glow"), nil, nil, true)
end

local function Hide(f)
    f:Hide()
    SetCoverAlpha(f, 0)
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

-- In combat: ask the game about the exact buff seen before the fight (its aura instance), or its spell ID
-- (a recast mid-fight gets a new instance). true = up, false = gone, nil = can't tell.
-- An empty answer is only believed once the game has answered "up" in a fight before (R.askWorks): a game
-- that simply answers nothing in combat must not turn every reminder red.
local function AskAura(f)
    local U = C_UnitAuras
    if not U then return nil end
    if R.askWorks == nil then R.askWorks = (ns.db.diag and ns.db.diag._ask and ns.db.diag._ask.works) == true end
    local answered, up = false, false
    if f.instance and U.GetAuraDataByAuraInstanceID then
        local ok, a = pcall(U.GetAuraDataByAuraInstanceID, "player", f.instance)
        if ok and not C.IsSecret(a) then
            answered = true
            if a ~= nil then up = true end
        end
    end
    if not up and f.spellId and U.GetPlayerAuraBySpellID then
        local ok, a = pcall(U.GetPlayerAuraBySpellID, f.spellId)
        if ok and not C.IsSecret(a) then
            answered = true
            if a ~= nil then up = true end
        end
    end
    if up then
        if not R.askWorks then
            R.askWorks = true
            R.Diag("_ask", "works", true)
        end
        return true
    end
    if answered and R.askWorks then return false end
    return nil
end

local function UpdateSlot(f, buffs, rd)
    local alert = f.alert
    local present, info, asked
    if alert.kind == "weapon" then
        present, info = WeaponEnchant(alert.slot)
    elseif buffs then
        info = FindBuff(alert, buffs)
        present = info ~= nil
        if f.coverable then seen[alert.key] = present end
        SampleTrack(f, present)
        -- remember it for the fight, when buffs can't be read
        f.assumed = present
        f.instance = info and info.instance or nil
        if info and info.spellId then f.spellId = info.spellId end -- kept after it drops, to spot a recast
        f.expiresAt = (info and info.remaining) and (GetTime() + info.remaining) or nil
        if info and info.duration then f.lastDuration = info.duration end
    else
        -- In combat, buffs can't be read. In order of trust:
        --  1. this reminder's own sentinel reports the native frame coming and going: use it;
        --  2. it has a native frame but no working sentinel: show the red look underneath the native
        --     icon, which covers it while the buff is up and uncovers it the moment the buff goes;
        --  3. no native frame (spell ID not learned yet): carry the last known state forward (up until it
        --     times out or you recast it). Buffs that lose charges (Lightning Shield) can't be followed here.
        local tracked = f.coverable and f.trackAnchored and R.TrackVerified()
        asked = AskAura(f)
        local path = (f.coverable and f.watching and seen[alert.key] ~= nil) and "watched"
            or asked ~= nil and "asked the game"
            or tracked and "container size"
            or (f.coverable and rd.untracked ~= "hide") and "under live icon"
            or (f.coverable and "hidden (untracked)" or "carried forward (no spell ID)")
        if f.lastPath ~= path then f.lastPath = path; R.Diag(alert.key, "combatPath", path) end
        if f.coverable and f.watching and seen[alert.key] ~= nil then
            present = seen[alert.key]
        elseif asked ~= nil then
            present = asked
        elseif tracked then
            -- shows itself exactly while the buff is missing; we never learn which, so no glow or sound
            SetTracked(f)
            f:Show()
            SetGlow(alert, false)
            return
        elseif f.coverable and rd.untracked ~= "hide" then
            SetState(f, "combat")
            f:Show()
            SetGlow(alert, false)
            return
        else
            present = f.assumed
            if present == true and f.expiresAt and GetTime() > f.expiresAt then present = false end
        end
    end

    if present == nil then
        if f.state == nil then Hide(f) end
        return
    end

    if present then
        local remaining = info and info.remaining
        local expiring = rd.expireWarn > 0 and remaining and remaining > 0 and remaining <= rd.expireWarn
        if expiring then
            SetState(f, "expiring", info)
            f:Show()
        elseif rd.showActive then
            SetState(f, "present", info)
            f:Show()
        else
            Hide(f)
            f.state = "present"
        end
        SetGlow(alert, false)
        f.lastPresent = true
    else
        -- (in combat the watcher plays it, or this does when the game answered "gone")
        if f.lastPresent == true and (buffs or asked == false) then DropSound(alert) end
        SetState(f, "missing")
        f:Show()
        SetGlow(alert, true)
        f.lastPresent = false
    end
end

function R.Update()
    if not ns.db or testing then return end
    local rd = RD()
    if HiddenNow() then
        for _, key in ipairs(order) do
            local f = slots[key]
            Hide(f)
            SetGlow(f.alert, false)
        end
        return
    end
    local buffs = C.PlayerBuffs() -- nil while hidden (in combat)
    for _, key in ipairs(order) do
        local ok, err = pcall(UpdateSlot, slots[key], buffs, rd)
        if not ok then Report("reminder " .. key, err) end
    end
    Layout()
end

function R.Rebuild()
    if not ns.db then return end
    if ns.InCombat() then pending = true; return end
    pending = false
    if testing then return end
    local rd = RD()
    ns.Visuals.PlaceAnchor(R.anchor)
    R.anchor:SetSize(rd.size, rd.size)

    local keep = {}
    wipe(order)
    for _, alert in ipairs(ns.alerts) do
        if alert.reminder and rd.enabled and ns.Pref(alert, "enabled") and R.Known(alert)
            and (alert.kind ~= "weapon" or HasWeapon(alert.slot)) then
            local ok, err = pcall(function()
                local f = slots[alert.key] or NewSlot()
                slots[alert.key] = f
                f.alert = alert
                StyleSlot(f)
                BuildCover(f)
            end)
            if ok then
                keep[alert.key] = true
                order[#order + 1] = alert.key
            else
                Report("reminder " .. alert.key, err)
            end
        end
    end
    for key, f in pairs(slots) do
        if not keep[key] then
            Hide(f)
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
    seconds = seconds or 6
    if not RD().enabled then
        ns.Print("Buff reminders are off. Turn them on in /ntk (General or Reminders tab).")
        return
    end
    testToken = testToken + 1
    local token = testToken
    testing = true
    -- schedule the end first, so a problem below can never leave the HUD stuck in preview
    C_Timer.After(seconds, function()
        if token ~= testToken then return end
        testing = false
        R.Rebuild()
    end)
    local ok, err = pcall(function()
        for _, f in pairs(slots) do Hide(f) end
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
                SetCoverAlpha(f, 0)
                f:Show()
            end
        end
        Layout()
        if n == 0 then ns.Print("No buff reminders are ticked for your class. Tick some on the Alerts tab.") end
    end)
    if not ok then Report("reminder preview", err) end
end

---------------------------------------------------------------------------
-- Diagnostics (/ntk status)
---------------------------------------------------------------------------

function R.StatusLines()
    local lines = {}
    local rd = RD()
    lines[#lines + 1] = string.format("reminders: %s, in-combat watch %s, %d in use",
        rd.enabled and "on" or "off",
        R.watchBlocked and "|cffffaa00blocked on some (they show under the live icon in combat)|r"
            or (R.sentinelWorks and "working" or "not confirmed yet"), #order)
    local t = ns.db.diag and ns.db.diag._track
    if R.TrackVerified() then
        lines[#lines + 1] = "  in-combat 'missing only' display: |cff40ff40verified|r"
    else
        lines[#lines + 1] = string.format("  in-combat 'missing only' display: |cffffaa00checking|r (buff up %d, buff gone %d, mismatches %d)%s",
            t and t.full or 0, t and t.empty or 0, t and t.bad or 0,
            (t and (t.empty or 0) == 0) and " - let a tracked buff be gone for a few seconds out of combat" or "")
    end
    if R.askWorks == nil then R.askWorks = (ns.db.diag and ns.db.diag._ask and ns.db.diag._ask.works) == true end
    lines[#lines + 1] = R.askWorks
        and "  in-combat buff check (asks the game): |cff40ff40working|r - reminders show only while a buff is missing"
        or "  in-combat buff check (asks the game): |cffffaa00not confirmed yet|r - fight once with a reminder buff up"
    for _, alert in ipairs(ns.alerts) do
        if alert.reminder then
            local why
            if not ns.Pref(alert, "enabled") then why = "|cff888888unticked on the Alerts tab|r"
            elseif not R.Known(alert) then why = "|cff888888spell not known|r"
            elseif alert.kind == "weapon" and not HasWeapon(alert.slot) then why = "|cff888888no weapon in that hand|r"
            else
                local f = slots[alert.key]
                why = "state " .. tostring(f and f.state or "none")
                if alert.kind == "weapon" then
                    local p = WeaponEnchant(alert.slot)
                    why = why .. ", enchant " .. (p == nil and "unreadable" or (p and "on" or "off"))
                elseif f then
                    if not f.coverable then
                        why = why .. ", |cffffaa00no spell ID yet (cast it once out of combat)|r"
                    elseif f.watching == true then
                        why = why .. ", in-combat watch working"
                    elseif f.watching == false then
                        why = why .. ", |cffffaa00watch blocked: shows under the live icon in combat|r"
                    else
                        why = why .. ", watch starts once the buff is up"
                    end
                end
            end
            lines[#lines + 1] = "  " .. alert.name .. ": " .. why
        end
    end
    return lines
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

-- Recasting a reminder buff (even mid-fight) marks it as up straight away.
ns.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
    if unit ~= "player" or C.IsSecret(spellID) or type(spellID) ~= "number" then return end
    local name = C.SpellName(spellID)
    for _, key in ipairs(order) do
        local f = slots[key]
        local a = f and f.alert
        if a and a.kind == "buff" and (tContains(a.cast or a.names, name) or ns.AlertIdSet(a)[spellID]) then
            f.assumed = true
            f.expiresAt = f.lastDuration and (GetTime() + f.lastDuration) or nil
            seen[key] = true
        end
    end
    R.Update()
end)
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
