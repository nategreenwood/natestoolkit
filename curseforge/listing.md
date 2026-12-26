# CurseForge listing for Nate's Toolkit

Fill in https://authors.curseforge.com/ → **Create Project** with these values. The project exists (1851791); when
the description below changes, paste it again on the project's **Description** tab.

| Field | Value |
|---|---|
| Game | World of Warcraft |
| Project type | Addons |
| Name | Nate's Toolkit |
| Summary | Combat HUD for WoW Forever with a modern look: Retail-style spell alerts and button glows, buff reminders, unit frames with a DoT kill marker, nameplates and tooltips you set up by clicking, totem timers. Works in combat. |
| Primary category | Combat |
| Additional categories | Unit Frames, Buffs & Debuffs, Nameplates, HUDs |
| Logo / avatar | `curseforge/logo.png` (512×512, made by `curseforge/make-logo.ps1`): a toolbox with a wrench and a hammer in a riveted steel octagon. Since 2.3.0; upload it on the project's avatar if CurseForge still shows the old beam logo |
| Source | https://github.com/nategreenwood/natestoolkit |
| Issues | https://github.com/nategreenwood/natestoolkit/issues |
| License | MIT License |
| Description | Everything below the line, pasted with the editor set to **Markdown** |

First file: upload `dist/NatesToolkit-<version>.zip` (`.\build.ps1` makes it), with release type **Release** and the game version set to the **WoW Forever** version (1.60.x). Paste the matching GitHub release notes as the changelog.

---

