#!/usr/bin/env bash
# The clipboard history: cliphist keeps it, this adds pinned entries and pasting.
# Used by services/Clipboard.qml, tested in tests/clipboard_test.sh.
#   keep                    what "wl-paste --watch" runs for every copy
#   list                    "<id><tab><text>" per entry, the pinned ones first ("pin:<file>"), in the order they were pinned
#   picture <id>            writes it to a file for showing it and prints the path
#   text <id>               all of its text
#   edit <id>               replaces it with the text on standard input
#   new                     a new entry from standard input, which also becomes the clipboard
#   copy <id>               makes it the clipboard again
#   paste <window> <id>     copies and pastes it, once that window has the focus again
#   paste-text <window> <text>   the same for a text that the history shall not keep (emojis)
#   delete|pin|unpin <id>   |   clear (keeps the pinned)   |   tidy (removes shown pictures)
set -uo pipefail
umask 077

home="${XDG_STATE_HOME:-$HOME/.local/state}/caelestia/clipboard"
shown="${XDG_RUNTIME_DIR:-/tmp}/caelestia/clipboard"
biggest=$((20 * 1024 * 1024))
mkdir -p "$home/pins"

history() {
    cliphist -config-path /dev/null -db-path "$home/history" -max-items "${CLIPBOARD_ITEMS:-200}" -preview-width 300 "$@"
}

pin_file() { printf '%s/pins/%s' "$home" "$(basename -- "${1#pin:}")"; }

content() {
    case "$1" in
        pin:*) cat -- "$(pin_file "$1")" ;;
        *) printf '%s\t' "$1" | history decode ;;
    esac
}

forget() {
    case "$1" in
        pin:*) rm -f -- "$(pin_file "$1")" ;;
        *) printf '%s\t' "$1" | history delete ;;
    esac
}

type_of() { file -b --mime-type -- "$1"; }

work_file() { mktemp "$home/.new.XXXXXX"; }

# Text from standard input; nothing or only spaces changes nothing
written() {
    new=$(work_file)
    cat > "$new"
    grep -q '[^[:space:]]' "$new" || { rm -f "$new"; exit 1; }
}

newest() { history list | head -n 1 | cut -f1; }

