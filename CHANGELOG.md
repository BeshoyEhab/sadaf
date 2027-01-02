# Changelog

What changed in each version, newest first. Versions are git tags (`v2.1.0`).
To go back to one:

```
git checkout v2.1.0 && ./install.sh --update    # git checkout master to return
```

The first number changes when an update needs something from you, the second for
new features, the third for fixes only. The numbers are this project's own; it
started from Caelestia Shell 2.0.3.

## [Unreleased]

The project has a new name, **Sadaf** (صدف), Arabic for seashell and mother-of-pearl. Folders and commands keep their old name,
so nothing needs to be set up again.

If Super+V still opens CopyQ, or Super+. still opens Emote, your own `~/.config/hypr/custom/keybinds.lua` says so. Remove its lines for
`SUPER + V` and `SUPER + Period` to get the new clipboard and emojis.

### Added
- **Size of the panels:** every panel has its own scale, and most a width and height too. In Settings → Screen layout, click a panel and
  pull its edges on the map, or use the sliders. The panel opens while you change it, so you see what you get. Text stays sharp.
- **One size for all panels:** Small, Normal or Large in Settings → Screen layout, for the panels and the details of the taskbar icons.
- **Two new widgets:** the load of the processor and memory, and the music that plays. A click opens the matching tab of the dashboard.
  Add them with "Arrange widgets"; the end-4, Work and Fancy looks have them already.
- **Launcher, wrong keyboard language:** text typed in another of your keyboard layouts is understood too: `بثقيهعة` finds Ferdium. It
  works for apps and open windows, in every layout you have set up. When two results fit about equally well, the one in the language
  you typed comes first.
- **The dashboard fits its place:** at the left or right it is a tall side panel, and all its tabs arrange their cards in one column.
  At the top or bottom it stays wide. In the end-4 look it is now at the left, where end-4 has its panel, and no longer under the launcher.
- **Looks:** Caelestia, end-4, Minimal, Windows, Work, Fancy and Focus set the taskbar, widgets, panels, clock and shapes with
  one click. Keep your own beside them, as many as you like: give how it is now a name, and choose it again any time. Before
  another look is applied, yours is kept by itself. In Settings → Looks. H2
- **Shutdown with a countdown:** the button in the session menu turns red and counts. Press it to shut down now; Escape, or closing
  the menu in any way, cancels. For a key of your own: `hl.dsp.global("caelestia:shutdownTimer")`. The time is in Settings →
  Power & lock.
- **Desktop clock:** "Smooth hands" let the hands of the cookie clock glide without a tick.
- **Emojis** (Super+.): the second tab of the clipboard window. Search by name or meaning, recent ones first, one skin tone for all.
  A click pastes, Shift+click collects several. Your recent ones from Emote are taken over; Emote itself is no longer installed.
- **Clipboard history** (Super+V): opens at the mouse, and one click pastes. It has pictures, search and pinned entries. F7
  shows all of an entry, F2 changes it and Ctrl+N writes a new one. What password managers mark as secret is left out.
- **"Arrange widgets" made new** (Super+Shift+E): the widget follows the mouse and the others move aside. One panel shows all
  widgets, with undo, redo and "Back to the usual layout". Click a widget to move, remove or change it. The keyboard works too.
- **A widget anywhere on the screen:** choose "Put in its own: Window" in its card, then drag it where you want it, above or
  below your windows.
- **Taskbar at the top or bottom,** with everything side by side. In Settings → Taskbar.
- **Open and pinned apps in the taskbar:** add "Open apps" with Super+Shift+E. A click opens an app or goes through its windows,
  a middle click opens one more, and resting the mouse on it shows its windows.
- **Panels open where you want them:** the dashboard, launcher, sidebar, utilities, volume popup and session menu can each have
  another edge or corner. Settings → Screen layout shows them and the taskbar on one map: drag everything to where you want it,
  then press Apply once. Whether a panel opens with the mouse is in its own settings, under "More options".
- **Volume of every app** in the sound popout, with a level bar and mute. Apps that use the microphone are listed too.
- **Who is listening or watching:** an icon in the bar while an app uses the microphone, the camera or the screen.
- **Backup & sharing** (in Settings): save all settings and your own Hyprland files in one file, or only the look to give to
  others. A look has nothing private in it and cannot run anything, and the last load can be undone.
