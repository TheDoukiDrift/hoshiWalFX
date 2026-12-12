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
                source: tile.mode === "coverflow" ? tile.imageUrl : ""
                asynchronous: true
                sourceSize.width: Math.max(1, Math.ceil(width * 1.5))
                sourceSize.height: Math.max(1, Math.ceil(height * 1.5))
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
                sourceSize.width: Math.max(1, Math.ceil(width * 1.5))
                sourceSize.height: Math.max(1, Math.ceil(height * 1.5))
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
        Rectangle {
            anchors.fill: parent
            color: tile.mode === "deck" ? (tile.selected ? Archive.paper : Archive.stone)
                : tile.mode === "grid" && tile.selected ? Archive.paper : tile.vinyl ? Archive.stone : "transparent"
            border.width: tile.mode === "deck" || tile.vinyl || tile.selected ? 1 : 0
            border.color: tile.selected ? Theme.primary : Archive.hairline
        }
        Rectangle {
            id: disc
            anchors.fill: parent
            anchors.margins: tile.mode === "deck" ? 8 : tile.vinyl ? 8
                : tile.mode === "grid" && tile.selected ? 6 : tile.selected ? 2 : hit.containsMouse ? 1 : 0
            anchors.bottomMargin: tile.mode === "deck" ? 22 : anchors.margins
            clip: true
            color: "#181b21"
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
            visible: tile.selected && (tile.mode === "vinyl" || tile.mode === "coverflow")
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 8
            width: Math.min(parent.width - 16, Math.max(50, label.implicitWidth + 10))
            height: 18
            color: "#e62E3440"
            Text {
                id: label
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
