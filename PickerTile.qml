// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Effects
import qs.Common
import "PickerState.js" as Picker
import "PickerTheme.js" as Archive

Item {
    id: tile
    required property string mode
    required property bool selected
    required property url imageUrl
    property url videoUrl
    property int motion: 0
    property real slantWidth: 0
    property string caption: ""
    property string indexLabel: ""
    property bool featured: false
    signal picked()
    signal dragStarted()
    signal dragMoved(real dx, real dy)
    signal dragFinished()
    property bool pressed: false
    property bool moved: false
    property real pressX: 0
    property real pressY: 0
    readonly property bool vinyl: mode === "vinyl"
    readonly property bool masked: mode === "hex"
    readonly property real shear: slantWidth ? 0.055 : 0
    transform: Matrix4x4 {
        matrix: Qt.matrix4x4(1, -tile.shear, 0, tile.height * tile.shear / 2,
                             0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
    }

    Item {
        id: frame
        anchors.fill: parent
        Item {
            visible: tile.mode === "coverflow"
            y: parent.height + 8
            width: parent.width
            height: 40
            clip: true
            Image {
                width: parent.width
                height: tile.height
                source: tile.imageUrl
                asynchronous: true
                opacity: 0.1
                fillMode: Image.PreserveAspectCrop
                transform: Scale { origin.y: tile.height / 2; yScale: -1 }
            }
        }
        Rectangle {
            visible: tile.mode === "deck"
            x: 6; y: 6
            width: parent.width; height: parent.height
            color: "#59000000"
        }
        Loader {
            active: tile.vinyl && tile.selected
            x: parent.width * 0.62
            width: parent.width
            height: parent.height
            sourceComponent: Item {
            id: record
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "#181b21"
                border.color: Archive.hairline
                Repeater {
                    model: 6
                    Rectangle {
                        required property int index
                        anchors.centerIn: parent
                        width: record.width * (0.50 + index * 0.075)
                        height: width
                        radius: width / 2
                        border.color: "#383c42"
                        color: "transparent"
                    }
                }
            }
            Image {
                id: recordArt
                anchors.centerIn: parent
                width: parent.width * 0.48
                height: width
                source: tile.imageUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                layer.enabled: true
                layer.effect: MultiEffect { maskEnabled: true; maskSource: recordLabel }
                Rectangle {
                    id: recordLabel
                    anchors.fill: parent
                    visible: false
                    radius: width / 2
                    color: "white"
                    layer.enabled: true
                }
                RotationAnimator on rotation {
                    running: tile.motion > 0
                    from: 0; to: 360
                    duration: Math.max(1, Math.round(2400 * tile.motion / 230))
                    loops: 1
                }
            }
            Rectangle {
                anchors.centerIn: parent
                width: 8; height: 8; radius: 4
                color: "#181818"
            }
            }
        }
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
            color: tile.mode === "deck" ? (tile.selected ? Archive.paper : Archive.stone)
                : tile.mode === "grid" && tile.selected ? Archive.paper : tile.vinyl || tile.mode === "hex" ? Archive.stone : "transparent"
            border.width: tile.mode === "deck" || tile.vinyl || tile.selected ? 1 : 0
            border.color: tile.selected ? Theme.primary : Archive.hairline
            layer.enabled: tile.masked
            layer.effect: MultiEffect { maskEnabled: true; maskSource: shape }
        }
        Rectangle {
            id: disc
            anchors.fill: parent
            anchors.margins: tile.mode === "deck" ? 8 : tile.vinyl ? 8 : tile.mode === "hex" ? 3
                : tile.mode === "grid" && tile.selected ? 6 : tile.selected ? 2 : hit.containsMouse ? 1 : 0
            anchors.bottomMargin: tile.mode === "deck" ? 22 : anchors.margins
            clip: true
            color: "#181b21"
            layer.enabled: tile.masked
            layer.effect: MultiEffect { maskEnabled: true; maskSource: shape }
            Image {
                id: artwork
                anchors.centerIn: parent
                width: tile.slantWidth ? tile.slantWidth + tile.height * tile.shear : parent.width
                height: parent.height
                transform: Matrix4x4 {
                    matrix: Qt.matrix4x4(1, tile.shear, 0, -tile.height * tile.shear / 2,
                                         0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                }
                source: tile.imageUrl
                asynchronous: true
                sourceSize.width: Math.max(1, Math.ceil(width * 1.5))
                sourceSize.height: Math.max(1, Math.ceil(height * 1.5))
                fillMode: Image.PreserveAspectCrop
                clip: true
                Loader {
                    anchors.fill: parent
                    source: tile.videoUrl.toString() ? "PickerVideo.qml" : ""
                    onLoaded: item.clip = Qt.binding(() => tile.videoUrl)
                }
            }
        }
        Canvas {
            id: hexOutline
            anchors.fill: parent
            visible: tile.mode === "hex"
            property bool chosen: tile.selected
            property color focusColor: Theme.primary
            onChosenChanged: requestPaint()
            onFocusColorChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.beginPath();
                ctx.moveTo(width / 2, 1.5);
                ctx.lineTo(width - 1.5, height / 4);
                ctx.lineTo(width - 1.5, height * 3 / 4);
                ctx.lineTo(width / 2, height - 1.5);
                ctx.lineTo(1.5, height * 3 / 4);
                ctx.lineTo(1.5, height / 4);
                ctx.closePath();
                ctx.lineWidth = chosen ? 2 : 1;
                ctx.strokeStyle = chosen ? focusColor : Archive.hairline;
                ctx.stroke();
            }
        }
        Rectangle {
            visible: tile.mode === "hex" && tile.selected
            width: 34; height: 16
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            color: Theme.primary
            Text {
                anchors.centerIn: parent
                text: tile.indexLabel
                font.family: Archive.mono
                font.pixelSize: 9
                color: Theme.primaryText
            }
        }
        Rectangle {
            visible: tile.mode === "grid" && tile.selected
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 6
            height: 18
            color: "#e62E3440"
            Text {
                anchors.fill: parent
                anchors.leftMargin: 5
                anchors.rightMargin: 5
                verticalAlignment: Text.AlignVCenter
                text: tile.indexLabel + "  " + tile.caption
                font.family: Archive.mono
                font.pixelSize: 10
                color: Archive.ink
                elide: Text.ElideMiddle
            }
        }
        Rectangle {
            visible: tile.selected && tile.mode === "deck"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 2
            color: Theme.primary
        }
        Text {
            visible: tile.mode === "deck" && tile.height >= 120
            x: 9
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 5
            width: parent.width - 18
            text: tile.caption + " · " + tile.indexLabel
            color: tile.selected ? "#2E3440" : Archive.dim
            font.family: Archive.mono
            font.pixelSize: 10
            elide: Text.ElideMiddle
        }
        Repeater {
            model: tile.featured && tile.mode === "cinema" ? 4 : 0
            Item {
                required property int index
                x: index % 2 ? tile.width - 12 : 0
                y: index >= 2 ? tile.height - 12 : 0
                width: 12; height: 12
                Rectangle {
                    width: parent.width; height: 3
                    y: parent.index >= 2 ? parent.height - 3 : 0
                    color: "#b32E3440"
                }
                Rectangle {
                    width: 3; height: parent.height
                    x: parent.index % 2 ? parent.width - 3 : 0
                    color: "#b32E3440"
                }
                Rectangle {
                    width: parent.width; height: 1
                    y: parent.index >= 2 ? parent.height - 1 : 0
                    color: Theme.primary
                }
                Rectangle {
                    width: 1; height: parent.height
                    x: parent.index % 2 ? parent.width - 1 : 0
                    color: Theme.primary
                }
            }
        }
        MouseArea {
            id: hit
            anchors.fill: parent
            containmentMask: QtObject {
                function contains(point: point): bool {
                    const x = point.x / hit.width;
                    const y = point.y / hit.height;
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
