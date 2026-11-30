-- Nate's Toolkit default alerts for every class.
--
-- Kinds:
--   aura     a buff on you (a proc). Drawn by the client's native aura display, so it works in combat.
--   usable   a reactive ability the game unlocks (Overpower after a dodge, Riposte after a parry, ...).
--   execute  an ability for an enemy at or below a share of its health (Execute, Hammer of Wrath).
--
-- ids are WoW Classic / Forever spell IDs. Forever reworked some classes and its new auras have IDs that
-- aren't published yet, so every alert also lists its English name(s): out of combat Nate's Toolkit looks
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

-- Buff reminders: the buff HUD (Reminders.lua) shows these while they are missing (and, optionally, while
-- up with their timer and charges).
--   buff    a buff on you; any of `names` / `ids` counts (so Prayer of Fortitude satisfies Fortitude).
--           `cast` lists the spells you cast for it (the reminder only appears if you know one of them).
--   weapon  a temporary weapon enchant (shaman imbues, rogue poisons) on `slot` 16 (main hand) / 17 (off hand).
ns.DEFAULT_REMINDERS = {
    WARRIOR = {
        { key = "rem_battleshout", kind = "buff", name = "Battle Shout",
          ids = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 } },
    },
    PALADIN = {
        { key = "rem_blessing", kind = "buff", name = "Blessing",
          names = { "Blessing of Might", "Blessing of Wisdom", "Blessing of Kings", "Blessing of Salvation",
              "Blessing of Light", "Blessing of Sanctuary", "Greater Blessing of Might", "Greater Blessing of Wisdom",
              "Greater Blessing of Kings", "Greater Blessing of Salvation", "Greater Blessing of Light",
              "Greater Blessing of Sanctuary" },
          cast = { "Blessing of Might", "Blessing of Wisdom", "Blessing of Kings" },
          ids = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 19742, 19850, 19852, 19853, 19854, 25290,
              20217, 1038, 19977, 19978, 19979, 20911, 20912, 20913, 20914, 25782, 25916, 25894, 25918, 25898,
              25895, 25890, 25899 }, note = "Any blessing counts." },
        { key = "rem_paladinaura", kind = "buff", name = "Paladin Aura",
          names = { "Devotion Aura", "Retribution Aura", "Concentration Aura", "Shadow Resistance Aura",
              "Frost Resistance Aura", "Fire Resistance Aura", "Sanctity Aura" },
          cast = { "Devotion Aura", "Retribution Aura", "Concentration Aura" },
          ids = { 465, 10290, 643, 10291, 1032, 10292, 10293, 7294, 10298, 10299, 10300, 10301, 19746, 19876,
              19895, 19896, 19888, 19897, 19898, 19891, 19899, 19900, 20218 }, note = "Any aura counts." },
        { key = "rem_righteousfury", kind = "buff", name = "Righteous Fury", ids = { 25780 }, off = true,
          note = "Protection: threat." },
    },
    HUNTER = {
        { key = "rem_aspect", kind = "buff", name = "Aspect",
          names = { "Aspect of the Hawk", "Aspect of the Monkey", "Aspect of the Cheetah", "Aspect of the Pack",
              "Aspect of the Wild", "Aspect of the Beast", "Aspect of the Viper" },
          cast = { "Aspect of the Hawk", "Aspect of the Monkey" },
          ids = { 13165, 14318, 14319, 14320, 14321, 14322, 25296, 13163, 5118, 13159, 20043, 20190, 13161 },
          note = "Any aspect counts." },
        { key = "rem_trueshot", kind = "buff", name = "Trueshot Aura", ids = { 19506, 20905, 20906 }, off = true },
    },
    ROGUE = {
        { key = "rem_poison_mh", kind = "weapon", name = "Main-hand poison", slot = 16, minLevel = 20 },
        { key = "rem_poison_oh", kind = "weapon", name = "Off-hand poison", slot = 17, minLevel = 20 },
    },
    PRIEST = {
        { key = "rem_fortitude", kind = "buff", name = "Power Word: Fortitude",
          names = { "Power Word: Fortitude", "Prayer of Fortitude" },
          ids = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564 } },
        { key = "rem_innerfire", kind = "buff", name = "Inner Fire", ids = { 588, 7128, 602, 1006, 10951, 10952 } },
        { key = "rem_shadowform", kind = "buff", name = "Shadowform", ids = { 15473 }, off = true },
    },
    SHAMAN = {
        { key = "rem_shield", kind = "buff", name = "Lightning Shield",
          names = { "Lightning Shield", "Water Shield" }, cast = { "Lightning Shield", "Water Shield" },
          ids = { 324, 325, 905, 945, 8134, 10431, 10432 },
          note = "Lightning Shield or Water Shield counts. Shows its charges while up." },
        { key = "rem_imbue_mh", kind = "weapon", name = "Main-hand imbue", slot = 16,
          cast = { "Windfury Weapon", "Flametongue Weapon", "Rockbiter Weapon", "Frostbrand Weapon" } },
        { key = "rem_imbue_oh", kind = "weapon", name = "Off-hand imbue", slot = 17,
          cast = { "Windfury Weapon", "Flametongue Weapon", "Rockbiter Weapon", "Frostbrand Weapon" } },
    },
    MAGE = {
        { key = "rem_intellect", kind = "buff", name = "Arcane Intellect",
          names = { "Arcane Intellect", "Arcane Brilliance" },
          ids = { 1459, 1460, 1461, 10156, 10157, 23028 } },
        { key = "rem_magearmor", kind = "buff", name = "Armor",
          names = { "Ice Armor", "Frost Armor", "Mage Armor", "Molten Armor" },
          cast = { "Ice Armor", "Frost Armor", "Mage Armor", "Molten Armor" },
          ids = { 168, 7300, 7301, 7302, 7320, 10219, 10220, 6117, 22782, 22783 }, note = "Any armor counts." },
    },
    WARLOCK = {
        { key = "rem_demonarmor", kind = "buff", name = "Demon Armor",
          names = { "Demon Armor", "Demon Skin" }, cast = { "Demon Armor", "Demon Skin" },
          ids = { 687, 696, 706, 1086, 11733, 11734, 11735 } },
    },
    DRUID = {
        { key = "rem_motw", kind = "buff", name = "Mark of the Wild",
          names = { "Mark of the Wild", "Gift of the Wild" },
          ids = { 1126, 5232, 6756, 5234, 8907, 9884, 9885, 21849, 21850 } },
        { key = "rem_thorns", kind = "buff", name = "Thorns", ids = { 467, 782, 1075, 8914, 9756, 9910 }, off = true },
        { key = "rem_omen", kind = "buff", name = "Omen of Clarity", ids = { 16864 }, off = true,
          note = "Only if Omen of Clarity is a buff you cast in your version." },
    },
}

