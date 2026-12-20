-- User autostart commands
hl.on("hyprland.start", function ()
    hl.exec_cmd("qs -p $HOME/.config/quickshell/flame-border/shell.qml")
    hl.exec_cmd("$HOME/.config/quickshell/end4-pC/scripts/zelda-sfx.sh cmd-success 0.60")
end)
