// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../transitions" as Transitions
import "../transitions/TransitionState.js" as Transition

PanelWindow {
    id: root
    required property string wallpaperPath
    required property bool videoSource
    required property string videoPoster
    required property bool videoPending
    required property bool cropEnabled
    required property bool effectsAllowed
    required property int duration
    required property color accent
    required property color outlineInk
    required property string transitionMode
    required property var outlineMaps
    color: "transparent"
    visible: renderer.wallpaperUrl !== null && effectsAllowed && renderer.covering && renderer.frontImage.status === Image.Ready
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "hoshiwalfx"

    Transitions.TransitionRenderer {
        id: renderer
        anchors.fill: parent
        display: root.screen
        wallpaperUrl: Transition.renderUrl(root.wallpaperPath, root.cropEnabled, root.videoSource, root.videoPoster, root.videoPending)
        effectsAllowed: root.effectsAllowed
        duration: root.duration
        accent: root.accent
        outlineInk: root.outlineInk
        transitionMode: root.transitionMode
        outlineMaps: root.outlineMaps
    }
}
