#!/usr/bin/env bash
# Sadaf Installer
# Interactive installer with 3 optional config sections
set -euo pipefail

# Through the link in the shell's scripts folder, which Settings runs
REPO_DIR="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
ORIG_ARGS=("$@")       # replayed when an update pulls a newer installer

# ── Options ───────────────────────────────────────────────────────────────────
MODE=""                # install | update | check | build | rollback | doctor | version | menu ("" → resolve later)
ON_CONFLICT="ask"
ON_CONFLICT_USER=false # true when --on-conflict was passed
BACKUP=false
DRY_RUN=false
FORCE=false
NON_INTERACTIVE=false
NO_INSTALL=false
NO_INSTALL_USER=false   # true only when the USER passed --no-install (spec §4)
VERBOSE=false
REBUILD_QS=false
NO_PRUNE=false
FORCE_REBUILD=false
BUILD_CMD=false        # true when --build given as a command
UPDATE_QUIET=false     # true inside cmd_update's deploy bracket (no skip-log noise)

show_usage() {
    cat <<EOF
${BOLD}Usage:${NC} $(basename "$0") [COMMAND] [OPTIONS]

Commands (default with no command + no flags: interactive menu):
  ${CYAN}--install${NC}   Full install: packages + configs + plugin
  ${CYAN}--update${NC}    Update deployed configs (auto-detects installed sections)
  ${CYAN}--check${NC}     Read-only status (prints REPO_DIR/BRANCH/AHEAD/BEHIND/DIRTY/PLUGINS_STALE;
                 exit 0 = up to date, 1 = updates, 2 = error)
  ${CYAN}--build${NC}     Rebuild + install the C++ plugin only
  ${CYAN}--version${NC}   Show the version in this folder
  ${CYAN}--doctor${NC}    Look for problems and say how to fix them; changes nothing
  ${CYAN}--rollback${NC}  Undo the last update (the last 3 are kept); files you edited
                 since then are left alone

Options:
  ${CYAN}--on-conflict${NC} <m>  ask (default) | replace | keep | backup | new
  ${CYAN}--backup${NC}           Timestamped backup of targets before deploy
  ${CYAN}--dry-run${NC}          Print actions; change nothing (not even manifests)
  ${CYAN}--force${NC}            Skip mtime check; replace differing files
  ${CYAN}--force-rebuild${NC}    Clean-build the plugin (wipes build dir)
  ${CYAN}--no-prune${NC}         Never delete stale deployed files
  ${CYAN}--no-install${NC}       Skip packages + plugin build (configs only)
  ${CYAN}--non-interactive${NC}  No prompts; implies --on-conflict keep
  ${CYAN}--rebuild-quickshell${NC} Rebuild Quickshell for the current Qt (alone: only that;
                       with a command: after it)
  ${CYAN}-v, --verbose${NC}      Show real command output
  ${CYAN}-h, --help${NC}         Show this help

Bare flags with no command default to --update
(--no-install alone → --install; no flags → interactive menu).
EOF
    exit 0
}

parse_args() {
    local cmd_seen=false flag_seen=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --install)           MODE="install"; cmd_seen=true; shift ;;
            --update)            MODE="update"; cmd_seen=true; shift ;;
            --check)             MODE="check"; cmd_seen=true; shift ;;
            --build)             BUILD_CMD=true; if [[ "$cmd_seen" == false ]]; then MODE="build"; fi; cmd_seen=true; shift ;;
            --version)           MODE="version"; cmd_seen=true; shift ;;
            --doctor)            MODE="doctor"; cmd_seen=true; shift ;;
            --rollback)          MODE="rollback"; cmd_seen=true; shift ;;
            --on-conflict)       [[ $# -ge 2 ]] || usage_err "--on-conflict needs a value: ask|replace|keep|backup|new"
                                 ON_CONFLICT="$2"; ON_CONFLICT_USER=true; flag_seen=true; shift 2 ;;
            --on-conflict=*)     ON_CONFLICT="${1#*=}"; ON_CONFLICT_USER=true; flag_seen=true; shift ;;
            --backup)            BACKUP=true; flag_seen=true; shift ;;
            --dry-run)           DRY_RUN=true; flag_seen=true; shift ;;
            --force)             FORCE=true; flag_seen=true; shift ;;
            --force-rebuild)     FORCE_REBUILD=true; flag_seen=true; shift ;;
            --no-prune)          NO_PRUNE=true; flag_seen=true; shift ;;
            --no-install)        NO_INSTALL=true; NO_INSTALL_USER=true; flag_seen=true; shift ;;
            --non-interactive)   NON_INTERACTIVE=true; flag_seen=true; shift ;;
            --rebuild-quickshell) REBUILD_QS=true; shift ;;
            -v|--verbose)        VERBOSE=true; flag_seen=true; shift ;;
            -h|--help)           show_usage ;;
            *)                   usage_err "Unknown option: $1 (see --help)" ;;
        esac
    done
    # Bare flags (old update.sh dialect) default to update mode — except
    # --no-install, which spec §4 pins to headless configs-only install.
    if [[ -z "$MODE" ]]; then
        if [[ "$cmd_seen" == true ]]; then
            MODE="menu"   # unreachable; cmd_seen implies MODE set
        elif [[ "$NO_INSTALL_USER" == true ]]; then
            MODE="install"
        elif [[ "$REBUILD_QS" == true && "$BACKUP$FORCE$NO_PRUNE$ON_CONFLICT_USER" != *true* ]]; then
            MODE="quickshell"
        elif [[ "$flag_seen" == true ]]; then
            MODE="update"
        else
            MODE="menu"
        fi
    fi
    # Nobody to ask (e.g. the Settings app): never replace a file you edited.
    if [[ "$NON_INTERACTIVE" == true && "$ON_CONFLICT_USER" == false ]]; then
        ON_CONFLICT="keep"
    fi
    case "$ON_CONFLICT" in
        ask|replace|keep|backup|new) ;;
        *) usage_err "Invalid --on-conflict: $ON_CONFLICT" ;;
    esac
}

# ── Colors ────────────────────────────────────────────────────────────────────
if [[ -t 1 ]] && command -v tput &>/dev/null && [[ "$(tput colors 2>/dev/null)" -ge 8 ]]; then
    HAS_COLOR=true
else
    HAS_COLOR=false
fi

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'
if [[ "$HAS_COLOR" == false ]]; then
    RED=""; GREEN=""; YELLOW=""; BLUE=""; CYAN=""; BOLD=""; NC=""
fi

c_red()    { $HAS_COLOR && echo -e "${RED}$*${NC}" || echo "$*"; }
c_green()  { $HAS_COLOR && echo -e "${GREEN}$*${NC}" || echo "$*"; }
c_yellow() { $HAS_COLOR && echo -e "${YELLOW}$*${NC}" || echo "$*"; }
c_blue()   { $HAS_COLOR && echo -e "${BLUE}$*${NC}" || echo "$*"; }
c_cyan()   { $HAS_COLOR && echo -e "${CYAN}$*${NC}" || echo "$*"; }
c_bold()   { $HAS_COLOR && echo -e "${BOLD}$*${NC}" || echo "$*"; }

# ── Logging ───────────────────────────────────────────────────────────────────
log()   { echo -e "${GREEN}[+]${NC} $1"; }
warn()  { echo -e "${YELLOW}[!]${NC} $1"; }
err()   { echo -e "${RED}[x]${NC} $1"; exit 1; }
usage_err() { echo -e "${RED}[x]${NC} $1" >&2; exit 2; }
has_tty() { { : </dev/tty; } 2>/dev/null; }

# Started by a program (Settings) that reads our output: deploying the shell
# makes it reload and drop the pipe. Under set -e the next echo would then stop
# the update halfway, so let a helper that does not mind own the pipe.
survive_lost_output() {
    [[ -z "${CAELESTIA_RELAY:-}" && -p /dev/stdout ]] && ! has_tty || return 0
    export CAELESTIA_RELAY=1
    local same=false
    [[ /proc/self/fd/1 -ef /proc/self/fd/2 ]] && same=true
    # shellcheck disable=SC2261
    exec > >(trap '' PIPE; while IFS= read -r l || [[ -n "$l" ]]; do printf '%s\n' "$l" 2>/dev/null || :; done)
    if [[ "$same" == true ]]; then exec 2>&1; fi
}
vlog()  { if [[ "$VERBOSE" == true ]]; then echo -e "${CYAN}    $1${NC}"; fi; }
# Divert a stream to /dev/null when NOT verbose; otherwise keep it live.
vfd()   { [[ "$VERBOSE" == false ]] && echo "/dev/null" || echo "/dev/stderr"; }

# ── Progress indicator: keeps non-verbose installs from feeling dead ──────────
spin() { # $1=pid $2=label → returns the process's exit status
    local pid="$1" label="$2" i=0 rc=0
    local frames=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏')
    if [[ -t 2 ]]; then
        while kill -0 "$pid" 2>/dev/null; do
            i=$(( (i + 1) % ${#frames[@]} ))
            printf '  %b%s%b %s\r' "$CYAN" "${frames[$i]}" "$NC" "$label" >&2
            sleep 0.1
        done
    fi
    wait "$pid" || rc=$?
    if [[ "$rc" -eq 0 ]]; then
        printf '  %b✓%b %s   \n' "$GREEN" "$NC" "$label" >&2
    else
        printf '  %b✗%b %s   \n' "$RED" "$NC" "$label" >&2
    fi
    return "$rc"
}

# ── Sudo wrapper: show command, ask for confirmation ONCE ────────────────────
# The prompt/confirmation ALWAYS goes to the terminal (/dev/tty) so it stays
# visible even when the rest of the command output is redirected/spinnered.
# Skipped entirely in --non-interactive mode (no prompts for GUI integration).
# First invocation asks: [Y] approve all sudo for this run (default), [o] just
# this once, [n] skip. Later invocations only echo the command and run it.
SUDO_APPROVED=false
sudo() {
    # No terminal (Nexus runs us from the shell): sudo cannot ask for a
    # password, so let the desktop's polkit agent do it.
    if ! has_tty; then
        if command sudo -n true 2>/dev/null; then
            command sudo -n "$@"
        elif command -v pkexec &>/dev/null && [[ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]]; then
            pkexec "$@"
        else
            warn "Needs root, but there is no terminal to ask on: $*"
            return 1
        fi
        return
    fi
    if [[ "$NON_INTERACTIVE" == true || "$SUDO_APPROVED" == true ]]; then
        command sudo "$@"
        return
    fi
    printf '  >> sudo %s\n' "$*" >/dev/tty
    printf '  %brun? [Y=yes to all, o=once, n=skip] %b ' "$CYAN" "$NC" >/dev/tty
    read -r _confirm < /dev/tty
    case "${_confirm,,}" in
        n*) return 1 ;;
        o*) ;; # once: run this command, ask again next time
        *) SUDO_APPROVED=true ;; # default (empty/Y): approve all for this run
    esac
    command sudo "$@"
}

# ── Package installation ─────────────────────────────────────────────────────
# install_pkg only queues; install_queued_pkgs does the work: one pacman
# transaction for the repo packages, then the AUR ones. A package that fails is
# reported at the end instead of aborting the run.
PKG_QUEUE=()
AUR_QUEUE=()
FAILED_PKGS=()

install_pkg() {
    local pkg="$1" is_aur="${2:-false}"
    if [[ "$NO_INSTALL" == true ]]; then
        [[ "$UPDATE_QUIET" == true ]] || log "Skipped (no-install): $pkg"
        return 0
    fi
    if [[ "$is_aur" == true ]]; then AUR_QUEUE+=("$pkg"); else PKG_QUEUE+=("$pkg"); fi
}

# Verbose: live output. Otherwise a spinner, and the log only on failure.
_run_logged() { # $1=label, rest=command
    local label="$1" logfile rc=0; shift
    if [[ "$VERBOSE" == true ]]; then
        vlog "Running: $*"
        "$@"
        return
    fi
    logfile="$(mktemp "${TMPDIR:-/tmp}/caelestia-pkg-XXXXXX.log")"
    "$@" >"$logfile" 2>&1 &
    spin $! "$label" || rc=$?
    [[ "$rc" -eq 0 ]] || tail -n 30 "$logfile" >&2
    rm -f "$logfile"
    return "$rc"
}

install_queued_pkgs() {
    local pkg helper=""
    if [[ "$DRY_RUN" == true ]]; then
        for pkg in ${PKG_QUEUE[@]+"${PKG_QUEUE[@]}"} ${AUR_QUEUE[@]+"${AUR_QUEUE[@]}"}; do
            echo -e "  ${BLUE}[dry-run]${NC} Would install package: $pkg"
        done
        PKG_QUEUE=(); AUR_QUEUE=()
        return 0
    fi
    if [[ "${#PKG_QUEUE[@]}" -gt 0 ]]; then
        if ! _run_logged "${#PKG_QUEUE[@]} repo packages" sudo pacman -S --noconfirm --needed "${PKG_QUEUE[@]}"; then
            # pacman is all-or-nothing: find out which ones are the problem.
            warn "Batch install failed; trying the packages one by one."
            warn "If many fail, the system is not up to date: run 'sudo pacman -Syu', then this again."
            for pkg in "${PKG_QUEUE[@]}"; do
                _run_logged "$pkg" sudo pacman -S --noconfirm --needed "$pkg" || FAILED_PKGS+=("$pkg")
            done
        fi
    fi
    if [[ "${#AUR_QUEUE[@]}" -gt 0 ]]; then
        helper=$(aur_helper)
        if [[ -z "$helper" ]]; then
            install_aur_helper || true
            helper=$(aur_helper)
        fi
        if [[ -z "$helper" ]]; then
            warn "No AUR helper (yay/paru) found. Install manually: ${AUR_QUEUE[*]}"
            FAILED_PKGS+=("${AUR_QUEUE[@]}")
        else
            for pkg in "${AUR_QUEUE[@]}"; do
                _run_logged "$pkg" "$helper" -S --noconfirm --needed "$pkg" || FAILED_PKGS+=("$pkg")
            done
        fi
    fi
    PKG_QUEUE=(); AUR_QUEUE=()
}

