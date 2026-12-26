# Changelog

All notable changes to Nate's Toolkit (formerly SpellBeacon). Versions follow [semantic versioning](https://semver.org):
MAJOR for breaking changes, MINOR for new features, PATCH for fixes. When you release, the matching section below
becomes the release notes on GitHub and CurseForge.

## [Unreleased]

## [2.14.0] - 2026-12-25

### Added
- Bags: items your character **can't use are greyed out**: the wrong class, too low a level, or a weapon, armour type or
  recipe you haven't the skill for. So are recipes you already know. *Grey out what you can't use* on the Bags tab turns
  it off.

### Fixed
- Bags: with the **Pawn** addon, items that are an upgrade have its green arrow again. It follows Pawn's scales, and
  *Pawn's arrow on upgrades* on the Bags tab turns it off.

## [2.13.0] - 2026-12-24

**Restart WoW completely** after this update: `/reload` doesn't load the new files.

### Added
- **Bags:** all your bags in one window, with your items in groups (Equipment, Consumables, Quest, Trade Goods,
  Hearthstones, ...). It's **off by default**: turn it on from the General tab, the new *Bags* tab or with `/ntk bags on`.
  - **Drag a group's name** to pin the group anywhere in the window, such as the bottom right corner. It stays there when
    the window changes size, and groups never overlap. Fold groups, make your own, and drop items on a group to move them.
  - **Search** by name, type, slot, quality, group or item level.
  - **Sort** each group by quality, name, type, item level or bag, or use the game's own bag sort.
  - **See which bag an item is in:** a background or an outline in each bag's colour. Point at a bag to see only its items.
  - **Empty a bag** into the others with one click so you can swap it. It checks first whether there's room.
  - Quality colours, item levels, a glow on new items, free slots, money, and a button that sells your junk at a vendor.
