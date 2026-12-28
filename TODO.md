# TODO

Open tasks. The IDs are explained in [`docs/ROADMAP.md`](docs/ROADMAP.md).
Tick a box when the change is merged, and add new ideas to both files.
The previous list is in [`docs/archive/TODO-2026-06.md`](docs/archive/TODO-2026-06.md).

## Do next
- [ ] **U1** Next upstream sync plan, **due by 2027-01-11**

## Updates and releases
- [ ] **R5** `./install.sh --uninstall`

## Stability
- [ ] **S2** Start the whole shell in a hidden window as a test
- [ ] **S3** Fix `shellcheck` warnings and make them blocking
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
- [ ] **F4** Services page
- [ ] **F5** Settings backup and restore
- [ ] **F6** Per-plugin settings
- [ ] **F7** Translations
- [ ] **F10** Translate text from the screen
- [ ] **F12** Task manager in the dashboard
- [ ] **F14** Calendar events in the dashboard
- [ ] **F15** Looks you can save and share (with F5)
- [ ] **F16** Dim windows that are suddenly bright
- [ ] **F17** Phone link

## Polish and upkeep
- [ ] **D1** Bluetooth: retry when scanning fails; loading and empty states elsewhere
- [ ] **D2** Matching spacing in `WallpaperAndStyle.qml` and `NetworkPage.qml`
- [ ] **D3** Screenshots in the README
- [ ] **D4** Hints on buttons that only show an icon
- [ ] **D5** Names for screen readers
- [ ] **C1** Split `install.sh` and `Nmcli.qml`
- [ ] **C2** Remove leftover notes and old branches
- [ ] **C3** License file at the top of the repo
- [ ] **C4** Smaller download
- [ ] **C5** One meaning per component name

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

## Done recently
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