- **Welcome window** on the first start: the first shortcuts, where the taskbar should be, wallpaper and Wi-Fi. Also in
  Settings → About & advanced.
- **Text & contrast** (in Settings): five text sizes, and a high contrast without transparency.
- **Keyboard and screen readers:** Tab reaches everything in Settings, the display switcher and the shortcut list, and Ctrl+F
  searches in Settings. Screen readers can read the panels and press their buttons.
- **Launcher:** typing also finds open windows and files. Both can be switched off in Settings → Launcher.
- **Notifications that help:** a button to copy a code, join a meeting, open the link or show a saved file. Calls and urgent
  ones stay until you dismiss them, and a download shows its progress.
- **Do not disturb can mute apps:** the ones you choose, or all that send notifications, but not calls, music or videos. In
  Settings → Notifications.
- **Dashboard cards:** choose which ones you see and in which order. In Settings → Dashboard.
- **Focus timer:** its lengths and options are right in its card and popout.
- **Settings → Displays:** screens, night light and the brightness step in one place.
- **Weather place:** type your city in Settings → Time & region. Empty finds it automatically.
- **Scrolling over sliders** can be switched off, in Settings → Taskbar → More options.
- **Hints:** rest the mouse on a button that only shows an icon to read what it does.

### Changed
- **Panels are easier to reach with the mouse:** rest it on an empty part of the taskbar, or against the screen edge behind it, and the
  panel there opens. You no longer have to stop on the thin strip beside the taskbar.
- **Panels and the taskbar come and go faster:** they slide in 0.3 s instead of 0.5 s, and close 0.1 s after the mouse left (the launcher 0.05 s).
- Restarting the shell waits less for the old one to close.
- Panels close a moment after the mouse has left them, so slipping off does no harm.
- The details of a taskbar icon open anywhere on the group of icons, also in the gaps, and stay a moment when the mouse slips off.
- The end-4, Work, Fancy and Windows looks are closer to what they are named after. Windows keeps other apps' icons behind an arrow.
- The volume popup lies flat when it opens at the top or bottom.
- The launcher has its search box at the top when it opens at the top.
- **Settings are sorted anew** under four headings: Look, Desktop, Devices and System. Nothing is more than two clicks away.
  "Services" and "Panels" are gone. Each page starts with what most people change, the rest is under "More options", and the
  search finds everything. Words are plainer, and options that do nothing at the moment are hidden. Your settings keep
  their values.
- **Notifications:** title, two lines of text and buttons are visible without expanding. The time left stops while the mouse is
  on the card, and a click opens it when the app supports that.
- **Sidebar:** notifications are under Today and Earlier, and each app can be cleared on its own. The newest 500 are kept.
- **Utilities panel:** about half as tall. Quick toggles have names and are on top. You choose the order of toggles and cards in
  Settings → Side panels.
- **Popouts of the bar** share one look, with "Open settings" at the bottom, which leads to the right page.
- **Session menu:** the buttons have names, and log out, shut down and reboot ask for a second press.
- **Dashboard:** the rings say what they measure and how much is used.
- **Lighter:** about 50 MB less memory, a slightly faster start, and less work without sound, on the lock screen and behind a
  fullscreen window. The microphone is only open while it is shown.
- **Colours change about four times as fast.** The `sadaf` command does it now, and `caelestia-cli` and
  `python-materialyoucolor` are no longer needed. Your `cli.json`, templates and colours stay as they are.
- **Easier to read:** descriptions use a stronger grey, and text boxes in Settings have a visible box, a name and clear errors.
- **Logo:** Sadaf has its own, on the About page. The bar and dashboard show your system's logo. `"caelestia"` as
  `general.logo` still shows the old one.
- The areas at the screen edge that open a panel are no longer marked in colour, unless you turn on "Mark the area".

