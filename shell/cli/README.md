# The `sadaf` command

Sets wallpapers and colour schemes, records the screen, and more: `sadaf --help`. The shell calls it as
`scripts/sadaf`, and the installer makes `~/.local/bin/sadaf`.

The program is C++ (`plugin/src/sadaf`) and is built with the plugin. This folder holds its data: colour schemes,
templates for other programs, and emojis.

It follows [caelestia-cli](https://github.com/caelestia-dots/cli) 1.1.4 (commit `0a835419`, GPL-3.0, by soramane
and contributors), which was written in Python. The options, files and colours are the same, and the data comes
from there. It can be installed beside any version of `caelestia-cli`.

What differs from caelestia-cli:
- `install` and `update` are gone: they replace the desktop with Caelestia's dotfiles.
- `scheme previews` and `settings` (save, show, load, undo) are new.
- `shell -d` and `shell -r` use `start_shell.sh`, which can undo a broken update.
- Notifications come from "Sadaf".
- Colours no longer replace the settings of cava, fuzzel, htop and GTK. GTK's are in `caelestia.css`, which
  `gtk.css` imports.
- Of two quick colour changes the second is no longer skipped; it waits for the first.
- GTK 3 programs are light in light mode.
- A mistake gives a short message and changes nothing. `resizer` reports when no window fits.
- `emoji --fetch` saves the new list in `~/.local/share/caelestia/emojis.txt`.

Settings, colours and wallpapers stay where they were: `~/.config/caelestia/cli.json`,
`~/.config/caelestia/templates/` and `~/.local/state/caelestia/`.
