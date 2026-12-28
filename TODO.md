# TODO

Open tasks. The IDs are explained in [`docs/ROADMAP.md`](docs/ROADMAP.md).
Tick a box when the change is merged, and add new ideas to both files.
The previous list is in [`docs/archive/TODO-2026-06.md`](docs/archive/TODO-2026-06.md).

## Do next
- [ ] **U1** Next upstream sync plan, **due by 2027-01-11**

## Updates and releases
- [ ] **R5** `./install.sh --uninstall`

## Stability
- [ ] **S3** Fix `shellcheck` warnings and make them blocking
- [ ] **S5** Warnings when a settings page closes ("Binding loop")
- [ ] **S4** Old crash reports: try each, then fix or close
  - [ ] Disabling a monitor (#1584)
  - [ ] Killing a window with several monitors (#471)
  - [ ] Weather behind a VPN (#1069)
  - [ ] Media bar with YouTube (#1594)

## Lighter
- [ ] **P2** Video thumbnails without starting a player
- [ ] **P4** `tests/perf.sh` to catch slowdowns
- [ ] **P5** Find where the remaining memory goes

## Upstream
- [ ] **U2** Plan the C++ colour scheme module
- [ ] **U3** Plan the C++ notification models
- [ ] **U4** Smaller features
  - [ ] Lock again after a shell crash
  - [ ] Setting to turn the lock off completely
  - [ ] Rounded screen corners
  - [ ] Settings page for the volume/brightness popup
  - [ ] Better file picker
  - [ ] Video profile pictures

## Features
- [ ] **F2** Region picker with drawing tools
- [ ] **F3** Hover-to-open for utilities, volume popup and session menu
- [ ] **F4** State and restart button for sound, Bluetooth and network
- [ ] **F5** Settings backup and restore
- [ ] **F6** Per-plugin settings
- [ ] **F7** Translations
- [ ] **F10** Translate text from the screen
- [ ] **F12** Task manager in the dashboard
- [ ] **F14** Calendar events in the dashboard
- [ ] **F15** Looks you can save and share (with F5)
- [ ] **F16** Dim windows that are suddenly bright
- [ ] **F17** Phone link

## Design
- [ ] **D1** Bluetooth: retry when scanning fails; loading and empty states elsewhere
- [ ] **D2** Settings: the rest of the layout
  - [ ] Notifications page: plainer words, seconds instead of milliseconds
  - [ ] Network page: section headings; round corners on first and last rows (Sound, pairing)
  - [ ] Choice rows look like two buttons; the search field is pure black
  - [ ] Long descriptions are cut off and cannot be read in full
  - [ ] Status icons: the delete button sits next to the on/off switch
  - [ ] Moving the taskbar to another edge needs a restart
- [ ] **D6** Dashboard
  - [ ] "No media" is shown three times
  - [ ] Uptime and desktop name are cut off
  - [ ] The usage rings have no names
- [ ] **D7** Bar popouts
  - [ ] "Open settings" in all of them
  - [ ] The same style of headings, and one name for each thing ("Wireless" or "Wi-Fi")
- [ ] **D8** Names under the quick toggles
- [ ] **D9** Smaller windows
  - [ ] Arrange mode: widget and region names are cut
  - [ ] Displays: the bottom row covers the main-screen button
  - [ ] Session menu: the picture sits between the buttons
  - [ ] Screen recorder: the time stands still when clock seconds are off
  - [ ] Shortcut list: say something clearer than "Unlabeled"
- [ ] **D10** Move the cards in the dashboard and utilities, and choose the order of quick toggles
- [ ] **D3** Screenshots in the README

## Accessibility
- [ ] **D5** Names for screen readers (written in `fix/stability-batch`, not merged)
- [ ] **A1** Less motion
- [ ] **A2** Text size and high contrast
- [ ] **A3** Reorder lists with the keyboard
- [ ] **A4** Look at everything in light mode, on two screens, and on the lock screen

## Upkeep
- [ ] **C1** Split `install.sh` and `Nmcli.qml`
- [ ] **C2** Remove leftover notes and old branches
- [ ] **C3** License file at the top of the repo
- [ ] **C4** Smaller download
- [ ] **C5** One meaning per component name
- [ ] **C6** One list of settings pages instead of two
- [ ] **C7** Shared click areas instead of 38 separate ones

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