# A new computer has none, and without one there is no Quickshell
install_aur_helper() {
    local dir rc=0
    log "Installing yay, which fetches packages from the AUR..."
    dir="$(mktemp -d "${TMPDIR:-/tmp}/caelestia-yay-XXXXXX")"
    _run_logged "yay" sh -c 'git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$1" && cd "$1" && makepkg -si --noconfirm' sh "$dir/yay-bin" || rc=1
    rm -rf "$dir"
    return "$rc"
}

aur_helper() {
    local h
    for h in yay paru; do
        if command -v "$h" &>/dev/null; then echo "$h"; return 0; fi
    done
}

# ── .updateignore ─────────────────────────────────────────────────────────────
declare -a IGNORE_PATTERNS=()

load_ignore_patterns() {
    IGNORE_PATTERNS=()

    local ignore_files=(
        "$REPO_DIR/.updateignore"
        "$HOME/.updateignore"
        "$HOME/.config/hypr/.updateignore"
        "$HOME/.config/quickshell/.updateignore"
        "$HOME/.config/quickshell/caelestia/.updateignore"
    )
    for f in "${ignore_files[@]}"; do
        if [[ -f "$f" ]]; then
            while IFS= read -r line || [[ -n "$line" ]]; do
                line="${line#"${line%%[![:space:]]*}"}"
                line="${line%"${line##*[![:space:]]}"}"
                [[ -z "$line" || "$line" =~ ^# ]] && continue
                IGNORE_PATTERNS+=("$line")
            done < "$f"
        fi
    done
}

should_ignore() {
    local rel_path="$1"
    local full_path="$2"
    local matched=false
    for pattern in "${IGNORE_PATTERNS[@]}"; do
        local negated=false
        local pat="$pattern"
        [[ "$pat" == "!"* ]] && { negated=true; pat="${pat#!}"; }

        # Absolute path patterns match against the full target path
        if [[ "$pat" == /* ]]; then
            if [[ "$full_path" == "$pat" ]]; then
                [[ "$negated" == "true" ]] && matched=false || matched=true
            fi
            continue
        fi

        if match_gitignore "$rel_path" "$pat"; then
            [[ "$negated" == "true" ]] && matched=false || matched=true
        fi
    done
    [[ "$matched" == "true" ]] && return 0
    return 1
}

match_gitignore() {
    local path="$1" pattern="$2"

    # dir/ and dir/** → everything below dir
    pattern="${pattern%'**'}"
    [[ -z "$pattern" ]] && return 0
    if [[ "$pattern" == */ ]]; then
        pattern="${pattern%/}"
        if [[ "$pattern" == '**/'* ]]; then
            pattern="${pattern#'**/'}"
            [[ "/$path" == */$pattern/* ]] && return 0
        fi
        [[ "$path" == $pattern || "$path" == $pattern/* ]]
        return
    fi

    # **/x → x at any depth, including the top
    pattern="${pattern#'**/'}"
    # a/**/b → b anywhere below a, including directly
    if [[ "$pattern" == *'/**/'* ]]; then
        [[ "$path" == ${pattern%%'/**/'*}/${pattern#*'/**/'} ]] && return 0
    fi
    [[ "$path" == $pattern || "$path" == */$pattern ]]
}

# ── Conflict handling ────────────────────────────────────────────────────────
# A conflict is "your copy differs from what we deployed AND from the repo".
# Sets CONFLICT_WROTE=true only on paths that actually overwrite the target
# (take/backup); keep/new/ignore leave it false so the manifest carries the
# prior baseline forward and the file stays yours.
CONFLICT_WROTE=false
CONFLICT_APPLY=""        # bulk answer for the rest of the run: keep | take
CONFLICT_QUIT=false
CONFLICT_INDEX=0
CONFLICT_TOTAL=0
CONFLICT_INPUT="${CONFLICT_INPUT:-}"   # tests point this at a file; default /dev/tty
CONFLICT_FD=""
CONFLICT_ANSWER=""
CONFLICT_ANSWER_ACTION=""

# Per-run counters, printed by report_update_summary at the end of --update.
STAT_ADDED=0; STAT_UPDATED=0; STAT_KEPT=0; STAT_TAKEN=0; STAT_IGNORED=0

_backup_path() { # $1 = target → prints "<target>.bak-<timestamp>"
    printf '%s.bak-%s' "$1" "$(date +%Y%m%d-%H%M%S)"
}

# One input stream for the whole run: an explicit file (tests), the terminal,
# or stdin when there is no terminal at all.
_conflict_read() {
    if [[ -z "$CONFLICT_FD" ]]; then
        if [[ -n "$CONFLICT_INPUT" && -r "$CONFLICT_INPUT" ]]; then
            exec {CONFLICT_FD}<"$CONFLICT_INPUT"
        elif has_tty; then
            exec {CONFLICT_FD}</dev/tty
        else
            CONFLICT_FD=0
        fi
    fi
    CONFLICT_ANSWER=""
    IFS= read -r CONFLICT_ANSWER <&"$CONFLICT_FD" || true
}

# Shows the change, then asks. The diff is the default view — deciding should
# not cost an extra keystroke. Empty answer = keep yours.
_ask_conflict() { # $1=repo_file $2=home_file → sets CONFLICT_ANSWER_ACTION
    local repo_file="$1" home_file="$2" diff_out lines
    echo ""
    if [[ "$CONFLICT_TOTAL" -gt 1 ]]; then
        echo -e "${YELLOW}┌─ Conflict ${CONFLICT_INDEX}/${CONFLICT_TOTAL}:${NC} ${BOLD}$home_file${NC}"
    else
        echo -e "${YELLOW}┌─ Conflict:${NC} ${BOLD}$home_file${NC}"
    fi
    echo -e "${YELLOW}│${NC}  You edited this file; the repo version changed too."
    diff_out=$(diff -u --label "yours" --label "repo" "$home_file" "$repo_file" 2>/dev/null || true)
    if [[ -n "$diff_out" ]]; then
        echo -e "${YELLOW}│${NC}"
        lines=$(wc -l <<<"$diff_out")
        if [[ "$lines" -gt 40 ]]; then
            head -n 40 <<<"$diff_out" | sed 's/^/  /'
            echo -e "  ${YELLOW}… $((lines - 40)) more lines${NC}"
        else
            sed 's/^/  /' <<<"$diff_out"
        fi
    fi
    echo -e "${YELLOW}└─${NC} ${GREEN}Enter${NC}/k keep yours · ${GREEN}t${NC} take repo · ${GREEN}s${NC} save repo as .new · ${GREEN}i${NC} ignore forever · ${GREEN}K${NC} keep all · ${GREEN}T${NC} take all · ${GREEN}q${NC} stop"
    while true; do
        _conflict_read
        case "$CONFLICT_ANSWER" in
            ""|k) CONFLICT_ANSWER_ACTION=keep; return 0 ;;
            K)    CONFLICT_APPLY=keep; CONFLICT_ANSWER_ACTION=keep; return 0 ;;
            t)    CONFLICT_ANSWER_ACTION=take; return 0 ;;
            T)    CONFLICT_APPLY=take; CONFLICT_ANSWER_ACTION=take; return 0 ;;
            s)    CONFLICT_ANSWER_ACTION=new; return 0 ;;
            i)    CONFLICT_ANSWER_ACTION=ignore; return 0 ;;
            q)    CONFLICT_ANSWER_ACTION=quit; return 0 ;;
            *)    echo -e "  ${RED}Enter, k, t, s, i, K, T or q.${NC}" ;;
        esac
    done
}

handle_conflict() {
    local repo_file="$1" home_file="$2"
    local action="${3:-$ON_CONFLICT}"
    CONFLICT_WROTE=false

    if [[ "$action" == "ask" ]]; then
        if [[ "$CONFLICT_QUIT" == true ]]; then
            return 0
        elif [[ -n "$CONFLICT_APPLY" ]]; then
            action="$CONFLICT_APPLY"
        else
            _ask_conflict "$repo_file" "$home_file"
            action="$CONFLICT_ANSWER_ACTION"
            if [[ "$action" == "quit" ]]; then
                CONFLICT_QUIT=true
                warn "Stopped at your request; remaining conflicts left as they are."
                return 0
            fi
        fi
    fi

    local dir base bak
    case "$action" in
        replace|take)
            bak=$(_backup_path "$home_file")
            cp -p "$home_file" "$bak"
            journal_file "$home_file" "$repo_file"
            cp -p "$repo_file" "$home_file"
            CONFLICT_WROTE=true
            STAT_TAKEN=$((STAT_TAKEN + 1))
            log "Replaced: $home_file (backup: $(basename "$bak"))" ;;
        keep)
            echo -e "  ${BLUE}Kept:${NC} $home_file"
            STAT_KEPT=$((STAT_KEPT + 1)) ;;
        backup)
            dir=$(dirname "$home_file"); base=$(basename "$home_file")
            journal_file "$home_file" "$repo_file"
            mv "$home_file" "${dir}/${base}.old"
            cp -p "$repo_file" "$home_file"
            CONFLICT_WROTE=true
            STAT_TAKEN=$((STAT_TAKEN + 1))
            log "Backed up → ${base}.old, replaced" ;;
        new)
            dir=$(dirname "$home_file"); base=$(basename "$home_file")
            cp -p "$repo_file" "${dir}/${base}.new"
            STAT_KEPT=$((STAT_KEPT + 1))
            echo -e "  ${YELLOW}Saved:${NC} repo as ${base}.new, kept local" ;;
        ignore)
            echo "$home_file" >> "$HOME/.updateignore"
            IGNORE_PATTERNS+=("$home_file")
            STAT_IGNORED=$((STAT_IGNORED + 1))
            echo -e "  ${GREEN}Ignored:${NC} added '$home_file' to ~/.updateignore" ;;
    esac
}

# ── The one deploy path ──────────────────────────────────────────────────────
# Merges repo → dst. Conflict modes via ON_CONFLICT; DRY_RUN prints only;
# FORCE skips the baseline check. Records managed rel-paths in DEPLOYED_RELS.
# NOTE: uses process substitution (not a pipe) so DEPLOYED_RELS survives.
DEPLOYED_RELS=()       # rel-paths written/confirmed by the last deploy_tree call
DEPLOYED_WRITTEN=()    # subset of those we actually (over)wrote THIS run
declare -gA SETTLED_HASH=()  # rel → repo hash the target was compared with and needs no asking about again
DEPLOY_EXCLUDES=(-not -path "*/build/*" -not -path "*/upstream/*" -not -path "*/plugin/*" -not -path "*/.git*")

# ── Baseline: "did the user touch this file since we deployed it?" ──────────
# Preferred signal is the sha256 recorded at deploy time; manifests written by
# older versions carry only the target's mtime, which works just as well for
# "unchanged since deploy" (cp -p preserves the deployed mtime).
# NOTE: declare -g — these are sourced from inside functions (tests, and
# source_scripts), and a plain `declare -A` would be local to the caller.
declare -gA BASE_HASH=()
declare -gA BASE_MTIME=()

_file_hash() { # $1 = path → sha256 hex, or empty when sha256sum is unavailable
    command -v sha256sum >/dev/null 2>&1 || return 0
    sha256sum "$1" 2>/dev/null | cut -d' ' -f1
}

_load_baselines() { # $1 = dst
    BASE_HASH=(); BASE_MTIME=()
    local mf="$1/.deploy-manifest" rel mt h
    [[ -f "$mf" ]] || return 0
    while IFS=$'\t' read -r rel mt h; do
        [[ -z "$rel" ]] && continue
        BASE_MTIME["$rel"]="$mt"
        [[ -n "${h:-}" ]] && BASE_HASH["$rel"]="$h"
    done < "$mf"
    return 0
}

# 0 = content still exactly what we deployed (safe to update without asking).
_untouched_since_deploy() { # $1=rel $2=target
    local rel="$1" target="$2" h
    if [[ -n "${BASE_HASH[$rel]:-}" ]]; then
        h=$(_file_hash "$target")
        [[ -n "$h" && "$h" == "${BASE_HASH[$rel]}" ]]
        return
    fi
    if [[ -n "${BASE_MTIME[$rel]:-}" ]]; then
        [[ "$(stat -c %y "$target" 2>/dev/null || echo 0)" == "${BASE_MTIME[$rel]}" ]]
        return
    fi
    return 1
}

# Is this exactly some version of a file this repo has shipped? Then nobody
# edited it, even if we have no baseline for it.
_is_shipped_version() { # $1 = path
    local blob
    blob=$(git hash-object --no-filters "$1" 2>/dev/null) || return 1
    [[ -n "$blob" ]] && git -C "$REPO_DIR" cat-file -e "$blob" 2>/dev/null
}

