-- Nate's Toolkit target info: what your DoTs will still do to your target, and whether it's in range.
--
--   * DoT marker: on the Nate's Toolkit target frame's health bar, a highlighted stretch ending at the current
--     health shows how much health your DoTs will still take off. If it reaches the left end, they kill it.
--   * Kill skull: beside the target frame (on the portrait when there is one) while your DoTs will kill it.
--   * Range mark: a green check while the target is in range of your main attack, a red X while it is not,
--     beside the target's nameplate (or the target frame when there is no nameplate).
--   * Your focus gets the same three on its nameplate, while it isn't your target too.
--
-- WoW Forever hides target health and auras from addons in combat (secret values), and the combat log is off
-- limits. What stays readable: your own casts (UNIT_SPELLCAST_SUCCEEDED), spell descriptions, and the damage
-- numbers the game reports on the target (UNIT_COMBAT). So DoT damage is estimated here (description, then the
-- real tick sizes as they land), and the comparisons with health are left to StatusBars, which accept hidden
-- values:
--   * marker: a bar scaled to max health, filled with the remaining damage, pinned to the health fill's end;
--   * skull: a very long bar scaled to current health, filled with the remaining damage, inside a clipping
--     window the size of the skull. The skull rides the end of the fill, so it is only inside the window
--     (visible) when the fill is full, which is when damage >= health.

local _, ns = ...
local C = ns.C

local TI = {}
ns.TargetInfo = TI

TI.DEFAULTS = {
    dots = { enabled = true, skull = true, plate = true, color = { r = 1, g = 0.82, b = 0.15 }, alpha = 0.7 },
    range = { enabled = true, where = "plate", size = 22, showIn = true },
}

local WHITE = "Interface\\Buttons\\WHITE8X8"
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local CROSS = "Interface\\RaidFrame\\ReadyCheck-NotReady"
local SKULL_BAR_LENGTH = 10000

local function Cfg() return ns.db.targetinfo end
local function Plain(v) if C.IsSecret(v) then return nil end return v end
local function Report(where, err) if ns.Report then ns.Report(where, err) end end

---------------------------------------------------------------------------
-- DoT data
---------------------------------------------------------------------------

-- school: the damage school the ticks arrive as (UNIT_COMBAT); every: seconds between ticks.
-- travel: a projectile, so the DoT starts when it lands (first tick comes later than one interval).
local DOTS = {
    ["Flame Shock"]         = { school = 4,  every = 3 },
    ["Shadow Word: Pain"]   = { school = 32, every = 3 },
    ["Devouring Plague"]    = { school = 32, every = 3 },
    ["Vampiric Touch"]      = { school = 32, every = 3 },
    ["Holy Fire"]           = { school = 2,  every = 2, travel = true },
    ["Corruption"]          = { school = 32, every = 3 },
    ["Immolate"]            = { school = 4,  every = 3 },
    ["Curse of Agony"]      = { school = 32, every = 2 },
    ["Bane of Agony"]       = { school = 32, every = 2 },
    ["Siphon Life"]         = { school = 32, every = 3 },
    ["Unstable Affliction"] = { school = 32, every = 3 },
    ["Moonfire"]            = { school = 64, every = 3 },
    ["Insect Swarm"]        = { school = 8,  every = 2 },
    ["Rake"]                = { school = 1,  every = 3 },
    ["Lacerate"]            = { school = 1,  every = 3 },
    ["Serpent Sting"]       = { school = 8,  every = 3, travel = true },
    ["Garrote"]             = { school = 1,  every = 3 },
    ["Rend"]                = { school = 1,  every = 3 },
}
TI.DOTS = DOTS

local TICK_WINDOW = 0.5   -- seconds either side of an expected tick
local TRAVEL_EXTRA = 1.5  -- how much later a projectile DoT's first tick may come
local MISS_WINDOW = 0.6   -- a miss/resist this soon after the cast took the DoT

