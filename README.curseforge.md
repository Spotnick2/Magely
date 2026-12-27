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

The number beside a row's icon says who is without the buff: red for alive, grey for dead, white for
offline.

When Forever hides aura data in a fight, Magely keeps counting down from its last reading. A buff
you cast meanwhile shows a **grey timer**, estimated from your cast. With nothing to count from, Magely
shows **?** rather than guessing that a buff is gone.

## One click to rebuff

In a group, left-click casts Arcane Brilliance once you know it. Until then it casts Arcane Intellect
on someone who needs it. Right-click casts Arcane Intellect. No targeting.

**You decide when an Arcane Powder is spent:** whenever you click, only when enough members need the
buff, or never. One more option skips a Brilliance nobody needs when you click a row.

"Enough members" and "never" need Arcane Intellect. If you learned Arcane Brilliance from a book
without it, Brilliance is the only spell either button can cast on that row, so a click can spend a powder even
on "never", and even when you're solo.

**Out of Arcane Powder?** Left-click casts Arcane Intellect instead, if you've learned it, even when
nobody needs it. If you run out during a fight, that starts when the fight ends. With the Reagent Economy
perk, Brilliance needs no powder, so left-click stays on it.

**Low-level friends** get a lower rank of Arcane Intellect, Amplify or Dampen Magic when your highest is
too high for them, as long as the game tells Magely their level. Arcane Brilliance has no lower rank.
Someone too low for every rank you know shows `LOW`.

**Revived in combat:** right-click a row to rebuff a player who died and came back during the fight.
Hunters and pets are left out. *Not checked in game yet.*

If the game refuses Arcane Intellect because something stronger is already on a member, the
click skips them for a while instead of trying again.

## Restock Arcane Powder at vendors

Once you know Arcane Brilliance, set how many powders you want to carry. Magely buys what's missing
when you open a vendor who sells them, within your gold and bag space. It's off until you turn it on,
and it leaves the shopping to Buffy when Buffy is loaded.

## Amplify and Dampen when they matter

Show Amplify Magic and Dampen Magic always, only when someone already has them, or in the
dungeons and raids you tick, whatever language your game is in. "When someone has it" goes by the last
reading while the game hides buffs, so a row that was hidden because nobody had the buff stays hidden at a boss
pull. If Magely has read nothing yet, such as after a `/reload` during the fight, the row shows. Hunter and warlock pets are left
out of Arcane Intellect, which Forever doesn't allow on them.

## A window that stays out of your way

The window opens when you join a group. Minimize it to its title bar, close it, lock it, set its
opacity and choose which side the member list opens on. A request made in a fight waits until
the fight ends. Its text uses a font for your client's language, so names on a Korean or Chinese
client show as text.

## What's new in 1.4.0

- **No Arcane Powder left:** if you've learned Arcane Intellect and Brilliance needs a powder, left-click
  casts Arcane Intellect instead of a Brilliance the game refuses.
- **Low-level players** get a lower rank of your single buffs when your highest is too high for them, or
  show `LOW`.
- **Dead and offline players** are counted apart from those who need the buff.
- **Someone revived in combat** can be rebuffed with a right click on their row.
- **A grey timer** instead of `?` after your own cast while the game hides buffs, also after Mor Grayhoof
  in Lower Blackrock Spire.
- **Fixed:** with Amplify or Dampen Magic set to show when someone has it, a row already hidden because
  nobody did no longer appears at a boss pull.

The changes in 1.4.0, and those in 1.3.0 (vendor restocking, the left-click choices and the options
pages), have passed offline tests but haven't been checked in game in Magely yet. Buffy, which shares the
same window and Mage rules, was played in small groups, and what was seen there worked. No check is recorded in
either for the left click with no powder, the Reagent Economy perk, the grey timer, the right click on a
revived player, the boss pull, the exact level at which someone is too low for a rank, or Arcane Brilliance
cast with such a player in the group. Please report anything that looks wrong.

## Getting started

Join a group and the window opens. `/magely config` opens the options, and `/magely help` lists
every command and click.

This edition is for **Forever** (Interface `16001`). For TBC Classic Anniversary, use the archived
**v0.1** release.

**[The full guide](https://github.com/Spotnick2/Magely#readme)** has every command, option and
limit. Report problems in the [GitHub issue tracker](https://github.com/Spotnick2/Magely/issues) or
the CurseForge comments, with the lines `/magely help` ends with.

Created by **Spotnick**. MIT licensed.
