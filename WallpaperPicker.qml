// SPDX-License-Identifier: GPL-3.0-only
pragma ComponentBehavior: Bound
import QtQuick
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
    color: Qt.rgba(0, 0, 0, setting("pickerDim", 14)/100)

    function setting(key, fallback) { return SettingsData.getPluginSetting("hoshiWalFX", key, fallback); }
    readonly property string view: Picker.view(setting("pickerView", "slant"))
    readonly property bool gallery: view === "grid" || view === "hex"
    readonly property real zoom: setting("pickerScale", 100)/100
    readonly property int speed: setting("pickerSpeed", 100)
    readonly property int motion: speed > 0 ? Math.round(23000/speed) : 0
    readonly property var library: WallpaperLibraryService
    readonly property var folders: library.visibleFolders.map(f => f.path)
    property var favorites: []
    property var recent: []
    property string collection: "all"
    property var cycle: []
    property bool controls: false
    property bool preview: false
    property string folder: ""
    property int kind: 0
    property bool reverse: false
    property var monitor
    readonly property string targetName: monitor?.name ?? ""
    readonly property real aspect: monitor ? monitor.width / monitor.height : 16/9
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
    onFilesChanged: cycle = []
    readonly property int index: files.length ? Math.max(0, files.indexOf(choice)) : -1
    readonly property string selected: files[index] ?? ""
    readonly property string clipUrl: setting("pickerAutoplay", true) && VideoWallpaperService.isVideo(selected) ? urlFor(selected) : ""
    readonly property bool locked: IdleService.isShellLocked
    onLockedChanged: if (locked) dismiss()
    Component.onCompleted: {
        screen = CompositorService.getFocusedScreen();
        monitor = screen;
        choice = current;
        favorites = PluginService.loadPluginState("hoshiWalFX", "favorites", []);
        recent = PluginService.loadPluginState("hoshiWalFX", "recent", []);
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

    // DMS normally omits dimensions when its display-fit filter is off.
    property var sizes: ({})
    property int sizeRequest: 0
    readonly property var entries: library.items
    onEntriesChanged: {
        sizes = ({});
        sizeRequest++;
        Qt.callLater(loadSizes);
    }
    onViewChanged: Qt.callLater(loadSizes)
    function loadSizes() {
        if (view !== "grid" || !entries.length || Object.keys(sizes).length)
            return;
        const ticket = ++sizeRequest;
        function store(items) {
            if (ticket !== sizeRequest)
                return;
            const result = {};
            for (const item of items) {
                for (const v of [item, ...(item.variants ?? [])])
                    result[v.path] = v.width && v.height ? v.width/v.height : 0;
            }
            sizes = result;
        }
        if (library.requestDimensions) {
            store(entries);
            return;
        }
        const extensions = Array.from(new Set(entries.map(e => e.path.split(".").pop().toLowerCase())));
        DMSService.sendRequest("wallpaper.list", {folders: library.requestFolders(), extensions, dimensions: true},
            response => { if (root && response.result) store(response.result.items ?? []); });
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
    function poster(path) { return urlFor(VideoWallpaperService.imageFor(path)); }
    function nextView() {
        const next = Picker.views[(Picker.views.indexOf(view) + 1) % Picker.views.length];
        SettingsData.setPluginSetting("hoshiWalFX", "pickerView", next);
        panel.forceActiveFocus();
    }
    function apply() {
        if (!selected || locked)
            return;
        SessionData.applyWallpaperPick(targetName, selected);
        dismiss();
    }
    function pick(i) {
        panel.forceActiveFocus();
        if (i === index) apply();
        else if (files[i]) choice = files[i];
    }
    function moveBy(step) {
        if (!files.length)
            return;
        const next = index + step;
        choice = files[gallery ? Math.max(0, Math.min(files.length - 1, next)) : ((next % files.length) + files.length) % files.length];
    }
    function vertical(step) {
        if (gallery && layout.item && !preview) layout.item.vertical(step);
        else moveBy(step);
    }

    Item {
        id: panel
        anchors.fill: parent
        focus: true
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: event => {
                if (event.button === Qt.RightButton) root.controls = !root.controls;
                else if (root.preview || root.controls) root.preview = root.controls = false;
                else root.dismiss();
            }
        }
        WheelHandler {
            enabled: !root.gallery || root.preview
            onWheel: event => {
                const delta = event.angleDelta.y || event.angleDelta.x;
                if (delta) root.moveBy(delta > 0 ? -1 : 1);
            }
        }
        Keys.onPressed: event => {
            event.accepted = true;
            switch (event.key) {
            case Qt.Key_Escape: root.dismiss(); break;
            case Qt.Key_Return: case Qt.Key_Enter: root.apply(); break;
            case Qt.Key_Tab: root.nextView(); break;
            case Qt.Key_Home: root.choice = root.files[0] ?? ""; break;
            case Qt.Key_End: root.choice = root.files[root.files.length - 1] ?? ""; break;
            case Qt.Key_Space: root.preview = !root.preview; break;
            case Qt.Key_F: root.controls = !root.controls; break;
            case Qt.Key_Slash: root.controls = true; search.forceActiveFocus(); search.selectAll(); break;
            case Qt.Key_Left: root.moveBy(-1); break;
            case Qt.Key_Right: root.moveBy(1); break;
            case Qt.Key_Up: root.vertical(-1); break;
            case Qt.Key_Down: root.vertical(1); break;
            default: event.accepted = false;
            }
        }
        Loader {
            id: layout
            anchors.centerIn: parent
            width: parent.width * 0.86
            height: parent.height * 0.70
            active: !root.preview && root.files.length > 0
            sourceComponent: root.gallery ? galleryView : ribbonView
            Component { id: galleryView; PickerGallery { picker: root } }
            Component { id: ribbonView; PickerRibbon { picker: root } }
        }
        Image {
            anchors.fill: parent
            visible: root.preview
            source: visible ? root.poster(root.selected) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            Loader {
                anchors.fill: parent
                source: root.preview && root.clipUrl ? "PickerVideo.qml" : ""
                onLoaded: item.clip = Qt.binding(() => root.clipUrl)
            }
        }
        TextInput {
            id: search
            visible: root.controls
            anchors.horizontalCenter: parent.horizontalCenter
            y: 48
            color: "white"
            onAccepted: root.apply()
            Keys.onEscapePressed: root.dismiss()
        }
    }
}
