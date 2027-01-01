# Roadmap: everything that can still be made

Written 2026-12-28 from the code as it was that day. This file explains each
idea; [`TODO.md`](../TODO.md) is the short checklist. Both use the same IDs.

- **Value**: how much you would notice it. **Size**: S (one file or so),
  M (several files), L (needs its own plan in `docs/superpowers/plans/`).
- "Unconfirmed" means it was reported or suspected, but nobody has reproduced it.

The table is in the order to work in, the most important first; `TODO.md` has the same order.
U1 has a date: 2027-01-13. R7 to F7 are planned in detail in
[`2026-12-30-ready-for-others.md`](superpowers/plans/2026-12-30-ready-for-others.md).

## Overview

| ID | What | Value | Size |
|---|---|---|---|
| **R7** | Hand checks, then release 2.3.0 | High | S |
| **U1** | Keep up with upstream every 14 days | High | S each time |
| **D3** | README anew, with pictures and a video | High for visitors | M |
| **R8** | GitHub page: description, topics, releases | High for visitors | S |
| **R5** | Uninstall command | High for visitors | M |
| **H2** | Looks to choose from on the first start (they are in Settings already, with your own) | High for visitors | M |
| ~~**V3**~~ done | Emoji picker of our own | High | M |
| **F18** | Our own window for choosing what to share | High | M |
| **D14** | One role each for popouts, panels and Settings | High | M |
| **D13** | Five things to know; the launcher finds every action | High | M |
| **B2** | Right-click menu on every part of the bar | Medium | M |
| **A5** | Buttons at least 24 pixels large | Medium | S |
| **F7** | Translations, Arabic first | High | L |
| **D12** | Better widget windows, in small steps | High | S each |
| **T1** | Dark or light: quick toggle and by time of day | Medium | S |
| **E1** | Settings: put a single setting back to its default | Medium | M |
| **D11** | Panels and cards that go anywhere, with shared hover areas | High | L |
| **V5** | Drawing on a copied picture, several entries at once; an app's sound to other speakers | Low | S |
| **W3** | Wi-Fi: mark a network as limited data; airplane mode | Medium | S |
| **W1** | Wi-Fi: hotspot, and share a network with a QR code | Medium | M |
| **N1** | Answer a message from its notification | Medium | M |
| **F4** | State and restart button for system services | Medium | M |
| **A1** | Less motion | Medium | S |
| **K1** | Change keyboard shortcuts in Settings | Medium | L |
| **P4** | Performance check that catches slowdowns | Medium | M |
| **F10** | Translate text from the screen | High | M |
| **F2** | New region picker with drawing tools | High | L |
| **F14** | Calendar events in the dashboard | Medium | M |
| **F12** | Task manager in the dashboard | Medium | M |
| **F16** | Dim windows that are suddenly bright | Medium | M |
| **P2** | Video thumbnails without starting a player | Medium | M |
| **U4** | Smaller upstream features | Medium | S to M each |
| **U2** | Upstream's notification module | Medium | M |
| **F17** | Phone link | Medium | L |
| **S5** | Warnings when a settings page closes | Low | S |
| **S3** | Make shell-script warnings fail the tests | Low | S |
| **C2** | Remove leftovers from the repo | Low | S |
| **C5** | One meaning per component name, one list of settings pages | Low | M |
| **C1** | Split the two biggest files | Low | L |
| **C7** | Shared click areas | Low | M |
| **C4** | Smaller download | Low | S |
| **F6** | Per-plugin settings | Low | L |
| **A4** | Look at the page of a connected Bluetooth device | Low | S |

## Updates and releases

**R7. Release 2.3.0.** More than 55 commits since 2.2.0, and many were only tried on the test screen. First the hand checks in
`TODO.md`, then `./release.sh`.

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

**S8. Overview: old drawing of a hidden window.** Hyprland marks every window on a hidden workspace as suspended
(`updateSuspendedStates`), and kitty then does not draw. When its neighbour leaves, it gets the new size but draws it only once
the workspace is shown. Tried in Hyprland 0.57.2 without success: `render_unfocused` by `set_prop`, and a group switched on and off.
Showing the workspace for a moment would work, but flickers and changes the active workspace. The clean fix is in Hyprland: do not
suspend a window that is being captured.

