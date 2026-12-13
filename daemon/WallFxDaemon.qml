// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Modules.Plugins
import qs.Services
import "../outline" as WallFx
import "../picker" as PickerComponents
import "../picker/PickerState.js" as Picker
import "../transitions/TransitionState.js" as Transition

PluginComponent {
    id: root
    readonly property string transitionMode: Transition.resolveMode(pluginData?.transition ?? "contagion", true).id
    readonly property bool transitionsEnabled: pluginData?.transitionsEnabled ?? true
    property bool initialized: false
    onTransitionModeChanged: WallFx.OutlineService.transitionMode = transitionMode
    onTransitionsEnabledChanged: if (initialized) {
        if (transitionsEnabled)
            WallFx.OutlineService.start();
        else
            WallFx.OutlineService.stop();
    }
    Component.onCompleted: {
        WallFx.OutlineService.transitionMode = transitionMode;
        initialized = true;
        if (transitionsEnabled)
            WallFx.OutlineService.start();
    }
    Component.onDestruction: WallFx.OutlineService.stop()

    function rememberPath(path) {
        if (!path?.startsWith("/"))
            return;
        const recent = PluginService.loadPluginState("hoshiWalFX", "recent", []);
        if (recent[0] !== path)
            PluginService.savePluginState("hoshiWalFX", "recent", Picker.remember(recent, path, 50));
    }

    IpcHandler {
        target: "hoshiWalFX"
        function toggle(): void {
            picker.active = !picker.active && !IdleService.isShellLocked;
        }
    }

    LazyLoader {
        id: picker
        PickerComponents.WallpaperPicker {
            onDismiss: picker.active = false
        }
    }

    function recordChange() {
        if (transitionsEnabled)
            Qt.callLater(WallFx.OutlineService.queueActiveWallpapers);
        root.rememberPath(SessionData.wallpaperPath || "");
        if (SessionData.perMonitorWallpaper)
            root.rememberPath(SessionData.getMonitorWallpaper(CompositorService.getFocusedScreenName()) || "");
    }

    Connections {
        target: SessionData
        function onWallpaperPathChanged() { root.recordChange(); }
        function onMonitorWallpapersChanged() { root.recordChange(); }
    }

    Variants {
        model: root.transitionsEnabled && CompositorService.isNiri ? SettingsData.getFilteredScreens("wallpaper") : []

        WallFxScreen {
            required property var modelData
            screen: modelData
            wallpaperPath: SessionData.getMonitorWallpaper(modelData.name) || ""
            videoSource: VideoWallpaperService.isVideo(wallpaperPath)
            videoPoster: videoSource ? VideoWallpaperService.imageFor(wallpaperPath) : ""
            videoPending: videoSource && VideoWallpaperService.framePending(wallpaperPath)
            cropEnabled: Theme.getFillMode(SessionData.getMonitorWallpaperFillMode(modelData.name)) === Image.PreserveAspectCrop
            effectsAllowed: !CompositorService.inOverview && !IdleService.isShellLocked
            duration: SessionData.wallpaperTransition === "none"
                ? 1250 : Math.max(1250, SessionData.wallpaperTransitionDuration + 100)
            accent: Theme.primary
            outlineInk: Theme.surfaceText
            transitionMode: root.transitionMode
            outlineMaps: WallFx.OutlineService.maps
        }
    }
}
