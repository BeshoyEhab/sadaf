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

### Added
- **Clipboard history** on SUPER+V, in the look of the shell: opens at the mouse, one click pastes, with pictures, search and
  pinned entries. F7 shows all of an entry and F2 changes it, both in its place; Ctrl+N writes a new one. The window
  keeps the size you give it. It leaves out what password managers mark as secret. In Settings → Apps. If you chose another program for
  SUPER+V in your own keys, that one stays.
- Do not disturb can also mute the sounds of all apps that send notifications, but not calls, music or videos. In Settings →
  Notifications.
- The focus timer has its lengths and options right in its card and popout.
- Scrolling over a volume or brightness slider can be switched off, in Settings → Taskbar → More options, with the other
  switches for scrolling.
- The sound popout shows every app that plays sound, with its own volume, a level bar and mute (click its picture). Apps that use the microphone are listed too.
- **Taskbar at the top or bottom:** all parts stand side by side, with the clock and window title in one line. Popouts,
  scrolling and "Arrange widgets" work there too. In Settings → Taskbar.
- **Who is listening or watching:** an icon in the bar while an app uses the microphone, the camera or the screen. Hover it to
  see which app. Can be switched off in Settings → Taskbar → Status icons.
- **Welcome window** on the first start: the shortcuts to begin with, where the taskbar should be, wallpaper and Wi-Fi. Later it is
  in Settings → About & advanced.
- **Backup & sharing** (in Settings): save all settings and your own Hyprland files in one file and bring them back, here or on
  another computer. Or save only the look and give it to others: it has no commands, folders, app names or texts of yours.
  A look from someone else cannot run anything, and the last load can be undone. In a terminal: `sadaf settings --help`.
- **"Arrange widgets" made new:** the widget itself follows the mouse and the others move aside, without stutter. It only
  lands in the taskbar or a panel, so missing it no longer makes a window. One panel shows all widgets, with undo, redo and
  "Back to the usual layout". A click opens a card to move, remove or change a widget; arrow keys, Tab and Delete work too.
- **A widget anywhere on the screen:** "Put in its own: Window" in its card, then drag it where you want it. It stays there,
  above or below your windows as you choose, on every workspace. "Back to the taskbar" returns it. Resting the mouse on an app,
  a status icon or a tray icon there shows its details, as in the taskbar.
- **Panels open where you want them:** the dashboard, launcher, sidebar, utilities, volume popup
  and session menu can each be put at another edge or corner of the screen. Their settings pages
  have "Where it opens" under "More options", with a map of the screen: click a place, see where every panel
  goes, then press Apply. Two panels never cover each other.
- The sidebar, utilities, volume popup and session menu can also be told whether they open with
  the mouse, and how large their hover area is.
- **Open and pinned apps in the taskbar:** add "Open apps" with Super+Shift+E. A click opens an app
  or goes through its windows, a middle click opens one more, and resting the mouse on it shows
  its windows and the pin. More in Settings → Taskbar.
- **Screen readers** can now read the panels and settings, and press their buttons.
- **Text size:** five sizes for the bar, the panels and Settings. In Settings → Text & contrast.
- **High contrast:** stronger text and borders on plain black or white, without transparency. Also
  in Settings → Text & contrast.
- **Dashboard cards:** choose which ones you see and in which order, put the music on the left or
  the right, and swap the two rows. In Settings → Dashboard.
- **Arrange widgets:** click a part of the bar for its settings, to remove it or to change the
  size of a spacer. A line explains what you can do, and a Done button leaves.
- **Settings comes back:** after arranging widgets or screens, or closing the shortcut list,
  Settings opens again where you left it.
- **Hints:** rest the mouse on any button that only shows an icon to read what it does.
- **Launcher:** typing also finds open windows and files. Enter jumps to the window or
  opens the file. Both can be switched off in Settings → Launcher.
- **Notifications in common situations:** a button to copy a verification code, join a meeting,
  open the link, or show a saved file in its folder. Calls and urgent notifications stay until
  you dismiss them, a download shows its progress, and only the current song is kept.
- **Do not disturb can mute apps:** choose them in Settings → Notifications. A chosen app is
  silent while do not disturb is on, except during a call.
- **Settings with the keyboard:** Tab moves between all controls and shows where you are.
  Enter or Space presses, the arrow keys change sliders and numbers, Escape goes back and
  Ctrl+F searches. The display switcher and the shortcut list work the same way.
- **Weather place:** type your city in Settings → Time & region. Empty finds it automatically.
- **Settings → Displays:** arrange screens, night light and the brightness step in one place.
  The list of keyboard shortcuts can be opened from Settings → Keyboard shortcuts.