local active = {}         -- mob key -> { [spell name] = dot }
local descCache = {}      -- spell ID -> { total, secs } (false when unreadable)
local serial = 0
local hiddenKey = { target = "mob#0", focus = "mob#0f" } -- names for mobs whose GUID is hidden
local combatReadable = {} -- unit -> nil unknown, true/false: whether its UNIT_COMBAT amounts can be read
local lastCast            -- { key, unit, name, at } of the latest DoT cast, for misses
local sent = {}           -- { guid, name } of the latest casts you started (one may be queued): who each was sent at

local function CharKey()
    local name = Plain(UnitName("player")) or "?"
    local realm = Plain(GetRealmName and GetRealmName()) or ""
    return name .. "-" .. realm
end

local function Learned()
    local db = Cfg().learned
    local key = CharKey()
    db[key] = db[key] or {}
    return db[key]
end

-- The damage and duration a DoT's description states ("... 28 Fire damage over 12 sec.").
local function Describe(id)
    if descCache[id] ~= nil then return descCache[id] end
    local fn = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
    local ok, desc = pcall(fn, id)
    if not ok or C.IsSecret(desc) or type(desc) ~= "string" or desc == "" then return false end -- retry later
    desc = (desc:gsub("(%d),(%d)", "%1%2"))
    local total, secs
    for n, s in desc:gmatch("(%d+)[^%d]-damage over (%d+) sec") do total, secs = tonumber(n), tonumber(s) end
    if not total then
        -- "... 8 damage every 3 sec for 18 sec"
        local per, every, dur = desc:match("(%d+)[^%d]-damage every (%d+) sec[^%d]-(%d+) sec")
        if per then
            total, secs = tonumber(per) * math.floor(tonumber(dur) / tonumber(every)), tonumber(dur)
        end
    end
    if not secs then secs = tonumber(desc:match("[Ll]asts (%d+) sec")) end
    descCache[id] = { total = total, secs = secs }
    return descCache[id]
end

local function FocusIsTarget() return C.Ask(UnitIsUnit, "focus", "target") == true end

local function FocusOn() return ns.Nameplates and ns.Nameplates.FocusOn and ns.Nameplates.FocusOn() or false end

-- unit: "target" or "focus"
local function KeyOf(unit)
    local ok, guid = pcall(UnitGUID, unit)
    guid = ok and Plain(guid) or nil
    if type(guid) == "string" and guid ~= "" then return guid end
    return hiddenKey[unit]
end

-- Another target or focus: a new name for it, or the other one's when both are the same mob.
local function NewKey(unit)
    serial = serial + 1
    hiddenKey[unit] = FocusIsTarget() and hiddenKey[unit == "focus" and "target" or "focus"] or "mob#" .. serial
end

-- Who a cast went to: your target, unless it was sent at your focus (an @focus macro). Only names tell, so with
-- hidden names, or a focus called the same as the target, it counts as the target.
local function CastUnit(castGUID)
    castGUID = Plain(castGUID)
    local name
    for _, cast in ipairs(sent) do
        if castGUID and cast.guid == castGUID then name = cast.name end
    end
    if not name or C.Ask(UnitExists, "focus") ~= true or FocusIsTarget() then return "target" end
    local target, focus = (UnitName("target")), (UnitName("focus"))
    if C.IsSecret(target) or C.IsSecret(focus) then return "target" end
    return name == focus and name ~= target and "focus" or "target"
end

local function PerTick(dot)
    return dot.tick or Learned()[dot.name] or dot.base
end

local function DropDot(key, name)
    local list = active[key]
    if not list then return end
    list[name] = nil
    if not next(list) then active[key] = nil end
end

