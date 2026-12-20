//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root

    property real cornerRadius: 22
    readonly property real minWinDim: Math.min(root.winW, root.winH)
    property real flameReach: Math.max(6, Math.min(24, 4.5 + root.minWinDim * 0.021))
    property real pad: Math.max(1.5, Math.min(3, root.flameReach * 0.125))

    property color colTop: "#e60026"
    property color colBottom: "#e60026"

    Behavior on colTop { ColorAnimation { duration: 450 } }
    Behavior on colBottom { ColorAnimation { duration: 450 } }

    property bool hasActive: false
    property real winX: 0
    property real winY: 0
    property real winW: 0
    property real winH: 0
    property int winMonitor: -1
    property bool winFullscreen: false
    property bool barShown: false

    property string barShownPath: `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/qs-bar-shown`

    FileView {
        id: barShownFile
        path: Qt.resolvedUrl(root.barShownPath)
        watchChanges: true
        onFileChanged: reload()
        onLoadedChanged: root.barShown = (text().trim() === "1")
        onLoaded: root.barShown = (text().trim() === "1")
        onLoadFailed: root.barShown = false
    }

    property string currentWallpaper: ""
    property string configJsonPath: `${Quickshell.env("HOME")}/.config/illogical-impulse/config.json`
    property string pythonBin: `${Quickshell.env("HOME")}/.local/state/quickshell/.venv/bin/python`
    property string extractorScript: `${Quickshell.env("HOME")}/.config/quickshell/flame-border/extract_colors.py`

    function updateFromConfig(raw) {
        if (!raw || raw.trim().length === 0) return;
        try {
            const cfg = JSON.parse(raw);
            const wp = cfg?.background?.wallpaperPath ?? "";
            if (wp && wp !== root.currentWallpaper) {
                root.currentWallpaper = wp;
                colorExtractProc.running = false;
                colorExtractProc.running = true;
            }
        } catch (e) {}
    }

    FileView {
        id: flameColorFile
        path: Qt.resolvedUrl(`${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/qs-flame-color`)
        onLoadFailed: setText(JSON.stringify({ top: root.colTop.toString(), bottom: root.colBottom.toString() }))
        onLoaded: setText(JSON.stringify({ top: root.colTop.toString(), bottom: root.colBottom.toString() }))
    }

    Process {
        id: colorExtractProc
        command: [root.pythonBin, root.extractorScript, root.currentWallpaper]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const c = JSON.parse(text);
                    const topC = c.top || c.color;
                    const botC = c.bottom || topC;
                    if (topC) {
                        root.colTop = topC;
                        root.colBottom = botC;
                        flameColorFile.setText(JSON.stringify({ top: topC, bottom: botC }));
                    }
                } catch (e) {}
            }
        }
    }

    Timer {
        id: delayedConfigRead
        interval: 100
        repeat: false
        onTriggered: {
            configFileView.path = "";
            configFileView.path = Qt.resolvedUrl(root.configJsonPath);
        }
    }

    FileView {
        id: configFileView
        path: Qt.resolvedUrl(root.configJsonPath)
        watchChanges: true
        onFileChanged: delayedConfigRead.restart()
        onLoaded: root.updateFromConfig(configFileView.text())
        onLoadedChanged: root.updateFromConfig(configFileView.text())
    }

    Timer {
        id: pollTimer
        interval: 16
        repeat: false
        onTriggered: {
            activeWinProc.running = false;
            activeWinProc.running = true;
        }
    }

    Timer {
        id: dragSyncTimer
        interval: 180
        running: true
        repeat: true
        onTriggered: {
            if (!activeWinProc.running) activeWinProc.running = true;
        }
    }

    Process {
        id: activeWinProc
        running: true
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const obj = JSON.parse(text);
                    if (!obj || !obj.at || !obj.size || obj.size[0] <= 0 || obj.size[1] <= 0) {
                        root.hasActive = false;
                        return;
                    }
                    root.winX = obj.at[0];
                    root.winY = obj.at[1];
                    root.winW = obj.size[0];
                    root.winH = obj.size[1];
                    root.winMonitor = obj.monitor ?? 0;
                    root.winFullscreen = (obj.fullscreen ?? 0) > 0;
                    root.hasActive = true;
                } catch (e) {
                    root.hasActive = false;
                }
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const n = event.name;
            if (n === "activewindowv2" || n === "openwindow" || n === "closewindow"
                || n === "movewindow" || n === "workspace" || n === "fullscreen"
                || n === "changefloatingmode" || n === "pin") {
                pollTimer.restart();
            }
        }
    }

    property real animTime: 0
    FrameAnimation {
        running: root.hasActive && !root.winFullscreen && !root.barShown
        onTriggered: root.animTime += frameTime
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: overlayWin
            required property var modelData
            screen: modelData

            readonly property var hyprMonitor: Hyprland.monitorFor(modelData)
            readonly property real monX: hyprMonitor?.x ?? 0
            readonly property real monY: hyprMonitor?.y ?? 0
            readonly property real monH: modelData?.height ?? 1080
            readonly property bool onThisMonitor: root.hasActive && !root.winFullscreen
                && (hyprMonitor ? (hyprMonitor.id === root.winMonitor) : true)

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "quickshell:flameBorder"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            mask: Region {}

            ShaderEffect {
                id: flameEffect
                visible: overlayWin.onThisMonitor && !root.barShown
                x: (root.winX - overlayWin.monX) - root.pad
                y: (root.winY - overlayWin.monY) - root.pad
                width: root.winW + root.pad * 2
                height: root.winH + root.pad * 2

                property real time: root.animTime
                property real cornerRadius: root.cornerRadius
                property real flameReach: root.flameReach
                property real pad: root.pad
                property vector2d size: Qt.vector2d(width, height)
                property vector2d ySpan: overlayWin.monH > 0
                    ? Qt.vector2d(
                        Math.max(0, Math.min(1, y / overlayWin.monH)),
                        Math.max(0, Math.min(1, (y + height) / overlayWin.monH)))
                    : Qt.vector2d(0.0, 1.0)
                property color colTop: root.colTop
                property color colBottom: root.colBottom

                blending: true
                fragmentShader: Qt.resolvedUrl("flameBorder.frag.qsb")
            }
        }
    }
}
