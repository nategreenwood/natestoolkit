-- Nate's Toolkit tooltip editor (WYSIWYG), in the style of the unit frame editor.
--
-- A sample tooltip (an enemy player, a friendly player, a mob or an item) is drawn with the same code as the real
-- ones and redrawn on every change. Click a line, the border or a bar of the sample to edit it; drag a line up or
-- down to move it. The list on the left has every part, a tick to switch each line on and off, and arrows to reorder
-- them. Friendly players have a part of their own; on their sample, a click opens it.

local _, ns = ...
local C = ns.C

local E = {}
ns.TooltipEditor = E

E.element = "general"
E.sample = "mob"

local panel
local containers = {}
local listRows = {}
local sampleTabs = {}
local TT = ns.Tooltip

local function Cfg() return ns.db.tooltip end
local function Controls() return ns.UFEditor.Controls end

local function Changed()
    TT.Reload() -- redraws the editor too (TT.Editor.Refresh)
end

---------------------------------------------------------------------------
-- Elements
---------------------------------------------------------------------------

local FIXED = {
    { key = "general",  label = "General" },
    { key = "combat",   label = "In combat" },
    { key = "position", label = "Position" },
    { key = "look",     label = "Background and border" },
    { key = "font",     label = "Font and size" },
}
local AFTER = {
    { key = "friendly", label = "Friendly players" },
    { key = "health", label = "Health bar" },
    { key = "power",  label = "Power bar" },
    { key = "items",  label = "Item and spell tooltips" },
}

local function Label(key)
    for _, d in ipairs(FIXED) do if d.key == key then return d.label end end
    for _, d in ipairs(AFTER) do if d.key == key then return d.label end end
    local def = TT.LINE_DEF[key]
    return def and (def.label .. " line") or key
end

---------------------------------------------------------------------------
-- Settings for each element
---------------------------------------------------------------------------

local Th = ns.Theme
local function Accent(a) local c = Th.C.accent; return c[1], c[2], c[3], a or 1 end

local function ButtonControl(parent, text, onClick, width)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(Controls().WIDTH, 24)
    local b = Th.Button(f, width or 220, 22, text, function(self) onClick(self) end)
    b:SetPoint("LEFT")
    f.button = b
    function f:Refresh() if self.onRefresh then self.onRefresh(b) end end
    return f
end

-- A text box: saved on Enter or when it loses focus, Escape puts the saved text back.
local function InputControl(parent, label, get, set)
    local W = Controls().WIDTH
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(W, 40)
    local title = Controls().Label(f, label)
    title:SetPoint("TOPLEFT")
    local box = Th.Input(f, W, 22)
    box:SetPoint("TOPLEFT", 0, -17)
    box:SetMaxLetters(120)
    local function Save(b)
        local v = b:GetText() or ""
        if get() ~= v then set(v) end
    end
    box:SetScript("OnEnterPressed", function(b) Save(b); b:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(b) b:SetText(get() or ""); b:ClearFocus() end)
    box:SetScript("OnEditFocusLost", Save)
    function f:Refresh() if not box:HasFocus() then box:SetText(get() or "") end end
    f.box = box
    return f
end

