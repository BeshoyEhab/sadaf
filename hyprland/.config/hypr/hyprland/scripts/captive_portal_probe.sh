#!/usr/bin/env bash
# captive_portal_probe.sh <url>
#
# Classify <url> as online / portal / unknown. Prints exactly one line to
# stdout: "<classification> <url> <http-status>" (unknown -> the observed
# status, or 000 when no HTTP response was received at all).
# An https URL is probed first; if TLS cannot complete, the same resource is
# retried once over http (see the https-first comment below).
# Diagnostics, if any, go to stderr.
# Exit status: 0 online, 1 portal (login needed), 2 unknown or usage error.
set -uo pipefail

if [[ $# -lt 1 || -z "${1:-}" ]]; then
    printf 'Usage: %s <url>\n' "$0" >&2
    exit 2
fi

url="$1"
body="$(mktemp)"
trap 'rm -f "$body"' EXIT

http=""
redirect=""
curl_rc=0

# One request; deliberately no -L: redirects must be observed, not followed.
# %{redirect_url} is populated from a 3xx Location header anyway.
probe_once() { # <url>
    local out
    out="$(curl -s -m 8 -o "$body" -w '%{http_code} %{redirect_url}' "$1")"
    curl_rc=$?
    http=""
    redirect=""
    read -r http redirect <<<"$out"
}

probe_once "$url"

# https-first. An ISP redirection page (TE Data's megaplusredirection, and
# others) rewrites EVERY plain-HTTP request with a 3xx, paid or not, while
# HTTPS passes untouched — so an http-only probe reports "portal" forever on
# a network that is actually online. TLS cannot be rewritten without a
# certificate error, so a completed HTTPS exchange is authoritative. When TLS
# cannot complete (handshake/resolve/connect failure, timeout), the same
# resource is retried once over plain http, where a REAL captive portal —
# which blocks or resets TLS — shows its redirect. Never downgrade a
# completed https response.
if [[ "$url" == https://* && ( -z "$http" || "$http" == "000" ) ]]; then
    url="http://${url#https://}"
    probe_once "$url"
fi

case "$curl_rc" in
    6|7|28) # resolve failure, connect failure, timeout
        printf 'unknown %s 000\n' "$url"
        exit 2
        ;;
esac

if [[ -z "$http" ]]; then
    printf 'unknown %s 000\n' "$url"
    exit 2
fi

body_head="$(head -c 256 "$body")"

if [[ "$http" == "204" || "$body_head" == "NetworkManager is online"* ]]; then
    printf 'online %s %s\n' "$url" "$http"
    exit 0
fi

case "$http" in
    3??)
        if [[ -n "$redirect" ]]; then
            printf 'portal %s %s\n' "$redirect" "$http"
        else
            printf 'portal %s %s\n' "$url" "$http"
        fi
        exit 1
        ;;
    2??)
        printf 'portal %s %s\n' "$url" "$http"
        exit 1
        ;;
esac

# Not 2xx/3xx: report the status we actually observed (000 stays reserved
# for "no HTTP response", handled above).
printf 'unknown %s %s\n' "$url" "$http"
exit 2
