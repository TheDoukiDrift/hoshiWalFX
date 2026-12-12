// SPDX-License-Identifier: GPL-3.0-only
pragma ComponentBehavior: Bound
import QtQuick
import "PickerState.js" as Picker
import "PickerTheme.js" as Archive
import qs.Common

Item {
    id: film
    required property var picker
    readonly property string style: picker.view
    readonly property bool slant: style === "slant"
    readonly property bool vinyl: style === "vinyl"
    readonly property bool cover: style === "coverflow"
    readonly property bool deck: style === "deck"
    readonly property bool cinema: style === "cinema"
    readonly property int focusIndex: picker.index
    readonly property int limit: slant ? 11 : deck || vinyl ? 7 : 9
    readonly property int count: Math.min(limit, picker.files.length)
    readonly property real cardHeight: Math.min(height * (cinema ? 0.16 : slant ? 0.515 : deck ? 0.72 : 0.64) * picker.zoom,
                                               width * (cinema ? 0.083 : vinyl ? 0.44 : deck ? 0.46 : 0.32))
    readonly property real expanded: cardHeight * (vinyl ? 1 : cover ? 1.28 : 16/9)
    readonly property real narrow: (width - expanded) / Math.max(1, limit - 1)
    readonly property real pitch: cinema ? expanded + 1 : vinyl ? expanded * 0.54 : expanded * 0.34
    readonly property int gateHeight: slant ? 26 : 0
    readonly property real sprocketOffset: (((position % 1) + 1) % 1) * 18
    property bool dragging: false
    property int dragSteps: 0
    property int destination: 0
    property real position: destination
    property int previous: -1
    onFocusIndexChanged: {
        let delta = focusIndex - previous;
        if (Math.abs(delta) > picker.files.length / 2)
            delta -= Math.sign(delta) * picker.files.length;
        if (previous >= 0 && focusIndex >= 0 && Math.abs(delta) <= (limit - 1)/2)
            destination += delta;
        previous = focusIndex;
    }
    Behavior on position { NumberAnimation { duration: film.picker.motion; easing.type: Easing.OutCubic } }
    function beginDrag() {
        dragging = true;
        dragSteps = 0;
    }
    function dragTo(dx) {
        const next = Math.trunc(-dx / Math.max(50, cardHeight * 0.22));
        if (next !== dragSteps) {
            picker.moveBy(next - dragSteps);
            dragSteps = next;
        }
    }
    function endDrag() { dragging = false; }
    function edge(slot) {
        return width / 2 + slot * narrow + Math.max(-0.5, Math.min(0.5, slot)) * (expanded - narrow);
    }
    Loader {
        active: film.cinema
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(film.width, (film.height - film.cardHeight - 22) * film.picker.aspect)
        height: width / film.picker.aspect
        y: (film.height - film.cardHeight - 22 - height) / 2
        sourceComponent: PickerTile {
            mode: "cinema"
            featured: true
            selected: true
            imageUrl: film.picker.poster(film.picker.selected)
            videoUrl: film.picker.clipUrl
            onPicked: film.picker.pick(film.focusIndex)
        }
    }
    Rectangle {
        visible: film.cover
        x: film.width * 0.04
        width: film.width * 0.92
        height: 1
        y: (film.height + film.cardHeight) / 2 + 8
        color: Archive.hairline
    }
    Item {
        width: parent.width
        height: film.cardHeight
        y: film.cinema ? parent.height - height : (parent.height - height)/2
        clip: film.cinema
        Rectangle {
            objectName: "film-band"
            visible: film.slant
            z: 0
            x: 0
            y: -film.gateHeight
            width: film.width
            height: film.cardHeight + 2 * film.gateHeight
            color: "#15171c"
            border.width: 1
            border.color: Archive.hairline
        }
        Repeater {
            model: film.count
            Item {
                id: card
                required property int index
                // Recycle only the outer slots. The active card keeps its texture while moving.
                readonly property int span: Math.max(1, film.count)
                readonly property int turn: index - span * Math.floor((index - film.position)/span + 0.5)
                readonly property real slot: turn - film.position
                readonly property real depth: Math.abs(slot)
                readonly property int length: Math.max(1, film.picker.files.length)
                readonly property int fileIndex: ((film.focusIndex + turn - film.destination) % length + length) % length
                readonly property bool chosen: fileIndex === film.focusIndex
                readonly property real centerLift: Math.max(0, 1 - depth)
                readonly property real side: Math.max(-1, Math.min(1, slot))
                readonly property real offsetX: film.deck ? slot * width * 0.058
                    : film.cover ? side * width * 0.52 + slot * Math.min(film.pitch, film.width * 0.116)
                    : film.vinyl ? slot * film.pitch - centerLift * width * 0.04
                    : slot * film.pitch
                width: film.slant ? film.edge(slot + 0.5) - film.edge(slot - 0.5) : film.expanded
                height: film.cardHeight
                x: film.slant ? film.edge(slot - 0.5) : (film.width - width)/2 + offsetX
                y: film.deck ? -depth * height * 0.07
                    : film.vinyl ? slot * height * 0.11 - centerLift * height * 0.20 : 0
                z: film.vinyl ? 10 + slot : 10 - depth
                scale: film.cinema || film.slant ? 1 : 1 - Math.min(depth, 4) * (film.vinyl ? 0.111 : 0.064)
                opacity: film.vinyl ? 1
                    : film.slant ? Math.max(0.43, 1 - 0.57 * depth / 7.5)
                    : Math.max(0, 1 - depth * (film.deck ? 0.19 : 0.17))
                rotation: film.deck ? slot * 3.4 + Picker.printJitter(film.picker.files[fileIndex] ?? "") : 0
                transform: Rotation {
                    origin.x: card.width / 2
                    origin.y: card.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: film.cover ? -card.side * 52 : 0
                }
                PickerTile {
                    anchors.fill: parent
                    mode: film.style
                    selected: card.chosen
                    motion: film.picker.motion
                    slantWidth: 0
                    fade: film.vinyl ? Math.min(1, depth / 3) : 0
                    caption: film.picker.nameOf(film.picker.files[card.fileIndex] ?? "")
                    indexLabel: String(card.fileIndex + 1).padStart(3, "0") + "/" + String(film.picker.files.length).padStart(3, "0")
                    imageUrl: film.picker.poster(film.picker.files[card.fileIndex])
                    videoUrl: card.chosen && !film.cinema ? film.picker.clipUrl : ""
                    onPicked: film.picker.pick(card.fileIndex)
                    onDragStarted: film.beginDrag()
                    onDragMoved: dx => film.dragTo(dx)
                    onDragFinished: film.endDrag()
                }
                Text {
                    visible: film.cinema && card.chosen
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 1
                    text: "▼"
                    color: Theme.primary
                    font.pixelSize: 10
                }
                Text {
                    visible: film.cinema && card.height >= 70
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 3
                    text: String(card.fileIndex + 1).padStart(3, "0")
                    color: "white"
                    font.family: Archive.mono
                    font.pixelSize: 9
                    style: Text.Outline
                    styleColor: "#2E3440"
                }
            }
        }
        Repeater {
            model: film.slant ? 2 : 0
            Rectangle {
                id: gate
                required property int index
                z: 20
                width: parent.width
                height: film.gateHeight
                y: index === 0 ? -height : film.cardHeight
                color: "transparent"
                clip: true
                Repeater {
                    model: Math.ceil(film.width / 18) + 1
                    Rectangle {
                        required property int index
                        x: index * 18 + 6 - film.sprocketOffset
                        anchors.verticalCenter: gate.verticalCenter
                        width: 7
                        height: 11
                        radius: 2
                        color: "#39404a"
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    text: index === 0 ? "▸ A-" + String(film.focusIndex + 1).padStart(3, "0")
                        : "HOSHI FILM · 400TX"
                    color: index === 0 ? Theme.primary : Archive.dim
                    font.family: Archive.mono
                    font.pixelSize: 9
                    style: Text.Outline
                    styleColor: "#15171c"
                }
            }
        }
    }
}
