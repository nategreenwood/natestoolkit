-- Nate's Toolkit combat probe (/ntk sctprobe): finds out what this client tells addons during a fight, for
-- scrolling combat text. It draws nothing and does nothing until it's started. While it runs it notes which
-- events arrive, which of their fields are hidden (secret values), and what can still be done with a hidden number.
--
-- The findings go to NatesToolkitDB.combatProbe (the last few runs), written to disk by the game on /reload.
--
--   * Never saved: names, chat text, GUIDs or a hidden value itself. Only event names, unit tokens (target,
--     nameplate), kinds ("secret", "number"), readable hit sizes, and the spell IDs of your own casts.
--   * COMBAT_LOG_EVENT and COMBAT_LOG_EVENT_UNFILTERED are never registered: on this client that is forbidden and
--     pops up the "addon has been blocked" window.
--   * No console variable is changed, only read.

local _, ns = ...
local C = ns.C

local P = {}
ns.CombatProbe = P

local DEFAULT_SECONDS, MIN_SECONDS, MAX_SECONDS = 60, 10, 600
local KEEP_RUNS = 5
local MAX_TIMELINE = 500
local MAX_FIELDS = 8

-- Events without a handler of their own below: counted, with the kind of each field.
local EVENTS = {
    "COMBAT_LOG_MESSAGE",                       -- the combat log's ready-made lines (protected text)
    "DAMAGE_METER_COMBAT_SESSION_UPDATED", "DAMAGE_METER_CURRENT_SESSION_UPDATED",
    "PARTY_KILL", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP",
}
-- Chat lines that could become status messages: only whether the line can be read.
local CHAT_EVENTS = {
    "CHAT_MSG_COMBAT_XP_GAIN", "CHAT_MSG_COMBAT_HONOR_GAIN", "CHAT_MSG_COMBAT_FACTION_CHANGE",
    "CHAT_MSG_COMBAT_MISC_INFO", "CHAT_MSG_COMBAT_HOSTILE_DEATH", "CHAT_MSG_LOOT", "CHAT_MSG_MONEY", "CHAT_MSG_SKILL",
}
-- The game's own floating text, for a "hide the game's numbers" option. Newer clients add _v2 to the names.
local CVARS = {
    "enableFloatingCombatText", "floatingCombatTextCombatDamage", "floatingCombatTextCombatHealing",
    "floatingCombatTextCombatDamageAllAutos", "floatingCombatTextCombatLogPeriodicSpells",
    "floatingCombatTextPetMeleeDamage", "floatingCombatTextPetSpellDamage", "floatingCombatTextReactives",
    "floatingCombatTextFloatMode", "floatingCombatTextAuras", "floatingCombatTextCombatState",
    "floatingCombatTextDodgeParryMiss", "floatingCombatTextEnergyGains", "floatingCombatTextHonorGains",
    "floatingCombatTextRepChanges", "floatingCombatTextLowManaHealth", "WorldTextScale", "nameplateShowEnemies",
    "nameplateShowFriends",
}

local run          -- the run being recorded (a table in the saved settings), or nil
local runToken = 0 -- so an old run's timer can't stop a newer one
local startedAt = 0
local pairAt, targetHits, plateHits -- this frame's hits on the target not paired up yet, by "target" and by its plate

---------------------------------------------------------------------------
-- Noting things down
---------------------------------------------------------------------------

local function Bump(t, key) t[key] = (t[key] or 0) + 1 end

local function Sub(t, key)
    if not t[key] then t[key] = {} end
    return t[key]
end

-- What a value is, never the value. A secret is tested for first: comparing one, even with nil, is an error.
local function Kind(v)
    if C.IsSecret(v) then
        local ok, ty = pcall(type, v)
        return (ok and not C.IsSecret(ty)) and ("secret " .. ty) or "secret"
    end
    if type(v) == "string" and v:find("|K", 1, true) then return "protected text" end
    return type(v)
end

-- The value when it can be read, "secret" otherwise.
local function Safe(v)
    if C.IsSecret(v) then return "secret" end
    return v
end

