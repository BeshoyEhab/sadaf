# Roadmap: everything that can still be made

Written 2026-12-28 from the code as it was that day. This file explains each
idea; [`TODO.md`](../TODO.md) is the short checklist. Both use the same IDs.

- **Value**: how much you would notice it. **Size**: S (one file or so),
  M (several files), L (needs its own plan in `docs/superpowers/plans/`).
- "Unconfirmed" means it was reported or suspected, but nobody has reproduced it.

**Suggested order:** R1, S1, P1, U1, F1, then whatever you feel like.

## Overview

| ID | What | Value | Size |
|---|---|---|---|
| **R1** | Version tags and a changelog | High | S |
| **R2** | Show what an update contains before installing it | High | S |
| **R3** | "Undo last update" and "Check for problems" buttons in Settings | High | M |
| **R4** | Live progress on the Updates page | Medium | S |
| **R5** | Uninstall command | Medium | M |
| **S1** | Build the plugin and check the QML in GitHub's tests | High | M |
| **S2** | Start the whole shell in a hidden window as a test | High | M |
| **S3** | Make shell-script warnings fail the tests | Low | S |
| **S4** | Confirm or close the old crash reports | Medium | M |
| **P1** | Pause video wallpapers when they are covered | High on battery | M |
| **P2** | Video thumbnails without starting a player | Medium | M |
| **P3** | Visualiser power choices | High on battery | S |
| **P4** | Performance check that catches slowdowns | Medium | M |
| **P5** | Find where the remaining memory goes | Medium | M |
| **U1** | Keep up with upstream every 14 days | High | S each time |
| **U2** | C++ colour scheme module | Medium | L |
| **U3** | C++ notification models | Medium | L |
| **U4** | Smaller upstream features | Medium | S to M each |
| **F1** | Plugins page that really installs, starts and stops | High | M |
| **F2** | New region picker with drawing tools | High | L |
| **F3** | Hover-to-open for every panel | Medium | M |
| **F4** | Services page | Medium | M |
| **F5** | Settings backup and restore | Medium | S |
| **F6** | Per-plugin settings | Low | L |
| **F7** | Translations | Medium | L |
| **D1** | Settings pages: retry buttons, loading and empty states | Medium | S |
| **D2** | Settings pages: matching spacing and headers | Low | S |
| **D3** | Screenshots in the README | High for visitors | S |
| **C1** | Split the two biggest files | Low | L |
| **C2** | Remove leftovers from the repo | Low | S |
| **C3** | License file at the top of the repo | Medium | S |

## Updates and releases

**R1. Version tags and a changelog.** The repo has no tags. Tagging good states
(`v2.1.0`) and keeping a `CHANGELOG.md` gives you a known-good version to return
to and gives other users something to refer to.

**R2. Show what an update contains.** `--check` reports only a count (`BEHIND=2`).
Listing the commit subjects, in the terminal and on the Updates page, lets you
decide before installing.

**R3. Undo and doctor buttons.** `./install.sh --rollback` and `--doctor` exist
only in the terminal. Both belong on Settings → Updates. If the shell will not
start, the terminal is still the way in, so keep both.

**R4. Live progress.** The Updates page shows the script's result when it ends.
Plugin builds take a while, so stream the last output line while it runs.

**R5. Uninstall.** The manifests already list every installed file, so an
uninstaller can remove exactly those, keep files you edited, and put back backups.

## Stability

**S1. Build and QML checks on GitHub.** The GitHub tests never compile the C++
plugin and never run `qmllint`. A broken build or a missing `import qs.services`
is found only on a real desktop. This is the biggest gap in the tests.

**S2. Start the whole shell as a test.** Run it in a nested, hidden Hyprland, open
each panel through IPC, and fail on any `ERROR` in the log. This method was used
by hand for the visualiser work and found real problems.

**S3. Shell-script warnings.** `shellcheck` runs, but its warnings are ignored
(`|| echo "non-blocking"`). Clean them up, then make it blocking.

