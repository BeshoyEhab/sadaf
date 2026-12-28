-- Environment variables

local home_dir = os.getenv("HOME")

-- Wayland
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")

-- XDG: user config first, then system
hl.env("XDG_CONFIG_DIRS", home_dir .. "/.config:/etc/xdg")

-- Applications
-- Every reload runs this again with the result of the last time, so each folder
-- goes in once; otherwise the list grows and every app searches it repeatedly.
local data_dirs, seen = {}, {}
for dir in (home_dir .. "/.local/share/flatpak/exports/share:/var/lib/flatpak/exports/share:/usr/local/share:/usr/share:"
    .. (os.getenv("XDG_DATA_DIRS") or "")):gmatch("[^:]+") do
    local key = dir:gsub("(.)/+$", "%1")
    if not seen[key] then
        seen[key] = true
        data_dirs[#data_dirs + 1] = dir
    end
end
hl.env("XDG_DATA_DIRS", table.concat(data_dirs, ":"))

-- Themes (KDE integration, not qt6ct)
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "kde")
hl.env("XDG_MENU_PREFIX", "plasma-")
hl.env("QT_STYLE_OVERRIDE", "kvantum")

-- Cursor theme
hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE", "24")

-- Virtual environment
hl.env("CELESTIMPULSE_VIRTUAL_ENV", home_dir .. "/.local/state/quickshell/.venv")

-- Firefox/Wayland override
hl.env("MOZ_ENABLE_WAYLAND", "1")

-- Java AWT override
hl.env("JAVA_TOOL_OPTIONS", "-Xmx2g")

-- Quickshell's allocator (jemalloc) keeps freed memory until its threads are
-- busy again. A background thread hands it back: about 55 MB less after a
-- wallpaper change. It is read at process start, so shell.qml cannot set it.
hl.env("MALLOC_CONF", "background_thread:true")