copy() {
    local new type
    new=$(work_file)
    content "$1" > "$new" && [[ -s "$new" ]] || { rm -f "$new"; return 1; }
    type=$(type_of "$new")
    [[ "$type" == image/* ]] || type=text/plain
    # It stays in the background to hand the content out, so it must not hold on to our output
    wl-copy --type "$type" < "$new" >/dev/null 2>&1
    rm -f "$new"
    [[ "$type" == image/* ]] && kind=picture || kind=text
}

# Presses V with the given keys in one window. By Hyprland and not wtype: that brings a keyboard of its
# own on which V is where Escape is, so Ctrl+Shift+V started what Ctrl+Shift+Escape is bound to.
# 55 is the place of the V key, whatever the layout.
press() {
    [[ "$(hyprctl dispatch "hl.dsp.send_shortcut({ mods = \"$1\", key = \"code:55\", window = \"address:$2\" })")" == ok ]] ||
        hyprctl dispatch sendshortcut "$1, code:55, address:$2" >/dev/null # Hyprland without Lua
    resend_layout
}

# Hyprland tells the window that the first layout is on while it sends keys, and never takes that back.
# Setting the layout that is on already makes it send the real one.
resend_layout() {
    local layout
    layout=$(hyprctl devices -j 2>/dev/null | jq -r 'first(.keyboards[] | select(.main) | .active_layout_index) // empty')
    [[ -z "$layout" ]] || hyprctl switchxkblayout all "$layout" >/dev/null
}

# Pastes into that window, and never into another than the one it was opened from
paste_into() {
    [[ -n "$1" ]] || exit 0
    local now program
    for _ in {1..40}; do
        now=$(hyprctl activewindow -j 2>/dev/null)
        [[ "$(jq -r '.address // empty' <<< "$now")" == "$1" ]] && break
        now=""
        sleep 0.025
    done
    [[ -n "$now" ]] || exit 3
    # In a terminal Ctrl+V means something else. Its name, because its class can be anything.
    program=$(cat "/proc/$(jq -r '.pid' <<< "$now")/comm" 2>/dev/null)
    sleep 0.05
    case "$kind:$program" in
        text:kitty | text:foot* | text:alacritty | text:ghostty | text:wezterm* | text:konsole | text:gnome-terminal* | text:kgx | text:ptyxis* | text:xfce4-terminal)
            press "CTRL SHIFT" "$1" ;;
        *) press CTRL "$1" ;;
    esac
}

case "${1:-}" in
    keep)
        cat > /dev/null
        [[ "${CLIPBOARD_STATE:-data}" == data ]] || exit 0
        types=$(wl-paste --list-types 2>/dev/null) || exit 0
        # What a password manager marks as secret
        grep -qi "passwordManagerHint" <<< "$types" && exit 0
        # A picture from a browser comes with HTML around it, text from an office program with a picture
        type=$(grep -m1 -E '^(text/plain;charset=utf-8|UTF8_STRING)$' <<< "$types" || grep -m1 -E '^(text/plain|STRING|TEXT)' <<< "$types" ||
            grep -m1 -x 'image/png' <<< "$types" || grep -m1 '^image/' <<< "$types") || exit 0
        new=$(work_file)
        trap 'rm -f "$new"' EXIT
        wl-paste --no-newline --type "$type" 2>/dev/null | head -c $((biggest + 1)) > "$new"
        size=$(stat -c %s "$new")
        ((size > 0 && size <= biggest)) || exit 0
        for pin in "$home"/pins/*; do
            cmp -s "$pin" "$new" && exit 0
        done
        history store < "$new"
        ;;
    list)
        while IFS= read -r pin; do
            [[ -n "$pin" ]] || continue
            type=$(type_of "$home/pins/$pin")
            if [[ "$type" == image/* ]]; then
                printf 'pin:%s\t[[ binary data %s ]]\n' "$pin" "${type#image/}"
            else
                printf 'pin:%s\t%s\n' "$pin" "$(head -c 1200 -- "$home/pins/$pin" | tr -s '[:space:]' ' ')"
            fi
        done < <(ls -1 "$home/pins") # Named after the time: the last pinned is the last
        history list
        ;;
    picture)
        mkdir -p "$shown"
        file="$shown/$(basename -- "${2#pin:}")"
        if [[ ! -s "$file" ]]; then
            # Whole or not at all: another call may look for it in the meantime
            new=$(mktemp "$shown/.new.XXXXXX")
            trap 'rm -f "$new"' EXIT
            content "$2" > "$new" && [[ -s "$new" ]] && mv -- "$new" "$file" || exit 1
        fi
        printf '%s\n' "$file"
        ;;
    text) content "$2" ;;
    edit)
        written
        if [[ "$2" == pin:* ]]; then
            if [[ -e "$(pin_file "$2")" ]]; then mv -- "$new" "$(pin_file "$2")"; else rm -f "$new"; fi
            exit 0
        fi
        current=$(newest)
        forget "$2"
        history store < "$new"
        rm -f "$new"
        # What was copied last is the clipboard itself: pasting must give the new text
        [[ "$current" != "$2" ]] || copy "$(newest)"
        ;;
    new)
        written
        history store < "$new"
        rm -f "$new"
        copy "$(newest)"
        ;;
    copy) copy "$2" ;;
    paste) copy "$3" && paste_into "$2" ;;
    paste-text)
        [[ -n "${3:-}" ]] || exit 1
        # Marked like a secret, which keeps it out of every clipboard history
        printf '%s' "$3" | wl-copy --sensitive --type text/plain >/dev/null 2>&1 ||
            printf '%s' "$3" | wl-copy --type text/plain >/dev/null 2>&1 # Before wl-clipboard 2.3
        kind=text
        paste_into "$2"
        ;;
    delete) forget "$2" ;;
    pin)
        new=$(work_file)
        if content "$2" > "$new" && [[ -s "$new" ]]; then
            mv -- "$new" "$home/pins/$(date +%s%N)" && forget "$2"
        else
            rm -f "$new"
            exit 1
        fi
        ;;
    unpin) content "$2" | history store && forget "$2" ;;
    clear) history wipe ;;
    tidy) rm -rf -- "$shown" ;;
    *)
        echo "usage: clipboard.sh keep|list|picture|text|edit|new|copy|paste|paste-text|delete|pin|unpin|clear|tidy" >&2
        exit 2
        ;;
esac