local function OnCast(spellID, castGUID)
    local name = C.SpellName(spellID)
    local def = name and DOTS[name]
    if not def then return end
    local unit = CastUnit(castGUID)
    if C.Ask(UnitExists, unit) ~= true or C.Ask(UnitCanAttack, "player", unit) == false then return end
    local info = Describe(spellID)
    local secs = info and info.secs
    if not secs or secs <= 0 then return end
    local now = GetTime()
    local ticks = math.max(1, math.floor(secs / def.every + 0.5))
    local key = KeyOf(unit)
    active[key] = active[key] or {}
    active[key][name] = {
        name = name, school = def.school, every = def.every, travel = def.travel,
        start = now, nextTick = now + def.every, left = ticks, ticks = ticks,
        base = info.total and info.total / ticks or nil, missed = 0, matched = 0,
    }
    lastCast = { key = key, unit = unit, name = name, at = now }
end

-- Time moves on: ticks whose moment has passed are counted off, finished DoTs dropped.
local function Housekeep(now)
    local watched = {} -- mobs whose damage numbers the game reports readably
    for unit, readable in pairs(combatReadable) do
        -- a focus that is your target too is only read as the target
        if readable and C.Ask(UnitExists, unit) == true and not (unit == "focus" and FocusIsTarget()) then watched[KeyOf(unit)] = true end
    end
    for key, list in pairs(active) do
        for name, dot in pairs(list) do
            local grace = TICK_WINDOW + ((dot.travel and dot.matched == 0) and TRAVEL_EXTRA or 0)
            while dot.left > 0 and now > dot.nextTick + grace do
                dot.left = dot.left - 1
                dot.nextTick = dot.nextTick + dot.every
                -- a tick that should have shown on the mob and didn't: resisted, immune or dispelled
                if watched[key] then dot.missed = dot.missed + 1 end
                grace = TICK_WINDOW
            end
            if dot.left <= 0 or (dot.matched == 0 and dot.missed >= 2) then
                list[name] = nil
            end
        end
        if not next(list) then active[key] = nil end
    end
end

local MISSES = { MISS = true, RESIST = true, IMMUNE = true, DODGE = true, PARRY = true, EVADE = true, ABSORB = false }

-- UNIT_COMBAT on the target or focus: match damage to an expected tick, learn its real size.
local function OnCombat(unit, action, flags, amount, school)
    if C.IsSecret(action) then return end
    if unit == "focus" and FocusIsTarget() then return end -- the same hit, already reported for the target
    local now = GetTime()
    if MISSES[action] then
        -- the same unit, or the same mob after your target or focus changed
        if lastCast and now - lastCast.at <= MISS_WINDOW
            and (lastCast.unit == unit or lastCast.key == KeyOf(unit)) then
            DropDot(lastCast.key, lastCast.name)
            lastCast = nil
        end
        return
    end
    if action ~= "WOUND" then return end
    if C.IsSecret(amount) or C.IsSecret(school) then combatReadable[unit] = false return end
    if type(amount) ~= "number" or type(school) ~= "number" then return end
    combatReadable[unit] = true
    local list = active[KeyOf(unit)]
    if not list then return end
    local best, bestGap
    for _, dot in pairs(list) do
        if dot.left > 0 and dot.school == school then
            local early = dot.nextTick - TICK_WINDOW
            local late = dot.nextTick + TICK_WINDOW + ((dot.travel and dot.matched == 0) and TRAVEL_EXTRA or 0)
            if now >= early and now <= late then
                local crit = not C.IsSecret(flags) and flags == "CRITICAL"
                local expect = PerTick(dot)
                local plain = crit and amount / 1.5 or amount
                local fits = true
                if expect and expect > 0 then
                    local lo, hi = 0.6, 1.7
                    if not dot.tick and not Learned()[dot.name] then lo, hi = 0.5, 3 end -- only the description's base
                    fits = plain >= expect * lo and plain <= expect * hi
                end
                local gap = math.abs(now - dot.nextTick)
                if fits and (not bestGap or gap < bestGap) then best, bestGap = dot, gap end
            end
        end
    end
    if not best then return end
    local crit = not C.IsSecret(flags) and flags == "CRITICAL"
    if not crit then
        best.tick = amount
        Learned()[best.name] = amount
    end
    best.matched = best.matched + 1
    best.missed = 0
    best.left = best.left - 1
    best.nextTick = now + best.every
    if best.left <= 0 then DropDot(KeyOf(unit), best.name) end