**S4. Old crash reports (unconfirmed here).** From upstream's tracker, noted in
June: disabling a monitor (#1584), killing a window with several monitors (#471),
the weather breaking behind a VPN (#1069), YouTube in the media bar (#1594).
Try each one; fix it or close it.

## Lighter on CPU, memory and battery

Measured in isolated copies of the shell on 2026-12-28: with the visualiser off,
idle CPU is about 0%. With it on, about 5% of one core. The visualiser is
therefore nearly all of the idle cost, and other idle CPU work gains very little.

**P1. Pause covered video wallpapers.** Upstream `795e4350` (and `019bda23`, the
pause animation). Matters only if you use video wallpapers. They play through
mpvpaper here, so it needs adapting, not copying.

**P2. Video thumbnails without a player.** Upstream `c0451ad8`: the wallpaper
picker makes thumbnails without loading a video player for each one.

**P3. Visualiser power choices.** Possible options: off on battery, a lower frame
rate, or stopping when nothing plays. With the microphone option on, the bars
probably keep moving in a silent room (unconfirmed). Pausing it behind windows
was considered and dropped; the existing auto-hide option covers that.

**P4. Performance check.** Save the measuring script used for the visualiser as
`tests/perf.sh`: frames per second and CPU, compared with a stored result. The
clock blur that doubled every redraw would have been caught by it.

**P5. Remaining memory.** The live shell used 509 MB on 2026-12-28. No steady leak
was seen. Wallpaper, visualiser, notifications, tray and media made little
difference when switched off, so the next step is measuring the Qt and graphics
driver share before changing anything.

## Following upstream

**U1. Regular syncs.** The rule is at most 14 days between plans. The last one is
2026-12-28, so **the next is due by 2027-01-11**. `shell/upstream` is still based
on `d88fc0a1` and cannot move until U2 and U3 are planned.

**U2. C++ colour scheme module.** `d7da41fd`, `a16c9a39`, `2db5a09b`, `23152036`:
colours computed inside the shell instead of by the `caelestia` command, with all
the dynamic scheme types.

**U3. C++ notification models.** `db5a1e57`, `5c96659b`, `bad3e455`, `7490f463`:
popups per monitor and custom actions. Unlocks the smaller fixes `8c92a8cf`
(clicking a notification), `6dfba122` (long text) and `6243d2dd` (image changes).

**U4. Smaller features**, each usable alone:
- `ef5f7656`, `179c6203`: lock again after a shell crash. A security benefit, but
  it must be fitted to this fork's dimming before the lock.
- `e357dfb2`: a setting that turns the lock off completely.
- `df1bf2a5`: rounded screen corners.
- `08a82412`: a Settings page for the volume/brightness popup.
- `039ff5c8`: better file picker.
- `36cc254b`: video profile pictures.

## New features

**F1. A working Plugins page.** It shows which tools are installed and running, and
then tells you to use the terminal. Add a start/stop switch, start at login, and an
Install button that uses the normal password window.

**F2. Region picker with drawing tools.** Upstream `de243690`, `94e2e4b4`,
`5eed782b`: select an area, draw on it, save or copy. Could replace part of the
current grim/slurp/swappy set.

**F3. Hover-to-open for every panel.** Dashboard, launcher and sidebar can choose
their hover edge. The utilities panel, volume popup and session menu cannot.

**F4. Services page.** Show the state of sound, Bluetooth, network and the idle
service, with a restart button for each.

**F5. Settings backup and restore.** Export `shell.json`, the bar layout, the clock
position and the `custom/` Hyprland files as one file, and import it elsewhere.

**F6. Per-plugin settings.** For example EasyEffects presets or the OCR language.
Do F1 first.

**F7. Translations.** About 1,190 texts are already marked for translation, but
there are no translation files or loading code. Arabic would also need a
right-to-left check of every panel.

## Settings app polish

**D1. Retry, loading and empty states.** Network has a retry; Bluetooth has no
retry when scanning fails.

**D2. Matching layout.** `WallpaperAndStyle.qml` still sets 11 margins by hand and
`NetworkPage.qml` has no section headers. Audio, Bluetooth and Apps are done.

**D3. Screenshots.** The README has no pictures. For a desktop project that is the
first thing a visitor looks for.

## Code and repo upkeep

**C1. Split the biggest files.** `install.sh` (about 2,200 lines) and
`shell/services/Nmcli.qml` (1,865). Nothing is broken, so do it only when you are
working there anyway. `install.sh` replaces itself during updates, so splitting it
needs care.

**C2. Leftovers.** `task-7-report.md`, `task-8-report.md` and
`.superpowers/sdd/2026-11-20-widget-surfaces/progress.md` are work notes tracked in
git. Unmerged branches to review before deleting: `colourselect-rework`,
`feat/bar-container-slice`, `fix/anchor-consistent-numbers-ui`,
`origin/feature/hover-fixes`.

**C3. License.** `shell/LICENSE` exists, but the top of the repo has none, so
GitHub does not show one. Add one that fits the upstream projects used here.

## Decided against

- **Limiting the visualiser to 30 frames.** Measured: it already redraws only
  about 20 times a second, so a fixed 30 would add work.
- **Pausing the visualiser behind windows.** Auto-hide already covers it.
- **Copying upstream's formatting-only commits.** They cause conflicts for no gain.
