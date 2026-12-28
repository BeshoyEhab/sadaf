#!/usr/bin/env bash
# Delete cached notification pictures that no saved notification uses any more.
# Usage: prune_notif_images.sh <cache folder> <notifs.json>
# Pictures of the last hour stay: their notification may not be saved yet.
dir="$1" saved="$2"
[[ -n "$dir" && -d "$dir" && -r "$saved" ]] || exit 0
find "$dir" -maxdepth 1 -type f -name '*.png' -mmin +60 -printf '%f\n' \
    | grep -xE '[0-9a-f]{16}\.png' \
    | grep -vxFf <(grep -oE '[0-9a-f]{16}\.png' "$saved") \
    | while IFS= read -r name; do rm -f -- "$dir/$name"; done
exit 0
