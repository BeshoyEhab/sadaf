# Ready for others: six phases

Status: written 2026-12-30, nothing started. The order is the one to work in; IDs are those of `TODO.md`.

## Goal

Someone who finds Sadaf understands in half a minute what it is, tries it without fear, feels at home on the first day, and can
leave without a trace. The message: **"The Hyprland desktop you can update without fear."**

**It has failed if** we praise something in the README that does not work on a fresh computer, if someone loses a file of their
own by installing, choosing a look or uninstalling, or if the desktop of those who use it already changes without being asked.

**Not part of this:** everything in the groups "Then", "Later" and "Upkeep" of `TODO.md`. No other big feature starts before phase 6.

## Rules for every task

1. Small steps, each one shown to the user before the next.
2. Test first for rules and scripts; then the whole-shell test, lint and all suites; then `dev`; then GitHub.
3. Commit, push, release and every change to the GitHub page only after a yes for exactly that.
4. `CHANGELOG.md`, `TODO.md`, `docs/ROADMAP.md` and `AGENTS.md` belong to the task, not to a later one.
5. A release at the end of phases 1, 3, 4 and 6, so nobody waits for the whole plan.

## Phase 1. What is built works, then 2.3.0

**R7a. Hand checks.** The user goes through "Try by hand" in `TODO.md`, in this order, because the first ones are the newest:
1. Clipboard: opens at the mouse, pastes into Brave, kitty and Discord, keeps its size after a restart; SUPER+Q closes it.
2. Sound popout with real apps, once with EasyEffects running. Do not disturb with "Mute notification sounds".
3. Focus timer options in the card and the popout.
4. Settings → Screen layout, with Apply; tray menus with the taskbar at the bottom; widget window at the screen edge.
5. Backup: save, change something, load, undo.
6. A call with screen sharing: the icon in the bar.
- What fails is fixed with a test that failed before. What is only ugly goes on the list, not into the release.
- **Done when** 1 to 6 are ticked. The older items may stay open; they are named in the release notes if they matter.

**R7b. Release 2.3.0.**
1. Read `[Unreleased]` as a user would: merge lines about the same thing, the biggest news first, one line on what to do about SUPER+V.
2. A fresh install in a throwaway home (`--dry-run`, then the real file part with a fake home) and an update from `v2.2.0`.
3. `./release.sh 2.3.0` on a clean `master` with green CI, push through `dev`, the tag after the merge.
4. Publish it as a GitHub release with those notes (own yes). There is none on the page today.
- **Done when** `./install.sh --version` shows 2.3.0 and the release can be read on GitHub.

**U1. Upstream sync, due by 2027-01-13.** Its own plan as always. After the release, so that new code gets time to be tried.
Look at upstream's `plugin/include/util/i18n.hpp` then: phase 6 may be able to use it.

## Phase 2. People can see it

**D3a. Pictures made by a script.** `tests/readme_pictures.sh`, from the start part of `shell_start_test.sh`: the shell on an invisible
1920x1080 screen with an invented home, wallpaper of the repo, invented windows, apps, songs and messages. So nothing private
is in them, and after a change one command makes them all anew.
- Pictures: desktop with taskbar, dashboard, launcher, Settings, "Arrange widgets", panel map, clipboard, sound popout, lock screen; light and dark.
- Check first: the fake Hyprland has no real windows. Take two harmless programs under Sway, or show the desktop without any.
- Stored as WebP in `docs/pictures/`, together below 2 MB, because everyone downloads the repo (C4).
- **Done when** every picture was looked at at full size, in light and dark.

**D3b. A short video,** 20 to 30 seconds without sound: move the taskbar, arrange widgets, change the wallpaper and colours, open the clipboard.
- The invisible screen draws without a graphics card, so check first whether it is smooth enough (`wf-recorder`, or single pictures joined by `ffmpeg`).
  Otherwise the user records it with the shell's own recorder, following a written list of steps.
