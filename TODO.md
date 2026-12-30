# TODO

Open tasks. The IDs are explained in [`docs/ROADMAP.md`](docs/ROADMAP.md).
The most important tasks come first.
Tick a box when the change is merged, and add new ideas to both files.
The previous list is in [`docs/archive/TODO-2026-06.md`](docs/archive/TODO-2026-06.md).

## 1. First
- [ ] **A4** Look at the page of a connected Bluetooth device (the rest is done)
- [ ] **U1** Next upstream sync plan, **due by 2027-01-11**
- [ ] **D5** Names for screen readers (written in `fix/stability-batch`, not merged)

## 2. Next: what you notice most
- [ ] **P5** Find where the remaining memory goes
- [ ] **B1** Open and pinned apps in the bar
- [ ] **I1** Show when an app uses the microphone, camera or screen
- [ ] **H1** Welcome on the first start
- [ ] **D2** Settings: the rest of the layout
  - [ ] Notifications page: plainer words, seconds instead of milliseconds
  - [ ] Network page: section headings; round corners on first and last rows (Sound, pairing)
  - [ ] Choice rows look like two buttons; the search field is pure black
  - [ ] Long descriptions are cut off and cannot be read in full
  - [ ] Status icons: the delete button sits next to the on/off switch
  - [ ] Moving the taskbar to another edge needs a restart
- [ ] **D1** Bluetooth: retry when scanning fails; loading and empty states elsewhere
- [ ] **D3** Screenshots in the README
- [ ] **C3** License file at the top of the repo
- [ ] **F2** Region picker with drawing tools
- [ ] **F10** Translate text from the screen

## 3. Then: useful, mostly small
- [ ] **W1** Wi-Fi: hotspot, and share a network with a QR code
- [ ] **W3** Wi-Fi: mark a network as limited data; airplane mode
- [ ] **T1** Dark or light: quick toggle and by time of day
- [ ] **A1** Less motion
- [ ] **A5** Buttons at least 24 pixels large
- [ ] **F5** Save, restore and share settings and looks
- [ ] **E1** Settings: put a single setting back to its default
- [ ] **B2** Right-click menu on every part of the bar
- [ ] **N1** Answer a message from its notification
- [ ] **F3** Hover-to-open for utilities, volume popup and session menu
- [ ] **F4** State and restart button for sound, Bluetooth and network
- [ ] **S4** Old crash reports: try each, then fix or close
  - [ ] Disabling a monitor (#1584)
  - [ ] Killing a window with several monitors (#471)
  - [ ] Weather behind a VPN (#1069)
  - [ ] Media bar with YouTube (#1594)
- [ ] **P4** `tests/perf.sh` to catch slowdowns
- [ ] **C8** One way to add a card to a panel

## 4. Later: bigger or less urgent
- [ ] **K1** Change keyboard shortcuts in Settings
- [ ] **F12** Task manager in the dashboard
- [ ] **F14** Calendar events in the dashboard
- [ ] **F16** Dim windows that are suddenly bright
- [ ] **P2** Video thumbnails without starting a player
- [ ] **R5** `./install.sh --uninstall`
- [ ] **U4** Smaller features
  - [ ] Setting to turn the lock off completely
  - [ ] Rounded screen corners
  - [ ] Settings page for the volume/brightness popup
  - [ ] Better file picker
  - [ ] Video profile pictures
- [ ] **U2** Plan the C++ colour scheme and notification modules
- [ ] **F7** Translations
- [ ] **F17** Phone link

## 5. Upkeep, when working nearby
- [ ] **S3** Fix `shellcheck` warnings and make them blocking
- [ ] **S5** Warnings when a settings page closes ("Binding loop")
- [ ] **C2** Remove leftover notes and old branches
- [ ] **C1** Split `install.sh` and `Nmcli.qml`
- [ ] **C5** One meaning per component name, one list of settings pages
- [ ] **C7** Shared click areas instead of 38 separate ones
- [ ] **C4** Smaller download
- [ ] **F6** Per-plugin settings

## Try by hand
Built, but never confirmed on a real desktop:
- [ ] Launcher calculator: `2+3*4`, `100/3`, `2^8`
- [ ] Launcher search: "D" and "Di" put Discord above Ferdium; typos still match
- [ ] Discord screen sharing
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
- [ ] Settings → Displays → Arrange screens, and Panels → Keyboard shortcuts

## Done recently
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