-- An error or result as short plain text, safe to save.
local function Note(v)
    if C.IsSecret(v) then return "secret" end
    return (tostring(v):gsub("^.-%.lua:%d+: ", ""):sub(1, 120))
end

-- Counts one event under where (in combat or not) > source > what, with the kind of each field.
local function Tally(source, what, names, ...)
    local entry = Sub(Sub(Sub(run.seen, ns.InCombat() and "combat" or "calm"), source), what)
    Bump(entry, "count")
    local fields = Sub(entry, "fields")
    for i = 1, math.min(MAX_FIELDS, select("#", ...)) do
        Bump(Sub(fields, names and names[i] or ("arg" .. i)), Kind((select(i, ...))))
    end
end

local function Timeline(entry)
    if #run.timeline >= MAX_TIMELINE then Bump(run, "timelineSkipped") return end
    entry.t = math.floor((GetTime() - startedAt) * 1000 + 0.5)
    table.insert(run.timeline, entry)
end

---------------------------------------------------------------------------
-- What can be done with a hit's number (the first hidden one and the first readable one of a run)
---------------------------------------------------------------------------

local lab -- an invisible frame for the texts below

-- A new text each time: one that has held a hidden value may stay marked, which would spoil the next test.
local function LabText()
    if not lab then
        lab = CreateFrame("Frame", nil, UIParent)
        lab:SetSize(200, 30)
        lab:SetPoint("CENTER")
        lab:SetAlpha(0)
    end
    lab:Show()
    local fs = lab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("CENTER")
    return fs
end

local function TryNumber(amount)
    local results = {}
    local function Try(name, fn)
        local ok, v = pcall(fn)
        results[name] = ok and ("ok, " .. Kind(v)) or ("error: " .. Note(v))
    end
    Try("format %s", function() return string.format("%s", amount) end)
    Try("format %d", function() return string.format("%d", amount) end)
    Try("join with ..", function() return "-" .. amount end)
    Try("AbbreviateNumbers", function() return AbbreviateNumbers(amount) end)
    Try("BreakUpLargeNumbers", function() return BreakUpLargeNumbers(amount) end)
    Try("add 0", function() return amount + 0 end)
    Try("compare", function() return amount > 100 end)
    -- a curve would give "hide small hits" for hidden numbers: the opacity comes out hidden, SetAlpha takes it
    Try("curve", function()
        local curve = C_CurveUtil.CreateCurve()
        curve:AddPoint(0, 0)
        curve:AddPoint(100, 0)
        curve:AddPoint(101, 1)
        local alpha = curve:Evaluate(amount)
        LabText():SetAlpha(alpha)
        return alpha
    end)
    -- does the text still have a size, and can it still be moved and faded, once it holds the number?
    local fs = LabText()
    Try("SetText", function() fs:SetText(string.format("-%s", amount)) end)
    Try("GetText after", function() return fs:GetText() end)
    Try("GetStringWidth after", function() return fs:GetStringWidth() end)
    Try("SetPoint after", function()
        fs:ClearAllPoints()
        fs:SetPoint("CENTER", 0, 5)
    end)
    Try("SetAlpha after", function() fs:SetAlpha(0.5) end)
    return results
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local COMBAT_FIELDS = { "action", "flags", "amount", "school" }

local function OnUnitCombat(unit, action, flags, amount, school)
    local where, isTarget
    if C.IsSecret(unit) then
        where = "hidden unit"
    else
        local token = tostring(unit)
        isTarget = token == "target" or C.Ask(UnitIsUnit, token, "target") == true
        where = token:gsub("%d+", "")
        if where == "nameplate" then
            where = (C.Ask(UnitCanAttack, "player", token) == false and "friendly nameplate" or "enemy nameplate")
            if isTarget then where = "target's nameplate" end
        end
        -- the same hit may arrive twice, for "target" and for the target's nameplate: count how often
        -- (GetTime stands still within a frame, and one frame can hold several hits, so each is paired only once)
        local now = GetTime()
        if pairAt ~= now then pairAt, targetHits, plateHits = now, 0, 0 end
        if where == "target" then
            if plateHits > 0 then plateHits = plateHits - 1; Bump(run, "sameHitTwice") else targetHits = targetHits + 1 end
        elseif where == "target's nameplate" then
            if targetHits > 0 then targetHits = targetHits - 1; Bump(run, "sameHitTwice") else plateHits = plateHits + 1 end
        end
    end
    Tally("UNIT_COMBAT " .. where, C.IsSecret(action) and "hidden" or tostring(action), COMBAT_FIELDS,
        action, flags, amount, school)
    Timeline({ e = "hit", unit = where, action = Safe(action), flags = Safe(flags), amount = Safe(amount),
        school = Safe(school), ofTarget = isTarget or nil })

    local slot
    if C.IsSecret(amount) then slot = "hiddenNumber"
    elseif type(amount) == "number" and amount > 0 then slot = "readableNumber" end
    if slot and not run[slot] then run[slot] = TryNumber(amount) end
