// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Effects

Item {
    id: tile
    required property real offset
    required property string mode
    required property bool selected
    required property bool installed
    required property bool video
    required property url imageUrl
    signal picked()
    readonly property bool vinyl: mode === "vinyl"

    Item {
        id: frame
        x: tile.offset + 4
        y: 4
        width: tile.width - 8
        height: tile.height * (tile.mode === "hex" ? 4/3 : 1) - 8
        Canvas {
            id: shape
            anchors.fill: parent
            visible: false
            layer.enabled: true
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
                    const skew = mode === "slant" ? width * 0.18 : 0;
                    ctx.moveTo(skew, 0);
                    ctx.lineTo(width, 0);
                    ctx.lineTo(width - skew, height);
                    ctx.lineTo(0, height);
                }
                ctx.closePath();
                ctx.fillStyle = "white";
                ctx.fill();
            }
        }
        Rectangle {
            anchors.fill: parent
            color: tile.selected ? "#8bbccb" : hit.containsMouse ? "#eaedf2" : "#414958"
            layer.enabled: tile.mode !== "grid"
            layer.effect: MultiEffect { maskEnabled: true; maskSource: shape }
        }
        Rectangle {
            id: disc
            anchors.fill: parent
            anchors.margins: tile.selected ? 6 : 2
            color: "#181b21"
            layer.enabled: tile.mode !== "grid"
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
                anchors.centerIn: parent
                width: parent.width * (tile.vinyl ? 0.64 : 1)
                height: parent.height * (tile.vinyl ? 0.64 : 1)
                source: tile.imageUrl
                asynchronous: true
                sourceSize.width: 420
                sourceSize.height: 420
                fillMode: Image.PreserveAspectCrop
                clip: true
                layer.enabled: tile.vinyl
                layer.effect: MultiEffect { maskEnabled: true; maskSource: shape }
            }
            Rectangle {
                visible: tile.vinyl
                anchors.centerIn: parent
                width: 10; height: 10; radius: 5
                color: "#181b21"
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.69
                text: (tile.video ? "▶ " : "") + (tile.installed ? "✓" : "")
                color: "white"
                style: Text.Outline
                styleColor: "#181b21"
                font.pixelSize: 17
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
                    if (tile.mode === "slant")
                        return x >= (1 - y) * 0.18 && x <= 1 - y * 0.18;
                    return true;
                }
            }
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.picked()
        }
    }
}
