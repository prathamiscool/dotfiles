import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.ii.background.widgets

AbstractBackgroundWidget {
    id: root
    configEntryName: "doomExplorer"
    hoverEnabled: true

    property var clips: []
    property string lastClipSig: ""
    property int currentIdx: 0
    property int nextIdx: 0
    property bool frontIsA: true
    property real morphValue: 0.0
    property bool morphing: false
    property real shaderTime: 0.0

    readonly property real cardWidth: 340
    readonly property real cardHeight: 208
    readonly property bool buttonHovered: launchZone.containsMouse

    implicitWidth: card.implicitWidth
    implicitHeight: card.implicitHeight

    function clipSource(idx) {
        if (!clips || clips.length === 0) return "";
        const item = clips[((idx % clips.length) + clips.length) % clips.length];
        return item.file;
    }

    function clipHoldMs(idx) {
        if (!clips || clips.length === 0) return 2800;
        const item = clips[((idx % clips.length) + clips.length) % clips.length];
        return Math.max(2600, item.holdMs || 2800);
    }

    function launchDoomExplorer() {
        Quickshell.execDetached(["/home/plutus/.config/doom-hyprland/launch.sh", "--fullscreen"]);
    }

    function applyScannedClips(newItems) {
        if (!newItems || newItems.length === 0) return;
        const sig = newItems.map(x => x.file + ":" + x.holdMs).join("|");
        if (sig === root.lastClipSig) return;
        root.lastClipSig = sig;

        const firstBoot = (root.clips.length === 0);
        root.clips = newItems;
        if (root.currentIdx >= newItems.length) root.currentIdx = 0;
        root.nextIdx = newItems.length > 1 ? (root.currentIdx + 1) % newItems.length : 0;

        if (firstBoot) {
            gifA.source = root.clipSource(root.currentIdx);
            gifA.playing = true;
            const hold = root.clipHoldMs(root.currentIdx);
            preloadTimer.interval = Math.max(200, hold - 650);
            holdTimer.interval = hold;
            preloadTimer.restart();
            holdTimer.restart();
        }
    }

    function prepareNextClip() {
        if (clips.length <= 1) return;
        root.nextIdx = (root.currentIdx + 1) % clips.length;
        if (root.frontIsA) {
            gifB.source = root.clipSource(root.nextIdx);
            gifB.playing = true;
            gifB.currentFrame = 0;
        } else {
            gifA.source = root.clipSource(root.nextIdx);
            gifA.playing = true;
            gifA.currentFrame = 0;
        }
    }

    function startMorph() {
        if (clips.length <= 1 || root.morphing) return;
        if ((root.frontIsA && gifB.source.toString() === "") || (!root.frontIsA && gifA.source.toString() === "")) {
            root.prepareNextClip();
        }
        root.morphing = true;
        morphAnim.from = 0.0;
        morphAnim.to = 1.0;
        morphAnim.restart();
    }

    function finishMorph() {
        root.currentIdx = root.nextIdx;
        root.frontIsA = !root.frontIsA;
        root.morphValue = 0.0;
        root.morphing = false;

        if (root.frontIsA) {
            gifB.playing = false;
            gifB.source = "";
        } else {
            gifA.playing = false;
            gifA.source = "";
        }

        const hold = root.clipHoldMs(root.currentIdx);
        preloadTimer.interval = Math.max(200, hold - 650);
        holdTimer.interval = hold;
        preloadTimer.restart();
        holdTimer.restart();
    }

    Process {
        id: fanartScanner
        command: ["python3", "/home/plutus/.config/doom-hyprland/scan_fanarts.py"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                if (!raw) return;
                try {
                    const parsed = JSON.parse(raw);
                    root.applyScannedClips(parsed);
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: {
            if (!fanartScanner.running) fanartScanner.running = true;
        }
    }

    FrameAnimation {
        running: root.visible
        onTriggered: root.shaderTime = (root.shaderTime + frameTime) % 1000.0
    }

    Timer {
        id: preloadTimer
        repeat: false
        onTriggered: root.prepareNextClip()
    }

    Timer {
        id: holdTimer
        repeat: false
        onTriggered: root.startMorph()
    }

    NumberAnimation {
        id: morphAnim
        target: root
        property: "morphValue"
        duration: 900
        easing.type: Easing.InOutCubic
        onFinished: root.finishMorph()
    }

    WidgetCard {
        id: card
        implicitWidth: root.cardWidth
        implicitHeight: root.cardHeight
        widget: root
        glass: false
        blurred: false
        color: "#0c0a09"
        border.width: root.buttonHovered ? 2 : 1
        border.color: root.buttonHovered ? "#c8462c" : ColorUtils.transparentize("#8c7b52", 0.45)

        Behavior on border.color {
            ColorAnimation { duration: 180 }
        }

        ClippingRectangle {
            anchors.fill: parent
            radius: card.radius
            color: "#0c0a09"

            AnimatedImage {
                id: gifA
                width: card.width
                height: card.height
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: false
                visible: false
            }

            AnimatedImage {
                id: gifB
                width: card.width
                height: card.height
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: false
                visible: false
            }

            ShaderEffectSource {
                id: srcA
                sourceItem: gifA
                live: true
                hideSource: true
                smooth: false
                visible: false
            }

            ShaderEffectSource {
                id: srcB
                sourceItem: gifB
                live: true
                hideSource: true
                smooth: false
                visible: false
            }

            ShaderEffect {
                anchors.fill: parent
                property variant sourceA: root.frontIsA ? srcA : srcB
                property variant sourceB: root.frontIsA ? srcB : srcA
                property real morph: root.morphValue
                property real time: root.shaderTime
                property real hoverGlow: root.buttonHovered ? 1.0 : 0.0
                property vector2d size: Qt.vector2d(width, height)

                Behavior on hoverGlow {
                    NumberAnimation { duration: 180 }
                }

                fragmentShader: Qt.resolvedUrl("doomMorph.frag.qsb")
            }

            // Bottom dark Doom scrim so title reads crisply over any fan art
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 64
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: Qt.rgba(0.03, 0.02, 0.02, 0.88) }
                }
            }

            Text {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: 16
                anchors.bottomMargin: 14
                text: "DOOM EXPLORER"
                color: "#f2e5cb"
                font.family: Appearance.font.family.monospace
                font.pixelSize: 15
                font.weight: Font.Bold
                font.letterSpacing: 1.4
                style: Text.Outline
                styleColor: "#090707"
            }

            // Top half remains handled by parent AbstractBackgroundWidget as dragger;
            // Bottom half acts strictly as the launch button.
            MouseArea {
                id: launchZone
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: parent.height * 0.5
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: root.launchDoomExplorer()
            }
        }
    }
}