end

-- The feed behind the game's own floating text. Its details can only be asked for while the event runs.
local function OnCombatText(kind)
    local name = C.IsSecret(kind) and "hidden" or tostring(kind)
    local get = (C_CombatText and C_CombatText.GetCurrentEventInfo) or GetCurrentCombatTextEventInfo
    if type(get) ~= "function" then
        Tally("COMBAT_TEXT_UPDATE", name, nil)
    else
        local function Got(ok, ...)
            if ok then Tally("COMBAT_TEXT_UPDATE", name, nil, ...)
            else run.combatTextError = Note((...)) end
        end
        Got(pcall(get))
    end
    Timeline({ e = "feed", kind = name })
end

local ON = {
    UNIT_COMBAT = OnUnitCombat,
    COMBAT_TEXT_UPDATE = OnCombatText,
    UNIT_SPELLCAST_SUCCEEDED = function(unit, castGUID, spellID)
        Tally("UNIT_SPELLCAST_SUCCEEDED", C.IsSecret(unit) and "hidden" or tostring(unit), { "unit", "cast", "spell" },
            unit, castGUID, spellID)
        Timeline({ e = "cast", unit = Safe(unit), spell = Safe(spellID) })
    end,
    PLAYER_REGEN_DISABLED = function() Timeline({ e = "combat starts" }) end,
    PLAYER_REGEN_ENABLED = function() Timeline({ e = "combat ends" }) end,
    COMBAT_LOG_MESSAGE = function(...)
        Tally("COMBAT_LOG_MESSAGE", "line", { "text", "red", "green", "blue", "order" }, ...)
        -- when a line lands next to a hit is what could tell your own hits from other people's
        local _, r, g, b = ...
        Timeline({ e = "log line", r = Safe(r), g = Safe(g), b = Safe(b) })
    end,
}

-- The game reports a forbidden call with an event and carries on: note it if the probe caused one.
local function OnBlocked(event, addon, func)
    if Safe(addon) == ns.ADDON_NAME then Sub(run, "blocked")[Note(func)] = event end
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...)
    if not run then return end
    local ok, err
    if event == "ADDON_ACTION_FORBIDDEN" or event == "ADDON_ACTION_BLOCKED" then
        ok, err = pcall(OnBlocked, event, ...)
    elseif ON[event] then
        ok, err = pcall(ON[event], ...)
    elseif event:find("^CHAT_MSG") then
        ok, err = pcall(Tally, event, "line", { "text" }, (...))
    else
        ok, err = pcall(Tally, event, "event", nil, ...)
    end
    if not ok then Bump(Sub(run, "errors"), event .. ": " .. Note(err)) end
end)

-- Registers an event, noting how that went: a client without the event refuses it.
local function Listen(event, unit)
    if C_EventUtils and C.Ask(C_EventUtils.IsEventValid, event) == false then
        run.events[event] = "not on this client"
        return
    end
    local ok, err
    if unit then ok, err = pcall(frame.RegisterUnitEvent, frame, event, unit, "pet")
    else ok, err = pcall(frame.RegisterEvent, frame, event) end
    run.events[event] = ok and (C.Ask(frame.IsEventRegistered, frame, event) == false and "refused" or "listening")
        or ("error: " .. Note(err))
end

