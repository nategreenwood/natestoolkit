-- Nate's Toolkit attack indicator (formerly the AttackAlert addon): a sword that stays silver while idle and
-- lights up red while you auto-attack.
--
--   PLAYER_ENTER_COMBAT / PLAYER_LEAVE_COMBAT     -> melee auto-attack on/off
--   START_AUTOREPEAT_SPELL / STOP_AUTOREPEAT_SPELL -> Auto Shot / wand Shoot on/off
--   PLAYER_REGEN_DISABLED / PLAYER_REGEN_ENABLED   -> in combat (for "only in combat")

local _, ns = ...
local C = ns.C

local Attack = {}
ns.Attack = Attack

Attack.DEFAULTS = {
    enabled       = true,
    style         = "blade",
    size          = 64,
    point         = { "CENTER", "UIParent", "CENTER", 0, -160 },
    locked        = true,
    visibility    = "always",   -- always | combat | attacking
    pulse         = true,
    includeRanged = true,
    sound         = false,
    idleAlpha     = 0.85,
}

local state = { melee = false, ranged = false, combat = false, test = false }
local wasAttacking = false
local testToken = 0
local db

local sword = ns.CreateSword(UIParent, "NatesToolkitAttackIndicator")
local frame = sword.frame
Attack.sword = sword

frame:SetFrameStrata("MEDIUM")
frame:SetClampedToScreen(true)
frame:SetMovable(true)
frame:EnableMouse(false)
frame:RegisterForDrag("LeftButton")
frame:Hide()

local mover = CreateFrame("Frame", nil, frame)
mover:SetAllPoints()
mover:SetFrameLevel(frame:GetFrameLevel() + 5)
local moverBg = mover:CreateTexture(nil, "BACKGROUND")
moverBg:SetPoint("TOPLEFT", -4, 4)
moverBg:SetPoint("BOTTOMRIGHT", 4, -4)
moverBg:SetColorTexture(0.2, 0.55, 1, 0.25)
local moverText = mover:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
moverText:SetPoint("TOP", frame, "BOTTOM", 0, -6)
moverText:SetText("Drag to move  -  /aa lock")
mover:Hide()

frame:SetScript("OnDragStart", function(self) if not db.locked then self:StartMoving() end end)
frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint()
    db.point = { point, "UIParent", relPoint, x, y }
end)
frame:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" and ns.OpenOptions then ns.OpenOptions("attack") end
end)
frame:SetScript("OnEnter", function(self)
    if db.locked then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Nate's Toolkit attack indicator")
    GameTooltip:AddLine("Left-drag to move, right-click for options", 1, 1, 1)
    GameTooltip:Show()
end)
frame:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function ApplyPosition()
    local p = db.point
    frame:ClearAllPoints()
    frame:SetPoint(p[1], UIParent, p[3], p[4], p[5])
end

function Attack.Refresh()
    if not db then return end
    local attacking = (state.test or state.melee or (db.includeRanged and state.ranged)) and true or false
    local unlocked = not db.locked
    local show = db.enabled and (unlocked or attacking or db.visibility == "always"
        or (db.visibility == "combat" and state.combat))

    sword:SetAttacking(attacking)
    frame:SetAlpha((attacking or unlocked) and 1 or db.idleAlpha)
    frame:EnableMouse(unlocked and db.enabled)
    mover:SetShown(unlocked)
    frame:SetShown(show and true or false)

    if attacking and not wasAttacking and db.sound and not state.test then
        pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
    end
    wasAttacking = attacking
end

function Attack.Apply()
    if not db then return end
    sword:SetStyle(db.style)
    sword:SetSize(db.size)
    sword:SetPulse(db.pulse)
    ApplyPosition()
    Attack.Refresh()
end

function Attack.ResetPosition()
    db.point = ns.CopyDefaults(Attack.DEFAULTS.point, {})
    ApplyPosition()
end

function Attack.RestoreDefaults()
    wipe(db)
    ns.CopyDefaults(Attack.DEFAULTS, db)
    Attack.Apply()
end

function Attack.StartTest(seconds)
    testToken = testToken + 1
    local token = testToken
    state.test = true
    Attack.Refresh()
    C_Timer.After(seconds or 5, function()
        if token == testToken then
            state.test = false
            Attack.Refresh()
        end
    end)
end

local function SyncState()
    local isCurrent = (C_Spell and C_Spell.IsCurrentSpell) or IsCurrentSpell
    local isRepeat = (C_Spell and C_Spell.IsAutoRepeatSpell) or IsAutoRepeatSpell
    state.melee = C.Ask(isCurrent, 6603) == true -- Auto Attack
    state.ranged = C.Ask(isRepeat, 75) == true or C.Ask(isRepeat, 5019) == true
    state.combat = C.Ask(UnitAffectingCombat, "player") == true
end

-- Called from Core once saved variables are loaded.
function Attack.Init()
    db = ns.CopyDefaults(Attack.DEFAULTS, ns.db.attack)
    ns.db.attack = db
    if not ns.STYLE_BY_KEY[db.style] then db.style = ns.DEFAULT_STYLE end
    Attack.db = db
    Attack.Apply()
end

ns.On("PLAYER_ENTERING_WORLD", function() SyncState(); Attack.Refresh() end)
ns.On("PLAYER_ENTER_COMBAT",    function() state.melee = true;   Attack.Refresh() end)
ns.On("PLAYER_LEAVE_COMBAT",    function() state.melee = false;  Attack.Refresh() end)
ns.On("START_AUTOREPEAT_SPELL", function() state.ranged = true;  Attack.Refresh() end)
ns.On("STOP_AUTOREPEAT_SPELL",  function() state.ranged = false; Attack.Refresh() end)
ns.On("PLAYER_REGEN_DISABLED",  function() state.combat = true;  Attack.Refresh() end)
ns.On("PLAYER_REGEN_ENABLED",   function() state.combat = false; Attack.Refresh() end)
ns.On("PLAYER_DEAD", function() state.melee, state.ranged = false, false; Attack.Refresh() end)

-- /aa keeps working for the attack indicator
SLASH_SPELLBEACONATTACK1 = "/aa"
SlashCmdList.SPELLBEACONATTACK = function(input)
    if not db then return end
    local cmd, arg = (input or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "" then
        ns.OpenOptions("attack")
        return
    elseif cmd == "lock" or cmd == "unlock" then
        db.locked = (cmd == "lock")
        ns.Print(cmd == "lock" and "sword locked" or "sword unlocked - drag it, then /aa lock")
    elseif cmd == "test" then
        Attack.StartTest(5)
        return
    elseif cmd == "reset" then
        Attack.ResetPosition()
    elseif cmd == "style" then
        local n = tonumber(arg)
        if n and ns.STYLES[n] then db.style = ns.STYLES[n].key end
    elseif cmd == "size" then
        local n = tonumber(arg)
        if n and n >= 24 and n <= 160 then db.size = math.floor(n + 0.5) end
    else
        ns.Print("/aa (options) | lock | unlock | test | reset | style 1-" .. #ns.STYLES .. " | size 24-160")
        return
    end
    Attack.Apply()
    if ns.RefreshOptions then ns.RefreshOptions() end
end