# What to do with one file: new | same | update | keep | conflict.
#   keep    = only you changed it; the repo version is the one you already had
#   A file we have no record of, and never shipped, is always a conflict: its
#   date says nothing (a fresh clone makes every repo file look newer).
_classify() { # $1=rel $2=target $3=repo_file → CLASS
    local rel="$1" target="$2" repo_file="$3"
    if [[ ! -f "$target" ]]; then
        CLASS=new
    elif cmp -s "$repo_file" "$target" 2>/dev/null; then
        CLASS=same
    elif [[ "$FORCE" == true ]]; then
        CLASS=update
    elif _untouched_since_deploy "$rel" "$target"; then
        CLASS=update
    elif [[ -n "${BASE_HASH[$rel]:-}" && "$(_file_hash "$repo_file")" == "${BASE_HASH[$rel]}" ]]; then
        CLASS=keep
    elif [[ -z "${BASE_HASH[$rel]:-}${BASE_MTIME[$rel]:-}" ]] && _is_shipped_version "$target"; then
        CLASS=update
    else
        CLASS=conflict
    fi
}

report_update_summary() {
    local parts=()
    [[ "$STAT_ADDED" -gt 0 ]] && parts+=("$STAT_ADDED added")
    [[ "$STAT_UPDATED" -gt 0 ]] && parts+=("$STAT_UPDATED updated")
    [[ "$STAT_KEPT" -gt 0 ]] && parts+=("$STAT_KEPT kept")
    [[ "$STAT_TAKEN" -gt 0 ]] && parts+=("$STAT_TAKEN taken (backups kept)")
    [[ "$STAT_IGNORED" -gt 0 ]] && parts+=("$STAT_IGNORED ignored")
    [[ "${#parts[@]}" -eq 0 ]] && return 0
    echo ""
    echo -e "  ${BOLD}Summary:${NC} $(IFS=', '; echo "${parts[*]}")"
}

deploy_tree() {
    local src="$1" dst="$2"
    shift 2
    local rels=() f
    while IFS= read -r f; do
        rels+=("${f#"$src"/}")
    done < <(find "$src" -type f "$@" 2>/dev/null)
    deploy_files "$src" "$dst" ${rels[@]+"${rels[@]}"}
}

# Same decisions for an explicit list of files (relative to src and dst).
deploy_files() {
    local src="$1" dst="$2"
    shift 2
    DEPLOYED_RELS=()
    DEPLOYED_WRITTEN=()
    SETTLED_HASH=()
    [[ "$DRY_RUN" != true ]] && mkdir -p "$dst"

    _load_baselines "$dst"

    local rel target CLASS
    local -a new_rels=() upd_rels=() conf_rels=()
    for rel in "$@"; do
        target="$dst/$rel"
        should_ignore "$rel" "$target" && continue
        DEPLOYED_RELS+=("$rel")
        _classify "$rel" "$target" "$src/$rel"
        case "$CLASS" in
            new)      new_rels+=("$rel") ;;
            same)     SETTLED_HASH["$rel"]=$(_file_hash "$target") ;;
            update)   upd_rels+=("$rel") ;;
            keep)     STAT_KEPT=$((STAT_KEPT + 1)) ;;
            conflict) conf_rels+=("$rel") ;;
        esac
    done

    # Say what is about to happen before asking anything.
    if [[ "$ON_CONFLICT" == "ask" && "$DRY_RUN" != true && "${#conf_rels[@]}" -gt 0 ]]; then
        local plan="" need="need"
        [[ "${#new_rels[@]}" -gt 0 ]] && plan+="${#new_rels[@]} new, "
        [[ "${#upd_rels[@]}" -gt 0 ]] && plan+="${#upd_rels[@]} updated, "
        [[ "${#conf_rels[@]}" -eq 1 ]] && need="needs"
        echo -e "  ${YELLOW}This update:${NC} ${plan}${#conf_rels[@]} ${need} your call"
    fi

    # Additions and safe updates first: quitting at a conflict never leaves
    # the run half-applied for files that needed no decision.
    for rel in ${new_rels[@]+"${new_rels[@]}"}; do
        target="$dst/$rel"
        if [[ "$DRY_RUN" == true ]]; then
            echo -e "  ${BLUE}[dry-run]${NC} Would create: $target"
            continue
        fi
        mkdir -p "$(dirname "$target")"
        journal_file "$target" "$src/$rel"
        cp -p "$src/$rel" "$target"
        DEPLOYED_WRITTEN+=("$rel")
        STAT_ADDED=$((STAT_ADDED + 1))
    done

    for rel in ${upd_rels[@]+"${upd_rels[@]}"}; do
        target="$dst/$rel"
        if [[ "$DRY_RUN" == true ]]; then
            if [[ "$FORCE" == true ]]; then
                echo -e "  ${BLUE}[dry-run]${NC} Would replace: $target"
            else
                echo -e "  ${BLUE}[dry-run]${NC} Would update: $target"
            fi
            continue
        fi
        mkdir -p "$(dirname "$target")"
        journal_file "$target" "$src/$rel"
        cp -p "$src/$rel" "$target"
        DEPLOYED_WRITTEN+=("$rel")
        STAT_UPDATED=$((STAT_UPDATED + 1))
    done

    CONFLICT_TOTAL=${#conf_rels[@]}
    CONFLICT_INDEX=0
    for rel in ${conf_rels[@]+"${conf_rels[@]}"}; do
        CONFLICT_INDEX=$((CONFLICT_INDEX + 1))
        target="$dst/$rel"
        if [[ "$DRY_RUN" == true ]]; then
            echo -e "  ${YELLOW}[dry-run]${NC} Would conflict: $target"
            continue
        fi
        handle_conflict "$src/$rel" "$target"
        [[ "$CONFLICT_WROTE" == true ]] && DEPLOYED_WRITTEN+=("$rel")
        [[ "$CONFLICT_QUIT" == true ]] && break
        # You decided about this repo version; ask again only when it changes.
        SETTLED_HASH["$rel"]=$(_file_hash "$src/$rel")
    done
    return 0
}

# ── Rollback journal ─────────────────────────────────────────────────────────
# Before an update changes, adds or deletes a file, the old copy goes to
#   $ROLLBACK_ROOT/<time>/files/<absolute path>
# and one "state<TAB>sha256 after<TAB>path" line to the journal there, where
# state is old (had a copy) or new, and "-" stands for "deleted". The hash is
# how --rollback tells our file from one you edited since. Files in /etc and
# packages are not covered.
# "trial" there means: the shell has not been started with this update yet. When
# it does not start, shell/scripts/start_shell.sh undoes the update; "pid" keeps
# it from doing so while the update still runs.
ROLLBACK_ROOT="${XDG_STATE_HOME:-$HOME/.local/state}/caelestia/rollback"
ROLLBACK_KEEP=3
PLUGIN_DIR="${PLUGIN_DIR:-/usr/lib/qt6/qml}"
JOURNAL_DIR=""
declare -gA JOURNALED=()   # targets already saved in this run

journal_begin() {
    [[ "$DRY_RUN" == true || -n "$JOURNAL_DIR" ]] && return 0
    local dir
    dir="$ROLLBACK_ROOT/$(date +%Y%m%d-%H%M%S-%3N)"
    mkdir -p "$dir/files" || { warn "Cannot write $ROLLBACK_ROOT; this run cannot be rolled back."; return 0; }
    JOURNAL_DIR="$dir"
    JOURNALED=()
    # From the start: an update that is cut off halfway can be undone too.
    touch "$dir/trial"
    echo $$ > "$dir/pid"
}

# Call right before writing. $1 = target, $2 = file that will be put there
# (omit when the target is about to be deleted).
journal_file() {
    [[ -n "$JOURNAL_DIR" ]] || return 0
    local target="$1" after="-" state="new" copy="$JOURNAL_DIR/files$1"
    [[ -n "${2:-}" ]] && after=$(_file_hash "$2")
    if [[ -f "$target" ]]; then
        state="old"
        # Written twice in one run: the first copy is the one to go back to.
        if [[ -z "${JOURNALED[$target]:-}" ]]; then
            mkdir -p "$(dirname "$copy")"
            cp -p "$target" "$copy"
        fi
    fi
    JOURNALED["$target"]=1
    printf '%s\t%s\t%s\n' "$state" "$after" "$target" >> "$JOURNAL_DIR/journal"
}

journal_plugin() {
    [[ -n "$JOURNAL_DIR" && ! -e "$JOURNAL_DIR/plugin.tar.gz" ]] || return 0
    local mods=() m
    for m in Caelestia M3Shapes; do [[ -d "$PLUGIN_DIR/$m" ]] && mods+=("$m"); done
    [[ "${#mods[@]}" -gt 0 ]] || return 0
    if ! tar -C "$PLUGIN_DIR" -czf "$JOURNAL_DIR/plugin.tar.gz" "${mods[@]}" 2>/dev/null; then
        rm -f "$JOURNAL_DIR/plugin.tar.gz"
        warn "Could not save the installed plugin; it cannot be rolled back."
    fi
}

# What exactly is in this folder: the commit, and any changes on top of it.
version_id() {
    local head
    head=$(git -C "$REPO_DIR" rev-parse HEAD 2>/dev/null) || return 0
    [[ -n "$head" ]] || return 0
    echo "$head-$({ git -C "$REPO_DIR" diff HEAD; git -C "$REPO_DIR" status --porcelain; } 2>/dev/null | sha256sum | cut -c1-12)"
}

# start_shell.sh undid this very version because it does not start: do not put
# it back unless somebody says so.
refuse_undone_version() {
    local undone="$ROLLBACK_ROOT/undone" id reason answer
    [[ -s "$undone" ]] || return 0
    id=$(sed -n 1p "$undone"); reason=$(sed -n 2p "$undone")
    if [[ -n "$id" && "$id" == "$(version_id)" ]]; then
        warn "This version was installed before and undone, because the shell did not start:"
        echo "    $reason"
        [[ "$DRY_RUN" == true ]] && return 0
        if [[ "$NON_INTERACTIVE" == true ]] || ! has_tty; then
            err "This version did not start last time ($reason). Wait for a newer one, or run ./install.sh --update in a terminal to try it again."
        fi
        read -r -p "  Install it anyway? [y/N] " answer </dev/tty || answer=""
        [[ "${answer,,}" == y* ]] || { echo "Nothing was changed."; exit 0; }
    fi
    [[ "$DRY_RUN" == true ]] || rm -f "$undone"
}

