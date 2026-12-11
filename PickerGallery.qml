// SPDX-License-Identifier: GPL-3.0-only
pragma ComponentBehavior: Bound
import QtQuick
import "PickerState.js" as Picker

ListView {
    id: gallery
    required property var picker
    readonly property bool hex: picker.view === "hex"
    property bool dragging: false
    property real dragOrigin: 0
    readonly property var ratios: picker.files.map(path => hex ? 1 : picker.sizes[path] || 0)
    model: Picker.rows(ratios, width, (hex ? 160 : 145) * picker.zoom, hex)
    readonly property int selection: picker.index
    readonly property int activeRow: model.findIndex(r => selection >= r.start && selection < r.start + r.cells.length)
    currentIndex: -1
    keyNavigationEnabled: false
    clip: true
    spacing: hex ? 0 : 6
    bottomMargin: hex && count ? model[0].height / 3 + 8 : 0
    boundsBehavior: Flickable.StopAtBounds
    onActiveRowChanged: Qt.callLater(reveal)
    onModelChanged: Qt.callLater(reveal)
    function reveal() {
        if (activeRow >= 0 && activeRow < count) {
            forceLayout();
            positionViewAtIndex(activeRow, ListView.Center);
        }
    }
    function beginDrag() {
        dragging = true;
        dragOrigin = contentY;
    }
    function dragTo(dx, dy) {
        contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), dragOrigin - dy));
    }
    function endDrag() { dragging = false; }
    function vertical(step) {
        const next = model[activeRow + step];
        if (!next || activeRow < 0)
            return;
        const row = model[activeRow];
        if (selection < row.start || selection >= row.start + row.cells.length)
            return;
        const cell = row.cells[selection - row.start];
        const distance = c => Math.abs(c.x + c.width/2 - cell.x - cell.width/2);
        const nearest = next.cells.reduce((a, b) => distance(a) <= distance(b) ? a : b);
        picker.choice = picker.files[nearest.index];
    }
    delegate: Item {
        id: row
        required property var modelData
        required property int index
        z: index === gallery.activeRow ? 2 : 1
        width: gallery.width
        height: modelData.height
        Repeater {
            model: row.modelData.cells
            PickerTile {
                required property var modelData
                readonly property string path: gallery.picker.files[modelData.index] ?? ""
                x: modelData.x + (gallery.hex ? 3 : 0)
                y: gallery.hex ? 3 : 0
                width: modelData.width
                height: gallery.hex ? row.height * 4/3 - 6 : row.height
                mode: gallery.picker.view
                selected: modelData.index === gallery.selection
                imageUrl: gallery.picker.poster(path)
                videoUrl: selected ? gallery.picker.clipUrl : ""
                opacity: selected ? 1 : 0.84
                z: selected ? 1 : 0
                scale: gallery.hex ? (selected ? 1.035 : 0.94) : 1
                Behavior on scale { NumberAnimation { duration: gallery.picker.motion; easing.type: Easing.OutCubic } }
                onPicked: gallery.picker.pick(modelData.index)
                onDragStarted: gallery.beginDrag()
                onDragMoved: (dx, dy) => gallery.dragTo(dx, dy)
                onDragFinished: gallery.endDrag()
            }
        }
    }
}