- While another bag addon (Baganator, Bagnon, AdiBags, ...) is loaded, it keeps the bags. Turn that addon off to use these.
- The bank window is still the game's own.
- Nameplates: **your focus gets what your target gets.** Its plate has a border and glow in its own colour (violet unless
  you change it) and its own size, and shows the extras you have on for your target: buffs you can dispel, who it's
  targeting, combo points, the DoT marker and kill skull, the range mark (when it's beside the nameplate) and SipCheck's
  mana advice (needs SipCheck 2.4 or later). The slim health bar on friendly plates shows on your focus too when it's set
  to show on your target. A plate that is both looks like your target's, and the totem bar stays with your target.
- It's on by default, also for existing settings. The switch is *Your focus gets what your target gets*, on the Nameplates
  tab under *Your target and focus* and in the nameplate editor under *Target, focus, mouse*, where you also set the
  focus's border colour, glow and size.
- `/ntk dots` lists the DoTs on your focus too. A DoT you cast with an `@focus` macro counts for your focus only when the
  game lets addons read both names and they differ; otherwise it counts for your target.

## [2.12.0] - 2026-12-23

### Added
- Nameplates: a friendly player's **title** can be written with their name ("Sergeant Tamsin Ashdown", "Tamsin Ashdown the
  Patient") instead of on its own line. Pick *With the name*, *Own line* or *Off* in the nameplate editor, under
  *Friendly players*. It stays on its own line unless you change it.

### Fixed
- Nameplates: a player whose surname the game hides in combat could cause an error that left their plate half-updated.
- Nameplates: a name that also appears inside its title ("Champion Champ") is no longer garbled.

## [2.11.0] - 2026-12-23

### Added
- **Scrolling combat text** in three areas you can move: *Incoming* (damage, heals and misses on you), *Outgoing* (on your
  target) and *Status* (buffs and debuffs gained and lost, entering and leaving combat, experience and, if you want,
  looted items). Each area has its own switch, text size, scroll direction, distance, speed and alignment. Damage is
  coloured by school and critical hits are bigger. It's **off by default**: turn it on from the General tab, the new
  *Combat Text* tab or with `/ntk sct on`. `/ntk sct test` previews it.
- WoW Forever hides the amounts from addons, so they can be shown but not added up or filtered by size. It also doesn't
  say who hit your target: in a group, *Outgoing* shows everyone's hits on it, or you can switch it off there.

### Changed
- The **font** on the General tab now covers all of the addon's text in the game: also the alerts, buff reminders, totem
  timers and combat text. If your unit frames, nameplates and tooltips already shared a font, the rest now uses it too.
  The settings windows keep their own font.

### Fixed
- Nameplates: a player's **title and `<guild>`**, who an enemy is targeting, SipCheck's line, and the timers and stack
  counts on buffs and debuffs use the font you picked. They were always in the game's standard font. The same goes for
  the stack counts on the unit frames and the numbers on the tooltip's health and power bars.
- Tooltips: a line another addon fills in a moment later (such as Leatrix Plus's item level and talent spec on players)
  gets its value. It could stay at "iLvl:" and "...", because the line had been moved.
- Nameplates: the cast bar fills up as an enemy casts (and runs empty for a channel). It used to appear full and stay
  that way.

## [2.10.0] - 2026-12-23

### Added
- Options: the **General** tab is now a landing page. It has a card for each editor (unit frames, nameplates,
  tooltips) showing whether that part is on, so they open in one click. It also has Preview everything, an
  Unlock / Lock positions button, Reset positions, every feature's on/off switch with a button to its tab, the
  Modern / Classic look, **one font** for unit frames, nameplates and tooltips, and the main sizes (alert icons,
  buff reminder icons, both unit frames, tooltips, the attack indicator). Slash commands and credits from the old
  About tab are at the bottom.
- Options: tabs with something to drag (Alert Style, Reminders, Nameplates, Attack) have a *Lock positions*
  switch, the same one as on General.
- Nameplates: the level is coloured by how it compares with yours: grey (far below you), green, yellow, orange (3 or 4
  above) and red (5 or more above, and "??" bosses). It's on by default, also for existing settings. Turn it off, or
  hide the level, on the Nameplates tab under *Look*, or in the nameplate editor under *Level*. In combat, where WoW
  Forever can hide levels, a plate keeps the colour it had; one that first appears during the fight may have a white
  level until the fight is over.
- `/ntk sctprobe`: a diagnostic for planned scrolling combat text. While you fight, it notes which combat events this
  client sends addons and which numbers it hides. It draws nothing, and saves no names or chat text.

### Changed
- Options: the alert look, sound, overlay art, button glow and execute settings moved to a new **Alert Style** tab.
  *Buff Reminders* is now *Reminders*, and the About tab folded into General.
- Editors opened from the options go back to the tab you came from when you close them.
- Over a slider the mouse wheel scrolls the page; Shift + wheel nudges the slider, so scrolling never changes a
  setting by accident.
- The nameplate and tooltip editors' *General* section is now *Basics*, so it can't be mistaken for the General tab.
- Right-clicking the alerts or overlay art box opens the Alert Style tab.

### Fixed
- Options: the Nameplates tab hit an error while refreshing, so some of its options didn't show their saved state.
- Alert Style's *Restore defaults* no longer locks your positions or switches the look back to Modern.
- Restoring the tooltip defaults or resetting a unit frame keeps the Classic look if that's the one you use.
- Turning unit frames on or off also updates what hangs on the target frame (DoT marker, range mark).
- Options: a greyed-out choice greys its label too, the sound picker greys out while alert sound is off, the
  nameplate offsets show px, and the Alerts tab's status line no longer overlaps the note above it.

## [2.9.0] - 2026-12-13

### Added
- Nameplates: friendly players (your group and your own faction) get their own plate, set up under *Friendly
  players* in the nameplate editor: a centred name in class, friendly or white colour, their title and <guild>, and
  a health bar shown always, only on your target, or never, in friendly or class colour, with its own width and
  height and the level and health text on it or not. The title and guild can sit **above the bar** (between the name
  and the bar) or under it. The editor has a *Friendly player* sample.
- Nameplates: players' names show their first name and surname. *Players' names* under *Name* (and under *Friendly
  players*) switches back to the first name only.
## [2.8.0] - 2026-12-10

### Changed
- **SipCheck's advice is an icon now**: a water bottle when you should drink, a green tick when you're fine, a yellow
  ? while SipCheck is still learning, under your target's plate and on the right of the tooltip line. The plate
  icon's size is a slider on the Nameplates tab.
- **How it reads is set in SipCheck's options** (Look, SipCheck 2.5 or later), once for everywhere it shows: Icon,
  Word or None, and *Details*, the cost after it ("~420 mana (8 kills)") in your own words, off by default. The
  Nameplates tab and the tooltip editor no longer have their own text and Drink / OK switch; a text you set there
  moves to SipCheck the first time. With an older SipCheck: the icon, without details.
- The tooltip line reads "Mana" with the icon; with details on, it shows the details alone (no "Mana:" in front).

### Fixed
- Tooltips: a line's right-hand text could raise an error when the game reported no anchor points for it.

## [2.7.0] - 2026-12-09

### Changed
- **A modern look throughout.** The options and the unit frame, tooltip and nameplate editors are rebuilt in one
  style: dark flat panels with thin borders, a title bar, one blue accent, flat buttons and tabs, square check boxes
  and thin sliders, in a clean narrow font.
- Unit frames, tooltips, alerts, buff reminders and totem timers get the same look: flat bars, a dark background and
  thin black borders. Alert icons get a thin frame and a pulsing blue border instead of the golden proc ring.
  Everyone is switched over once; **Look** on the General tab switches back to **Classic** (Blizzard-style bars, the
  golden ring and round portraits). Switching keeps your sizes and positions.

### Added
- Tooltips: friendly players (party members and your own faction) are set up on their own, under *Friendly players*
  in the tooltip editor: which lines they get (reaction and targeted by are off for them), their name colour, the
  guild rank and a class-coloured border. The editor has a new *Friendly player* sample, and the player sample is
  now an *Enemy player*.
## [2.6.1] - 2026-12-09

### Added
- Buffs on friendly nameplates (players and NPCs), with timers that keep running in combat: all of them, or only
  the ones you cast. Icon size and how many are under *Buffs on friendly plates* on the Nameplates tab.

## [2.6.0] - 2026-12-07

### Added
- **Nameplates of its own**, with a click-to-edit editor (`/ntk plates`, or *Open the nameplate editor* on the
  Nameplates tab): a flat bar with the name above it (cut short with "..."), the level inside on the left and the
  health % on the right, a light border and soft glow on your target, a dimmer border on the plate under the mouse,
  a cast bar with the spell's icon and name (grey when it can't be interrupted) and raid target icons. The editor
  draws sample plates: click the bar, the name, the level, the health text, the cast bar or the target's border to
  edit it, and drag the texts to move them. Health, names, levels and casts are handed to the game to draw, so they
  work in combat on WoW Forever. Debuffs, markers, the range mark, the DoT marker and the SipCheck line sit on the
  new bar.
- Simpler plates for friendly NPCs, in the same style: their name with their `<title>` under it (Innkeeper,
  Trade Supplies), and a slim health bar on your target (or always, or never). *Friendly NPCs* in the nameplate
  editor.
- While another nameplate addon is loaded (EUI Nameplates, Plater, KuiNameplates, ...), the look gives way to it and
  only the extras are added (an option, on by default).

### Fixed
- Tooltips: a two-part line from another addon (for example Polestar's "Quest: Kill Bael'dun Excavator 5/15") could
  be drawn on top of itself in Nate's Toolkit's tooltip layout. The right part is now placed beside the left and
  the tooltip widens to fit.
- 2.5.0's options panel was missing from the game's AddOns options (and `/ntk` didn't open it): the Nameplates
  tab read your SipCheck setting before your settings had loaded.

## [2.5.0] - 2026-12-05

### Added
- Buff reminders in combat now ask the game whether the exact buff seen before the fight (or a recast of it) is
  still up. Where the game answers, a reminder shows only while its buff is missing, with no live buff icon while
  it's up, and sounds when the buff drops mid-fight. `/ntk status` shows whether the check works on your client.
- **Tooltips**, with a click-to-edit editor (`/ntk tips`, or the new Tooltips tab). The editor shows a sample
  tooltip for a player, a mob and an item and redraws it as you change things; click a line, the border or a bar to
  edit it, and drag lines to reorder them.
  - Look: background and border colours, border size, border in class, reaction or item quality colours, shading,
    scale, font, text size and outline.
  - Position: units in the world and other tooltips each at the game's spot, on the cursor or at a fixed spot.
  - Unit lines, each on or off, in any order: name (title, raid icon, AFK / DND / dead / offline), guild or NPC
    title, level / race / class, reaction, their target, who in your group targets them, SipCheck's mana advice,
    quest and other addons' lines, NPC ID.
  - Health and power bars under unit tooltips; item level, item ID and icon on items; spell IDs (off by default).
  - Hide world units, unit frame tooltips or all other tooltips in combat, with Shift to show them anyway.
  - **Give way to another tooltip addon** (on by default): while one is loaded, it keeps the look, position,
    layout and bars, and only Nate's Toolkit's lines are added. With it turned off, your setup is used again.
- SipCheck on tooltips: "Mana: ~420 (8 kills)" with Drink / OK on hostile mobs out of combat. On any mob with
  SipCheck 2.4.0 or later; with older SipCheck versions, on your target only.
- SipCheck's text in your own words, on the nameplate (Nameplates tab) and on the tooltip (the line's settings in
  the tooltip editor). Placeholders: `{cost}`, `{source}` (8 kills, guess), `{need}`, `{max}`, `{percent}`,
  `{name}`; for example `{cost}/{max} ({percent})`. The Drink / OK word can be turned off, and an empty text leaves
  just the word. **Default text** puts it back.

### Changed
- Nameplates tab: SipCheck's advice goes **under the plate**, in SipCheck's **own box**, or is **hidden**
  everywhere (SipCheck keeps learning). It used to be on or off, with off meaning SipCheck's box; that setting
  carries over.

## [2.4.1] - 2026-12-05

### Added
- Nameplates: who an enemy is targeting, as "» Name" under its plate (class colours for players, a red "» YOU" when
  it's you). On your target by default; can be shown on every enemy plate. Nameplates tab, *Who they're targeting*.
- Nameplates: sliders to move SipCheck's advice line left / right and up / down on the target's plate.

### Fixed
- Positions: the drag boxes rise above the action bars and other addons' frames while unlocked. The buff reminder
  box, which often sits just above the bars, couldn't be dragged.
- Nameplates: on WoW Forever a player's surname showed again on its own line under their plate, as if it were a
  title (for example "Kimi Todoke" with "Todoke" below). Only real titles show there now.

## [2.4.0] - 2026-12-05

### Added
- Nameplates tab: a **SipCheck options** button under the SipCheck line. SipCheck's own settings (on or off,
  safety margin, its box) live in SipCheck's options; Nate's Toolkit only decides whether the line under your
  target's plate is used. SipCheck's options show where its advice is going and link back to this tab (needs
  SipCheck 2.1.0 or later; older ones ignore the extra details).

### Changed
- Nameplates: the SipCheck line is centred as a whole under your target's plate, with the Drink / OK word in
  front of the cost instead of hanging off to the left. Advice without a word no longer starts with spaces.
- Nameplates tab: the option reads "Show SipCheck's advice under your target", with a shorter tooltip.
- Options: each setting now lives in one place. Your settings carry over.
  - **One lock and one reset** for everything you can drag. The attack indicator's own *Lock position* and *Reset
    position*, and the Buff Reminders tab's *Reset position*, are gone: *Lock positions* and *Reset positions* on
    the General tab (and `/ntk lock`, `/ntk unlock`, `/ntk reset`) now cover the alerts, overlay art, buff
    reminders, totem bar and the attack indicator. `/aa lock`, `/aa unlock` and `/aa reset` do the same.
  - **No nameplate master switch.** *Use Nate's Toolkit nameplate tracking* also hid the totem bar (which isn't
    on a plate) but not the DoT marker or range mark (which are). Each nameplate feature keeps its own switch; if
    the master was off, those features start off.
  - **Buff reminders own their button glow.** The General tab's glow switch used to silently switch off the
    reminder glow too, while the reminder sound ignored the General sound switch. Now each has its own switch;
    the sound choice and glow style stay shared on the General tab.
  - **Your target's extras moved to the Nameplates tab:** the DoT marker, kill skull and range mark (they were
    under *Target extras* on the Unit Frames tab, though Unit Frames are off by default).