- Uploaded to the GitHub release and linked, not stored in the repo.

**D3c. README written anew.** Order: message and big picture; three reasons with pictures (updates undo themselves and keep your files;
everything in a searchable Settings app; move widgets with the mouse); install in three commands; the first five keys; how to
leave; questions; credits to Caelestia and end-4; license.
- The long technical parts (deploy rules, package list, portal files) move to `docs/INSTALL.md` unchanged.
- Known to be wrong today: CopyQ as the clipboard, `Super+Tab` as "next workspace" (it opens the overview), "custom-caelestia" at the start.
- `tests/readme_test.sh`: every key named in the README exists in `keybinds.lua` with that action, every picture exists, every command is known to `install.sh`.
- **Done when** that test passes and the user has read the page.

**R8. GitHub page.** Description, topics (`hyprland`, `quickshell`, `dotfiles`, `arch-linux`, `ricing`, `wayland`), the picture that links show,
templates for a bug report that ask for `./install.sh --doctor`. Every change is shown before it is made.

## Phase 3. Easy to try, easy to leave

Before we tell anyone about it.

**R5. `./install.sh --uninstall`.**
1. Show first what goes, what stays and why; nothing happens before the answer. `--dry-run` shows only that. Without a terminal it needs `--yes`.
2. Remove exactly the files in the `.deploy-manifest` lists whose content is still ours. Files the user edited stay and are named.
   Then empty folders, the plugin, and the `sadaf` command. Never a whole folder, never `custom/`, `shell.json`, wallpapers or recordings.
3. Offer to put back the newest `.bak-` of a file from before the first install.
4. Settings and state (`~/.config/caelestia`, `~/.local/state/caelestia`) stay, unless `--with-settings` is given.
5. The two files in `/etc`: asks for the password, undoes the connectivity setting too (the commands are in the README today).
6. Packages are not removed: we cannot know who else needs them. The list of ours is printed.
7. Everything goes through `journal_file`, so that `--rollback` can undo an uninstall. It says before that Hyprland starts with its own
   default settings afterwards.
- Tests: install into a throwaway home, edit one file, add one, uninstall. Only the edited and added ones are left. Odd names, links and a
  damaged list must never lead outside the target folders.
- **Done when** a fresh home is the same before the install and after the uninstall.

**H2. Looks to choose from on the first start.** Done 2026-12-31, on request: seven looks and their page in Settings (steps 1 and 2).
Open: the welcome window (3), your own beside them (4), a dock and a floating taskbar for closer copies of others.
1. Three looks as files of "Backup & sharing" in `shell/assets/looks/`, only with settings that `settingsOfLook()` allows:
   *Sadaf* (as it is today), *Minimal* (thin bar, few icons, no visualiser), *Familiar* (taskbar with open apps at the bottom, as in Windows).
   "Laptop" is left out: battery and eco mode already adapt by themselves.
2. `services/Looks.qml` lists them; `sadaf settings load` applies them, so undo works at once.
3. The welcome window asks "How should it look?" with three pictures (from D3a) before "Where should the taskbar be?". The same in Settings →
   Wallpaper & colours. Someone who already uses the shell sees nothing new by itself.
4. Your own look can be saved beside them.
- Tests: every look loads without a warning, changes nothing outside the allowed list, and undo gives the old settings byte for byte. The
  whole-shell test starts once with each.
- **Done when** each look was used for a while on the real desktop.

Release 2.4.0.

## Phase 4. One style everywhere

**V3. Emoji picker.** Before the share picker, because window, place and pasting exist already.
1. Data: groups and skin tones are missing in `cli/data/emojis.txt`. A script makes one small file from emojibase (MIT), which that list comes
   from already. No download while running.
