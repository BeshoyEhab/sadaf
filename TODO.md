# TODO

Open tasks. The IDs are explained in [`docs/ROADMAP.md`](docs/ROADMAP.md).
The most important tasks come first.
Tick a box when the change is merged, and add new ideas to both files.
The previous list is in [`docs/archive/TODO-2026-06.md`](docs/archive/TODO-2026-06.md).

## Now: ready for others, in six phases ([plan](docs/superpowers/plans/2026-12-30-ready-for-others.md))

### 1. What is built works, then 2.3.0
- [ ] **R7** Try the first six points of the plan by hand, then release 2.3.0
- [ ] **U1** Next upstream sync plan, **due by 2027-01-13**

### 2. People can see it
- [ ] **D3** README anew: the message first, pictures made by a script, a short video
- [ ] **R8** GitHub page: description, topics, published releases

### 3. Easy to try, easy to leave (2.4.0)
- [ ] **R5** `./install.sh --uninstall`
- [ ] **H2** Looks: ask in the welcome window (seven ready-made ones and your own are in Settings)

### 4. One style everywhere (2.5.0)
- [ ] **F18** Our own window for choosing what to share (screen, window or area), with pictures

### 5. Simple on the first day
- [ ] **D14** One role each for popouts, panels and Settings
- [ ] **D13** Five things to know, and a launcher that finds every action
- [ ] **B2** Right-click menu on every part of the bar
- [ ] **A5** Buttons at least 24 pixels large

### 6. Arabic (3.0.0)
- [ ] **F7** Translations, Arabic first, with right-to-left layout

## Next: what you use every day
- [ ] **D12** Widget windows, in small steps: details on hover also in panels at the edges; size; look
- [ ] **T1** Dark or light: quick toggle and by time of day
- [ ] **E1** Settings: put a single setting back to its default
- [ ] **D11** Panels and cards that go anywhere and share hover areas ([plan](docs/superpowers/plans/2026-12-30-movable-panels.md), steps 1 and 2 done, look at them before step 3; includes C8)
- [ ] **V5** Later: draw on a copied picture, choose several clipboard entries, send an app's sound to other speakers

## Then: useful, not urgent
- [ ] **W3** Wi-Fi: mark a network as limited data; airplane mode
- [ ] **W1** Wi-Fi: hotspot, and share a network with a QR code
- [ ] **N1** Answer a message from its notification
- [ ] **F4** State and restart button for sound, Bluetooth and network
- [ ] **A1** Less motion
- [ ] **K1** Change keyboard shortcuts in Settings
- [ ] **P4** `tests/perf.sh` to catch slowdowns
- [ ] **F10** Translate text from the screen
- [ ] **F2** Region picker with drawing tools

## Later: bigger or for fewer people
- [ ] **F14** Calendar events in the dashboard
- [ ] **F12** Task manager in the dashboard
- [ ] **F16** Dim windows that are suddenly bright
- [ ] **P2** Video thumbnails without starting a player
- [ ] **U4** Smaller features
  - [ ] Setting to turn the lock off completely
  - [ ] Rounded screen corners
  - [ ] Settings page for the volume/brightness popup
  - [ ] Better file picker
  - [ ] Video profile pictures
- [ ] **U2** Plan upstream's notification module; colours are in C++ already
- [ ] **F17** Phone link

## Upkeep, when working nearby
- [ ] **S5** Warnings when a settings page closes ("Binding loop")
- [ ] **S3** Fix `shellcheck` warnings and make them blocking
- [ ] **C2** Remove leftover notes and old branches
- [ ] **C5** One meaning per component name, one list of settings pages
- [ ] **C1** Split `install.sh` and `Nmcli.qml`
- [ ] **C7** Shared click areas instead of 38 separate ones
- [ ] **C4** Smaller download
- [ ] **F6** Per-plugin settings

## Try by hand
Built, but never confirmed on a real desktop:
- [x] Clipboard: opens at the mouse, pastes into Brave, kitty and Discord, keeps its size
- [x] Sound popout with real apps; "Mute notification sounds" with do not disturb
- [ ] Sound popout while EasyEffects runs
- [x] Focus timer options in the card and the popout
- [ ] Settings → Looks: try each, keep your own under a name, choose it again, Undo
- [ ] Shutdown countdown: Escape, a click elsewhere and the lid; best with a long time set
- [ ] Desktop clock with "Smooth hands"
- [ ] Settings → Screen layout: drag panels and the taskbar, Apply; tray menus with the taskbar at the bottom
- [ ] Widget window: click and hover at the screen edge; one below the windows; tray icons in it
- [ ] Welcome window: large enough, floats in the middle
- [x] A real call with screen sharing: the icon in the bar shows it
- [ ] Save, load and undo in Settings → Backup & sharing
- [x] After `Ctrl+Super+R` on the lock screen the password field comes back
- [ ] **A4** The page of a connected Bluetooth device
- [ ] Taskbar: move it to another edge; space for windows on every edge, also fullscreen and after a screen was off
- [ ] Open apps in the taskbar: add, pin, go through windows, middle click
- [ ] Launcher calculator: `2+3*4`, `100/3`, `2^8`
- [ ] Launcher search: "D" and "Di" put Discord above Ferdium; typos still match
- [ ] Discord screen sharing
- [ ] **S8** Overview: a window that grew while its workspace was hidden is still drawn at its old size until you go there
- [ ] Right-click a workspace in the bar: the overview opens; hover shows thumbnails
- [ ] Bar hide animation speed feels right
- [ ] Dolphin stays dark after logging in again
- [ ] Touchpad scrolling in the sidebar, dashboard and launcher
- [ ] Wayscriber: `SUPER+SHIFT+D` and `SUPER+SHIFT+G`
- [ ] Random wallpaper key: `Ctrl+Super+Alt+T`
- [ ] Muting the microphone shows no popup; changing the volume does
- [ ] Top-right corner opens notifications
- [ ] `Ctrl+Alt+Delete` opens the session menu
- [ ] Tab and Enter in the display switcher and the shortcut list
- [ ] Settings → Displays → Arrange screens, and Settings → Keyboard shortcuts

