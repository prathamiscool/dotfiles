-- User autostart commands
hl.on("hyprland.start", function ()
    hl.exec_cmd("qs -p $HOME/.config/quickshell/flame-border/shell.qml")
end)
