hl.on("hyprland.start", function()
	-- 1. Environment first (portals, polkit, etc. depend on it)
	hl.exec_cmd(
		"systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE DISPLAY PATH"
			.. " && dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE DISPLAY"
			.. " && systemctl --user restart xdg-desktop-portal-hyprland xdg-desktop-portal"
	)

	-- 2. Shell (bar, launcher, lock, notifications, wallpaper)
	-- The script undoes an update that does not start. Without it (only the
	-- Hyprland config installed), start the shell directly.
	hl.exec_cmd("s=~/.config/quickshell/$qsConfig/scripts/start_shell.sh; if [ -x $s ]; then $s; else qs -c $qsConfig -n -d; fi")

	-- 3. Keyring and idle
	-- hypridle only re-locks after resume; the shell owns the idle timeouts
	-- (Settings > Screen lock).
	hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")
	hl.exec_cmd("hypridle")
	-- The window that asks for a password
	hl.exec_cmd("~/.config/hypr/hyprland/scripts/password_window.sh")

	-- 4. Video wallpapers
	-- mpvpaper is a separate process, so ask the shell to reconcile once the
	-- monitors exist. Covers the login race where the shell starts too early.
	hl.exec_cmd("sleep 8 && qs -c $qsConfig ipc call videoWallpaper restore")

	-- 5. Tools chosen in Settings > Plugins. Later than custom/execs.lua, so a
	-- tool started there is already running and is left alone.
	hl.exec_cmd("sleep 6 && ~/.config/quickshell/$qsConfig/scripts/plugins.sh login-run")

	-- 6. Cursor
	hl.exec_cmd("hyprctl setcursor Bibata-Modern-Classic 24")
end)
