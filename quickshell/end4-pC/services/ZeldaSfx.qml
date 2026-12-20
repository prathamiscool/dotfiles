pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common

Singleton {
    id: root

    function load() {}

    readonly property double _startupReadyAt: Date.now() + 2500
    property double _lastWinSpawnMs: 0
    property double _lastMenuMs: 0

    function _playMenu(isOpen) {
        const now = Date.now();
        if (now < root._startupReadyAt) return;
        if (now - root._lastMenuMs < 120) return;
        root._lastMenuMs = now;
        Audio.playZeldaSfx(isOpen ? "tile-open" : "tile-close", 0.45, 100);
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const now = Date.now();
            if (now < root._startupReadyAt) return;
            const n = event.name;
            if (n === "openwindow") {
                root._lastWinSpawnMs = now;
                Audio.playZeldaSfx("tile-open", 0.45, 80);
            } else if (n === "closewindow") {
                root._lastWinSpawnMs = now;
                Audio.playZeldaSfx("tile-close", 0.45, 80);
            } else if (n === "activewindowv2" || n === "workspace") {
                if (now - root._lastWinSpawnMs > 180) {
                    Audio.playZeldaSfx("focus-move", 0.28, 85);
                }
            } else if (n === "changefloatingmode" || n === "fullscreen") {
                Audio.playZeldaSfx("menu-close", 0.40, 120);
            }
        }
    }

    Connections {
        target: GlobalStates
        function onOverviewOpenChanged() { root._playMenu(GlobalStates.overviewOpen); }
        function onWallpaperSelectorOpenChanged() { root._playMenu(GlobalStates.wallpaperSelectorOpen); }
        function onSidebarLeftOpenChanged() { root._playMenu(GlobalStates.sidebarLeftOpen); }
        function onSidebarRightOpenChanged() { root._playMenu(GlobalStates.sidebarRightOpen); }
        function onSettingsOpenChanged() { root._playMenu(GlobalStates.settingsOpen); }
        function onSessionOpenChanged() { root._playMenu(GlobalStates.sessionOpen); }
        function onMediaControlsOpenChanged() { root._playMenu(GlobalStates.mediaControlsOpen); }
        function onScreenLockedChanged() {
            if (Date.now() >= root._startupReadyAt && GlobalStates.screenLocked) {
                Audio.playZeldaSfx("cmd-success", 0.65, 500);
            }
        }
    }

    Connections {
        target: Config.options?.background ?? null
        function onWallpaperPathChanged() {
            if (Date.now() >= root._startupReadyAt) {
                Audio.playZeldaSfx("menu-close", 0.55, 500);
            }
        }
    }
}