-- Nameplates: your class's key debuffs (used when "only my class's key debuffs" is chosen). Names are
-- turned into the spell IDs your character knows; DoTs use the same ID for the spell and the debuff.
ns.PLATE_DEBUFFS = {
    WARRIOR = { "Rend", "Sunder Armor", "Thunder Clap", "Demoralizing Shout", "Hamstring", "Mortal Strike", "Deep Wounds", "Piercing Howl" },
    PALADIN = { "Judgement of Light", "Judgement of Wisdom", "Judgement of the Crusader", "Judgement of Justice", "Hammer of Justice" },
    HUNTER  = { "Serpent Sting", "Hunter's Mark", "Viper Sting", "Scorpid Sting", "Concussive Shot", "Wing Clip", "Wyvern Sting" },
    ROGUE   = { "Rupture", "Garrote", "Expose Armor", "Kidney Shot", "Cheap Shot", "Gouge", "Sap", "Hemorrhage", "Deadly Poison", "Crippling Poison", "Wound Poison" },
    PRIEST  = { "Shadow Word: Pain", "Devouring Plague", "Vampiric Embrace", "Mind Flay", "Holy Fire", "Shadow Weaving", "Psychic Scream" },
    SHAMAN  = { "Flame Shock", "Frost Shock", "Stormstrike", "Earth Shock" },
    MAGE    = { "Polymorph", "Frostbolt", "Fireball", "Ignite", "Fire Vulnerability", "Pyroblast", "Frost Nova", "Cone of Cold", "Winter's Chill" },
    WARLOCK = { "Corruption", "Curse of Agony", "Immolate", "Siphon Life", "Curse of the Elements", "Curse of Shadow", "Curse of Weakness",
                "Curse of Recklessness", "Curse of Tongues", "Curse of Exhaustion", "Fear", "Drain Life", "Drain Soul", "Drain Hope", "Banish" },
    DRUID   = { "Moonfire", "Insect Swarm", "Rake", "Rip", "Faerie Fire", "Faerie Fire (Feral)", "Entangling Roots", "Demoralizing Roar", "Hibernate" },
}

-- Spells that interrupt a cast (the nameplate interrupt marker is on by default if you know one).
ns.INTERRUPTS = {
    WARRIOR = { "Pummel", "Shield Bash" }, ROGUE = { "Kick" }, SHAMAN = { "Earth Shock", "Wind Shear" },
    MAGE = { "Counterspell" }, WARLOCK = { "Spell Lock" }, DRUID = { "Bash", "Feral Charge" },
    PRIEST = { "Silence" }, PALADIN = { "Hammer of Justice" }, HUNTER = { "Scatter Shot", "Silencing Shot" },
}

-- Execute-range spells (the nameplate execute marker is on by default if you know one).
ns.EXECUTES = { "Execute", "Hammer of Wrath" }

-- Sounds offered in the options. kit = SOUNDKIT key, id = fallback sound kit ID.
ns.SOUNDS = {
    { key = "raidwarning", label = "Raid Warning", kit = "RAID_WARNING", id = 8959 },
    { key = "readycheck",  label = "Ready Check",  kit = "READY_CHECK", id = 8960 },
    { key = "alarm",       label = "Alarm",        kit = "ALARM_CLOCK_WARNING_3", id = 12889 },
    { key = "mapping",     label = "Map Ping",     kit = "MAP_PING", id = 3175 },
    { key = "whisper",     label = "Whisper",      kit = "TELL_MESSAGE", id = 3081 },
}

ns.ART_PATH = "Interface\\SpellActivationOverlay\\"