- Options look: even spacing and section headings on every tab, pages that scroll instead of running off the
  bottom, the selected tab highlighted rather than greyed out, shorter labels and tooltips, and options that only
  matter while another one is on greyed out while it's off (including an alert's Sound, Glow and Art ticks).
  The Buff Reminders tab is named that on its tab; the in-combat tracking choice moved to the bottom.
- `/ntk test` (and *Preview* on the General tab) previews the attack indicator too.
- Right-clicking a box while positions are unlocked opens that box's tab (Buff Reminders, Nameplates for the
  totem bar). The boxes are labelled *Alerts*, *Overlay art*, *Buff reminders*, *Totem timers* and *Attack
  indicator*.
- Chat messages and `/ntk help` reworded as plain sentences.
- *Restore defaults* on the Attack tab keeps the sword where you put it, like the other tabs.

### Fixed
- Nameplates tab: the *How many* and offset sliders had no number format, which raised a Lua error when the tab
  was shown.

## [2.3.1] - 2026-12-05

### Changed
- Nameplates: works with SipCheck 2.0, which can't read your mana on WoW Forever and lets the game decide between
  Drink and OK instead. The line under your target's plate shows both words and the game shows the right one; the
  expected cost follows, for example *~300 mana (3 kills)*. Older SipCheck versions show as before.