end

-- Damage your DoTs will still do to your "target" or "focus", and how many are counted.
function TI.DamageLeft(unit)
    if C.Ask(UnitExists, unit) ~= true or C.Ask(UnitIsDead, unit) == true then return 0, 0 end
    local list = active[KeyOf(unit)]
    if not list then return 0, 0 end
    local sum, count = 0, 0
    for _, dot in pairs(list) do
        local per = PerTick(dot)
        if per and dot.left > 0 then
            sum = sum + per * dot.left
            count = count + 1
        end
    end
    return sum, count
end

---------------------------------------------------------------------------
-- Marker and skull on the Nate's Toolkit target frame
---------------------------------------------------------------------------

local function Pulse(region)
    local ag = region:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(1); a:SetToAlpha(0.5); a:SetDuration(0.5)
    ag:Play()
end

-- Marker (clipped to `bar`, parented to clipParent) and skull window (parented to windowParent).
local function NewWidgets(bar, clipParent, windowParent)
    local w = { healthBar = bar }
    -- marker, clipped to the health bar
    w.clip = CreateFrame("Frame", nil, clipParent)
    w.clip:SetAllPoints(bar)
    w.clip:SetClipsChildren(true)
    w.clip:SetFrameLevel(bar:GetFrameLevel() + 3)
    w.bar = CreateFrame("StatusBar", nil, w.clip)
    w.bar:SetStatusBarTexture(WHITE)
    w.bar:SetMinMaxValues(0, 1)
    w.bar:SetValue(0)
    w.edge = w.bar:CreateTexture(nil, "OVERLAY")
    w.edge:SetColorTexture(1, 1, 1, 0.95)
    w.edge:SetWidth(1)
    w.clip:Hide()
    -- skull window
    w.window = CreateFrame("Frame", nil, windowParent)
    w.window:SetClipsChildren(true)
    w.window:SetFrameLevel(math.max(windowParent:GetFrameLevel(), bar:GetFrameLevel()) + 4)
    w.skullBar = CreateFrame("StatusBar", nil, w.window)
    w.skullBar:SetStatusBarTexture(WHITE)
    w.skullBar:SetStatusBarColor(0, 0, 0, 0)
    w.skullBar:SetPoint("RIGHT", w.window, "RIGHT")
    w.skull = w.skullBar:CreateTexture(nil, "OVERLAY")
    w.skull:SetTexture(SKULL)
    w.skull:SetPoint("RIGHT", w.skullBar:GetStatusBarTexture(), "RIGHT")
    Pulse(w.skull)
    w.window:Hide()
    return w
end

local function Widgets(fr)
    if not fr.ntkDots then fr.ntkDots = NewWidgets(fr.health, fr.health, fr.textLayer or fr) end
    return fr.ntkDots
end

local function HideWidgets(w)
    if not w then return end
    w.clip:Hide()
    w.window:Hide()
end

local function HideDots(fr)
    HideWidgets(fr and fr.ntkDots)
end

