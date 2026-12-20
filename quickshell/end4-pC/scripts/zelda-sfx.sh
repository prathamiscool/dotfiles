#!/usr/bin/env bash
set -euo pipefail

name="${1:-}"
vol="${2:-0.55}"
[[ -z "$name" ]] && exit 0

mute_flag="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/zelda-sfx-muted"
[[ -f "$mute_flag" ]] && exit 0

stamp_file="${XDG_RUNTIME_DIR:-/tmp}/zelda-last-save-ms"
now_ms=$(( $(date +%s%N) / 1000000 ))

if [[ "$name" == "notify-normal" || "$name" == "tile-close" || "$name" == "focus-move" ]]; then
    if [[ -f "$stamp_file" ]]; then
        last_ms=$(<"$stamp_file")
        if [[ "$last_ms" =~ ^[0-9]+$ ]] && (( now_ms - last_ms < 1600 )); then
            exit 0
        fi
    fi
fi

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
search_dirs=(
    "${XDG_DATA_HOME:-$HOME/.local/share}/sounds/zelda"
    "$script_dir/../assets/sounds/zelda"
)

for dir in "${search_dirs[@]}"; do
    for ext in wav ogg flac mp3; do
        f="$dir/$name.$ext"
        if [[ -f "$f" ]]; then
            exec pw-play --volume="$vol" "$f" </dev/null >/dev/null 2>&1
        fi
    done
done

exit 0