![Nate's Toolkit](https://raw.githubusercontent.com/nategreenwood/natestoolkit/v2.3.0/curseforge/logo.png)

# Nate's Toolkit

**A combat HUD for WoW Forever** (and the Classic clients). See your procs, know when to press Overpower or Execute, never forget Lightning Shield again, see when your DoTs will finish a target off, and keep track of your debuffs and totems on the nameplates. All of it works **in combat**, even though Forever hides buff and health data from addons during a fight.

## Features

### A modern look, or the classic one
Everything Nate's Toolkit draws shares one clean style: dark flat panels, thin black borders, flat bars and one blue accent, in the options, the three editors, the unit frames, tooltips, alerts, buff reminders and totem timers. Prefer Blizzard's look? **Look → Classic** on the General tab brings back Blizzard-style bars, the golden proc ring and round portraits, and keeps your sizes and positions.

### Everything one click away
`/ntk` opens a **General** page with what you change most:
- a card for each **click-to-edit editor** (unit frames, nameplates, tooltips), showing whether that part is on
- an on/off switch for every feature, with a button to the rest of its settings
- the Modern or Classic look, and **one font** for all of the addon's text in the game
- the main sizes: alert and reminder icons, unit frames, tooltips and the attack sword
- **Preview everything**, and one button that unlocks every movable box so you can drag it into place

Close an editor and you're back on the page you came from.

![The General page of the options](https://raw.githubusercontent.com/nategreenwood/natestoolkit/master/curseforge/screenshots/options-general.jpg)

*The General page (`/ntk`): a card for each editor, quick actions, every feature's switch, one font and the main sizes.*

### Proc alerts
Clearcasting, Shadow Trance, Hot Streak, Fingers of Frost, Maelstrom Weapon, Eclipse, Nature's Grace and more. Each alert shows:
- the spell icon with its timer and stacks
- a thin frame with a pulsing blue border (or, with the Classic look, the golden Blizzard proc ring with marching ants)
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

![Buff reminder showing MISSING beside the target frame](https://raw.githubusercontent.com/nategreenwood/natestoolkit/master/curseforge/screenshots/nameplate-sipcheck-buff-reminder.jpg)

*Lightning Shield has dropped: its red MISSING reminder sits beside the target frame. On the left, SipCheck's OK line under the target's nameplate.*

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

### Unit frames
Modern player and target frames, laid out in a **click-and-drag editor**: click any part to change it, drag texts and icons, resize with the mouse wheel. Three quick styles (Modern, Minimal, Classic).
- Health and power bars with **incoming heals** and **absorb shields**, portrait (3D, picture or class icon), cast bar, target debuffs, status icons and combo points.
- **Floating numbers** for damage, heals, dodges, parries and misses.
- **DoT marker:** a highlighted stretch at the end of the target's health bar shows what your DoTs will still take off, and a **skull** appears when they'll kill it. It learns your real tick sizes as they land.
- **Range mark:** a green check while your target is in range of your main attack, a red X when it isn't.
- **DoesItDiePlus support:** its kill marks, cast damage, heals and shields show on these frames.

![The unit frame editor](https://raw.githubusercontent.com/nategreenwood/natestoolkit/master/curseforge/screenshots/unit-frame-editor.jpg)

*The unit frame editor (`/ntk frames`): every part of the frame is outlined; click one to change it. On the right, the target frame's preview.*

### Nameplates
- **A look of its own:** a flat, bordered bar with the name above it, the level and health % inside, a cast bar and a soft glow on your target and focus. Set it up in a **click-to-edit editor** (`/ntk plates`).
- **Level colours:** the level shows how tough an enemy is for you: grey, green, yellow, orange or red, and red ?? for bosses. Prefer plain white, or no level at all? One tick each.
- **Friendly NPCs** get simpler plates in the same style: their name with their `<title>` under it (Innkeeper, Trade Supplies).
- **Friendly players** get a plate of their own: a centred name in class colours, their title and `<guild>`, and a health bar that shows always, only on your target and focus, or never. Show the title **with the name** ("Sergeant Tamsin Ashdown") or on its own line, put the title and guild **above the bar** or under it, and choose the bar's colour, size and texts.
- **First name and surname:** players' plates show both of their WoW Forever names, or only the first name if you prefer.
- **Buffs on friendly plates** (players and NPCs) with timers that keep running in combat: all of them, or only the ones you cast.
- While another nameplate addon is loaded (EUI Nameplates, Plater, KuiNameplates, ...), it keeps the look and Nate's Toolkit only adds the extras below.
- **Your debuffs** with timers above each enemy plate (all of yours, or your class's key ones).
- **Buffs you can dispel or purge** (Magic buffs, enrages) on your target's plate, with a blue edge.
- The **DoT marker and kill skull** on your target's plate.
- A **red skull in execute range**, the cast icon when you can **interrupt**, and combo points under your target.
- Players' **title** and **&lt;guild&gt;** under their plate.
- With **[SipCheck](https://github.com/nategreenwood/sipcheck)** installed, its Drink / OK mana advice under your target's plate: a water bottle or a green tick, with the cost after it if you want.
- **Your focus's plate** gets what your target's gets, except the totem bar, with a border in its own colour (violet by default). One switch turns it off.

![A nameplate and the target frame in combat](https://raw.githubusercontent.com/nategreenwood/natestoolkit/master/curseforge/screenshots/nameplates-in-combat.jpg)

*In combat: your debuffs with timers above the plate, the green range check, the DoT marker on the bar and "» YOU" for who it's targeting. Top right, the target frame with damage numbers and Lightning Shield's live timer.*

![The nameplate editor](https://raw.githubusercontent.com/nategreenwood/natestoolkit/master/curseforge/screenshots/nameplate-editor.jpg)

*The nameplate editor (`/ntk plates`): click a part of a sample plate to change it, and drag the name, level or health text to move it. The samples include friendly NPCs with their `<title>` and a friendly player.*

### Tooltips
The game tooltip your way, set up in a **click-to-edit editor** with a live sample of an enemy player, a friendly player, a mob and an item:
- Background, border (in class, reaction or item quality colours), font and scale.
- At the game's spot, **following the cursor**, or at a fixed spot you drag into place.
- Unit lines in the order you choose (drag them in the sample): name with title and raid icon, guild or NPC title, level, race and class, reaction, **who they're targeting**, who in your group targets them, quest lines, NPC ID.
- **Friendly players** set up on their own: which lines they get, their name colour, guild rank and a class-coloured border.
- With **[SipCheck](https://github.com/nategreenwood/sipcheck)**: a **Drink / OK** icon on mobs, with "~420 (8 kills)" if you want it.
- **Health and power bars**, item level, item ID and icon, spell IDs, and hiding tooltips in combat.
- Gives way to another tooltip addon while it's loaded: that addon keeps the look and Nate's Toolkit only adds its lines.

![The tooltip editor](https://raw.githubusercontent.com/nategreenwood/natestoolkit/master/curseforge/screenshots/tooltip-editor.jpg)

*The tooltip editor (`/ntk tips`) with its mob sample, including SipCheck's mana line.*

### Scrolling combat text
Damage, heals and messages that scroll past in **three areas you drag into place**. It's off until you turn it on: tick it on the General tab, or type `/ntk sct on`.
- **Incoming:** damage, heals, dodges, parries and misses on you.
- **Outgoing:** damage, dodges, parries and misses on your target, and heals when your target is friendly.
- **Status:** buffs and debuffs gained and lost, entering and leaving combat, experience and, if you want, the items you loot.
- Each area has its own switch, text size, scroll direction, distance, speed and alignment, and you pick what it shows.
- **Critical hits are bigger**, and damage is coloured by school (fire orange, frost blue, nature green, ...).
- Short numbers (1.2K), its own font if you like, and a switch for the game's own numbers over enemies, so you don't see every hit twice.

WoW Forever doesn't tell addons who hit your target, so in a group *Outgoing* shows everyone's hits on it. One tick leaves that area out while you're in a group.

![The Combat Text tab of the options](https://raw.githubusercontent.com/nategreenwood/natestoolkit/master/curseforge/screenshots/combat-text-options.jpg)

*The Combat Text tab (`/ntk sct`): each area has its own settings, greyed out here until you tick **Show scrolling combat text**.*

### Bags
All your bags in **one window, sorted into groups you can move**. It's off until you turn it on: tick it on the General tab, or type `/ntk bags on`.
- **Groups:** equipment, consumables, quest items, trade goods, hearthstones, junk and more, plus groups you make yourself. Drop an item on a group's name to move it there.
- **Pin a group anywhere:** drag Hearthstones to the bottom right corner and it stays there, also when the window grows.
- **Search** by name, type, slot, quality or item level, and **sort** by quality, name, type, item level or bag.
- **See which bag an item is in** by a background or outline in each bag's colour.
- **Swap a bag without the chore:** one click moves everything in it to your other bags. It checks first whether there's room.
- Item levels, quality colours, a glow on new items, and one click to sell your junk at a vendor.
- **What you can't use is greyed out**, such as a weapon you haven't learned or armour for another class.
- **Works with Pawn:** if you have that addon, its green arrow marks the items that are an upgrade.

Already using Baganator, Bagnon or another bag addon? It keeps your bags until you turn it off. The bank window stays the game's own.

### Totem timers (shaman)
Your four totems with countdowns, in a movable bar or above your target's nameplate. Right-click a totem in the bar to cancel it.

### Attack indicator
A sword that stays **silver** while you're idle and turns **red** while you auto-attack (melee, Auto Shot or wand). There are 7 sword styles, and you can move and resize it.

![The Attack tab with the 7 sword styles](https://raw.githubusercontent.com/nategreenwood/natestoolkit/master/curseforge/screenshots/attack-indicator-options.jpg)

*The Attack tab: pick one of the 7 swords and when it shows (`/aa`).*

### Fully configurable
- **Defaults for all nine classes**, including Forever's reworked procs.
- **Per-alert switches:** turn each alert on or off, and its sound, glow and art separately.
- **Your own alerts:** add any proc, reactive ability or buff reminder by spell name or ID.
- **Look and layout:** modern or classic look, icon size, spacing, grow direction, time on screen, opacity, sounds, overlay art size and opacity, button glow style (Blizzard proc glow or pulsing border), combat-only mode, and drag-to-place anchors.
- **Easy to find:** Options → AddOns → Nate's Toolkit, the addon-compartment button, or `/ntk`. One lock and one reset for every movable box.

![The Alerts tab of the options](https://raw.githubusercontent.com/nategreenwood/natestoolkit/master/curseforge/screenshots/options-alerts.jpg)

*The Alerts tab: each class's alerts and reminders, with Sound, Glow and Art per alert, and a box to add your own.*

## How it works in combat
WoW Forever hides buff data and enemy health from addons during a fight. Nate's Toolkit never reads those hidden values:
- **Procs and buff reminders:** the game draws them itself through its native aura display, and Nate's Toolkit adds its decoration on top.
- **Execute alerts:** the game fades them using a health curve.
- **Unit frames and the DoT marker:** the game's own status bars fill from the hidden health, so the frames, the marker and the kill skull never need to read it.
- **Scrolling combat text:** the game hides the amounts, but still draws them for the addon. So they can be shown, but not added up or filtered by size.

Spell IDs for Forever's reworked procs aren't published yet. Nate's Toolkit learns them by name the first time it sees each proc **out of combat**. Type `/ntk status` to see what your client supports and why any alert or reminder isn't showing.

## Commands

| Command | |
|---|---|
| `/ntk` | Options |
| `/ntk test` | Preview alerts, glows, reminders, the attack sword and combat text (if it's on) |
| `/ntk lock` / `unlock` | Move anything: alerts, overlay art, reminders, totem bar, combat text, attack sword |
| `/ntk add <spell>` | Add a custom proc alert |
| `/ntk addreactive <spell>` | Add a custom reactive alert |
| `/ntk addreminder <spell>` | Add a custom buff reminder |
| `/ntk custom` / `remove <name>` | List or remove alerts you added |
| `/ntk buffs` | List your buffs with their spell IDs |
| `/ntk frames` | Unit frame editor |
| `/ntk tips` | Tooltip editor |
| `/ntk plates` | Nameplate editor |
| `/ntk sct` | Scrolling combat text options; add `on`, `off` or `test` to switch it or preview it |
| `/ntk bags` | Open or close the bag window; add `on`, `off`, `sort`, `reset` or `options` |
| `/ntk dots` | What the DoT marker tracks, and which spell measures range |
| `/ntk reset` | Put everything back in its default place |
| `/ntk status` | Diagnostics |
| `/aa` | Attack indicator options |

## Feedback
Found an alert that misfires, or a proc your class should have? Open an issue on [GitHub](https://github.com/nategreenwood/natestoolkit/issues) and include the output of `/ntk status`.

## Credits and inspiration
- **Blizzard's Spell Activation Overlay and proc glow (Retail):** the look Nate's Toolkit recreates.
- **SpellActivationOverlay:** brought Blizzard's proc overlays to Classic.
- **ProcDoc:** proc alerts for WoW Forever.
- **TriggerGlow (UsefulPlatesAndTooltips) by Ironship:** fading alerts with a health curve when health is hidden.
- **DoesItDiePlus:** the DoT kill marker idea; Nate's Toolkit also feeds its marks onto its own frames.
- **HealBot and DandersFrames:** the native aura display technique.
- **Proc Alerts (KodeMan), ProcGlow and WeakAuras:** the wider proc-alert family.

No code from these addons is included.
