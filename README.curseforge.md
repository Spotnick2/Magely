# Magely Forever — mage buffs, one click away

![Magely's buff window in a group: one row per buff, each bar showing who needs it](https://media.forgecdn.net/attachments/1684/754/magely-01-png.png)

*Earlier-build screenshot. The cooldown-request pane shown here is not in the current Forever version.*

**A PallyPower-style buff manager for mages on World of Warcraft: Forever.** Magely tracks Arcane
Intellect, Arcane Brilliance, Amplify Magic and Dampen Magic for your party or raid, and rebuffs
with a click.

> **[Buffy](https://www.curseforge.com/projects/1760483) is the new consolidated version.** It
> combines Magely, Priestly and Wildly in one addon on the same engine, and picks Mage, Priest or
> Druid buffs for the character you log in. It starts with fresh settings rather than importing
> Magely's, so disable Magely while you use it, or you get two buff windows.

## Who needs a buff, at a glance

Each buff has a row for every group, coloured by how many are missing it: green when everyone has
it, yellow when some don't, red when nobody does. The bar shows the lowest time left.
Hover over a row to see every member, whether they're in range, and who each click will buff.

When Forever hides aura data in a fight, Magely keeps counting down from its last reading, and
shows **?** rather than guessing that a buff is gone.

## One click to rebuff

In a group, left-click casts Arcane Brilliance once you know it. Until then it casts Arcane Intellect
on someone who needs it. Right-click casts Arcane Intellect. No targeting.

**You decide when an Arcane Powder is spent:** whenever you click, only when enough members need the
buff, or never. One more option skips a Brilliance nobody needs when you click a row.

"Enough members" and "never" need Arcane Intellect. If you learned Arcane Brilliance from a book
without it, Brilliance is the only spell either button can cast on that row, so a click can spend a powder even
on "never", and even when you're solo.

If the game refuses Arcane Intellect because something stronger is already on a member, the
click skips them for a while instead of trying again.

## Restock Arcane Powder at vendors

Once you know Arcane Brilliance, set how many powders you want to carry. Magely buys what's missing
when you open a vendor who sells them, within your gold and bag space. It's off until you turn it on,
and it leaves the shopping to Buffy when Buffy is loaded.

## Amplify and Dampen when they matter

Show Amplify Magic and Dampen Magic always, only when someone already has them, or in the
dungeons and raids you tick, whatever language your game is in. Hunter and warlock pets are left
out of Arcane Intellect, which Forever doesn't allow on them.

## A window that stays out of your way

The window opens when you join a group. Minimize it to its title bar, close it, lock it, set its
opacity and choose which side the member list opens on. A request made in a fight waits until
the fight ends. Its text uses a font for your client's language, so names on a Korean or Chinese
client show as text.

## What's new in 1.3.0

- **Vendor restocking:** Magely can buy Arcane Powder up to a target you set. Off by default.
- **Left-click choices:** cast Arcane Brilliance whenever you click, only when enough members need it,
  or never. "Never" needs Arcane Intellect learned: without it, a click can still cast Brilliance.
- **Changed:** a left click on a group's Arcane Intellect row now casts Brilliance even when everyone
  has it, for a powder each time. Tick "Skip unnecessary group recasts" for the old behaviour.
- **New options pages,** with a searchable list of dungeons and raids. Your settings are kept.
- **Fixed:** Amplify and Dampen set to show in selected instances never showed in The Deadmines, The
  Stockade, The Temple of Atal'Hakkar, Krol'Dok Stronghold and Shaper's Terrace, and could miss any
  instance in a game client that isn't in English.
- **Fixed:** once you knew Arcane Brilliance, the member list showed `?` beside every online member
  instead of who is in range.

This version's changes have passed offline tests but haven't been checked in game yet. Please report
anything that looks wrong, such as a window that doesn't open or follow buffs.

## Getting started

Join a group and the window opens. `/magely config` opens the options, and `/magely help` lists
every command and click.

This edition is for **Forever** (Interface `16001`). For TBC Classic Anniversary, use the archived
**v0.1** release.

**[The full guide](https://github.com/Spotnick2/Magely#readme)** has every command, option and
limit. Report problems in the [GitHub issue tracker](https://github.com/Spotnick2/Magely/issues) or
the CurseForge comments, with the lines `/magely help` ends with.

Created by **Spotnick**. MIT licensed.
