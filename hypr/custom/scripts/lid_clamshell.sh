#!/usr/bin/env bash
# Native Hyprland Clamshell handler for Lid Switch events.
# Usage: lid_clamshell.sh [close|open]
set -u

ACTION="${1:-}"
CONFIG_JSON="$HOME/.config/illogical-impulse/config.json"
STATE_JSON="$HOME/.local/state/quickshell/user/displays_state.json"

clamshell_enabled="true"
if [ -f "$CONFIG_JSON" ] && command -v jq >/dev/null 2>&1; then
    clamshell_enabled=$(jq -r 'if .displays.clamshell == false then "false" else "true" end' "$CONFIG_JSON" 2>/dev/null || echo "true")
fi

# Check DRM connectors for any connected external display (not eDP-*)
external_connected=false
for status_file in /sys/class/drm/card*-*/status; do
    [ -e "$status_file" ] || continue
    case "$status_file" in
        *eDP-*) continue ;;
    esac
    if [ "$(cat "$status_file" 2>/dev/null)" = "connected" ]; then
        external_connected=true
        break
    fi
done

if [ "$ACTION" = "close" ]; then
    [ "$clamshell_enabled" = "true" ] || exit 0
    [ "$external_connected" = "true" ] || exit 0

    # Ensure external display is active before turning off eDP-1
    mons_json=$(hyprctl monitors all -j 2>/dev/null || echo "[]")
    ext_name=$(printf '%s' "$mons_json" | jq -r '.[] | select(.name | startswith("eDP-") | not) | .name' 2>/dev/null | head -n1)
    [ -n "$ext_name" ] || exit 0

    ext_disabled=$(printf '%s' "$mons_json" | jq -r --arg n "$ext_name" '.[] | select(.name == $n) | .disabled' 2>/dev/null)
    if [ "$ext_disabled" = "true" ]; then
        ext_spec="preferred,auto,1"
        if [ -f "$STATE_JSON" ]; then
            saved_spec=$(jq -r --arg n "$ext_name" '.monitors[$n].spec // empty' "$STATE_JSON" 2>/dev/null)
            [ -n "$saved_spec" ] && ext_spec="$saved_spec"
        fi
        hyprctl keyword monitor "$ext_name,$ext_spec" >/dev/null 2>&1
        sleep 0.2
    fi

    hyprctl dispatch focusmonitor "$ext_name" >/dev/null 2>&1
    hyprctl keyword monitor "eDP-1,disable" >/dev/null 2>&1

elif [ "$ACTION" = "open" ]; then
    # Restore eDP-1 + any configured layout when lid opens
    if [ -f "$STATE_JSON" ] && command -v jq >/dev/null 2>&1; then
        edp_spec=$(jq -r '.monitors["eDP-1"].spec // "preferred,0x0,1"' "$STATE_JSON" 2>/dev/null)
        hyprctl keyword monitor "eDP-1,${edp_spec}" >/dev/null 2>&1
        for ext in $(jq -r '.monitors | keys[] | select(startswith("eDP-") | not)' "$STATE_JSON" 2>/dev/null); do
            ext_spec=$(jq -r --arg n "$ext" '.monitors[$n].spec // "preferred,auto-left,1"' "$STATE_JSON" 2>/dev/null)
            ext_en=$(jq -r --arg n "$ext" 'if .monitors[$n].enabled == false then "false" else "true" end' "$STATE_JSON" 2>/dev/null)
            if [ "$ext_en" = "true" ]; then
                hyprctl keyword monitor "$ext,$ext_spec" >/dev/null 2>&1
            fi
        done
    else
        hyprctl keyword monitor "eDP-1,preferred,0x0,1" >/dev/null 2>&1
        if [ "$external_connected" = "true" ]; then
            ext_name=$(hyprctl monitors all -j 2>/dev/null | jq -r '.[] | select(.name | startswith("eDP-") | not) | .name' | head -n1)
            [ -n "$ext_name" ] && hyprctl keyword monitor "$ext_name,preferred,auto-left,1" >/dev/null 2>&1
        fi
    fi
fi
