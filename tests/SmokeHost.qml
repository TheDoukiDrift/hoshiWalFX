// Only loaded in the isolated test copy, never in the installed plugin.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Common
import qs.Services

WallFxDaemon {
    LazyLoader {
        id: options
        PanelWindow {
            anchors { left: true; right: true; top: true; bottom: true }
            WlrLayershell.layer: WlrLayer.Overlay
            color: Theme.surface
            property alias form: settingsForm
            WallFxSettings {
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
            SettingsData.setPluginSetting("hoshiWalFX", "transition", key);
        }
        function choose(key: string): string {
            for (const widget of options.item.form.content) {
                if (widget instanceof PickerStyles) {
                    widget.chosen(key);
                    options.active = false;
                    return SettingsData.getPluginSetting("hoshiWalFX", "pickerView", "");
                }
            }
            return "missing";
        }
    }
}
