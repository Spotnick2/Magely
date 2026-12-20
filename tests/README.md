# Magely tests

Unit tests that run under **Lua 5.1** (the interpreter WoW uses) with no game client. Plain
scripts on **WowTestKit** (`C:\Projects\WoW\WowTestKit`, Spotnick2/WowTestKit; its README is the
reference), at the commit and client build `tests/kit.pin` names. Same shape as Priestly's.

## Running

All tests:

```powershell
pwsh tests/run.ps1
```

`run.ps1` puts the pinned kit in `%LOCALAPPDATA%\WowTestKit\<sha>` (fetched once, then offline)
and hands off to the kit's runner; `-KitDev` uses the `..\WowTestKit` working copy instead. A
single test, from the repo root so the relative paths resolve, once `run.ps1` has fetched the kit:

```powershell
& 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_bridge.lua
```

Use the Lua **5.1** interpreter, not a newer Lua that may be first on `PATH`. `run.ps1` defaults to
`C:\Program Files (x86)\Lua\5.1\lua.exe` (override with `-Lua <path>`). The kit's runner runs
`luac -p` over the files `Magely.toc` loads, the library's and the probe's, with the `luac.exe`
beside `lua.exe`. That check is required: the kit's runner alone would only warn
(`luac -p SKIPPED`), so `run.ps1` fails first if there is no `luac.exe` there.

Each file ends with `<name>: N passed, M failed` (the kit's `done()`, which also fails on a stray
`|` in any printed line). **The kit's `print` goes to `WoW.chat`, not the terminal.**

`tests/kit.lua`, `kit.ps1` and `fetch_kit.sh` are the kit's bootstrap copies: never edit them
here. Magely reaches the kit through LibGroupBuffs' shared stub (r35 and later), which starts with
`dofile("tests/kit.lua")`, so `tests/kit.pin` and the `.pkgmeta` LibGroupBuffs pin move together.

**The tests need LibGroupBuffs-1.0 and LibGlass-1.0 checked out next to this
repository** (`../LibGroupBuffs`, `../LibGlass`), because Magely loads both
before its own files: LibGlass first, then LibGroupBuffs, which draws with it.
`run.ps1` takes `-Library <path>` and `-LibGlass <path>` instead, and prints
which checkout and revision it used, warning when one is not at its `.pkgmeta`
pin. A single test run by hand reads the `LIBGROUPBUFFS` and `LIBGLASS`
environment variables, or the sibling checkouts. There is no vendored copy to
fall back to, on purpose; a missing checkout fails loudly.

To test exactly what a release ships, clone each library at its pin:
`bash tests/fetch_external.sh Libs/LibGlass-1.0 <dir>` (and
`Libs/LibGroupBuffs-1.0`), then point the variables at those clones. CI does
exactly that, and fetches the kit at its pin with `tests/fetch_kit.sh`.

## How it works

- **`wow_stubs.lua`** — Magely's thin layer over the **shared** stub in
  `../LibGroupBuffs/tests/wow_stubs.lua`. The client surface lives there, one
  copy for Priestly, Wildly and Magely, so every absence and refusal measured
  on this client is measured once. What stays local is this addon's own: its
  default class and the globals it owns. **Add a new global here; look for an
  API's stub in the library.** The shared stub gives you
  frames that record secure attributes and refuse protected calls in combat, a `C_Timer` that
  collects callbacks, `C_UnitAuras` with a secrecy switch, known spells, and units with GUIDs and
  surnames. Drive it through the global `WoW` table. `dofile("tests/wow_stubs.lua")` **first** in
  every test.
- **`harness.lua`** — `check` / `eq`, `readFile`, `tocFiles()`, `loadLibrary()` (LibGlass, then
  LibGroupBuffs, each through its own XML, passing `("Magely", ns)` as the client does) and
  `loadAddon()` (the libraries, then Magely's files in TOC order, skipping `H.NOT_YET_PORTED` - the
  files still on TBC code).
- **`libfiles.lua`** — the one reader of the libraries' XML (the harness, `run.ps1`,
  `Tools/deploy.ps1` and CI use it), and the check that every texture LibGroupBuffs draws is in
  LibGlass's `Media/`.
