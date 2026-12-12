// SPDX-License-Identifier: GPL-3.0-only
pragma ComponentBehavior: Bound
import QtQuick
import "PickerState.js" as Picker
import "PickerTheme.js" as Archive
import qs.Common

ListView {
    id: gallery
    required property var picker
    property bool dragging: false
    property real dragOrigin: 0
    readonly property var ratios: picker.files.map(path => picker.sizes[path] || 0)
    model: Picker.rows(ratios, Math.max(0, width - 28), 145 * picker.zoom, 1)
    readonly property int selection: picker.index
    readonly property int activeRow: model.findIndex(r => selection >= r.start && selection < r.start + r.cells.length)
    currentIndex: -1
    keyNavigationEnabled: false
    clip: true
    spacing: 1
    header: Item {
        width: gallery.width
        height: 28
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 28
            anchors.verticalCenter: parent.verticalCenter
            text: {
                const count = Picker.folderCount(gallery.picker.files);
                return gallery.picker.files.length + " FRAMES  ·  "
                    + (count === 1 ? qsTr("%1 FOLDER") : qsTr("%1 FOLDERS")).arg(count);
            }
            color: Archive.dim
            font.family: Archive.mono
            font.pixelSize: 10
        }
    }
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
        Rectangle {
            x: 27
            width: 1
            height: parent.height
            color: Archive.hairline
        }
        Text {
            x: 2
            anchors.verticalCenter: parent.verticalCenter
            text: String(row.index + 1).padStart(2, "0")
            color: row.index === gallery.activeRow ? Theme.primary : Archive.dim
            font.family: Archive.mono
            font.pixelSize: 9
        }
        Repeater {
            model: row.modelData.cells
            PickerTile {
                required property var modelData
                readonly property string path: gallery.picker.files[modelData.index] ?? ""
                x: modelData.x + 28
                y: 0
                width: modelData.width
                height: row.height
                mode: gallery.picker.view
                selected: modelData.index === gallery.selection
                indexLabel: String(modelData.index + 1).padStart(3, "0")
                caption: gallery.picker.nameOf(path)
                imageUrl: gallery.picker.poster(path)
                videoUrl: selected ? gallery.picker.clipUrl : ""
                opacity: 1
                z: selected ? 1 : 0
                onPicked: gallery.picker.pick(modelData.index)
                onDragStarted: gallery.beginDrag()
                onDragMoved: (dx, dy) => gallery.dragTo(dx, dy)
                onDragFinished: gallery.endDrag()
            }
        }
    }
}
