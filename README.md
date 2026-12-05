# Nate's Toolkit

A combat HUD toolkit for **WoW Forever** (and the Classic clients). It includes:

- Retail-style spell alerts: procs, reactive and execute-range abilities, glowing action buttons and Blizzard's overlay art
- buff reminders
- modern player and target unit frames with a click-and-drag editor
- a silver/red auto-attack sword

Formerly **SpellBeacon**, which in turn replaced the AttackAlert addon.

## What it does

| Alert | Example | When it shows | Visuals |
|---|---|---|---|
| **Proc** | Clearcasting, Shadow Trance, Hot Streak, Maelstrom Weapon, Eclipse | While the buff is on you | Spell icon, timer, stacks, golden proc ring and marching ants, name, sound, overlay art, glow on the spell to press |
| **Reactive** | Overpower, Revenge, Riposte, Mongoose Bite, Counterattack, Victory Rush | While the game lets you use it | Icon, ring, name, sound, button glow |
| **Execute** | Execute, Hammer of Wrath | Hostile target at or below the threshold (default 20%) | Icon, ring, name, button glow |
| **Buff reminder** | Lightning Shield, Battle Shout, Arcane Intellect, armors, aspects, poisons, imbues | Buff missing or about to run out (and, optionally, while it's up) | Red "MISSING" icon, yellow countdown, live timer and charges, sound, glow on the button to recast |
| **Unit frames** | Your player and target frames | Always (target frame while you have a target) | Health and power bars, texts, portrait, cast bar, target debuffs, status icons and combo points, all laid out in a click-and-drag editor |
| **Nameplates** | Your Flame Shock, Corruption, Rend and so on, buffs you can dispel, execute range, interruptible casts, combo points | On enemy nameplates | Your debuffs with timers above each plate, dispellable buffs (blue edge) on your target's plate, a red skull in execute range, the cast icon when you can interrupt, combo pips under your target, players' title and guild under their plate, who an enemy is targeting, and [SipCheck](https://github.com/nategreenwood/sipcheck)'s Drink / OK mana advice under your target when that addon is installed (SipCheck's own settings stay in its options; the Nameplates tab has a **SipCheck options** button) |
| **Totem timers** | Your four totems (shaman) | While a totem is down | Totem icons with countdowns, in a movable bar or above your target's nameplate. Right-click a totem in the movable bar to cancel it |
| **Attack Indicator** | Melee auto-attack, Auto Shot, wand | While auto-attacking | Sword turns from silver to red |

Every class comes with a default set (see `NatesToolkit/Data.lua`), including the abilities Forever reworked. Informational buffs (Flurry, Spirit Tap and so on) are included but off by default. You can add your own alerts, such as trinket or enchant procs, by spell name or ID.

### How it works in combat on WoW Forever

Forever runs on the modern client, which hides buff data and enemy health from addons during a fight. Nate's Toolkit never reads those hidden values:

- **Procs:** Nate's Toolkit asks the client to draw them through its native aura display (`CustomAuraContainerTemplate`), using one aura group per alert. The client decides when each alert shows and paints its icon, timer and stacks. Nate's Toolkit adds the name, ring, art, sound and button glow to that frame.
- **Execute alerts:** the client fades them using a health curve (`UnitHealthPercent` with a curve, fed straight into `SetAlpha`).
- **Reactive alerts:** these use `C_Spell.IsSpellUsable`, which the client still answers in combat.
- **Buff reminders in combat:** each reminder draws its red "missing" icon underneath, and the native aura display paints the live buff, with its timer and charges, on top. When the buff drops (say, Lightning Shield's last charge), the client removes the native icon and the red reminder shows through. Out of combat, buffs are readable, so "only show missing buffs", expiry warnings, sounds and button glows all work there. A buff that ran out during a fight sounds its alert as soon as the fight ends.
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

Open the options with `/ntk`, **Options → AddOns → Nate's Toolkit**, or the addon-compartment button by the minimap. Each setting lives on one tab, and an option that only matters while another is on is greyed out while that one is off.

- **General:** one **Lock positions** switch and one **Reset positions** button for everything you can drag (alerts, overlay art, buff reminders, totem bar, attack indicator); how alerts look (names, timers, proc ring, pop-in, combat-only, grow direction, icon size, spacing, time on screen, opacity); the alert sound and sound choice; overlay art and its size and opacity; button glow for alerts and the glow style; the execute threshold; preview and restore defaults.
- **Alerts:** each class's list. Tick alerts and reminders on or off, and turn off sound, glow or art for a single one (greyed out while that part is off for all of them). Here you can also add your own proc, reactive or reminder alerts and list your current buffs with their IDs.
- **Buff Reminders:** turn the row on or off, whether buffs that are up also show (with timer and charges), names, a sound when a buff drops, a glow on the button that recasts it, the expiry warning, hiding while resting or mounted, when to show it (always, in combat, out of combat), grow direction, icon size and spacing, and what to do in combat with a buff the game won't let it track.
- **Unit Frames:** turn the frames on, hide Blizzard's, open the editor, quick styles.
- **Nameplates:** your debuffs, buffs you can dispel, player titles and guilds, the SipCheck line, execute and interrupt markers, **your target's extras** (combo points, DoT marker and kill skull, range mark), totem timers, and the offset on the plate. Each has its own switch.
- **Attack:** the attack indicator: on or off, sword style (7 to choose from), pulse, Auto Shot, sound, size, idle opacity, when to show it.
- **About:** what's on which tab, how it works in combat, commands and credits.

| Command | Effect |
|---|---|
| `/ntk` | Open the options |
| `/ntk test` | Preview alerts, button glows, buff reminders and the attack indicator |
| `/ntk lock` / `unlock` | Lock everything you can drag, or show the blue boxes to move it |
| `/ntk add <spell>` | Add a custom proc alert |
| `/ntk addreactive <spell>` | Add a custom "usable now" alert |
| `/ntk addreminder <spell>` | Add a custom buff reminder |
| `/ntk custom` | List the alerts you added |
| `/ntk remove <name or number>` | Remove an alert you added (or use its Remove button on the Alerts tab) |
| `/ntk buffs` | List your buffs with their IDs (out of combat) |
| `/ntk status` | Diagnostics |
| `/ntk reset` | Put everything back in its default place |
| `/aa` | Attack indicator options (`/aa test` previews it; `/aa lock`, `unlock`, `reset` are the same as `/ntk`'s) |

## Files

```
NatesToolkit/
  NatesToolkit.toc
  Compat.lua    safe wrappers for hidden values and client differences
  Data.lua      default alerts per class, sounds
  Core.lua      settings, alert lists, events, slash commands
  Sword.lua     sword styles for the Attack Indicator
  Visuals.lua   anchors, alert look (ring, ants, label, overlay art, animations)
  Glow.lua      action-button glows
  Reactive.lua  reactive and execute alerts
  Auras.lua     proc alerts (native aura display, fallback, ID learning)
  Reminders.lua buff-reminder HUD
  Attack.lua    auto-attack sword
  Options.lua   options window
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
  Both are under *Your target* on the Nameplates tab; `/ntk dots` shows what's tracked.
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

## Releasing (automated)

GitHub Actions does the checking and publishing (see `.github/workflows/`):

- **CI** (`ci.yml`) runs on every push to `master` and on every pull request. It:
  - checks every Lua file for syntax errors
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
