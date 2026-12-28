import QtQuick
import Quickshell
import qs.modules.ii.background.widgets

AbstractBackgroundWidget {
    id: root
    configEntryName: "qwen"
    hoverEnabled: true

    property bool wasDragged: false

    implicitWidth: 108
    implicitHeight: 108

    onPressed: wasDragged = false
    onDraggingChanged: if (dragging) wasDragged = true
    onClicked: {
        if (!wasDragged) {
            Quickshell.execDetached(["/home/plutus/.local/bin/qwen-tutor"]);
        }
    }

    // Subtle bottom shadow for tactile button depth
    Rectangle {
        anchors.fill: card
        anchors.topMargin: 4
        radius: card.radius
        color: "#090909"
        opacity: 0.75
    }

    Rectangle {
        id: card
        width: 108
        height: 108
        y: (root.containsPress && !root.dragging) ? 2 : 0
        radius: 24
        color: (root.containsPress && !root.dragging)
            ? "#1f1f1f"
            : (root.containsMouse ? "#282828" : "#1a1a1a")
        border.width: 1.5
        border.color: root.containsMouse ? "#5a5a5a" : "#343434"
        scale: (root.containsPress && !root.dragging) ? 0.95 : (root.containsMouse ? 1.02 : 1.0)

        Behavior on y { NumberAnimation { duration: 80 } }
        Behavior on scale { NumberAnimation { duration: 100 } }
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on border.color { ColorAnimation { duration: 120 } }

        // Top inner highlight edge for button feel
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 2
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            height: 1
            color: "#4a4a4a"
            opacity: 0.65
        }

        Canvas {
            anchors.centerIn: parent
            width: 48
            height: 48
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.strokeStyle = "#e8e8e8";
                ctx.lineWidth = 3.6;
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.arc(22.5, 22.5, 14.5, 0, Math.PI * 2);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(29.0, 29.0);
                ctx.lineTo(39.0, 39.0);
                ctx.stroke();
            }
        }
    }
}