- **`pkgmeta.lua`** — the one reader of `.pkgmeta`'s externals, by path.
  **`fetch_external.sh`** clones one at its pin and proves the checkout is it;
  **`pins.ps1`** (dot-sourced by `run.ps1` and `Tools/deploy.ps1`; Buffy's, copied whole, #88) says
  whether a local checkout is at its pin. A plain copy without `.git` (the cached pins included)
  reports its MINOR, matched against a `tag: rN` pin; a `.git` git can't read is never at the pin.
- **`test_deploy.ps1`** (Wildly's, for Magely's TOC) runs `Tools/deploy.ps1` into temporary folders,
  through an absolute path, a relative one, one holding `..`, one ending in a slash and a drive root
  (a `subst` letter, removed after): each deploy must hold exactly the files the TOC lists, with
  stale ones purged. `run.ps1` runs it last. CI doesn't: it runs on Linux.
- **`check_package.py`** (Buffy's, copied unchanged, Buffy #88) — is a package (a ZIP or a folder)
  exactly the addon at a commit and its pinned libraries: the exact file set, the TOC with only its
  version filled in, the addon's files equal to the git blobs, the libraries equal to checkouts at
  the pins. CI runs it on the BigWigs zip; a release runs it on CurseForge's file (AGENTS.md,
  Releasing). **`package.txt`** lists the files Magely ships that its TOC doesn't load: none.

## Test files

| File | What it pins down |
|---|---|
| `test_manifest.lua` | The TOC and `.pkgmeta`: WowTestKit's `Kit.checkToc` (interface, version token, each listed `.lua` exists, nothing listed twice), interface 16001, per-character `MagelyDB` plus the account-wide `MagelySVCheck`, load order (LibGlass, LibGroupBuffs, the bridge, Buffy's six `Family/` files, the adapter, the config, the options pages, then the host), `family.pin` naming exactly those six files, both externals read by path and pinned, `NEEDS_MINOR` equal to the pinned MINOR and at least r26, `.gitignore`, and each library's dev files ignored from here. |
| `test_bridge.lua` | Magely on top of LibGroupBuffs-1.0: `Magely.GB` is the instance `lib:New` made, `Magely.API` the library's own table, and the r25 copies (`.Settings`, `.Engine`, `.UI`, `.Visibility`) are gone. Rejected events and the settings checks reach the player through the one reporter (recorded even with no chat frame; the label coloured by shape). Magely refuses to start - saying why in chat, and never `New`'s own words - when the library is missing, has no `New`, did not finish loading, is below the floor, or LibGlass is missing or half-loaded; worded by `lib:Refusal`'s code (r28); a crash or host mistake inside `New`, a code this build does not know, or a `Refusal` that throws reads as a failed load, and a copy with no `Refusal` is read from the libraries' markers. Run against the real library put into each state, plus another addon's r25 or r27 loaded first and upgraded. Also scans every ported file: each `API.*` it uses exists, no library function is copied into a local, and events go only through `Magely.RegisterEvents`. |
| `test_availability.lua` | Magely's DEFS on the engine: ID-based with no TBC flags, which buffs get a row for what the mage knows, what each click casts (Brilliance when known, Amplify and Dampen single on both buttons), both optional rows at once, the toggles and each buff's own mode layered over availability, localized names, which detect mode matches on. |
| `test_family.lua` | Buffy's Mage recipe in Magely (#92): built once from the private table, no globals, `MagelyDB` read live through the host (and nothing erroring before it exists); the thirteen defaults Magely shares with the recipe equal to it, its three left-click ones equal to Buffy's, and none of Buffy's extra keys seeded; parity, where `family_parity.lua` runs one session (login repair, every read the window makes, the rows in each mode and all 31 instances, writes, a learned duration) over five `MagelyDB` fixtures and must give exactly `family_parity_556a56c.txt`, recorded on Magely before #92 (settings added since, such as #107's, are left out of what it writes down); and a missing `Family/` file, rule or interface said once in chat by name, with no frames. `Family/` being Buffy's bytes is `verify_family.sh`'s job, in CI. |
| `test_clicks.lua` | The secure attributes after a rebuild: Intellect vs Brilliance, Amplify and Dampen each on both buttons and aiming at whoever lacks its own buff, targets following who is missing it (a Brilliance counts), what the left click casts under each choice of #107 and solo, clearing rather than casting on a corpse, PreClick re-aiming, popover rows, both mouse edges, no `typerelease`, and hints that say what a click does. |
| `test_class_gate.lua` | Which events reach Magely, by class (#116): loading registers `PLAYER_LOGIN` only, another class's login registers nothing more and none of the gameplay or refusal events reaches Magely, and a Mage's login registers every one of them, once per frame that handles it. A new event goes in its list. |
| `test_frames.lua` | Executes every handler, event and slash command the host installs, and checks what they produce where it matters: login, hover poll, drag and lock, closing in combat (and being told), an Amplify landing counting as relevant, `/magely help` describing the live mapping, `reset` while locked, `pos`, and the Arcane Powder tooltip. |
| `test_host.lua` | What the window shows from the Mage recipe, against values written out in the test: Arcane Powder once Brilliance is known and its count colours, the spec from Arcane Power / Combustion / Ice Barrier (read when spells change, not per rebuild), and the spec's title, header and lines reaching the drawn window - including after a respec. |
| `test_spell_report.lua` | `/magely help` ends with the spell report (#48, #59): locale, build, Magely version and live library MINOR, then every form Magely matches auras against, with an English fallback flagged `UNRESOLVED` and counted, and a name built by an older library counted apart as of unknown origin (r34). Help in combat writes nothing to the protected window (`WoW.combatTouches`). |
| `test_visibility.lua` | When the window opens itself: at login in a group or solo mode, never on another class, a deliberate close surviving reloads, roster churn, ready checks and zoning, joining a group reopening it, a combat-time show honoured at combat end, the solo checkbox, the toggle, a window that closed for want of rows coming back when zoning in gives it an Amplify row, and an Amplify or Dampen landing on a closed window: it reopens the window (once per burst) unless the player closed it; in combat it is checked once when the fight ends, with no secure write in the fight, and an aura gone by then or not one of Magely's opens nothing (#91). The shared rule (Buffy #96, #128) lets only a learned, enabled, detect-mode buff on the changed unit rebuild the hidden window out of combat, and in combat remembers an aura only while there is such a buff. |
| `test_config.lua` | `MagelyDB` defaults (the cooldown-pane keys gone), the Amplify and Dampen modes each read back and repaired independently, the buff toggles, the Forever instance list (seeded, backfilled, never pruned, no TBC instances; Dampen pre-ticked for both Forever raids, with tooltips naming encounters, #106; each key's map ID pinned), instance mode by map ID (the five instances the client names differently and a localized name; the continent outdoors is not an instance; an unknown dungeon reported once, with its map ID, only to someone using "by instance"), detect mode through the engine with a blocked read keeping the row, both rows at once, learned durations per spell name, kept across a new build and reset by a new Interface, and the window's settings accessors. |
| `test_config_seam.lua` | The one write path: `Magely_SetConfig` and `Magely_SetInstance` report through the hook, the library's `config_scan.lua` finds no direct `MagelyDB` write in any ported file, the owner regions are pinned, another class gets nothing (not even on zoning), the SavedVariables-fix check fires (or stays quiet) on the right logins, and no login, `/reload` or `PLAYER_LOGIN` says anything about the build in a `dev`, unpackaged or released copy, with `MagelySVCheck.seenBuild` removed once and a non-table holder left alone (#94); and the learned-duration cache keyed by the Interface: a v1.1.2 build-keyed table unused and replaced on the first learn, a new build on the same Interface keeping it, a new Interface not using it, an unreadable one matching nothing. |
| `test_probe.lua` | `Tools/MagelyProbe`, the release check (`/fp steps mp check`), a ForeverProbe module (needs `../ForeverProbe` or `FOREVERPROBE`; skips in CI, which sets `FOREVERPROBE_OPTIONAL=1`, since ForeverProbe is private). The procedure runs end to end: each mode's rows are read from Magely's real window, a mode showing the wrong rows times out, a click counts only from its Arm, and the settings it changes come back exactly (a saved `false` included). |
| `test_refusal.lua` | Refusal memory (LibGroupBuffs r39, #97): the client's SENT, FAILED and `SPELL_FAILED_AURA_BOUNCED` error, dispatched through Magely's own forwarding frame, teach the library, and the next single-target click (left without Brilliance, right with it) aims past the refused member; counts unchanged, combat clears it, `UNIT_PET` prunes the engine. |
| `test_restock.lua` | Vendor restocking (#57): off by default, only with Brilliance learned and Intellect tracked, what limits a purchase (target, stock, gold, bag room, packs, the vendor's limit per call), nothing bought on gold or room the client hides, one record per purchase so nothing is bought twice and what arrived is reported once, and nothing bought while Buffy is loaded. The cases are Buffy's `test_merchant.lua` for the Mage. |
| `test_options.lua` | Magely's two settings pages (#107), used as a player would, with spies in place of the hooks `Magely.lua` defines: registered once at login and built when shown, a control for every setting and a stored setting for every control, each writing its key through the one write path and asking the window for what it needs; the instance dialog writing nothing before Save, only what changed on it, and dropping its stage on Cancel or another page; opening a page never rewriting a saved value; a second addon built from the same files, where neither reaches the other; zoning asks for a rebuild; nothing needs the host loaded. |
| `test_libfiles.lua` | Both libraries' file lists, read from their XML: LibGroupBuffs is one runtime file with no textures of its own, every texture it draws is in LibGlass's `Media/`, LibGlass ships its XML, LICENSE and textures; and `libfiles.lua` does not mistake a test for its own script mode. |
| `test_methods.lua` | WowTestKit's `Kit.checkMethods`: after an exercise of the window (every row, the popover and its hover), combat, every slash command, every control of both options pages and the instance dialog, each widget method the addon and its libraries called exists on that widget type in the pinned build. The exercise records 119 today, and the floor is 110 so it cannot quietly shrink. |
| `test_stub.lua` | The stub entries Magely changed from the library's copy (`strsplit` keeping empty fields) keep the client's shape. |

## The stub is an allowlist, and it must model absences

The shared stub fails the run on the read of any global it does not define, so it is the list of
APIs verified present on this client. This addon's own globals are added on top with
`WoW.allowGlobal`, in the local layer.

Anything the addon reads **guarded** — `if Magely_OpenConfig then`, which exists because
`MagelyConfig.lua` can fail to load while `Magely.lua` carries on — has to be allowed as nil there,
or the guard throws inside the stub and the branch it protects can never be tested.
`tests/test_bridge.lua` scans the source for those guards and checks them against the list, so the
two cannot drift. Never add a global because a test failed: confirm it in the
build-matched API dump (`C:/Projects/WoW/References/Forever/api/forever-api-<version>.<build>.md`) and stub it with the
client's exact signature, or list it as known-absent and make the addon cope.
