-- SpellBeacon default alerts for every class.
--
-- Kinds:
--   aura     a buff on you (a proc). Drawn by the client's native aura display, so it works in combat.
--   usable   a reactive ability the game unlocks (Overpower after a dodge, Riposte after a parry, ...).
--   execute  an ability for an enemy at or below a share of its health (Execute, Hammer of Wrath).
--
-- ids are WoW Classic / Forever spell IDs. Forever reworked some classes and its new auras have IDs that
-- aren't published yet, so every alert also lists its English name(s): out of combat SpellBeacon looks
-- buffs up by name and remembers any new ID it finds (see Auras.lua).
--
-- glow:  spell names whose action buttons glow while the alert is up.
-- art:   a Retail-style overlay texture in Interface\SpellActivationOverlay\ (optional; skipped if missing).
-- side:  where the overlay art goes: "both" (mirrored left and right), "left" or "right".
-- off:   true = disabled by default (informational rather than "press this now").

local _, ns = ...

ns.CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

ns.DEFAULT_ALERTS = {
    WARRIOR = {
        { key = "overpower", kind = "usable", name = "Overpower", ids = { 7384, 7887, 11584, 11585 },
          art = "Sudden_Death", note = "After your target dodges (and Forever's Bloodthrill on Rend targets)." },
        { key = "revenge", kind = "usable", name = "Revenge", ids = { 6572, 6574, 7379, 11600, 11601, 25288 },
          art = "Sword_and_Board", note = "After you block, dodge or parry." },
        { key = "victoryrush", kind = "usable", name = "Victory Rush", ids = { 402927 },
          note = "After you kill an enemy that gives experience or honor." },
        { key = "execute", kind = "execute", name = "Execute", ids = { 5308, 20658, 20660, 20661, 20662 },
          pct = 20, art = "Sudden_Death", note = "Target at or below 20% health." },
        { key = "warrior_enrage", kind = "aura", name = "Enrage", ids = { 12880, 14201, 14202, 14203, 14204 },
          note = "Fury: extra damage after taking a hit (Forever rework)." },
        { key = "warrior_flurry", kind = "aura", name = "Flurry", ids = { 12966, 12967, 12968, 12969, 12970 },
          off = true, note = "Attack speed after a critical strike." },
    },
    PALADIN = {
        { key = "hammerofwrath", kind = "execute", name = "Hammer of Wrath", ids = { 24275, 24274, 24239 },
          pct = 20, note = "Target at or below 20% health." },
        { key = "paladin_vengeance", kind = "aura", name = "Vengeance", ids = { 20050, 20052, 20053, 20054, 20055 },
          off = true, note = "Retribution: damage after a critical strike." },
        { key = "paladin_redoubt", kind = "aura", name = "Redoubt", ids = { 20128, 20131, 20132, 20133, 20134 },
          off = true, note = "Protection: block chance after being hit (Forever: any melee hit)." },
    },
    HUNTER = {
        { key = "mongoosebite", kind = "usable", name = "Mongoose Bite", ids = { 1495, 14269, 14270, 14271 },
          note = "After you dodge (and Forever's Expose Prey)." },
        { key = "counterattack", kind = "usable", name = "Counterattack", ids = { 19306, 20909, 20910, 1242634 },
          note = "After you parry." },
        { key = "hunter_quickshots", kind = "aura", name = "Quick Shots", ids = { 6150 },
          art = "GenericArc_04", note = "Improved Aspect of the Hawk: ranged haste." },
    },
    ROGUE = {
        { key = "riposte", kind = "usable", name = "Riposte", ids = { 14251 }, note = "After you parry." },
        { key = "rogue_cutthroat", kind = "aura", name = "Cutthroat", ids = {}, glow = { "Ambush" },
          art = "GenericArc_02", note = "Forever Subtlety: Ambush without Stealth." },
        { key = "rogue_remorseless", kind = "aura", name = "Remorseless", ids = { 14143, 14149 },
          names = { "Remorseless", "Remorseless Attacks" }, off = true,
          note = "Crit chance after a kill." },
    },
    PRIEST = {
        { key = "priest_focusedcasting", kind = "aura", name = "Focused Casting", ids = { 27828 },
          art = "GenericArc_05", note = "Martyrdom: no pushback after being crit." },
        { key = "priest_spirittap", kind = "aura", name = "Spirit Tap", ids = { 15271 }, off = true,
          note = "Shadow: regeneration after a kill." },
    },
    SHAMAN = {
        { key = "shaman_maelstrom", kind = "aura", name = "Maelstrom Weapon", ids = { 53817, 408505 },
          glow = { "Lightning Bolt", "Chain Lightning", "Healing Wave", "Lesser Healing Wave", "Chain Heal" },
          art = "Maelstrom_Weapon", note = "Forever Enhancement: faster, cheaper next Lightning Bolt." },
        { key = "shaman_clearcasting", kind = "aura", name = "Clearcasting", ids = { 16246 },
          art = "GenericArc_05", note = "Elemental Focus: next two damage spells cost less." },
        { key = "shaman_farseer", kind = "aura", name = "Rage of the Farseer", ids = {}, off = true,
          note = "Forever Enhancement: 30% haste." },
        { key = "shaman_flurry", kind = "aura", name = "Flurry", ids = { 16257, 16277, 16278, 16279, 16280 },
          off = true, note = "Attack speed after a critical strike." },
    },
    MAGE = {
        { key = "mage_clearcasting", kind = "aura", name = "Clearcasting", ids = { 12536 },
          glow = { "Arcane Missiles", "Arcane Explosion" }, art = "Arcane_Missiles",
          note = "Arcane Concentration: next spell is free." },
        { key = "mage_hotstreak", kind = "aura", name = "Hot Streak", ids = { 48108 }, glow = { "Pyroblast" },
          art = "Hot_Streak", note = "Forever Fire: faster Pyroblast, stacks to 3." },
        { key = "mage_fingers", kind = "aura", name = "Fingers of Frost", ids = { 44544, 74396 },
          glow = { "Ice Lance" }, art = "Frozen_Fingers", note = "Forever Frost: Ice Lance proc." },
        { key = "mage_missilebarrage", kind = "aura", name = "Missile Barrage", ids = { 44401 },
          glow = { "Arcane Missiles" }, art = "Arcane_Missiles", note = "Forever Arcane: Arcane Missiles proc." },
        { key = "mage_combustion", kind = "aura", name = "Combustion", ids = { 11129, 28682 }, off = true,
          note = "Fire crit bonus, ends after 4 crits in Forever." },
    },
    WARLOCK = {
        { key = "warlock_shadowtrance", kind = "aura", name = "Shadow Trance", ids = { 17941 },
          glow = { "Shadow Bolt" }, art = "Nightfall", note = "Nightfall: instant Shadow Bolt." },
    },
    DRUID = {
        { key = "druid_clearcasting", kind = "aura", name = "Clearcasting", ids = { 16870 },
          art = "Feral_OmenOfClarity", note = "Omen of Clarity (baseline in Forever): next ability is free." },
        { key = "druid_eclipse_solar", kind = "aura", name = "Eclipse (Solar)", ids = { 48517 },
          names = { "Eclipse (Solar)", "Solar Eclipse" }, glow = { "Wrath" }, art = "Eclipse_Sun", side = "right",
          note = "Forever Balance: Nature empowered." },
        { key = "druid_eclipse_lunar", kind = "aura", name = "Eclipse (Lunar)", ids = { 48518 },
          names = { "Eclipse (Lunar)", "Lunar Eclipse", "Eclipse" }, glow = { "Starfire" }, art = "Eclipse_Moon",
          side = "left", note = "Forever Balance: faster Starfire after Wrath." },
        { key = "druid_naturesgrace", kind = "aura", name = "Nature's Grace", ids = { 16886 },
          art = "Natures_Grace", note = "Faster next spell after a crit." },
        { key = "druid_berserk", kind = "aura", name = "Berserk", ids = { 50334 }, off = true,
          note = "Forever Feral capstone." },
    },
}

-- Sounds offered in the options. kit = SOUNDKIT key, id = fallback sound kit ID.
ns.SOUNDS = {
    { key = "raidwarning", label = "Raid Warning", kit = "RAID_WARNING", id = 8959 },
    { key = "readycheck",  label = "Ready Check",  kit = "READY_CHECK", id = 8960 },
    { key = "alarm",       label = "Alarm",        kit = "ALARM_CLOCK_WARNING_3", id = 12889 },
    { key = "mapping",     label = "Map Ping",     kit = "MAP_PING", id = 3175 },
    { key = "whisper",     label = "Whisper",      kit = "TELL_MESSAGE", id = 3081 },
}

ns.ART_PATH = "Interface\\SpellActivationOverlay\\"
