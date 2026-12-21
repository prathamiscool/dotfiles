import QtQuick
import Quickshell
import Quickshell.Widgets
import qs
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.ii.background.widgets
import "playlist.js" as Playlist

AbstractBackgroundWidget {
    id: root
    configEntryName: "doomExplorer"
    hoverEnabled: true

    readonly property var clips: Playlist.items ?? []
    property int currentIdx: 0
    property int nextIdx: clips.length > 1 ? 1 : 0
    property bool frontIsA: true
    property real morphValue: 0.0
    property bool morphing: false
    property real shaderTime: 0.0
    property point pressPos: Qt.point(-1, -1)

    readonly property real cardWidth: 340
    readonly property real cardHeight: 208

    implicitWidth: card.implicitWidth
    implicitHeight: card.implicitHeight

    function clipSource(idx) {
        if (!clips || clips.length === 0) return "";
        const item = clips[((idx % clips.length) + clips.length) % clips.length];
        return Qt.resolvedUrl(item.file);
    }

    function clipHoldMs(idx) {
        if (!clips || clips.length === 0) return 2800;
        const item = clips[((idx % clips.length) + clips.length) % clips.length];
        return Math.max(2600, item.holdMs || 2800);
    }

    function launchDoomExplorer() {
        Quickshell.execDetached(["/home/plutus/.config/doom-hyprland/launch.sh", "--fullscreen"]);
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

        // Release inactive clip to keep RAM tiny until preloaded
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

    Component.onCompleted: {
        if (clips.length > 0) {
            gifA.source = root.clipSource(0);
            gifA.playing = true;
            const hold = root.clipHoldMs(0);
            preloadTimer.interval = Math.max(200, hold - 650);
            holdTimer.interval = hold;
            preloadTimer.restart();
            holdTimer.restart();
        }
    }

    onPressed: (mouse) => {
        if (mouse.button !== Qt.LeftButton) return;
        root.pressPos = Qt.point(mouse.x, mouse.y);
    }

    onClicked: (mouse) => {
        if (mouse.button !== Qt.LeftButton) return;
        const moved = Math.hypot(mouse.x - root.pressPos.x, mouse.y - root.pressPos.y);
        if (!root.dragging && moved < 6) {
            root.launchDoomExplorer();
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
        border.width: root.containsMouse ? 2 : 1
        border.color: root.containsMouse ? "#c8462c" : ColorUtils.transparentize("#8c7b52", 0.45)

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
                property real hoverGlow: root.containsMouse ? 1.0 : 0.0
                property vector2d size: Qt.vector2d(width, height)

                Behavior on hoverGlow {
                    NumberAnimation { duration: 180 }
                }

                fragmentShader: Qt.resolvedUrl("doomMorph.frag.qsb")
            }

            // Bottom dark Doom scrim so label pops crisply over bright GIFs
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

            Row {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 14
                spacing: 8

                Text {
                    text: "DOOM EXPLORER"
                    color: "#f2e5cb"
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: 15
                    font.weight: Font.Bold
                    font.letterSpacing: 1.4
                    style: Text.Outline
                    styleColor: "#090707"
                    anchors.verticalCenter: parent.verticalCenter
                }

                Item { width: 1; height: 1; visible: true }

                Rectangle {
                    visible: root.containsMouse
                    radius: 8
                    color: Qt.rgba(0.68, 0.16, 0.10, 0.88)
                    border.width: 1
                    border.color: "#d4ab6a"
                    width: launchLbl.implicitWidth + 14
                    height: launchLbl.implicitHeight + 6
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: launchLbl
                        anchors.centerIn: parent
                        text: "FULLSCREEN"
                        color: "#fff4de"
                        font.family: Appearance.font.family.monospace
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 0.9
                    }
                }
            }
        }
    }
}