# Newest first; runs that changed nothing are not listed.
_journals() {
    local d
    for d in "$ROLLBACK_ROOT"/*/; do
        [[ -s "$d/journal" || -s "$d/plugin.tar.gz" ]] && echo "${d%/}"
    done | sort -r
}

journal_finish() {
    [[ -n "$JOURNAL_DIR" ]] || return 0
    [[ -s "$JOURNAL_DIR/journal" || -s "$JOURNAL_DIR/plugin.tar.gz" ]] || rm -rf "$JOURNAL_DIR"
    rm -f "$JOURNAL_DIR/pid"
    # An update of other files cannot be why the shell does not start.
    if [[ ! -s "$JOURNAL_DIR/plugin.tar.gz" ]] && ! grep -qsF "$HOME/.config/quickshell/caelestia/" "$JOURNAL_DIR/journal"; then
        rm -f "$JOURNAL_DIR/trial"
    fi
    JOURNAL_DIR=""
    local old
    while IFS= read -r old; do rm -rf "$old"; done < <(_journals | tail -n +$((ROLLBACK_KEEP + 1)))
}

cmd_rollback() {
    local dir
    dir=$(_journals | head -n 1)
    if [[ -z "$dir" ]]; then
        warn "There is no update to roll back."
        return 1
    fi

    # Several lines for one path: the first knows whether it existed, the
    # last knows what the update left there.
    local -A state=() after=()
    local -a paths=()
    local s h p
    if [[ -f "$dir/journal" ]]; then
        while IFS=$'\t' read -r s h p; do
            [[ -n "$p" ]] || continue
            [[ -n "${state[$p]:-}" ]] || { state["$p"]="$s"; paths+=("$p"); }
            after["$p"]="$h"
        done < "$dir/journal"
    fi

    local name; name=$(basename "$dir")
    echo "Roll back the update of ${name:0:4}-${name:4:2}-${name:6:2} ${name:9:2}:${name:11:2}"
    [[ -s "$dir/version" ]] && echo "  Version: $(<"$dir/version")"
    echo "  Files:   ${#paths[@]}$([[ -f "$dir/plugin.tar.gz" ]] && echo ", and the plugin (needs your password)")"
    if [[ "$DRY_RUN" != true && "$NON_INTERACTIVE" != true ]]; then
        has_tty || err "No terminal to confirm on; add --non-interactive."
        local answer
        read -r -p "  Continue? [y/N] " answer </dev/tty || answer=""
        [[ "${answer,,}" == y* ]] || { echo "Nothing was changed."; return 0; }
    fi

    # The plugin first: it can fail or be cancelled, and then nothing changed.
    if [[ -f "$dir/plugin.tar.gz" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            echo -e "  ${BLUE}[dry-run]${NC} Would restore the plugin in $PLUGIN_DIR"
        else
            # shellcheck disable=SC2016  # expanded by the root shell
            sudo sh -c '
                set -e
                tmp=$(mktemp -d "$2/.caelestia-rollback.XXXXXX")
                trap "rm -rf \"$tmp\"" EXIT
                tar -C "$tmp" --no-same-owner -xzf "$1"
                for m in Caelestia M3Shapes; do
                    [ -d "$tmp/$m" ] || continue
                    chmod -R a+rX "$tmp/$m"
                    rm -rf "${2:?}/$m"
                    mv "$tmp/$m" "$2/$m"
                done' sh "$dir/plugin.tar.gz" "$PLUGIN_DIR" \
                || err "The plugin was not restored; no config was changed."
            # Otherwise the next update would think the newer one is installed.
            rm -f "$REPO_DIR/build/.plugin_build_stamp" "$dir/plugin.tar.gz"
        fi
    fi

    local now restored=0 kept=0
    for p in ${paths[@]+"${paths[@]}"}; do
        now="-"
        [[ -e "$p" ]] && now=$(_file_hash "$p")
        # Already back, e.g. from a rollback that was interrupted.
        if [[ "${state[$p]}" == old ]] && cmp -s "$dir/files$p" "$p"; then continue; fi
        [[ "${state[$p]}" == new && "$now" == "-" ]] && continue
        if [[ "$now" != "${after[$p]}" ]]; then
            warn "Keeping $p: it changed after the update."
            kept=$((kept + 1))
            continue
        fi
        if [[ "$DRY_RUN" == true ]]; then
            if [[ "${state[$p]}" == old ]]; then
                echo -e "  ${BLUE}[dry-run]${NC} Would restore: $p"
            else
                echo -e "  ${BLUE}[dry-run]${NC} Would remove: $p"
            fi
            continue
        fi
        if [[ "${state[$p]}" == old ]]; then
            mkdir -p "$(dirname "$p")"
            cp -p "$dir/files$p" "$p"
        else
            rm -f "$p"
        fi
        restored=$((restored + 1))
    done
    [[ "$DRY_RUN" == true ]] && return 0

    rm -rf "$dir"
    if command -v hyprctl &>/dev/null && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        hyprctl reload &>/dev/null || true
    fi
    log "Rolled back: $restored files restored, $kept kept."
    log "Restart the shell to use it (./restart.sh). The next --update brings the new version back."
}

# ── Deploy manifest: enables safe pruning of repo-deleted files ─────────────
# Format: one "rel<TAB>mtime<TAB>sha256" line per managed file (older manifests
# have two fields). mtime is the target's stat %y right after we wrote it —
# prune deletes only when it still matches (i.e. the user never touched the
# file since our deploy). NOTE: %y, not %Y — second granularity would treat a
# same-second user edit as "untouched" and prune it, breaking prune safety.
# sha256 is the baseline deploy_tree uses to tell "your edit" from "our file".
MANIFEST_PRIOR=""

manifest_begin() {
    local dst="$1"
    MANIFEST_PRIOR=""
    # NOTE: if, not `[[ ]] &&` — the latter would make the function return 1
    # when there is no prior manifest, which aborts callers under `set -e`.
    if [[ -f "$dst/.deploy-manifest" ]]; then
        MANIFEST_PRIOR="$dst/.deploy-manifest"
    fi
}

manifest_finish() {
    local dst="$1"
    if [[ "$DRY_RUN" == true ]]; then
        # Dry-run: never write/overwrite the manifest. Prune only reports;
        # membership falls back to DEPLOYED_RELS when no current file exists.
        [[ -n "$MANIFEST_PRIOR" && -f "$MANIFEST_PRIOR" ]] && prune_stale "$dst" "$MANIFEST_PRIOR" || true
        return 0
    fi
    [[ -d "$dst" ]] || return 0
    local tmp_manifest="$dst/.deploy-manifest.new"
    : > "$tmp_manifest"

    # Record a rel only when we wrote it THIS run (fresh stat) or it carries a
    # prior manifest entry forward. A pre-existing file we never wrote and have
    # no record of is NOT ours → leave it out entirely so pruning can never
    # touch it (first-sighting baselines used to bless user edits as ours).
    local -A prior_map=() prior_hash=()
    if [[ -n "$MANIFEST_PRIOR" && -f "$MANIFEST_PRIOR" ]]; then
        local pr_rel pr_mtime pr_hash
        while IFS=$'\t' read -r pr_rel pr_mtime pr_hash; do
            [[ -z "$pr_rel" ]] && continue
            prior_map["$pr_rel"]="$pr_mtime"
            [[ -n "${pr_hash:-}" ]] && prior_hash["$pr_rel"]="$pr_hash"
        done < "$MANIFEST_PRIOR"
    fi

    local rel target mtime h
    local -A written=()
    for rel in ${DEPLOYED_WRITTEN[@]+"${DEPLOYED_WRITTEN[@]}"}; do written["$rel"]=1; done
    for rel in ${DEPLOYED_RELS[@]+"${DEPLOYED_RELS[@]}"}; do
        target="$dst/$rel"
        [[ -f "$target" ]] || continue
        should_ignore "$rel" "$target" && continue
        h=""
        if [[ -n "${written[$rel]:-}" ]]; then
            mtime=$(stat -c %y "$target" 2>/dev/null || echo 0)
            h=$(_file_hash "$target")
        elif [[ -n "${prior_map[$rel]+x}" ]]; then
            mtime="${prior_map[$rel]}"
            # Never re-bless an untouched-by-us file with a hash of the user's
            # edit: carry the prior hash, or keep the legacy mtime-only line.
            # A settled file records the repo version it was compared with; the
            # mtime stays the deploy-time one, so prune still sees your edit.
            h="${SETTLED_HASH[$rel]:-${prior_hash[$rel]:-}}"
        elif [[ -n "${SETTLED_HASH[$rel]:-}" && "$(_file_hash "$target")" == "${SETTLED_HASH[$rel]}" ]]; then
            # Already identical to the repo before we ever wrote it: remember
            # the content, but "-" never matches an mtime, so never prune it.
            mtime="-"
            h="${SETTLED_HASH[$rel]}"
        else
            continue
        fi
        if [[ -n "$h" ]]; then
            printf '%s\t%s\t%s\n' "$rel" "$mtime" "$h" >> "$tmp_manifest"
        else
            printf '%s\t%s\n' "$rel" "$mtime" >> "$tmp_manifest"
        fi
    done
    if [[ -n "$MANIFEST_PRIOR" && -f "$MANIFEST_PRIOR" ]]; then
        prune_stale "$dst" "$MANIFEST_PRIOR" "$tmp_manifest"
    fi
    if cmp -s "$tmp_manifest" "$dst/.deploy-manifest"; then
        rm -f "$tmp_manifest"
        return 0
    fi
    journal_file "$dst/.deploy-manifest" "$tmp_manifest"
    mv "$tmp_manifest" "$dst/.deploy-manifest"
}

# $1=dst $2=prior manifest [$3=current manifest; omit = membership from DEPLOYED_RELS]
prune_stale() {
    local dst="$1" prior="$2" current="${3:-}"
    [[ "$NO_PRUNE" == true ]] && return 0
    [[ -f "$prior" ]] || return 0

    local p_rel p_mtime p_hash target c_rel c_rest now_mtime
    local -A still=()
    if [[ -n "$current" && -f "$current" ]]; then
        while IFS=$'\t' read -r c_rel c_rest; do still["$c_rel"]=1; done < "$current"
    else
        # No current-manifest file (dry-run): use this run's deploy list.
        for c_rel in ${DEPLOYED_RELS[@]+"${DEPLOYED_RELS[@]}"}; do still["$c_rel"]=1; done
    fi
    while IFS=$'\t' read -r p_rel p_mtime p_hash; do
        [[ -z "$p_rel" || -n "${still[$p_rel]:-}" ]] && continue
        target="$dst/$p_rel"
        [[ -f "$target" ]] || continue
        should_ignore "$p_rel" "$target" && continue
        now_mtime=$(stat -c %y "$target" 2>/dev/null || echo 0)
        if [[ "$now_mtime" != "$p_mtime" ]]; then
            warn "Keeping user-modified stale file: $target"
            continue
        fi
        if [[ "$DRY_RUN" == true ]]; then
            echo -e "  ${BLUE}[dry-run]${NC} Would prune: $target"
        else
            journal_file "$target"
            rm -f "$target"
            log "Pruned stale: $target"
        fi
    done < "$prior"
}

# ── Components ────────────────────────────────────────────────────────────────
# 3 sections: hyprland, shell-extras, quickshell
# Core packages (hyprland, quickshell) are always installed.

declare -A SEL
SEL[core]=1
SEL[hyprland]=1
SEL[shell_extras]=1
SEL[quickshell]=1

show_menu() {
    clear
    c_cyan "╔══════════════════════════════════════════════════════════════════╗"
    c_cyan "║               Sadaf installer                                    ║"
    c_cyan "║                                                                  ║"
    c_cyan "║  Merge of Caelestia Shell + End-4 utilities                      ║"
    c_cyan "║  Toggle each section on/off, then install.                       ║"
    c_cyan "╚══════════════════════════════════════════════════════════════════╝"
    echo ""

    local sections=("core" "hyprland" "shell_extras" "quickshell")
    local labels=("Core (required)" "Hyprland config" "Shell extras (fish/starship/etc)" "Quickshell config (caelestia)")
    local descs=(
        "Hyprland, QuickShell, build tools, fonts"
        "Window rules, keybinds, scripts, systemd services, portal config"
        "Fish shell, Starship prompt, Btop, Cava, Kitty, Foot, Fuzzel, Wlogout, fonts"
        "Caelestia shell theme, modules, services (the actual desktop UI)"
    )
    local skips=(
        "System won't work - these are mandatory"
        "Stock Hyprland - no custom keybinds or automation"
        "Plain shell with no custom styling or modern CLI tools"
        "Default unstyled shell - you'd need to configure QuickShell yourself"
    )

    for i in "${!sections[@]}"; do
        local k="${sections[$i]}"
        if [[ "$k" == "core" ]]; then
            printf "  ${GREEN}[%d]${NC} ${GREEN}%s${NC}\n" "$((i+1))" "${labels[$i]}"
            printf "      %s\n" "$(c_yellow "${descs[$i]}")"
            printf "      ${YELLOW}(always installed)${NC}\n"
        else
            local mark
            if [[ "${SEL[$k]}" == "1" ]]; then
                mark="$(c_green "[+]")"
            else
                mark="$(c_red "[ ]")"
            fi
            printf "  %s ${BLUE}[%d]${NC} %s\n" "$mark" "$((i+1))" "${labels[$i]}"
            printf "      %s\n" "$(c_yellow "${descs[$i]}")"
            printf "      If skipped: %s\n" "$(c_red "${skips[$i]}")"
        fi
        echo ""
    done

    c_yellow "  [s] Show summary"
    c_yellow "  [i] Install (default)"
    c_yellow "  [q] Quit"
    echo ""
    c_cyan "  Enter numbers to toggle, e.g. '2 3' to toggle hyprland and shell-extras"
    echo ""
}

show_summary() {
    echo ""
    c_cyan "═══ Installation Summary ═══"
    echo ""
    c_green "Will install:"
    printf "  ✓ %s\n" "Core packages (always)"
    [[ "${SEL[hyprland]}" == "1" ]] && printf "  ✓ %s\n" "Hyprland config"
    [[ "${SEL[shell_extras]}" == "1" ]] && printf "  ✓ %s\n" "Shell extras (fish/starship/etc)"
    [[ "${SEL[quickshell]}" == "1" ]] && printf "  ✓ %s\n" "Quickshell config (caelestia)"
    echo ""
    c_red "Will skip:"
    local has_skip=0
    [[ "${SEL[hyprland]}" == "0" ]] && { printf "  ✗ Hyprland config\n    %s\n" "$(c_yellow "Stock Hyprland - no custom keybinds")"; has_skip=1; }
    [[ "${SEL[shell_extras]}" == "0" ]] && { printf "  ✗ Shell extras\n    %s\n" "$(c_yellow "Plain shell - no fish/starship/btop styling")"; has_skip=1; }
    [[ "${SEL[quickshell]}" == "0" ]] && { printf "  ✗ Quickshell config\n    %s\n" "$(c_yellow "Default unstyled shell")"; has_skip=1; }
    [[ $has_skip -eq 0 ]] && c_green "  (nothing - full install)"
    echo ""
}

# ── Deploy functions ─────────────────────────────────────────────────────────

deploy_core() {
    log "Installing core packages..."
    install_pkg base-devel # Compilers, for the plugin and packages from the AUR
    # Window manager
    install_pkg hyprland
    # Shell runtime (MUST be git version per upstream)
    install_pkg quickshell-git true
    # caelestia-cli is not needed: our own command, sadaf, is built with the plugin
    install_pkg python
    # scripts/least_busy_region.py, which finds a free place for the clock
    install_pkg python-pillow
    install_pkg python-numpy
    install_pkg libnotify
    install_pkg dart-sass
    install_pkg dconf
    install_pkg fuzzel
    install_pkg ffmpeg
    # Hardware control
    install_pkg ddcutil
    install_pkg brightnessctl
    install_pkg lm_sensors
    # Audio visualiser & beat detection
    install_pkg libcava true
    install_pkg aubio
    install_pkg libpulse
    install_pkg pipewire
    install_pkg qt6-imageformats # The default wallpaper is a webp
    install_pkg pipewire-pulse
    install_pkg fftw
    # System
    install_pkg networkmanager
    install_pkg wireplumber
    install_pkg upower
    install_pkg geoclue
    # Portals (file chooser, screenshare; config shipped in hyprland section)
    install_pkg xdg-desktop-portal
    install_pkg xdg-desktop-portal-hyprland
    # Keyboard layout database (Nexus keyboard page reads base.xml)
    install_pkg xkeyboard-config
    # Asks for the password when Settings installs an update (started by password_window.sh)
    install_pkg hyprpolkitagent
    # Qt/QML runtime
    install_pkg qt6-base
    install_pkg qt6-declarative
    install_pkg qt6-wayland
    install_pkg qt6-svg
    install_pkg qt6-shadertools
    # Video wallpapers; without it the whole wallpaper fails to load
    install_pkg qt6-multimedia
    install_pkg qt6-multimedia-ffmpeg
    # Wayland protocols (needed for quickshell screencopy rebuilds)
    install_pkg wayland
    install_pkg wayland-protocols
    install_pkg libxkbcommon
    install_pkg libdrm
    install_pkg mesa
    # Tools the shell uses
    install_pkg swappy
    install_pkg libqalculate
    install_pkg wl-clipboard
    install_pkg cliphist
    install_pkg copyq
    install_pkg jq
    install_pkg xdg-user-dirs
    install_pkg playerctl
    install_pkg bc
    install_pkg libxml2
    install_pkg wtype
    install_pkg curl
    # Screenshots / capture (keybinds depend on these)
    install_pkg grim
    install_pkg slurp
    install_pkg hyprpicker
    # Files in the launcher
    install_pkg fd
    # Night light
    install_pkg hyprsunset
    # Focus timer sound
    install_pkg sound-theme-freedesktop
    install_pkg hyprshot
    install_pkg tesseract
    install_pkg gpu-screen-recorder
    # Video wallpaper backend (mpvpaper; QS Video is the fallback)
    install_pkg mpvpaper true
    # Launcher helper (app2unit -- terminal wrapping)
    install_pkg app2unit-git true
    # Fonts
    install_pkg ttf-cascadia-code-nerd
    install_pkg ttf-material-symbols-variable
    install_pkg noto-fonts-emoji
    # Build tools (for C++ plugin + quickshell rebuilds)
    install_pkg cmake
    install_pkg ninja
    install_pkg pkgconf
    install_pkg git
    install_pkg vulkan-headers
    install_pkg spirv-tools
    install_pkg cli11
    install_pkg jemalloc

    install_queued_pkgs
    enable_pipewire
}

# ── PipeWire user services ───────────────────────────────────────────────────
# Packages alone don't produce sound: PipeWire runs as per-user systemd units.
# Skipped with --no-install so headless GUI deploys stay side-effect free.
enable_pipewire() {
    if [[ "$NO_INSTALL" == true || "$DRY_RUN" == true ]]; then
        return 0
    fi
    if [[ $EUID -eq 0 ]]; then
        warn "Skipping PipeWire user services (running as root)."
        return 0
    fi
    if ! command -v systemctl &>/dev/null; then
        return 0
    fi
    if [[ -z "${XDG_RUNTIME_DIR:-}" || ! -d "$XDG_RUNTIME_DIR/systemd" ]]; then
        warn "No user systemd session; enable PipeWire manually:"
        warn "  systemctl --user enable --now pipewire pipewire-pulse wireplumber"
        return 0
    fi
    log "Enabling PipeWire user services..."
    systemctl --user enable --now pipewire pipewire-pulse wireplumber 2>/dev/null || {
        warn "Could not enable PipeWire services; run manually:"
        warn "  systemctl --user enable --now pipewire pipewire-pulse wireplumber"
    }
}

# ── System drop-ins (captive portal login) ───────────────────────────────────
# Two /etc drop-ins make cafe/hotel captive-portal login possible:
#   systemd-resolved  DNSOverTLS=opportunistic — strict DoT breaks the portals'
#                     plain-DNS servers, so the login page can never load.
#   NetworkManager    connectivity check on — keeps the PORTAL/LIMITED state
#                     that the shell's captive-portal helper reacts to.
# Reads SYSTEM_CONFIG_ROOT (default /etc): an environment variable for tests,
# not a CLI flag. CI_TEST skips (test harness); --no-install and --dry-run only
# print what would run. Writes each drop-in only when it differs; restarts
# systemd-resolved only when its drop-in changed.
deploy_system_config() {
    if [[ "${CI_TEST:-false}" == true ]]; then
        return 0
    fi

    local root="${SYSTEM_CONFIG_ROOT:-/etc}"
    local src_resolved="$REPO_DIR/system/resolved.conf.d/10-captive-portal.conf"
    local src_nm="$REPO_DIR/system/NetworkManager/conf.d/30-connectivity-enabled.conf"
    local dst_resolved="$root/systemd/resolved.conf.d/10-captive-portal.conf"
    local dst_nm="$root/NetworkManager/conf.d/30-connectivity-enabled.conf"

    # Headless configs-only runs never escalate: print the commands instead.
    if [[ "$NO_INSTALL_USER" == true ]]; then
        warn "System drop-ins not applied (--no-install). Run manually:"
        warn "  sudo install -D -m 644 $src_resolved $dst_resolved"
        warn "  sudo install -D -m 644 $src_nm $dst_nm"
        warn "  sudo systemctl restart systemd-resolved"
        warn "  sudo nmcli general reload conf"
        return 0
    fi

    local resolved_differs=false nm_differs=false
    if ! cmp -s "$src_resolved" "$dst_resolved" 2>/dev/null; then
        resolved_differs=true
    fi
    if ! cmp -s "$src_nm" "$dst_nm" 2>/dev/null; then
        nm_differs=true
    fi

    if [[ "$DRY_RUN" == true ]]; then
        if [[ "$resolved_differs" == true ]]; then
            echo -e "  ${BLUE}[dry-run]${NC} Would install: $dst_resolved"
            echo -e "  ${BLUE}[dry-run]${NC} Would restart systemd-resolved"
        fi
        if [[ "$nm_differs" == true ]]; then
            echo -e "  ${BLUE}[dry-run]${NC} Would install: $dst_nm"
            echo -e "  ${BLUE}[dry-run]${NC} Would reload NetworkManager config: nmcli general reload conf"
        fi
        # The runtime half of the NetworkManager layer: applied right after the
        # drop-ins, unprivileged, without restarting NM.
        if command -v busctl &>/dev/null; then
            echo -e "  ${BLUE}[dry-run]${NC} Would enable the NetworkManager connectivity check: busctl set-property org.freedesktop.NetworkManager /org/freedesktop/NetworkManager org.freedesktop.NetworkManager ConnectivityCheckEnabled b true"
        fi
        return 0
    fi

    local resolved_changed=false nm_changed=false
    if [[ "$resolved_differs" == true ]]; then
        if sudo install -D -m 644 "$src_resolved" "$dst_resolved"; then
            resolved_changed=true
            log "Installed: $dst_resolved"
        else
            warn "Could not install $dst_resolved (needs sudo?); skipping."
        fi
    fi
    if [[ "$nm_differs" == true ]]; then
        if sudo install -D -m 644 "$src_nm" "$dst_nm"; then
            nm_changed=true
            log "Installed: $dst_nm"
        else
            warn "Could not install $dst_nm (needs sudo?); skipping."
        fi
    fi

    if [[ "$resolved_changed" == true ]] && command -v systemctl &>/dev/null; then
        sudo systemctl restart systemd-resolved \
            || warn "Could not restart systemd-resolved; run: sudo systemctl restart systemd-resolved"
    fi

    # The connectivity uri is only read from NetworkManager.conf, so the new
    # https check needs a config reload (a signal, not a connection restart).
    if [[ "$nm_changed" == true ]] && command -v nmcli &>/dev/null; then
        sudo nmcli general reload conf \
            || warn "Could not reload NetworkManager config; run: sudo nmcli general reload conf"
    fi

    # Take effect immediately without restarting NM. No sudo, never fatal.
    if command -v busctl &>/dev/null; then
        busctl set-property org.freedesktop.NetworkManager /org/freedesktop/NetworkManager org.freedesktop.NetworkManager ConnectivityCheckEnabled b true \
            || warn "Could not enable NetworkManager connectivity check now (drop-in applies on next NM restart)."
    fi
}

deploy_hyprland() {
    # System layer for this section: /etc drop-ins (once per run).
    deploy_system_config
    log "Deploying Hyprland config..."
    local src="$REPO_DIR/hyprland/.config/hypr"
    local dst="$HOME/.config/hypr"

    if [[ -d "$src" ]]; then
        manifest_begin "$dst"
        deploy_tree "$src" "$dst"
        manifest_finish "$dst"
    fi

    # Caelestia config (shell.json etc.) — always preserve shell.json
    if [[ -d "$REPO_DIR/hyprland/.config/caelestia" ]]; then
        local csrc="$REPO_DIR/hyprland/.config/caelestia"
        local cdst="$HOME/.config/caelestia"
        manifest_begin "$cdst"
        # shell.json is yours, never deployed over.
        deploy_tree "$csrc" "$cdst" -not -name "shell.json" -not -name "shell.json.bak"
        manifest_finish "$cdst"
    fi

    # Systemd services
    if [[ -d "$REPO_DIR/hyprland/.config/systemd" ]]; then
        manifest_begin "$HOME/.config/systemd/user"
        deploy_tree "$REPO_DIR/hyprland/.config/systemd/user" "$HOME/.config/systemd/user"
        manifest_finish "$HOME/.config/systemd/user"
        if [[ "$DRY_RUN" != true ]]; then
            systemctl --user daemon-reload 2>/dev/null || true
        fi
    fi

    # XDG Desktop Portal
    if [[ -d "$REPO_DIR/hyprland/.config/xdg-desktop-portal" ]]; then
        manifest_begin "$HOME/.config/xdg-desktop-portal"
        deploy_tree "$REPO_DIR/hyprland/.config/xdg-desktop-portal" "$HOME/.config/xdg-desktop-portal"
        manifest_finish "$HOME/.config/xdg-desktop-portal"
    fi

    # Set permissions
    if [[ "$DRY_RUN" != true ]]; then
        chmod +x "$HOME/.config/hypr/hyprland/scripts/"* &>/dev/null || true
        chmod +x "$HOME/.config/hypr/hyprland/scripts/ai/"* &>/dev/null || true
    fi

    log "Hyprland config deployed."
}

deploy_single() { # $1=src dir $2=dst dir $3=file name
    [[ -f "$1/$3" ]] || return 0
    manifest_begin "$2"
    deploy_files "$1" "$2" "$3"
    manifest_finish "$2"
}

deploy_shell_extras() {
    log "Installing shell extras packages..."
    # Install the apps whose configs are about to be deployed
    install_pkg fish
    install_pkg starship
    install_pkg btop
    install_pkg cava
    install_pkg kitty
    install_pkg foot
    install_pkg fuzzel
    install_pkg wlogout true
    install_queued_pkgs

    log "Deploying shell extras configs..."

    # Fish shell
    if [[ -d "$REPO_DIR/configs/.config/fish" ]]; then
        log "  Fish shell config..."
        manifest_begin "$HOME/.config/fish"
        deploy_tree "$REPO_DIR/configs/.config/fish" "$HOME/.config/fish"
        manifest_finish "$HOME/.config/fish"
    fi

    # Single files in shared directories: the manifest there lists only them,
    # so pruning can never touch anything else.
    deploy_single "$REPO_DIR/configs/.config" "$HOME/.config" starship.toml

    # App configs: btop, cava, kitty, foot, fuzzel, wlogout, fontconfig
    local app_configs=(btop cava kitty foot fuzzel wlogout fontconfig nvim)
    for app in "${app_configs[@]}"; do
        if [[ -d "$REPO_DIR/configs/.config/$app" ]]; then
            manifest_begin "$HOME/.config/$app"
            deploy_tree "$REPO_DIR/configs/.config/$app" "$HOME/.config/$app"
            manifest_finish "$HOME/.config/$app"
        fi
    done

    deploy_single "$REPO_DIR/configs/.local/share/bin" "$HOME/.local/share/bin" fish-guide
    if [[ "$DRY_RUN" != true && -f "$HOME/.local/share/bin/fish-guide" ]]; then
        chmod +x "$HOME/.local/share/bin/fish-guide"
    fi

    log "Shell extras deployed."
}

deploy_quickshell() {
    log "Deploying Quickshell config..."
    local src="$REPO_DIR/shell"
    local dst="$HOME/.config/quickshell/caelestia"

    # Remove symlinks (pointing to old locations)
    if [[ -L "$dst" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            echo -e "  ${BLUE}[dry-run]${NC} Would remove old symlink: $dst"
        else
            rm -f "$dst"
        fi
    fi

    manifest_begin "$dst"
    deploy_tree "$src" "$dst" "${DEPLOY_EXCLUDES[@]}"
    manifest_finish "$dst"

    # Symlink install/update scripts for settings app
    if [[ "$DRY_RUN" == true ]]; then
        echo -e "  ${BLUE}[dry-run]${NC} Would symlink install.sh/update.sh into $dst/scripts"
    else
        mkdir -p "$dst/scripts"
        ln -sf "$REPO_DIR/update.sh" "$dst/scripts/update.sh"
        ln -sf "$REPO_DIR/install.sh" "$dst/scripts/install.sh"

        # Set permissions on scripts
        chmod +x "$dst/scripts/"* &>/dev/null || true
    fi
    deploy_command "$dst/scripts/sadaf"
    check_command

    log "Quickshell config deployed."
}

# "sadaf" for the terminal. A small file and not a link, so that a rollback
# can tell whether it is still ours.
deploy_command() { # $1 = the installed command
    local target="$HOME/.local/bin/sadaf" new
    [[ -x "$1" ]] || return 0
    if [[ -e "$target" || -L "$target" ]] && ! grep -qs '^# Installed by Sadaf' "$target"; then
        warn "Keeping $target: it is not from Sadaf."
        return 0
    fi
    if [[ "$DRY_RUN" == true ]]; then
        [[ -e "$target" ]] || echo -e "  ${BLUE}[dry-run]${NC} Would install: $target"
        return 0
    fi
    new=$(mktemp)
    # shellcheck disable=SC2016  # expanded when it runs
    printf '#!/bin/sh\n# Installed by Sadaf\nexec "$HOME/.config/quickshell/caelestia/scripts/sadaf" "$@"\n' > "$new"
    if ! cmp -s "$new" "$target"; then
        journal_file "$target" "$new"
        mkdir -p "$(dirname "$target")"
        install -m 755 "$new" "$target"
    fi
    rm -f "$new"
}

command_works() { "$PLUGIN_DIR/Caelestia/bin/sadaf" --version &>/dev/null; }

# It is built with the plugin, which comes before the configs.
check_command() {
    [[ "$DRY_RUN" == true ]] || command_works || warn "Wallpapers and colour schemes will not work until you run: ./install.sh --build"
}

# ── Quickshell screencopy check & rebuild ────────────────────────────────────
# ScreencopyView (area picker, workspace overview, lock screen) lives inside
# Quickshell's own Wayland/_Screencopy QML module. If the installed quickshell
# was built without it, overview/picker render nothing. This detects that case
# and offers a scripted source rebuild with screencopy enabled (see BUILD.md
# in the quickshell repo for the full dependency list).
qs_screencopy_present() {
    local qmldirs=()
    if command -v qtpaths6 &>/dev/null; then
        qmldirs+=("$(qtpaths6 --query QT_INSTALL_QML 2>/dev/null)")
    fi
    qmldirs+=("/usr/lib/qt6/qml" "/usr/local/lib/qt6/qml")
    local d
    for d in "${qmldirs[@]}"; do
        [[ -n "$d" && -d "$d/Quickshell/Wayland/_Screencopy" ]] && return 0
    done
    return 1
}

build_quickshell_from_source() {
    log "Rebuilding Quickshell from source (screencopy enabled)..."
    local src="${QUICKSHELL_SRC:-$HOME/quickshell}"
    if [[ ! -d "$src" ]]; then
        git clone https://git.outfoxxed.me/outfoxxed/quickshell "$src" || {
            warn "quickshell clone failed."
            return 1
        }
    else
        log "Updating existing checkout at $src ..."
        git -C "$src" pull --ff-only || warn "git pull failed, building current checkout."
    fi
    cmake -GNinja -B "$src/build" -S "$src" \
        -DCMAKE_BUILD_TYPE=Release \
        -DDISTRIBUTOR="custom-caelestia" || {
        warn "quickshell cmake configure failed."
        return 1
    }
    cmake --build "$src/build" -j"$(nproc 2>/dev/null || echo 4)" || {
        warn "quickshell build failed."
        return 1
    }
    log "Installing quickshell (needs sudo)..."
    sudo cmake --install "$src/build" || {
        warn "quickshell install failed."
        return 1
    }
    if qs_screencopy_present; then
        log "Screencopy module present."
    else
        warn "Screencopy module still missing after rebuild."
        return 1
    fi
}

# A quickshell in /usr/local/bin (from an old source build) wins over the
# packaged one on PATH and silently stays on the Qt it was built for.
check_shadowed_quickshell() {
    local active
    active=$(command -v quickshell 2>/dev/null || true)
    [[ "$active" == /usr/local/bin/quickshell && -x /usr/bin/quickshell ]] || return 0
    warn "An old source build hides the packaged Quickshell: $active"
    warn "  sudo mv /usr/local/bin/quickshell /usr/local/bin/quickshell.old"
    warn "  sudo rm /usr/local/bin/qs    # link to the same old build"
    warn "Then restart the shell. The packaged one is /usr/bin/quickshell."
}

# Prefer rebuilding the package: a source build lands in /usr/local, where no
# package manager updates it.
rebuild_quickshell() {
    local helper
    helper=$(aur_helper)
    if [[ "$DRY_RUN" == true ]]; then
        echo -e "  ${BLUE}[dry-run]${NC} Would rebuild Quickshell"
        return 0
    fi
    if [[ -n "$helper" ]]; then
        log "Rebuilding the quickshell-git package with $helper..."
        "$helper" -S --rebuild --noconfirm quickshell-git || {
            warn "Rebuilding quickshell-git failed."
            return 1
        }
    else
        build_quickshell_from_source || return 1
    fi
    check_shadowed_quickshell
}

# ── C++ plugin build (one flow for install/update/build) ─────────────────────
# Incremental by default; --force-rebuild wipes build/ first. No unconditional
# sudo rm -rf. M3Shapes FetchContent install kept from the old dual paths.
# Which generator to configure the plugin build with. An existing build dir
# already pins one in its cache, and cmake refuses to mix generators, so reuse
# it; a fresh build uses Ninja.
plugin_cmake_generator() {
    local build_dir="$1" gen=""
    if [[ -f "$build_dir/CMakeCache.txt" ]]; then
        gen=$(sed -n 's/^CMAKE_GENERATOR:INTERNAL=//p' "$build_dir/CMakeCache.txt")
    fi
    echo "${gen:-Ninja}"
}

# qml_module installs each C++ backing library into Caelestia/lib and the
# plugin finds it through RUNPATH "$ORIGIN:$ORIGIN/../lib". Legacy
# build-plugin.sh copies left duplicates beside the plugins, where $ORIGIN
# wins, so a stale duplicate silently masks the library just installed (it
# kept a pre-RoundedMask Components lib alive through an upgrade).
prune_shadowed_backing_libs() {
    local install_dir="$1" module_lib name
    for module_lib in "$install_dir"/Caelestia/*/libcaelestia-*.so; do
        [[ -e "$module_lib" ]] || continue
        if [[ "$module_lib" == "$install_dir/Caelestia/lib/"* ]]; then
            continue
        fi
        if [[ "$module_lib" == *plugin.so ]]; then
            continue
        fi
        name=$(basename "$module_lib")
        if [[ -e "$install_dir/Caelestia/lib/$name" ]]; then
            log "Removing shadowed backing library: $module_lib"
            sudo rm -f "$module_lib"
        fi
    done
}

