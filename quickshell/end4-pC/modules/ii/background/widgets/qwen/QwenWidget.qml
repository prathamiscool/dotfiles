import QtQuick
import Quickshell
import qs.modules.ii.background.widgets

AbstractBackgroundWidget {
    id: root
    configEntryName: "qwen"
    hoverEnabled: true

    implicitWidth: card.implicitWidth
    implicitHeight: card.implicitHeight

    Rectangle {
        id: card
        implicitWidth: 52
        implicitHeight: 52
        radius: 14
        color: clickZone.containsMouse ? "#272727" : "#171717"
        border.width: 1
        border.color: clickZone.containsMouse ? "#555555" : "#2f2f2f"

        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on border.color { ColorAnimation { duration: 120 } }

        Canvas {
            anchors.centerIn: parent
            width: 24
            height: 24
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.strokeStyle = "#e6e6e6";
                ctx.lineWidth = 2.0;
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.arc(11.2, 11.2, 7.2, 0, Math.PI * 2);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(14.5, 14.5);
                ctx.lineTo(19.5, 19.5);
                ctx.stroke();
            }
        }

        MouseArea {
            id: clickZone
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(["/home/plutus/.local/bin/qwen-tutor"])
        }
    }
}