-- The marker: as big as the health bar, its far end pinned to where the health fill ends.
local function LayoutMarker(w, health)
    local s = Cfg().dots
    local tex = health:GetStatusBarTexture()
    local reverse = health:GetReverseFill() and true or false
    w.bar:ClearAllPoints()
    w.bar:SetSize(health:GetWidth(), health:GetHeight())
    w.edge:ClearAllPoints()
    local fill = w.bar:GetStatusBarTexture()
    if reverse then
        w.bar:SetPoint("LEFT", tex, "LEFT")
        w.bar:SetReverseFill(false)
        w.edge:SetPoint("TOP", fill, "TOPRIGHT")
        w.edge:SetPoint("BOTTOM", fill, "BOTTOMRIGHT")
    else
        w.bar:SetPoint("RIGHT", tex, "RIGHT")
        w.bar:SetReverseFill(true)
        w.edge:SetPoint("TOP", fill, "TOPLEFT")
        w.edge:SetPoint("BOTTOM", fill, "BOTTOMLEFT")
    end
    w.bar:SetStatusBarColor(s.color.r, s.color.g, s.color.b, s.alpha)
end

local function SizeSkull(w, size)
    w.window:SetSize(size, size)
    w.skullBar:SetSize(SKULL_BAR_LENGTH, size)
    w.skull:SetSize(size, size)
end

local function LayoutDots(fr, w)
    LayoutMarker(w, fr.health)
    -- skull: on the portrait, or just outside the frame
    local size
    w.window:ClearAllPoints()
    local portrait = fr.portraitHolder
    if portrait and portrait:IsShown() then
        size = math.max(14, math.floor(math.min(portrait:GetWidth(), portrait:GetHeight()) * 0.7))
        w.window:SetPoint("CENTER", portrait, "CENTER")
    else
        size = math.max(16, math.min(32, math.floor(fr:GetHeight() * 0.7)))
        w.window:SetPoint("LEFT", fr, "RIGHT", 4, 0)
    end
    SizeSkull(w, size)
end

-- Feed the remaining damage on a unit to a set of widgets; false if the client refused.
local function FillWidgets(w, unit, damage)
    local s = Cfg().dots
    local ok, err = pcall(function()
        w.bar:SetMinMaxValues(0, UnitHealthMax(unit))
        w.bar:SetValue(damage)
        w.skullBar:SetMinMaxValues(0, UnitHealth(unit))
        w.skullBar:SetValue(damage)
    end)
    if not ok then
        HideWidgets(w)
        if not TI.dotErr then TI.dotErr = true; Report("DoT marker", err) end
        return false
    end
    w.clip:Show()
    w.window:SetShown(s.skull and true or false)
    return true
end

-- The health bar of a Blizzard nameplate (the paths differ between client versions).
local function PlateHealthBar(plate)
    -- Nate's Toolkit's own plate look, when it's drawn (Blizzard's bar is invisible under it)
    local box = ns.PlateStyle and plate and ns.PlateStyle.Box(plate.ntkDecor)
    if box then return box.health end
    local uf = plate and plate.UnitFrame
    if type(uf) ~= "table" then return nil end
    local container = uf.HealthBarsContainer
    local candidates = {
        type(container) == "table" and container.healthBar or nil,
        type(container) == "table" and container.HealthBar or nil,
        uf.healthBar, uf.HealthBar,
    }
    for i = 1, 4 do
        local bar = candidates[i]
        if type(bar) == "table" and bar.GetStatusBarTexture and not (bar.IsForbidden and bar:IsForbidden())
            and bar:IsVisible() then
            return bar
        end
    end
end

local plateWidgets = {} -- the widgets currently drawn on nameplates (your target's, your focus's)

local function HidePlates(keep)
    for w in pairs(plateWidgets) do
        if not (keep and keep[w]) then HideWidgets(w) end
    end
    plateWidgets = keep or {}
end

local function TargetPlate()
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
    return ok and plate or nil
end

