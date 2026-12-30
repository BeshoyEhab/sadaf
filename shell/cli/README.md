# The `sadaf` command

Sets wallpapers and colour schemes, records the screen, and more: `sadaf --help`. The shell calls it
as `scripts/sadaf`; the installer links it to `~/.local/bin/sadaf`.

It is [caelestia-cli](https://github.com/caelestia-dots/cli) 1.1.4 (commit `0a835419`, GPL-3.0, by
soramane and contributors) under another name, because version 2.0 works differently and would break
the shell. It can be installed beside any version of `caelestia-cli`.

Changed here:
- `install`, `update` and `utils/dots` are gone: they replace the desktop with Caelestia's dotfiles.
- `scheme previews` is new; it was `scripts/precompute_variants.py`.
- `shell -d` and `shell -r` use `start_shell.sh`, which can undo a broken update.
- Notifications come from "Sadaf".
- Colours no longer replace the settings of cava, fuzzel, htop and GTK. GTK's are in `caelestia.css`, which
  `gtk.css` imports.
- Of two quick colour changes the second is no longer skipped; it waits for the first.
- GTK 3 programs are light in light mode.

Settings, colours and wallpapers stay where they were: `~/.config/caelestia/cli.json`,
`~/.config/caelestia/templates/` and `~/.local/state/caelestia/`.

Needs Python 3.13, `python-pillow` and `python-materialyoucolor` (AUR).
