import QtQuick
import qs
import qs.modules.common

ShaderEffect {
    id: root

    required property Item targetItem
    property bool active: true
    property real cornerRadius: targetItem?.radius ?? 22
    readonly property real minTargetDim: Math.min(targetItem?.width ?? 0, targetItem?.height ?? 0)
    property real flameReach: Math.max(6, Math.min(24, 4.5 + minTargetDim * 0.021))
    property real pad: Math.max(1.5, Math.min(3, flameReach * 0.125))

    x: (targetItem?.x ?? 0) - pad
    y: (targetItem?.y ?? 0) - pad
    width: (targetItem?.width ?? 0) + pad * 2
    height: (targetItem?.height ?? 0) + pad * 2
    visible: active && targetItem && targetItem.visible && width > pad * 2 && height > pad * 2

    property real time: 0
    property vector2d size: Qt.vector2d(width, height)
    property color colFlame: GlobalStates.flameColor

    FrameAnimation {
        running: root.visible
        onTriggered: root.time += frameTime
    }

    blending: true
    fragmentShader: Qt.resolvedUrl(`${Directories.config}/quickshell/flame-border/flameBorder.frag.qsb`)
}
