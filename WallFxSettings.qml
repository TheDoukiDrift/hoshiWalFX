// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Widgets
import "." as WallFx
import "PickerState.js" as Picker

PluginSettings {
    id: root
    pluginId: "hoshiWalFX"
    readonly property var outline: WallFx.OutlineService
    readonly property string progressLabel: {
        switch (outline.progressStage) {
        case "runtime":
            return qsTr("Installing the local Python runtime…");
        case "model": {
            const mib = 1024 * 1024;
            return qsTr("Model: %1 / %2 MiB (%3 MiB left)")
                .arg((outline.progressDone / mib).toFixed(1))
                .arg((outline.progressTotal / mib).toFixed(1))
                .arg(Math.max(0, Math.ceil((outline.progressTotal - outline.progressDone) / mib)));
        }
        case "maps":
            return qsTr("Maps: %1 / %2 (%3 left)").arg(outline.progressDone).arg(outline.progressTotal)
                .arg(Math.max(0, outline.progressTotal - outline.progressDone));
        default:
            return "";
        }
    }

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
        text: qsTr("Overlay style")
        color: Theme.surfaceText
        font.bold: true
    }
    PickerStyles {
        width: parent ? parent.width : 0
        current: Picker.view(SettingsData.getPluginSetting("hoshiWalFX", "pickerView", "slant"))
        onChosen: key => root.saveValue("pickerView", key)
    }
    SliderSetting {
        settingKey: "pickerDim"
        label: qsTr("Background dimming")
        maximum: 80
        defaultValue: 14
        unit: "%"
    }
    SliderSetting {
        settingKey: "pickerScale"
        label: qsTr("Thumbnail scale")
        minimum: 70
        maximum: 130
        defaultValue: 100
        unit: "%"
    }
    SliderSetting {
        settingKey: "pickerSpeed"
        label: qsTr("Overlay animation speed")
        description: qsTr("Set to zero to disable motion.")
        maximum: 200
        defaultValue: 100
        unit: "%"
    }
    ToggleSetting {
        settingKey: "pickerAutoplay"
        label: qsTr("Play selected video silently")
        defaultValue: true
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

    StyledText {
        visible: root.progressLabel !== ""
        width: parent ? parent.width : implicitWidth
        text: root.progressLabel
        color: Theme.surfaceText
        wrapMode: Text.WordWrap
    }

    DLinearProgress {
        visible: root.progressLabel !== ""
        width: parent ? parent.width : 0
        indeterminate: root.outline.progressTotal <= 0
        value: root.outline.progressTotal > 0 ? root.outline.progressDone / root.outline.progressTotal : 0
        Accessible.name: root.progressLabel
    }
}