build_plugin() {
    local build_dir="$REPO_DIR/build"
    if [[ "$FORCE_REBUILD" == true && -d "$build_dir" ]]; then
        if [[ "$DRY_RUN" == true ]]; then
            echo -e "  ${BLUE}[dry-run]${NC} Would wipe build dir (clean rebuild): $build_dir"
        else
            log "Clean rebuild requested — wiping build dir..."
            rm -rf "$build_dir"
        fi
    fi
    if [[ "$DRY_RUN" == true ]]; then
        echo -e "  ${BLUE}[dry-run]${NC} Would rebuild + install C++ plugin"
        return 0
    fi
    log "Building C++ plugin..."
    mkdir -p "$build_dir"
    local generator
    generator=$(plugin_cmake_generator "$build_dir")
    if [[ "$generator" != "Ninja" ]]; then
        log "Reusing existing build generator: $generator"
    fi
    cmake -B "$build_dir" -S "$REPO_DIR" -G "$generator" \
        -DCMAKE_BUILD_TYPE=Release \
        -DENABLE_MODULES="plugin;m3shapes" || {
        warn "cmake configuration failed. Check that cmake and ninja are installed."
        return 1
    }
    cmake --build "$build_dir" -j"$(nproc 2>/dev/null || echo 4)" || {
        warn "Plugin build failed. See output above for details."
        return 1
    }

    log "Installing plugin..."
    local install_dir="$PLUGIN_DIR"
    journal_plugin
    # One root command, so the desktop asks for the password once, and
    # cancelling it stops here. The plugin loader searches ../lib, so the tree
    # must stay readable for the user; cmake --install can leave 750 dirs.
    # shellcheck disable=SC2016  # expanded by the root shell
    sudo sh -c '
        set -e
        cmake --install "$1" --prefix /
        chmod -R a+rX "$3/Caelestia"
        if [ -d "$2" ]; then
            cmake --install "$2" --prefix /
            chmod -R a+rX "$3/M3Shapes"
        fi' sh "$build_dir" "$build_dir/_deps/m3shapes_external-build" "$install_dir" || {
        warn "Plugin install failed or was cancelled."
        [[ -n "$JOURNAL_DIR" ]] && rm -f "$JOURNAL_DIR/plugin.tar.gz"
        return 1
    }
    prune_shadowed_backing_libs "$install_dir"
    touch "$build_dir/.plugin_build_stamp"
    log "Plugin installed."
}

