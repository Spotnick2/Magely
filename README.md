# Magely Forever

**Magely** is a lightweight buff manager for mages, inspired by **PallyPower**. It tracks
*Arcane Intellect* (and *Arcane Brilliance*), *Amplify Magic* and *Dampen Magic* across your party
or raid and lets you rebuff with a single click.

This is the **World of Warcraft: Forever** edition (client 1.60.1, Interface `16001`).

> **[Buffy](https://github.com/Spotnick2/Buffy) is the new consolidated version.** It combines
> Magely, Priestly and Wildly in one addon on the same engine, and picks Mage, Priest or Druid
> buffs for the character you log in. It starts with fresh settings rather than importing
> Magely's, so disable Magely while you use it, or you get two buff windows.

![Magely buff window in a group](https://raw.githubusercontent.com/Spotnick2/Magely/main/docs/screenshots/magely-01.png)

*Earlier-build screenshot. The cooldown-request pane shown here is not in the current Forever
version; the buff window has since gained additional controls.*

> **Playing TBC Classic Anniversary?** Install **v0.1**, the last release for that client. It stays
> available on CurseForge for the Anniversary game version. The Anniversary line is no longer
> being developed.

Magely shares its engine and window with **Priestly** and **Wildly** through the
[LibGroupBuffs](https://github.com/Spotnick2/LibGroupBuffs) library, so a fix to one reaches all
three.

---

## Features

* **One row per group, per buff**, colour-coded by how many people are missing it, with the lowest
  remaining timer on the bar.
* **One-click buffing.** In a group, left-click casts Arcane Brilliance. Right-click buffs the first
  person missing Arcane Intellect. No targeting.
* **You decide when a powder is spent.** Left-click can cast Arcane Brilliance whenever you click, only
  when enough members need it, or never. A click on the row can also skip a recast nobody needs (a
  click on a member in its list doesn't). Solo, left-click casts Arcane Intellect.
  If you know Arcane Brilliance but not Arcane Intellect, Arcane Brilliance is the only spell a click
  on that row can cast, whatever you set.
* **Out of Arcane Powder,** left-click casts Arcane Intellect instead, and the row's tooltip says why.
  It can cast even when nobody needs the buff, with *Skip unnecessary group recasts* on too. In combat
  the game keeps the spell the button held when the fight began, so running out then changes nothing until
  it ends. Left-click stays on Arcane Brilliance if you haven't learned Arcane Intellect, or if you
  have the Reagent Economy perk (not checked in game yet).
* **Low-level players get a rank they can take.** Arcane Intellect, Amplify and Dampen Magic are cast at
  the highest rank you know that the player can take: up to 10 levels above theirs, the classic limit.
  When the game doesn't give their level, Magely uses your highest rank. Arcane Brilliance has no lower rank.
  A player too low for every rank you know shows `LOW` and isn't counted as missing. When the only
  members missing Arcane Intellect are too low for Arcane Brilliance, left-click casts Arcane Intellect on
  one of them within range, without a powder. With all of them out of range, it can still cast Arcane
  Brilliance, for a powder, though everyone else has it; with *Skip unnecessary group recasts* on, it
  casts nothing then.
* **Rebuff someone revived in combat.** When a player in a row's group dies and is revived during a
  fight, the row's right click casts the single buff on them, up to two clicks per revival. With several
  players revived, each gets a first click before anyone gets a second, and the row's tooltip names who
  is next. Hunters (Feign Death could look like a death) and pets are left out. It needs Arcane Intellect
  learned for that row. *Not checked in game yet.*
* **Works before you have Arcane Brilliance.** While you only know Arcane Intellect, left-click
  simply buffs whoever needs it. Nothing is wired to a spell you do not have.
* **Amplify and Dampen Magic when they matter.** Each has its own setting: always, when someone in
  the group already has it, or in the dungeons and raids you tick. Both rows can show at once. While
  the game hides buffs, *When detected on a group member* keeps what it last saw: a row hidden because
  nobody had the buff stays hidden at a boss pull. If you cast the buff yourself, its row
  shows, but a cast during a fight only adds it once the fight ends. With nothing read yet, such as after
  a `/reload` during the fight, the row shows too.
* **Per-member popover.** Mouse over a row for the full list with range indicators and per-person
  click casting.
* **Group-aware.** It follows party and raid changes, subgroups, and pets.
* **Reagent tracking.** The Arcane Powder count, once you know Arcane Brilliance.
* **Vendor restocking** (off by default). Open a vendor who sells Arcane Powder and Magely buys enough
  to reach the target you set. While Buffy is loaded, Magely buys nothing: Buffy's own setting decides.
* **Your spec's look.** The header, title and icon follow Arcane, Fire or Frost.
* **Window controls.** Minimize without closing, lock its position, adjust opacity and choose
  which side the member popover opens on.

---

## Usage

Use the header **-** to minimize to the title bar and **+** to restore. Requests in
combat wait until combat ends. Minimized state lasts for this session; `/reload`
or logging in expands the window again. **X** closes the window.

In the popover, **? beside the class icon** means spell range is unknown. While a left click casts
Arcane Brilliance, that includes anyone beyond Arcane Intellect's 30 yards: Brilliance may still
reach them, and the game doesn't say.
**? instead of a timer** means the buff cannot be read now, and Magely has nothing to count from: it
has no reading for that member, and you haven't cast the buff on them. A pet Magely never read stays on
`?` even after you cast a single buff on it.
**A grey timer** means the buff cannot be read now, and the time is estimated from your own cast. The
first real reading replaces it. It can be wrong: a dispel can end the buff sooner. A single
buff cast on a pet gives it no grey timer.

```
/magely          toggle the window
/magely show     force open
/magely hide     close
/magely config   open the options
/magely reset    reset the window position
/magely pos      why the window is where it is
/magely help     full command and click reference, then the spell names Magely reads
```

The window opens on its own when you join a group. On other classes Magely shows nothing and
says nothing, unless you type `/magely`, which answers with one line.
Settings and window position persist between sessions.

---

## Options

`/magely config` opens the **Magely** page, with a **Window** page under it. Settings are saved for
each character.

**Magely**
* **Tracked buffs:** whether the Arcane Intellect row shows.
* **Situational buffs:** Amplify Magic and Dampen Magic, each tracked or not, and when it appears:
  *Always*, *When detected on a group member*, or *In selected instances*. *Edit instances* opens a
  list you can search and filter. Nothing there changes until you press *Save*.
* **Targets:** whether pets are included.
* **Left click in a group:** when the Arcane Intellect row casts Arcane Brilliance: *Whenever you click*
  (the default), *When enough members need it*, with the number you set, or *Never, single buffs only*.
  *Skip unnecessary group recasts* makes the row's left click cast Brilliance only when someone is
  missing the buff or has under 10 minutes of it left. With no Arcane Powder, that click casts Arcane
  Intellect, even when nobody needs it.
* **Vendor restocking:** *Buy Arcane Powder at vendors*, off by default, and the target to reach.

**Window**
* Show it while solo, lock its position, show click hints, choose the side the member list opens on,
  and set its opacity.

---

## What the colours mean

**The number beside a row's icon** counts the members without the buff: **red** when they're alive, muted
red when Magely only remembers it from an earlier reading, **grey** when they're dead, white when they're
offline. A row where everybody is dead says `DEAD`, and one where everybody is too low level says `LOW`.

**Row colours:** green = everyone has it · yellow = some missing · red = nobody has it ·
grey = everybody is dead or too low level, or buffs cannot be read right now, and the row shows a time
estimated from your own cast, or `?` if there is nothing to count from. The client hides aura data during combat. A timer from the last
reading keeps its colour and keeps counting down, unless your own cast since would last longer.

**A muted MISS or count** means the buff was missing at the last reading, or its time has run out
since, and it can't be read now. Once you cast the buff on that member, they show a grey timer until
Magely can read it again. A single buff cast on a pet doesn't change it: it keeps the muted MISS.

---

## Installation

### CurseForge (recommended)

Install through the CurseForge app and enable it in game.

### GitHub and Wago

Download from [GitHub Releases](https://github.com/Spotnick2/Magely/releases/latest)
or [Wago Addons](https://addons.wago.io/addons/magely). Both include the required libraries.
The GitHub release includes `release.json` for compatible addon managers.

### Manual

Download the release zip and extract it so the folder lands at:

```
World of Warcraft/_forever_/Interface/AddOns/Magely/
```

---

## Good to know

**Pet eligibility:** hunter and warlock pets are excluded from Arcane Intellect
tracking and targeting. Amplify and Dampen keep their existing pet eligibility.

Magely uses single-target Arcane Intellect until you learn Arcane Brilliance. It learns buff
durations from live auras and keeps them until the game's Interface version changes, so a game
update doesn't reset them. The cooldown-request pane in the screenshot is from the older
Anniversary edition and is not available in Forever.
If a Forever instance is missing from the Amplify/Dampen list, please report its in-game name. With
Amplify or Dampen set to *In selected instances*, Magely also says so in chat when you're in one, with
its map number: please include that too.

**Not checked in game yet:** the changes in versions 1.3.0 and 1.4.0 have passed offline tests only.
* **1.4.0:** the left click with no Arcane Powder, ranks for low-level players, the count split by who is
  dead, the right click on someone revived in combat, the grey timer, and Amplify and Dampen Magic
  staying hidden at a boss pull. Buffy, which shares Magely's window and Mage rules, was played in
  groups of 2 and 5 with the same library, and what was seen there worked. No check
  is recorded in either addon for the left click with no powder, the Reagent Economy perk, the grey timer,
  the revived right click, the boss pull, the exact level at which a player is too low for a rank, or
  Arcane Brilliance cast with such a player in the group.
* **1.3.0:** the options pages, the left-click choices, vendor restocking, recognising an instance
  whatever the client's language, and when Magely starts listening to the game (at login, on a Mage).

Please report anything that looks wrong, such as a window that doesn't open or follow buffs.

**Vendor restocking** buys only from a vendor who sells Arcane Powder for gold, when you open the
vendor, once you know Arcane Brilliance and track Arcane Intellect. It stops at your gold, your bag
space and the vendor's stock. Chat then says how many more you have, which includes any you bought
yourself meanwhile. If it buys nothing when you expected it to, close the vendor and open it again.
While Buffy is loaded, Magely buys nothing, even with Buffy's own restocking off.

The window's text uses a font for your client's language, so names on a Korean or Chinese client
show as text. A Korean or Chinese name on an English client still shows as boxes, because the
English client has no font for it.

Forever can hide aura data during combat. Magely then counts from its last reading or your own cast,
and shows `?` when it has neither (see *Usage*). Some bosses keep buffs hidden after the fight too,
until the group leaves the dungeon (Mor Grayhoof in Lower Blackrock Spire). Window movement, closing and minimize/restore requests made during
combat take effect after combat ends. If the window closed itself for want of rows (Arcane
Intellect untracked, Amplify and Dampen set to show when detected), an Amplify or Dampen Magic
cast on someone during a fight brings it back when the fight ends, if the buff is still on someone in the group
then. A buff that wore off or was removed during the fight leaves it closed, and a window you
closed yourself stays closed. While buffs stay hidden after the fight, only your own cast brings it
back then. Someone else's brings it back at the first buff change in the group once buffs can be read again.
*When detected on a group member* also goes by its last reading while buffs are hidden, so until they
can be read again it can miss a buff someone else cast in the last moment before that, or while you kept
the window closed.

If the game refuses Arcane Intellect with "A more powerful spell is already active" out of
combat, because something stronger is already on that member, a click on the row that casts Arcane
Intellect skips them for up to 30 seconds. Entering combat, or a buff being removed or updated on them, can end it sooner. Magely
can't tell in advance whose buff is stronger, so the first cast on that member still fails, and
when everyone left has been refused the click casts nothing. You can still pick them yourself from
the popover.

---

## Feedback

Open an [issue on GitHub](https://github.com/Spotnick2/Magely/issues) or leave a comment on
CurseForge. Include whether the problem happened in combat, and the lines `/magely help` ends
with: your locale, game build, Magely and library versions, and the spell names Magely reads from
the client, with any it could not read flagged. On a non-English client they are what tells a
missed buff from a name Magely cannot read. Typing
`/console scriptErrors 1` in game shows Lua errors that the client otherwise hides.

## Author

**Spotnick**

## License

MIT - see [LICENSE](LICENSE).
