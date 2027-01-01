#!/usr/bin/env bash
# Sadaf test runner
# Run all test suites, exit 1 if any fail.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { echo -e "  \033[0;32mPASS\033[0m $1"; ((++PASS)); }
fail() { echo -e "  \033[0;31mFAIL\033[0m $1"; ((++FAIL)); }

test_suite() {
    local name="$1" script="$2"
    echo ""
    echo "═══ $name ═══"
    if bash "$script"; then
        pass "$name"
    else
        fail "$name"
    fi
}

# Opt-in LIVE tests: they drive the running shell and compositor, so they are
# never run from here (script_safety_test.sh fails on any other omission).
OPT_IN_SUITES=(
    displays_e2e_test.sh   # DISPLAYS_E2E=1 bash tests/displays_e2e_test.sh
    layout_editor_e2e.sh   # LAYOUT_E2E=1 bash tests/layout_editor_e2e.sh
)

# Suites that run install.sh for real against a scratch HOME. Keep it away from
# the live session (hyprctl reload, systemctl --user), from this checkout's git
# state (--update stashes and pulls) and from a plugin build (cmake).
test_suite_sandboxed() {
    local name="$1" script="$2" shim
    shim="$(mktemp -d)"
    cat > "$shim/git" <<SHIM
#!/usr/bin/env bash
for a in "\$@"; do
    case "\$a" in fetch|pull|stash|ls-remote) exit 0 ;; esac
done
exec "$(command -v git)" "\$@"
SHIM
    printf '#!/usr/bin/env bash\nexit 1\n' > "$shim/cmake"
    cp "$shim/cmake" "$shim/pkexec"   # never pop up a password window
    chmod +x "$shim/git" "$shim/cmake" "$shim/pkexec"
    echo ""
    echo "═══ $name ═══"
    if env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u XDG_RUNTIME_DIR -u DBUS_SESSION_BUS_ADDRESS \
        -u XDG_CONFIG_HOME -u XDG_STATE_HOME -u XDG_DATA_HOME \
        PATH="$shim:$PATH" bash "$script"; then
        pass "$name"
    else
        fail "$name"
    fi
    rm -rf "$shim"
}

cd "$REPO_DIR"