local function NoteControl(parent, text)
    local f = CreateFrame("Frame", nil, parent)
    local W = Controls().WIDTH
    f:SetSize(W, 14)
    local fs = Controls().Label(f, "", "GameFontDisableSmall")
    fs:SetPoint("TOPLEFT")
    fs:SetWidth(W)
    function f:Refresh()
        local t = type(text) == "function" and text() or text
        fs:SetText(t)
        local h = fs:GetStringHeight()
        if type(h) ~= "number" or h < 10 then h = 12 * math.max(1, math.ceil(#t * 5 / W)) end
        self:SetHeight(math.ceil(h))
    end
    return f
end

-- Ticks in two columns. items: { { key, label }, ... }; get(key) and set(key, on).
local function TickGrid(parent, title, items, get, set)
    local W = Controls().WIDTH
    local half = math.floor(W / 2)
    local f = CreateFrame("Frame", nil, parent)
    local head = Controls().Label(f, title)
    head:SetPoint("TOPLEFT")
    f.checks = {}
    for n, it in ipairs(items) do
        local col, row = (n - 1) % 2, math.floor((n - 1) / 2)
        local cb = Th.Check(f, 14)
        cb:SetPoint("TOPLEFT", col * half + 2, -18 - row * 22)
        local fs = Controls().Label(f, it[2], "GameFontHighlightSmall")
        fs:SetPoint("LEFT", cb, "RIGHT", 6, 0)
        cb:SetHitRectInsets(0, -(half - 22), -4, -4)
        cb:SetScript("OnClick", function(self) set(it[1], self:GetChecked() and true or false) end)
        cb.key = it[1]
        f.checks[n] = cb
    end
    f:SetSize(W, 18 + math.ceil(#items / 2) * 22)
    function f:Refresh()
        for _, cb in ipairs(self.checks) do cb:SetChecked(get(cb.key) and true or false) end
    end
    return f
end

-- Shorter names for the lines in the Friendly players part's ticks.
local FRIENDLY_LINE_LABEL = {
    name = "Name", guild = "Guild", level = "Level, race, class", reaction = "Reaction", target = "Their target",
    targetedBy = "Targeted by", extra = "Quests, other addons",
}

local function FriendlyOn() return Cfg().friendly.enabled and true or false end

local function Pct(v) return math.floor(v * 100 + 0.5) .. "%" end
local function Px(v) return v .. " px" end
local ANCHORS = { { "default", "Game's spot" }, { "cursor", "Cursor" }, { "fixed", "Fixed spot" } }
local BAR_TEXT = { { "none", "None" }, { "percent", "%" }, { "value", "Value" }, { "both", "Both" } }
local TEXTURES = { { "flat", "Flat" }, { "gradient", "Gradient" }, { "smooth", "Smooth" }, { "blizzard", "Blizzard" } }

local function SipStatus()
    if type(SipCheck) ~= "table" then
        return "Needs the SipCheck addon. It learns how much mana each kind of mob costs you to kill; this line then " ..
            "shows that cost on hostile mobs, with Drink or OK, out of combat."
    end
    if type(SipCheck.GetAdviceFor) == "function" then
        return "On hostile mobs out of combat: SipCheck's cost estimate, and Drink or OK (the game compares it with " ..
            "your mana)."
    end
    return "This SipCheck only gives advice for your target, so the line shows when you hover your target. A newer " ..
        "SipCheck shows it on every mob."
end

local HINT = "Click a line, the border or a bar of the sample to edit it. Drag lines to reorder them."

-- What giving way means right now, for the General part and the banner.
local function GiveWayStatus()
    local other = TT.OtherTooltipAddon()
    if not other then
        return "No other tooltip addon is loaded, so the parts ticked above are Nate's Toolkit's."
    end
    if TT.GivingWayTo() then
        return "|cffffd200" .. other .. " is loaded|r, so it keeps the look, position, layout and bars, and Nate's " ..
            "Toolkit only adds its lines. Turn " .. other .. " off (or untick the box) to use the tooltip set up here."
    end
    return "|cffffd200" .. other .. " is loaded too.|r Two addons styling the same tooltip fight over it: tick the box " ..
        "above, or turn " .. other .. " off."
end

local function Schema(key)
    local K = Controls()
    local cfg = Cfg
    local function get(t, field) return function() return t()[field] end end
    local function set(t, field) return function(v) t()[field] = v; Changed() end end
    local function getColor(t, field) return function() return t()[field] end end
    local function setColor(t, field) return function(r, g, b)
        local c = t()[field]; c.r, c.g, c.b = r, g, b; Changed()
    end end
    local function line() return Cfg().lines[key] end
    local list = {}
    local function add(ctl, visible) ctl.visibleFn = visible; list[#list + 1] = ctl end

    return function(p)
        if key == "general" then
            add(K.Check(p, "Use Nate's Toolkit tooltips", get(cfg, "enabled"), set(cfg, "enabled")))
            add(NoteControl(p, "Each part below can be left to the game or another tooltip addon:"))
            add(K.Check(p, "Look: background, border, font", get(cfg, "skin"), set(cfg, "skin")))
            add(K.Check(p, "Position", get(cfg, "anchor"), set(cfg, "anchor")))
            add(K.Check(p, "Unit tooltips laid out as the line list", get(cfg, "layout"), set(cfg, "layout")))
            add(K.Check(p, "Health and power bars", get(cfg, "bars"), set(cfg, "bars")))
            add(K.Check(p, "Item level, ID and icon", get(cfg, "items"), set(cfg, "items")))
            add(NoteControl(p, "With the layout off, the game (or your tooltip addon) keeps its own lines and only " ..
                "the lines it doesn't have are added: reaction, target, targeted by, SipCheck, NPC ID."))
            add(K.Check(p, "Give way to another tooltip addon while it's loaded", get(cfg, "giveWay"), set(cfg, "giveWay")))
            add(NoteControl(p, GiveWayStatus))
        elseif key == "combat" then
            add(NoteControl(p, "Hide tooltips during a fight:"))
            add(K.Check(p, "Units in the world", get(cfg, "hideWorld"), set(cfg, "hideWorld")))
            add(K.Check(p, "Unit frames (yours, party, target...)", get(cfg, "hideFrames"), set(cfg, "hideFrames")))
            add(K.Check(p, "Everything else (action bars, bags...)", get(cfg, "hideOther"), set(cfg, "hideOther")))
            add(K.Check(p, "Hold Shift to see them anyway", get(cfg, "shiftShows"), set(cfg, "shiftShows")))
        elseif key == "position" then
            add(K.Choice(p, "Units in the world", get(cfg, "anchorWorld"), set(cfg, "anchorWorld"), ANCHORS))
            add(K.Choice(p, "Everything else", get(cfg, "anchorFrames"), set(cfg, "anchorFrames"), ANCHORS))
            add(K.Choice(p, "At the cursor, the tooltip sits", get(cfg, "cursorPoint"), set(cfg, "cursorPoint"),
                { { "BOTTOM", "Above" }, { "BOTTOMLEFT", "Above right" }, { "TOPLEFT", "Below right" }, { "LEFT", "Right" } }))
            add(K.Slider(p, "Cursor offset, across", get(cfg, "cursorX"), set(cfg, "cursorX"), -100, 100, 1, Px))
            add(K.Slider(p, "Cursor offset, up", get(cfg, "cursorY"), set(cfg, "cursorY"), -100, 100, 1, Px))
            local move = ButtonControl(p, "Show the fixed spot to move it", function() E.ToggleMover() end, 250)
            move.onRefresh = function(b)
                b:SetText(E.moverShown and "Done moving the fixed spot" or "Show the fixed spot to move it")
            end
            add(move)
            add(NoteControl(p, "Off on the General part: the game (or your tooltip addon) places tooltips."),
                function() return not Cfg().anchor end)
        elseif key == "look" then
            add(K.Color(p, "Background", getColor(cfg, "bg"), setColor(cfg, "bg")))
            add(K.Slider(p, "Background opacity", function() return Cfg().bg.a end,
                function(v) Cfg().bg.a = v; Changed() end, 0, 1, 0.05, Pct))
            add(K.Color(p, "Border", getColor(cfg, "border"), setColor(cfg, "border")))
            add(K.Slider(p, "Border size", get(cfg, "borderSize"), set(cfg, "borderSize"), 0, 4, 1, Px))
            add(K.Check(p, "Border in class colours (players)", get(cfg, "borderClass"), set(cfg, "borderClass")))
            add(K.Check(p, "Border in reaction colours", get(cfg, "borderReaction"), set(cfg, "borderReaction")))
            add(K.Check(p, "Border in item quality colours", get(cfg, "borderQuality"), set(cfg, "borderQuality")))
            add(K.Check(p, "Light shading at the top", get(cfg, "gradient"), set(cfg, "gradient")))
            add(NoteControl(p, "Friendly players' border is set under Friendly players."), FriendlyOn)
            add(NoteControl(p, "Off on the General part: the game's own look is used."),
                function() return not Cfg().skin end)
        elseif key == "font" then
            add(K.Slider(p, "Scale", get(cfg, "scale"), set(cfg, "scale"), 0.5, 2, 0.05, Pct))
            add(K.Choice(p, "Font", get(cfg, "font"), set(cfg, "font"),
                { { "default", "Default" }, { "friz", "Friz" }, { "arial", "Arial" }, { "morpheus", "Morpheus" } }))
            add(K.Slider(p, "Text size (the first line is 2 larger)", get(cfg, "fontSize"), set(cfg, "fontSize"), 8, 20, 1))
            add(K.Choice(p, "Outline", get(cfg, "outline"), set(cfg, "outline"),
                { { "", "None" }, { "OUTLINE", "Thin" }, { "THICKOUTLINE", "Thick" } }))
            add(NoteControl(p, "The font is the game's tooltip font, so other tooltips (bags, quests) use it too."))
        elseif key == "health" or key == "power" then
            local function bar() return Cfg()[key] end
            add(K.Check(p, key == "health" and "Show a health bar" or "Show a power bar", get(bar, "enabled"), set(bar, "enabled")))
            add(K.Slider(p, "Height", get(bar, "height"), set(bar, "height"), 2, 16, 1, Px))
            if key == "health" then
                add(K.Choice(p, "Colour", get(bar, "color"), set(bar, "color"),
                    { { "class", "Class" }, { "reaction", "Reaction" }, { "green", "Green" } }))
            else
                add(K.Check(p, "Only for mana users", get(bar, "manaOnly"), set(bar, "manaOnly")))
            end
            add(K.Choice(p, "Text", get(bar, "text"), set(bar, "text"), BAR_TEXT))
            add(K.Choice(p, "Texture", get(bar, "texture"), set(bar, "texture"), TEXTURES))
            add(NoteControl(p, "Values come from the game as they are, so the bars work in combat on WoW Forever too."))
        elseif key == "items" then
            local function item() return Cfg().item end
            add(K.Check(p, "Item lines and icon", get(cfg, "items"), set(cfg, "items")))
            add(K.Check(p, "Item level (gear)", get(item, "ilvl"), set(item, "ilvl")))
            add(K.Check(p, "Item ID", get(item, "id"), set(item, "id")))
            add(K.Check(p, "Icon beside the tooltip", get(item, "icon"), set(item, "icon")))
            add(K.Check(p, "Border in quality colours", get(cfg, "borderQuality"), set(cfg, "borderQuality")))
            add(K.Check(p, "Spell ID on spell and aura tooltips", get(cfg, "spellId"), set(cfg, "spellId")))
        elseif key == "friendly" then
            local function fr() return Cfg().friendly end
            add(K.Check(p, "Set up friendly players on their own", get(fr, "enabled"), set(fr, "enabled")))
            add(NoteControl(p, "Party members and players of your own faction: players you can't attack. Off: they " ..
                "get the same lines and colours as everyone else."))
            local items = {}
            for _, def in ipairs(TT.LINES) do
                if def.players then items[#items + 1] = { def.key, FRIENDLY_LINE_LABEL[def.key] or def.label } end
            end
            add(TickGrid(p, "Lines on their tooltips", items,
                function(k) return Cfg().friendly.lines[k] end,
                function(k, v) Cfg().friendly.lines[k] = v; Changed() end), FriendlyOn)
            add(K.Choice(p, "Name colour", get(fr, "nameColor"), set(fr, "nameColor"),
                { { "class", "Class" }, { "reaction", "Reaction" }, { "white", "White" } }), FriendlyOn)
            add(K.Check(p, "Guild rank", get(fr, "rank"), set(fr, "rank")), FriendlyOn)
            add(K.Choice(p, "Border", get(fr, "border"), set(fr, "border"),
                { { "class", "Class" }, { "reaction", "Reaction" }, { "default", "Plain" } }), FriendlyOn)
            add(NoteControl(p, "Plain: the border colour under Background and border."), FriendlyOn)
            add(NoteControl(p, "The order of the lines, their other settings and the bars are shared with everyone else."),
                FriendlyOn)
            add(NoteControl(p, "|cffffd200The unit layout is off|r (General): only reaction, their target and targeted " ..
                "by follow these ticks."), function() return FriendlyOn() and not Cfg().layout end)
            add(NoteControl(p, "|cffffd200The look is off|r (General): the border is the game's."),
                function() return FriendlyOn() and not Cfg().skin end)
        else
            -- a unit line
            add(K.Check(p, "Show this line", get(line, "enabled"), set(line, "enabled")))
            if key == "name" then
                add(K.Choice(p, "Colour", get(line, "color"), set(line, "color"),
                    { { "class", "Class" }, { "reaction", "Reaction" }, { "white", "White" } }))
                add(K.Check(p, "Title (and surname on WoW Forever)", get(line, "title"), set(line, "title")))
                add(K.Check(p, "Raid target icon", get(line, "raidIcon"), set(line, "raidIcon")))
                add(K.Check(p, "AFK, DND, dead or offline", get(line, "status"), set(line, "status")))
                add(NoteControl(p, "The first line of the tooltip uses the larger heading font."))
            elseif key == "guild" then
                add(K.Check(p, "Guild rank", get(line, "rank"), set(line, "rank")))
                add(K.Color(p, "Guild colour", getColor(line, "color"), setColor(line, "color")))
                add(NoteControl(p, "For NPCs, their title (<Innkeeper>, <Weapon Merchant>)."))
            elseif key == "level" then
                add(K.Check(p, "Level in difficulty colours", get(line, "difficulty"), set(line, "difficulty")))
                add(K.Check(p, "Race (players)", get(line, "race"), set(line, "race")))
                add(K.Check(p, "Class in class colours", get(line, "classColor"), set(line, "classColor")))
                add(K.Check(p, "Creature type (NPCs)", get(line, "ctype"), set(line, "ctype")))
            elseif key == "reaction" then
                add(NoteControl(p, "Hostile, Unfriendly, Neutral or Friendly, in its colour."))
            elseif key == "target" then
                add(NoteControl(p, "Who they're targeting, in class colours, or a red YOU when it's you."))
            elseif key == "targetedBy" then
                add(NoteControl(p, "Members of your party or raid who have them targeted."))
            elseif key == "sipcheck" then
                add(NoteControl(p, SipStatus))
                add(InputControl(p, "Text", get(line, "format"), set(line, "format")))
                add(NoteControl(p, "Placeholders: " .. ns.SipTokenHelp() .. ". Empty: only the word."))
                add(K.Check(p, "Drink / OK word on the right", get(line, "words"), set(line, "words")))
                add(ButtonControl(p, "Default text", function()
                    set(line, "format")(TT.SIP_FORMAT)
                    set(line, "words")(true)
                    E.RefreshControls()
                end, 150))
                local b = ButtonControl(p, "SipCheck options", function()
                    if type(SipCheck) == "table" and type(SipCheck.OpenOptions) == "function" then pcall(SipCheck.OpenOptions) end
                end, 150)
                b.onRefresh = function(btn)
                    if type(SipCheck) == "table" and type(SipCheck.OpenOptions) == "function" then btn:Enable() else btn:Disable() end
                end
                add(b)
            elseif key == "extra" then
                add(NoteControl(p, "Quest objectives, a pet's owner, and lines other addons add to unit tooltips."))
            elseif key == "npcId" then
                add(NoteControl(p, "The NPC's ID (out of combat on WoW Forever)."))
            end
            if TT.LINE_DEF[key] and TT.LINE_DEF[key].players then
                local what = (key == "name" and "this line and its colour") or (key == "guild" and "this line and the rank")
                    or "this line"
                add(NoteControl(p, "Friendly players: whether they get " .. what .. " is set under Friendly players."),
                    FriendlyOn)
            end
            add(NoteControl(p, "Drag lines in the sample, or use the arrows in the list, to change the order."),
                function() return Cfg().layout end)
            if TT.LINE_DEF[key] and not TT.LINE_DEF[key].added then
                add(NoteControl(p, "|cffffd200The unit layout is off|r (General): the game shows this line its own way."),
                    function() return not Cfg().layout end)
            end
        end
        return list
    end
end

local function GetContainer(key)
    if containers[key] then return containers[key] end
    local box = CreateFrame("Frame", nil, panel.right)
    box:SetPoint("TOPLEFT")
    box:SetSize(Controls().WIDTH, 440)
    box.controls = Schema(key)(box)
    function box:Refresh()
        local y = 0
        for _, ctl in ipairs(self.controls) do
            local visible = not ctl.visibleFn or ctl.visibleFn()
            ctl:SetShown(visible)
            if visible then
                ctl:ClearAllPoints()
                ctl:SetPoint("TOPLEFT", 0, -y)
                ctl:Refresh()
                y = y + ctl:GetHeight() + 7
            end
        end
    end
    box:Hide()
    containers[key] = box
    return box
end

---------------------------------------------------------------------------
-- The sample tooltip
---------------------------------------------------------------------------

local GAME_LOOK = { bg = { r = 0.03, g = 0.03, b = 0.1, a = 0.9 }, border = { r = 0.65, g = 0.65, b = 0.7, a = 1 },
    borderSize = 1, gradient = false }

local sample, rows = nil, {}
local PAD = 10

local function Num(v, fallback) return type(v) == "number" and v or fallback end

-- On the friendly player sample (while they're set up on their own) a click on a line or the tooltip opens the
-- Friendly players part; the bars keep their own parts.
local function FriendlySample() return E.sample == "friendly" and FriendlyOn() end

local function SelectFromSample(key)
    if FriendlySample() and key ~= "game" then E.Select("friendly")
    elseif TT.LINE_DEF[key] then E.Select(key)
    elseif key == "itemLevel" or key == "itemId" or key == "item" then E.Select("items")
    elseif key == "game" then E.Select("general")
    else E.Select("look") end
end

-- The key a dragged line lands before: the first line (other than itself) below the cursor.
local function DropBefore(dragKey)
    local _, cy = GetCursorPosition()
    cy = cy / sample:GetEffectiveScale()
    for _, row in ipairs(rows) do
        if row:IsShown() and row.key ~= dragKey and TT.LINE_DEF[row.key] then
            local _, y = row:GetCenter()
            if y and cy > y then return row.key, row end
        end
    end
    return nil
end

local function MoveBefore(key, beforeKey)
    local order = Cfg().order
    for i, k in ipairs(order) do if k == key then table.remove(order, i); break end end
    local pos = #order + 1
    if beforeKey then for i, k in ipairs(order) do if k == beforeKey then pos = i; break end end end
    table.insert(order, pos, key)
end

local function NewRow(idx)
    local row = CreateFrame("Button", nil, sample)
    row:SetHeight(14)
    row.left = row:CreateFontString(nil, "ARTWORK")
    row.left:SetPoint("TOPLEFT")
    row.left:SetJustifyH("LEFT")
    row.right = row:CreateFontString(nil, "ARTWORK")
    row.right:SetPoint("TOPRIGHT")
    row.right:SetJustifyH("RIGHT")
    row.sel = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    row.sel:SetPoint("TOPLEFT", -4, 1)
    row.sel:SetPoint("BOTTOMRIGHT", 4, -1)
    row.sel:SetColorTexture(Accent(0.18))
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", -4, 1)
    hl:SetPoint("BOTTOMRIGHT", 4, -1)
    hl:SetColorTexture(1, 1, 1, 0.08)
    row:RegisterForClicks("LeftButtonUp")
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnClick", function(self) SelectFromSample(self.key) end)
    row:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if FriendlySample() and self.key ~= "game" then
            GameTooltip:AddLine(Label("friendly"))
            GameTooltip:AddLine(TT.LINE_DEF[self.key] and Cfg().layout and "Click to edit, drag up or down to move"
                or "Click to edit", 1, 1, 1)
            GameTooltip:Show()
            return
        end
        GameTooltip:AddLine(Label(TT.LINE_DEF[self.key] and self.key or (self.key == "game" and "general")
            or ((self.key == "item" or self.key == "itemLevel" or self.key == "itemId") and "items") or "look"))
        if TT.LINE_DEF[self.key] and Cfg().layout then
            GameTooltip:AddLine("Click to edit, drag up or down to move", 1, 1, 1)
        elseif self.key == "game" then
            GameTooltip:AddLine("The game's own line (the unit layout is off)", 1, 1, 1)
        else
            GameTooltip:AddLine("Click to edit", 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:SetScript("OnDragStart", function(self)
        if not (TT.LINE_DEF[self.key] and Cfg().layout) then return end
        GameTooltip:Hide()
        -- the order is shared, so a friendly player's line moves for everyone; the Friendly part stays open
        if not FriendlySample() then E.Select(self.key) end
        self.dragging = true
        self:SetAlpha(0.5)
        sample.marker:Show()
        self:SetScript("OnUpdate", function()
            local _, before = DropBefore(self.key)
            sample.marker:ClearAllPoints()
            if before then
                sample.marker:SetPoint("BOTTOMLEFT", before, "TOPLEFT", -4, 0)
                sample.marker:SetPoint("BOTTOMRIGHT", before, "TOPRIGHT", 4, 0)
            else
                sample.marker:SetPoint("TOPLEFT", sample.lastRow, "BOTTOMLEFT", -4, -1)
                sample.marker:SetPoint("TOPRIGHT", sample.lastRow, "BOTTOMRIGHT", 4, -1)
            end
        end)
    end)
    row:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:SetScript("OnUpdate", nil)
        self:SetAlpha(1)
        sample.marker:Hide()
        MoveBefore(self.key, (DropBefore(self.key)))
        Changed()
    end)
    rows[idx] = row
    return row
end

local function BuildSample(parent)
    sample = CreateFrame("Button", nil, parent)
    sample:SetSize(200, 100)
    sample.skin = TT.MakeSkin(sample)
    sample.bars = TT.MakeBars(sample)
    sample.icon = sample:CreateTexture(nil, "ARTWORK")
    sample.icon:SetSize(32, 32)
    sample.icon:SetPoint("TOPRIGHT", sample, "TOPLEFT", -2, 0)
    sample.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    sample.marker = sample:CreateTexture(nil, "OVERLAY")
    sample.marker:SetHeight(2)
    sample.marker:SetColorTexture(Accent(1))
    sample.marker:Hide()
    -- gold outline when the background / border is being edited, sized with the bars
    sample.outline = CreateFrame("Frame", nil, sample)
    sample.outline.edges = {}
    for n = 1, 4 do sample.outline.edges[n] = sample.outline:CreateTexture(nil, "OVERLAY") end
    local e = sample.outline.edges
    e[1]:SetPoint("TOPLEFT", -3, 3); e[1]:SetPoint("TOPRIGHT", 3, 3); e[1]:SetHeight(1)
    e[2]:SetPoint("BOTTOMLEFT", -3, -3); e[2]:SetPoint("BOTTOMRIGHT", 3, -3); e[2]:SetHeight(1)
    e[3]:SetPoint("TOPLEFT", -3, 3); e[3]:SetPoint("BOTTOMLEFT", -3, -3); e[3]:SetWidth(1)
    e[4]:SetPoint("TOPRIGHT", 3, 3); e[4]:SetPoint("BOTTOMRIGHT", 3, -3); e[4]:SetWidth(1)
    for n = 1, 4 do e[n]:SetColorTexture(Accent(1)) end
    sample:RegisterForClicks("LeftButtonUp")
    sample:SetScript("OnClick", function() E.Select(FriendlySample() and "friendly" or "look") end)
    sample:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(Label(FriendlySample() and "friendly" or "look"))
        GameTooltip:AddLine("Click to edit", 1, 1, 1)
        GameTooltip:Show()
    end)
    sample:SetScript("OnLeave", function() GameTooltip:Hide() end)
    for _, k in ipairs({ "health", "power" }) do
        local bar = sample.bars[k]
        bar:EnableMouse(true)
        bar:SetScript("OnMouseUp", function() E.Select(k) end)
        bar:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(Label(k))
            GameTooltip:AddLine("Click to edit", 1, 1, 1)
            GameTooltip:Show()
        end)
        bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
        bar.sel = bar:CreateTexture(nil, "OVERLAY")
        bar.sel:SetPoint("TOPLEFT", -2, 2)
        bar.sel:SetPoint("BOTTOMRIGHT", 2, -2)
        bar.sel:SetColorTexture(Accent(0.35))
    end
end

local function BarSampleText(mode, pct, max)
    local cur = math.floor(max * pct + 0.5)
    if mode == "percent" then return math.floor(pct * 100 + 0.5) .. "%" end
    if mode == "value" then return tostring(cur) end
    if mode == "both" then return cur .. " | " .. math.floor(pct * 100 + 0.5) .. "%" end
    return ""
end

local function RenderSample()
    if not sample then return end
    local cfg = Cfg()
    local kind = E.sample
    local lines = TT.SampleLines(kind)
    local width, y = 0, PAD
    sample.lastRow = nil
    for idx, ln in ipairs(lines) do
        local row = rows[idx] or NewRow(idx)
        row.key = ln.key
        row.left:SetFontObject(idx == 1 and GameTooltipHeaderText or GameTooltipText)
        row.right:SetFontObject(idx == 1 and GameTooltipHeaderText or GameTooltipText)
        row.left:SetText(ln.left)
        row.left:SetTextColor(ln.lr, ln.lg, ln.lb, 1)
        local rw = 0
        if ln.hasRight then
            local text, r, g, b = ln.right, ln.rr, ln.rg, ln.rb
            -- a sample can't ask the game about your mana: show OK
            if ln.verdict then text, r, g, b = "OK", 0.35, 1, 0.35 end
            row.right:SetText(text)
            row.right:SetTextColor(r, g, b, 1)
            row.right:Show()
            rw = Num(row.right:GetStringWidth(), 0) + 18
        else
            row.right:SetText("")
            row.right:Hide()
        end
        local lw = Num(row.left:GetStringWidth(), 0)
        width = math.max(width, lw + rw)
        local h = math.max(Num(row.left:GetStringHeight(), 12), 10)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", sample, "TOPLEFT", PAD, -y)
        row:SetPoint("TOPRIGHT", sample, "TOPRIGHT", -PAD, -y)
        row:SetHeight(h)
        row.sel:SetShown(row.key == E.element or (E.element == "items" and (row.key == "itemLevel" or row.key == "itemId")))
        row:Show()
        sample.lastRow = row
        y = y + h + 2
    end
    for idx = #lines + 1, #rows do rows[idx]:Hide() end
    sample:SetSize(math.max(140, math.ceil(width) + PAD * 2), y - 2 + PAD)
    sample:SetScale(cfg.enabled and cfg.skin and cfg.scale or 1)
    sample:SetAlpha(cfg.enabled and 1 or 0.45)

    -- bars, border, icon
    local info = TT.SAMPLES[kind]
    local ext = 0
    if kind ~= "item" and cfg.bars then
        ext = TT.LayoutBars(sample.bars, cfg, true, true)
        local h, p = cfg.health, cfg.power
        local r, g, b = 0.15, 0.8, 0.25
        if h.color == "class" then r, g, b = TT.NameColor(info, "class")
        elseif h.color == "reaction" then r, g, b = TT.NameColor(info, "reaction") end
        sample.bars.health:SetMinMaxValues(0, 1)
        sample.bars.health:SetValue(info.health)
        sample.bars.health:SetStatusBarColor(r, g, b)
        sample.bars.health.text:SetText(BarSampleText(h.text, info.health, info.healthMax or 198))
        sample.bars.power:SetMinMaxValues(0, 1)
        sample.bars.power:SetValue(info.power)
        sample.bars.power:SetStatusBarColor(info.powerColor[1], info.powerColor[2], info.powerColor[3])
        sample.bars.power.text:SetText(BarSampleText(p.text, info.power, info.powerMax or 245))
        sample.bars.health.sel:SetShown(E.element == "health")
        sample.bars.power.sel:SetShown(E.element == "power")
    else
        sample.bars:Hide()
    end
    local border
    if cfg.skin then
        if kind == "item" and cfg.items and cfg.borderQuality then
            local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[TT.SAMPLE_ITEM.quality]
            if q then border = { r = q.r, g = q.g, b = q.b } end
        elseif kind ~= "item" then
            border = TT.UnitBorder(info, cfg)
        end
    end
    TT.PlaceSkin(sample.skin, cfg.skin and cfg or GAME_LOOK, ext, border)
    sample.icon:SetTexture(TT.SAMPLE_ITEM.icon)
    sample.icon:SetShown(kind == "item" and cfg.items and cfg.item.icon)
    sample.outline:ClearAllPoints()
    sample.outline:SetPoint("TOPLEFT", sample, "TOPLEFT")
    sample.outline:SetPoint("BOTTOMRIGHT", sample, "BOTTOMRIGHT", 0, -ext)
    sample.outline:SetShown(E.element == "look" or E.element == "font"
        or (E.element == "friendly" and kind == "friendly"))
end

---------------------------------------------------------------------------
-- The element list
---------------------------------------------------------------------------

local function ListButton(parent, w)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 20)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.06)
    b.bar = b:CreateTexture(nil, "ARTWORK")
    b.bar:SetPoint("TOPLEFT")
    b.bar:SetPoint("BOTTOMLEFT")
    b.bar:SetWidth(2)
    b.bar:SetColorTexture(Accent(1))
    b.bar:Hide()
    b.text = Th.Text(b, 13)
    b.text:SetJustifyH("LEFT")
    return b
end

local function Arrow(parent, up, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(16, 16)
    local base = up and "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp" or "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown"
    b:SetNormalTexture(base .. "-Up")
    b:SetPushedTexture(base .. "-Down")
    b:SetDisabledTexture(base .. "-Disabled")
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    b:SetScript("OnClick", onClick)
    return b
end

local LIST_W = 186

local function BuildList(parent)
    local function plain(def)
        local b = ListButton(parent, LIST_W)
        b.text:SetPoint("LEFT", 10, 0)
        b.text:SetText(def.label)
        b.key = def.key
        b:SetScript("OnClick", function() E.Select(def.key) end)
        listRows[#listRows + 1] = b
    end
    for _, def in ipairs(FIXED) do plain(def) end
    local header = Th.Text(parent, 12, Th.C.accent)
    header:SetText("UNIT TOOLTIP LINES")
    listRows[#listRows + 1] = { header = header, key = "_header" }
    for _, def in ipairs(TT.LINES) do
        local b = ListButton(parent, LIST_W)
        b.key, b.isLine = def.key, true
        b.check = Th.Check(b, 13)
        b.check:SetPoint("LEFT", 6, 0)
        b.check:SetScript("OnClick", function(self)
            Cfg().lines[def.key].enabled = self:GetChecked() and true or false
            Changed()
        end)
        b.text:SetPoint("LEFT", 25, 0)
        b.text:SetText(def.label)
        b.up = Arrow(b, true, function() TT.MoveLine(def.key, -1); Changed() end)
        b.up:SetPoint("RIGHT", -18, 0)
        b.down = Arrow(b, false, function() TT.MoveLine(def.key, 1); Changed() end)
        b.down:SetPoint("RIGHT", -2, 0)
        b:SetScript("OnClick", function() E.Select(def.key) end)
        listRows[#listRows + 1] = b
    end
    for _, def in ipairs(AFTER) do plain(def) end
end

local function LayoutList()
    local order = Cfg().order
    local pos = {}
    for i, k in ipairs(order) do pos[k] = i end
    local lines, others = {}, {}
    for _, r in ipairs(listRows) do
        if r.isLine then lines[#lines + 1] = r else others[#others + 1] = r end
    end
    table.sort(lines, function(a, b) return (pos[a.key] or 99) < (pos[b.key] or 99) end)
    local y = 0
    local function place(r)
        if r.header then
            r.header:ClearAllPoints()
            r.header:SetPoint("TOPLEFT", panel.list, "TOPLEFT", 4, -(y + 6))
            y = y + 22
            return
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", panel.list, "TOPLEFT", 0, -y)
        local on = r.key == E.element
        local c = Th.C.select
        r.bg:SetColorTexture(c[1], c[2], c[3], on and 0.55 or 0)
        r.bar:SetShown(on)
        y = y + 21
    end
    local nFixed = #FIXED
    for i = 1, nFixed do place(others[i]) end
    place(others[nFixed + 1]) -- the header
    for _, r in ipairs(lines) do
        r.check:SetChecked(Cfg().lines[r.key].enabled and true or false)
        r.up:SetEnabled(pos[r.key] > 1)
        r.down:SetEnabled(pos[r.key] < #order)
        local tc = Cfg().lines[r.key].enabled and Th.C.text or Th.C.off
        r.text:SetTextColor(tc[1], tc[2], tc[3])
        place(r)
    end
    y = y + 6
    for i = nFixed + 2, #others do place(others[i]) end
end

---------------------------------------------------------------------------
-- The fixed spot
---------------------------------------------------------------------------

local mover
local function BuildMover()
    mover = CreateFrame("Frame", nil, UIParent)
    mover:SetSize(220, 90)
    mover:SetFrameStrata("DIALOG")
    mover:SetFrameLevel(250)
    mover:SetMovable(true)
    mover:SetClampedToScreen(true)
    mover:EnableMouse(true)
    mover:RegisterForDrag("LeftButton")
    local fill = mover:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(0.25, 0.6, 1, 0.25)
    local edges = {}
    for n = 1, 4 do edges[n] = mover:CreateTexture(nil, "BORDER"); edges[n]:SetColorTexture(0.4, 0.75, 1, 0.9) end
    edges[1]:SetPoint("TOPLEFT"); edges[1]:SetPoint("TOPRIGHT"); edges[1]:SetHeight(1)
    edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT"); edges[2]:SetHeight(1)
    edges[3]:SetPoint("TOPLEFT"); edges[3]:SetPoint("BOTTOMLEFT"); edges[3]:SetWidth(1)
    edges[4]:SetPoint("TOPRIGHT"); edges[4]:SetPoint("BOTTOMRIGHT"); edges[4]:SetWidth(1)
    local label = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("CENTER")
    label:SetText("Tooltips: fixed spot\n|cffaaaaaadrag; the bottom-right corner is kept|r")
    mover:SetScript("OnDragStart", mover.StartMoving)
    mover:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local right, bottom = self:GetRight(), self:GetBottom()
        local pr, pb = UIParent:GetRight(), UIParent:GetBottom()
        if right and bottom and pr and pb then
            Cfg().fixed.x = math.floor(right - pr + 0.5)
            Cfg().fixed.y = math.floor(bottom - pb + 0.5)
        end
        E.PlaceMover()
        Changed()
    end)
    mover:Hide()
end

function E.PlaceMover()
    if not mover then return end
    mover:ClearAllPoints()
    mover:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", Cfg().fixed.x, Cfg().fixed.y)
end

function E.ToggleMover(show)
    if show == nil then show = not E.moverShown end
    if show and not mover then BuildMover() end
    E.moverShown = show and true or false
    if mover then
        E.PlaceMover()
        mover:SetShown(E.moverShown)
    end
    E.RefreshControls()
end

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------

local function SmallButton(parent, width, text, onClick)
    return Th.Button(parent, width, 22, text, onClick)
end

local function Build()
    if panel then return end
    local f = Th.Window("NatesToolkitTooltipEditor", 860, 620, "Tooltip Editor", HINT)
    panel = f
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    f:SetFrameLevel(200)
    tinsert(UISpecialFrames, "NatesToolkitTooltipEditor") -- Esc closes it
    f:SetScript("OnHide", function() E.Close() end)
    panel.sub = f.sub

    -- element list, on a slightly lighter strip
    local list = CreateFrame("Frame", nil, f)
    list:SetPoint("TOPLEFT", 12, -64)
    list:SetSize(LIST_W, 480)
    local strip = Th.Fill(list, Th.C.panel)
    strip:ClearAllPoints()
    strip:SetPoint("TOPLEFT", -2, 2)
    strip:SetPoint("BOTTOMRIGHT", 2, -2)
    f.list = list
    BuildList(list)

    -- settings
    local header = Th.Text(f, 15, Th.C.accent)
    header:SetPoint("TOPLEFT", 214, -66)
    f.header = header
    local right = CreateFrame("Frame", nil, f)
    right:SetPoint("TOPLEFT", 214, -90)
    right:SetSize(Controls().WIDTH, 460)
    f.right = right

    -- sample area
    local area = CreateFrame("Frame", nil, f)
    area:SetPoint("TOPLEFT", 504, -64)
    area:SetPoint("BOTTOMRIGHT", -12, 44)
    Th.Fill(area, Th.C.panel)
    Th.Border(area, Th.C.border)
    f.area = area
    local x = 8
    local tabs = { { "player", "Enemy player", 88 }, { "friendly", "Friendly player", 100 }, { "mob", "Mob", 60 },
        { "item", "Item", 60 } }
    for _, s in ipairs(tabs) do
        local b = Th.Tab(area, s[3], 24, s[2], function() E.sample = s[1]; E.Refresh() end)
        b:SetPoint("TOPLEFT", x, -8)
        b.kind = s[1]
        sampleTabs[#sampleTabs + 1] = b
        x = x + s[3] + 4
    end
    local holder = CreateFrame("Frame", nil, area)
    holder:SetPoint("TOPLEFT", 0, -40)
    holder:SetPoint("BOTTOMRIGHT", 0, 30)
    BuildSample(holder)
    sample:SetPoint("TOP", holder, "TOP", 16, -20)
    local hint = Th.Text(area, 12, Th.C.muted)
    hint:SetPoint("BOTTOMLEFT", 8, 8)
    hint:SetPoint("BOTTOMRIGHT", -8, 8)
    hint:SetJustifyH("LEFT")
    hint:SetText("A sample: live tooltips also show quest lines and lines from other addons where you put them.")

    -- bottom row
    local resetAll = SmallButton(f, 150, "Restore defaults", function()
        TT.RestoreDefaults()
        ns.Print("Tooltip settings are back to their defaults.")
    end)
    resetAll:SetPoint("BOTTOMLEFT", 12, 12)
    local done = SmallButton(f, 100, "Done", function() E.Close() end)
    done:SetPoint("BOTTOMRIGHT", -12, 12)
end

function E.RefreshControls()
    if not panel or not panel:IsShown() then return end
    for _, box in pairs(containers) do box:Hide() end
    local box = GetContainer(E.element)
    box:Show()
    box:Refresh()
end

function E.Refresh()
    if not panel or not panel:IsShown() then return end
    panel.header:SetText(Label(E.element))
    local other = TT.GivingWayTo()
    panel.sub:SetText(other and ("|cffffd200" .. other .. " is loaded and styles your tooltips:|r this is how they look " ..
        "once it's off (or untick \"Give way\" in General).") or HINT)
    for _, b in ipairs(sampleTabs) do b:SetSelected(b.kind == E.sample) end
    LayoutList()
    E.RefreshControls()
    local ok, err = pcall(RenderSample)
    if not ok and ns.Report then ns.Report("tooltip editor", err) end
end

function E.Select(key)
    E.element = key
    -- show a sample where the part can be seen
    if (key == "items") and E.sample ~= "item" then E.sample = "item"
    elseif key == "friendly" then E.sample = "friendly"
    elseif (key == "sipcheck" or key == "npcId") and E.sample ~= "mob" then E.sample = "mob"
    elseif (key == "targetedBy" or key == "guild") and E.sample == "item" then E.sample = "player"
    elseif (TT.LINE_DEF[key] or key == "health" or key == "power") and E.sample == "item" then E.sample = "mob" end
    E.Refresh()
end

function E.Open()
    if not ns.db or not ns.db.tooltip then return end
    if SettingsPanel and SettingsPanel:IsShown() then pcall(HideUIPanel, SettingsPanel) end
    Build()
    TT.Editor = E
    panel:Show()
    E.Select(E.element)
end

function E.Close()
    if panel and panel:IsShown() then panel:Hide() end
    E.ToggleMover(false)
    if ColorPickerFrame and ColorPickerFrame:IsShown() then ColorPickerFrame:Hide() end
end

function E.IsOpen() return panel ~= nil and panel:IsShown() end
