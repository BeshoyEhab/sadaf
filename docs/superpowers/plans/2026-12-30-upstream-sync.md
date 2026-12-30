# Upstream Sync `be1da29a → d4880a2b` (2026-12-30)

**Goal:** the fixes of the last days that apply to the fork, and what `caelestia-cli` 2.0 means for it.

**Status:** the ports are done. The vendored `shell/upstream` stays at `d88fc0a1` until U2 is planned.
Next plan due by 2027-01-13.

| Commit | Subject | Disposition |
|---|---|---|
| `1025953e` | month-end recording dates | **ported** |
| `e6457dec` | "Feels like" on the lock screen | **ported** |
| `1134d70a` | size of the picture in an empty notification list | **ported** (sidebar and lock screen) |
| `169df0fd` | token for the Bluetooth width | had it already |
| `d7c30119` | versions from the library in About | skip: needs `caelestia-lib`; ours reads them itself |
| `34548e2a` | translation script | skip: the fork has no such script (F7) |
| `d4880a2b` | README for `caelestia-cli` 2.0 | see below |
| `3204a608` | release to the AUR | skip |

What the plan of 2026-12-28 deferred stays deferred.

## `caelestia-cli` 2.0 breaks the fork (U5)

On the AUR since 2026-12-28, a rewrite in C++. **New installations get it already**, because
`install.sh` asks for `caelestia-cli`; everyone else gets it with their next system update.
Read from its source at `v2.0.0`, not tried out:

| The shell calls | In 2.0 | What stops working |
|---|---|---|
| `wallpaper -f <file>`, `-r` | `wallpaper set <file>`, `wallpaper random` | Choosing and rotating wallpapers |
| `wallpaper -p <file>` | gone | Colours while looking through wallpapers |
| `scheme list` | other format, without colours | The list of colour schemes |
| `scheme get -nfv`, `scheme set -v` | no variants; the styles are schemes and flavours | Colour variants |
| `record`, `record -p` | `record start`, `stop` and others | Screen recording |
| `record` of an area | asks the shell for the area over a new connection | Recording an area |
| `from caelestia.utils...` in `precompute_variants.py` | the Python package is gone | Previews of the variants |

The files it writes (`scheme.json`, `wallpaper/path.txt`) stay where they are.

**Done the same day:** way 1, as `shell/cli` and the command `sadaf`.

**Ways out**

1. **Our own copy of 1.1.4 (recommended now).** `install.sh` puts it in a folder of its own and the shell
   calls that one, whatever the system has installed. Nothing is lost and later updates cannot break it.
2. **Speak to 2.0.** Needs replacements for the previews, the colours in the list and the area picker.
   That is most of U2 and belongs there.