# Plugin rebuild trigger: sources, headers, shaders and CMake changes all count.
# $1 = stamp file, $2 = plugin source root (defaults to this repo's).
plugin_sources_newer_than() {
    local stamp="$1" root="${2:-$REPO_DIR/shell/plugin}"
    [[ -f "$stamp" ]] || return 0
    # -print -quit: exit after the first newer file so grep -q can't close
    # the pipe early and SIGPIPE find into a false "unchanged" under pipefail.
    find "$root" -type f \
        \( -name "*.hpp" -o -name "*.cpp" -o -name "*.h" -o -name "*.cc" -o -name "*.frag" -o -name "*.vert" -o -name "CMakeLists.txt" \) \
        -newer "$stamp" -print -quit 2>/dev/null | grep -q .
}

build_plugin_if_changed() {
    if [[ "$BUILD_CMD" != true && "$FORCE" != true ]]; then
        # update without --build: only rebuild when sources are newer than stamp.
        local stamp="$REPO_DIR/build/.plugin_build_stamp"
        if [[ -f "$stamp" ]] && ! plugin_sources_newer_than "$stamp"; then
            log "Plugin source unchanged — skipping rebuild (use --build to force)."
            return 0
        fi
    fi
    build_plugin
}

cmd_build() {
    if [[ $EUID -eq 0 ]]; then
        warn "Running as root. Run as a normal user instead."
        exit 1
    fi
    ensure_sudo
    journal_begin
    build_plugin
    journal_finish
    if [[ "$REBUILD_QS" == true ]]; then rebuild_quickshell; fi
}

# ── Read-only status check for GUI integration ───────────────────────────────
# Machine-readable output, no side effects (no fetch, no file changes).
# Exit: 0 = up to date, 1 = updates available, 2 = error.
# "2.1.0", or "2.1.0 (+3 changes, 1a2b3c4)" between releases.
repo_version() {
    local version described extra=""
    version=$(cat "$REPO_DIR/shell/VERSION" 2>/dev/null || echo unknown)
    described=$(git -C "$REPO_DIR" describe --tags --long --match "v$version" 2>/dev/null || true)
    if [[ "$described" =~ -([0-9]+)-g([0-9a-f]+)$ && "${BASH_REMATCH[1]}" != 0 ]]; then
        extra=" (+${BASH_REMATCH[1]} changes, ${BASH_REMATCH[2]})"
    fi
    echo "$version$extra"
}

cmd_check() {
    git -C "$REPO_DIR" rev-parse --git-dir >/dev/null 2>&1 || {
        echo "REPO_DIR=$REPO_DIR"
        echo "ERROR=not a git repository"
        return 2
    }

    local branch remote_sha="" ahead=0 behind=0 dirty stale base="" error=""
    branch=$(git -C "$REPO_DIR" branch --show-current 2>/dev/null || true)

    if [[ -z "$branch" ]]; then
        error="not on a branch"
    # Time limits: a stalled connection must not leave "Checking…" up forever.
    elif ! remote_sha=$(GIT_TERMINAL_PROMPT=0 timeout "${CHECK_TIMEOUT:-15}" git -C "$REPO_DIR" ls-remote origin "refs/heads/$branch" 2>/dev/null); then
        error="could not reach origin"
    fi
    remote_sha="${remote_sha%%[[:space:]]*}"

    if [[ -n "$remote_sha" ]]; then
        base="$remote_sha"
        # Commits we do not have cannot be counted. Get the objects only: no
        # ref moves and FETCH_HEAD stays, so this is still read-only.
        if ! git -C "$REPO_DIR" cat-file -e "$remote_sha^{commit}" 2>/dev/null; then
            GIT_TERMINAL_PROMPT=0 timeout 60 git -C "$REPO_DIR" fetch --quiet --no-tags --no-write-fetch-head \
                --refmap= origin "refs/heads/$branch" 2>/dev/null || true
        fi
    elif git -C "$REPO_DIR" rev-parse -q --verify '@{u}' >/dev/null 2>&1; then
        base='@{u}'   # offline: the last fetched state is the best we have
    fi
    if [[ -n "$base" ]]; then
        ahead=$(git -C "$REPO_DIR" rev-list --count "$base"..HEAD 2>/dev/null || echo 0)
        # Still unknown? Then there is at least one commit we are missing.
        behind=$(git -C "$REPO_DIR" rev-list --count HEAD.."$base" 2>/dev/null || echo 1)
    fi

    if [[ -n "$(git -C "$REPO_DIR" status --porcelain 2>/dev/null)" ]]; then
        dirty=true
    else
        dirty=false
    fi

    local stamp_file="$REPO_DIR/build/.plugin_build_stamp"
    if plugin_sources_newer_than "$stamp_file"; then
        stale=true
    else
        stale=false
    fi

    echo "REPO_DIR=$REPO_DIR"
    echo "VERSION=$(repo_version)"
    echo "BRANCH=$branch"
    echo "AHEAD=$ahead"
    echo "BEHIND=$behind"
    echo "DIRTY=$dirty"
    echo "PLUGINS_STALE=$stale"
    [[ "$behind" == 0 || -z "$base" ]] || incoming_commits "$base" 30 | sed 's/^/COMMIT=/'
    if [[ -n "$error" ]]; then
        echo "ERROR=$error"
        return 2
    fi

    if [[ "$behind" != "0" || "$stale" == "true" ]]; then
        return 1
    fi
    return 0
}

