-- User variable overrides for illogical-impulse + end4-pC

-- Use end4-pC as the active Quickshell configuration
hl.env("qsConfig", "end4-pC")

-- Preferred apps (foot and qutebrowser removed)
terminal = "~/.config/hypr/hyprland/scripts/launch_first_available.sh 'kitty -1' 'alacritty' 'wezterm' 'konsole' 'kgx' 'uxterm' 'xterm'"
fileManager = "~/.config/hypr/hyprland/scripts/launch_first_available.sh 'dolphin' 'nautilus' 'nemo' 'thunar' 'kitty -1 fish -c yazi'"
browser = "~/.config/hypr/hyprland/scripts/launch_first_available.sh 'brave' 'google-chrome-stable' 'firefox' 'chromium' 'zen-browser' 'librewolf'"
settingsApp = "qs -c $qsConfig ipc call settings toggle || XDG_CURRENT_DESKTOP=gnome ~/.config/hypr/hyprland/scripts/launch_first_available.sh 'systemsettings' 'gnome-control-center' 'better-control'"
okular = "okular"