### Fixed
- Pasting from the clipboard history or the emoji picker no longer leaves the app typing in your first keyboard layout.
- The line under the tabs of the dashboard stands under the open one again, also when the dashboard opens at another than the first.
- Panels that slide out from behind the taskbar no longer cover its text and workspaces while they move.
- **Overview (Super+Tab):** a preview no longer stays empty after its window changed its size. Previews follow the size while the
  overview is open, and floating windows lie above the others instead of behind them. A window that changed its size on a
  workspace you were not looking at is shown as it is now, not as it was.
- **Utilities panel:** it comes in together with the notifications, not after them.
- **After an update** that needs a restart of the shell, the last line and a message on the screen say so. Without the restart,
  new options could be switched on but did nothing.
- **Installing on a new computer:** the installer brings `yay` and the build tools when they are missing. Before, it only listed
  the packages from the AUR, Quickshell among them. It also asks for your password only at the start.
- **Password window:** new computers get one, and it starts at login. Without it, Settings could not install updates.
- **Taskbar:** the gaps between all widgets are the same at every edge, an empty tray takes no space, and the window title is
  equally far from the widgets on both sides of it.
- Widgets in a panel at a screen edge show their details when the mouse rests on them.
- The desktop clock uses the font chosen for it. Width and roundness are offered only for fonts that have them.

**Starting and installing**
- New installations work again with wallpapers, colour schemes and recording. Version 2.0 of `caelestia-cli` had broken them.
- The default wallpaper stayed empty on computers without webp support, and the desktop clock could not find a free place by itself.
- Settings → Updates could not find the downloaded copy of the project.
- App icons no longer turn blank after an update or a changed file reloads the shell.

**Lock screen**
- After a crash the password field comes back, and so does the brightness of a dimmed screen. `Ctrl+Super+R` restarts the shell
  there as well. It stays locked.
- "Enter your password" is no longer cut off on small screens, and correcting a character leaves no gap in the dots.

**Taskbar, popouts and panels**
- Popouts could close as soon as the mouse left the icon, after an update while the shell was running.
- Popouts and tray menus stay at the taskbar when their size changes, and two tray icons of the same app each open their own menu.
- With the taskbar on the right, the volume popup and session menu open with the mouse again, backgrounds stand exactly behind
  their panels, and windows no longer slide under the border on the left.
- Moving the taskbar to another edge works at once, without restarting the shell.
- Hover areas move together with their panel, and those that are off no longer swallow clicks.
- On a full taskbar the window title no longer covers the first tray icon with an invisible part.
- The cards of the utilities panel no longer slide around or jump while it opens.

**Widgets**
- A widget in its own window was stuck in the middle of the screen, and the power button and others did nothing there. A tray menu
  there could end the whole shell.
- "Arrange widgets" did nothing with a maximised window, added parts twice, and used wrong places with two screens or a scaled or
  turned one.

**Notifications**
- Clicked notifications stay in the history, and "Clear all" really clears all of them.
- Links work without expanding, the card no longer flickers on them, and hovering shows the real address. Only web and mail
  links open.
- Urgent notifications are highlighted in the sidebar, and the last popup is no longer cut off at the bottom.

**Colours**
- Changing the colours keeps your own settings in cava, fuzzel, htop and GTK's `gtk.css`.
- Two quick changes no longer leave some programs with the first colours, and GTK 3 programs are light in light mode.
- The colour previews in Settings and the launcher are right, also after a random wallpaper.

**Everything else**
- What you change in `shell.json` by hand is used at once, also right after a change in Settings, and an option you take out goes
  back to its default. Before, it kept its value until the next start, and Settings could overwrite the file.
- **Launcher:** typing quickly no longer freezes it, and Enter right after typing opens the top result for the whole text.
- **Settings:** the search finds every page and says when nothing matches. "All apps" no longer freezes the shell when there are
  many.
- **Bluetooth** says when connecting, pairing or searching failed, and when it is off, blocked or missing. A device that does not
  tell its battery level no longer shows a warning.
- **Weather** works behind a VPN and tries again when the network comes up late. A place that cannot be found is not asked for
  without end. "Feels like" on the lock screen shows how warm it feels.
- **Screens:** switching one off causes no errors, and the display switcher and shortcut list stay open when you move to another
  screen. The workspace overview always fits the screen.
