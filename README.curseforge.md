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

Left-click casts Arcane Brilliance once you know it. Until then it casts Arcane Intellect on
someone who needs it. Right-click uses the single-target spell. No targeting.

If the game refuses Arcane Intellect because something stronger is already on a member, the
click skips them for a while instead of trying again.

## Amplify and Dampen when they matter

Show Amplify Magic and Dampen Magic always, only when someone already has them, or in the
dungeons and raids you tick. Hunter and warlock pets are left out of Arcane Intellect, which
Forever doesn't allow on them.

## A window that stays out of your way

The window opens when you join a group. Minimize it to its title bar, close it, lock it, set its
opacity and choose which side the member list opens on. A request made in a fight waits until
the fight ends. Its text uses a font for your client's language, so names on a Korean or Chinese
client show as text.

## What's new in 1.2.0

- An Amplify Magic or Dampen Magic cast on someone during a fight brings the window back when the
  fight ends, if it had closed itself for want of rows and the buff is still on someone in the group then. A
  window you closed yourself stays closed.
- Buff durations Magely learns from live auras are kept when the game updates, instead of being
  thrown away twice a week until your next cast.
- Dampen Magic is pre-ticked for both Forever raids, The Barrow Deeps and Hyjal Summit, from the
  magic damage players took over three logged raid nights, and their tooltips name the encounters. This is for
  a character setting Magely up for the first time: one that already used it keeps its ticks, and
  can tick Dampen for the raids in the options' Instances tab.
- The embedded LibGroupBuffs library is updated to r42.

## Getting started

Join a group and the window opens. `/magely config` opens the options, and `/magely help` lists
every command and click.

This edition is for **Forever** (Interface `16001`). For TBC Classic Anniversary, use the archived
**v0.1** release.

**[The full guide](https://github.com/Spotnick2/Magely#readme)** has every command, option and
limit. Report problems in the [GitHub issue tracker](https://github.com/Spotnick2/Magely/issues) or
the CurseForge comments, with the lines `/magely help` ends with.

Created by **Spotnick**. MIT licensed.