# ── Section detection (ported from update.sh) ────────────────────────────────
# Detect which sections are installed by checking if target dirs exist.
detect_sections() {
    SECTION_HYPRLAND=false
    SECTION_SHELL_EXTRAS=false
    SECTION_QUICKSHELL=false

    [[ -d "$HOME/.config/hypr/hyprland" ]] && SECTION_HYPRLAND=true
    [[ -d "$HOME/.config/quickshell/caelestia" && ! -L "$HOME/.config/quickshell/caelestia" ]] && SECTION_QUICKSHELL=true
    # Not just "fish exists": plenty of people have their own fish config, and
    # this section also deploys kitty, btop, nvim and others.
    [[ -f "$HOME/.config/fish/.deploy-manifest" ]] && SECTION_SHELL_EXTRAS=true
    # explicit 0: an empty HOME must not abort the caller under `set -e`
    return 0
}

# ── Git pull (ported from update.sh) ─────────────────────────────────────────
# Subjects of the commits an update would bring, newest first.
incoming_commits() { # $1=upstream commit, $2=how many at most
    git -C "$REPO_DIR" log --no-merges --format='%s' -n "$2" HEAD.."$1" 2>/dev/null || true
}

git_pull_latest() {
    git -C "$REPO_DIR" rev-parse --git-dir &>/dev/null || return 0
    # Set when this process was started by the installer that just pulled.
    [[ -z "${CAELESTIA_PULLED:-}" ]] || return 0

    if [[ -n "$(git -C "$REPO_DIR" ls-files --unmerged)" ]]; then
        err "$REPO_DIR has unresolved merge conflicts. Resolve them, then update again."
    fi
    local branch before out
    branch=$(git -C "$REPO_DIR" branch --show-current)
    if [[ -z "$branch" ]]; then
        warn "The repo is not on a branch; deploying the current checkout."
        return 0
    fi

    log "Fetching latest changes..."
    if ! out=$(git -C "$REPO_DIR" fetch origin "$branch" 2>&1); then
        warn "Could not fetch '$branch' from origin; deploying the current checkout."
        echo "$out" | tail -n 3
        return 0
    fi
    before=$(git -C "$REPO_DIR" rev-parse HEAD)
    if git -C "$REPO_DIR" merge-base --is-ancestor FETCH_HEAD HEAD; then
        log "Repository already up to date."
        return 0
    fi

    log "What is new:"
    incoming_commits FETCH_HEAD 15 | sed 's/^/    /'
    log "Merging the latest '$branch'..."
    # Nothing is deployed from a tree that did not merge cleanly: conflict
    # markers in a live config break the desktop.
    if ! out=$(git -C "$REPO_DIR" merge --no-edit FETCH_HEAD 2>&1); then
        echo "$out" | tail -n 12
        git -C "$REPO_DIR" merge --abort &>/dev/null || true
        err "Could not merge the update with your changes in $REPO_DIR; nothing was deployed. Commit or resolve them there, then update again."
    fi

    if ! git -C "$REPO_DIR" diff --quiet "$before" HEAD -- install.sh; then
        log "The installer itself was updated; continuing with the new one."
        local args=(${ORIG_ARGS[@]+"${ORIG_ARGS[@]}"})
        [[ "${#args[@]}" -gt 0 ]] || args=(--update)
        CAELESTIA_PULLED=1 exec bash "$REPO_DIR/install.sh" "${args[@]}"
    fi
    echo ""
}

# ── Safety backup (ported from update.sh) ────────────────────────────────────
backup_targets() {
    if [[ "$BACKUP" == "true" && "$DRY_RUN" != "true" ]]; then
        local ts
        ts=$(date +%Y%m%d%H%M%S)
        local dirs=()
        [[ "$SECTION_HYPRLAND" == "true" ]] && dirs+=("$HOME/.config/hypr")
        [[ "$SECTION_QUICKSHELL" == "true" ]] && dirs+=("$HOME/.config/quickshell/caelestia")
        [[ "$SECTION_SHELL_EXTRAS" == "true" ]] && dirs+=("$HOME/.config/fish" "$HOME/.config/btop" "$HOME/.config/cava" "$HOME/.config/kitty" "$HOME/.config/foot" "$HOME/.config/fuzzel" "$HOME/.config/wlogout" "$HOME/.config/nvim")
        for d in "${dirs[@]}"; do
            if [[ -d "$d" ]]; then
                local backup_dir="${d}.bak.${ts}"
                log "Backing up $(basename "$d") → $(basename "$backup_dir")"
                cp -a "$d" "$backup_dir"
            fi
        done
        echo ""
    fi
}

# ── Commands ─────────────────────────────────────────────────────────────────
# Headless install (Nexus "Deploy configurations"): --no-install additionally
# skips packages, the plugin build, and the sudo check, so the run needs no
# tty and always works headless from the settings app.
cmd_install() {
    if [[ "$NO_INSTALL" != true ]]; then
        if [[ $EUID -eq 0 ]]; then
            warn "Running as root. Run as a normal user — the script will ask for sudo when needed."
            exit 1
        fi
        ensure_sudo
        deploy_core
    fi
    install_sections
    log "Deployment complete!"
    report_failed_pkgs
}

ensure_sudo() {
    [[ "$DRY_RUN" != true ]] && has_tty || return 0
    log "Checking sudo access... (you may be prompted)"
    command sudo -v || err "sudo required."
    # Building packages takes longer than sudo remembers the password, and a question would be hidden by the progress line
    (while sleep 50 && kill -0 "$$" 2>/dev/null; do command sudo -n -v || exit 0; done) </dev/null >/dev/null 2>&1 &
}

# Everything after the core packages, for the sections that are switched on.
install_sections() {
    refuse_undone_version
    journal_begin
    # --no-install only copies files; it does not even look at git
    if [[ -n "$JOURNAL_DIR" && "$NO_INSTALL" != true ]]; then version_id > "$JOURNAL_DIR/id"; fi
    [[ "${SEL[hyprland]}" == 1 ]] && deploy_hyprland
    [[ "${SEL[shell_extras]}" == 1 ]] && deploy_shell_extras
    if [[ "${SEL[quickshell]}" == 1 ]]; then
        # Plugin first: QML that uses a type the installed plugin lacks breaks
        # the running shell, so a failed build must stop before the QML lands.
        if [[ "$NO_INSTALL" != true ]]; then
            build_plugin || err "Plugin build failed; the shell config was left as it was."
        fi
        deploy_quickshell
    fi
    journal_finish
    if [[ "$NO_INSTALL" != true ]]; then
        if [[ "$REBUILD_QS" == true ]]; then
            rebuild_quickshell || warn "Quickshell was not rebuilt."
        elif [[ "$DRY_RUN" != true ]] && ! qs_screencopy_present; then
            warn "Quickshell screencopy module not found (overview/picker will be broken)."
            warn "Fix it with: ./install.sh --rebuild-quickshell"
        fi
        check_shadowed_quickshell
    fi
    return 0
}

report_failed_pkgs() {
    [[ "${#FAILED_PKGS[@]}" -eq 0 ]] && return 0
    warn "These packages could not be installed: ${FAILED_PKGS[*]}"
    return 1
}

cmd_update() {
    echo "═══════════════════════════════════════════════════════════════"
    echo "  Updating Sadaf"
    echo "═══════════════════════════════════════════════════════════════"
    echo ""

    STAT_ADDED=0; STAT_UPDATED=0; STAT_KEPT=0; STAT_TAKEN=0; STAT_IGNORED=0
    CONFLICT_APPLY=""; CONFLICT_QUIT=false

    detect_sections
    [[ "$SECTION_HYPRLAND" == true ]] && log "Detected: Hyprland config" || warn "Not found: Hyprland config (~/.config/hypr/hyprland) — skipping"
    [[ "$SECTION_QUICKSHELL" == true ]] && log "Detected: Quickshell config" || warn "Not found: Quickshell config (~/.config/quickshell/caelestia) — skipping"
    [[ "$SECTION_SHELL_EXTRAS" == true ]] && log "Detected: Shell extras (fish)" || warn "Shell extras were not installed by this repo — skipping (add them with --install)"
    echo ""

    # --dry-run promises "change nothing": never touch the host repo's git state.
    [[ "$DRY_RUN" != true ]] && git_pull_latest
    refuse_undone_version
    [[ "$BACKUP" == true ]] && backup_targets
    journal_begin
    if [[ -n "$JOURNAL_DIR" ]]; then
        git -C "$REPO_DIR" log -1 --format='%h %s' > "$JOURNAL_DIR/version" 2>/dev/null || true
        version_id > "$JOURNAL_DIR/id"
    fi

    # User-passed --no-install also skips the plugin build (show_usage's
    # "skip packages + plugin build" contract); otherwise rebuild-if-changed.
    # Before any config is written: see install_sections.
    local stamp="$REPO_DIR/build/.plugin_build_stamp" stamp_before
    stamp_before=$(stat -c %y "$stamp" 2>/dev/null || true)
    if [[ "$SECTION_QUICKSHELL" == true && "$NO_INSTALL_USER" != true ]]; then
        build_plugin_if_changed || err "Plugin build failed; no configs were changed."
    fi

    # Update never installs packages: force NO_INSTALL for the deployers only.
    # UPDATE_QUIET silences install_pkg's skip-log wording, which would blame a
    # flag the user never passed.
    local saved_no_install=$NO_INSTALL
    local saved_update_quiet=$UPDATE_QUIET
    NO_INSTALL=true
    UPDATE_QUIET=true
    [[ "$SECTION_HYPRLAND" == true ]] && deploy_hyprland
    [[ "$SECTION_SHELL_EXTRAS" == true ]] && deploy_shell_extras
    [[ "$SECTION_QUICKSHELL" == true ]] && deploy_quickshell
    NO_INSTALL=$saved_no_install
    UPDATE_QUIET=$saved_update_quiet
    journal_finish

    if [[ "$REBUILD_QS" == true ]]; then
        rebuild_quickshell || warn "Quickshell was not rebuilt."
    else
        check_shadowed_quickshell
    fi

    if [[ "$DRY_RUN" != true ]] && command -v hyprctl &>/dev/null && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        log "Reloading Hyprland..."
        hyprctl reload &>/dev/null || true
    fi
    report_update_summary
    log "Update complete! (undo: ./install.sh --rollback)"
    # Last, because it is easy to miss: the running shell shows new options that the old plugin does not know
    if [[ "$(stat -c %y "$stamp" 2>/dev/null || true)" != "$stamp_before" ]]; then
        warn "One more step: press Ctrl+Super+R to restart the shell. Until then, new options do nothing."
        if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl &>/dev/null; then
            hyprctl notify 0 15000 0 "  Sadaf is updated. Press Ctrl+Super+R to restart the shell." &>/dev/null || true
        fi
    fi
}

cmd_install_interactive() {
    while true; do
        show_menu
        read -r -p "Enter choice(s) (e.g. 2 3) or press Enter to install: " input

        # Empty input defaults to install
        if [[ -z "$input" ]]; then
            input="i"
        fi

        IFS=', ' read -ra choices <<< "$input"
        for choice in "${choices[@]}"; do
            case "$choice" in
                1) ;; # core — always on
                2) SEL[hyprland]=$(( 1 - SEL[hyprland] )) ;;
                3) SEL[shell_extras]=$(( 1 - SEL[shell_extras] )) ;;
                4) SEL[quickshell]=$(( 1 - SEL[quickshell] )) ;;
                [sS])
                    show_summary
                    read -r -p "Press Enter to continue..." _
                    break
                    ;;
                [Ii])
                    show_summary
                    read -r -p "Proceed with installation? [Y/n]: " confirm
                    [[ "${confirm,,}" == "n" ]] && break

                    echo ""
                    c_cyan "Starting installation..."
                    echo ""

                    deploy_core
                    install_sections
                    report_failed_pkgs || true

                    echo ""
                    c_green "═══════════════════════════════════════════════"
                    c_green "Installation complete!"
                    c_green "═══════════════════════════════════════════════"
                    echo ""
                    echo "  Keybinds:"
                    echo "    Super            - Launcher"
                    echo "    Super + I        - Settings (Nexus)"
                    echo "    Super + D        - Dashboard"
                    echo "    Super + A        - Sidebar"
                    echo "    Ctrl + Alt + Del - Session menu"
                    echo "    Super + V        - Clipboard"
                    echo "    Super + Period   - Emoji picker"
                    echo ""
                    echo "  Start: Log out and back in, or run: hyprctl reload"
                    echo ""
                    exit 0
                    ;;
                [Qq])
                    c_yellow "Installation cancelled."
                    exit 0
                    ;;
            esac
        done
    done
}

