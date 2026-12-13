// Only loaded in the isolated test copy, never in the installed plugin.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Common
import qs.Services
import "daemon" as Daemon
import "outline" as WallFx
import "picker" as PickerComponents

Daemon.WallFxDaemon {
    id: host
    LazyLoader {
        id: options
        PanelWindow {
            anchors { left: true; right: true; top: true; bottom: true }
            WlrLayershell.layer: WlrLayer.Overlay
            color: Theme.surface
            property alias form: settingsForm
            Daemon.WallFxSettings {
                id: settingsForm
                pluginService: PluginService
                width: Math.min(780, parent.width - 32)
                anchors.horizontalCenter: parent.horizontalCenter
                y: 30
            }
        }
    }
    IpcHandler {
        target: "wallfxTest"
        function settings(): void { options.active = true; }
        function transition(key: string): void {
            PluginService.savePluginData("hoshiWalFX", "transition", key);
        }
        function transitionsEnabled(value: string): void {
            PluginService.savePluginData("hoshiWalFX", "transitionsEnabled", value === "true");
        }
        function transitionStatus(): string {
            return JSON.stringify({mode: host.transitionMode, active: WallFx.OutlineService.active, maps: Object.keys(WallFx.OutlineService.maps)});
        }
        function choose(key: string): string {
            for (const widget of options.item.form.content) {
                if (widget instanceof PickerComponents.PickerStyles && widget.modes.includes(key)) {
                    widget.chosen(key);
                    options.active = false;
                    return SettingsData.getPluginSetting("hoshiWalFX", "pickerView", "");
                }
            }
            return "missing";
        }
    }
}
