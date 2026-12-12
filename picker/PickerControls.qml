// SPDX-License-Identifier: GPL-3.0-only
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.DCommon.Common
import qs.DCommon.Widgets
import "PickerState.js" as Picker
import "../transitions/TransitionState.js" as Transition

Item {
    id: hud
    required property var picker
    property string popover: ""
    property int menuIndex: -1
    readonly property bool filtersActive: picker.collection !== "all" || !!picker.folder || picker.kind !== 0 || picker.reverse
        || SessionData.perMonitorWallpaper && picker.monitor !== picker.screen
    readonly property bool held: barHover.hovered || popover !== "" || picker.typing || picker.dragging
    readonly property int duration: Style.reduceMotion ? 0 : Math.min(150, picker.motion)
    readonly property string styleName: Picker.names[Picker.views.indexOf(picker.view)]

    function show() {
        picker.controls = true;
        if (!held) hideTimer.restart();
    }
    function openFilters() {
        show();
        popover = popover === "filters" ? "" : "filters";
        menuIndex = -1;
    }
    function openLayouts() {
        show();
        popover = popover === "layouts" ? "" : "layouts";
        menuIndex = -1;
    }
    function closePopover() {
        if (!popover) return false;
        popover = "";
        menuIndex = -1;
        return true;
    }
    function moveMenu(step) {
        const rows = popover === "layouts" ? layoutRows : filterRows;
        if (!rows.count) return;
        let next = menuIndex < 0 ? (step > 0 ? 0 : rows.count - 1) : menuIndex;
        for (let i = 0; i < rows.count; i++) {
            if (menuIndex >= 0 || i > 0)
                next = (next + step + rows.count) % rows.count;
            if (rows.itemAt(next)?.visible) {
                menuIndex = next;
                return;
            }
        }
    }
    function activateMenu() {
        const rows = popover === "layouts" ? layoutRows : filterRows;
        if (menuIndex >= 0) rows.itemAt(menuIndex)?.activate();
    }
    onHeldChanged: {
        if (held) hideTimer.stop();
        else if (picker.controls) hideTimer.restart();
    }
    Timer {
        id: hideTimer
        interval: 2500
        onTriggered: if (!hud.held) hud.picker.controls = false
    }

    // DMS buttons own their ripple durations; use a static DMS widget when motion is disabled.
    component MotionIcon: Loader {
        id: wrapper
        property string iconName: ""
        property string tooltipText: ""
        property bool checkable: false
        property bool checked: false
        signal clicked()
        width: 40
        height: 40
        sourceComponent: hud.picker.motion > 0 ? animatedIcon : staticIcon
        Component {
            id: animatedIcon
            DIconButton {
                iconName: wrapper.iconName
                tooltipText: wrapper.tooltipText
                checkable: wrapper.checkable
                checked: wrapper.checked
                enabled: wrapper.enabled
                focusPolicy: Qt.TabFocus
                shapeDuration: hud.duration
                stateDuration: hud.duration
                onClicked: wrapper.clicked()
            }
        }
        Component {
            id: staticIcon
            StyledButton {
                id: button
                checkable: wrapper.checkable
                checked: wrapper.checked
                enabled: wrapper.enabled
                focusPolicy: Qt.TabFocus
                radius: Style.cornerRadiusFull
                color: checked ? Style.secondaryContainer : "transparent"
                Accessible.name: wrapper.tooltipText
                FocusRing { visible: button.visualFocus }
                StateLayer {
                    control: button
                    stateColor: Style.onSurfaceVariant
                    transitionDuration: 0
                    enableRipple: false
                    tooltipText: wrapper.tooltipText
                }
                DIcon {
                    anchors.centerIn: parent
                    name: wrapper.iconName
                    filled: button.checked
                    size: Style.iconSize
                    color: !button.enabled ? Style.onSurface_38
                        : button.checked ? Style.onSecondaryContainer : Style.onSurfaceVariant
                }
                onClicked: wrapper.clicked()
            }
        }
    }

    component MotionButton: Loader {
        id: wrapper
        property string text: ""
        property string iconName: ""
        property string tooltipText: ""
        property string variant: "filled"
        signal clicked()
        width: item?.implicitWidth ?? 0
        height: Style.buttonHeightXS
        sourceComponent: hud.picker.motion > 0 ? animatedButton : staticButton
        Component {
            id: animatedButton
            DButton {
                text: wrapper.text
                iconName: wrapper.iconName
                tooltipText: wrapper.tooltipText
                variant: wrapper.variant
                buttonHeight: Style.buttonHeightXS
                minimumWidth: 0
                horizontalPadding: wrapper.variant === "text" ? 6 : Style.spacingM
                enabled: wrapper.enabled
                focusPolicy: Qt.TabFocus
                enableRipple: false
                onClicked: wrapper.clicked()
            }
        }
        Component {
            id: staticButton
            StyledButton {
                id: button
                readonly property color ink: wrapper.variant === "text" ? Style.primary : Style.buttonText
                implicitWidth: content.implicitWidth + (wrapper.variant === "text" ? 12 : 2 * Style.spacingM)
                implicitHeight: Style.buttonHeightXS
                enabled: wrapper.enabled
                focusPolicy: Qt.TabFocus
                radius: Style.cornerRadiusFull
                color: wrapper.variant === "text" ? "transparent" : enabled ? Style.buttonBg : Style.onSurface_10
                Accessible.name: wrapper.tooltipText
                FocusRing { visible: button.visualFocus }
                StateLayer {
                    control: button
                    stateColor: button.ink
                    transitionDuration: 0
                    enableRipple: false
                    tooltipText: wrapper.tooltipText
                }
                Row {
                    id: content
                    anchors.centerIn: parent
                    spacing: wrapper.text ? Style.spacingXS : 0
                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: wrapper.iconName
                        size: Style.iconSizeMedium
                        color: button.enabled ? button.ink : Style.onSurface_38
                    }
                    StyledText {
                        visible: !!wrapper.text
                        anchors.verticalCenter: parent.verticalCenter
                        text: wrapper.text
                        color: button.enabled ? button.ink : Style.onSurface_38
                        font.pixelSize: Style.fontSizeMedium
                    }
                }
                onClicked: wrapper.clicked()
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        z: 1
        visible: !!hud.popover
        onClicked: hud.closePopover()
    }

    Item {
        id: bar
        z: 2
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - height - 12
        width: Math.max(0, Math.min(parent.width - 48, 780))
        height: 48
        opacity: hud.picker.controls ? 1 : 0
        visible: opacity > 0
        enabled: hud.picker.controls
        Behavior on opacity { DAnim { duration: hud.duration } }
        Behavior on width { DAnim { duration: hud.duration } }
        ElevationShadow {
            anchors.fill: parent
            level: Style.elevationLevel2
            targetColor: Style.floatingSurface
            targetRadius: Style.cornerRadiusFull
            borderColor: Style.outlineVariant
            borderWidth: Style.outlineWidth
        }
        HoverHandler { id: barHover }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 5
            anchors.rightMargin: 5
            spacing: 0
            MotionIcon {
                iconName: "favorite"
                tooltipText: qsTr("Toggle favorite · Ctrl+D")
                checkable: true
                checked: hud.picker.favorites.includes(hud.picker.selected)
                enabled: !!hud.picker.selected
                onClicked: { hud.picker.favorite(); hud.picker.browse(); }
            }
            Item {
                Layout.fillWidth: true
                Layout.minimumWidth: 20
                Layout.fillHeight: true
                Accessible.role: hud.picker.query ? Accessible.Button : Accessible.StaticText
                Accessible.name: hud.picker.query ? qsTr("Clear search: %1").arg(hud.picker.query) : hud.picker.nameOf(hud.picker.selected)
                Accessible.onPressAction: if (hud.picker.query) hud.picker.clearQuery()
                Column {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Row {
                        width: parent.width
                        spacing: 4
                        DIcon {
                            visible: !!hud.picker.query
                            anchors.verticalCenter: parent.verticalCenter
                            name: "search"
                            size: 15
                            color: hud.picker.files.length ? Style.primary : Style.error
                        }
                        StyledText {
                            width: Math.max(0, parent.width - (hud.picker.query ? 23 + countLabel.implicitWidth : 0))
                            fontToken: "ui"
                            font.pixelSize: 13
                            font.bold: true
                            elide: Text.ElideMiddle
                            wrapMode: Text.NoWrap
                            color: hud.picker.query ? (hud.picker.files.length ? Style.primary : Style.error) : Style.surfaceText
                            text: hud.picker.query ? hud.picker.query + (hud.picker.files.length ? "" : qsTr(" · no matches"))
                                : hud.picker.nameOf(hud.picker.selected) || qsTr("No matches")
                        }
                        StyledText {
                            id: countLabel
                            visible: !!hud.picker.query
                            anchors.verticalCenter: parent.verticalCenter
                            text: hud.picker.files.length + "/" + hud.picker.availableFiles.length
                            fontToken: "mono"
                            font.pixelSize: 10
                            color: Style.surfaceVariantText
                        }
                    }
                    StyledText {
                        width: parent.width
                        visible: hud.width >= 700 && !hud.picker.query
                        fontToken: "mono"
                        font.pixelSize: 10
                        color: Style.surfaceVariantText
                        elide: Text.ElideRight
                        wrapMode: Text.NoWrap
                        text: (hud.picker.query ? hud.picker.files.length + "/" + hud.picker.availableFiles.length
                            : (hud.picker.index + 1) + "/" + hud.picker.files.length) + " · "
                            + (SessionData.perMonitorWallpaper ? hud.picker.targetName : qsTr("All screens"))
                            + (hud.picker.outlineReady ? qsTr(" · Outline ready") : qsTr(" · No outline map"))
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !!hud.picker.query
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { hud.picker.clearQuery(); hud.picker.browse(); }
                }
            }
            MotionIcon {
                id: filterButton
                visible: hud.filtersActive || barHover.hovered
                iconName: "filter_list"
                tooltipText: qsTr("Filters · Ctrl+F")
                onClicked: { hud.openFilters(); hud.picker.browse(); }
                Rectangle {
                    visible: hud.filtersActive
                    width: 6; height: 6; radius: 3
                    anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 5
                    color: Style.primary
                }
            }
            MotionButton {
                id: layoutButton
                text: hud.styleName
                iconName: "view_carousel"
                tooltipText: qsTr("Layout: %1 · Tab").arg(hud.styleName)
                variant: "text"
                onClicked: { hud.openLayouts(); hud.picker.browse(); }
            }
            MotionIcon {
                iconName: "shuffle"
                tooltipText: qsTr("Shuffle · Ctrl+R")
                enabled: hud.picker.files.length > 1
                onClicked: { hud.picker.surprise(); hud.picker.browse(); }
            }
            MotionIcon {
                iconName: "animation"
                tooltipText: qsTr("Preview %1 · Ctrl+P").arg(Transition.resolveMode(hud.picker.effectMode, hud.picker.outlineReady).id)
                enabled: hud.picker.canAudition
                onClicked: hud.picker.previewEffect()
            }
            MotionIcon {
                iconName: hud.picker.preview ? "fullscreen_exit" : "fullscreen"
                tooltipText: qsTr("Full preview · Space")
                enabled: !!hud.picker.selected
                onClicked: { hud.picker.preview = !hud.picker.preview; hud.picker.browse(); }
            }
            MotionButton {
                text: hud.width < 560 ? "" : qsTr("Apply")
                iconName: "check"
                tooltipText: qsTr("Apply · Enter")
                enabled: !!hud.picker.selected
                onClicked: hud.picker.apply()
            }
        }
    }

    Rectangle {
        id: popup
        z: 3
        visible: !!hud.popover
        width: Math.min(280, Math.max(0, hud.width - 24))
        height: popupContent.implicitHeight + 16
        x: Math.max(12, Math.min(hud.width - width - 12, bar.x + bar.width - width))
        y: bar.y - height - 8
        radius: Style.cornerRadiusM
        color: Style.floatingSurface
        border.width: Style.outlineWidth
        border.color: Style.outlineVariant
        MouseArea { anchors.fill: parent }
        Column {
            id: popupContent
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 8
            spacing: 2
            Repeater {
                id: layoutRows
                model: hud.popover === "layouts" ? Picker.views : []
                delegate: Rectangle {
                    id: layoutRow
                    required property string modelData
                    required property int index
                    width: popupContent.width
                    height: 36 + (index === Picker.mainViews.length ? 9 : 0)
                    color: "transparent"
                    function activate() { hud.picker.chooseView(modelData); hud.closePopover(); }
                    Rectangle {
                        visible: layoutRow.index === Picker.mainViews.length
                        x: 8; width: parent.width - 16; height: Style.outlineWidth
                        color: Style.outlineVariant
                    }
                    Rectangle {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                        height: 36
                        radius: Style.cornerRadiusS
                        color: hud.picker.view === layoutRow.modelData ? Style.selectedContainer
                            : layoutMouse.containsMouse ? Style.surfaceHover : "transparent"
                        FocusRing { visible: hud.menuIndex === layoutRow.index && hud.popover === "layouts" }
                    }
                    StyledText {
                        anchors.left: parent.left; anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: Picker.names[layoutRow.index]
                        color: hud.picker.view === layoutRow.modelData ? Style.primary : Style.surfaceText
                        font.pixelSize: 13
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: Picker.names[index]
                    Accessible.onPressAction: activate()
                    MouseArea {
                        id: layoutMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: layoutRow.activate()
                    }
                }
            }
            Repeater {
                id: filterRows
                model: hud.popover === "filters" ? ["favorites", "recent", "folder", "media", "sort", "monitor"] : []
                delegate: Rectangle {
                    id: filterRow
                    required property string modelData
                    required property int index
                    readonly property bool active: modelData === "favorites" ? hud.picker.collection === "favorites"
                        : modelData === "recent" ? hud.picker.collection === "recent"
                        : modelData === "folder" ? !!hud.picker.folder
                        : modelData === "media" ? hud.picker.kind !== 0
                        : modelData === "sort" ? hud.picker.reverse
                        : SessionData.perMonitorWallpaper && hud.picker.monitor !== hud.picker.screen
                    readonly property string label: modelData === "favorites" ? qsTr("Favorites")
                        : modelData === "recent" ? qsTr("Recent")
                        : modelData === "folder" ? qsTr("Folder: %1").arg(hud.picker.folder ? hud.picker.nameOf(hud.picker.folder) : qsTr("All"))
                        : modelData === "media" ? [qsTr("All media"), qsTr("Images"), qsTr("Videos")][hud.picker.kind]
                        : modelData === "sort" ? (hud.picker.reverse ? "Z–A" : "A–Z")
                        : qsTr("Monitor: %1").arg(hud.picker.targetName)
                    visible: modelData !== "monitor" || SessionData.perMonitorWallpaper
                    width: popupContent.width
                    height: visible ? 36 : 0
                    radius: Style.cornerRadiusS
                    color: filterMouse.containsMouse ? Style.surfaceHover : "transparent"
                    FocusRing { visible: hud.menuIndex === filterRow.index && hud.popover === "filters" }
                    function activate() {
                        if (modelData === "favorites" || modelData === "recent")
                            hud.picker.collection = active ? "all" : modelData;
                        else if (modelData === "folder")
                            hud.picker.folder = hud.picker.folders[hud.picker.folders.indexOf(hud.picker.folder) + 1] ?? "";
                        else if (modelData === "media")
                            hud.picker.kind = (hud.picker.kind + 1) % 3;
                        else if (modelData === "sort" && hud.picker.collection !== "recent")
                            hud.picker.reverse = !hud.picker.reverse;
                        else if (modelData === "monitor" && Quickshell.screens.length > 1) {
                            const screens = Quickshell.screens;
                            hud.picker.monitor = screens[(screens.indexOf(hud.picker.monitor) + 1) % screens.length];
                        }
                    }
                    StyledText {
                        anchors.fill: parent
                        anchors.leftMargin: 12; anchors.rightMargin: 12
                        text: filterRow.label
                        font.pixelSize: 13
                        color: filterRow.active ? Style.primary : Style.surfaceText
                        wrapMode: Text.NoWrap
                        elide: Text.ElideMiddle
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: label
                    Accessible.onPressAction: activate()
                    MouseArea {
                        id: filterMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: filterRow.activate()
                    }
                }
            }
        }
    }
    Rectangle {
        visible: !hud.picker.selected && !hud.picker.query
        anchors.centerIn: parent
        width: Math.min(hud.width - 24, emptyLabel.implicitWidth + 32)
        height: 40
        radius: Style.cornerRadiusM
        color: Style.floatingSurface
        border.width: Style.outlineWidth
        border.color: Style.outlineVariant
        StyledText {
            id: emptyLabel
            anchors.fill: parent
            anchors.margins: 8
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            text: !hud.picker.library.enabled ? qsTr("Configure wallpaper folders in DMS")
                : !hud.picker.library.loaded ? qsTr("Loading…") : qsTr("No matches · Ctrl+F for filters")
            color: Style.surfaceText
        }
    }
}
