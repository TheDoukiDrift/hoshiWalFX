// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Effects
import "PickerState.js" as Picker

Item {
    id: tile
    required property string mode
    required property bool selected
    required property url imageUrl
    property url videoUrl
    property int motion: 0
    property real slantWidth: 0
    signal picked()
    signal dragStarted()
    signal dragMoved(real dx, real dy)
    signal dragFinished()
    property bool pressed: false
    property bool moved: false
    property real pressX: 0
    property real pressY: 0
    readonly property bool vinyl: mode === "vinyl"
    readonly property bool masked: vinyl || mode === "hex"
    readonly property real shear: slantWidth ? 0.07 : 0
    transform: Matrix4x4 {
        matrix: Qt.matrix4x4(1, -tile.shear, 0, tile.height * tile.shear / 2,
                             0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
    }

    Item {
        id: frame
        anchors.fill: parent
        Canvas {
            id: shape
            anchors.fill: parent
            visible: false
            layer.enabled: tile.masked
            property string mode: tile.mode
            onModeChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.beginPath();
                if (mode === "hex") {
                    ctx.moveTo(width/2, 0);
                    ctx.lineTo(width, height/4);
                    ctx.lineTo(width, 3*height/4);
                    ctx.lineTo(width/2, height);
                    ctx.lineTo(0, 3*height/4);
                    ctx.lineTo(0, height/4);
                } else if (mode === "vinyl") {
                    ctx.arc(width/2, height/2, Math.min(width, height)/2, 0, Math.PI*2);
                } else {
                    ctx.rect(0, 0, width, height);
                }
                ctx.closePath();
                ctx.fillStyle = "white";
                ctx.fill();
            }
        }
        Rectangle {
            anchors.fill: parent
            color: tile.mode === "deck" || tile.selected ? "white" : hit.containsMouse ? "#ccffffff" : "transparent"
            layer.enabled: tile.masked
            layer.effect: MultiEffect { maskEnabled: true; maskSource: shape }
        }
        Rectangle {
            id: disc
            anchors.fill: parent
            anchors.margins: tile.mode === "deck" ? 8 : tile.selected ? 2 : hit.containsMouse ? 1 : 0
            anchors.bottomMargin: tile.mode === "deck" ? 22 : anchors.margins
            clip: true
            color: "#181b21"
            layer.enabled: tile.masked
            layer.effect: MultiEffect { maskEnabled: true; maskSource: shape }
            Repeater {
                model: tile.vinyl ? 9 : 0
                Rectangle {
                    required property int index
                    anchors.centerIn: parent
                    width: disc.width * (0.65 + index * 0.04)
                    height: width
                    radius: width/2
                    border.color: "#383c42"
                    color: "transparent"
                }
            }
            Image {
                id: artwork
                anchors.centerIn: parent
                width: tile.slantWidth ? tile.slantWidth + tile.height * tile.shear : parent.width * (tile.vinyl ? 0.64 : 1)
                height: parent.height * (tile.vinyl ? 0.64 : 1)
                transform: Matrix4x4 {
                    matrix: Qt.matrix4x4(1, tile.shear, 0, -tile.height * tile.shear / 2,
                                         0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                }
                RotationAnimator on rotation {
                    running: tile.vinyl && tile.selected && tile.motion > 0
                    onStopped: artwork.rotation = 0
                    from: 0; to: 360
                    duration: Math.max(1, tile.motion * 60)
                    loops: Animation.Infinite
                }
                source: tile.imageUrl
                asynchronous: true
                sourceSize.width: Math.max(1, Math.ceil(width * 1.5))
                sourceSize.height: Math.max(1, Math.ceil(height * 1.5))
                fillMode: Image.PreserveAspectCrop
                clip: true
                layer.enabled: tile.vinyl
                layer.effect: MultiEffect { maskEnabled: true; maskSource: shape }
                Loader {
                    anchors.fill: parent
                    source: tile.videoUrl.toString() ? "PickerVideo.qml" : ""
                    onLoaded: item.clip = Qt.binding(() => tile.videoUrl)
                }
            }
            Rectangle {
                visible: tile.vinyl
                anchors.centerIn: parent
                width: disc.width * 1.5
                height: disc.height * 1.5
                rotation: -32
                gradient: Gradient {
                    GradientStop { position: 0.28; color: "transparent" }
                    GradientStop { position: 0.39; color: "#33ffffff" }
                    GradientStop { position: 0.52; color: "transparent" }
                    GradientStop { position: 0.72; color: "#15ffffff" }
                    GradientStop { position: 0.78; color: "transparent" }
                }
            }
            Rectangle {
                visible: tile.vinyl
                anchors.centerIn: parent
                width: 10; height: 10; radius: 5
                color: "#181818"
            }
        }
        MouseArea {
            id: hit
            anchors.fill: parent
            containmentMask: QtObject {
                function contains(point: point): bool {
                    const x = point.x / hit.width;
                    const y = point.y / hit.height;
                    if (tile.vinyl)
                        return Math.hypot(x - 0.5, y - 0.5) <= 0.5;
                    if (tile.mode === "hex")
                        return Math.abs(y - 0.5) + Math.abs(x - 0.5) / 2 <= 0.5;
                    return true;
                }
            }
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => {
                tile.pressed = true;
                tile.moved = false;
                tile.pressX = mouse.x;
                tile.pressY = mouse.y;
            }
            onPositionChanged: mouse => {
                if (!tile.pressed)
                    return;
                const dx = mouse.x - tile.pressX;
                const dy = mouse.y - tile.pressY;
                if (!tile.moved && Picker.isDrag(dx, dy)) {
                    tile.moved = true;
                    tile.dragStarted();
                }
                if (tile.moved)
                    tile.dragMoved(dx, dy);
            }
            onReleased: {
                tile.pressed = false;
                if (tile.moved)
                    tile.dragFinished();
            }
            onCanceled: {
                tile.pressed = false;
                if (tile.moved)
                    tile.dragFinished();
                tile.moved = false;
            }
            // A release after a drag is not a click, so it can never apply the card.
            onClicked: if (!tile.moved) tile.picked()
        }
    }
}
