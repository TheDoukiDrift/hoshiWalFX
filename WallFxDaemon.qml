// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import Quickshell
import qs.Common
import qs.Modules.Plugins
import qs.Services

PluginComponent {
    Variants {
        model: CompositorService.isNiri ? SettingsData.getFilteredScreens("wallpaper") : []

        WallFxScreen {
            required property var modelData
            screen: modelData
            wallpaperPath: SessionData.getMonitorWallpaper(modelData.name) || ""
            cropEnabled: Theme.getFillMode(SessionData.getMonitorWallpaperFillMode(modelData.name)) === Image.PreserveAspectCrop
            effectsAllowed: !CompositorService.inOverview && !IdleService.isShellLocked
            duration: SessionData.wallpaperTransition === "none"
                ? 1250 : Math.max(1250, SessionData.wallpaperTransitionDuration + 100)
            accent: Theme.primary
        }
    }
}
