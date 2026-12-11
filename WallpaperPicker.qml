// SPDX-License-Identifier: GPL-3.0-only
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services
import "PickerState.js" as Picker

PanelWindow {
    id: root
    signal dismiss()
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hoshiwalfx-picker"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: "#23000000"
    readonly property var library: WallpaperLibraryService
    readonly property var folders: library.visibleFolders.map(f => f.path)
    readonly property var views: Picker.views
    readonly property string view: Picker.view(SettingsData.getPluginSetting("hoshiWalFX", "pickerView", "slant"))
    property var favorites: PluginService.loadPluginState("hoshiWalFX", "favorites", [])
    property var recent: PluginService.loadPluginState("hoshiWalFX", "recent", [])
    property string collection: "all"
    property var cycle: []
    onFilesChanged: cycle = []
    readonly property bool slant: view === "slant"
    readonly property bool vinyl: view === "vinyl"
    property bool controls: false
    property bool preview: false
    readonly property bool hex: view === "hex"
    property string folder: ""
    property int kind: 0
    property bool reverse: false
    property var monitor
    readonly property string targetName: monitor?.name ?? ""
    readonly property string current: SessionData.getMonitorWallpaper(targetName) || ""
    property string choice: ""
    readonly property var files: {
        const query = search.text.trim().toLowerCase();
        const visible = library.itemsIn(library.items, folder ? [folder] : folders);
        const paths = library.fitting(visible, targetName).map(item => library.variantFor(item, targetName))
            .filter(path => path && (!kind || VideoWallpaperService.isVideo(path) === (kind === 2))
                    && nameOf(path).toLowerCase().includes(query));
        if (collection === "recent") {
            const available = new Set(paths);
            return recent.filter(p => available.has(p));
        }
        const results = collection === "favorites" ? paths.filter(p => favorites.includes(p)) : paths;
        results.sort((a, b) => nameOf(a).localeCompare(nameOf(b)));
        return reverse ? results.reverse() : results;
    }
    readonly property int index: files.length ? Math.max(0, files.indexOf(choice)) : -1
    readonly property string selected: files[index] ?? ""
    readonly property bool movie: VideoWallpaperService.isVideo(selected)
    readonly property bool locked: IdleService.isShellLocked
    onLockedChanged: if (locked) dismiss()
    Component.onCompleted: {
        screen = CompositorService.getFocusedScreen();
        monitor = screen;
        choice = current;
        library.refCount++;
        panel.forceActiveFocus();
    }
    Component.onDestruction: library.refCount--
    Connections {
        target: Quickshell
        function onScreensChanged() { root.dismiss(); }
    }
    Connections {
        target: PluginService
        function onPluginStateChanged(id) {
            if (id === "hoshiWalFX")
                root.recent = PluginService.loadPluginState(id, "recent", []);
        }
    }

    function favorite() {
        if (!selected)
            return;
        favorites = favorites.includes(selected) ? favorites.filter(p => p !== selected) : favorites.concat(selected);
        PluginService.savePluginState("hoshiWalFX", "favorites", favorites);
    }
    function surprise() {
        if (!files.length)
            return;
        if (!cycle.length)
            cycle = Picker.shuffle(files, selected);
        choice = cycle.shift();
    }

    function nameOf(path) { return path.slice(path.lastIndexOf("/") + 1); }
    function urlFor(path) { return path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : ""; }
    function changeView(next) {
        SettingsData.setPluginSetting("hoshiWalFX", "pickerView", next);
        panel.forceActiveFocus();
    }
    function apply() {
        if (!selected || locked)
            return;
        SessionData.applyWallpaperPick(targetName, selected);
        dismiss();
    }
    function moveBy(step) {
        if (!files.length)
            return;
        const next = index + step;
        choice = files[slant ? (next + files.length) % files.length : Math.max(0, Math.min(files.length - 1, next))];
    }

    component Filmstrip: Item {
        id: film
        anchors.centerIn: parent
        width: parent.width
        height: Math.min(panel.height * 0.36, width * 0.32)
        readonly property real expanded: Math.min(width * 0.55, height * 16/9)
        readonly property real narrow: (width - expanded) / 14
        readonly property int count: visible ? Math.min(15, root.files.length) : 0
        property int destination: 0
        property real position: destination
        property int previous: -1
        property int focusIndex: root.index
        onFocusIndexChanged: {
            let delta = focusIndex - previous;
            if (Math.abs(delta) > root.files.length / 2)
                delta -= Math.sign(delta) * root.files.length;
            if (previous >= 0 && visible && Math.abs(delta) <= 7)
                destination += delta;
            previous = focusIndex;
        }
        Behavior on position { NumberAnimation { duration: 230; easing.type: Easing.OutCubic } }
        // Adjacent edges share the same expansion curve, so no gaps open during a scroll.
        function edge(slot) {
            return width / 2 + slot * narrow + Math.max(-0.5, Math.min(0.5, slot)) * (expanded - narrow);
        }
        Repeater {
            model: film.count
            Item {
                id: card
                required property int index
                readonly property int span: Math.max(1, film.count)
                readonly property int turn: index - span * Math.floor((index - film.position) / span + 0.5)
                readonly property real slot: turn - film.position
                readonly property int distance: turn - film.destination
                readonly property int length: Math.max(1, root.files.length)
                readonly property string path: root.files[((root.index + distance) % length + length) % length] ?? ""
                x: film.edge(slot - 0.5)
                width: film.edge(slot + 0.5) - x
                height: film.height
                opacity: hit.containsMouse ? 1 : 1 - 0.57 * Math.pow(Math.abs(slot) / 7.5, 2)
                transform: Matrix4x4 {
                    matrix: Qt.matrix4x4(1, -0.07, 0, film.height * 0.035,
                                         0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                }
                Rectangle {
                    anchors.fill: parent
                    clip: true
                    color: "#55000000"
                    Image {
                        anchors.centerIn: parent
                        width: film.expanded + film.height * 0.07
                        height: film.height
                        asynchronous: true
                        sourceSize.width: Math.ceil(width)
                        sourceSize.height: Math.ceil(height)
                        source: root.urlFor(VideoWallpaperService.imageFor(card.path))
                        fillMode: Image.PreserveAspectCrop
                        transform: Matrix4x4 {
                            matrix: Qt.matrix4x4(1, 0.07, 0, -film.height * 0.035,
                                                 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                        }
                        Loader {
                            anchors.fill: parent
                            source: card.distance === 0 && root.movie ? "PickerVideo.qml" : ""
                            onLoaded: item.clip = Qt.binding(() => root.urlFor(card.path))
                        }
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: "transparent"
                        border.color: card.distance === 0 ? "white" : "#80ffffff"
                        border.width: card.distance === 0 ? 2 : hit.containsMouse ? 1 : 0
                        antialiasing: true
                    }
                }
                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!card.distance) root.apply();
                        else root.moveBy(card.distance);
                        panel.forceActiveFocus();
                    }
                }
            }
        }
    }

    component Label: Text {
        font.pixelSize: 14
        color: "white"
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    component Action: Rectangle {
        id: action
        property alias text: caption.text
        property bool chosen: false
        signal clicked()
        implicitHeight: 36
        implicitWidth: caption.implicitWidth + 24
        radius: height / 2
        color: chosen ? "white" : hit.containsMouse ? "#aa000000" : "#73000000"
        opacity: enabled ? 1 : 0.45
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.onPressAction: clicked()
        Label {
            id: caption
            anchors.centerIn: parent
            width: parent.width - 16
            horizontalAlignment: Text.AlignHCenter
            color: action.chosen ? "black" : "white"
        }
        MouseArea {
            id: hit
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: action.clicked()
        }
    }

    Item {
        id: panel
        anchors.fill: parent
        focus: true
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: event => {
                if (event.button === Qt.RightButton) {
                    root.controls = !root.controls;
                    panel.forceActiveFocus();
                } else if (root.preview || root.controls) {
                    root.preview = root.controls = false;
                    panel.forceActiveFocus();
                } else {
                    root.dismiss();
                }
            }
        }
        WheelHandler {
            enabled: root.slant || root.vinyl || root.preview
            onWheel: event => {
                const delta = event.angleDelta.y || event.angleDelta.x;
                if (delta)
                    root.moveBy(delta > 0 ? -1 : 1);
            }
        }
        Keys.onPressed: event => {
            event.accepted = true;
            switch (event.key) {
            case Qt.Key_Escape: root.dismiss(); break;
            case Qt.Key_Return: case Qt.Key_Enter: root.apply(); break;
            case Qt.Key_Tab: root.changeView(root.views[(root.views.indexOf(root.view) + 1) % root.views.length]); break;
            case Qt.Key_Home: root.choice = root.files[0] ?? ""; break;
            case Qt.Key_End: root.choice = root.files[root.files.length - 1] ?? ""; break;
            case Qt.Key_Space: root.preview = !root.preview; break;
            case Qt.Key_F: root.controls = !root.controls; break;
            case Qt.Key_Slash: root.controls = true; search.forceActiveFocus(); search.selectAll(); break;
            case Qt.Key_Left: root.moveBy(-1); break;
            case Qt.Key_Right: root.moveBy(1); break;
            case Qt.Key_Up: root.moveBy(-grid.columns); break;
            case Qt.Key_Down: root.moveBy(grid.columns); break;
            default: event.accepted = false;
            }
        }
        RowLayout {
            visible: root.controls
            z: 5
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(6, parent.height * 0.07 - height / 2)
            width: Math.min(parent.width * 0.94, 860)
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: 18
                color: "#a6000000"
                border.color: search.activeFocus ? "white" : "transparent"
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 10
                    text: qsTr("/  Search")
                    visible: !search.text && !search.activeFocus
                }
                TextInput {
                    id: search
                    anchors.fill: parent
                    anchors.margins: 9
                    font.pixelSize: 14
                    color: "#eaedf2"
                    clip: true
                    selectByMouse: true
                    onAccepted: root.apply()
                    Keys.onDownPressed: { panel.forceActiveFocus(); root.moveBy(grid.columns); }
                    Keys.onTabPressed: panel.forceActiveFocus()
                    Keys.onEscapePressed: root.dismiss()
                }
            }
            Action {
                text: root.view
                onClicked: root.changeView(root.views[(root.views.indexOf(root.view) + 1) % root.views.length])
            }
            Action {
                Layout.maximumWidth: panel.width * 0.24
                text: root.folder ? root.nameOf(root.folder) : qsTr("All folders")
                onClicked: root.folder = root.folders[root.folders.indexOf(root.folder) + 1] ?? ""
            }
            Action {
                text: [qsTr("All media"), qsTr("Images"), qsTr("Videos")][root.kind]
                onClicked: root.kind = (root.kind + 1) % 3
            }
            Action { text: root.reverse ? "Z–A" : "A–Z"; onClicked: root.reverse = !root.reverse }
            Action {
                visible: SessionData.perMonitorWallpaper
                text: root.targetName
                enabled: Quickshell.screens.length > 1
                onClicked: {
                    const screens = Quickshell.screens;
                    root.monitor = screens[(screens.indexOf(root.monitor) + 1) % screens.length];
                }
            }
            Action { text: qsTr("Apply"); chosen: true; enabled: !!root.selected; onClicked: root.apply() }
        }
        Item {
            anchors.centerIn: parent
            width: parent.width * 0.86
            height: parent.height * 0.70
            visible: !root.preview
            GridView {
                id: grid
                visible: !root.slant
                anchors.centerIn: parent
                width: parent.width
                height: root.vinyl ? Math.min(parent.height * 0.64, width / 3) : parent.height
                clip: true
                model: visible ? root.files : []
                currentIndex: -1
                keyNavigationEnabled: false
                boundsBehavior: Flickable.StopAtBounds
                readonly property int columns: root.vinyl || root.slant ? 1 : Math.max(1, Math.floor(width / (root.hex ? 160 : 235)))
                flow: root.vinyl ? GridView.FlowTopToBottom : GridView.FlowLeftToRight
                cellWidth: root.vinyl ? height : Math.floor(width / (columns + (root.hex ? 0.5 : 0)))
                cellHeight: root.vinyl ? height : Math.floor(cellWidth * (root.hex ? 0.866 : 0.57))
                bottomMargin: root.hex ? cellHeight / 3 : 0
                highlightMoveDuration: 140
                property int selection: root.index
                onSelectionChanged: Qt.callLater(reveal)
                onCountChanged: Qt.callLater(reveal)
                onVisibleChanged: Qt.callLater(reveal)
                onCellWidthChanged: Qt.callLater(reveal)
                onCellHeightChanged: Qt.callLater(reveal)
                function reveal() {
                    if (visible && selection >= 0 && selection < count) {
                        forceLayout();
                        positionViewAtIndex(selection, GridView.Center);
                    }
                }
                delegate: PickerTile {
                    required property int index
                    required property string modelData
                    width: grid.cellWidth
                    height: grid.cellHeight
                    offset: root.hex && Math.floor(index / grid.columns) % 2 ? width / 2 : 0
                    mode: root.view
                    selected: index === root.index
                    videoUrl: selected && root.movie ? root.urlFor(modelData) : ""
                    opacity: selected ? 1 : 0.82
                    imageUrl: root.urlFor(VideoWallpaperService.imageFor(modelData))
                    onPicked: {
                        if (selected) root.apply();
                        else root.choice = modelData;
                        panel.forceActiveFocus();
                    }
                }
            }
            Filmstrip { visible: root.slant }
        }
        Image {
            anchors.fill: parent
            visible: root.preview
            source: visible ? root.urlFor(VideoWallpaperService.imageFor(root.selected)) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            Loader {
                anchors.fill: parent
                source: root.preview && root.movie ? "PickerVideo.qml" : ""
                onLoaded: item.clip = Qt.binding(() => root.urlFor(root.selected))
            }
        }
        Rectangle {
            visible: root.controls || !root.selected
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.93 - height / 2
            color: "#99000000"
            radius: 18
            height: 36
            width: Math.min(parent.width * 0.9, status.implicitWidth + 32)
            Label {
                id: status
                width: parent.width - 24
                anchors.centerIn: parent
                horizontalAlignment: Text.AlignHCenter
                text: root.selected ? (root.index + 1) + " / " + root.files.length + "    " + root.nameOf(root.selected)
                    : !root.library.enabled ? qsTr("Configure wallpaper folders in DMS")
                    : !root.library.loaded ? qsTr("Loading…") : qsTr("No matches")
            }
        }
    }
}
