// SPDX-License-Identifier: GPL-3.0-only
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services

PanelWindow {
    id: root
    signal dismiss()
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hoshiwalfx-picker"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: "#f52e3440"
    readonly property var library: WallpaperLibraryService
    readonly property var folders: library.visibleFolders.map(f => f.path)
    readonly property var views: ["grid", "hex", "vinyl", "slant"]
    property string view: SettingsData.getPluginSetting("hoshiWalFX", "pickerView", "grid")
    readonly property bool strip: view === "vinyl" || view === "slant"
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
        paths.sort((a, b) => nameOf(a).localeCompare(nameOf(b)));
        return reverse ? paths.reverse() : paths;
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
        if (files.length)
            choice = files[Math.max(0, Math.min(files.length - 1, index + step))];
    }

    component Label: Text {
        font.family: "monospace"
        font.pixelSize: 14
        color: "#eaedf2"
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
        color: chosen ? "#8bbccb" : hit.containsMouse ? "#505a6c" : "#3d4453"
        opacity: enabled ? 1 : 0.45
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.onPressAction: clicked()
        Label {
            id: caption
            anchors.centerIn: parent
            width: parent.width - 16
            horizontalAlignment: Text.AlignHCenter
            color: action.chosen ? "#242932" : "#eaedf2"
        }
        MouseArea {
            id: hit
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: action.clicked()
        }
    }

    ColumnLayout {
        id: panel
        anchors.fill: parent
        anchors.margins: Math.min(42, parent.width * 0.025)
        spacing: 12
        focus: true
        Keys.onPressed: event => {
            event.accepted = true;
            switch (event.key) {
            case Qt.Key_Escape: root.dismiss(); break;
            case Qt.Key_Return: case Qt.Key_Enter: root.apply(); break;
            case Qt.Key_Tab: root.changeView(root.views[(root.views.indexOf(root.view) + 1) % root.views.length]); break;
            case Qt.Key_Home: root.moveBy(-root.files.length); break;
            case Qt.Key_End: root.moveBy(root.files.length); break;
            case Qt.Key_Slash: search.forceActiveFocus(); search.selectAll(); break;
            case Qt.Key_Left: root.moveBy(-1); break;
            case Qt.Key_Right: root.moveBy(1); break;
            case Qt.Key_Up: root.moveBy(-grid.columns); break;
            case Qt.Key_Down: root.moveBy(grid.columns); break;
            default: event.accepted = false;
            }
        }
        RowLayout {
            Label { text: "HOSHI / WALFX"; font.bold: true; visible: panel.width > 710 }
            Item { Layout.fillWidth: true }
            Repeater {
                model: root.views
                Action {
                    required property string modelData
                    text: modelData.toUpperCase()
                    chosen: root.view === modelData
                    onClicked: root.changeView(modelData)
                }
            }
            Action { text: "ESC ×"; onClicked: root.dismiss() }
        }
        RowLayout {
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                color: "#262c36"
                border.color: search.activeFocus ? "#8bbccb" : "#465062"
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
                    font.family: "monospace"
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
                Layout.maximumWidth: panel.width * 0.24
                text: root.folder ? root.nameOf(root.folder) : qsTr("All folders")
                onClicked: root.folder = root.folders[root.folders.indexOf(root.folder) + 1] ?? ""
            }
            Action {
                text: [qsTr("All media"), qsTr("Images"), qsTr("Videos")][root.kind]
                onClicked: root.kind = (root.kind + 1) % 3
            }
            Action { text: root.reverse ? "Z–A" : "A–Z"; onClicked: root.reverse = !root.reverse }
        }
        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: root.strip || panel.width < 850 ? 1 : 2
            columnSpacing: 16
            GridView {
                id: grid
                Layout.fillWidth: true
                Layout.fillHeight: !root.strip
                Layout.preferredHeight: root.strip ? Math.min(275, panel.height * 0.32) : 0
                Layout.minimumHeight: 0
                clip: true
                model: root.files
                currentIndex: root.index
                keyNavigationEnabled: false
                boundsBehavior: Flickable.StopAtBounds
                readonly property int columns: root.strip ? 1 : Math.max(1, Math.floor(width / (root.hex ? 150 : 198)))
                flow: root.strip ? GridView.FlowTopToBottom : GridView.FlowLeftToRight
                cellWidth: root.strip ? height * (root.view === "vinyl" ? 1 : 1.28) : Math.floor(width / (columns + (root.hex ? 0.5 : 0)))
                cellHeight: root.strip ? height : Math.floor(cellWidth * (root.hex ? 0.866 : 0.60))
                bottomMargin: root.hex ? cellHeight / 3 : 0
                highlightMoveDuration: 140
                onCurrentIndexChanged: Qt.callLater(reveal)
                onCellWidthChanged: Qt.callLater(reveal)
                onCellHeightChanged: Qt.callLater(reveal)
                function reveal() {
                    if (root.index >= 0)
                        positionViewAtIndex(root.index, root.hex ? GridView.Center : GridView.Contain);
                }
                delegate: PickerTile {
                    required property int index
                    required property string modelData
                    width: grid.cellWidth
                    height: grid.cellHeight
                    offset: root.hex && Math.floor(index / grid.columns) % 2 ? width / 2 : 0
                    mode: root.view
                    selected: index === root.index
                    installed: modelData === root.current
                    video: VideoWallpaperService.isVideo(modelData)
                    imageUrl: root.urlFor(VideoWallpaperService.imageFor(modelData))
                    onPicked: { root.choice = modelData; panel.forceActiveFocus(); }
                }
                Label {
                    anchors.centerIn: parent
                    text: !root.library.enabled ? qsTr("Configure wallpaper folders in DMS")
                        : !root.library.loaded ? qsTr("Loading…") : qsTr("No matches")
                    visible: !grid.count
                }
            }
            Rectangle {
                Layout.fillHeight: true
                Layout.fillWidth: parent.columns === 1
                Layout.preferredWidth: parent.columns === 1 ? 0 : panel.width * 0.39
                Layout.minimumHeight: 0
                color: "#353638"
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    Item {
                        Layout.fillHeight: true
                        Layout.fillWidth: true
                        Item {
                            readonly property real ratio: root.monitor ? root.monitor.width / root.monitor.height : 16/9
                            anchors.centerIn: parent
                            width: Math.min(parent.width, parent.height * ratio)
                            height: width / ratio
                            clip: true
                            Image {
                                id: preview
                                anchors.fill: parent
                                asynchronous: true
                                cache: false
                                source: root.urlFor(VideoWallpaperService.imageFor(root.selected))
                                fillMode: Image.PreserveAspectCrop
                            }
                            Loader {
                                id: player
                                anchors.fill: parent
                                source: root.movie ? "PickerVideo.qml" : ""
                                property url clip: root.urlFor(root.selected)
                                onLoaded: item.clip = Qt.binding(() => player.clip)
                            }
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        text: root.nameOf(root.selected)
                        elide: Text.ElideMiddle
                    }
                    RowLayout {
                        Label {
                            Layout.fillWidth: true
                            text: root.movie ? "VIDEO" : preview.status === Image.Ready
                                ? preview.sourceSize.width + " × " + preview.sourceSize.height : "—"
                        }
                        Action {
                            text: SessionData.perMonitorWallpaper ? root.targetName : qsTr("All screens")
                            enabled: SessionData.perMonitorWallpaper && Quickshell.screens.length > 1
                            onClicked: {
                                const screens = Quickshell.screens;
                                root.monitor = screens[(screens.indexOf(root.monitor) + 1) % screens.length];
                            }
                        }
                        Action { text: qsTr("Apply ↵"); chosen: true; enabled: !!root.selected; onClicked: root.apply() }
                    }
                }
            }
        }
        Label {
            Layout.fillWidth: true
            color: "#a9c5cd"
            text: (root.index + 1) + " / " + root.files.length + qsTr("     ← →  Browse     TAB  View     /  Search     ENTER  Apply")
        }
    }
}