---------------------------------------------------------------------------
-- The client: which functions exist, the restrictions in force, and the floating-text settings
---------------------------------------------------------------------------

local function ReadCVar(name)
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    local ok, v = pcall(get, name)
    if ok and not C.IsSecret(v) and v ~= nil then return tostring(v) end
end

local function DescribeClient()
    local info = { functions = {}, answers = {}, cvars = {} }
    local ok, version, build, _, toc = pcall(GetBuildInfo)
    if ok then info.version, info.build, info.toc = Safe(version), Safe(build), Safe(toc) end
    info.inGroup = C.Ask(IsInGroup)
    info.inInstance = C.Ask(IsInInstance)
    if ns.playerClass then info.class = ns.playerClass end

    for _, api in ipairs({ "C_CombatText", "C_CombatLog", "C_DamageMeter", "C_Secrets", "C_StringUtil", "C_CurveUtil" }) do
        local names = {}
        if type(_G[api]) == "table" then
            for k, v in pairs(_G[api]) do if type(v) == "function" then names[#names + 1] = tostring(k) end end
        end
        table.sort(names)
        info.functions[api] = #names > 0 and table.concat(names, ", ") or "missing"
    end
    -- questions without arguments that say how strict the client is right now
    for api, names in pairs({
        C_CombatLog = { "IsCombatLogRestricted" },
        C_Secrets = { "HasSecretRestrictions", "ShouldAurasBeSecret", "ShouldCooldownsBeSecret" },
        C_DamageMeter = { "IsDamageMeterAvailable" },
    }) do
        for _, name in ipairs(names) do
            local fn = type(_G[api]) == "table" and _G[api][name]
            local answer = "missing"
            if type(fn) == "function" then
                local called, v = pcall(fn)
                answer = called and Note(v) or ("error: " .. Note(v))
            end
            info.answers[api .. "." .. name] = answer
        end
    end

    for _, name in ipairs(CVARS) do
        info.cvars[name] = ReadCVar(name)
        info.cvars[name .. "_v2"] = ReadCVar(name .. "_v2")
    end
    -- and any others this client has
    local all = (C_Console and C_Console.GetAllCommands) or ConsoleGetAllCommands
    local listed, commands = pcall(all)
    if listed and type(commands) == "table" then
        for _, c in pairs(commands) do
            local name = type(c) == "table" and Safe(c.command)
            local lower = type(name) == "string" and name:lower() or ""
            if lower:find("combattext", 1, true) or lower:find("worldtext", 1, true) then
                info.cvars[name] = ReadCVar(name)
            end
        end
    else
        info.cvarList = "not available"
    end
    return info
end

---------------------------------------------------------------------------
-- Report (a short version in chat; everything is in the saved settings)
---------------------------------------------------------------------------

local function Runs()
    if type(ns.db.combatProbe) ~= "table" then ns.db.combatProbe = {} end
    return ns.db.combatProbe
end

-- Total events of a source, and how many had a hidden / a readable amount.
local function Count(actions)
    local total, hidden, readable = 0, 0, 0
    for _, entry in pairs(actions) do
        total = total + (entry.count or 0)
        for kind, n in pairs(entry.fields and entry.fields.amount or {}) do
            if kind:find("^secret") then hidden = hidden + n elseif kind == "number" then readable = readable + n end
        end
    end
    return total, hidden, readable
end

function P.Report()
    local runs = Runs()
    local r = runs[#runs]
    if not r then ns.Print("No probe results yet. Start one with /ntk sctprobe, then fight something.") return end
    ns.Print("Combat probe, " .. tostring(r.when) .. (r.finished and "" or " (not finished)") .. ":")
    for _, where in ipairs({ "combat", "calm" }) do
        local sources = {}
        for source in pairs(r.seen[where] or {}) do sources[#sources + 1] = source end
        table.sort(sources)
        if #sources > 0 then ns.Print(where == "combat" and " In combat:" or " Out of combat:") end
        for _, source in ipairs(sources) do
            local total, hidden, readable = Count(r.seen[where][source])
            local amounts = ""
            if hidden + readable > 0 then
                amounts = string.format(" (amounts: |cff40ff40%d readable|r, |cffffaa00%d hidden|r)", readable, hidden)
            end
            ns.Print(string.format("  %s: %d%s", source, total, amounts))
        end
    end
    if not next(r.seen) then ns.Print("  |cffffaa00nothing arrived. Did you fight something while it ran?|r") end
    local feed = (r.seen.combat and r.seen.combat.COMBAT_TEXT_UPDATE) or (r.seen.calm and r.seen.calm.COMBAT_TEXT_UPDATE)
    if not feed then
        ns.Print("  |cffffaa00The game's own combat text feed stayed silent.|r Try a second run with Options > Combat > " ..
            "Scrolling Combat Text for Self turned on.")
    end
    if r.blocked then ns.Print("  |cffff8080The game blocked a call; it's in the saved results.|r") end
    if r.errors then ns.Print("  |cffff8080The probe hit an error; it's in the saved results.|r") end
end

---------------------------------------------------------------------------
-- Start and stop
---------------------------------------------------------------------------

function P.Stop()
    if not run then ns.Print("The combat probe isn't running.") return end
    frame:UnregisterAllEvents()
    run.finished = true
    run.seconds = math.floor(GetTime() - startedAt + 0.5)
    run = nil
    if lab then lab:Hide() end
    P.Report()
    ns.Print("Done. Type |cffffd200/reload|r to save the full results to disk.")
end

function P.Start(seconds)
    if run then ns.Print("The combat probe is already running. /ntk sctprobe stop ends it.") return end
    seconds = math.max(MIN_SECONDS, math.min(MAX_SECONDS, math.floor(seconds or DEFAULT_SECONDS)))
    local runs = Runs()
    -- a new run goes straight into the saved settings, so a /reload halfway keeps what there is
    run = { when = date("%Y-%m-%d %H:%M"), addon = ns.VERSION, seen = {}, timeline = {}, events = {} }
    table.insert(runs, run)
    while #runs > KEEP_RUNS do table.remove(runs, 1) end
    startedAt, pairAt = GetTime(), nil

    Listen("ADDON_ACTION_FORBIDDEN")
    Listen("ADDON_ACTION_BLOCKED")
    local ok, info = pcall(DescribeClient)
    if ok then run.client = info else Bump(Sub(run, "errors"), "client: " .. Note(info)) end
    -- the feed reports on one unit; it's you unless something changed it
    local setUnit = (C_CombatText and C_CombatText.SetActiveUnit) or CombatTextSetActiveUnit
    if type(setUnit) == "function" then
        local set, err = pcall(setUnit, "player")
        run.feedUnit = set and "set" or ("error: " .. Note(err))
    else
        run.feedUnit = "missing"
    end
    Listen("UNIT_COMBAT")
    Listen("COMBAT_TEXT_UPDATE")
    Listen("UNIT_SPELLCAST_SUCCEEDED", "player")
    Listen("PLAYER_REGEN_DISABLED")
    Listen("PLAYER_REGEN_ENABLED")
    for _, event in ipairs(EVENTS) do Listen(event) end
    for _, event in ipairs(CHAT_EVENTS) do Listen(event) end

    runToken = runToken + 1
    local token = runToken
    C_Timer.After(seconds, function() if run and token == runToken then P.Stop() end end)
    ns.Print("Combat probe running for " .. seconds .. " seconds. Go and fight: hit and get hit, cast, use a DoT and " ..
        "a heal if you have them, and keep enemy nameplates on (V). /ntk sctprobe stop ends it early.")
end

-- /ntk sctprobe [seconds | stop | report | clear]
function P.Command(arg)
    arg = (arg or ""):lower()
    if arg == "stop" then P.Stop()
    elseif arg == "report" then P.Report()
    elseif arg == "clear" then
        if run then ns.Print("The combat probe is running. /ntk sctprobe stop ends it.") return end
        ns.db.combatProbe = nil
        ns.Print("Combat probe results cleared.")
    elseif arg == "" or tonumber(arg) then P.Start(tonumber(arg))
    else ns.Print("/ntk sctprobe [seconds | stop | report | clear]") end
end