## Done recently
- [x] **V1** Volume of each app in the sound popout, like pavucontrol: apps only, level bars, mute
- [x] **V2** Clipboard history of our own instead of CopyQ, opening at the mouse: one click pastes and closes, 200 entries, pictures, pins, search
- [x] **V3** Emoji picker of our own instead of Emote, the other tab of the clipboard window: recent ones, groups, skin tone, Shift+click for several
- [x] **V4** Options of the focus timer folded out in its card and popout
- [x] **V6** Do not disturb mutes the sounds of apps that send notifications, if wanted
- [x] **P8** Processor use: 0-1% in silence; the visualiser rests when nobody can hear anything
- [x] **D1** Bluetooth: messages and trying again when something fails
- [x] **H1** Welcome on the first start
- [x] **F5** Save, restore and share settings and looks
- [x] **I1** Show when an app uses the microphone, camera or screen
- [x] **C3** License file at the top of the repo
- [x] New "Arrange widgets" ([plan](docs/superpowers/plans/2026-12-30-widget-editor.md)); try it on the real desktop
- [x] **B3** Taskbar at the top or bottom with all widgets
- [x] The `sadaf` command in C++, about four times as fast ([plan](docs/superpowers/plans/2026-12-30-sadaf-cpp.md))
- [x] **U5** Our own `sadaf` command instead of `caelestia-cli`
- [x] **U1** Upstream fixes up to 2026-12-30
- [x] **B1** Open and pinned apps in the bar
- [x] **D2** Moving the taskbar to another edge without a restart
- [x] **P7** Screen edges reserved without drawn windows: about 50 MB less
- [x] **P5** Where the remaining memory goes: measured part by part
- [x] **S6** The stop when a screen is switched while locked: only on Sway, which only the test uses
- [x] Utilities panel: cards stand still while it opens, also after changing their order
- [x] **D5** Names for screen readers, checked through the real accessibility bus
- [x] **D2** Settings: four headings, 21 short pages, "More options" ([design](docs/superpowers/specs/2026-12-30-settings-layout-design.md))
- [x] **S4** Old crash reports: tried each; two fixed here, two not ours
- [x] **U4** Lock again after a shell crash
- [x] **A2** Text size and high contrast
- [x] **A4** Light mode, two screens and the lock screen, now also tested on GitHub
- [x] **D10** Movable cards: quick toggles, utilities panel, dashboard ([plan](docs/superpowers/plans/2026-12-28-movable-cards.md))
- [x] **P6** Less work when idle: visualiser and microphone
- [x] Arrange mode: settings of a widget by clicking it; Settings comes back afterwards
- [x] **A3** Reorder lists with the keyboard
- [x] **D9** Small faults in the arrange mode, displays, session, recorder and shortcut windows
- [x] **D8** Names under the quick toggles
- [x] **D7** Bar popouts: same headings, plainer words, "Open settings" wherever there is a page
- [x] **D6** Dashboard: names on the usage rings, uptime that fits, "No media" once
- [x] Settings sorted anew, with plainer words
- [x] Name and logo: Sadaf
- [x] Settings: search finds every row, keyboard control, readable greys, visible text boxes
- [x] Session menu: names on the buttons, second press to confirm
- [x] Utilities panel: two cards instead of four
- [x] Notifications: new cards, history loaded when needed
- [x] **D4** Hints on buttons that only show an icon
- [x] **S2** Start the whole shell as a test
- [x] **F11** Files and open windows in the launcher
- [x] **P3** Visualiser: stop in a silent room
- [x] **F13** Focus timer
- [x] **R6** Automatic undo when the shell does not start after an update
- [x] **F8** Battery charge limit
- [x] **F9** Night light
- [x] **R2, R3, R4** Updates page: what is new, live progress, undo, check for problems
- [x] Updating from Settings no longer stops when the shell reloads
- [x] **F1** Plugins page: start/stop, start at login, install
- [x] **P1** Video wallpapers pause when covered, locked or in eco mode
- [x] Wi-Fi: asks for the password, and shows which network you chose
- [x] **R1** Version tags, `CHANGELOG.md` and `release.sh`
- [x] **S1** GitHub builds the C++ plugin and lints the QML
- [x] Bugs the lint found: Wi-Fi password window in the bar, presentation-mode shortcut,
      two launcher switches that did nothing, a missing `qt6-multimedia` package
- [x] `./install.sh --doctor`: finds common problems and says how to fix them
- [x] `./install.sh --rollback`: undoes the last update
- [x] Updates keep the files you edited
- [x] One password prompt per update, and time limits on the update check
- [x] Visualiser drawn by the GPU; the clock no longer doubles every redraw
- [x] The shell gives unused memory back
