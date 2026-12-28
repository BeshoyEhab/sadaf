# Roadmap: everything that can still be made

Written 2026-12-28 from the code as it was that day. This file explains each
idea; [`TODO.md`](../TODO.md) is the short checklist. Both use the same IDs.

- **Value**: how much you would notice it. **Size**: S (one file or so),
  M (several files), L (needs its own plan in `docs/superpowers/plans/`).
- "Unconfirmed" means it was reported or suspected, but nobody has reproduced it.

**Suggested order:** D6 to D9 (small things you see every day), D10, D5 and A1 to A4.
U1 has a date: 2027-01-11.

## Overview

| ID | What | Value | Size |
|---|---|---|---|
| **R5** | Uninstall command | Medium | M |
| **S3** | Make shell-script warnings fail the tests | Low | S |
| **S4** | Confirm or close the old crash reports | Medium | M |
| **S5** | Warnings when a settings page closes | Low | S |
| **P2** | Video thumbnails without starting a player | Medium | M |
| **P4** | Performance check that catches slowdowns | Medium | M |
| **P5** | Find where the remaining memory goes | Medium | M |
| **U1** | Keep up with upstream every 14 days | High | S each time |
| **U2** | C++ colour scheme module | Medium | L |
| **U3** | C++ notification models | Medium | L |
| **U4** | Smaller upstream features | Medium | S to M each |
| **F2** | New region picker with drawing tools | High | L |
| **F3** | Hover-to-open for every panel | Medium | M |
| **F4** | State and restart button for system services | Medium | M |
| **F5** | Settings backup and restore | Medium | S |
| **F6** | Per-plugin settings | Low | L |
| **F7** | Translations | Medium | L |
| **F10** | Translate text from the screen | High | M |
| **F12** | Task manager in the dashboard | Medium | M |
| **F14** | Calendar events in the dashboard | Medium | M |
| **F15** | Looks you can save and share | Medium | M |
| **F16** | Dim windows that are suddenly bright | Medium | M |
| **F17** | Phone link | Medium | L |
| **D1** | Settings pages: retry buttons, loading and empty states | Medium | S |
| **D2** | Settings: the rest of the layout | Medium | M |
| **D6** | Dashboard: repeated, cut-off and unnamed parts | High | S |
| **D7** | Bar popouts: same headings and a settings link | Medium | S |
| **D8** | Names under the quick toggles | High | S |
| **D9** | Small layout faults in the other windows | Medium | S |
| **D10** | Movable cards in the dashboard and utilities | High | L |
| **D3** | Screenshots in the README | High for visitors | S |
| **D5** | Names for screen readers | Medium | M |
| **A1** | Less motion | Medium | S |
| **A2** | Text size and high contrast | High | M |
| **A3** | Reorder lists with the keyboard | Low | S |
| **A4** | Check light mode, two screens and the lock screen | High | M |
| **C1** | Split the two biggest files | Low | L |
| **C2** | Remove leftovers from the repo | Low | S |
| **C3** | License file at the top of the repo | Medium | S |
| **C4** | Smaller download | Low | S |
| **C5** | One meaning per component name | Low | M |
| **C6** | One list of settings pages | Low | M |
| **C7** | Shared click areas | Low | M |

## Updates and releases

**R5. Uninstall.** The manifests already list every installed file, so an
uninstaller can remove exactly those, keep files you edited, and put back backups.

## Stability

**S2. Start the whole shell as a test. Done.** `tests/shell_start_test.sh` opens every
panel, popout, dashboard tab and settings page on an invisible screen, on GitHub too.
Not covered: real Wi-Fi, Bluetooth, sound and battery, and what Hyprland itself does.

**S3. Shell-script warnings.** `shellcheck` runs, but its warnings are ignored
(`|| echo "non-blocking"`). Clean them up, then make it blocking.

**S5. Warnings on closing a page.** Going back from a settings page logs about 30 "Binding
loop" lines. It did so before the settings were sorted anew. Nothing looks wrong on screen.

