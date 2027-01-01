#!/usr/bin/env bash
# Starts the window that asks for a password, for updates from Settings and other programs. It is not
# switched on by its package. A moment later, because custom/execs.lua may start another one, and only
# one can be there.
sleep "${1:-3}"
pgrep -u "$(id -u)" -f 'polkit.*agent|polkit-(gnome|kde|mate)' >/dev/null && exit 0
exec systemctl --user start hyprpolkitagent.service
