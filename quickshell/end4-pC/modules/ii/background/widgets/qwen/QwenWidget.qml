import QtQuick
import Quickshell
import qs.modules.ii.background.widgets

AbstractBackgroundWidget {
    id: root
    configEntryName: "qwen"
    hoverEnabled: true

    implicitWidth: 112
    implicitHeight: 112

    readonly property bool btnHovered: btnArea.containsMouse
    readonly property bool btnPressed: btnArea.containsPress

    // Subtle bottom shadow for tactile button depth
    Rectangle {
        anchors.fill: card
        anchors.topMargin: 4
        radius: card.radius
        color: "#090909"
        opacity: 0.78
    }

    Rectangle {
        id: card
        width: 112
        height: 112
        y: root.btnPressed ? 2 : 0
        radius: 24
        color: root.btnPressed
            ? "#1e1e1e"
            : (root.btnHovered ? "#2a2a2a" : "#1a1a1a")
        border.width: 1.5
        border.color: (root.btnHovered || root.containsMouse) ? "#5e5e5e" : "#343434"
        scale: root.btnPressed ? 0.95 : (root.btnHovered ? 1.02 : 1.0)

        Behavior on y { NumberAnimation { duration: 80 } }
        Behavior on scale { NumberAnimation { duration: 100 } }
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on border.color { ColorAnimation { duration: 120 } }

        // Top ~15% drag handle strip (passes events to AbstractBackgroundWidget)
        Item {
            id: dragStrip
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.round(parent.height * 0.16)

            Rectangle {
                anchors.centerIn: parent
                width: 28
                height: 3
                radius: 1.5
                color: root.containsMouse ? "#7a7a7a" : "#444444"
                Behavior on color { ColorAnimation { duration: 120 } }
            }
        }

        // Subtle divider below drag handle
        Rectangle {
            anchors.top: dragStrip.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            height: 1
            color: "#2b2b2b"
        }

        // Bottom ~85% clickable button area
        Item {
            anchors.top: dragStrip.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            Canvas {
                anchors.centerIn: parent
                width: 46
                height: 46
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.strokeStyle = "#e8e8e8";
                    ctx.lineWidth = 3.6;
                    ctx.lineCap = "round";
                    ctx.beginPath();
                    ctx.arc(21.5, 21.5, 14.0, 0, Math.PI * 2);
                    ctx.stroke();
                    ctx.beginPath();
                    ctx.moveTo(27.8, 27.8);
                    ctx.lineTo(37.5, 37.5);
                    ctx.stroke();
                }
            }

            MouseArea {
                id: btnArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["/home/plutus/.local/bin/qwen-tutor"])
            }
        }
    }
}