test_suite "install_test" "tests/install_test.sh"
test_suite "qml_test"     "tests/qml_test.sh"
test_suite "qml_cliprect_test" "tests/qml_cliprect_test.sh"
test_suite "qml_icons_test" "tests/qml_icons_test.sh"
test_suite "ram_cpu_test" "tests/qml_ram_cpu_test.sh"
test_suite "widget_test"  "tests/widget_test.sh"
test_suite "least_busy_region_test" "tests/python_least_busy_region_test.sh"
test_suite "captive_portal_probe_test" "tests/captive_portal_probe_test.sh"
test_suite "qml_captive_portal_test" "tests/qml_captive_portal_test.sh"
test_suite "qml_kblayout_test" "tests/qml_kblayout_test.sh"
test_suite "captive_portal_launch_fallback_test" "tests/captive_portal_launch_fallback_test.sh"
test_suite "display_math_test" "tests/display_math_test.sh"
test_suite "keybinds_parse_test" "tests/keybinds_parse_test.sh"
test_suite "overview_math_test" "tests/overview_math_test.sh"
test_suite "hidden_windows_test" "tests/hidden_windows_test.sh"
test_suite "launcher_preview_test" "tests/launcher_preview_test.sh"
test_suite "clock_position_test" "tests/clock_position_test.sh"
test_suite "clock_colours_test" "tests/clock_colours_test.sh"
test_suite "clock_settings_test" "tests/clock_settings_test.sh"
test_suite "qml_clock_bindings_test" "tests/qml_clock_bindings_test.sh"
test_suite "qml_config_scope_test" "tests/qml_config_scope_test.sh"
test_suite "widget_registry_test" "tests/widget_registry_test.sh"
test_suite "layout_config_test" "tests/layout_config_test.sh"
test_suite "layout_schema_test" "tests/layout_schema_test.sh"
test_suite "layout_edit_math_test" "tests/layout_edit_math_test.sh"
test_suite "layout_service_test" "tests/layout_service_test.sh"
test_suite "layout_editor_test" "tests/layout_editor_test.sh"
test_suite "popover_broker_test" "tests/popover_broker_test.sh"
test_suite "surface_window_test" "tests/surface_window_test.sh"
test_suite "surface_panel_test" "tests/surface_panel_test.sh"
test_suite "frame_slot_test" "tests/frame_slot_test.sh"
test_suite "popover_surface_test" "tests/popover_surface_test.sh"
test_suite "upstream_ports_test" "tests/upstream_ports_test.sh"
test_suite "hyprland_config_test" "tests/hyprland_config_test.sh"
test_suite "prelock_dim_math_test" "tests/prelock_dim_math_test.sh"
test_suite "prelock_dim_qml_test" "tests/prelock_dim_qml_test.sh"
test_suite "cpp_gpu_cache_test" "tests/cpp_gpu_cache_test.sh"
test_suite "cpp_lyrics_notify_test" "tests/cpp_lyrics_notify_test.sh"
test_suite "cpp_proc_parsing_test" "tests/cpp_proc_parsing_test.sh"
test_suite "cpp_visualiser_gpu_test" "tests/cpp_visualiser_gpu_test.sh"
test_suite "qml_alpha_cleanup_test" "tests/qml_alpha_cleanup_test.sh"
test_suite "qml_duration_helper_test" "tests/qml_duration_helper_test.sh"
test_suite "qml_percent_helper_test" "tests/qml_percent_helper_test.sh"
test_suite "qml_eco_powersaver_test" "tests/qml_eco_powersaver_test.sh"
test_suite "qml_idle_timers_test" "tests/qml_idle_timers_test.sh"
test_suite "remaining_batch_test" "tests/remaining_batch_test.sh"
test_suite "script_safety_test" "tests/script_safety_test.sh"
test_suite "workspace_keys_test" "tests/workspace_keys_test.sh"
test_suite "qml_log_errors_test" "tests/qml_log_errors_test.sh"
test_suite_sandboxed "setup_scripts_test" "tests/setup_scripts_test.sh"
test_suite_sandboxed "e2e_deploy_test" "tests/e2e_deploy_test.sh"
test_suite_sandboxed "rollback_test" "tests/rollback_test.sh"
test_suite_sandboxed "doctor_test" "tests/doctor_test.sh"
test_suite "settings_update_test" "tests/settings_update_test.sh"
test_suite "auto_merge_test" "tests/auto_merge_test.sh"
test_suite "password_window_test" "tests/password_window_test.sh"
test_suite "env_reload_test" "tests/env_reload_test.sh"
test_suite "cpp_noise_gate_test" "tests/cpp_noise_gate_test.sh"
test_suite "launcher_found_test" "tests/launcher_found_test.sh"
test_suite "launcher_speed_test" "tests/launcher_speed_test.sh"
test_suite "other_layout_test" "tests/other_layout_test.sh"
test_suite "qml_icon_hints_test" "tests/qml_icon_hints_test.sh"
test_suite "qml_spoken_names_test" "tests/qml_spoken_names_test.sh"
test_suite "auto_undo_test" "tests/auto_undo_test.sh"
test_suite "focus_timer_test" "tests/focus_timer_test.sh"
test_suite "notif_rules_test" "tests/notif_rules_test.sh"
test_suite "notif_history_test" "tests/notif_history_test.sh"
test_suite "card_order_test" "tests/card_order_test.sh"
test_suite "app_groups_test" "tests/app_groups_test.sh"
test_suite "app_streams_test" "tests/app_streams_test.sh"
test_suite "clip_rows_test" "tests/clip_rows_test.sh"
test_suite "emoji_rows_test" "tests/emoji_rows_test.sh"
test_suite "emote_recent_test" "tests/emote_recent_test.sh"
test_suite "clipboard_test" "tests/clipboard_test.sh"
test_suite "in_use_test" "tests/in_use_test.sh"
test_suite "drawer_places_test" "tests/drawer_places_test.sh"
test_suite "dash_flow_test" "tests/dash_flow_test.sh"
test_suite "panel_sizes_test" "tests/panel_sizes_test.sh"
test_suite "nearest_icon_test" "tests/nearest_icon_test.sh"
test_suite "looks_test" "tests/looks_test.sh"
test_suite "lazy_settings_test" "tests/lazy_settings_test.sh"
test_suite "mouse_mask_test" "tests/mouse_mask_test.sh"
test_suite "scrolling_test" "tests/scrolling_test.sh"
test_suite "dnd_mute_test" "tests/dnd_mute_test.sh"
test_suite "settings_search_test" "tests/settings_search_test.sh"
test_suite "night_light_test" "tests/night_light_test.sh"
test_suite "battery_limit_test" "tests/battery_limit_test.sh"
test_suite "plugins_test" "tests/plugins_test.sh"
test_suite "video_wallpaper_test" "tests/video_wallpaper_test.sh"
test_suite "wifi_connect_test" "tests/wifi_connect_test.sh"
test_suite "release_test" "tests/release_test.sh"
test_suite "command_test" "tests/command_test.sh"
test_suite "qml_lint_test" "tests/qml_lint_test.sh"
test_suite "plugin_load_test" "tests/plugin_load_test.sh"
test_suite "shell_start_test" "tests/shell_start_test.sh"
test_suite "shell_windows_test" "tests/shell_windows_test.sh"
test_suite "shell_looks_test" "tests/shell_looks_test.sh"

echo ""
echo "═══════════════════════════════════════════"
echo "Results: $PASS passed, $FAIL failed"
echo "═══════════════════════════════════════════"
[[ $FAIL -eq 0 ]]
