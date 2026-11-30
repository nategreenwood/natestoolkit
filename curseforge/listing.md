# CurseForge listing for Nate's Toolkit

Fill in https://authors.curseforge.com/ → **Create Project** with these values.

| Field | Value |
|---|---|
| Game | World of Warcraft |
| Project type | Addons |
| Name | Nate's Toolkit |
| Summary | Combat HUD toolkit for WoW Forever: Retail-style proc/reactive/execute alerts, button glows, buff reminders, modern unit frames with a drag-and-drop editor, and an auto-attack sword. Works in combat. |
| Primary category | Combat |
| Additional categories | Unit Frames, Buffs & Debuffs, HUDs |
| Logo / avatar | `curseforge/logo.png` (512×512) |
| Source | https://github.com/nategreenwood/natestoolkit |
| Issues | https://github.com/nategreenwood/natestoolkit/issues |
| License | MIT License |
| Description | Everything below the line, pasted with the editor set to **Markdown** |

First file: upload `dist/NatesToolkit-<version>.zip` (`.\build.ps1` makes it), with release type **Release** and the game version set to the **WoW Forever** version (1.60.x). Paste the matching GitHub release notes as the changelog.

---

![Nate's Toolkit](https://raw.githubusercontent.com/nategreenwood/natestoolkit/master/curseforge/logo.png)

# Nate's Toolkit

**Retail-style spell alerts for WoW Forever** (and the Classic clients). See your procs, know when to press Overpower or Execute, never forget Lightning Shield again, and get all of it **in combat**, even though Forever hides buff and health data from addons during a fight.

## Features

### Proc alerts
Clearcasting, Shadow Trance, Hot Streak, Fingers of Frost, Maelstrom Weapon, Eclipse, Nature's Grace and more. Each alert shows:
- the spell icon with its timer and stacks
- a golden Blizzard-style proc ring with marching ants
- the spell name and a sound
- Retail-style **overlay art** beside your character
- a glow on the action button you should press

### Reactive and execute alerts
- **Reactive:** Overpower, Revenge, Riposte, Mongoose Bite, Counterattack and Victory Rush light up the moment they become usable.
- **Execute range:** Execute and Hammer of Wrath light up when your target drops below the threshold (20% by default, adjustable).

### Buff reminders
A small HUD for buffs you need to keep up:
- **Missing:** a red **MISSING** icon, a sound, and a glow on the button to recast it.
- **About to run out:** a yellow countdown.
- **Buffs that are up:** can optionally show with their timer and charges.

Defaults for every class:

| Class | Reminders |
|---|---|
| Shaman | Lightning Shield (or Water Shield), weapon imbues |
| Warrior | Battle Shout |
| Priest | Fortitude, Inner Fire |
| Mage | Arcane Intellect, armors |
| Warlock | Demon Armor |
| Druid | Mark of the Wild |
| Hunter | Aspects |
| Paladin | Blessings, auras |
| Rogue | Poisons |

### Attack indicator
A sword that stays **silver** while you're idle and turns **red** while you auto-attack (melee, Auto Shot or wand). There are 7 sword styles, and you can move and resize it.

### Fully configurable
- **Defaults for all nine classes**, including Forever's reworked procs.
- **Per-alert switches:** turn each alert on or off, and its sound, glow and art separately.
- **Your own alerts:** add any proc, reactive ability or buff reminder by spell name or ID.
- **Look and layout:** icon size, spacing, grow direction, time on screen, opacity, sounds, overlay art size and opacity, button glow style (Blizzard proc glow or pulsing border), combat-only mode, and drag-to-place anchors.
- **Where to change it:** Options → AddOns → Nate's Toolkit, the addon-compartment button, or `/ntk`.

## How it works in combat
WoW Forever hides buff data and enemy health from addons during a fight. Nate's Toolkit never reads those hidden values:
- **Procs and buff reminders:** the game draws them itself through its native aura display, and Nate's Toolkit adds its decoration on top.
- **Execute alerts:** the game fades them using a health curve.

Spell IDs for Forever's reworked procs aren't published yet. Nate's Toolkit learns them by name the first time it sees each proc **out of combat**. Type `/ntk status` to see what your client supports and why any alert or reminder isn't showing.

## Commands

| Command | |
|---|---|
| `/ntk` | Options |
| `/ntk test` | Preview alerts, glows and reminders |
| `/ntk lock` / `unlock` | Move the alerts, overlay art and reminder HUD |
| `/ntk add <spell>` | Add a custom proc alert |
| `/ntk addreactive <spell>` | Add a custom reactive alert |
| `/ntk addreminder <spell>` | Add a custom buff reminder |
| `/ntk custom` / `remove <name>` | List or remove alerts you added |
| `/ntk buffs` | List your buffs with their spell IDs |
| `/ntk status` | Diagnostics |
| `/aa` | Attack indicator options |

## Feedback
Found an alert that misfires, or a proc your class should have? Open an issue on [GitHub](https://github.com/nategreenwood/natestoolkit/issues) and include the output of `/ntk status`.

## Credits and inspiration
- **Blizzard's Spell Activation Overlay and proc glow (Retail):** the look Nate's Toolkit recreates.
- **SpellActivationOverlay:** brought Blizzard's proc overlays to Classic.
- **ProcDoc:** proc alerts for WoW Forever.
- **TriggerGlow (UsefulPlatesAndTooltips) by Ironship:** fading alerts with a health curve when health is hidden.
- **HealBot and DandersFrames:** the native aura display technique.
- **Proc Alerts (KodeMan), ProcGlow and WeakAuras:** the wider proc-alert family.

No code from these addons is included.