**S4. Old crash reports (unconfirmed here).** From upstream's tracker, noted in
June: disabling a monitor (#1584), killing a window with several monitors (#471),
the weather breaking behind a VPN (#1069), YouTube in the media bar (#1594).
Try each one; fix it or close it.

## Lighter on CPU, memory and battery

Measured in isolated copies of the shell on 2026-12-28: with the visualiser off,
idle CPU is about 0%. With it on, about 5% of one core. The visualiser is
therefore nearly all of the idle cost, and other idle CPU work gains very little.

**P2. Video thumbnails without a player.** Upstream `c0451ad8`: the wallpaper
picker makes thumbnails without loading a video player for each one.

**P3. Visualiser in a silent room. Done.** With the microphone option on, the analyser
turned quiet noise up until the bars reached the top, so the screen was redrawn all day.
A noise gate (`noisegate.hpp`) now counts a quiet room as silence. Eco mode switches the
visualiser off completely.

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

**F2. Region picker with drawing tools.** Upstream `de243690`, `94e2e4b4`,
`5eed782b`: select an area, draw on it, save or copy. Could replace part of the
current grim/slurp/swappy set.

**F3. Hover-to-open for every panel.** Dashboard, launcher and sidebar can choose
their hover edge. The utilities panel, volume popup and session menu cannot.

**F4. System services.** Show the state of sound, Bluetooth, network and the idle
service, with a restart button for each.

**F5. Settings backup and restore.** Export `shell.json`, the bar layout, the clock
position and the `custom/` Hyprland files as one file, and import it elsewhere.

**F6. Per-plugin settings.** For example EasyEffects presets or the OCR language.

**F7. Translations.** About 1,190 texts are already marked for translation, but
there are no translation files or loading code. Arabic would also need a
right-to-left check of every panel.

### Ideas from other desktops

Collected 2026-12-28 from the projects' own descriptions; none of their code was
read or copied. Check the license before taking any.
Sources: [end-4](https://github.com/end-4/dots-hyprland),
[DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell),
[iNiR](https://github.com/snowarch/iNiR), [end4-pC](https://github.com/pctrade/end4-pC).

**R6. Automatic undo. Done.** `scripts/start_shell.sh` starts the shell everywhere
(login, `restart.sh`, `CTRL+SUPER+R`, Settings) and undoes an update that does not
start. *iNiR* does this too. Not covered: a shell that runs but looks wrong.

**F8. Battery charge limit. Done.** `scripts/battery_limit.sh` writes the level and a
small systemd service that sets it again at every start, because many laptops forget
it. A service from another program is left alone and ours runs after it.

**F9. Night light. Done.** `services/NightLight.qml` runs `hyprsunset` only while the
light is on. The schedule is in `NightLight.js`. *DankMaterialShell* has one too.
Possible later: fade in slowly instead of switching.

**F10. Translate from the screen.** Select an area, read the text, show it translated.
The text recognition shortcut (`SUPER+SHIFT+X`) already reads English and Arabic.
Decide first: a translation website (sends the text away) or a program on this
computer (private, larger download). *end-4* has screen translation.

**F11. Files and windows in the launcher. Done.** `launcher/services/Extras.qml`, rules in
`Found.js`. Files come from `fd` in the home folder, without hidden and git-ignored ones;
there is no index. *DankMaterialShell* does both too.

**F12. Task manager.** Search running programs, sort by CPU or memory, and close one.
Belongs next to the performance tab. Ask before force-closing. *DankMaterialShell*.

**F13. Focus timer. Done.** `services/FocusTimer.qml`, rules in `FocusTimer.js`. It only
switches off the "do not disturb" that it switched on itself. IPC target `focusTimer`
(`toggle`, `stop`, `skip`, `state`) for a key of your own. *iNiR* has a focus panel.

**F14. Calendar events.** Show appointments in the dashboard calendar. Reading local
calendar files (as `khal` does) avoids handling account passwords here.
*DankMaterialShell* has calendar sync.

**F15. Looks you can save and share.** Bar layout, colours and clock as one file, and
loading someone else's. Shares its file format with F5. Personal paths, keys and
commands must be removed on export, and an imported file must never be able to run a
command. *end4-pC* has a gallery of these.

**F16. Dim bright windows.** Soften a window that suddenly turns the screen white at
night. Needs a way to measure brightness without reading the screen all the time.
*end-4* calls it anti-flashbang.

**F17. Phone link.** Phone notifications, battery and file sharing through KDE Connect.
Large: pairing, permissions and a page of its own.

## Design

**D1. Retry, loading and empty states.** Network has a retry; Bluetooth has no
retry when scanning fails.

**D2. Settings, the rest.** The pages were sorted anew and most texts rewritten. Left:
the texts on the Notifications page, headings on the Network page, a few wrong corners
(set by hand with `first`/`last`; working them out in one place would end these mistakes),
calmer choice rows, long descriptions, and changing the taskbar's edge without a restart.

**D6. Dashboard.** Say "No media" once, show the whole uptime and desktop name, and name
the usage rings.

**D7. Bar popouts.** Give each the same heading style and an "Open settings" link that
leads to its own page (`PageRegistry` ids).

**D8. Quick toggles.** They are icons only. A short name below each says what it is
without waiting for the hint.

**D9. Small faults** seen in the review of 2026-12-28, listed in `TODO.md`.

**D10. Movable cards.** The bar's widgets can already be arranged with `SUPER+SHIFT+E`.
The same for the cards of the dashboard and utilities panel, and the order of the quick
toggles. Needs its own plan: one description per card (name, size, component), as
`WidgetRegistry.js` has for the bar.

**D3. Screenshots.** The README has no pictures. For a desktop project that is the
first thing a visitor looks for.

**D4. Hints on icon buttons. Done.** `IconButton` has a `tooltip` text;
`tests/qml_icon_hints_test.sh` fails when a new one has none.

**D5. Screen readers.** Icon buttons have a name and a role (their hint). Next: the other
shared buttons, switches, sliders and text fields, which covers most screens at once.

An unmerged branch, `fix/stability-batch` (`81545f63`), has this already. It is older than
the keyboard control and changes the same files, so it needs merging by hand.

**A1. Less motion.** One switch that shortens or removes animations. Eco mode already does
it through `appearance.anim.durations.scale`; the two must not undo each other.

**A2. Text size and high contrast.** A size setting for all texts, and stronger borders and
greys. Panels with fixed sizes need checking with large text.

**A3. Reordering.** Lists such as the status icons can only be reordered by dragging.

**A4. Unchecked looks.** The review used dark mode on one screen. Light mode, several
screens, the lock screen and the page of a connected Bluetooth device were not looked at.

## Code and repo upkeep

**C1. Split the biggest files.** `install.sh` (about 2,200 lines) and
`shell/services/Nmcli.qml` (1,865). Nothing is broken, so do it only when you are
working there anyway. `install.sh` replaces itself during updates, so splitting it
needs care.

**C2. Leftovers.** The unused pages, controls and second network service are gone and old
work notes are in `docs/archive`. Left: `AddVpnPage.qml` (needs upstream's newer VPN
service), `ShellState.qml`'s find helpers, and unmerged branches to review before
deleting: `colourselect-rework`, `feat/bar-container-slice`,
`fix/anchor-consistent-numbers-ui`, `origin/feature/hover-fixes`.

**C3. License.** `shell/LICENSE` exists, but the top of the repo has none, so
GitHub does not show one. Add one that fits the upstream projects used here.

**C4. Smaller download.** `shell/upstream` is 14 MB and the default wallpaper 5.4 MB.
The upstream copy is needed for syncing, but could live on its own branch.

**C5. Component names.** 12 file names exist in more than one folder, so the import decides which
one a page gets. That already caused a bug (`Network` in the bar popout). Rename the
custom ones; leave upstream's alone to keep syncing easy.

**C6. One list of settings pages.** `PageRegistry.qml` (names) and `PageCompRegistry.qml`
(contents) must have the same order; the search test compares them. One list would be
simpler, but it must not load the pages before Settings opens.

**C7. Shared click areas.** 38 files use a plain `MouseArea` for clicks. `StateLayer` gives
the same hover, press and keyboard behaviour everywhere.

## Decided against

- **Limiting the visualiser to 30 frames.** Measured: it already redraws only
  about 20 times a second, so a fixed 30 would add work.
- **Pausing the visualiser behind windows.** Auto-hide already covers it.
- **Copying upstream's formatting-only commits.** They cause conflicts for no gain.
