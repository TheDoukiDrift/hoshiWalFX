// SPDX-License-Identifier: GPL-3.0-only
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import "TransitionState.js" as Transition

Singleton {
    id: root

    readonly property string cache: Paths.strip(Paths.cache) + "/hoshiWalFX/outline"
    readonly property string launcher: Paths.strip(Qt.resolvedUrl("tools/outline-runtime.sh"))
    readonly property bool busy: installer.running || worker.running
    property bool active: false
    property bool missing: false
    property string transitionMode: "contagion"
    property var maps: ({})
    property var known: ({})
    property var queued: ({})
    property var batch: []
    property int libraryTicket: 0
    property bool announcedMissing: false
    property string setupError: ""
    property string progressStage: ""
    property real progressDone: 0
    property real progressTotal: 0

    function localPath(path) {
        return path.startsWith("file:///") ? Paths.strip(path) : path;
    }

    function queueWallpaper(path, retryKnown = false) {
        if (!active || typeof path !== "string")
            return;
        const local = localPath(path);
        const key = Transition.imageUrl(local, true);
        if (!key || (!retryKnown && (known[key] || batch.includes(local))))
            return;
        queued[local] = true;
        Qt.callLater(drain);
    }

    function queueMedia(path, retryKnown = false) {
        if (typeof path !== "string")
            return;
        // Never ask DMS to extract posters for the entire library.
        const poster = VideoWallpaperService.isVideo(path) ? VideoWallpaperService.posters[path] : path;
        queueWallpaper(poster, retryKnown);
    }

    function refreshLibrary() {
        if (!active || missing)
            return;
        const wanted = WallpaperLibraryService.connected ? WallpaperLibraryService.requestFolders() : [];
        if (!wanted.length) {
            queueActiveWallpapers();
            return;
        }
        const ticket = ++libraryTicket;
        WallpaperLibraryService.list(wanted, result => {
            if (!active || ticket !== libraryTicket)
                return;
            // Validate the fingerprint again when the configured library changes.
            maps = ({});
            known = ({});
            for (const entry of result?.items ?? []) {
                queueMedia(entry.path, true);
                for (const variant of entry.variants ?? [])
                    queueMedia(variant.path, true);
            }
            queueActiveWallpapers();
        });
    }

    function queueActiveWallpapers() {
        queueMedia(SessionData.wallpaperPath || "");
        for (const screen of Quickshell.screens)
            queueMedia(SessionData.getMonitorWallpaper(screen.name) || "");
    }

    function start() {
        active = true;
        missing = false;
        announcedMissing = false;
        refreshLibrary();
    }

    function stop() {
        active = false;
        libraryTicket++;
        worker.running = false;
        batch = [];
        queued = ({});
        maps = ({});
        known = ({});
        if (!installer.running)
            progressStage = "";
    }

    function drain() {
        if (!active || busy || missing)
            return;
        const paths = Object.keys(queued);
        if (!paths.length)
            return;
        queued = ({});
        batch = paths;
        worker.running = true;
    }

    function setup() {
        if (busy)
            return;
        setupError = "";
        progressStage = "runtime";
        progressDone = 0;
        progressTotal = 0;
        ToastService.showInfo(qsTr("HoshiWalFX: preparing Outline"), qsTr("Installing the local runtime and downloading the 214 MiB model."));
        installer.running = true;
    }

    function warnMissing() {
        const mode = Transition.resolveMode(transitionMode, true);
        if (!active || !missing || (mode.maps !== "subject" && mode.maps !== "phase") || announcedMissing)
            return;
        announcedMissing = true;
        ToastService.showWarning(qsTr("HoshiWalFX: Outline is not installed"),
                                 qsTr("Open the plugin settings and choose Set up Outline. A map-free transition will be used for now."));
    }

    onTransitionModeChanged: warnMissing()

    Connections {
        target: WallpaperLibraryService
        enabled: root.active
        function onConnectedChanged() { root.refreshLibrary(); }
        function onFoldersChanged() { root.refreshLibrary(); }
    }

    Connections {
        target: VideoWallpaperService
        enabled: root.active
        function onPostersChanged() { root.queueActiveWallpapers(); }
    }

    Process {
        id: installer
        command: ["sh", root.launcher, "setup", root.cache]
        stdout: SplitParser {
            onRead: text => {
                try {
                    const result = JSON.parse(text);
                    if (result.event === "download" && result.total > 0) {
                        root.progressStage = "model";
                        root.progressDone = result.completed;
                        root.progressTotal = result.total;
                    }
                } catch (_) {
                    // Nix can emit informational text before the downloader starts.
                }
            }
        }
        stderr: StdioCollector { id: setupStderr }
        onExited: exitCode => {
            root.progressStage = "";
            if (exitCode !== 0) {
                root.setupError = setupStderr.text.trim().slice(-1800);
                ToastService.showWarning(qsTr("HoshiWalFX: could not set up Outline"), root.setupError);
                return;
            }
            root.missing = false;
            root.announcedMissing = false;
            ToastService.showInfo(qsTr("HoshiWalFX: Outline model is ready"));
            root.refreshLibrary();
            Qt.callLater(root.drain);
        }
    }

    Process {
        id: worker
        command: ["sh", root.launcher, "warm", root.cache]
        stdinEnabled: true
        onStarted: write(JSON.stringify(root.batch) + "\n")
        stdout: SplitParser {
            onRead: text => {
                if (!root.active)
                    return;
                let result;
                try {
                    result = JSON.parse(text);
                } catch (error) {
                    console.warn("HoshiWalFX: invalid Outline worker response:", error);
                    return;
                }
                if (result.event === "start") {
                    root.progressStage = "maps";
                    root.progressDone = 0;
                    root.progressTotal = result.count;
                    ToastService.showInfo(qsTr("HoshiWalFX: generating wallpaper maps"),
                                          qsTr("%1 wallpapers to process. Contagion is used until the maps are ready.").arg(result.count));
                } else if (result.event === "progress") {
                    root.progressDone = result.completed;
                } else if (result.event === "map") {
                    const key = Transition.imageUrl(result.path, true);
                    if (!key || !root.batch.includes(result.path))
                        return;
                    if (result.status === "ready") {
                        const field = Transition.imageUrl(result.field, true);
                        const line = Transition.imageUrl(result.line, true);
                        if (field && line)
                            root.maps = Object.assign({}, root.maps, {[key]: {field, line, version: result.version ?? 1}});
                    } else if (result.version === 2) {
                        const updated = Object.assign({}, root.maps);
                        delete updated[key];
                        root.maps = updated;
                    }
                    root.known[key] = true;
                } else if (result.event === "done") {
                    const message = qsTr("HoshiWalFX: finished preparing wallpaper maps");
                    if (result.failed)
                        ToastService.showWarning(message, qsTr("%1 images could not be processed.").arg(result.failed));
                    else
                        ToastService.showInfo(message);
                }
            }
        }
        stderr: StdioCollector { id: workerStderr }
        onExited: exitCode => {
            if (!root.active)
                return;
            root.progressStage = "";
            if (exitCode === 3) {
                for (const path of root.batch)
                    root.queued[path] = true;
                root.missing = true;
                root.warnMissing();
            } else if (exitCode !== 0) {
                ToastService.showWarning(qsTr("HoshiWalFX: could not generate Outline maps"),
                                         workerStderr.text.trim().slice(-1800));
            }
            root.batch = [];
            Qt.callLater(root.drain);
        }
    }
}
