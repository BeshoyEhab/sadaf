<p align="center"><img src="shell/assets/sadaf.svg" width="160" alt="Sadaf logo: a seashell of coloured inlay around a pearl"></p>

# Sadaf

[![OS](https://img.shields.io/badge/OS-Arch%20Linux-blue?logo=arch-linux&logoColor=white)](https://archlinux.org/)
[![WM](https://img.shields.io/badge/WM-Hyprland%20%28v0.55%2B%29-ff69b4?logo=wayland&logoColor=white)](https://github.com/hyprwm/Hyprland)
[![Shell](https://img.shields.io/badge/Shell-Quickshell-9c27b0?logo=qt&logoColor=white)](https://github.com/outfoxxed/quickshell)
[![License](https://img.shields.io/badge/License-GPL--3.0-green)](LICENSE)

Welcome to **Sadaf** (formerly custom-caelestia), a unified, high-performance, and visually gorgeous desktop environment. This configuration merges the beauty, theming, and animations of the **Caelestia Shell** with the extreme speed, productivity utilities, and keybindings of **End-4's illogical-impulse**.

---

## ⚡ The Vision & Naming
Inside, folders and commands are still called `caelestia` (`qs -c caelestia`, `~/.config/caelestia`), so updates and existing setups keep working.

**Sadaf** (صدف) is Arabic for seashell and mother-of-pearl: a desktop *shell* made of small pieces, like pearl inlay. It joins two projects:
- **Caelestia** (*Celestial*): A heavenly, fluid, and state-of-the-art widget ecosystem with deep Material Design color schemes.
- **Impulse** (*Illogical Impulse*): Rapid, instantaneous, keybinding-driven controls for professional workflows, screen capture, OCR reading, and audio/video controls.

By blending them together, **Sadaf** offers a rich aesthetic desktop experience that never compromises on speed or productivity.

---

## 🤝 Credits & Origins

This configuration is built upon the incredible work of the open-source community. Full credit goes to:

*   🌌 **[Caelestia Shell](https://github.com/caelestia-dots/shell) & [Configs](https://github.com/caelestia-dots/caelestia)**: Created by the Caelestia team. It provides the core desktop panels, dashboard, launcher, notifications, lockscreen, widgets, and dynamic theming engine.
*   ⚡ **[End-4's illogical-impulse](https://github.com/end-4/dots-hyprland)**: Created by End-4. It serves as the foundation for the keybinding layout, OCR tools, area recorder, color pickers, and overall UX optimizations.
*   🛠️ **[Bisho](https://github.com/Bisho)**: Merged, refactored, and updated the two projects to run seamlessly as a single integrated system under Hyprland 0.55+ (Lua config format), creating a safe, update-friendly installation and update architecture.

---

## 🎨 Core Features

1. **Dynamic Theme Engine**: Material-based dynamic theme switching powered by Caelestia's color manager.
2. **Interactive Widgets**: Rich Quickshell panels, overview dashboard, customizable widgets, and media controls.
3. **Advanced Keybindings**: Clean Lua-based Hyprland binds incorporating End-4's lightning-fast workflow.
4. **Productivity Utilities**:
    - **OCR Reader**: Extract text from any part of your screen instantly via `Super+Shift+X`.
    - **Area Screen Recorder**: Record selected regions with audio capture toggles.
    - **Clipboard Manager**: Integrates `CopyQ` with keyboard navigation.
    - **Laser Pointer & Screen Annotation**: Integrated `wayscriber` support for presentations.
5. **Modern Layout Support**: Modular layout loaders (supports both vertical and horizontal panel configurations).

---

## 🛠️ Update-Friendly Architecture
Unlike traditional dotfile setups that overwrite personal modifications, **Sadaf** separates the configuration into two layers:

*   **Global Defaults** (Tracked in Git): Found in `./hyprland/.config/hypr/` and `./shell/`. These are the core templates updated by the community.
*   **User Customizations** (Ignored by Git): Kept locally in `~/.config/hypr/custom/` and `~/.config/caelestia/shell.json`. This is where you put your keyboard layouts, screen scales, custom startups, or hardware-specific scripts (e.g., custom `lights`, `mic`, or `camera` scripts).

What changed in each version is in [`CHANGELOG.md`](CHANGELOG.md); `./install.sh --version` shows yours. To use an older one, run `git checkout v2.1.0 && ./install.sh --update`, and `git checkout master` to follow updates again.

`./install.sh --doctor` looks for common problems (a second Quickshell, an old plugin, missing packages or files, broken settings, errors in the log) and prints the fix for each. It changes nothing.

`./install.sh --rollback` undoes the last update: configs and the C++ plugin go back, files you edited since then are left alone, and the last 3 updates can be undone one after another. It does not touch installed packages, files in `/etc`, or the repo itself, so the next `--update` applies the new version again.

This also happens by itself: the first start after an update is watched for 12 seconds, and if the shell dies twice in a row, the update is undone and the old version starts. A version undone this way is not installed again until there is a newer one or you confirm it in a terminal.

During an update, a file you edited is kept unless the repo version of that same file changed too. Then you are asked, or, with `--non-interactive` (what the Settings app uses), yours is kept. If you choose the repo version, yours is saved next to it as `<file>.bak-<timestamp>`. Files listed in `.updateignore` are never touched.

You can skip files from updates via `.updateignore`. The script reads from:
- `$REPO/.updateignore` — project-wide ignores
- `~/.updateignore` — your personal ignores (pressing `i` at a conflict prompt adds the absolute path here)
- `~/.config/hypr/.updateignore`, `~/.config/quickshell/.updateignore`, `~/.config/quickshell/caelestia/.updateignore`
- Patterns support gitignore syntax; absolute paths match the full target path.

---

## 🚀 Getting Started

### Prerequisites
Arch Linux or an Arch-based distribution. The installer adds `yay` when there is no AUR helper (`yay` or `paru`).

The installer (`deploy_core` in `install.sh`) covers everything the dots call:
- **Shell**: `hyprland`, `quickshell-git` (AUR), `python-pillow`, `python-numpy`, `qt6-base`, `qt6-declarative`, `qt6-wayland`, `qt6-svg`, `qt6-shadertools`, `qt6-multimedia`
- **Wayland/screencopy**: `wayland`, `wayland-protocols`, `libxkbcommon`, `libdrm`, `mesa`, `vulkan-headers`
- **Audio**: `libcava` (AUR), `aubio`, `libpulse`, `pipewire`, `pipewire-pulse`, `wireplumber`, `fftw`
  (`deploy_core` also runs `systemctl --user enable --now pipewire pipewire-pulse wireplumber` — packages alone don't start the server)
- **System**: `networkmanager`, `upower` (battery), `geoclue` (location/weather)
- **Portals**: `xdg-desktop-portal`, `xdg-desktop-portal-hyprland` (file chooser, screenshare)
- **Keyboard**: `xkeyboard-config` (layout database for the Nexus keyboard page)
- **Capture**: `grim`, `slurp`, `hyprpicker`, `hyprshot`, `tesseract`, `gpu-screen-recorder`, `swappy`
- **Clipboard/utils**: `wl-clipboard`, `cliphist`, `copyq`, `noto-fonts-emoji`, `jq`, `xdg-user-dirs`, `playerctl`, `bc`, `libxml2` (xmllint), `wtype`, `curl`, `app2unit-git` (AUR)
- **Hardware/system**: `ddcutil`, `brightnessctl`, `lm_sensors`, `networkmanager`, `libqalculate`
- **Build tools**: `cmake`, `ninja`, `pkgconf`, `git`, `spirv-tools`, `cli11`, `jemalloc`

### Quickshell screencopy note
The workspace overview, area picker, and lock-screen capture use Quickshell's
`ScreencopyView` (`Quickshell/Wayland/_Screencopy` QML module), which is compiled
into Quickshell itself — not into this repo's C++ plugin. If your installed
`quickshell-git` lacks that module (overview shows nothing), the installer
detects it and offers a source rebuild. To rebuild only Quickshell:

```bash
./install.sh --rebuild-quickshell
```

With `yay` or `paru` this rebuilds the `quickshell-git` package. Without them it
builds `~/quickshell` (override with `QUICKSHELL_SRC`) from source into
`/usr/local`, where it takes priority over the packaged one. Quickshell must also be rebuilt after every Qt minor release (ABI).

### Installation
```bash
git clone https://github.com/BeshoyEhab/sadaf.git
cd sadaf
./install.sh
```

One script (`install.sh`) covers install, update, status and plugin builds:

| Command | What it does |
| --- | --- |
| `./install.sh` | Interactive top-level menu — Install / Update / Check / Build / Quit; choose Install to enter the section-toggle installer |
| `./install.sh --install` | Full install: packages + configs + plugin |
| `./install.sh --update` | Update deployed configs (auto-detects installed sections) |
| `./install.sh --check` | Read-only status (`REPO_DIR`, `BRANCH`, `AHEAD`, `BEHIND`, `DIRTY`, `PLUGINS_STALE`); exit 0 = up to date, 1 = updates, 2 = error |
| `./install.sh --build` | Rebuild + install the C++ plugin only |

The same flags apply to every command: `--on-conflict` (ask/replace/keep/backup/new), `--backup`, `--dry-run`, `--force`, `--force-rebuild`, `--no-prune`, `--no-install`, `--non-interactive`, `--rebuild-quickshell`, `-v/--verbose`, `-h/--help`. Bare flags with no command (e.g. `./install.sh --non-interactive`) default to `--update`.

The installer will:
1. Show a top-level menu (Install / Update / Check / Build / Quit) — choose Install to enter the section-toggle installer, where Enter installs with defaults or numbers toggle sections.
2. Install core packages (`hyprland`, `quickshell-git`, tools) via pacman/AUR.
3. Deploy configs while preserving your `shell.json`, custom scripts, and any files listed in `.updateignore`.
4. Build and install the C++ QML plugin (prompts for sudo per command).

**Run as a normal user** — the script caches sudo credentials and asks for confirmation before each privileged command.

### Updating
```bash
./install.sh --update
```

`update.sh` is a compat stub that just `exec`s `install.sh`, so the deployed `~/.config/quickshell/caelestia/scripts/update.sh` symlink and the Nexus Updates page keep working unchanged.

Updates only touch sections that are installed. Files you never edited are updated quietly, and a prompt appears only when you edited a file *and* the repo version changed. That prompt shows the diff; Enter keeps your version, `t` takes the repo's (your copy is saved as `<file>.bak-<timestamp>`), `s` saves the repo copy as `<file>.new`, `i` adds the path to `~/.updateignore`, `K`/`T` apply keep/take to the rest, and `q` stops. `--force` replaces every differing file (skipping the baseline check), `--dry-run` shows what would happen, and `--on-conflict` still selects a non-interactive policy (ask/replace/keep/backup/new). At the end a summary reports added/updated/kept/taken counts.

Each deploy records the files it wrote, their mtime and their sha256 in `.deploy-manifest` inside the target directory. The hash is what lets the next update tell "you edited this" from "we deployed this" — no timestamp guessing. Manifests written by older versions carry only the mtime, which is used the same way until the next deploy adds hashes. On update, files that were deployed before but no longer exist in the repo are pruned (pass `--no-prune` to keep them); user-modified files are never pruned.

**Captive-portal system drop-ins:** install and update also apply two files from `system/` into `/etc` (requires `sudo`; skipped by `--no-install`, printed as `Would install` lines by `--dry-run`): `/etc/systemd/resolved.conf.d/10-captive-portal.conf` (`DNSOverTLS=opportunistic`, so DNS keeps working on cafe/hotel portal networks) and `/etc/NetworkManager/conf.d/30-connectivity-enabled.conf` (keeps NetworkManager's connectivity check on). To revert, delete both files and run `sudo systemctl restart systemd-resolved`, then switch the runtime property back off — it survives NetworkManager restarts, so deleting the drop-in alone is not enough: `busctl set-property org.freedesktop.NetworkManager /org/freedesktop/NetworkManager org.freedesktop.NetworkManager ConnectivityCheckEnabled b false`. Note the consequence: with the connectivity check off, NetworkManager reports `unknown`, and the shell shows the "Sign in to network" row on every network.

The Nexus settings app drives the same scripts headlessly:
- `./install.sh --check` — read-only status (`BEHIND`, `PLUGINS_STALE`, …), exit 0 = up to date
- `./install.sh --update --non-interactive` — full update, files you edited are kept, no prompts (add `--on-conflict replace` to take the repo version, with a backup)
- `./install.sh --non-interactive --no-install` — redeploy config files only (no packages, no plugin build, no sudo), always tty-free

---

## ⌨️ Common Keybindings

### Global Desktop Actions
| Key | Action |
| --- | --- |
| `Super` / `Super+Space` | Toggle App Launcher |
| `Super+D` | Toggle Dashboard |
| `Super+A` / `Super+B` / `Super+O` | Toggle Sidebar |
| `Super+I` | Toggle Nexus / Settings App |
| `Super+J` | Toggle Status Bar visibility |
| `Ctrl+Alt+Delete` | Open Session Logout Menu |
| `Ctrl+Super+R` | Restart Quickshell widgets |

### Window Management
| Key | Action |
| --- | --- |
| `Super+Q` | Close Active Window |
| `Super+F` | Fullscreen Window |
| `Super+Alt+F` | Fake Fullscreen |
| `Super+Alt+Space` | Toggle Floating Window |
| `Super+Tab` | Switch to Next Workspace |
| `Super+Shift+Tab` | Switch to Previous Workspace |

### Built-in Utilities
| Key | Action |
| --- | --- |
| `Super+Shift+S` | Take Screenshot (select area) |
| `Super+Shift+X` | Run Screenshot OCR (extracts text to clipboard) |
| `Super+Shift+A` | Google Lens Screenshot search |
| `Super+Shift+C` | Color Picker (hex to clipboard) |
| `Super+Shift+R` | Record Screen Region (video) |
| `Super+Shift+Alt+R` | Record Screen Region (video with system audio) |
| `Super+V` | Open Clipboard History |
| `Super+Period` | Open Emoji Picker |
| `Super+Shift+D` | Toggle Screen Annotation Laser (wayscriber) |
| `Super+Shift+G` | Toggle Drawing Mode (wayscriber) |

## 📄 License

Sadaf is free software under the [GNU GPL, version 3](LICENSE), like Caelestia and end-4's illogical-impulse, which it is built on. You may use, change and share it. If you share a changed version, keep it under the same license and include the source.

Some parts come from others and keep their own license, which stands in the file or beside it:

| Part | License |
| --- | --- |
| [`material-color-utilities`](shell/plugin/third_party/material-color-utilities/LICENSE) (Google) | Apache 2.0 |
| [Google Sans Flex](shell/assets/google-sans-flex/LICENSE) font | SIL Open Font License 1.1 |
| [`fzf.js`](shell/utils/scripts/fzf.js) | BSD 3-Clause |
| [`fuzzysort.js`](shell/utils/scripts/fuzzysort.js), [`done.fish`](configs/.config/fish/conf.d/done.fish) | MIT |