-- Marker and skull on a unit's plate; the widgets drawn are added to `drawn`.
local function DrawPlateDots(plate, unit, damage, drawn)
    if not plate or (plate.IsForbidden and plate:IsForbidden()) then return end
    local bar = PlateHealthBar(plate)
    if not bar then return end
    local w = plate.ntkDotW
    if not w or w.healthBar ~= bar then
        HideWidgets(w)
        w = NewWidgets(bar, plate, plate)
        plate.ntkDotW = w
    end
    LayoutMarker(w, bar)
    -- skull: in the middle of the plate's health bar
    w.window:ClearAllPoints()
    w.window:SetPoint("CENTER", bar, "CENTER")
    SizeSkull(w, math.max(14, math.min(24, math.floor(bar:GetHeight() * 1.8))))
    if FillWidgets(w, unit, damage) then drawn[w] = true end
end

local function UpdateDots()
    local s = Cfg().dots
    local uf = ns.UF and ns.UF.frames
    local fr = uf and uf.target
    local damage, count = 0, 0
    if s.enabled then damage, count = TI.DamageLeft("target") end
    local any = count > 0 and damage > 0
    -- the Nate's Toolkit target frame
    if fr and fr.health then
        if any and fr:IsVisible() then
            local w = Widgets(fr)
            LayoutDots(fr, w)
            FillWidgets(w, "target", damage)
        else
            HideDots(fr)
        end
    end
    -- the nameplates
    local drawn = {}
    if s.enabled and s.plate then
        if any then DrawPlateDots(TargetPlate(), "target", damage, drawn) end
        local plate = FocusOn() and ns.Nameplates.FocusPlate()
        if plate then
            damage, count = TI.DamageLeft("focus")
            if count > 0 and damage > 0 then DrawPlateDots(plate, "focus", damage, drawn) end
        end
    end
    HidePlates(drawn)
end

---------------------------------------------------------------------------
-- Range mark
---------------------------------------------------------------------------

local RANGE_SPELLS = {
    SHAMAN  = { "Lightning Bolt", "Earth Shock", "Flame Shock" },
    PRIEST  = { "Smite", "Shadow Word: Pain", "Mind Blast" },
    MAGE    = { "Fireball", "Frostbolt", "Arcane Missiles" },
    WARLOCK = { "Shadow Bolt", "Immolate", "Corruption" },
    DRUID   = { "Wrath", "Moonfire" },
    HUNTER  = { "Auto Shot", "Arcane Shot", "Serpent Sting" },
    ROGUE   = { "Sinister Strike", "Eviscerate" },
    WARRIOR = { "Heroic Strike", "Rend", "Sunder Armor" },
    PALADIN = { "Crusader Strike", "Judgement", "Judgement of Light", "Hammer of Justice" },
    DEATHKNIGHT = { "Icy Touch", "Death Coil", "Plague Strike" },
}
local DRUID_MELEE = { "Claw", "Maul", "Rake", "Mangle" }

local function NewRangeMark(name)
    local mark = CreateFrame("Frame", name, UIParent)
    mark:SetSize(22, 22)
    mark.tex = mark:CreateTexture(nil, "OVERLAY")
    mark.tex:SetAllPoints()
    mark:Hide()
    return mark
end

local range = NewRangeMark("NatesToolkitRangeMark")
local focusRange = NewRangeMark("NatesToolkitFocusRangeMark") -- only ever on the focus's nameplate

local function RangeSpell()
    local _, class = UnitClass("player")
    local list = RANGE_SPELLS[class]
    if class == "DRUID" then
        local ok, form = pcall(GetShapeshiftFormID)
        form = ok and Plain(form) or nil
        if form == 1 or form == 5 or form == 8 then list = DRUID_MELEE end -- cat, bear, dire bear
    end
    for _, name in ipairs(list or {}) do
        if C.SpellIdByName(name) then return name end
    end
end

-- true / false, or nil when the game won't say.
local function InRange(name, unit)
    if C_Spell and C_Spell.IsSpellInRange then
        local ok, v = pcall(C_Spell.IsSpellInRange, name, unit)
        if ok and not C.IsSecret(v) and v ~= nil then return v and true or false end
    end
    if type(IsSpellInRange) == "function" then
        local ok, v = pcall(IsSpellInRange, name, unit)
        if ok and not C.IsSecret(v) and v ~= nil then return v == 1 or v == true end
    end
    return nil