**S6. A screen switched while locked. Not ours.** Sway tells the lock window of a screen that is
switched off to be 0x0. Quickshell agrees, still sends a frame of the old size, and Sway ends the
connection. Read in the source of Hyprland 0.57.2: it checks neither the size nor for a second lock
window, so this cannot end the shell there. The test uses Sway and lets these two errors through.

**S4. Old crash reports. Done.** From upstream's tracker:
- Disabling a monitor (#1584): no crash here, but parts of the shell read the screen that was gone.
  Fixed; `shell_start_test.sh` switches a screen off and on, also while locked.
- Closing a window with several monitors (#471): a Quickshell bug, fixed there in `e9bad676`
  (November 2025). The code that crashed then does not crash now.
- Weather behind a VPN (#1069): the location service refuses such addresses. A second one is asked
  now, and failed requests are repeated.
- Media bar with YouTube (#1594): Firefox only. By reading the code, not tried with Firefox: Quickshell
  learns a new position from the player's `Seeked` signal, so it cannot be fixed in the shell.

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

**P5. Remaining memory. Measured on 2026-12-30.** The live shell held about 340 MB (with what was
swapped out) and 250 MB of graphics memory, which comes out of the normal RAM on integrated
graphics. Copies with one part removed, on an invisible 1920x1200 screen with the real graphics
card, medians of 3 to 6 runs, of 350 MB own and 197 MB graphics memory:

| Removed | Own | Graphics |
|---|---|---|
| Bar, panels and border, with their edge windows | -160 MB | -127 MB |
| Only the four edge windows (`Exclusions.qml`) | -63 MB | about 0 |
| Wallpaper and desktop | -76 MB | -42 MB |
| Shadow and layer of the border | about 0 | up to -36 MB, unsure |
| Displays, shortcuts and region picker | 0 | 0 |

An empty Quickshell needs about 61 MB. The same copy differs by up to 45 MB between runs, so
measure at least three times.

**P7. Screen edges. Done on 2026-12-30.** `EdgeZone` in the plugin makes the four layer surfaces
itself, with one transparent pixel each. Own memory went from 285 to 236 MB (medians of 6 runs), and
the left edge is now kept free too when the bar is elsewhere. Still to look at on Hyprland: the bar
on every edge, fullscreen, a screen switched off and on.

**P8. Work while nothing plays. Done on 2026-12-30.** The 17% on the real desktop were the visualiser moving with a call. Measured with the
real graphics card on an invisible 1920x1200 screen, with a private PipeWire: 0-1% of a core in silence and in a quiet room with the microphone on,
5% with music or speech. Sound from the speakers that nobody can hear also cost 6%; `NoiseGate` now holds it back too. Memory
of such a copy is 305 to 385 MB from the start, so 356 MB on the real desktop is not a leak. The measuring script belongs in P4.

## Following upstream

**U1. Regular syncs.** The rule is at most 14 days between plans. The last one is
2026-12-30, so **the next is due by 2027-01-13**. `shell/upstream` is still based
on `d88fc0a1` and cannot move until U2 is planned.

**U2. Upstream's notification module.** Colours (`d7da41fd`, `a16c9a39`, `2db5a09b`, `23152036`) are done in
our own way: the `sadaf` command is C++ and has all the dynamic scheme types.
Notifications: `db5a1e57`, `5c96659b`, `bad3e455`, `7490f463`:
popups per monitor and custom actions. Unlocks the smaller fixes `8c92a8cf`
(clicking a notification), `6dfba122` (long text) and `6243d2dd` (image changes).

**U4. Smaller features**, each usable alone:
- `e357dfb2`: a setting that turns the lock off completely.
- `df1bf2a5`: rounded screen corners.
- `08a82412`: a Settings page for the volume/brightness popup.
- `039ff5c8`: better file picker.
- `36cc254b`: video profile pictures.

## New features

**F2. Region picker with drawing tools.** Upstream `de243690`, `94e2e4b4`,
`5eed782b`: select an area, draw on it, save or copy. Could replace part of the
current grim/slurp/swappy set.

**F3. Hover-to-open for every panel. Done** with D11, step 1: all six have a place, a hover area and
a switch for it in Settings.

**F4. System services.** Show the state of sound, Bluetooth, network and the idle
service, with a restart button for each.

**F5. Save, restore and share. Done.** Settings → Backup & sharing, or `sadaf settings save|show|load|undo`. A backup has
`shell.json`, `cli.json`, the settings per screen, the clock position and the `custom/` files. A look has only the settings
on the list in `look.cpp`. *end4-pC* has a gallery of looks; that could be the next step.

**F6. Per-plugin settings.** For example EasyEffects presets or the OCR language.

**F7. Translations.** About 1,190 texts are already marked for translation, but
there are no translation files or loading code. Arabic would also need a
right-to-left check of every panel.

**F18. Choosing what to share.** Today it is Hyprland's plain `hyprland-share-picker`. Its portal can start another
program instead (`custom_picker_binary`; check its documentation for what that has to answer). Ours would show screens and
windows with pictures, and an area. When the shell does not answer, the old one must open, or nobody can share.

**V1. Volume of each app.** As pavucontrol is set up here: applications only, no monitors, with level bars. Rules in
`AppStreams.js`, lines in `VolumeLine.qml`. Later: send one app to other speakers.

**V2. Clipboard history.** As CopyQ is set up here: opens at the mouse and closes on a click elsewhere, one click pastes, 200 entries, pictures,
pinned entries, search without regard to case (numbers too), Delete removes, F7 shows all of an entry and F2 changes it (Ctrl+Enter saves), no tabs or toolbar, no notifications, and it
stays out of screen recordings. Entries that a password manager marks as secret must not be kept. `cliphist` stores them. SUPER+V is bound in the user's `custom/keybinds.lua`, which updates never touch.

**V3. Emoji picker.** Emote is used with its own defaults: recent emojis first (60), groups, search over names and keywords, one skin tone,
a click pastes and closes, Shift+click collects several. Reuse the clipboard's window, place and `clipboard.sh paste`.
Take over the recent ones from `~/.local/share/Emote/user_data`. `cli/data/emojis.txt` has the names, but no groups.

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

**F16. Dim bright windows.** Soften a window that suddenly turns the screen white at
night. Needs a way to measure brightness without reading the screen all the time.
*end-4* calls it anti-flashbang.

**F17. Phone link.** Phone notifications, battery and file sharing through KDE Connect.
Large: pairing, permissions and a page of its own.

### Ideas from the review of 2026-12-29

From other desktops' release notes and design guides; missing here when checked in the code.

**B1. Open and pinned apps in the bar. Done.** The widget "Open apps" in the arrange mode
(`OpenApps.qml`, `AppGroups.js`). Not made: dragging icons in the bar; the order is set in Settings.

**B2. Right-click menus in the bar.** Only tray icons and workspaces answer a right click.
A small menu ("Settings for this", "Hide") on each part. *Noctalia* has this.

**W1. Share Wi-Fi.** A QR code on the page of a saved network. The password must only be read
when the button is pressed. *GNOME* and *KDE* have this.
The hotspot: `nmcli device wifi hotspot`, with name, password and the same code. Show it
only when the Wi-Fi card can do it, and say that Wi-Fi itself may disconnect.

**W3. Limited data and airplane mode.** NetworkManager's "metered" switch per network, and one
quick toggle for all radios.

**H1. Welcome. Done.** `modules/welcome`: main shortcuts, taskbar edge, wallpaper and Wi-Fi after the first
start, and again from Settings → About & advanced.

**I1. In use. Done.** `services/InUse.qml`: icons in the bar while an app uses the microphone, camera or
screen, with its name in the popout. A program that copies the screen without PipeWire is not seen.

**T1. Dark or light.** `Colours.setMode` exists; add a quick toggle and a schedule that shares
`NightLight.js`. *KDE Plasma 6.7* added the toggle.

**N1. Answer in the notification.** For apps that offer it (inline reply).

**K1. Change shortcuts.** The list is read-only today. Write to the user's `custom/` file only,
and warn when a key is taken.

**E1. Default for one setting.** A small button on rows that were changed. Undoing a mistake now
means remembering the old value.

## Design

**D1. Retry, loading and empty states. Done.** Bluetooth tells what failed and offers to try again
(`BluetoothAttempt.qml`); the other pages had this already.

**D11. Movable panels.** Any card in any panel, any panel at any place along the edge, several behind
one hover area. Includes F3 and C8. Planned in six steps, the first two are done (panels move, with settings for all, F3):
`docs/superpowers/plans/2026-12-30-movable-panels.md`.

**D12. Widget windows.** Done: moving, above or below, clicks at the edges, details on hover. Missing: the same hover
(`HostHover.qml`) in `PanelSurface` and `FrameSlot`, a size, a look (background, transparency), and a way to change one without
"Arrange widgets".

**D2. Settings.** The layout is done, see `docs/superpowers/specs/2026-12-30-settings-layout-design.md`.
The taskbar's edge changes without a restart: `Drawers.qml` makes the window again.

**D6. Dashboard. Done.** The rings have names and numbers (`dash/Resources.qml`), and the
uptime uses short units (`SysInfo.uptimeShort`).

**D7. Bar popouts. Done.** `PopoutHeader.qml` and `PopoutSettings.qml` are shared by all. The
keyboard layout and lock keys have no link, because Settings has no page for them.

**D8. Quick toggles. Done.** The names are in `names` in `utilities/cards/Toggles.qml`.

**D9. Small faults** seen in the review of 2026-12-28. **Done.**

**D3. Screenshots.** The README has no pictures. For a desktop project that is the
first thing a visitor looks for.

**D4. Hints on icon buttons. Done.** `IconButton` has a `tooltip` text;
`tests/qml_icon_hints_test.sh` fails when a new one has none.

**D5. Screen readers. Done.** Clickable parts, switches, sliders and fields have names, and
plain text is read. The whole-shell test reads them the way a screen reader does. Not done:
moving through the panels with the Tab key, announcing new notifications, and a try with Orca.

**A1. Less motion.** One switch that shortens or removes animations. Eco mode already does
it through `appearance.anim.durations.scale`; the two must not undo each other.

**A2. Text size and high contrast. Done.** Settings → Text & contrast. Fixed sizes grow through
`utils/TextSize.qml`.

**A3. Reordering. Done.** Alt+Up and Alt+Down, in `nexus/common/ListEditor.qml`.

**A5. Size of buttons.** WCAG 2.2 asks for at least 24 by 24 pixels. Measure the small ones
(tray, status icons, the arrows of number fields) with a test.

**A4. Unchecked looks.** Light mode, two screens and the lock screen are checked, and CI starts
the shell that way. Only the page of a connected Bluetooth device was not looked at: the test
has no Bluetooth.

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

**C3. License. Done.** `LICENSE` at the top is GPL-3.0, like Caelestia and end-4's
dots; the README lists the parts that keep their own license.

**C4. Smaller download.** `shell/upstream` is 14 MB and the default wallpaper 5.4 MB.
The upstream copy is needed for syncing, but could live on its own branch.

**C5. Names and page list.** 12 file names exist in more than one folder, so the import decides which
one a page gets. That already caused a bug (`Network` in the bar popout). Rename the
custom ones; leave upstream's alone to keep syncing easy.
`PageRegistry.qml` (names) and `PageCompRegistry.qml`
(contents) must have the same order; the search test compares them. One list would be
simpler, but it must not load the pages before Settings opens.

**C7. Shared click areas.** 38 files use a plain `MouseArea` for clicks. `StateLayer` gives
the same hover, press and keyboard behaviour everywhere.

**C8. Cards in one way.** With D10 finished, the panels have an order and switches but each draws
its cards by its own code. One small list per panel (id, name, component) would make a new card one
entry, as `WidgetRegistry` does for the bar.

## Decided against

- **Limiting the visualiser to 30 frames.** Measured: it already redraws only
  about 20 times a second, so a fixed 30 would add work.
- **Pausing the visualiser behind windows.** Auto-hide already covers it.
- **Copying upstream's formatting-only commits.** They cause conflicts for no gain.
