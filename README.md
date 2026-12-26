# Nate's Toolkit

A combat HUD toolkit for **WoW Forever** (and the Classic clients). It includes:

- Retail-style spell alerts: procs, reactive and execute-range abilities, glowing action buttons and Blizzard's overlay art
- buff reminders
- modern player and target unit frames with a click-and-drag editor
- tooltips styled and laid out your way in a click-to-edit editor, with health and power bars, item levels and
  [SipCheck](https://github.com/nategreenwood/sipcheck)'s mana advice on mobs
- a silver/red auto-attack sword
- one bag window with item groups you can drag into place

Formerly **SpellBeacon**, which in turn replaced the AttackAlert addon.

## What it does

| Alert | Example | When it shows | Visuals |
|---|---|---|---|
| **Proc** | Clearcasting, Shadow Trance, Hot Streak, Maelstrom Weapon, Eclipse | While the buff is on you | Spell icon, timer, stacks, golden proc ring and marching ants, name, sound, overlay art, glow on the spell to press |
| **Reactive** | Overpower, Revenge, Riposte, Mongoose Bite, Counterattack, Victory Rush | While the game lets you use it | Icon, ring, name, sound, button glow |
| **Execute** | Execute, Hammer of Wrath | Hostile target at or below the threshold (default 20%) | Icon, ring, name, button glow |
| **Buff reminder** | Lightning Shield, Battle Shout, Arcane Intellect, armors, aspects, poisons, imbues | Buff missing or about to run out (and, optionally, while it's up) | Red "MISSING" icon, yellow countdown, live timer and charges, sound, glow on the button to recast |
| **Unit frames** | Your player and target frames | Always (target frame while you have a target) | Health and power bars, texts, portrait, cast bar, target debuffs, status icons and combo points, all laid out in a click-and-drag editor |
| **Nameplates** | Every nameplate, plus your Flame Shock, Corruption, Rend and so on, buffs you can dispel, execute range, interruptible casts, combo points | On nameplates | A flat, bordered look of its own, laid out in a click-and-drag editor (`/ntk plates`), with simpler plates for friendly NPCs (name and `<title>`), and it gives way to another nameplate addon while one is loaded. On top: your debuffs with timers above each plate, dispellable buffs (blue edge) on your target's plate, a red skull in execute range, the cast icon when you can interrupt, combo pips under your target, players' title and guild under their plate, who an enemy is targeting, and [SipCheck](https://github.com/nategreenwood/sipcheck)'s Drink / OK mana advice under your target when that addon is installed, as an icon (water bottle or green tick) or a word, with the cost after it if you want (set in SipCheck's options): under the plate, in SipCheck's own box, or hidden (SipCheck's own settings stay in its options; the Nameplates tab has a **SipCheck options** button). Your **focus's** plate gets what your target's gets, except the totem bar, with a border and glow in its own colour (violet by default); SipCheck's advice there needs SipCheck 2.4 or later |
| **Tooltips** | The game tooltip on units, items and spells | Whenever a tooltip shows | Background and border (by class, reaction or item quality), font and scale; at the game's spot, on the cursor or at a fixed spot; unit lines in the order you choose (name with title and raid icon, guild or NPC title, level / race / class, reaction, their target, who in your group targets them, SipCheck's Drink / OK icon, with "~420 (8 kills)" if you want, quest and other addons' lines, NPC ID); health and power bars; item level, item ID and icon; spell IDs; hide in combat |
| **Totem timers** | Your four totems (shaman) | While a totem is down | Totem icons with countdowns, in a movable bar or above your target's nameplate. Right-click a totem in the movable bar to cancel it |
| **Scrolling combat text** | Damage, heals and misses on you and on your target; buffs and debuffs gained and lost, entering and leaving combat, experience, loot | As it happens (off by default) | Texts that scroll and fade in three movable areas (incoming, outgoing, status), coloured by damage school, with bigger critical hits |
| **Bags** | Everything you carry, in one window | When you open your bags (off by default) | Items in groups (Equipment, Consumables, Hearthstones, ...) you can pin anywhere in the window, search, sorting, a colour per bag, and emptying a bag so you can swap it |
| **Attack Indicator** | Melee auto-attack, Auto Shot, wand | While auto-attacking | Sword turns from silver to red |

Every class comes with a default set (see `NatesToolkit/Data.lua`), including the abilities Forever reworked. Informational buffs (Flurry, Spirit Tap and so on) are included but off by default. You can add your own alerts, such as trinket or enchant procs, by spell name or ID.

### How it works in combat on WoW Forever

Forever runs on the modern client, which hides buff data and enemy health from addons during a fight. Nate's Toolkit never reads those hidden values:

- **Procs:** Nate's Toolkit asks the client to draw them through its native aura display (`CustomAuraContainerTemplate`), using one aura group per alert. The client decides when each alert shows and paints its icon, timer and stacks. Nate's Toolkit adds the name, ring, art, sound and button glow to that frame.
- **Execute alerts:** the client fades them using a health curve (`UnitHealthPercent` with a curve, fed straight into `SetAlpha`).
- **Reactive alerts:** these use `C_Spell.IsSpellUsable`, which the client still answers in combat.
- **Buff reminders in combat:** each reminder draws its red "missing" icon underneath, and the native aura display paints the live buff, with its timer and charges, on top. When the buff drops (say, Lightning Shield's last charge), the client removes the native icon and the red reminder shows through. Out of combat, buffs are readable, so "only show missing buffs", expiry warnings, sounds and button glows all work there. A buff that ran out during a fight sounds its alert as soon as the fight ends.
- **Scrolling combat text:** the client hides every amount and buff name, but formats and draws them for the addon. So they can be shown, not added up, compared or filtered by size. It doesn't say who hit your target either: *Outgoing* shows every hit on it, including your group's (there's a switch to leave it out in groups).
- **New spell IDs:** Forever's reworked procs have spell IDs that aren't published yet. Nate's Toolkit matches your buffs by name **out of combat** and remembers any new ID it finds. After you've seen a new proc once outside a fight, it alerts in combat too.

Type `/ntk status` in the game to see what your client supports and which alerts are still waiting to learn their ID.

## Install

```powershell
.\install.ps1
```

The script finds your WoW folder from Battle.net's records and installs Nate's Toolkit to `_forever_`. It also:

- removes the old **SpellBeacon** and **AttackAlert** addons from that folder, since Nate's Toolkit replaces both;
- the first time, copies your SpellBeacon settings over to Nate's Toolkit. Exit WoW before installing.

Other options:

```powershell
.\install.ps1 -Flavor _forever_, _classic_era_ -WowPath 'G:\Games\World of Warcraft'
```

Or extract `dist\NatesToolkit-<version>.zip` into `World of Warcraft\_forever_\Interface\AddOns\` yourself. **Fully restart WoW** afterwards, then make sure Nate's Toolkit is ticked in the AddOns list.

## Options

Open the options with `/ntk`, **Options → AddOns → Nate's Toolkit**, or the addon-compartment button by the minimap. The options and the three editors share one modern look: dark flat panels, thin borders and one blue accent. Each setting has one home tab, and the General tab repeats the ones you change most. An option that only matters while another is on is greyed out while that one is off. Over a slider the mouse wheel scrolls the page; **Shift + wheel** nudges the slider.

- **General** (the landing page): a card for each **editor** (unit frames, nameplates, tooltips) with whether it's on, **Preview everything**, **Unlock / Lock positions** and **Reset positions**; every feature's **on/off switch** with a button to its tab; the **look** (Modern: flat bars and thin black borders; Classic: Blizzard-style bars, the golden proc ring and round portraits); **one font** for all of the addon's text in the game (it shows *Mixed* while a part has its own; the settings windows keep theirs); the main **sizes** (alert icons, buff reminder icons, both unit frames, tooltips, attack indicator); then slash commands, how it works in combat, and credits. An editor opened from a tab goes back to that tab when you close it.
- **Alert Style:** how alerts look (names, timers, highlight around the icon, pop-in, combat-only, grow direction, icon size, spacing, time on screen, opacity); the alert sound and sound choice; overlay art and its size and opacity; button glow for alerts and the glow style; the execute threshold; preview and restore defaults (the look and the lock are kept).
- **Alerts:** each class's list. Tick alerts and reminders on or off, and turn off sound, glow or art for a single one (greyed out while that part is off for all of them). Here you can also add your own proc, reactive or reminder alerts and list your current buffs with their IDs.
- **Reminders:** turn the row on or off, whether buffs that are up also show (with timer and charges), names, a sound when a buff drops, a glow on the button that recasts it, the expiry warning, hiding while resting or mounted, when to show it (always, in combat, out of combat), grow direction, icon size and spacing, and what to do in combat with a buff the game won't let it track.
- **Unit Frames:** turn the frames on, hide Blizzard's, open the editor, quick styles.
- **Nameplates:** the look (on or off, the level and whether it's coloured by difficulty, give way to another nameplate addon, open the editor), your debuffs, buffs you can dispel, player titles and guilds, the SipCheck line, execute and interrupt markers, **your target and focus** (whether your focus gets what your target gets, combo points, DoT marker and kill skull, range mark), totem timers, and the offset on the plate. Each has its own switch.
- **Tooltips:** turn the tooltips on, open the editor, which parts are used (look, position, unit layout, bars, item lines), **Give way to another tooltip addon**, the SipCheck line, where tooltips show, and hiding them in combat. Every setting is in the editor.
- **Attack:** the attack indicator: on or off, sword style (7 to choose from), pulse, Auto Shot, sound, size, idle opacity, when to show it.
- **Combat Text:** scrolling combat text on or off (off by default), and for each area (incoming, outgoing, status) what it shows, scroll direction, alignment, text size, scroll distance and time on screen; the font (*General* follows the General tab), school colours, short numbers and the size of critical hits; and a switch for the game's own numbers over enemies.
- **Bags:** the bag window on or off (off by default), giving way to another bag addon, items per row, item size, spacing and scale, the bag bar, free slots, quality colours, item level, greying out what you can't use, Pawn's arrow on upgrades, the glow on new items, selling junk, the order in the groups, and colouring items by their bag.

| Command | Effect |
|---|---|
| `/ntk` | Open the options |
| `/ntk test` | Preview alerts, button glows, buff reminders, the attack indicator and combat text (if it's on) |
| `/ntk frames` | Unit frame editor |
| `/ntk tips` | Tooltip editor |
| `/ntk plates` | Nameplate editor (bar, colours, border, glow and size of your target and focus, name, level, health text, cast bar, friendly NPCs and friendly players: name with surname or not, title with the name or on its own line, title and guild above or under the bar) |
| `/ntk sct [on \| off \| test]` | Scrolling combat text: its options, on or off, or a preview |
| `/ntk bags [on \| off \| sort \| reset \| options]` | Open or close the bag window (its options, while it's off); switch it on or off; the game's bag sort; unpin every group and put the window back; its options |
| `/ntk lock` / `unlock` | Lock everything you can drag, or show the blue boxes to move it |
| `/ntk add <spell>` | Add a custom proc alert |
| `/ntk addreactive <spell>` | Add a custom "usable now" alert |
| `/ntk addreminder <spell>` | Add a custom buff reminder |
| `/ntk custom` | List the alerts you added |
| `/ntk remove <name or number>` | Remove an alert you added (or use its Remove button on the Alerts tab) |
| `/ntk buffs` | List your buffs with their IDs (out of combat) |
| `/ntk status` | Diagnostics |
| `/ntk sctprobe [seconds]` | A diagnostic for scrolling combat text: for 60 seconds (or the time you give) it notes which combat events this client sends addons and which numbers it hides, then prints a summary. Fight something while it runs, then `/reload` to save the full results in `NatesToolkitDB.combatProbe`. It keeps the last 5 runs and never saves names or chat text. `stop`, `report` and `clear` also work |
| `/ntk reset` | Put everything back in its default place |
| `/aa` | Attack indicator options (`/aa test` previews it; `/aa lock`, `unlock`, `reset` are the same as `/ntk`'s) |

## Files

```
NatesToolkit/
  NatesToolkit.toc
  Compat.lua    safe wrappers for hidden values and client differences
  Data.lua      default alerts per class, sounds
  Core.lua      settings, alert lists, events, slash commands
  Theme.lua     the modern look: colours, flat buttons, check boxes, sliders, windows; Modern / Classic switch
  Sword.lua     sword styles for the Attack Indicator
  Visuals.lua   anchors, alert look (ring, ants, label, overlay art, animations)
  Glow.lua      action-button glows
  Reactive.lua  reactive and execute alerts
  Auras.lua     proc alerts (native aura display, fallback, ID learning)
  Reminders.lua buff-reminder HUD
  Attack.lua    auto-attack sword
  UnitFrames.lua, UFEditor.lua    unit frames and their editor
  Tooltips.lua, TooltipEditor.lua tooltips and their editor
  Nameplates.lua, PlateStyle.lua, PlateEditor.lua  nameplates, their look and its editor
  TargetInfo.lua DoT marker, kill skull and range mark
  CombatText.lua scrolling combat text
  CombatProbe.lua /ntk sctprobe: what this client tells addons in a fight
  Bags.lua, BagLayout.lua, BagMover.lua, BagButtons.lua, BagWindow.lua, BagHooks.lua  the bags: groups and search,
                where groups go, emptying a bag, item buttons, the window, taking over from the game's bags
  Options.lua   options window
tests/          behaviour tests for the bags, with a stand-in for the game (not part of the addon)
build.ps1       creates dist\NatesToolkit-<version>.zip
install.ps1     copies the addon into WoW
```

## Unit frames

Turn them on under **Options → AddOns → Nate's Toolkit → Unit Frames**, or type `/ntk frames` to open the editor straight away. The editor works like this:

- Every part of both frames gets an outline. **Click** a part to edit it in the editor panel; changes show immediately.
- **Drag** texts and icons to move them. Dragging the portrait, health bar or power bar moves the whole frame.
- **Resize** a frame with the mouse wheel over it, the grip on its bottom-right corner, or the Scale slider.
- Drag the **cast bar** or **auras** above or below the frame.
- **Outside the editor**, **Alt + drag** moves a frame (out of combat).
- With no target, the **target frame shows a preview** of your own character.
- **Esc** or **Done** closes the editor. It also closes automatically when combat starts, because the frames are secure.
- The **target frame** shows what your DoTs will still take off its health (a highlighted stretch at the end of the
  bar) and a **skull** when they'll kill it, on the frame and on the target's nameplate. A **range mark** (green check / red X) sits beside the target's nameplate.
  Your focus gets all three on its nameplate. They're under *Your target and focus* on the Nameplates tab; `/ntk dots` shows what's tracked.
- A DoT cast with an `@focus` macro counts for your focus only when the game lets addons read both names and they
  differ. Otherwise it counts for your target.
- With **DoesItDiePlus** installed, its DoT kill marks, kill skull, cast damage, heals and shields show on these frames.

| Part | What you can change |
|---|---|
| Frame | Size, scale, background, border (none, thin, thick or shadow), font |
| Portrait | 3D model, picture, class icon, or off; left or right side; square or round; border |
| Health and power bars | Texture (flat, gradient, smooth or Blizzard); color by class, reaction, health or custom; share of the frame height; fill direction; **incoming heals** and **absorb shields**, each with its own color |
| Damage and heal numbers | Floating numbers when the unit takes damage (red, or yellow for spell damage), is healed (green), or dodges, parries, misses or blocks. Crits show larger. Size and position can be set |
| Texts (name, health, power, level) | Format (%, value, value/max, value \| %, or missing), size, outline, color, which part it's attached to, position, offset |
| Cast bar | Size, above or below, gap, icon, spell name, color |
| Auras | Debuffs, your debuffs or buffs; icon size, how many, above or below |
| Icons | Combat, resting, leader, raid marker and combo points: size and position |

There are three quick styles: Modern, Minimal and Classic. Each part and each frame can be reset on its own.

The frames work in combat even though WoW Forever hides health and power from addons. The bars fill natively, the numbers are formatted by the game itself, and "color by health" uses a color curve the game evaluates.

## Tooltips

Type `/ntk tips` (or **Open the tooltip editor** on the Tooltips tab). The editor shows a sample tooltip for an
enemy player, a friendly player, a mob or an item, drawn by the same code as the real ones, and redraws it as you change things:

- **Click** a line, the background or border, or a bar of the sample to edit it.
- **Drag** a line up or down to move it, or use the arrows in the list on the left; tick a line in the list to
  switch it on or off.
- **Position:** units in the world and everything else can each stay at the game's spot, follow the cursor (above,
  above right, below right or right of it, with an offset) or go to a fixed spot you drag into place.
- **In combat:** hide world units, unit frame tooltips or all the rest; hold Shift to see them anyway.

| Part | What you can change |
|---|---|
| Background and border | Colours, opacity, border size, border in class, reaction or item quality colours, shading |
| Font and size | Scale, font, text size, outline (this is the game's tooltip font, so bags and quests use it too) |
| Name | Class, reaction or white; title (with the surname on WoW Forever); raid icon; AFK, DND, dead or offline |
| Guild / NPC title | Guild rank, guild colour; an NPC's `<title>` |
| Level, race and class | Level in difficulty colours, race, class in class colours, creature type |
| Reaction, their target, targeted by | Hostile / Friendly in colour; who they target (a red YOU for you); who in your group targets them |
| SipCheck mana | "Mana" with an icon on the right on hostile mobs out of combat: a water bottle (drink) or a green tick (fine), decided by the game against your hidden mana, or a yellow ? while SipCheck is learning. Needs SipCheck; with SipCheck 2.3.0 and older it only shows on your target. How it reads is set in SipCheck's options (Look, SipCheck 2.5 or later): the icon, the word or none, and **Details**, the cost in your own words ("~420 mana (8 kills)") in place of "Mana" |
| Quests and other addons | The game's quest lines, a pet's owner, and lines other addons add, where you put them |
| Friendly players | For players you can't attack: which lines show, name colour, guild rank, border in class or reaction colours |
| NPC ID | The mob's ID (out of combat on WoW Forever) |
| Health and power bars | Height, colour, text (%, value or both), texture; power only for mana users |
| Item and spell tooltips | Item level (gear), item ID, icon beside the tooltip, quality border, spell IDs |

Each part can be left to the game. **Give way to another tooltip addon** (on by default): while another tooltip
addon is loaded, it keeps the look, position, layout and bars, and Nate's Toolkit only adds its own lines
(reaction, target, targeted by, SipCheck, NPC ID). Turn that addon off and your tooltip setup is used again. Unit names, health and power that WoW Forever hides from addons are handed straight to the game to show;
the tooltip never reads them.

## Bags

Off by default. Turn them on from the General tab, the **Bags** tab or with `/ntk bags on`. One window then replaces the
game's bags wherever they open: the B key, the bag buttons, vendors, mail, the bank and auctions. Turn it off and
the game's own bags are back. **Give way to another bag addon** (on by default): while Baganator, Bagnon, AdiBags or
another bag addon is loaded, it keeps the bags.

- **Groups:** Equipment, Consumables, Quest, Trade Goods, Reagents, Recipes, Ammo and Shards, Tools, Mounts and Pets,
  Keys, Bags, Other, Junk, Hearthstones and Free Space. Drop an item on a group's name to move it (and every other one like
  it) there, or click **Groups** with the item on your cursor to choose from a list or make a group of your own.
- **Pinning:** drag a group's name anywhere in the window. It stays there, measured from the nearest corner, so a group at
  the bottom right stays at the bottom right when the window grows or shrinks. Two pinned groups never overlap: the
  last one you placed keeps its spot. Click a name to fold the group; right-click it to unpin, rename or delete it.
- **Search:** what doesn't match is dimmed. Type a name, type, slot, quality or group (`rare sword`), or `ilvl>30`,
  `ilvl<30`, `bound`, `unbound`.
- **Sorting:** the **View** button sorts the items in each group by quality, name, type, item level or bag. **Sort** runs the
  game's own bag sort, which joins stacks.
- **Which bag is it in:** a background or an outline in each bag's colour, with the bag bar as the key. Point at a bag to
  see only its items.
- **Emptying a bag:** click a bag on the bar and pick *Empty it into the other bags*, then swap it. It checks first
  whether everything fits, and says how many items don't. Items move one at a time into free slots; herb bags and other
  special bags only get what they take. It stops if a fight starts, you pick something up, a spell is waiting for an item or the window closes.
- **Junk:** at a vendor, one click sells your grey items (or by itself, if you tick it). Items you moved out of the Junk
  group are never sold.
- **Upgrades:** with the Pawn addon installed, items that are an upgrade have its green arrow at the bottom left. It
  follows Pawn's scales. It doesn't need Pawn's own option for arrows in bags, which is for the game's bags.
- **What you can't use** is grey and darker: items for another class or a higher level, and weapons, armour or recipes you
  haven't the skill for, or recipes you already know. It goes by the red text in the item's tooltip.

The bank window is still the game's own. While the mouse is over the bag window everything keeps its place: a used item
leaves a hole, so a second click can't land on another item.

The tests in `tests/` run this code against a stand-in for the game:

```powershell
npm install --no-save fengari@0.1.5
node tests/run.js
```

## Releasing (automated)

GitHub Actions does the checking and publishing (see `.github/workflows/`):

- **CI** (`ci.yml`) runs on every push to `master` and on every pull request. It:
  - checks every Lua file for syntax errors
  - runs the behaviour tests in `tests/`
  - checks the TOC lists every Lua file
  - makes a test build, which you can download from the run's **Artifacts**

  A red ✗ on a commit means something failed; click it to see which step.
- **Release** (`release.yml`) runs when you push a version tag.

To release a new version:

1. Set `## Version: 2.2.0` in `NatesToolkit/NatesToolkit.toc`.
2. Move the notes from `## [Unreleased]` in `CHANGELOG.md` into a new `## [2.2.0] - <date>` section.
3. Commit and push, then tag and push the tag:
   ```powershell
   git tag v2.2.0
   ```
   ```powershell
   git push origin v2.2.0
   ```
4. The workflow then:
   - checks the tag matches the TOC version
   - builds the zip
   - creates the GitHub release with the changelog section as its notes
   - uploads to CurseForge, once that's set up

A version with a dash, such as `2.2.0-beta.1`, becomes a GitHub pre-release and a CurseForge beta.

**One-time CurseForge setup** (skipped automatically until done):

1. Put the project ID in the TOC as `## X-Curse-Project-ID: 123456`.
2. Store your CurseForge API token as a repository secret. Run this yourself; it asks for the value without showing it:
   ```powershell
   gh secret set CF_API_TOKEN --repo nategreenwood/natestoolkit
   ```

**By hand** (still works):

- `.\build.ps1` makes the zip.
- `gh release create v<version> .\dist\NatesToolkit-<version>.zip` creates a GitHub release.
- `.\curseforge\publish.ps1` uploads to CurseForge.

`curseforge\listing.md` holds the project page text, and `curseforge\logo.png` is the avatar.

## License

[MIT](LICENSE).

## Credits and inspiration

- Blizzard's Spell Activation Overlay and action-button proc glow (Retail): the look Nate's Toolkit recreates.
- [SpellActivationOverlay](https://www.curseforge.com/wow/addons/spellactivationoverlay) brought Blizzard's proc overlays to Classic, including overlay art per proc.
- [ProcDoc](https://www.curseforge.com/wow/addons/procdoc) shows big pulsing proc alerts for WoW Forever. Nate's Toolkit adds button glows, execute alerts, class defaults, ID learning, custom alerts and the attack sword.
- TriggerGlow (part of UsefulPlatesAndTooltips, by Ironship) showed how to fade execute-range glows with a health curve while health is hidden.
- HealBot and DandersFrames showed the native AuraContainer technique for displaying auras in combat.
- [Proc Alerts](https://www.curseforge.com/wow/addons/proc-alerts) by KodeMan, [ProcGlow](https://www.curseforge.com/wow/addons/procglow) and WeakAuras are part of the wider family of proc-alert addons.

No code from these addons is included.