2. `services/EmojiRows.js`: search over names and words, best match first, recent ones (60), one skin tone. Tests first.
3. The clipboard's window gets two tabs, "Clipboard" and "Emoji". SUPER+V opens the first, SUPER+Period the second; each remembers its own size.
4. A click pastes and closes, Shift+click collects several, arrows move in the grid. `clipboard.sh paste-text` pastes with the same safety, and an emoji
   does not go into the clipboard history.
5. Recent ones are taken over from Emote once, read only.
- Risk: 1,900 pictures in a grid. `GridView` creates only what is visible; measure opening (goal: below 150 ms) and memory.

**F18. Share picker.**
1. First learn exactly what the portal sends and expects: read the source of version 1.5.0 (`XDPH_WINDOW_SHARING_LIST`, `XDPH_OUTPUT_SHARING_LIST`,
   `XDPH_WORKSPACE_SHARING_LIST`, answer after `[SELECTION]`), and record one real request. Nothing is built on guesses.
2. `scripts/share_picker.sh` is what the portal starts (`screencopy:custom_picker_binary`). It asks the shell over IPC and waits. If the shell does not
   answer within a second, or ends, it starts the old picker with the same input.
3. Window "Choose what to share": tabs Screens, Windows, Area, with live pictures (`ScreencopyView`, as in the overview), search, and "Do not ask this app
   again" when the portal offers it. Closing it means no. Nothing is chosen beforehand.
4. The old picker stays installed and can be switched on in Settings.
- Tests: the script with an invented request, the shell missing, ending meanwhile, and odd window titles (they are untrusted text).
- **Done when** sharing a screen, a window and an area works in Discord and in Brave.

Release 2.5.0. After it no big features for a while.

## Phase 5. Simple on the first day

**D14. One role for each place.** First a table of what sound, Wi-Fi, Bluetooth, battery and notifications offer in the popout, the panel and Settings.
The rule: *popout* = look and change now; *panel* = switch on and off; *Settings* = everything else. What is there twice without need goes,
nothing becomes unreachable. The user decides on the table before any code.

**D13. Five things to know.** Launcher, overview, Settings, shortcut list, clipboard.
1. These five in the welcome window and at the top of the shortcut list, with the user's own keys (`Keybinds.keysOf`).
2. The launcher also finds actions ("dark mode", "arrange widgets", "record screen") and shows their key, so one key is enough to begin with.
   It has some already; first list what is missing.
3. A hint is shown once at most, and never again after "Got it".

**B2. Right-click menu on every part of the bar** (Settings for this, Hide, Arrange widgets), and **A5. Buttons of at least 24 pixels**, measured by a test.
Both exist as tasks and fit here.

## Phase 6. Arabic (F7)

1,659 texts are marked for translation, but nothing loads translations. 394 places name "left" or "right" outright.
1. **Try it small:** one page (About) in Arabic, mirrored. Is there something in upstream or Quickshell to load translations? Otherwise a small C++ part
   with `QTranslator`. Changing the language must work without logging in again. Then decide whether to go on.
2. **Texts:** a script collects them; the build makes the files. A text without a translation appears in English. Number forms (Arabic has six) with `%n`.
   I write a first version; the user, or another native speaker, reads all of it.
3. **Right to left:** `LayoutMirroring` for every window, then page by page. The taskbar's side stays the user's choice. Sliders, progress and arrows are
   checked one by one; clocks, code and media buttons do not turn.
4. **Font:** the shell's font has no Arabic. Ask for `noto-fonts` or a font that fits, in `install.sh` and `--doctor`.
5. The whole-shell test gets an Arabic run, with pictures of each page.
6. `docs/TRANSLATING.md`, so that others can add their language.
- **Done when** every page was looked at in Arabic and nothing changed in English. Release 3.0.0.

## Questions for the user

None of these stops phase 1.
- Phase 3: do the names *Minimal* and *Familiar* fit, and is a fourth look wanted?
- Phase 4: may the clipboard and the emojis share one window?
- Phase 6: the Arabic of everyday use or the formal one of most programs? The plan assumes the formal one.
