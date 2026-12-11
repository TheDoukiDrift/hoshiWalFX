// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Widgets
import "." as WallFx

PluginSettings {
    pluginId: "hoshiWalFX"

    SelectionSetting {
        settingKey: "transition"
        label: qsTr("Transition")
        description: qsTr("Outline falls back to Contagion when a wallpaper has no prepared silhouette.")
        options: [
            {label: qsTr("Contagion"), value: "contagion"},
            {label: qsTr("Outline"), value: "outline"}
        ]
        defaultValue: "contagion"
    }

    StyledText {
        width: parent ? parent.width : implicitWidth
        text: qsTr("Outline uses a local 214 MiB model. Setup also downloads its Python dependencies. Your wallpapers stay on this device.")
        wrapMode: Text.WordWrap
        color: Theme.surfaceVariantText
        font.pixelSize: Theme.fontSizeSmall
    }

    DButton {
        text: WallFx.OutlineService.busy ? qsTr("Working…") : qsTr("Set up Outline")
        enabled: !WallFx.OutlineService.busy
        onClicked: WallFx.OutlineService.setup()
    }
}