### Changed
- **Colours change faster:** the `sadaf` command is now written in C++ and built with the plugin. A new wallpaper or
  light mode reaches your programs about four times as fast, and `python-materialyoucolor` is no longer needed. The
  options, files and colours stay the same.
- **Less memory:** about 50 MB less, because the space at the screen edges no longer needs hidden
  windows.
- **Less work when idle:** without sound the visualiser almost stops, and it stops fully on the
  lock screen and behind a fullscreen window. The microphone is only open while it is shown.
- **Shortcut list:** "Show all" replaces "Unlabeled".
- **Quick toggles** in the utilities panel have their names below them, and you choose their order
  in Settings → Side panels: drag them, or press Alt with the up or down arrow. The list of
  status icons works with the keyboard too. The cards of that panel can be put in order and
  switched off in the same place.
- **Popouts of the bar** share one look: name and switch on top, "Open settings" at the bottom,
  which leads to the right page. Sound shows the volume first.
- **Dashboard:** the rings say what they measure and how much is used, the time since the start
  is no longer cut off, and "No media" is shown once.
- **Settings are sorted anew.** The pages stand under four headings: Look, Desktop, Devices and
  System. Taskbar, Workspaces & overview, Launcher, Dashboard, Side panels, Focus timer, Keyboard
  shortcuts and Text & contrast are pages of their own, and nothing is more than two clicks away.
  "Services" and "Panels" are gone. Each page starts with what most people change; the rest is
  under "More options", where the search finds it too. Related pages link to each other.
- **Easier rows in Settings:** a choice is one button, long descriptions are shown in full, options
  that do nothing at the moment are hidden, and notification times are in seconds.
- The areas at the screen edge that open a panel are no longer marked in colour, unless you turn on
  "Mark the area" in Settings.
- **Plainer words in Settings:** for example "Drag distance" instead of "Drag threshold", idle
  times all in minutes, and "Top right" instead of "TopRight". Showing the taskbar is one choice:
  always, on hover or on drag. Your settings keep their values.
- **New name: Sadaf** (صدف), Arabic for seashell and mother-of-pearl. Folders and commands
  keep their old name, so nothing needs to be set up again.
- **Logo:** Sadaf has its own, a seashell of inlay around a pearl, on the About page. The bar and
  dashboard show your system's logo, and a system without one gets a plain computer. `"caelestia"` as `general.logo` still shows the old one. About also names the
  projects this one is built on.
- **Session menu:** the buttons have names, and log out, shut down and reboot ask for a second
  press.
- **Easier to read:** descriptions and hints use a stronger grey.
- **Text boxes in Settings** have a visible box, and forms show the name above it and hints or
  errors below it.
- **Notifications:** the title, two lines of text and the buttons are visible without
  expanding. A line shows the time left and stops while the mouse is on the card. Clicking a
  card opens it when the app supports that.
- **Sidebar:** notifications are under Today and Earlier, each app can be cleared on its own,
  and Do not disturb is at the top. A group keeps its place when you remove one of its
  notifications.
- **Lighter notifications:** saved ones are loaded per app when you look at them and released
  afterwards. The newest 500 are kept, and pictures no notification uses are deleted.
- **Slightly faster start:** the settings are read when you open them, not at every start.
- **Utilities panel:** about half as tall. The quick toggles are on top, Keep Awake is one of
  them, and the focus timer and screen recorder share a card. The recordings open from the
  list button. The arrow picks what to record and the round button starts it.

### Fixed
- **Clipboard:** pasting into a terminal could start what is bound to Ctrl+Shift+Escape, such as btop. Pinning made other entries
  look pinned or unpinned, and pictures could vanish from the list.
- Clipboard: what you pin goes below what is pinned already and stays selected, and the list only moves when you scroll or use the
  arrow keys.
- On a busy computer the utilities panel no longer opens before its cards are there and then jumps.
- A touchpad no longer jumps through the volume in the sound popout: small movements are added up.
- **Popouts of the taskbar** could close as soon as the mouse left the icon, after an update while the shell was running. Now you can
  always move into them.
- On a full taskbar the window title no longer covers the first tray icon with an invisible part.
- **"Open settings" in a popout** opens the normal Settings window, so SUPER+Q closes it and it can be moved.
- The visualiser rests while the speakers play only what nobody can hear, such as the pauses of a call.
- **Menus of tray icons** and other popouts stay at a taskbar at the top, bottom or right. They came loose for a moment, or
  covered it, when their size changed.
- **A widget in its own window** gets the mouse also at the screen edge. A hidden taskbar opened over it there.
- Two tray icons of the same app each open their own menu.
- The menu of a tray icon in a widget window could end the whole shell.
- **Open apps** no longer lists the windows of the shell itself, such as Settings.
- **Bluetooth** says when connecting, pairing or searching failed and lets you try again. It also says when Bluetooth is off,
  blocked or missing.