- **Screen recorder:** the time runs also when the clock shows no seconds, and recordings from the last days of a month show the
  right date.
- **Battery popout:** the time left was wrong when it was more than a day.
- **Visualiser:** a quiet room, or sound nobody can hear, no longer keeps the processor busy.
- Arabic and Hebrew text is aligned to the right, and more texts can be translated.

## [2.2.0] - 2026-12-28

### Added
- **Settings → Plugins** can start and stop each tool, start it at login, and install or
  reinstall it. It also notices a tool that is installed but cannot run, and says why a
  tool did not start.
- **Settings → Updates** lists what an update contains, shows progress while it runs, and
  has "Check for problems" and "Undo last update".
- **Automatic undo**: when the shell does not start after an update, the version before
  comes back by itself and a message says why. The broken version is not installed again
  unless you confirm it in a terminal.
- **Focus timer**: work and break periods, with notifications silenced while you work.
  Start it from the utilities panel; the bar shows the minutes left. Lengths are in
  Settings → Services → Focus timer.
- **Battery charge limit** (Settings → Services → Battery): stop charging at 60 to 90% so
  the battery lasts more years. Only on laptops that support it.
- **Night light** (Settings → Services): warmer colours from sunset to sunrise, at chosen
  hours or always. A strength slider sets how warm. A quick toggle can be added in
  Settings → Panels → Utilities; the slider appears under it while the light is on.

### Fixed
- **Updating from Settings could stop halfway,** leaving a mix of old and new files: the
  shell reloads when its files change, and that ended the installer. It now runs on its own
  and reports the result after the reload.
- **Slower with every reload:** each Hyprland reload added the same app folders to a list
  that every program reads, up to dozens of copies. Each folder is now in it once.

## [2.1.1] - 2026-12-28

### Changed
- **Video wallpapers** pause while the screen is locked, and "Stop video when hidden" now
  decides between pausing and stopping everywhere. Turned off, the video continues from
  the same frame.

### Fixed
- **Wi-Fi:** choosing a network that needs a password now asks for it, in the bar and in
  Settings. Before, it could drop your connection, fail silently and reconnect to the old
  network. Your current connection now stays up while you type the password.
- **Wi-Fi:** the name of the network you chose is now the headline of the password box, and
  shows while connecting, so a wrong click is easy to notice.
- **Video wallpapers:** behind a fullscreen app or in eco mode, the shell started its own,
  heavier video player instead of saving power.

## [2.1.0] - 2026-12-28

The first tagged version. It covers the work since the project began in June 2026.

### Added
- **Widgets anywhere:** bar widgets can also live in windows, panels and slots around
  the screen edge. Arrange them by dragging with `SUPER+SHIFT+E`, with undo and redo.
- **Display switcher** (`SUPER+P`): main only, duplicate, extend, second only.
- **Keybind sheet** (`SUPER+/`), searchable and built from your real keybinds.
- **Desktop clock:** digital, cookie and analog styles, dragging, automatic placement,
  a quote, and its own settings page.
- **Workspace overview** (`SUPER+TAB`): search, keyboard selection and paging.
- **Video wallpapers**, and wallpaper rotation.
- **Power saver mode** that calms animations, the visualiser and polling on battery.
- **Screen dimming before the lock.**
- **Public Wi-Fi sign-in:** finds the login page and opens it.
- **Presentation mode**, which silences popups and hover panels.
- **Settings search** that jumps to the matching row.
- **Installer:** one script for everything, with `--check`, `--doctor`, `--rollback`,
  `--dry-run` and `--build`.
- GitHub builds the C++ plugin and checks the QML on every push.

### Changed
- The visualiser is drawn by the GPU, and the clock no longer doubles every redraw.
- The shell returns unused memory to the system.
- The launcher opens at once and its rows no longer jump while apps load.
- Updates keep files you edited, and ask only when the project changed the same file.
- One password prompt per update.

### Fixed
- Special workspaces on Hyprland 0.57.
- The Wi-Fi password window in the bar never received the chosen network.
- The Updates page in Settings now reports what the update really did.
- The launcher switches for calculator detection and sorting by use had no effect.
- `qt6-multimedia` was not installed, so the wallpaper could fail on a new system.
