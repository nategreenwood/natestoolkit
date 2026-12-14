-- Nate's Toolkit action-button glows.
--
-- Two kinds:
--   * owned glows, switched on and off by Nate's Toolkit (reactive and execute alerts);
--   * attached glows, hung on a native aura button (Auras.lua). They show and hide together with the aura,
--     so they work in combat without Nate's Toolkit ever reading the hidden aura data.
-- Blizzard's own proc-glow manager is never called (it is secure code); these are frames of our own.

local _, ns = ...
local C = ns.C

local Glow = {}
ns.Glow = Glow

local buttonsByName = {}   -- spell name -> { button, ... }
local owned = {}           -- button -> { frame = glow, owners = { [key] = alpha } }
local attached = {}        -- list of { parent, alert, glows = { button -> frame } }
local dirty = false

local function G() return ns.db.general end

---------------------------------------------------------------------------
-- Glow frames
---------------------------------------------------------------------------

local function NewGlowFrame(parent, button)
    local f
    if G().glowStyle == "blizzard" then
        local ok, frame = pcall(CreateFrame, "Frame", nil, parent, "ActionButtonSpellAlertTemplate")
        if ok and type(frame) == "table" and frame.ProcLoop then
            f = frame
            -- the template only plays its loop from its own code path; start it whenever we show it
            pcall(f.SetScript, f, "OnShow", function(self)
                if self.ProcStartAnim then pcall(self.ProcStartAnim.Play, self.ProcStartAnim) end
                if self.ProcLoop and not self.ProcLoop:IsPlaying() then pcall(self.ProcLoop.Play, self.ProcLoop) end
            end)
            pcall(f.SetScript, f, "OnHide", function(self)
                if self.ProcLoop then pcall(self.ProcLoop.Stop, self.ProcLoop) end
            end)
        end
    end
    if not f then
        f = CreateFrame("Frame", nil, parent)
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetAllPoints()
        t:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        t:SetBlendMode("ADD")
        t:SetVertexColor(1, 0.85, 0.3)
        pcall(function()
            local ag = t:CreateAnimationGroup()
            ag:SetLooping("BOUNCE")
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(1); a:SetToAlpha(0.35); a:SetDuration(0.5)
            ag:Play()
        end)
        f.isBorder = true
    end
    f:Hide()
    return f
end

local function PlaceGlow(f, button)
    local w, h = button:GetWidth() or 36, button:GetHeight() or 36
    if C.IsSecret(w) or C.IsSecret(h) then w, h = 36, 36 end
    local scale = f.isBorder and 1.8 or 1.4
    f:ClearAllPoints()
    f:SetPoint("CENTER", button, "CENTER")
    f:SetSize(w * scale, h * scale)
    local level = button:GetFrameLevel()
    if type(level) == "number" and not C.IsSecret(level) then pcall(f.SetFrameLevel, f, level + 6) end
    local strata = button:GetFrameStrata()
    if type(strata) == "string" then pcall(f.SetFrameStrata, f, strata) end
end

---------------------------------------------------------------------------
-- Which buttons carry which spell
---------------------------------------------------------------------------

local function Rescan()
    wipe(buttonsByName)
    for _, button in ipairs(C.ActionButtons()) do
        local id = C.ButtonSpell(button)
        local name = id and C.SpellName(id)
        if name then
            buttonsByName[name] = buttonsByName[name] or {}
            table.insert(buttonsByName[name], button)
        end
    end
end

