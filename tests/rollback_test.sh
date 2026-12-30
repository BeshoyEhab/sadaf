#!/usr/bin/env bash
# install.sh --rollback: undo the last update without losing later edits.
# Runs copies of install.sh against scratch HOMEs; never the real one.
SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0; FAIL=0
ok()  { echo "  PASS $1"; PASS=$((PASS+1)); }
bad() { echo "  FAIL $1"; FAIL=$((FAIL+1)); }
check() { if [[ "$2" == "$3" ]]; then ok "$1"; else bad "$1 (want '$3', got '$2')"; fi; }
unset WAYLAND_DISPLAY DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_STATE_HOME XDG_CONFIG_HOME

T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
BIN="$T/bin"; mkdir -p "$BIN"
printf '#!/usr/bin/env bash\nexit 0\n' > "$BIN/git"
cp "$BIN/git" "$BIN/hyprctl"; cp "$BIN/git" "$BIN/systemctl"
printf '#!/usr/bin/env bash\necho "$*" >> "%s/asked"\nexit 1\n' "$T" > "$BIN/pkexec"
# sudo passes through, or refuses like a cancelled password window
printf '#!/usr/bin/env bash\n[[ -e "%s/deny" ]] && exit 1\n[[ "$1" == -n ]] && shift\nexec "$@"\n' "$T" > "$BIN/sudo"
chmod +x "$BIN"/*

setup() { # fresh repo + HOME with v1 deployed
    R="$T/$1/repo"; H="$T/$1/home"; Q="$H/.config/quickshell/caelestia"
    mkdir -p "$R/.git" "$R/shell/modules" "$R/shell/plugin/src" "$R/build" "$R/hyprland/.config/hypr/hyprland" "$Q" "$H/.config/hypr/hyprland"
    touch "$R/build/.plugin_build_stamp"
    cp "$SCRIPTS_DIR"/{install,update}.sh "$R/"
    local f; for f in changed gone edited; do echo "$f-v1" > "$R/shell/modules/$f.qml"; done
    echo "hypr-v1" > "$R/hyprland/.config/hypr/hyprland/a.lua"
    run --update
}
run() { OUT=$(HOME="$H" PATH="$BIN:$PATH" PLUGIN_DIR="$T/plugins" "$R/install.sh" "$@" --non-interactive --no-install 2>&1 </dev/null); RC=$?; }
to_v2() {
    echo "changed-v2" > "$R/shell/modules/changed.qml"; echo "edited-v2" > "$R/shell/modules/edited.qml"
    echo "added-v2" > "$R/shell/modules/added.qml"; rm "$R/shell/modules/gone.qml"
    echo "hypr-v2" > "$R/hyprland/.config/hypr/hyprland/a.lua"
    run --update
}
get() { cat "$1" 2>/dev/null || echo "(none)"; }

t_undoes_update() {
    setup undo; to_v2
    check "update applied" "$(get "$Q/modules/changed.qml") $(get "$Q/modules/added.qml") $(get "$Q/modules/gone.qml")" "changed-v2 added-v2 (none)"
    echo "my edit" > "$Q/modules/edited.qml"
    run --rollback
    check "rollback succeeds" "$RC" 0
    check "changed file is back" "$(get "$Q/modules/changed.qml")" "changed-v1"
    check "deleted file is back" "$(get "$Q/modules/gone.qml")" "gone-v1"
    check "added file is removed" "$(get "$Q/modules/added.qml")" "(none)"
    check "every section is covered" "$(get "$H/.config/hypr/hyprland/a.lua")" "hypr-v1"
    check "an edit made since is kept" "$(get "$Q/modules/edited.qml")" "my edit"
    grep -q "Keeping.*edited.qml" <<<"$OUT" && ok "the kept edit is reported" || bad "the kept edit is reported"
    [[ ! -e "$R/build/.plugin_build_stamp" ]] && bad "plugin stamp must stay when no plugin was restored" || ok "plugin stamp untouched"
    run --update
    check "updating again reapplies" "$(get "$Q/modules/changed.qml") $(get "$Q/modules/added.qml") $(get "$Q/modules/gone.qml")" "changed-v2 added-v2 (none)"
    check "and still keeps the edit" "$(get "$Q/modules/edited.qml")" "my edit"
}

t_command() { # "sadaf" in ~/.local/bin
    local bin; setup command; bin="$H/.local/bin/sadaf"
    check "no command before there is one" "$(get "$bin")" "(none)"
    mkdir -p "$R/shell/scripts"; printf '#!/bin/sh\necho "it works $*"\n' > "$R/shell/scripts/sadaf"; chmod +x "$R/shell/scripts/sadaf"
    run --update
    check "the update installs the command" "$(HOME="$H" "$bin" a b 2>&1)" "it works a b"
    run --rollback
    check "rollback removes it" "$(get "$bin")" "(none)"
    mkdir -p "$H/.local/bin"; echo "mine" > "$bin"; run --update
    check "somebody else's command stays" "$(get "$bin")" "mine"
}

t_dry_run() {
    setup dry; to_v2; run --rollback --dry-run
    check "dry run changes nothing" "$(get "$Q/modules/changed.qml") $(get "$Q/modules/added.qml")" "changed-v2 added-v2"
    grep -q "Would restore.*changed.qml" <<<"$OUT" && ok "dry run lists files" || bad "dry run lists files (got: $OUT)"
    run --rollback
    check "the journal survives a dry run" "$(get "$Q/modules/changed.qml")" "changed-v1"
}

t_nothing_to_undo() {
    setup none; rm -rf "$H/.local/state/caelestia/rollback"; run --rollback
    check "no journal: exit 1" "$RC" 1
    local before; before=$(find "$H/.config" -type f | wc -l); run --update; run --update
    check "an update that changes nothing leaves no journal" "$(find "$H/.local/state/caelestia/rollback" -name journal 2>/dev/null | wc -l)" 0
    check "and no files" "$(find "$H/.config" -type f | wc -l)" "$before"
}

t_steps_back_and_keeps_three() {
    setup steps; local v
    for v in 2 3 4 5; do echo "changed-v$v" > "$R/shell/modules/changed.qml"; run --update; done
    check "three updates are kept" "$(find "$H/.local/state/caelestia/rollback" -name journal | wc -l)" 3
    run --rollback; run --rollback
    check "each rollback goes one step further" "$(get "$Q/modules/changed.qml")" "changed-v3"
}

t_plugin() {
    setup plugin; mkdir -p "$T/plugins/Caelestia/lib" "$T/plugins/M3Shapes" "$T/plugins/Other"
    echo old > "$T/plugins/Caelestia/lib/a.so"; echo old > "$T/plugins/M3Shapes/m.so"; echo other > "$T/plugins/Other/o"
    to_v2
    (   export HOME="$H" PATH="$BIN:$PATH" PLUGIN_DIR="$T/plugins"
        CI_TEST=true source "$R/install.sh"; set +e; DRY_RUN=false NON_INTERACTIVE=true
        journal_begin; journal_plugin; journal_finish ) >/dev/null 2>&1
    echo new > "$T/plugins/Caelestia/lib/a.so"; echo new > "$T/plugins/Caelestia/lib/new.so"
    touch "$T/deny"; run --rollback; rm "$T/deny"
    check "cancelled password: fails" "$RC" 1
    check "cancelled password: plugin as it was" "$(get "$T/plugins/Caelestia/lib/a.so")" new
    run --rollback
    check "plugin is back" "$(get "$T/plugins/Caelestia/lib/a.so") $(get "$T/plugins/M3Shapes/m.so")" "old old"
    check "newer plugin files are gone" "$(get "$T/plugins/Caelestia/lib/new.so")" "(none)"
    check "other modules are untouched" "$(get "$T/plugins/Other/o") $(ls -A "$T/plugins" | wc -l)" "other 3"
    [[ ! -e "$R/build/.plugin_build_stamp" ]] && ok "the next update rebuilds the plugin" || bad "the next update rebuilds the plugin"
}

t_similar_names() { # "config" must be saved although "config.fish" already was
    setup names; echo old > "$H/config"; echo old > "$H/config.fish"; echo new > "$T/new"
    (   export HOME="$H" PATH="$BIN:$PATH" PLUGIN_DIR="$T/none"
        CI_TEST=true source "$R/install.sh"; set +e; DRY_RUN=false
        journal_begin
        for f in config.fish config; do journal_file "$H/$f" "$T/new"; cp "$T/new" "$H/$f"; done
        journal_finish ) >/dev/null 2>&1
    run --rollback
    check "files with similar names are both restored" "$(get "$H/config") $(get "$H/config.fish")" "old old"
}

t_resumes_after_interruption() {
    setup resume; to_v2; echo "changed-v1" > "$Q/modules/changed.qml"   # already restored by a run that died
    run --rollback
    grep -q "Keeping" <<<"$OUT" && bad "a file already restored is not called an edit" || ok "a file already restored is not called an edit"
    check "the rest is restored" "$(get "$Q/modules/gone.qml") $(get "$Q/modules/added.qml")" "gone-v1 (none)"
}

t_undoes_update; t_command; t_similar_names; t_resumes_after_interruption; t_dry_run; t_nothing_to_undo; t_steps_back_and_keeps_three; t_plugin
[[ ! -e "$T/asked" ]] && ok "no password window" || bad "no password window"
echo "RESULT: $PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]
