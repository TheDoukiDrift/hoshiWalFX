// SPDX-License-Identifier: GPL-3.0-only
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services
import "PickerState.js" as Picker
import "../transitions" as Transitions
import "../transitions/TransitionState.js" as Transition
import "../outline" as WallFx

PanelWindow {
    id: root
    signal dismiss()
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hoshiwalfx-picker"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: Qt.rgba(0, 0, 0, setting("pickerDim", 62)/100)

    function setting(key, fallback) { return SettingsData.getPluginSetting("hoshiWalFX", key, fallback); }
    readonly property string view: Picker.view(setting("pickerView", "deck"))
    readonly property bool gallery: view === "grid"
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
    property bool audition: false
    readonly property bool transitionsEnabled: setting("transitionsEnabled", true)
    onTransitionsEnabledChanged: if (!transitionsEnabled) audition = false
    readonly property string effectMode: setting("transition", "contagion")
    readonly property string sourceFrame: Transition.imageUrl(VideoWallpaperService.imageFor(current), true)
    readonly property string targetFrame: Transition.imageUrl(VideoWallpaperService.imageFor(selected), true)
    readonly property bool outlineReady: !!Transition.outlinePair("outline", WallFx.OutlineService.maps, targetFrame)
    readonly property bool canAudition: transitionsEnabled && sourceFrame !== "" && targetFrame !== "" && sourceFrame !== targetFrame
        && Theme.getFillMode(SessionData.getMonitorWallpaperFillMode(targetName)) === Image.PreserveAspectCrop
    onSelectedChanged: {
        audition = false;
        WallFx.OutlineService.prepare(selected);
    }
    onCurrentChanged: audition = false
    onTargetNameChanged: audition = false
    onComparingChanged: if (comparing) audition = false
    onPreviewChanged: audition = false
    property bool keyCompare: false
    property bool mouseCompare: false
    readonly property bool comparing: (keyCompare || mouseCompare) && !!current
    readonly property bool dragging: swipe.active || layout.item?.dragging === true
    property string query: ""
    property double lastKeyAt: 0
    property bool searching: false
    readonly property bool typing: searchIdle.running
    property string folder: ""
    property int kind: 0
    property bool reverse: false
    property var monitor
    readonly property string targetName: monitor?.name ?? ""
    readonly property real aspect: monitor ? monitor.width / monitor.height : 16/9
    readonly property string current: SessionData.getMonitorWallpaper(targetName) || ""
    property string choice: ""
    readonly property var availableFiles: {
        const visible = library.itemsIn(library.items, folder ? [folder] : folders);
        const paths = library.fitting(visible, targetName).map(item => library.variantFor(item, targetName))
            .filter(path => path && (!kind || VideoWallpaperService.isVideo(path) === (kind === 2)));
        if (collection === "recent") {
            const available = new Set(paths);
            return recent.filter(p => available.has(p));
        }
        const results = collection === "favorites" ? paths.filter(p => favorites.includes(p)) : paths;
        results.sort((a, b) => nameOf(a).localeCompare(nameOf(b)));
        return reverse ? results.reverse() : results;
    }
    readonly property var files: Picker.matchNames(availableFiles.map(nameOf), query).map(i => availableFiles[i])
    onFilesChanged: cycle = []
    readonly property int index: files.length ? Math.max(0, files.indexOf(choice)) : -1
    readonly property string selected: files[index] ?? ""
    readonly property string clipUrl: videoGate.activeClip
    PickerVideoGate {
        id: videoGate
        clip: root.setting("pickerAutoplay", true) && VideoWallpaperService.isVideo(root.selected)
            ? root.urlFor(root.selected) : ""
        fullscreen: root.preview
    }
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
        hud.show();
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
    function setQuery(value, resetChoice) {
        query = value;
        const matches = Picker.matchNames(availableFiles.map(nameOf), query).map(i => availableFiles[i]);
        if (resetChoice || !matches.includes(choice))
            choice = matches[0] ?? "";
        hud.show();
    }
    function typeCharacter(character) {
        const now = Date.now();
        const elapsed = now - lastKeyAt;
        const next = Picker.nextQuery(query, character, elapsed, availableFiles.map(nameOf));
        const restart = !query || elapsed >= 1200 || next === character && next !== query + character;
        searching = true;
        lastKeyAt = now;
        searchIdle.restart();
        setQuery(next, restart);
    }
    function clearQuery() {
        searching = false;
        lastKeyAt = 0;
        searchIdle.stop();
        setQuery("", false);
    }
    Timer { id: searchIdle; interval: 1200 }
    function nextView() {
        const next = Picker.nextView(view);
        SettingsData.setPluginSetting("hoshiWalFX", "pickerView", next);
        panel.forceActiveFocus();
    }
    function chooseView(next) {
        SettingsData.setPluginSetting("hoshiWalFX", "pickerView", next);
        panel.forceActiveFocus();
    }
    function browse() { panel.forceActiveFocus(); }
    function previewEffect() {
        browse();
        if (audition) {
            audition = false;
        } else if (canAudition) {
            controls = false;
            audition = true;
        } else hud.show();
    }
    function toggleControls() {
        browse();
        if (controls) controls = false;
        else hud.show();
    }
    function apply() {
        if (!selected || locked)
            return;
        SessionData.applyWallpaperPick(targetName, selected);
        dismiss();
    }
    function pick(i) {
        if (dragging || swipe.consume)
            return;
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
                if (swipe.consume) return;
                if (hud.closePopover()) return;
                if (root.audition) root.audition = false;
                else if (event.button === Qt.RightButton) root.toggleControls();
                else if (root.preview || root.controls) { root.browse(); root.preview = root.controls = false; }
                else root.dismiss();
            }
        }
        WheelHandler {
            enabled: !root.gallery || root.preview
            property real pending: 0
            onWheel: event => {
                const delta = event.angleDelta.y || event.angleDelta.x;
                pending = Math.sign(delta) === Math.sign(pending) ? pending + delta : delta;
                if (Math.abs(pending) >= 100) {
                    root.moveBy(-Math.sign(pending));
                    pending = 0;
                }
            }
        }
        DragHandler {
            id: swipe
            enabled: root.preview
            target: null
            yAxis.enabled: false
            property int steps: 0
            property bool consume: false
            onActiveChanged: {
                if (active) {
                    consume = true;
                    steps = 0;
                } else Qt.callLater(() => { if (swipe) swipe.consume = false; });
            }
            onActiveTranslationChanged: {
                if (!active) return;
                const next = Math.trunc(-activeTranslation.x / Math.max(50, panel.width * .075));
                if (next !== steps) {
                    root.moveBy(next - steps);
                    steps = next;
                }
            }
        }
        HoverHandler {
            onPointChanged: {
                if (point.position.y > panel.height * 0.965 && !root.preview)
                    hud.show();
            }
        }
        Keys.onPressed: event => {
            event.accepted = true;
            if (event.modifiers & Qt.ControlModifier) {
                if (event.key === Qt.Key_U) root.clearQuery();
                else if (event.key === Qt.Key_F) hud.openFilters();
                else if (event.key === Qt.Key_D) { root.favorite(); hud.show(); }
                else if (event.key === Qt.Key_R) root.surprise();
                else if (event.key === Qt.Key_P) root.previewEffect();
                else event.accepted = false;
                return;
            }
            if (hud.popover) {
                if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                    hud.moveMenu(event.key === Qt.Key_Up ? -1 : 1);
                    return;
                }
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    hud.activateMenu();
                    return;
                }
            }
            switch (event.key) {
            case Qt.Key_Escape: root.dismiss(); break;
            case Qt.Key_Return: case Qt.Key_Enter: root.apply(); break;
            case Qt.Key_Tab: root.nextView(); break;
            case Qt.Key_Home: root.choice = root.files[0] ?? ""; break;
            case Qt.Key_End: root.choice = root.files[root.files.length - 1] ?? ""; break;
            case Qt.Key_Space:
                if (root.searching || root.query) root.typeCharacter(" ");
                else root.preview = !root.preview;
                break;
            case Qt.Key_Backspace:
                root.setQuery(root.query.slice(0, -1), false);
                break;
            case Qt.Key_Slash:
                root.clearQuery();
                root.searching = true;
                break;
            case Qt.Key_Alt: root.keyCompare = true; break;
            case Qt.Key_Left: root.moveBy(-1); break;
            case Qt.Key_Right: root.moveBy(1); break;
            case Qt.Key_Up: root.vertical(-1); break;
            case Qt.Key_Down: root.vertical(1); break;
            default:
                if (event.text && event.text.charCodeAt(0) >= 32 && !(event.modifiers & (Qt.MetaModifier | Qt.AltModifier))) {
                    root.typeCharacter(event.text);
                } else event.accepted = false;
            }
        }
        Keys.onReleased: event => {
            if (event.key === Qt.Key_Alt && !event.isAutoRepeat)
                root.keyCompare = false;
        }
        Loader {
            id: layout
            anchors.centerIn: parent
            width: parent.width * 0.86
            height: parent.height * 0.70
            active: !root.preview && !root.comparing && !root.audition && root.files.length > 0
            sourceComponent: root.gallery ? galleryView : ribbonView
            Component { id: galleryView; PickerGallery { picker: root } }
            Component { id: ribbonView; PickerRibbon { picker: root } }
        }
        Image {
            anchors.fill: parent
            visible: !root.audition && (root.preview || root.comparing)
            source: visible ? root.poster(root.comparing ? root.current : root.selected) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            Loader {
                anchors.fill: parent
                source: root.preview && !root.audition && !root.comparing && root.clipUrl ? "PickerVideo.qml" : ""
                onLoaded: item.clip = Qt.binding(() => root.clipUrl)
            }
        }
        Loader {
            anchors.fill: parent
            active: root.audition
            sourceComponent: Transitions.TransitionRenderer {
                display: root.screen
                wallpaperUrl: root.sourceFrame
                effectsAllowed: true
                duration: SessionData.wallpaperTransition === "none"
                    ? 1250 : Math.max(1250, SessionData.wallpaperTransitionDuration + 100)
                accent: Theme.primary
                outlineInk: Theme.surfaceText
                transitionMode: root.effectMode
                outlineMaps: WallFx.OutlineService.maps
                onBootstrapped: {
                    bootstrapLimit.stop();
                    wallpaperUrl = root.targetFrame;
                }
                onSettled: root.audition = false
                Timer {
                    id: bootstrapLimit
                    running: true
                    interval: 1800
                    onTriggered: root.audition = false
                }
            }
        }
        PickerControls {
            id: hud
            anchors.fill: parent
            picker: root
        }
    }
}