- **The welcome window** is large enough for all it shows.
- The windows for keyboard shortcuts and displays no longer close when you move to another screen.
- App icons in the launcher, taskbar, menus and settings no longer turn blank after an update or a changed file reloads
  the shell.
- Settings → Apps → All apps no longer freezes the shell when many apps are installed.
- "Arrange widgets": a widget moved towards the end no longer lands one place too far.
- The power button and other widgets in their own window or panel did nothing when clicked.
- A widget in its own window was stuck in the middle of the screen.
- With the taskbar on the right, the background of popouts no longer reaches too far into the screen.
- Widgets in a row outside the taskbar, for example in a window, show their sideways form.
- The desktop clock can find a free place by itself on new installations; a package was missing.
- "Hard" colours from the wallpaper have the right preview in the launcher.
- Changing the colours keeps your own settings in cava, fuzzel, htop and GTK's `gtk.css`.
- Two quick colour changes no longer leave some programs with the first colours, and GTK 3 programs are light in
  light mode.
- New installations work again with wallpapers, colour schemes and recording. Version 2.0 of `caelestia-cli` had
  broken them, so Sadaf now has its own command, `sadaf`, and no longer needs that package. Your settings in
  `cli.json`, your templates and your colours stay as they are.
- The colour previews in Settings stay right after a random wallpaper.
- Recordings made on the last days of a month show the right date.
- "Feels like" on the lock screen shows how warm it feels, not the plain temperature.
- The picture in an empty notification list has the right size on scaled displays.
- With the taskbar on the right, the volume popup and the session menu can be opened with the
  mouse again, and backgrounds stand exactly behind their panels.
- A hover area that was moved in the settings now moves its panel too.
- The hover areas of panels that do not open with the mouse no longer swallow clicks.
- Moving the taskbar to another edge works at once, without restarting the shell.
- With the bar on the right, top or bottom, windows no longer slide under the border on the left.
- The cards of the utilities panel no longer slide around while it opens, which was easy to see
  after changing their order.
- **Lock screen after a crash:** the password field comes back. Before, the screen stayed locked
  with no way to unlock it. A screen that was dimmed gets its brightness back too.
- **Weather behind a VPN:** when the first service does not tell where you are, a second one is
  asked. Without an answer, for example before the network is up at login, the shell tries again
  by itself instead of showing no weather.
- **Switching a screen off** no longer causes errors in the shell.
- **Stuck lock screen:** `Ctrl+Super+R` restarts the shell there as well. It stays locked.
- **Arranging widgets with two screens:** the controls appear only on the screen you arrange. On
  the other one they used the wrong positions.
- **Workspace overview:** it always fits the screen; on small ones it covered the bar.
- **Lock screen:** "Enter your password" is no longer cut off on small screens, and the
  notification count and times are easier to read.
- **Password dots:** correcting a character no longer leaves a gap for a moment, on the lock
  screen and in the Wi-Fi password box.
- **Bluetooth:** a device that does not tell its battery level no longer shows a battery warning.
- "Arrange widgets" did nothing when a window was maximised.
- The arrange mode offered parts that were already in the bar and added them twice.
- **Settings → Updates** could not find the downloaded copy of the project.
- **Clicked notifications** stay in the sidebar's history. They were deleted.
- **Links in notifications:** the card flickered when the mouse was on a link under a long title.
  The address is shown in a hint now.
- **Launcher:** typing an app name quickly no longer freezes it. Results appear sooner, and
  Enter right after typing opens the top result for the whole text, not for part of it.
- **Open settings** did nothing in popouts of widgets outside the bar. It opens the window now.
- **Screen recorder:** the time stood still when the clock showed no seconds.
- **Displays window:** the button of the main screen was cut off at the bottom.
- **Arrange mode:** names of widgets and places were cut off, and on a scaled or turned screen
  the list of widgets and the bin were in the wrong place.
- **Battery popout:** the time left was wrong when it was more than a day.
- **Weather:** a place that cannot be found no longer makes the shell ask for it without end.
- **Search in Settings** finds every setting and page, not only those on the open page, and
  says when nothing matches.
- **Links in notifications** work without expanding, and hovering shows the real address. Only
  web and mail links open; the sidebar used to open any kind.
- **Clear all** in the sidebar left older notifications that came back after a restart.
- Urgent notifications were not highlighted in the sidebar.
- The bottom edge of the last notification popup was cut off.
- Arabic and Hebrew text is aligned to the right.
- **Default wallpaper:** it stayed empty on computers without webp support. The installer now
  adds it.
- **Visualiser:** with "React to microphone" on, the noise of a silent room moved the bars
  all day and kept the processor busy. A quiet room now counts as silence.
- The display switcher, shortcut sheet and weather tab can now be translated.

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
