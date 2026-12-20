#!/usr/bin/env bash
set -euo pipefail

name="${1:-}"
vol="${2:-0.55}"
[[ -z "$name" ]] && exit 0

mute_flag="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/zelda-sfx-muted"
[[ -f "$mute_flag" ]] && exit 0

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
search_dirs=(
    "${XDG_DATA_HOME:-$HOME/.local/share}/sounds/zelda"
    "$script_dir/../assets/sounds/zelda"
)

for dir in "${search_dirs[@]}"; do
    for ext in wav ogg flac mp3; do
        f="$dir/$name.$ext"
        if [[ -f "$f" ]]; then
            exec pw-play --volume="$vol" "$f" >/dev/null 2>&1
        fi
    done
done

exit 0