end

-- Put a mark beside a nameplate; false when it can't be.
local function PlaceOnPlate(mark, plate)
    if not plate or (plate.IsForbidden and plate:IsForbidden()) or not plate:IsVisible() then return false end
    if mark.host ~= plate then
        if not pcall(mark.SetParent, mark, plate) then return false end
        mark.host = plate
    end
    mark:ClearAllPoints()
    local box = ns.PlateStyle and ns.PlateStyle.Box(plate.ntkDecor)
    if box then
        -- beside Nate's Toolkit's own bar (left of the raid icon when there is one)
        if box.raid:IsShown() then mark:SetPoint("RIGHT", box.raid, "LEFT", -2, 0)
        else mark:SetPoint("RIGHT", box, "LEFT", -4, 0) end
    else
        local cfgNP = ns.db.nameplates or {}
        mark:SetPoint("RIGHT", plate, "LEFT", (cfgNP.offsetX or 0) - 2, cfgNP.offsetY or 0)
    end
    return true
end

local function PlaceRange(s)
    if s.where == "plate" and PlaceOnPlate(range, TargetPlate()) then return true end
    local uf = ns.UF and ns.UF.frames
    local fr = uf and uf.target
    if not (fr and fr:IsVisible()) then fr = TargetFrame end
    if not (fr and fr:IsVisible()) then return false end
    if range.host ~= UIParent then range:SetParent(UIParent); range.host = UIParent end
    range:ClearAllPoints()
    range:SetPoint("RIGHT", fr, "LEFT", -4, 0)
    return true
end

-- place(s) puts the mark where it belongs and says whether it could.
local function UpdateMark(mark, unit, s, place)
    if C.Ask(UnitExists, unit) ~= true or C.Ask(UnitIsDead, unit) == true
        or C.Ask(UnitCanAttack, "player", unit) ~= true then
        mark:Hide(); return
    end
    local spell = RangeSpell()
    local inRange = spell and InRange(spell, unit)
    if unit == "target" then TI.rangeSpell, TI.rangeState = spell, inRange end
    if inRange == nil or (inRange and not s.showIn) or not place(s) then mark:Hide(); return end
    mark:SetSize(s.size, s.size)
    mark:SetScale(1)
    mark.tex:SetTexture(inRange and CHECK or CROSS)
    mark:SetFrameStrata("HIGH")
    mark:Show()
end

local function UpdateRange()
    local s = Cfg().range
    if s.enabled then UpdateMark(range, "target", s, PlaceRange) else range:Hide() end
    local plate = s.enabled and s.where == "plate" and FocusOn() and ns.Nameplates.FocusPlate()
    if plate then
        UpdateMark(focusRange, "focus", s, function() return PlaceOnPlate(focusRange, plate) end)
    else
        focusRange:Hide()
    end
end

---------------------------------------------------------------------------
-- Driver, settings, events
---------------------------------------------------------------------------

local driver = CreateFrame("Frame")
local elapsed = 0
driver:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < 0.1 then return end
    elapsed = 0
    if not ns.db or not ns.db.targetinfo then return end
    local ok, err = pcall(Housekeep, GetTime())
    if not ok and not TI.hkErr then TI.hkErr = true; Report("DoT tracking", err) end
    ok, err = pcall(UpdateDots)
    if not ok and not TI.upErr then TI.upErr = true; Report("DoT marker", err) end
    ok, err = pcall(UpdateRange)
    if not ok and not TI.rgErr then TI.rgErr = true; Report("range mark", err) end
end)

local ev = CreateFrame("Frame")
pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player")
pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SENT", "player")
if not pcall(ev.RegisterUnitEvent, ev, "UNIT_COMBAT", "target", "focus") then
    pcall(ev.RegisterUnitEvent, ev, "UNIT_COMBAT", "target") -- a client without a focus