local function ButtonsFor(names)
    local list, seen = {}, {}
    for _, name in ipairs(names or {}) do
        for _, button in ipairs(buttonsByName[name] or {}) do
            if not seen[button] then
                seen[button] = true
                list[#list + 1] = button
            end
        end
    end
    return list
end

---------------------------------------------------------------------------
-- Owned glows (reactive / execute)
---------------------------------------------------------------------------

local ownerButtons = {} -- key -> list of buttons currently glowing for that owner

local function RefreshOwned(button)
    local entry = owned[button]
    if not entry then return end
    local any, last = false, nil
    for _, o in pairs(entry.owners) do any = true; last = o end
    if any then
        -- o.alpha may be a secret value: only handed to SetAlpha
        if last.has then entry.frame:SetAlpha(last.alpha) else entry.frame:SetAlpha(1) end
        if not entry.frame:IsShown() then entry.frame:Show() end
    else
        entry.frame:Hide()
    end
end

-- Switch the glow for `key` on or off. With hasAlpha, alpha (possibly a secret value) sets its opacity.
-- Alert glows also need the Alert Style tab's switch; ownSwitch is for features that have their own (buff reminders).
function Glow.Set(key, names, on, alpha, hasAlpha, ownSwitch)
    local wanted = (on and (ownSwitch or G().glow)) and ButtonsFor(names) or {}
    local keep = {}
    for _, button in ipairs(wanted) do
        keep[button] = true
        local entry = owned[button]
        if not entry then
            entry = { frame = NewGlowFrame(button, button), owners = {} }
            owned[button] = entry
        end
        PlaceGlow(entry.frame, button)
        entry.owners[key] = { alpha = alpha, has = hasAlpha and true or false }
        RefreshOwned(button)
    end
    for _, button in ipairs(ownerButtons[key] or {}) do
        if not keep[button] and owned[button] then
            owned[button].owners[key] = nil
            RefreshOwned(button)
        end
    end
    ownerButtons[key] = wanted
end

local function ClearOwned()
    for _, entry in pairs(owned) do
        wipe(entry.owners)
        entry.frame:Hide()
    end
    wipe(ownerButtons)
end

---------------------------------------------------------------------------
-- Attached glows (native auras)
---------------------------------------------------------------------------

local function RefreshAttached(rec)
    for _, f in pairs(rec.glows) do f:Hide(); f.inUse = false end
    if not (G().glow and ns.Pref(rec.alert, "glow")) then return end
    for _, button in ipairs(ButtonsFor(rec.alert.glow)) do
        local f = rec.glows[button]
        if not f then
            f = NewGlowFrame(rec.parent, button)
            rec.glows[button] = f
        end
        PlaceGlow(f, button)
        f.inUse = true
        f:Show() -- visible only while the parent (the aura) is visible
    end
end

-- Hang glows for `alert` on `parent` (a frame that is shown exactly while the alert is up).
function Glow.Attach(parent, alert)
    if not alert.glow or #alert.glow == 0 then return end
    local rec = { parent = parent, alert = alert, glows = {} }
    attached[#attached + 1] = rec
    -- our own insecure frames anchored to the buttons: fine in combat too
    RefreshAttached(rec)
end

function Glow.ForgetAttached(parent)
    for i = #attached, 1, -1 do
        if attached[i].parent == parent then
            for _, f in pairs(attached[i].glows) do f:Hide() end
            table.remove(attached, i)
        end
    end
end

---------------------------------------------------------------------------
-- Updates
---------------------------------------------------------------------------

local pending = false
local function Update()
    pending = false
    if ns.InCombat() then dirty = true; return end -- bars rarely change in a fight; catch up after
    dirty = false
    Rescan()
    for _, rec in ipairs(attached) do RefreshAttached(rec) end
    if ns.Reactive and ns.Reactive.Update then ns.Reactive.Update(true) end
end

function Glow.Schedule()
    if pending then return end
    pending = true
    C_Timer.After(0.3, Update)
end

for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED",
    "UPDATE_BONUS_ACTIONBAR", "SPELLS_CHANGED", "UPDATE_SHAPESHIFT_FORM" }) do
    ns.On(e, function() Glow.Schedule() end)
end
ns.On("PLAYER_REGEN_ENABLED", function() if dirty then Glow.Schedule() end end)

function Glow.Reload()
    ClearOwned()
    -- style may have changed: drop old frames, new ones are created on demand
    for button, entry in pairs(owned) do entry.frame:Hide(); owned[button] = nil end
    Update()
end

function Glow.ShowTest(seconds)
    local keys = {}
    local rd = ns.db.reminders
    for _, alert in ipairs(ns.alerts) do
        local wanted = (alert.reminder and rd.enabled and rd.glow) or (not alert.reminder and G().glow)
        if wanted and ns.Pref(alert, "enabled") and ns.Pref(alert, "glow") and #alert.glow > 0 then
            local key = "test_" .. alert.key
            keys[#keys + 1] = key
            Glow.Set(key, alert.glow, true, nil, nil, true)
        end
    end
    C_Timer.After(seconds, function()
        for _, key in ipairs(keys) do Glow.Set(key, nil, false) end
    end)
end
