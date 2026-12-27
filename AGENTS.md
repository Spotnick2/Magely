# Magely Agent Instructions

Trust these instructions. Search the codebase only when information here is incomplete, stale, or
appears incorrect.

## Review policy

Use `$wow-addon-review` as the shared source of truth for review routing, committed-diff scope,
client/API evidence handling, validation, finding format, and merge-readiness verdicts.

Repository-specific additions:

- Post every pull-request review and follow-up review on the PR, then link the posted review in the
  final response.
- Reviews run from `C:\Projects\WoW\Magely`. PR numbers overlap with Priestly, Wildly and
  LibGroupBuffs, so name the repository explicitly when reviewing from elsewhere
  (`gh pr diff 2 -R Spotnick2/Magely`).
- Builds: there is no build constant (#94). A new build with the same Interface is a diff, checked
  centrally (the root `CLAUDE.md`), and only an Interface bump is Magely's full re-check. Use the
  highest build in `C:/Projects/WoW/References/Forever/api/forever-api-<version>.<build>.md`. Runtime measurements for this client
  live in `C:\Projects\WoW\Priestly\docs\FOREVER-PROBE.md` (and Magely's own `docs/` once it has
  measured something Mage-specific); addon-agnostic Forever findings live in
  `C:/Projects/WoW/References/Docs/PORTING-TBC-TO-FOREVER.md`.

## What This Repository Is

Magely Forever is a World of Warcraft addon for **WoW: Forever 1.60.1** (Interface `16001`). It is
PallyPower-style Mage buff management for **Arcane Intellect / Arcane Brilliance**, **Amplify
Magic** and **Dampen Magic** across party and raid members.

**TBC Classic Anniversary is no longer supported.** The last TBC code is the history before the
Forever port (Interface 20505). Do not add flavor branching for it.

Forever is *Vanilla content running on Blizzard's Retail (Mainline) codebase*: content assumptions
are Vanilla, API assumptions are Retail. Read `C:\Projects\WoW\References\Docs\PORTING-TBC-TO-FOREVER.md`
before touching an unfamiliar API.

Magely is one of three thin hosts on **[LibGroupBuffs-1.0](https://github.com/Spotnick2/LibGroupBuffs)**
(with Priestly and Wildly). **Wildly is the closest model** (`C:\Projects\WoW\Wildly`: `Wildly.lua`,
`WildlyConfig.lua`, `tests/`), and **Priestly the first**: its instance list and its
detect / instance visibility modes are what Amplify and Dampen follow. They show how a host is
built; for what a Mage does, see the next section, which comes first.

### Ownership: class and host behaviour start in Buffy

**The ownership decision is Buffy's [`docs/FAMILY.md`](https://github.com/Spotnick2/Buffy/blob/8355388/docs/FAMILY.md)**
(Spotnick2/Buffy#85, merged in Buffy#90 at `8355388`). In short:

- **LibGroupBuffs** owns the engine and the window, and never knows a class.
- **Buffy** owns class behaviour (the Mage's definitions, defaults, targeting, instance list,
  reagent, spec look, the flags the host reads) and the host policy every addon repeats (aura →
  visibility with the combat latch, roster and talent forgetting, spell refresh), in its `Family/`
  files.
- **Magely** owns its product: TOC, identity, slash commands, `MagelyDB` and every write to it,
  migrations, the options panel, its reporter's text.

Mage and host behaviour start in Buffy. **A fix found in Magely is filed on Buffy, or made there
first**, then reaches Magely through its pin, in its own PR.

**Since #92, `Family/` is Buffy's.** `Family/Family.lua` (the shared rules), `Family/Instances.lua`
(the instance registry), `Family/Mage.lua` (the Mage recipe) and, since #107, the settings pages'
`Family/Settings.lua` (widgets), `Family/ClassSheet.lua` (the Mage's sheet) and
`Family/InstancePicker.lua` (the "Edit instances" dialog) are a byte-for-byte copy of Buffy's
at the commit `family.pin` names. CI's `tests/verify_family.sh` (Buffy's checker, exported with
them) fails on a missing, extra or edited file, or a commit that isn't on Buffy's `main`.
`.gitattributes` stores them with LF, because the check compares git blobs. **Never edit `Family/`,
`family.pin` or `tests/verify_family.sh` here.** To take a newer recipe:
1. From Buffy's checkout: `bash Tools/family/export.sh ../Magely MAGE --settings [--sha <commit>]`.
   Without `--settings` it removes the three settings files. It
   rewrites `Family/`, `family.pin` and `tests/verify_family.sh`, and commits nothing.
2. Run the suite. `tests/test_family.lua` holds Magely to what its players see: its defaults equal
   to the recipe's for the keys `MagelyDB` stores, and a scripted session over five `MagelyDB`
   fixtures giving exactly `tests/family_parity_556a56c.txt`, recorded on Magely before #92 (one change since, named in the test: #126). A
   difference there is a change players will see: check it, and record the new text only with the
   reason in the PR.
3. One Magely PR: the pin bump and whatever the adapter needs.
4. Say so on the Buffy issue the family manifest names for that behaviour (below).

**What Magely has adopted is recorded in Buffy, not here** (Buffy #89): Buffy's
`Tools/family/manifest.json` gives each shared behaviour's state for Magely (adopted, planned,
excluded or n/a) and the in-game checks passed or pending. Buffy's "Family drift" report checks
`family.pin` against it. A merged adoption, or an exception, is recorded there by a Buffy PR. The
procedure is Buffy's `docs/FAMILY.md`, "The family manifest".

The adapter, `MagelyFamily.lua`, gives the recipe and the shared rules a host: `Get` reads
`MagelyDB` live (nil before it exists, and the rules apply their own fallbacks), `IsBuffEnabled` is
`Magely_IsBuffEnabled`, `API` is `Magely.API`, `title` is the name the recipe colours by spec,
`ReadAura` and `WantsOpen` go to `Magely.engine` and `Magely.visibility` (made later, by
`Magely.lua`), and `UnknownInstance` words that report. It refuses another recipe interface
(`ns.family.API`) or a missing file or rule, naming it once in chat, and `MagelyConfig.lua` and
`Magely.lua` then stop at their first line, as they do for a missing library. The recipe has more
defaults than Magely (`growDirection`, `showReagents`, `autoBuyPowder`, `powderTarget`,
`frameScale`): `MagelyDB` stores none of them, and `DEFAULTS` stays Magely's own list.

There is no build system, compiler or package manager. CurseForge's packager handles releases.

## Port status

The port lands in slices, one issue and PR each:

1. **Foundation** — TOC, `MagelyCompat.lua`, `.pkgmeta` externals, tests, deploy, CI, this file.
2. **Config** — `MagelyConfig.lua` on the library's Settings write path, Priestly's panel shape,
   one Forever instance list with Amplify and Dampen flags.
3. **Host** — `Magely.lua` becomes DEFS + engine + window + spec look + Arcane Powder footer +
   events; the hand-built TBC window, and the cooldown pane with it, is deleted, not ported.
4. **v1.0.0**, handed to testers for the in-game pass (below).

The cooldown pane is not a slice any more: it is being built in Buffy (below).

Slices 1 to 4 are done and **v1.0.0 is the first Forever release**. It shipped before anyone on
the port had a Mage - a deliberate exception to the rule under Validation, made by the owner and
stated in the release notes.

**There is a Mage now.** The first in-game pass on one (2026-09-27, build 70009) is recorded in
`docs/FOREVER-NOTES.md`: Arcane Intellect known and its clicks wired, at least 59:56 remaining
after a cast (the total unmeasured), surnames in the popover. What Magely shares with Priestly - the engine, the window, the settings path, the combat
rules - is taken as measured by Priestly. What is Mage-specific and not yet seen in play stays
listed there as **unmeasured**. The release check's first full run (70959, 2026-11-18, recorded
there) covered Amplify and Dampen in each mode outdoors, clicks in and out of combat and the
options panel. Still unmeasured: instance mode inside a dungeon, the close surviving a zone-in,
Brilliance and its reagent (level 56), raids. Record each as it is measured, and delete this
section once the checklist there has been run.

`H.NOT_YET_PORTED` in `tests/harness.lua` is empty. It stays, with the check in `test_bridge`, until
this section is deleted. Update this section as slices land, and delete it when the port is done.

### The cooldown pane is Buffy's, not Magely's

The TBC addon had an optional second pane tracking Innervate and Power Infusion providers, with a
click to whisper a request. **The owner decided (2026-11-18, #75) that it is built in Buffy first,
not in the single-class addons**, so Magely does not port it, and `Tools/MagelyProbe` - which
existed only for the pane's questions - is retired. Its measurements stay in `docs/FOREVER-NOTES.md`
("Measured by `Tools/MagelyProbe`"): the combat log is forbidden, other players' casts arrive
with a **secret** `spellID`, talents live in a traits config. Its code is in git history
(`Tools/MagelyProbe` at `825abae`). Do not bring the pane back here without the owner's word.

## Repository Layout

- `Magely.toc` — addon manifest: interface version, saved variables, load order.
- `MagelyCompat.lua` — the bridge to the shared library: asks it for Magely's instance
  (`lib:New`, exposed as `Magely.GB`) and its compat layer as `Magely.API`, and holds Magely's one
  reporter, which prints everything the library has to say — the settings checks and rejected
  events. `Magely.RegisterEvents` is the one way to register an event. No API code lives here.
- `Family/` — **Buffy's** shared rules, instance registry and Mage recipe, at the Buffy commit
  `family.pin` names (above). Never edited here. `family.pin` is not packaged.
- `MagelyFamily.lua` — the adapter: builds the host they read Magely through, and calls them once
  into the addon's private table (`ns.mage`, `ns.isVisible`, `ns.buffMode`, `ns.auraMayReopen`),
  never a global.
- `MagelyConfig.lua` — `MagelyDB`'s defaults, repairs and every write to it, exported config
  helpers. See "Config" below.
- `MagelyOptions.lua` — the options pages, built with Buffy's settings files. See "The options
  pages" below.
- `Magely.lua` — the engine and the window built from the recipe, event handling, slash commands
  and the test seam. See "The host" below. Everything else is
  LibGroupBuffs (one file, `LibGroupBuffs.lua`, since r26; the names below are its sections, each
  built through `Magely.GB`):
  - `Engine` is the buff logic (aura cache, roster, stats, targeting, click mapping,
    `UNIT_AURA` filtering).
  - `UI` is the window (rows, popover, secure buttons, dragging, ticker, what combat defers),
    drawn in LibGlass-1.0's material.
  A change to how buffs are read, targeted or drawn belongs in the library, not here.
- `docs/FOREVER-NOTES.md` — what is measured and what is not, and the in-game checklist.
- `tests/` — Lua 5.1 unit tests, no game client. See `tests/README.md`.
- `Tools/deploy.ps1` — deploy to the local Forever AddOns folder: Magely's files as the TOC lists
  them, `Family/` included (a file the TOC names but the repository lacks stops it before anything
  is copied, and one it no longer names is removed), and both libraries at their
  `.pkgmeta` pins (it runs LibGlass's own deploy first; see "Two dependencies" below). `-Probe` /
  `-ProbeOnly` deploy `Tools/MagelyProbe` too / alone, through `..\ForeverProbe`'s
  (`$env:FOREVERPROBE`) own `Tools\deploy.ps1 -Module` (#87): it deploys the host, refuses a
  module that doesn't depend on it, lists a missing file or fails `luac -p` (copying nothing), stamps
  the copy's TOC with the commit, lints its globals and removes files it no longer lists.
- `Tools/MagelyProbe/` — the **in-game release check**, a ForeverProbe module (`/fp mp`, procedure
  `/fp steps mp check`; see Validation). Not the cooldown pane's old probe (retired in #75): the
  name came back with this job. It changes the modes, the three `track*` keys and `showSolo`
  through `Magely_SetConfig` so each mode can be seen, and has the owner click through the
  options panel, so it saves every key in `DEFAULTS` and both instance lists first and puts them
  all back (`/fp mp restore` by hand). It only observes the window: a rebuild from the probe would
  pass a check whose point is that Magely's own paths update it. Read `References\Docs\PROBES.md` and
  `ForeverProbe\docs\GUIDE.md` before changing it. Never shipped (`.pkgmeta` ignores `Tools`).
  ForeverProbe is private, so CI skips `tests/test_probe.lua` (`FOREVERPROBE_OPTIONAL=1`): run
  `tests\run.ps1` before a PR that touches the probe.
- `.github/workflows/package-check.yml` — tests against the pinned libraries, `Family/` checked
  against Buffy at `family.pin`, a dry-run package,
  and a check that the zip is exactly the addon plus both libraries at their pins. On a tag it then
  publishes that zip as a GitHub Release and on Wago Addons (see Releasing).
- `tests/release_files.sh` — the tag's release notes and `release.json`, for those two jobs.
- `.pkgmeta`, `README.md`, `CHANGELOG.md`, `LICENSE` — packaging and user-facing material.

**Two dependencies, embedded side by side:**

- **[LibGroupBuffs-1.0](https://github.com/Spotnick2/LibGroupBuffs)**: compat layer, engine,
  window, window policy, settings.
- **[LibGlass-1.0](https://github.com/Spotnick2/LibGlass)**, the glass material LibGroupBuffs'
  window draws with. LibGroupBuffs does not embed it itself (the packager does not fetch an
  external's own externals), so Magely declares both. See "The glass material" below.

Neither is ever committed here — `Libs/` is git-ignored:

- **Release:** `.pkgmeta` `externals` embeds them at `Libs/LibGroupBuffs-1.0` and
  `Libs/LibGlass-1.0`, each **pinned** — to a tag (`r<MINOR>`), or to a full commit while piloting
  a library release before it is tagged — so a release cannot change underneath its own source.
  Never `tag: latest`, and **no comment on a value line**: the packager's YAML reader keeps it as
  part of the ref. **Never push a Magely tag, alphas included, with a commit pin:** CurseForge's
  webhook silently builds no file from one (Buffy v0.1.1-alpha1/-alpha2). Get the library tagged
  first.
- **Deploy:** `Tools/deploy.ps1` deploys both libraries **at their `.pkgmeta` pins** by default
  (#89): `References\Tools\Use-LibAt.ps1 -Pin -KeepSet -PassThru` makes clean cached copies and
  prints each commit, and a pin it can't resolve stops the deploy before anything is copied. A
  variable already set wins (`$env:LIBGLASS`, `$env:LIBGROUPBUFFS`), so `Use-LibAt.ps1 -Lib LibGlass
  -PR <n> -Deploy` deploys that pull request; `-Library` / `-LibGlass` win over both. To try local
  library work, `-SiblingLibs` takes each library from its variable, else the checkout **next to
  this repository** (`../LibGroupBuffs`, `../LibGlass`), as it is.
- **Tests:** `tests/run.ps1` reads `-Library` / `-LibGlass`, else `$env:LIBGROUPBUFFS` /
  `$env:LIBGLASS`, else the sibling checkouts. Run them at the pins with
  `Use-LibAt.ps1 -Repo <this repo> -Pin -Run 'pwsh -NoProfile -File tests/run.ps1'`. Both scripts
  print the revision they used, warn when a copy is not at its pin (`tests/pins.ps1`; a plain copy
  without `.git` is matched by its MINOR, #88), and fail loudly if one is missing. There is no
  vendored fallback.
- **CI** fetches each pinned ref (`tests/fetch_external.sh`), not the libraries' `main`.

`.pkgmeta`'s externals are read **by path**, through `tests/pkgmeta.lua` — run.ps1, deploy.ps1, CI
and the manifest test all use it. With two externals, "the first `tag:` in the file" is LibGlass's.
`NEEDS_MINOR` in `MagelyCompat.lua` must equal the pinned LibGroupBuffs MINOR;
`tests/test_manifest.lua` checks the TOC paths, the externals, the pins, the floor and the ignore
rules all agree.

### The bridge

`MagelyCompat.lua` calls `lib:New({ owner = "Magely", report = Report, needs = NEEDS_MINOR })`
**under pcall**. `New` refuses a copy that did not finish loading, a missing or half-loaded
LibGlass, and one older than the floor. On a refusal the bridge prints one line in chat and
stops, and `MagelyConfig.lua` and `Magely.lua` stop when `Magely.API` is nil.

**`New`'s error is never printed to players.** Its wording is for developers, it cannot tell
whose copy failed, and a crash inside `New` has no position under pcall, so its text cannot tell
a crash from a refusal. `WhyRefused` words it by **`lib:Refusal(NEEDS_MINOR)`'s code** (r28):
`incomplete`, `glass-missing`, `glass-incomplete`, `too-old`. A `nil` reason (a crash or host
mistake), a code this build does not know, and a `Refusal` that throws all read as "failed to load
completely". An active copy with no `Refusal` (another addon's r26/r27) is read from the libraries'
markers instead, the same facts in `New`'s order:

| Fact | Magely says |
|---|---|
| no library at all | missing from Magely's Libs folder; reinstall |
| a copy without `New`, below the floor | Magely's own copy did not load; reinstall |
| a copy without `New`, at or above the floor | failed to load completely; reinstall |
| `lib.ready ~= active` | that copy did not finish loading - **`/console scriptErrors 1` shows whose**, not "reinstall": LibStub runs the newest copy, which may not be Magely's |
| LibGlass not registered | missing from Magely's Libs folder; reinstall |
| LibGlass registered, `ready ~= minor` | another addon's copy failed; `scriptErrors`, as above |
| below the floor | names both versions; reinstall - **never that it crashed** |
| anything else | failed to load completely |

`New`'s own text goes into the developers' `error()` as `lib:New said: …`.

Constructors are **dot calls on the instance**: `GB.Engine(host)`, `GB.UI(host)`,
`GB.Settings(spec)`, `GB.Visibility(spec)` (each fills in `owner` and `report`); shared data is
`GB.STATES`, `GB.PET_GROUP`, `GB.LOAD_CHECK_KEY`, `GB.MINOR`.

**One reporter.** The library never prints; everything it says arrives at the bridge's
`report(text, kind)`, which the settings object inherits. A kind's rewording lives with the file
that owns it, in `Magely.reportFilters[kind]` (`MagelyConfig.lua`: `settingsLoaded`; there is no
`newBuild` since LibGroupBuffs r40, #94);
a filter returns the text to print, or nil to say nothing. Rejected events arrive as kind
`"events"` and are recorded in `Magely.eventFailures` **before** the chat-frame check; the label is
coloured by the line's shape (`^([^:]*:)(.*)$`), not the library's words.

### A gap in a library seam

The seams were designed from Priestly alone and widened for Wildly; Magely may find more. **Never fork or patch the library from here.** Fix it in
`C:\Projects\WoW\LibGroupBuffs`, following that repository's `AGENTS.md`: issue, branch, PR, `MINOR`
raised in every runtime file, the previous tag's files added as test fixtures, Priestly's and
Wildly's suites run against the working copy, merge, tag `r<MINOR>`. Then bump the pin here:
`tag:` in `.pkgmeta` and `NEEDS_MINOR` in `MagelyCompat.lua`, together, in a Magely PR - **in a
release made anyway**: players get library fixes earlier through whichever addon ships the newest
copy, since LibStub runs that one.

Before calling something a gap, read the UI section of `LibGroupBuffs.lua`: `appearance()` already
accepts a `title` (a spec coloured `|cffRRGGBBMagely|r`), though the library's `AGENTS.md` does not
list it yet.

## The host

`Magely.lua` exposes, for the config: `Magely_ScheduleRefresh`, `Magely_ForceRebuild` (does nothing
in combat for an open window - the library rebuilds it at combat end - and **never reopens a
window the player closed**; it goes through `WantsOpen`), `Magely_OnSoloToggle`,
and `Magely_ApplyAlpha`. It also publishes `Magely.engine` and `Magely.visibility`, which the
adapter's host reads.

It no longer decides **when** the window opens. That is `lib.Visibility` (LibGroupBuffs r24):
Magely builds one `vis` with its class, solo setting and saved `visible`, and its events report what
happened — `vis:Login()`, `ReadyCheck()`, `GroupJoined()`, `RosterChanged()`, `SoloToggled(on)`,
`ContentChanged()`. **Do not add a window-policy branch to `Magely.lua`.** This used to live here, in
Priestly and in the third addon as three copies, and every defect they produced was one found in a
single addon and left standing in the other two (LibGroupBuffs#22 lists them). `ContentChanged` is
one method for every source — a setting, a spell learned, a tank appearing, zoning — because
splitting it is what grew the copies.

What stays Magely's is whether a notification is worth making at all: the class it is for, and whether it has
anything to report: an Amplify landing **in combat** is not reported until the fight ends, because
auras cannot be read then and only Magely knows that about its own rows. Its test seam is
`Magely._test`.

One rule Wildly does not need: an Amplify or Dampen **landing** can give a closed window its row
(Intellect untracked, the rest "when detected"). The `UNIT_AURA` handler calls
`AuraEventIsRelevant` first, whatever the window does (it also clears the library's remembered cast
refusals, r48), then acts on the shared `F.AuraAction` (`ns.auraAction`; Buffy #128, its
FAMILY.md "Host events" is the contract):

- `"refresh"`: the window is open, `ui:ScheduleRefresh()`.
- `"reopen"`: closed, out of combat, the window `WantsOpen`, and a learned, enabled, detect-mode
  buff is now on that unit. `vis:ContentChanged()` opens it only when the library's rule would
  (never over the player's close), and a burst is one rebuild (r14, LibGroupBuffs #22).
- `"latch"`: closed, in combat, with such a buff in detect mode. No aura is read, so it can't ask who
  has it: it sets `auraRecheckPending`, which a later `nil` never clears. `PLAYER_REGEN_ENABLED`
  reads it after `ui:OnCombatEnd()` and makes one `ContentChanged()` call, so an aura gone by then
  opens nothing and nothing secure is touched in the fight (#91).
- `nil`: nothing.

**A read the client refuses says nothing new (#126, Buffy #163).** Detect mode keeps its last readable
answer for this group, so a boss pull, which closes the reads just before the lockdown, no longer gives
nobody's Amplify a row. With no answer yet (a `/reload` in the fight) the row shows. The player's own cast
is the only sign while the reads are closed, so three things reach the rule through the host:
`host.BuffRem` (the engine's, which knows that cast), `host.ScheduleRefresh` (its estimate ends with no
event) and `F.CastAction` (`ns.castAction`), asked on `UNIT_SPELLCAST_SUCCEEDED` **after**
`ui:RefusalEvent` and answering `"latch"` or `"reopen"` as above. `F.ShowRule`'s second value, `ns.forgetDetected(key)`, hears
every setting change from `MagelyConfig.lua`'s `onChanged`, before the replaceable `Magely_OnConfigChanged`.
A buff hidden on an old answer comes back through `F.AuraAction`: the first member who reads again asks for one
rebuild. Known limits until the reads open: a buff somebody else gave in the 0.35 s before they close
with the window open, or while the player kept it closed.

Never call `ui:Open` from here.

### Buff definitions

`DEFS` are the recipe's (`MAGE.defs`), ID-based, the library's format: `id`, `snglID`, optional `grpID`, enUS `sngl` / `grp`
fallbacks, `fallbackIcon`, a `duration` seed, and `snglRanks` / `grpRanks`, each rank's spell ID and level
(r54): the library casts the highest known rank within 10 levels above the member. Names are resolved from IDs at runtime by
`engine:RefreshSpells()`, never the reverse.

| id | snglID | grpID | Notes |
|---|---|---|---|
| `intellect` | 1459 Arcane Intellect | 23028 Arcane Brilliance | Left-click Brilliance when known, else Intellect. Always visible. |
| `amplify` | 1008 Amplify Magic | — | Both clicks cast Amplify. Visible by its own mode. |
| `dampen` | 604 Dampen Magic | — | Both clicks cast Dampen. Visible by its own mode. |

The TBC flags `always`, `needsKnown`, `optional` and `leftUsesSingle` are **gone**. Availability is
the engine's (a row exists only for a spell the Mage knows), a def with no `grpID` casts the single
spell on both clicks, which is what `leftUsesSingle` did, and the engine's `isVisible(def, groups,
ord)` is the shared rule (`F.ShowRule`), asked **one buff at a time**, so both rows can show
at once. One behaviour change from TBC: Intellect used to show even when unknown (`always`); now,
like every row, it needs the spell.

### Reagent

`footerItems()` shows **Arcane Powder** (17020) once Arcane Brilliance is known and the Intellect
row is tracked, with the TBC build's count colours (50 / 25). Brilliance has one rank in Vanilla
content, learned at 56, so there is one reagent.

### Appearance

`appearance()` returns the spec's icon, a **spec-coloured title** (`|cffRRGGBBMagely|r` - the
library applies `look.title` on every rebuild, `ApplyAppearance` in `LibGroupBuffs.lua`), the header strip
tinted towards the spec colour, and the header and footer lines; the border stays Magely's cyan
`#3fc7eb`, and the popover keeps the library's colours, as the TBC build's did. Never fork the library's UI
for a colour: if a colour has no key, that is a library gap.

All of this is the recipe's (`MAGE.appearance`); a change to it is made in Buffy. The spec comes
from known spells, by ID, cached when spells change (never per rebuild): Arcane
Power (12042) → Arcane, Combustion (11129) → Fire, Ice Barrier (11426) → Frost, else the plain Mage
look. Icons and colours are the TBC build's. The talent-tab scan is gone on this client, and Summon
Water Elemental is a TBC spell.

## Config

There is **no
class gate at file scope**: on any class but Mage its event frame does nothing - no options page,
no `MagelyDB`, no chat - and every accessor copes with `MagelyDB` being nil.

**`PLAYER_LOGIN` is the only event registered at file load (#116).** The rest are registered by the
login handlers once they have read a Mage (`RegisterGameplayEvents` in `Magely.lua`, the two zone
events in `MagelyConfig.lua`), so another class is never called for an aura, a bag or a vendor.
Never register one at file scope. A new event goes in `tests/test_class_gate.lua`'s list.

It exposes, for `Magely.lua`: `Magely_EnsureDefaults`, `Magely_ShowSolo`, `Magely_TrackPets`,
`Magely_IsBuffEnabled` (`intellect` / `amplify` / `dampen`), `Magely_GetBuffMode`,
`Magely_GetFrameAlpha`,
`Magely_FrameLocked`, `Magely_ShowClickHints`, `Magely_PopoverSide`, `Magely_LearnDuration` /
`Magely_GetLearnedDuration`, `Magely_BuffDuration`, `Magely_GroupMin`, the write paths `Magely_SetConfig(key, value)`
and `Magely_SetInstance(which, name, tracked)`, their hook `Magely_OnConfigChanged(key)` (empty
today), and `Magely_HandleEnteringWorld` (`Magely_CheckClientBuild` went with the build notice, #94). It calls
`Magely_ForceRebuild`, guarded, on zoning.

### The options pages

`MagelyOptions.lua` (#107) registers two pages at login, each built on its first show: **Magely**
(Buffy's class sheet, with Magely's "Left click in a group" rows under it through `opts.extra`) and
**Window**. The widgets, the sheet and the instance dialog are `Family/`'s and never changed here.
The pages, their order and their words are Magely's. Never copy Buffy's own pages
(`BuffyOptions.lua`): they read Buffy's globals.

- The pages write through `ns.host`: `SetConfig` and `SetInstance` are **complete writes**, the value
  through `Magely_SetConfig` / `Magely_SetInstance` and then what the window needs (`EFFECTS`:
  opacity re-applies, a left-click setting refreshes the wired aim, the rest rebuilds). Each hook
  (`Magely_ForceRebuild`, `Magely_OnSoloToggle`, `Magely_ApplyAlpha`, `Magely_ScheduleRefresh`) is
  looked up guarded: a setting saves even if `Magely.lua` failed to load.
- `host.Stores(key)` (`ns.storesSetting`) is Magely's own answer, from `DEFAULTS` and the instance
  maps. The shared sheet leaves out a control whose key isn't stored.
- A new setting needs its default in `DEFAULTS`, a control, and a repair in `EnsureDefaults` when a
  bad value would read one way and show another. `tests/test_options.lua` fails for a setting
  without a control, or a control without a setting.
- Frames are anonymous. Tests reach the controls through `Magely._testOptions.O.controls[key]`.
- Never register with the game menu's Escape (`RegisterGameMenuEscHandler`): it taints every Escape
  after it (Buffy #121).

### The left click in a group

`buffDuration`, `groupMode` (`always` / `min` / `never`) and `groupMinCount` (1-40) are the window's
`buffDuration` and `groupMin` options (LibGroupBuffs r44, r45), under Buffy's keys and defaults. Off
and `always` is PallyPower's behaviour: the group spell at will, a powder a click. They govern the
left click on the Intellect row. In the popover `groupMode` applies but `buffDuration` doesn't: a
left click on a member is the player's own choice of target, so it can spend a powder when nobody needs
the buff. It casts nothing at someone dead, offline or gone, and the popover can list someone who
just left until its rebuild: player-facing text never promises a cast. With Brilliance learned and not
Intellect (`hasGroup` without `hasSingle`), the library has no single to swap in: Brilliance is the only
spell either button can cast, solo too, whatever the settings (`buffDuration` can still leave the
row's left click empty), and the page, its tooltip and `/magely help` say so (#112). Otherwise, solo it
casts Arcane Intellect whatever they say. With no Arcane Powder in the bags the left click, the popover's
included, casts Intellect when it's learned, **even when nobody needs it and `buffDuration` is on**
(#124): the recipe's `C.groupReagentCount` answers the library's hook of that name, exactly 0 for
"none", and nil (no change) without Brilliance or with the Reagent Economy perk (`F.ReagentFree`, not
measured on a character who has it; read on `C.refresh`, never per rebuild). `BAG_UPDATE` calls `ui:RefreshFooter()` directly, so a pull right
after the last powder inherits Intellect; in combat nothing is rewired. `PLAYER_REGEN_ENABLED` calls it
right after `ui:OnCombatEnd()` too, whose own rebuild waits 0.2 s: a second pull can come sooner. Who "needs it" is the library's `GroupNeeders`: since r48, members the single spell has in range.

### Vendor restocking (#57)

Off by default (`autoBuyPowder`), up to `powderTarget` (80, 1-200) Arcane Powder. The rules are shared:
the recipe's `MAGE.restock` says which item (only with Brilliance learned and Intellect tracked), and
`F.PlanRestock` how many and in which calls; its header in `Family/Family.lua` and Buffy's
docs/FAMILY.md ("Restocking at a vendor") are the contract. `Magely.lua`'s "A vendor visit" is Buffy's
buyer: it gathers the facts (LibGroupBuffs r49), makes the calls and reports what arrived.

- `pendingRestock[itemID]` is both the report's record and the guard against buying twice. It ends when
  everything asked for arrived, or at its own 10 s timeout. Never clear it on a bag update.
- The chat line is the bags' gain ("Restock: 60 more Arcane Powder in your bags."), never "Bought": the
  client doesn't say which purchase an item came from (Codex on #114).
- **Buffy always** (the owner's rule, Buffy #130): while Buffy is loaded (`ns.buffyLoaded()`, asked at
  each visit) Magely buys nothing, even with Buffy's restocking off. The setting is kept. A client that
  can't answer (nil) buys nothing either: never a double purchase.
- Gold or bag room the client hides is unknown, and unknown buys nothing.
- With the real Buffy: LibGroupBuffs' `tests/coexist.sh`, in both load orders. It has no vendor visit of
  its own yet; `tests/test_restock.lua` covers the rule with Buffy reported loaded.

### Amplify and Dampen

Each has its own mode, `always`, `detect` or `instance` (`amplifyMode`, `dampenMode`), and both
rows can show at once. An unknown saved mode is repaired to `detect`.

**The rule is Buffy's**, `F.ShowRule` in `Family/Family.lua`, over the recipe's `modeKeys` and
`instances`:

- **detect** reads every member through the engine (`host.ReadAura`) with the names it resolved
  from spell IDs (`def.names`), so it works in every locale. A read that combat blocks counts as
  detected: dropping the row at the pull would be worse.
- **instance** finds the instance the player stands in by its **map ID** (`GetInstanceInfo()`'s
  8th value) each time it is asked, then reads `amplifyInstances` / `dampenInstances` under that
  entry's `key`. It gates on `instanceType ~= "none"` (outdoors the name is the continent), and
  reports a dungeon or raid the list does not know once per session, while an "instance" row is
  being decided. Up to v1.2.0 Magely matched the name, and five keys differ from the client's.

**The list is `MAGE.instances`**: `Family/Instances.lua` holds each entry's `key`, `mapID` and
category, `Family/Mage.lua` its `amplify` and `dampen` defaults and tooltip. Defaults are advice, not
measurement, except the two Forever raids' (#106). A key is also the saved choice's name: never
renamed. The saved maps are backfilled by `EnsureDefaults` and **never pruned**, and written one
flag at a time through `Magely_SetInstance` (the library's `settings:SetIn`).

Zoning (`PLAYER_ENTERING_WORLD`, `ZONE_CHANGED_NEW_AREA`) calls
`Magely_ForceRebuild` - not a refresh, which does nothing for a window that closed for want of
rows. `Magely.lua`'s ForceRebuild must never reopen a window the player closed.

## SavedVariables

`MagelyDB` is **per character**; `MagelySVCheck` is account-wide and holds only the library's
`svLoadCheck` marker, so the addon can tell when account-wide storage works. Same as Priestly and
Wildly. The TBC addon kept `MagelyDB` account-wide; there is no migration, because this is a
separate install.

**SavedVariables load back on 70009.** Through 69977 nothing did, per-character included
(Priestly's `docs/FOREVER-PROBE.md` section 11): every session started from defaults. The addon is
still written so losing every setting at login is survivable - the beta has broken this once, and
Magely v1.0.0 shipped before the fix.

**No build constant, no build notice** (#94; the root `CLAUDE.md`'s rule). Up to v1.1.2,
`MEASURED_ON_BUILD` (70959 last, #67) made a development copy say once per new build that it
differed, remembering it as `MagelySVCheck.seenBuild`. LibGroupBuffs r40 retired the library's
half, and `Magely_EnsureDefaults` removes a saved `seenBuild` once, through the hook, only from an
existing table. `test_config_seam` checks that no login, `/reload` or `PLAYER_LOGIN` says anything
about the build, in a `dev` copy, an unpackaged checkout or a release, and that nothing is saved.
`docs/FOREVER-NOTES.md` keeps each build's findings, dated; `/pprobe` in a fight (aura secrecy)
and the full-exit SavedVariables check were last run in full on 70009 (Spotnick2/priestly#60). An
Interface bump is the full re-check: record it there.

**There is no second, settings-check constant** (`SV_BROKEN_ON_BUILD` is gone, and
`test_config_seam` fails if it or `svBrokenOnBuild` comes back). Since LibGroupBuffs r14 the load
check decides from the marker's own recorded build: a marker returning under a different build was
read after a restart, which is the fix; one from the running build is a relog or `/reload` and is
silent. A `loads` latch keeps later patches quiet, and r15 also reads the `announced` latch r12
wrote, so nobody is told twice (LibGroupBuffs #31). Do not reintroduce a host build number for it:
that is what announced a fix on every relog (LibGroupBuffs #27).

- **Never verify persistence by reading the SV file or diffing it against `.bak`.** It always
  looks populated because `EnsureDefaults` rewrites every default each session. Count launches
  inside the addon, or check a key that defaults to nil (`pos`).
- **Never with `/reload` alone.** `/reload` keeps the client process alive and can only prove
  something is broken. Confirm with a **full exit and relaunch**.
- **Every write to `MagelyDB` or `MagelySVCheck` goes through the settings write path**
  (`Magely_SetConfig` / `Magely_SetInstance`, built with `Magely.GB.Settings`), except
  inside `-- config-owner: begin/end` regions in `MagelyConfig.lua` (three: the saved-table
  accessors, `EnsureDefaults`, the learned-duration cache). `tests/test_config_seam.lua` scans
  every ported file with the library's `tests/config_scan.lua` and pins the region count. Owner
  code that writes through a local alias reports it with `settings:Changed(key)`.

Current `MagelyDB` keys: `trackIntellect`, `trackAmplify`, `trackDampen`, `amplifyMode`,
`dampenMode`, `showSolo`, `trackPets`, `frameAlpha`, `popoverSide`, `lockFrame`, `showClickHints`
(all in `DEFAULTS`), `amplifyInstances` / `dampenInstances` (backfilled, never pruned),
`learnedDurations` (keyed by **spell name**, stamped with the client's **Interface** and reset only when that changes; a v1.1.2 table keyed by build is relearned once), `visible` and
`pos` (the window's own state, never defaulted), and `svLoadCheck` (never in `DEFAULTS`). **`svLoadCheck`
  must never be in `DEFAULTS`**: it detects Blizzard's fix by being written every session and never
  defaulted.

## The glass material

The window's look is **LibGlass-1.0** (`..\LibGlass`, github.com/Spotnick2/LibGlass, MIT), the
material every glass addon embeds. LibGroupBuffs draws with it; Magely never calls LibGlass itself
and has no `Glass.lua` or textures of its own.

- **Material changes are LibGlass PRs**, never edits here; how the window uses it is a
  LibGroupBuffs PR. Never edit either checkout from this repository's session: a need found here
  goes on that library's issue tracker.
- **How it's embedded:** `.pkgmeta` externals put it in `Libs\LibGlass-1.0\` — the only supported
  path, since its `MEDIA` is derived from it; anywhere else draws blank textures with no error — and
  the TOC loads its XML **before** LibGroupBuffs'. A dev copy comes from the LibGlass checkout's own
  `Tools\deploy.ps1`, which `Tools\deploy.ps1` here calls first.
- **The pin:** a tag, never `tag: latest`. Bump it only in a release made anyway.
- `tests/libfiles.lua` checks every texture LibGroupBuffs names is in LibGlass's `Media/`.
- **Colours passed to a glass bar's `SetStatusBarColor` must be plain** (the library's hook
  compares them): never a secret value.

## WoW API And Lua Rules

- Target the **Retail/Mainline** API. `WOW_PROJECT_ID == WOW_PROJECT_MAINLINE` here.
- Keep `## Interface: 16001`. The format is `%d%02d%02d`, so 1.60.1 → 16001. `11601` is a
  transposed-digit bug you will see in the wild.
- **Never call a moved API directly.** Add it to LibGroupBuffs' compat section and reach it
  through `Magely.API`.
- **Never copy a library function into a local** (`local F = API.F`). `API` is shared with every
  addon that embeds the library and a newer copy upgrades it in place; a copy keeps the old
  version. Call through `API`, or wrap: `local function F(...) return API.F(...) end`. Call engine
  and ui methods (`engine:GroupStat(...)`), never a copy of them.
- Register events only through **`Magely.RegisterEvents`**, never the library's
  `API.RegisterEvents*`, `GB.RegisterEvents` or a bare `frame:RegisterEvent`. `RegisterEvent`
  throws on an unknown event name and may return `false`; the wrapper calls `GB.RegisterEvents`,
  whose rejections reach Magely's reporter as kind `"events"`, printed and recorded.
- **`COMBAT_LOG_EVENT_UNFILTERED` cannot be registered** — it is a forbidden action here. Deaths
  are `UNIT_DIED`; other casts are unmeasured.
- **`C_Spell.GetSpellInfo(name)` only resolves spells the player KNOWS.** By ID it always works.
- **`UnitName(unit)` is a trap.** On 70009 it returns only the **first name** for *every* unit,
  player included, with the surname where the realm normally sits - so `local name, realm =
  UnitName(unit)` hands you a surname and calls it a realm. On 69913 the player alone came back
  joined, with a real realm; which reading is right is unresolved (Priestly's
  `docs/FOREVER-PROBE.md` section 4), so depend on neither. Display with `API.UnitDisplayName`
  (`GetUnitName(unit, false)`, which joins under both); key caches on `API.UnitKey` (GUID). The
  test stub models 70009 by default and 69913's shape for a unit given a `realm`.
- **`GetInstanceInfo()` returns the continent outdoors** — gate on `instanceType ~= "none"`.
- **Auras are unreadable in combat for every unit**, and a secret value throws when compared or
  truth-tested. Never read an aura outside the library (`API.ReadBuff`, the engine).
- `ReloadUI()` is protected — use `/reload`.
- Errors are off by default (`/console scriptErrors 1`) and stop being delivered after 100 in a
  session.
- Slash-command arguments can contain a two-word name: `^(%S+)%s+(.+)$`, never two `%S+`.
- Lua 5.1. `0` is truthy — `x or default` does not guard a numeric that can be 0.

## Content Rules (Vanilla, mid-beta)

- **Level cap is 60**, and the live beta is capped far lower (20). Never hardcode a cap.
- **Arcane Brilliance is level 56.** Every row must work single-target only; the engine's
  `ClickSpells` falls back so the primary click is never dead. Datamining says it buffs the whole
  raid here, like Priestly's Prayers (LibGroupBuffs issue #19); not measured.
- **The spec comes from known spells**, by ID: the talent-tab scan is gone
  (`GetNumTalentTabs` / `GetTalentTabInfo` do not exist). Summon Water Elemental is a TBC spell.
  At a cap of 20 no 31-point talent is learnable, so every Mage shows the plain Mage look.
- **Instances are Forever's**, not TBC's: the TBC list is dead content. The registry is Buffy's
  `Family/Instances.lua`, matched by map ID.
- **Durations are learned, not assumed.** `DEFS[].duration` is a seed; the engine learns the real
  value from live auras, keyed by spell name.

## Secure UI Rules

The window is LibGroupBuffs' UI section, which owns these rules; do not reimplement them here.

- **In combat the window touches nothing.** Both frames parent secure buttons, so the client
  silently refuses to hide, move, re-anchor or stop a drag on them. `ui:Close()` returns false and
  the host says the window closes when combat ends (`onCloseDeferred`); `ui:OnCombatEnd()` on
  `PLAYER_REGEN_ENABLED` does what was asked.
- Buttons register **both mouse edges** (`API.ClickEdges`), and **never set `typerelease`** — that
  would cast twice and burn two reagents.
- **The library alone uses secure snippets** (r55): they send a right click in combat to somebody
  revived during the fight. Never add a `SecureHandler*`, `_onstate-*` or state driver here.
- **Known limitation, do not try to fix it:** a roster change mid-combat can hand a wired `raid3`
  token to a different player until `PLAYER_REGEN_ENABLED`.

## Validation

Offline, on every change:

```powershell
pwsh tests\run.ps1        # luac -p + all unit tests; needs ../LibGroupBuffs, ../LibGlass and Lua 5.1's luac
pwsh tests\run.ps1 -KitDev   # the same against the ..\WowTestKit working copy, not the pin
bash tests/fetch_external.sh Libs/LibGlass-1.0 <dir>   # clone a library at its .pkgmeta pin (what CI does)
```

The test scaffolding is WowTestKit (`C:\Projects\WoW\WowTestKit`; its README is the reference)
at the commit and client build `tests\kit.pin` names. `tests\run.ps1` puts that commit in
`%LOCALAPPDATA%\WowTestKit\<sha>` and hands off to the kit's runner; CI fetches it with
`tests\fetch_kit.sh`. `tests\kit.lua`, `kit.ps1` and `fetch_kit.sh` are the kit's bootstrap
copies: never edit them here. A kit need is an issue on the kit, worked around in
`tests\wow_stubs.lua` with a `-- WowTestKit #N:` comment meanwhile. `tests\run.ps1 -KitDev`
runs against the `..\WowTestKit` working copy instead of the pin.

Magely reaches the kit through **LibGroupBuffs' shared stub** (r35 and later): it starts with
`dofile("tests/kit.lua")`, which run from this repository loads *this* repository's `kit.lua` and
`kit.pin`. So `kit.pin` and the `.pkgmeta` LibGroupBuffs pin move together: with a `kit.pin` and an
older library pin, CI would get a stub that knows nothing of the kit. The assertions are the kit's
global `check` / `eq` / `done`, which `tests/harness.lua` keeps as `H.check` / `H.eq` / `H.done`.
**The kit's `print` goes to `WoW.chat`, not the terminal**, and `done()` also fails on a stray `|`
in any printed line. `tests/test_methods.lua` is `Kit.checkMethods`: every widget method the
exercise made the addon (and its libraries) call must exist on that widget type in the pinned
build. `kit.pin`'s `build=` is only the kit's API data build: under the root rule it moves at an
Interface bump, or when verifying a name a build's diff changed needs that build's data.

The first lines name each library checkout and revision the tests ran against, and warn when one
is not at its `.pkgmeta` pin. They differ while working on a library; they must match before a
release. **Test against clones of the pins**, not `../LibGroupBuffs` as another session left it:
a branch there can carry a shared stub for a different client build.

**The stub is shared.** The client surface lives in `../LibGroupBuffs/tests/wow_stubs.lua`, one
copy for Priestly, Wildly and Magely (LibGroupBuffs#21) — it was a copy here until the glass
material needed mask, slice and status-bar methods in all three at once, which is the drift a copy
was always going to cause. `tests/wow_stubs.lua` is now a thin layer holding only what is Magely's:
its default class and its own globals. A new *API* stub goes in the library, where all three get
it; a new *global* goes in the layer. Anything the source reads guarded (`if Magely_OpenConfig
then`) must be allowed as nil, or the guard throws inside the stub instead of exercising the
branch it protects — `tests/test_bridge.lua` checks the guards against the list.

The stub is an **allowlist**: reading any global it does not define fails the run. Before stubbing a new global, confirm it exists in the newest
`C:/Projects/WoW/References/Forever/api/forever-api-<version>.<build>.md` and stub it with the client's exact signature;
never add one because a test failed. Strict globals do not cover **methods** — for anything built
on a widget method, execute it and assert what it produced.

In game — **nothing ships without this pass**. The one exception so far is v1.0.0, released
before anyone on the port had a Mage (see Port status). There is one now, so the next release needs
the pass. It is a guided procedure, `/fp steps mp check`, on a Mage of level 18 or higher:

```powershell
pwsh Tools\deploy.ps1 -Probe
```
```
/console scriptErrors 1
/reload
/fp steps mp check
/fp steps mp restock    # spends gold: 45 Arcane Powder, or none with Buffy loaded
```

After the owner's `/reload`, read the results yourself: `ForeverProbe.lua`
(`steps.records["MagelyProbe/check"]`), `MagelyProbe.lua` (its log) and `!Bugsy.lua` for Lua errors
(`problems[].lastSession` against `BugsyDB.session`), then record them in `docs/FOREVER-NOTES.md`.
What the procedure covers is the list below; `docs/FOREVER-NOTES.md` keeps the checklist too.

- AddOn list: enabled **and not flagged out of date**.
- `/magely help | config | show | hide | reset | pos`; drag the frame.
- Rows appear for what the Mage actually knows; no Brilliance wiring when it is not known.
- Amplify Magic (level 18) and Dampen Magic (level 12) in each mode, alone and together.
- Instance mode inside a listed dungeon; a close survives zoning in.
- The left click under each "Left click in a group" choice (level 56), solo, and with no Arcane Powder.
- Left and right click cast, out of combat and in combat, on yourself and a party member.
- Enter combat: timers count from the cache; a member never seen shows `?`, not `MISS`, and a grey
  timer once you cast the buff on them.
- A low-level member: the rank cast, and `LOW`; somebody revived in combat: the right click.
- Roster churn: invite/leave, reshuffle subgroups, pets — state follows the player, not the slot.
- Footer: Arcane Powder only once Brilliance is known, and its count.
- Options pages: every control of both, and the "Edit instances" dialog (Save, Cancel, the X).

## Workflow

1. **Open an issue first**, with enough context to review against.
2. **Branch** off `main`. Never commit to `main` directly.
3. **Open a PR** referencing the issue (`Closes #N`). CI runs the syntax check, the unit tests and a
   dry-run package build.
4. **Review before merge** using `$wow-addon-review`; post the result on the PR.
5. Squash-merge, then delete the branch.

## Releasing

CurseForge (project **1545112**) builds from a repository webhook when it sees a tag, and
publishes `CHANGELOG.md` as the release notes. The same tag's `package-check` run then publishes
the zip it built and checked as a GitHub Release (with `release.json`) and on
[Wago Addons](https://addons.wago.io/addons/magely) (project `XKqEwxKy`), with the tag's
`CHANGELOG.md` section as the notes on both (#46). A tag therefore reaches three places: watch its
run, not just CurseForge. The shared guide is `C:\Projects\WoW\References\Docs\RELEASING.md`.

**Never let the packager publish from CI.** It only ever runs with `-d`. On a tag without it, it
would publish a second time alongside the webhook (see Priestly's `AGENTS.md`, Packaging, for the
history), and send the whole `CHANGELOG.md` to GitHub and Wago. `package-check.yml` has three jobs:
- **`check`**, on every pull request, push to `main` and tag: the syntax check, the unit tests, the
  `-d` dry-run package, the zip checked by `tests/check_package.py` (step 3 below), and
  `tests/release_files.sh` (the tag's notes and `release.json`, read from the packaged TOC). It
  keeps the zip and those two files as artifacts, and has read-only permissions. A manual run
  (below) skips the kit, the syntax check and the unit tests: the tag's push run already ran them,
  and a tag that predates one would stop before packaging. So it first requires that push run's
  `check` job to have passed (`actions: read`); a tag with no push run left (past GitHub's run
  retention) can't be retried, and needs a new tag.
- **`release`**, on a tag once `check` passed: a GitHub Release with **that** zip, `release.json`
  (so addon managers such as WowUp pick the Forever zip) and the tag's section as the notes.
  Alpha/beta tags are pre-releases. It's the only job with `contents: write`.
- **`wago`**, on a tag once `check` passed: the same zip to Wago's upload API, to the project named
  by the packaged TOC's `## X-Wago-ID:`, with `alpha`/`beta`/`stable` from the tag and
  `supported_forever_patches` from the interface (16001 → `1.60.1`). It fails if Wago doesn't list
  that patch for Forever yet (a new client build). Only this job sees the `WAGO_API_TOKEN` secret.

**To publish a tag again** where one target failed (Wago didn't list the patch yet, a network
error): Actions → Package check → Run workflow **from `main`**, with the tag and `github` or `wago`.
`check` rebuilds the **tag's** tree, notes included; a fixed changelog on `main` doesn't change
them. If another tag points at the same commit (an alpha promoted without a code change), `check`
drops it from its checkout so the zip carries the requested tag's version. A second `github` run
completes a release an earlier run left unfinished: the release stays a draft until the zip and
`release.json` are both up, and a retry reuses it, keeps a zip already uploaded, deletes unfinished
assets, replaces `release.json`, then publishes (the template's step, RELEASING.md §5). The
release's title is the packaged TOC's Title, colour codes stripped: "Magely Forever 1.2.0".

1. **Every tag needs a `CHANGELOG.md` entry, committed before the tag is pushed**, written for
   players.
   A release tag (`vX.Y.Z`, not an alpha or beta) also updates **both READMEs** in its prep PR:
   `README.md` and `README.curseforge.md` (tracked since v1.2.0, a presentation page: RELEASING.md §1) describe what this release does, and
   nothing it no longer does. Say in the PR whether `README.curseforge.md` changed: the owner pastes
   it into CurseForge and Wago after the release (RELEASING.md §3, §4; #63).
2. The release type comes from the **tag name**: `alpha` → Alpha, `beta` → Beta, else Release.
3. **Check the published zip is the addon at the tag and its pinned libraries, and nothing else.**
   CI checks the BigWigs packager's zip, but releases are built by CurseForge's own packager from
   the tag webhook, which CI cannot run, and **the two do not behave the same**. Download the
   published file and run the same validator CI runs (Buffy #88), from `main`, with both libraries
   at the **tag's** pins:
   ```
   pwsh C:\Projects\WoW\References\Tools\Use-LibAt.ps1 -Repo . -Pin -Run "python tests/check_package.py <zip> --ref <tag> --version <tag> --extras tests/package.txt --lua '<lua 5.1>'"
   ```
   (`-Pin` reads `main`'s `.pkgmeta`: when `git diff <tag> main -- .pkgmeta` isn't empty, give
   each library `-Lib X -Ref <the tag's pin>` instead; RELEASING.md §4 has the recipe.) It checks the exact file set (the TOC, its Lua files, each
   library's XML, the files it loads and `LICENSE`, LibGlass's textures), the TOC equal to the
   source with only the version filled in, the addon's files equal to the tag's (so the packager
   rewrote no Lua, the #32 bug), and each library equal to its
   pin.

   **CurseForge does not apply an external's own `.pkgmeta`.** Measured on Priestly's v2.0.6
   download: the library's `tests/`, `AGENTS.md`, `CLAUDE.md` and `README.md` all shipped. The
   entries under `Libs/LibGroupBuffs-1.0/` and `Libs/LibGlass-1.0/` in *this* `.pkgmeta` are the
   guarantee, and `tests/test_manifest.lua` mirrors them from each library's own list.
4. Keep `@project-version@` in the TOC; `Tools/deploy.ps1` rewrites it to `dev` in the deployed
   copy only.
5. **Check the tag's `package-check` run**: `release` and `wago` green, the GitHub Release holding
   the zip and `release.json`, and the Wago version listed for 1.60.1 (RELEASING.md §4). If `check`
   failed, neither published, but CurseForge's webhook build has already happened.