end
ev:RegisterEvent("PLAYER_TARGET_CHANGED")
pcall(ev.RegisterEvent, ev, "PLAYER_FOCUS_CHANGED")
ev:RegisterEvent("PLAYER_DEAD")
ev:SetScript("OnEvent", function(_, event, unit, a, b, c, d)
    if not ns.db or not ns.db.targetinfo then return end
    local ok, err = pcall(function()
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            local spellID = Plain(b)
            if type(spellID) == "number" then OnCast(spellID, a) end
        elseif event == "UNIT_SPELLCAST_SENT" then
            sent[#sent + 1] = { guid = Plain(b), name = Plain(a) }
            if #sent > 10 then table.remove(sent, 1) end
        elseif event == "UNIT_COMBAT" then
            OnCombat(unit, a, b, c, d)
        elseif event == "PLAYER_TARGET_CHANGED" then
            NewKey("target")
        elseif event == "PLAYER_FOCUS_CHANGED" then
            NewKey("focus")
        elseif event == "PLAYER_DEAD" then
            wipe(active)
        end
    end)
    if not ok and not TI.evErr then TI.evErr = true; Report("DoT tracking " .. event, err) end
end)

function TI.Init()
    ns.db.targetinfo = ns.UF.DeepDefaults(TI.DEFAULTS, ns.db.targetinfo or {})
    ns.db.targetinfo.learned = ns.db.targetinfo.learned or {}
end

function TI.Reload()
    local uf = ns.UF and ns.UF.frames
    if uf and uf.target and not Cfg().dots.enabled then HideDots(uf.target) end
    if not (Cfg().dots.enabled and Cfg().dots.plate) then HidePlates() end
    if not Cfg().range.enabled then range:Hide(); focusRange:Hide() end
end

local function PrintDots(unit)
    local p = ns.Print
    p("DoTs on your " .. unit .. ":")
    local list = active[KeyOf(unit)]
    local any = false
    for _, dot in pairs(list or {}) do
        any = true
        local per = PerTick(dot)
        p(string.format("  %s: %d tick(s) left x %s = %s  (ticks seen %d, from %s)", dot.name, dot.left,
            per and string.format("%.0f", per) or "?", per and string.format("%.0f", per * dot.left) or "?",
            dot.matched, dot.tick and "this cast" or Learned()[dot.name] and "learned" or dot.base and "description" or "nothing yet"))
    end
    if not any then p("  none tracked") end
end

-- /ntk dots: what is tracked on the target (and focus) right now.
function TI.Status()
    local p = ns.Print
    PrintDots("target")
    if FocusOn() and C.Ask(UnitExists, "focus") == true and not FocusIsTarget() then PrintDots("focus") end
    local readable = combatReadable.target
    p("  target damage numbers readable: " .. (readable == nil and "not seen yet" or readable and "yes" or
        "no (hidden - estimates come from spell descriptions only)"))
    local learned = {}
    for name, v in pairs(Learned()) do learned[#learned + 1] = name .. " " .. string.format("%.0f", v) end
    p("  learned tick sizes: " .. (#learned > 0 and table.concat(learned, ", ") or "none yet"))
    local uf = ns.UF and ns.UF.frames
    if not (ns.db.unitframes and ns.db.unitframes.enabled and uf and uf.target) then
        p("  on the target frame, the marker and skull need Nate's Toolkit unit frames (Unit Frames tab)")
    end
    if not (Cfg().dots.enabled and Cfg().dots.plate) then p("  on the nameplate: off (Nameplates tab, Your target and focus)") end
    p(string.format("Range mark: %s, measured with %s: %s", Cfg().range.enabled and "on" or "off",
        tostring(TI.rangeSpell or "no known spell"),
        TI.rangeState == nil and "unknown" or TI.rangeState and "in range" or "out of range"))
end
