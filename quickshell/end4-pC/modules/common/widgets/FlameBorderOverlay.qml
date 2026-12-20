import QtQuick
import QtQuick.Window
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

    readonly property real winH: Window.window?.height ?? 1080
    readonly property real sceneY: root.visible && winH > 0 ? root.mapToItem(null, 0, 0).y : 0

    property real time: 0
    property vector2d size: Qt.vector2d(width, height)
    property vector2d ySpan: winH > 0
        ? Qt.vector2d(
            Math.max(0, Math.min(1, sceneY / winH)),
            Math.max(0, Math.min(1, (sceneY + height) / winH)))
        : Qt.vector2d(0.0, 1.0)
    property color colTop: GlobalStates.flameColorTop
    property color colBottom: GlobalStates.flameColorBottom

    FrameAnimation {
        running: root.visible
        onTriggered: root.time += frameTime
    }

    blending: true
    fragmentShader: Qt.resolvedUrl(`${Directories.config}/quickshell/flame-border/flameBorder.frag.qsb`)
}
