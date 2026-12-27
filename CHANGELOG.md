# Magely Changelog

## v1.4.0 - 2026-12-27

The changes in this version have passed offline tests, but haven't been checked in game in Magely
yet. Buffy, which shares Magely's window and Mage rules, was played in groups of 2 and 5 with the same
library, and what was seen there worked. Nobody has recorded a check of these in either addon:
- the left click with no Arcane Powder, and the Reagent Economy perk;
- the grey timer;
- the right click on someone revived in combat;
- Amplify and Dampen Magic staying hidden at a boss pull;
- the exact level at which a player is too low for a rank, and Arcane Brilliance cast with such a player in
  the group.

Please report anything that looks wrong.

### Added
- **Out of Arcane Powder, left-click casts Arcane Intellect** instead of an Arcane Brilliance the game
  refuses, and the row's tooltip says why. It can cast even when nobody needs the buff, with *Skip
  unnecessary group recasts* on too. Arcane Brilliance is back as soon as you have powder again. In
  combat the game keeps the spell the button held when the fight began, so running out then changes
  nothing until it ends. Left-click stays on Arcane Brilliance if you haven't learned Arcane Intellect,
  or if you have the Reagent Economy perk. Checked in offline tests; not yet checked in game (#124).
- **Low-level players get a rank they can take.** Magely used to cast your highest rank on everyone,
  and the game refused it with "Target is too low level". Now Arcane Intellect, Amplify and Dampen Magic
  are cast at the highest rank you know that lands on that player: Arcane Intellect rank 3 on a level 21.
  When only players too low for Arcane Brilliance are missing Arcane Intellect, the left click casts
  Arcane Intellect on one of them within range, without a powder; if that's so when a fight starts, it
  stays on that player until the fight ends. With all of them out of range, it can still cast Arcane
  Brilliance, for a powder, though everyone else has it; with *Skip unnecessary group recasts* on, it
  casts nothing then. A player too low for every rank you know shows `LOW` and isn't counted
  as missing. The limit Magely uses is the classic one, a rank up to 10 levels above the player. When the
  game doesn't give a player's level, Magely uses your highest rank, as before. Arcane Brilliance has no
  lower rank (#126).
- **Rebuff someone revived in combat with a right click.** When a player in a row's group dies and
  comes back during the fight, the row's right click casts the single buff on them, up to two clicks per
  revival in case the first doesn't land. With several players revived, each gets a first click before
  anyone gets a second. The row's tooltip names who is next. After that, the right click goes back to
  the player set before the fight. Hunters are left out, since Feign Death could look like a death, and
  so are pets. *Not checked in game yet* (#126).

### Changed
- **See who is dead and who needs a buff.** The number beside a row's icon is now split by colour: red
  for alive and missing the buff, muted red when Magely only remembers it from before, grey for dead,
  white for offline. A row where everybody is dead says `DEAD`. In combat, the row's tooltip says who
  is dead and who was revived (#126).
- **A grey timer instead of `?` after your own cast.** While the game hides buffs, a buff you cast
  shows a grey time estimated from that cast, and the first real reading replaces it. A dispel can
  end the buff sooner. A single buff cast on a pet gives it no grey timer: after Amplify or Dampen
  Magic, a pet Magely never read stays on `?`. This matters most in Lower Blackrock Spire, where Mor Grayhoof keeps buffs
  hidden after the fight too, until the group leaves. Checked in offline tests; not yet checked in
  game (#122).
- **Out of combat while buffs are hidden, clicking a row for a single buff picks its target better.**
  Someone known to be missing the buff still comes first, then whoever has the least time left. Your
  own casts now count toward that time, and a member never read goes before one whose time is only
  estimated. In combat nothing changes: the game locks each row's target when the fight starts, so
  another click can go to the member you just buffed (#122, LibGroupBuffs #163).
- While buffs are hidden, a member seen dead shows as missing the buff (#122).
- Updated the embedded LibGroupBuffs to r55 (was r49). r50's fix is for the test preview, which
  Magely doesn't have (#120).

### Fixed
- **Amplify and Dampen Magic set to "When detected on a group member" no longer show up at a boss
  pull** when nobody has them. The game hides buffs as a boss fight begins, and Magely took a hidden buff
  for a detected one, so the row sat on `MISS` or `?` for the whole fight. It now keeps what it last
  saw: hidden stays hidden, shown stays shown. If you cast the buff yourself while buffs are hidden, its
  row still shows, with the grey timer; a cast during a fight only adds the row once the fight ends. After a
  `/reload` in the middle of a fight Magely has seen nothing yet, so the rows show as before (#126).

## v1.3.0 - 2026-12-20

The changes in this version have passed offline tests only. They haven't been checked in game yet, so
please report anything that looks wrong: in the new options, the left-click choices, vendor
restocking or "In selected instances", or a window that doesn't open or follow buffs as it did.

### Added
- **Magely can buy Arcane Powder for you.** Tick "Buy Arcane Powder at vendors" in the options and
  set a target (80 at first). When you open a vendor who sells it, Magely buys enough to reach the
  target, within your gold and bag space, and says how many more you have. It's off by default, and
  only buys once you know Arcane Brilliance and track Arcane Intellect. While Buffy is loaded, Magely
  buys nothing, even with Buffy's own restocking off (#57).
- **You choose when a left click casts Arcane Brilliance:** whenever you click, only when enough
  members need it, or never, so it casts Arcane Intellect and spends no powder (#107). If you know
  Arcane Brilliance but not Arcane Intellect, Brilliance is the only spell a click on that row can
  cast, whatever you choose (#112).
- **"Skip unnecessary group recasts"**, off by default: a left click on the row casts Arcane
  Brilliance only when someone is missing the buff or has under 10 minutes of it left. A left click
  on a member in the row's list doesn't use this, and can still spend a powder when nobody needs the
  buff (#107).

### Changed
- **A left click on a group's Arcane Intellect row now casts Arcane Brilliance even when everyone has
  it,** for an Arcane Powder each time, as PallyPower does. Tick "Skip unnecessary group recasts" for
  the old behaviour. When you're solo, it casts Arcane Intellect instead (#107).
- **New options pages,** Magely and Window, laid out like Buffy's. You now tick instances in a window
  that opens from "Edit instances", and nothing there is saved until you press Save. Your settings
  are kept (#107).
- While the game hides buffs, a member who was missing a buff at the last reading, or whose buff has
  run out since, is shown in a muted colour. Once you've cast the buff on them, they show **?** until
  Magely can read it again.
- With Amplify or Dampen Magic set to "In selected instances", Magely tells you when it doesn't know
  the instance you're in. It now gives the instance's map number as well as its name, so you can
  report both.
- Magely's Mage rules (the buffs, the instance list, the spec colours, the Arcane Powder count) now
  come from the code Buffy shares with it, so a fix to them reaches both addons (#92).
- Updated the embedded LibGroupBuffs to r49 (was r42).

### Fixed
- **"In selected instances" now recognises the instance itself, not its English name.** Amplify Magic
  and Dampen Magic never showed in The Deadmines, The Stockade, The Temple of Atal'Hakkar (Sunken
  Temple), Krol'Dok Stronghold or Shaper's Terrace, even when ticked, and could miss any instance in a
  game client in another language. Your ticked instances are kept (#92).
- **The member list shows who is in range once you know Arcane Brilliance.** It showed `?` beside every
  online member, because on Forever a group spell has no range to a target and Magely asked for that
  one. It now uses Arcane Intellect's 30 yards. While a left click casts Brilliance, anyone farther
  away still shows `?`, since Brilliance may reach them (LibGroupBuffs r48).
- A window that closed itself for want of rows no longer rebuilds at every buff change in your group.
  It looks again only when Amplify or Dampen Magic is on the member whose buffs changed, or after a
  fight, and only if one of them is set to show when detected.
- On a character that isn't a Mage, the game no longer calls Magely at every buff, bag and vendor
  change. Magely already did nothing there (#116).

## v1.2.0 - 2026-12-10

### Fixed
- An Amplify Magic or Dampen Magic cast on someone during a fight now brings the window back when
  the fight ends, if it closed itself for want of rows (Arcane Intellect untracked, the other
  buffs set to show when detected) and the buff is still on someone in the group then. Before, a buff that landed
  in combat was missed until something else made the window check again, such as another buff
  change. A buff that wore off or was removed during the fight leaves the window closed, a window
  you closed yourself stays closed, and nothing changes
  during the fight. Checked in offline tests; not yet checked in game.

### Changed
- Updated the embedded LibGroupBuffs to r42 (was r39). LibGlass is still r13. Nothing changes in
  Magely's window: the library fixes are to a test preview Magely doesn't use.
- A development copy no longer says "new client build" when the game updates, and Magely no longer
  saves the last build it announced; an existing one is removed at your next login (#94). Players
  never saw this message.
- Buff durations Magely learns from live auras are now kept when the game updates, and relearned
  only when its Interface version changes. Before, every game update (often twice a week) threw
  them away until the next cast. Your current ones are relearned once after this update.
- New defaults for the two Forever raids, from the damage players took over three raid nights
  logged on Warcraft Logs (one in The Barrow Deeps, two in Hyjal Summit; The Wild King was
  attempted, not killed): Dampen Magic is now pre-ticked for The Barrow Deeps (Frost, Nature and
  Arcane on every encounter) and Hyjal Summit (Kathris the Haunted, Anara Chillwind, The Wild King,
  Nythus, Ancient of Decay, Bandalar), and Amplify Magic for neither. Their tooltips name the encounters. A choice you
  already have saved is kept, so this changes only a character setting Magely up for the first
  time. Existing characters keep their saved choices: you can enable Dampen for either raid in the
  options' Instances tab (#106).

## v1.1.2 - 2026-11-25

### Fixed
- When the game refuses Arcane Intellect with "A more powerful spell is already active" out of
  combat, because something stronger is already on that member, the row's single-target click
  now skips them instead of trying them again: both clicks until you know Arcane Brilliance, then
  the right click (the Brilliance click is unchanged). The refused cast teaches this whether it
  came from the window, an action bar or a macro, as long as it was the rank the row casts (your
  highest); a macro casting a lower rank that gets refused doesn't. The skip lasts up to 30
  seconds; entering combat, or a buff being removed or updated on them, can end it sooner. If
  everyone left has been refused, the click casts nothing. You can still pick a skipped member yourself from the
  popover. This has passed offline tests and was checked in game with Buffy's Fortitude on the
  same library; it hasn't been checked in game for Arcane Intellect yet.

### Changed
- Updated the embedded LibGroupBuffs to r39 (was r36), which adds this refusal memory (#97).
  LibGlass is still r13.

## v1.1.1 - 2026-11-18

### Changed
- **Checked on game build 1.60.1.70959**, the current WoW: Forever client. Nothing Magely relies on
  changed in this build, so there is nothing to do after updating.
- **The window's text follows your client's language.** On a Korean or Chinese client, names
  and labels in the buff window used to draw as empty boxes; they now use the client's own font.
  English and other Latin clients, and Russian, look exactly as before. (A Korean or Chinese
  name on an English client still shows boxes: the English client has no font for it.)
- Updated the embedded libraries to LibGroupBuffs r36 (was r34) and LibGlass r13 (was r11).

## v1.1.0 - 2026-11-04

### Added
- `/magely help` now ends with a spell report: your locale, game build, Magely and library
  versions, and the name of every spell Magely matches buffs against, as your client gave it.
  A name Magely could not read from the client is flagged and counted. Please include these
  lines when reporting a problem, especially on a non-English client.

### Changed
- Updated the embedded LibGroupBuffs library to r34. LibGlass stays at r11.

## v1.0.6 - 2026-10-22

### Added
- Releases are also available on GitHub (with addon-manager metadata) and Wago Addons.
- Header controls to minimize the window and restore it without closing it.
  Requests in combat apply when combat ends. Minimized state is session-only.

### Changed
- The buff window and popup now sit below normal UI panels, including bags.
- Updated the embedded libraries to LibGroupBuffs r31 and LibGlass r11.

### Fixed
- Help distinguishes unknown spell range (`?` beside the class icon) from unreadable
  buff state (`?` instead of a timer).
- Hunter and Warlock pets no longer count as missing Arcane Intellect or appear
  as targets for that buff. Other pet types retain their existing eligibility.
  Amplify Magic and Dampen Magic eligibility is unchanged.

## v1.0.5 - 2026-10-11

### Changed
- **Checked on game build 1.60.1.70338**, the current WoW: Forever client. Nothing Magely relies on
  changed in this build, so there is nothing to do after updating.
- Updated the shared libraries it ships with: needs LibGroupBuffs r28 and LibGlass r5 (was
  LibGroupBuffs r27 and LibGlass r1), both included in the download. Nothing changes on screen.

## v1.0.4 - 2026-10-04

### Fixed
- **The "new client build" message really is gone for players now.** v1.0.3 meant to show it in
  development copies only, but the release itself still counted as one, so it appeared anyway
  after a game update.

### Changed
- **The buff window's glass now comes from LibGlass**, a small library shared by the Glass addons
  and included in the download - nothing extra to install. The window's rim is a little softer;
  nothing else changes on screen.
- **The window explains itself when it can't close yet.** If it has nothing left to show during
  a fight (your group emptied, or you untick "show when solo"), it now says it will close once
  combat ends, instead of staying up without a word.
- Needs LibGroupBuffs r27 and LibGlass r1, both included in the download.

## v1.0.3 - 2026-10-04

### Fixed
- **No more "this version was tested on game build …" message at login.** It appeared every time
  the game client updated, even though Magely kept working fine. It was a reminder meant for the
  addon's developer, not for players, and now only shows in development copies. If something
  does misbehave after a game update, please still report it.

## v1.0.2 - 2026-09-29

### Fixed
- **The window comes back when it has something to show again.** If it had closed itself because
  there was nothing to display — every buff untracked, or the spells not learned yet — then
  learning one, or respeccing, left it shut until something else woke it. An Amplify or Dampen
  landing still reopens it the way it did, and still does not try to while you are in combat,
  where those auras cannot be read at all.
- **Being invited reopens a window you had closed** — but a roster arriving in the moments after
  you log in no longer counts as an invitation. That was decided on a five-second timer from
  login, which could be wrong in both directions: a roster update can arrive before the timer is
  even set, and a slow world load can push a perfectly ordinary catch-up past five seconds. It
  asks whether it has seen the roster yet instead.

### Under the hood
- **Magely now shares one copy of the rules for when the window opens** with Priestly and Wildly,
  instead of each addon carrying its own. Both fixes above are cases where those copies had
  drifted apart: found in one addon, fixed there, and left standing in the other two.
- **Much less work per refresh in a raid.** Checking whether somebody is missing a buff means
  reading their auras, and that was happening once per buff per person. Each person is now read
  once and every buff answered from that, and "show when detected" shares the same read instead of
  scanning the group all over again. Nothing looks different; there is simply less of it happening
  forty times a minute.
- Needs LibGroupBuffs r25, included in the download.

## v1.0.1 - 2026-09-27

### Changed
- **A new look.** The window is drawn in glass: a translucent, softly lit panel with rounded
  corners instead of the flat Blizzard dialog box, and every buff bar filled the same way.
- **It is easier to read at a glance.** The rows are taller and the spell icons bigger, each one
  in a rounded tile of its own, and the text is a cleaner typeface with a shadow behind it so it
  stays legible wherever the window sits. Group separators are centred across the window rather
  than tucked against one edge, and the close button matches the rest of it instead of being
  Blizzard's gold disc.
- **The window is a little wider and taller** because of that. If you keep it tucked against
  something, you may want to nudge it once; where you put it is remembered as always.
- **Tooltips no longer land on top of the window** they are describing, and are drawn slightly
  smaller so they suit it.

  Nothing about how it *works* has changed: same rows, same clicks, same colours telling you who
  is missing what.

## v1.0.0 - 2026-09-24

**Magely now runs on World of Warcraft: Forever.** This is the first release for the Forever client
(1.60.1). Playing TBC Classic Anniversary? Stay on **v0.1**, the last release for that client; it
remains available on CurseForge.

### Known issues
- **Your settings reset every time you reload.** This is a client bug that affects every addon:
  Forever saves addon settings and never reads them back. It has been reported to Blizzard, and
  Magely says so in chat once a game update fixes it.
- **Not yet played on a mage by its author.** The code has an offline test suite, and the same
  engine and window run Priestly in game today, but this build has not been through a hands-on
  pass: whether the Mage spells are recognised, how long they last on Forever, and the instance
  names are still to be confirmed in game. If something looks wrong, please report it, and type
  `/console scriptErrors 1` to see errors the client otherwise hides.
- **The cooldown request pane is gone for now.** The TBC version could track Innervate and Power
  Infusion and whisper a request. Forever does not let addons read the combat log, which the pane
  relied on, and neither spell exists at the current level cap. It is planned to come back once it
  can be built on something that works here.

### Changed
- **Built on the same engine and window as Priestly and Wildly** (the LibGroupBuffs library), so
  fixes found in any of them reach all three. The window keeps Magely's look: the cyan border, and
  a header, title and icon that follow your talents.
- **Left-click works before you know Arcane Brilliance.** It buffs whoever needs Arcane Intellect,
  and switches to Brilliance on its own once you learn it. Nothing is ever wired to a spell you do
  not have.
- **Amplify Magic and Dampen Magic each keep their own setting** - always, when someone in the
  group has it, or by instance - and both rows can show at once.
- **The instance lists are Forever's.** The TBC dungeons and raids are gone; the list now has
  Forever's instances, including its new ones, which start unchecked until someone knows what they
  need. Entering a dungeon or raid the list does not know says so once, if you use "by instance".
- **Your spec is read from your talents' spells** (Arcane Power, Combustion, Ice Barrier). At the
  current level cap nobody has them yet, so everyone gets the plain Mage look for now.
- **Arcane Powder appears in the footer once you know Arcane Brilliance**, not before.

### Added
- **During a fight, hovering a row lists who still needs the buff,** and says how current that is,
  because the game hides buffs in combat.
- **Buff state that cannot be read shows as `?`** instead of a false "missing".
- **Options:** lock the window's position, turn the click hints off, and choose which side the
  per-member popover opens on.
- **`/magely pos`** explains where the window is and why.

### Fixed
- **Clicks work whether your client acts on key down or key up.**
- **Closing the window in a fight** now says it closes when combat ends, and does, instead of
  failing silently.
- **Magely stays out of the way on other classes:** no window, no options page and no chat
  messages - `/magely` answers with one line saying what Magely is for.

## v0.1 - 2026-05-16

The TBC Anniversary release.

### Added
- Initial **Magely** addon implementation for TBC Anniversary.
- Mage-only addon/class gating.
- Core buff tracking for **Arcane Intellect / Arcane Brilliance**.
- Optional **Amplify Magic** and **Dampen Magic** tracking with encounter-mode options.
- Optional cooldown request pane for **Innervate** and **Power Infusion**.
- Whisper request prefix: `[Magely]:`.
- Configurable cooldown whisper spam protection.

### Changed
- Cooldown pane anchored below main frame and aligned to main frame width.
- Cooldown request action moved to cooldown spell icon click.
- Deployment convention uses `## Version: dev` in deployed TOC.