# ── Doctor ───────────────────────────────────────────────────────────────────
# Read-only health check. "problem" lines decide the exit code (1); "note"
# lines are worth knowing but nothing is broken.
DOCTOR_PROBLEMS=0
DOCTOR_NOTES=0
_doc_ok()      { echo -e "  ${GREEN}✓${NC} $1"; }
_doc_note()    { echo -e "  ${YELLOW}!${NC} $1"; [[ -n "${2:-}" ]] && echo "      → $2"; DOCTOR_NOTES=$((DOCTOR_NOTES + 1)); }
_doc_problem() { echo -e "  ${RED}✗${NC} $1"; [[ -n "${2:-}" ]] && echo "      → $2"; DOCTOR_PROBLEMS=$((DOCTOR_PROBLEMS + 1)); }
_doc_missing_libs() { ldd "$@" 2>/dev/null | awk '/not found/ {print $1}' | sort -u | paste -sd' '; }

# The package list lives in deploy_core; ask it instead of keeping a copy.
_core_packages() {
    (
        # shellcheck disable=SC2329  # called by deploy_core
        install_pkg() { echo "pkg:$1"; }
        # shellcheck disable=SC2329
        install_queued_pkgs() { :; }
        # shellcheck disable=SC2329
        enable_pipewire() { :; }
        deploy_core
    ) | sed -n 's/^pkg://p'
}

_doctor_quickshell() {
    echo "Quickshell"
    local bin missing out
    bin=$(command -v quickshell 2>/dev/null || true)
    if [[ -z "$bin" ]]; then
        _doc_problem "Quickshell is not installed." "./install.sh --install"
        return
    fi
    if [[ "$bin" == /usr/local/bin/quickshell && -x /usr/bin/quickshell ]]; then
        _doc_problem "An old build in /usr/local hides the packaged Quickshell." \
            "sudo mv $bin $bin.old; sudo rm /usr/local/bin/qs"
    fi
    missing=$(_doc_missing_libs "$bin")
    if [[ -n "$missing" ]]; then
        _doc_problem "Quickshell cannot start, libraries are missing: $missing" "./install.sh --rebuild-quickshell"
    elif ! out=$(timeout 10 "$bin" --version 2>&1); then
        _doc_problem "Quickshell does not run: $(tail -n 1 <<<"$out")" "./install.sh --rebuild-quickshell"
    elif grep -qi 'built against qt' <<<"$out"; then
        _doc_problem "Quickshell was built for another Qt version." "./install.sh --rebuild-quickshell"
    else
        _doc_ok "$(head -n 1 <<<"$out")"
    fi
    qs_screencopy_present || _doc_problem "Screen capture is missing; the overview and region picker will not work." "./install.sh --rebuild-quickshell"
}

_doctor_plugin() {
    echo "Plugin"
    if [[ ! -d "$PLUGIN_DIR/Caelestia" ]]; then
        _doc_problem "The Caelestia plugin is not installed." "./install.sh --build"
        return
    fi
    local libs=() missing lib shadowed="" stamp="$REPO_DIR/build/.plugin_build_stamp"
    while IFS= read -r lib; do libs+=("$lib"); done < <(find "$PLUGIN_DIR/Caelestia" "$PLUGIN_DIR/M3Shapes" -name '*.so' 2>/dev/null)
    missing=""
    [[ "${#libs[@]}" -gt 0 ]] && missing=$(_doc_missing_libs "${libs[@]}")
    for lib in ${libs[@]+"${libs[@]}"}; do
        [[ "$lib" == */lib/* || "$lib" == *plugin.so ]] && continue
        [[ -e "$PLUGIN_DIR/Caelestia/lib/$(basename "$lib")" && "$lib" == */Caelestia/*/* ]] && shadowed+=" $lib"
    done
    if [[ -n "$missing" ]]; then
        _doc_problem "The plugin cannot load, libraries are missing: $missing" "./install.sh --build"
    elif [[ -n "$shadowed" ]]; then
        _doc_problem "Old plugin files hide the new ones:$shadowed" "./install.sh --build"
    elif [[ ! -f "$stamp" ]]; then
        _doc_note "Cannot tell whether the plugin is current: it was not built from this folder." "./install.sh --build"
    elif plugin_sources_newer_than "$stamp"; then
        _doc_problem "The plugin is older than its source." "./install.sh --update"
    elif ! command_works; then
        _doc_problem "The sadaf command does not run; wallpapers and colour schemes do not work." "./install.sh --build"
    else
        _doc_ok "Installed and up to date"
    fi
}

_doctor_packages() {
    echo "Packages"
    command -v pacman &>/dev/null || { _doc_note "Not an Arch system; packages were not checked."; return; }
    local pkgs missing
    mapfile -t pkgs < <(_core_packages)
    # -T prints what is not satisfied and knows about "provides".
    missing=$(pacman -T "${pkgs[@]}" 2>/dev/null | paste -sd' ' || true)
    if [[ -n "$missing" ]]; then
        _doc_problem "Missing: $missing" "./install.sh --install"
    else
        _doc_ok "All ${#pkgs[@]} required packages are installed"
    fi
}

_doctor_config() {
    echo "Configuration"
    local before=$((DOCTOR_PROBLEMS + DOCTOR_NOTES)) mf dst rel rest gone=0 first="" conflicted="" json out
    while IFS= read -r mf; do
        dst=$(dirname "$mf")
        while IFS=$'\t' read -r rel rest; do
            [[ -n "$rel" ]] || continue
            if [[ ! -e "$dst/$rel" ]]; then
                should_ignore "$rel" "$dst/$rel" && continue
                gone=$((gone + 1)); first="${first:-$dst/$rel}"
            elif [[ -f "$dst/$rel" ]] && grep -qE '^(<<<<<<<|>>>>>>>) ' "$dst/$rel" 2>/dev/null; then
                conflicted="$dst/$rel"
            fi
        done < "$mf"
    done < <(find "$HOME/.config" "$HOME/.local/share/bin" -maxdepth 4 -name .deploy-manifest 2>/dev/null)
    [[ "$gone" -gt 0 ]] && _doc_problem "$gone installed files are missing, e.g. $first" "./install.sh --update"
    if [[ -s "$ROLLBACK_ROOT/undone" ]]; then
        _doc_note "The last update was undone because the shell did not start: $(sed -n 2p "$ROLLBACK_ROOT/undone")" "update again when there is a newer version"
    fi
    [[ -n "$conflicted" ]] && _doc_problem "Merge conflict markers in $conflicted" "fix that file, or: ./install.sh --rollback"

    while IFS= read -r rel; do
        _doc_problem "Broken link: $rel" "./install.sh --update, or delete it"
    done < <(find "$HOME/.config/hypr" "$HOME/.config/quickshell/caelestia" -xtype l 2>/dev/null | head -n 5)

    json="$HOME/.config/caelestia/shell.json"
    if [[ -f "$json" ]] && command -v jq &>/dev/null && ! out=$(jq empty "$json" 2>&1); then
        _doc_problem "Your settings file is not valid JSON: $json" "$(head -n 1 <<<"$out")"
    fi
    if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl &>/dev/null; then
        out=$(timeout 5 hyprctl configerrors 2>/dev/null | grep -vE '^[[:space:]]*(no errors)?[[:space:]]*$' || true)
        [[ -n "$out" ]] && _doc_problem "Hyprland reports config errors:" "$(head -n 3 <<<"$out")"
    fi
    [[ "$before" -eq $((DOCTOR_PROBLEMS + DOCTOR_NOTES)) ]] && _doc_ok "Files, links and settings look right"
    return 0
}

_doctor_session() {
    echo "Running shell"
    local pids=() pid log errors
    while IFS= read -r pid; do pids+=("$pid"); done < <(pgrep -u "$(id -u)" -f '^([^ ]*/)?(qs|quickshell) .*caelestia' 2>/dev/null)
    if [[ "${#pids[@]}" -eq 0 ]]; then
        _doc_note "The shell is not running." "./restart.sh"
    else
        if [[ "${#pids[@]}" -gt 1 ]]; then
            _doc_problem "${#pids[@]} shells are running at the same time." "./restart.sh"
        elif grep -qE '(Caelestia|M3Shapes)/.*\(deleted\)' "/proc/${pids[0]}/maps" 2>/dev/null; then
            _doc_note "The shell still uses the plugin from before the last update." "./restart.sh"
        else
            _doc_ok "Running with the installed plugin"
        fi
        log=$(timeout 10 quickshell -c caelestia log 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' || true)
        errors=$(grep -cE '^ *([0-9:. -]+)?ERROR' <<<"$log" || true)
        if [[ "$errors" -gt 0 ]]; then
            _doc_problem "$errors errors in the shell log, the last one:" "$(grep -E '^ *([0-9:. -]+)?ERROR' <<<"$log" | tail -n 1 | cut -c1-160)"
        else
            _doc_ok "No errors in the log"
        fi
    fi

    local svc
    for svc in pipewire wireplumber; do
        systemctl --user is-active --quiet "$svc" 2>/dev/null || _doc_problem "$svc is not running; there will be no sound." "systemctl --user enable --now $svc"
    done
    pgrep -u "$(id -u)" -f 'polkit.*agent|polkit-(gnome|kde|mate)' &>/dev/null \
        || _doc_note "No password-window agent is running; Settings cannot install updates." "systemctl --user start hyprpolkitagent"
}

cmd_doctor() {
    DOCTOR_PROBLEMS=0; DOCTOR_NOTES=0
    detect_sections
    if [[ -n "$(git -C "$REPO_DIR" ls-files --unmerged 2>/dev/null)" ]]; then
        echo "Project folder"
        _doc_problem "$REPO_DIR has an unfinished merge; updates will refuse to run." "resolve it, or: git -C $REPO_DIR merge --abort"
    fi
    _doctor_quickshell
    _doctor_plugin
    _doctor_packages
    _doctor_config
    _doctor_session
    echo ""
    if [[ "$DOCTOR_PROBLEMS" -eq 0 ]]; then
        echo "No problems found ($DOCTOR_NOTES notes)."
        return 0
    fi
    echo "$DOCTOR_PROBLEMS problems, $DOCTOR_NOTES notes. Nothing was changed."
    return 1
}

show_top_menu() {
    while true; do
        clear 2>/dev/null || true
        c_cyan "╔════════════════════════════════════════════════════════════════╗"
        c_cyan "║                 Sadaf setup                                    ║"
        c_cyan "╚════════════════════════════════════════════════════════════════╝"
        echo ""
        c_yellow "  [1] Install  - packages + configs + plugin"
        c_yellow "  [2] Update   - refresh deployed configs"
        c_yellow "  [3] Check    - read-only repo status"
        c_yellow "  [4] Build    - rebuild the C++ plugin"
        c_yellow "  [5] Rollback - undo the last update"
        c_yellow "  [6] Doctor   - look for problems"
        c_yellow "  [7] Quit"
        echo ""
        local choice
        read -r -p "  → " choice || exit 0
        case "$choice" in
            1|i|I) MODE="install"; return 0 ;;
            2|u|U) MODE="update"; return 0 ;;
            3|c|C) MODE="check"; return 0 ;;
            4|b|B) MODE="build"; return 0 ;;
            5|r|R) MODE="rollback"; return 0 ;;
            6|d|D) MODE="doctor"; return 0 ;;
            7|q|Q) c_yellow "Cancelled."; exit 0 ;;
            *) warn "Invalid choice: $choice" ;;
        esac
    done
}

# ── Main ──────────────────────────────────────────────────────────────────────
# If CI_TEST=true, only define functions, don't run the installer
if [[ "${CI_TEST:-false}" != "true" ]]; then
parse_args "$@"
load_ignore_patterns

if [[ "$MODE" == "menu" ]]; then
    show_top_menu
fi
survive_lost_output

case "$MODE" in
    check)
        # (if-condition is exempt from set -e, so the 1/2 codes survive.)
        if cmd_check; then exit 0; else exit $?; fi
        ;;
    install)
        if [[ "$NON_INTERACTIVE" == true || "$DRY_RUN" == true ]]; then cmd_install; else
            # interactive: root/sudo check then section menu
            [[ $EUID -eq 0 ]] && { warn "Run as a normal user."; exit 1; }
            ensure_sudo
            cmd_install_interactive
        fi
        ;;
    update)  cmd_update ;;
    build)   cmd_build ;;
    # (an if-condition is exempt from set -e, so a failing probe cannot abort)
    version) echo "Sadaf $(repo_version)"; exit 0 ;;
    doctor)  if cmd_doctor; then exit 0; else exit 1; fi ;;
    rollback) cmd_rollback; exit $? ;;
    quickshell) rebuild_quickshell ;;
esac
exit 0
fi
