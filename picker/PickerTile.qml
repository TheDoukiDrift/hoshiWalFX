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
    property real fade: 0
    signal picked()
    signal dragStarted()
    signal dragMoved(real dx, real dy)
    signal dragFinished()
    property bool pressed: false
    property bool moved: false
    property real pressX: 0
    property real pressY: 0
    readonly property bool vinyl: mode === "vinyl"
    readonly property bool vinylOut: vinyl && selected
    readonly property real vinylDisc: Math.min(width, height) * 0.90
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
        Image {
            id: chamferImage
            z: -2
            visible: tile.vinyl
            width: tile.width
            height: tile.height
            source: Qt.resolvedUrl("../assets/vinyl-mask.png")
            fillMode: Image.Stretch
        }
        ShaderEffectSource {
            id: chamferMask
            visible: tile.vinyl
            sourceItem: chamferImage
            hideSource: true
            width: tile.width
            height: tile.height
        }
        // The record lives behind its sleeve: opaque sleeves hide all but a
        // sliver, until the chosen sleeve shifts away and the record spins.
        Item {
            id: vinylRecord
            objectName: "vinyl-record"
            visible: tile.vinyl
            width: tile.vinylDisc
            height: width
            x: tile.width - width * (tile.vinylOut ? 0.82 : 0.92)
            y: -height * (tile.vinylOut ? 0.18 : 0.08)
            Behavior on x {
                enabled: tile.motion > 0
                NumberAnimation { duration: tile.motion; easing.type: Easing.OutCubic }
            }
            Behavior on y {
                enabled: tile.motion > 0
                NumberAnimation { duration: tile.motion; easing.type: Easing.OutCubic }
            }
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "#14171c"
                border.width: 1
                border.color: Archive.hairline
            }
            Item {
                id: grooves
                objectName: "vinyl-grooves"
                anchors.fill: parent
                Repeater {
                    model: 7
                    Rectangle {
                        required property int index
                        anchors.centerIn: parent
                        width: grooves.width * (0.62 + index * 0.05)
                        height: width
                        radius: width / 2
                        color: "transparent"
                        border.width: 1
                        border.color: "#2b3038"
                    }
                }
                // The name is printed along an arc on the record and turns
                // with it, so it becomes readable as it passes the exposed strip.
                Item {
                    id: vinylName
                    objectName: "vinyl-name"
                    property string text: tile.caption
                    property real radius: grooves.width * 0.40
                    property real fontSize: Math.max(9, Math.min(13, Math.round(tile.vinylDisc * 0.05)))
                    property real naturalStep: radius > 0 ? Math.atan2(fontSize * 0.72, radius) * 180 / Math.PI : 10
                    property real step: Math.min(naturalStep,
                                                  tile.caption.length > 1 ? 150 / (tile.caption.length - 1) : naturalStep)
                    anchors.fill: parent
                    visible: tile.vinylOut
                    Repeater {
                        model: tile.caption.length
                        Text {
                            required property int index
                            readonly property real angleDeg: -((tile.caption.length - 1) * vinylName.step / 2)
                                + index * vinylName.step
                            readonly property real angle: angleDeg * Math.PI / 180
                            x: grooves.width / 2 + vinylName.radius * Math.sin(angle) - width / 2
                            y: grooves.height / 2 - vinylName.radius * Math.cos(angle) - height / 2
                            width: vinylName.fontSize * 0.75
                            height: vinylName.fontSize * 1.25
                            rotation: angleDeg
                            text: tile.caption[index]
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font.family: Archive.mono
                            font.pixelSize: vinylName.fontSize
                            color: Archive.paper
                            opacity: 0.85
                        }
                    }
                }
                RotationAnimator on rotation {
                    objectName: "vinyl-spin"
                    running: tile.vinylOut && tile.motion > 0
                    from: 0; to: 360
                    duration: Math.max(1, Math.round(6000 * tile.motion / 230))
                    loops: Animation.Infinite
                }
            }
            Rectangle {
                objectName: "vinyl-fog-record"
                visible: tile.vinyl
                anchors.fill: parent
                color: Archive.bg
                opacity: tile.fade * 0.55
            }
        }
        Item {
            id: sleeve
            anchors.fill: parent
            layer.enabled: tile.vinyl
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: chamferMask
            }
            Rectangle {
                anchors.fill: parent
                color: tile.mode === "deck" ? (tile.selected ? Archive.paper : Archive.stone)
                    : tile.mode === "grid" && tile.selected ? Archive.paper : tile.vinyl ? Archive.paper : "transparent"
                border.width: tile.mode === "slant" ? (tile.selected ? 2 : 1)
                    : tile.mode === "deck" || tile.vinyl || tile.selected ? 1 : 0
                border.color: tile.selected ? Theme.primary : Archive.hairline
            }
            Canvas {
                id: paperTexture
                visible: tile.vinyl
                anchors.fill: parent
                property string seedText: tile.caption + "|" + tile.indexLabel
                onSeedTextChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    let seed = 2166136261 >>> 0;
                    for (let i = 0; i < seedText.length; i++) {
                        seed ^= seedText.charCodeAt(i);
                        seed = Math.imul(seed, 16777619) >>> 0;
                    }
                    const next = () => {
                        seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
                        return seed / 4294967296;
                    };
                    for (let i = 0; i < 6; i++) {
                        ctx.fillStyle = "rgba(146,110,58," + (0.03 + next() * 0.04) + ")";
                        ctx.beginPath();
                        ctx.arc(next() * width, next() * height, 18 + next() * 52, 0, 6.283);
                        ctx.fill();
                    }
                    for (let i = 0; i < 110; i++) {
                        ctx.fillStyle = "rgba(110,82,40," + (0.05 + next() * 0.10) + ")";
                        ctx.fillRect(next() * width, next() * height, 1 + next() * 2, 1 + next() * 1.5);
                    }
                    ctx.strokeStyle = "rgba(120,92,45,0.10)";
                    ctx.lineWidth = 10;
                    ctx.strokeRect(5, 5, width - 10, height - 10);
                    ctx.strokeStyle = "rgba(255,255,255,0.18)";
                    ctx.lineWidth = 1;
                    ctx.strokeRect(12, 12, width - 24, height - 24);
                }
            }
            Rectangle {
                id: disc
                anchors.fill: parent
                anchors.margins: tile.mode === "deck" ? 8 : tile.vinyl ? 8
                    : tile.mode === "slant" ? 4
                    : tile.mode === "grid" && tile.selected ? 6 : tile.selected ? 2 : hit.containsMouse ? 1 : 0
                anchors.bottomMargin: tile.mode === "deck" ? 22 : anchors.margins
                clip: !tile.vinyl
                color: tile.vinyl ? "transparent" : "#181b21"
                Item {
                    id: stamp
                    objectName: "vinyl-stamp"
                    anchors.centerIn: parent
                    width: tile.vinyl ? parent.width * 0.72
                        : tile.slantWidth ? tile.slantWidth + tile.height * tile.shear : parent.width
                    height: tile.vinyl ? parent.height * 0.70 : parent.height
                    rotation: tile.vinyl ? -2.5 : 0
                    Rectangle {
                        visible: tile.vinyl
                        anchors.fill: parent
                        color: "#f4efe3"
                        border.width: 1
                        border.color: Archive.hairline
                    }
                    Image {
                        id: artwork
                        anchors.fill: parent
                        anchors.margins: tile.vinyl ? 6 : 0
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
                    Repeater {
                        id: topHoles
                        visible: tile.vinyl
                        model: tile.vinyl ? Math.max(2, Math.floor(stamp.width / 14)) : 0
                        Rectangle {
                            objectName: "vinyl-perforation"
                            required property int index
                            width: 6
                            height: 6
                            radius: 3
                            x: (index + 0.5) * stamp.width / topHoles.count - width / 2
                            y: -height / 2
                            color: Archive.paper
                            border.width: 1
                            border.color: Archive.hairline
                        }
                    }
                    Repeater {
                        id: bottomHoles
                        visible: tile.vinyl
                        model: tile.vinyl ? Math.max(2, Math.floor(stamp.width / 14)) : 0
                        Rectangle {
                            objectName: "vinyl-perforation"
                            required property int index
                            width: 6
                            height: 6
                            radius: 3
                            x: (index + 0.5) * stamp.width / bottomHoles.count - width / 2
                            y: stamp.height - height / 2
                            color: Archive.paper
                            border.width: 1
                            border.color: Archive.hairline
                        }
                    }
                    Repeater {
                        id: leftHoles
                        visible: tile.vinyl
                        model: tile.vinyl ? Math.max(2, Math.floor(stamp.height / 14)) : 0
                        Rectangle {
                            objectName: "vinyl-perforation"
                            required property int index
                            width: 6
                            height: 6
                            radius: 3
                            x: -width / 2
                            y: (index + 0.5) * stamp.height / leftHoles.count - height / 2
                            color: Archive.paper
                            border.width: 1
                            border.color: Archive.hairline
                        }
                    }
                    Repeater {
                        id: rightHoles
                        visible: tile.vinyl
                        model: tile.vinyl ? Math.max(2, Math.floor(stamp.height / 14)) : 0
                        Rectangle {
                            objectName: "vinyl-perforation"
                            required property int index
                            width: 6
                            height: 6
                            radius: 3
                            x: stamp.width - width / 2
                            y: (index + 0.5) * stamp.height / rightHoles.count - height / 2
                            color: Archive.paper
                            border.width: 1
                            border.color: Archive.hairline
                        }
                    }
                    Rectangle {
                        visible: tile.vinyl
                        width: stamp.width * 0.22
                        height: 10
                        x: stamp.width * 0.68
                        y: -4
                        rotation: -38
                        color: "#e9e1c8"
                        opacity: 0.55
                        border.width: 1
                        border.color: Archive.hairline
                    }
                }
                Text {
                    objectName: "slant-frame-number"
                    visible: tile.mode === "slant" && tile.width >= 24
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 4
                    text: tile.indexLabel.slice(0, 3)
                    font.family: Archive.mono
                    font.pixelSize: 9
                    color: "white"
                    opacity: 0.85
                    style: Text.Outline
                    styleColor: "#15171c"
                }
                Rectangle {
                    visible: tile.vinyl && tile.width >= 110
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 8
                    width: Math.min(parent.width - 16, vinylCaption.implicitWidth + 10)
                    height: 16
                    color: "#b22E3440"
                    Text {
                        id: vinylCaption
                        objectName: "vinyl-caption"
                        anchors.fill: parent
                        anchors.leftMargin: 5
                        anchors.rightMargin: 5
                        verticalAlignment: Text.AlignVCenter
                        text: tile.caption
                        font.family: Archive.mono
                        font.pixelSize: 9
                        color: Archive.ink
                        elide: Text.ElideMiddle
                    }
                }
            }
            Rectangle {
                objectName: "vinyl-fog-sleeve"
                visible: tile.vinyl
                anchors.fill: parent
                color: Archive.bg
                opacity: tile.fade * 0.55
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
            visible: tile.selected && tile.mode === "coverflow"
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