## [2.3.0] - 2026-12-04

### Added
- Nameplates: when the separate [SipCheck](https://github.com/nategreenwood/sipcheck) addon is installed, its mana
  advice (Drink / OK / Learning with the expected cost) shows under your target's plate out of combat, instead of
  in SipCheck's own box. Option on the Nameplates tab; with it off, or when the target has no plate on screen,
  SipCheck shows its own box.

### Changed
- New project logo: a toolbox with a wrench and a hammer in a riveted steel frame.

## [2.2.1-beta.1] - 2026-12-04

### Changed
- Test build for the new automatic CurseForge upload. The addon is the same as 2.2.0.

## [2.2.0] - 2026-12-04

### Added
- Automated checks (CI) on every push and pull request: Lua syntax check and a test build.
- Automated releases (CD): pushing a `v*` tag builds the zip, creates the GitHub release from this changelog and,
  once configured, uploads to CurseForge.
- Time left shown on each totem in the totem bar (also in combat), red for the last 5 seconds.
- Buff Reminders option for buffs the game won't let Nate's Toolkit track in combat: show the live buff over the
  reminder, or hide it until the fight ends. Watch diagnostics are kept in the saved variables.
- Buff reminders in combat can now show **only while the buff is missing**, without the live buff icon: the
  reminder's in-combat look is clipped by the native aura container, which the client sizes to its contents. It's
  checked out of combat first and used only once verified (`/ntk status` shows the check).
- Right-click a totem in the movable totem bar to cancel it (with a tooltip). Each element now keeps a fixed place
  in that bar so the click targets line up during combat.
- DoT marker on the target frame: a highlighted stretch at the end of the health bar shows what your DoTs will still
  take off, with a skull when they'll kill the target. Damage starts from the spell description and learns the real
  tick sizes as they land. Works in combat (the comparison with hidden health is done by the game's status bars).
  The same marker and skull show on the target's nameplate.
- Buffs you can dispel or purge (Magic buffs, enrages) on your target's nameplate, with a blue edge, on by default.
  Uses the game's own "dispellable" aura filter, so it works in combat. Can be shown on every enemy plate instead.
- Range mark: a green check while your target is in range of your main attack, a red X when it isn't, beside the
  target's nameplate or the target frame. `/ntk dots` shows what's tracked and which spell measures range.
- Player titles and `<guild>` names under players' nameplates (Nameplates tab, both on by default).
- DoesItDiePlus support: its DoT kill marks, kill skull, cast damage, heals and shields now go on Nate's Toolkit's
  player and target frames (health bar, portrait, power bar) through its public Frames API.

### Changed
- Unit frame health bars use deeper reaction colors (hostile is now a dark red instead of salmon); name texts keep
  the lighter colors.

### Fixed
- Totem bar showed empty black squares for totems that had expired or been destroyed.
- "Cannot assign script handler for 'OnShow' (blocked by secret aspects)" error from the buff reminder display.
- Buff reminders could stay hidden in combat after the buff dropped (for example Lightning Shield running out of
  charges): the in-combat watch is now tracked per reminder, and a reminder that isn't watched shows its red look
  under the live buff icon instead of assuming the buff is still up. `/ntk status` shows the watch per reminder.

## [2.1.0] - 2026-11-30

### Added
- Nameplate tracking: your debuffs with timers on enemy plates (all yours or your class's key debuffs), a red skull in
  execute range, the cast icon on interruptible casts, combo points under your target.
- Totem timers for shamans, in a movable bar or above your target's nameplate.
- Nameplates options tab.

### Fixed
- The native aura module is now loaded by the addon itself instead of relying on another addon.

## [2.0.0] - 2026-11-30

### Changed
- Renamed SpellBeacon to **Nate's Toolkit**: folder `NatesToolkit`, saved variables `NatesToolkitDB`, slash `/ntk`
  (`/beacon` and `/aa` still work). `install.ps1` migrates SpellBeacon settings.

## [1.3.0] - 2026-11-30

### Added
- Unit frames: incoming heals and absorb shields on the health bar, floating damage/heal/miss numbers.

## [1.2.1] - 2026-11-30

### Fixed
- Unit frames can be moved (drag in the editor, Alt+drag outside it) and resized (mouse wheel, corner grip).

## [1.2.0] - 2026-11-30

### Added
- Player and target unit frames with a click-and-drag (WYSIWYG) editor and Modern/Minimal/Classic styles.

## [1.1.1] - 2026-11-30

### Fixed
- Buff reminders and their preview didn't show ("Font not set"); errors are now reported in chat.

### Added
- Remove buttons for alerts you added, `/beacon custom` and `/beacon remove`.

## [1.1.0] - 2026-11-29

### Added
- Buff reminder HUD with defaults for every class.

## [1.0.0] - 2026-11-29

### Added
- First release as SpellBeacon: proc, reactive and execute alerts, button glows, overlay art, attack indicator.
