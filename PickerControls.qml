// SPDX-License-Identifier: GPL-3.0-only
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.DCommon.Widgets
import "PickerState.js" as Picker
import "TransitionState.js" as Transition

Item {
    id: hud
    required property var picker
    property alias search: input
    property string hint: ""
    readonly property bool compact: width < 720
    readonly property bool held: topHover.hovered || bottomHover.hovered || input.activeFocus || picker.dragging
    readonly property color accent: Theme.primary
    readonly property real unit: compact ? 30 : 38
    readonly property string styleName: Picker.names[Picker.views.indexOf(picker.view)]

    function show() {
        picker.controls = true;
        if (!held) hideTimer.restart();
    }
    function beginSearch(text) {
        show();
        input.forceActiveFocus();
        if (text) {
            input.text = text;
            input.cursorPosition = text.length;
        } else input.selectAll();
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
    component Capsule: Rectangle {
        color: "#e5181920"
        border.color: "#38ffffff"
        radius: height / 2
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: hud.picker.controls ? 1 : 0
        visible: opacity > 0
        enabled: hud.picker.controls
        Behavior on opacity { NumberAnimation { duration: Math.min(150, hud.picker.motion) } }
        MouseArea { anchors.fill: parent }
    }
    component Label: Text {
        font.pixelSize: 13
        textFormat: Text.PlainText
        color: "white"
        elide: Text.ElideMiddle
        verticalAlignment: Text.AlignVCenter
    }
    component Tool: Rectangle {
        id: button
        required property string icon
        required property string title
        property bool checked: false
        property bool primary: false
        property string caption: ""
        readonly property bool heldDown: mouse.pressed
        signal clicked()
        implicitHeight: hud.unit
        implicitWidth: caption ? content.implicitWidth + 26 : hud.unit
        radius: height/2
        color: primary ? hud.accent : checked ? Qt.alpha(hud.accent, .20) : mouse.containsMouse ? "#26ffffff" : "transparent"
        opacity: enabled ? 1 : 0.32
        scale: mouse.pressed ? 0.93 : 1
        Behavior on scale { NumberAnimation { duration: Math.min(110, hud.picker.motion) } }
        Accessible.role: Accessible.Button
        Accessible.name: title
        Accessible.onPressAction: clicked()
        Row {
            id: content
            anchors.centerIn: parent
            spacing: 6
            DIcon {
                id: glyph
                name: button.icon
                filled: button.checked
                size: hud.compact ? 18 : 21
                color: button.primary ? Theme.primaryText : button.checked ? hud.accent : "white"
            }
            Label {
                visible: !!button.caption
                anchors.verticalCenter: parent.verticalCenter
                text: button.caption
                color: glyph.color
                font.bold: button.primary
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: hud.hint = button.title
            onExited: hud.hint = ""
            onClicked: button.clicked()
        }
    }
    Capsule {
        width: Math.min(parent.width - 22, 810)
        height: hud.unit + 14
        y: Math.max(6, parent.height * .084 - height/2)
        HoverHandler { id: topHover }
        RowLayout {
            anchors.fill: parent
            anchors.margins: 7
            spacing: hud.compact ? 1 : 4
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: hud.unit
                radius: height / 2
                color: "#18000000"
                border.color: input.activeFocus ? hud.accent : "#30ffffff"
                DIcon { x: 10; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 18; color: "#d0ffffff" }
                Label {
                    x: 34
                    width: parent.width - 38
                    height: parent.height
                    visible: !input.text && !input.activeFocus
                    color: "#baffffff"
                    text: qsTr("Search wallpapers")
                }
                TextInput {
                    id: input
                    anchors.fill: parent
                    anchors.leftMargin: 34
                    anchors.rightMargin: 30
                    verticalAlignment: TextInput.AlignVCenter
                    color: "white"
                    font.pixelSize: 14
                    clip: true
                    selectByMouse: true
                    Accessible.name: qsTr("Search wallpapers")
                    onAccepted: hud.picker.apply()
                    Keys.onEscapePressed: hud.picker.dismiss()
                    Keys.onDownPressed: hud.picker.browse()
                    Keys.onTabPressed: hud.picker.browse()
                }
                Tool {
                    visible: !!input.text
                    anchors.right: parent.right
                    implicitWidth: 30
                    icon: "close"; title: qsTr("Clear search")
                    onClicked: { input.clear(); hud.picker.browse(); }
                }
            }
            Tool {
                icon: "favorite"; title: qsTr("Favorites")
                checked: hud.picker.collection === "favorites"
                onClicked: hud.picker.collection = checked ? "all" : "favorites"
            }
            Tool {
                icon: "history"; title: qsTr("Recently applied")
                checked: hud.picker.collection === "recent"
                onClicked: hud.picker.collection = checked ? "all" : "recent"
            }
            Tool {
                icon: "folder"; title: hud.picker.folder || qsTr("All folders")
                checked: !!hud.picker.folder
                onClicked: hud.picker.folder = hud.picker.folders[hud.picker.folders.indexOf(hud.picker.folder) + 1] ?? ""
            }
            Tool {
                icon: ["collections", "image", "movie"][hud.picker.kind]
                title: [qsTr("All media"), qsTr("Images"), qsTr("Videos")][hud.picker.kind]
                checked: hud.picker.kind !== 0
                onClicked: hud.picker.kind = (hud.picker.kind + 1) % 3
            }
            Tool {
                icon: "sort_by_alpha"; title: hud.picker.reverse ? "Z–A" : "A–Z"
                enabled: hud.picker.collection !== "recent"
                checked: hud.picker.reverse
                onClicked: hud.picker.reverse = !hud.picker.reverse
            }
            Tool {
                visible: SessionData.perMonitorWallpaper
                icon: "monitor"; title: hud.picker.targetName
                enabled: Quickshell.screens.length > 1
                onClicked: {
                    const screens = Quickshell.screens;
                    hud.picker.monitor = screens[(screens.indexOf(hud.picker.monitor) + 1) % screens.length];
                }
            }
            Tool {
                icon: "view_carousel"; caption: hud.compact ? "" : hud.styleName
                title: qsTr("Next layout · Tab")
                onClicked: hud.picker.nextView()
            }
        }
    }
    Capsule {
        width: Math.min(parent.width - 22, 790)
        height: hud.unit + 20
        y: Math.min(parent.height - height - 6, parent.height * .917 - height/2)
        HoverHandler { id: bottomHover }
        RowLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: hud.compact ? 1 : 5
            Tool {
                icon: "favorite"; title: qsTr("Toggle favorite · Ctrl+D")
                enabled: !!hud.picker.selected
                checked: hud.picker.favorites.includes(hud.picker.selected)
                onClicked: hud.picker.favorite()
            }
            Column {
                Layout.fillWidth: true
                Layout.leftMargin: 5
                spacing: 2
                Label {
                    width: parent.width
                    font.bold: true
                    text: hud.hint || hud.picker.nameOf(hud.picker.selected) || qsTr("No matches")
                }
                Label {
                    width: parent.width
                    font.pixelSize: 11
                    color: "#c5ffffff"
                    text: (hud.picker.index + 1) + " / " + hud.picker.files.length + "   ·   " +
                          (SessionData.perMonitorWallpaper ? hud.picker.targetName : qsTr("All screens")) +
                          (hud.picker.outlineReady ? qsTr("   ·   Outline ready") : qsTr("   ·   No outline map"))
                }
            }
            Tool { icon: "shuffle"; title: qsTr("Shuffle · Ctrl+R"); enabled: hud.picker.files.length > 1; onClicked: hud.picker.surprise() }
            Tool {
                icon: "animation"
                title: qsTr("Preview %1 · Ctrl+P").arg(Transition.resolveMode(hud.picker.effectMode, hud.picker.outlineReady).id)
                enabled: hud.picker.canAudition
                onClicked: hud.picker.previewEffect()
            }
            Tool {
                icon: "compare"; title: qsTr("Hold to compare · Alt")
                enabled: !!hud.picker.current
                onHeldDownChanged: hud.picker.mouseCompare = heldDown
            }
            Tool {
                icon: hud.picker.preview ? "fullscreen_exit" : "fullscreen"
                title: qsTr("Full preview · Space")
                enabled: !!hud.picker.selected
                onClicked: hud.picker.preview = !hud.picker.preview
            }
            Tool {
                icon: "check"; title: qsTr("Apply · Enter"); caption: hud.compact ? "" : qsTr("Apply")
                enabled: !!hud.picker.selected; primary: true
                onClicked: hud.picker.apply()
            }
        }
    }
    Rectangle {
        visible: !hud.picker.selected
        anchors.centerIn: parent
        width: Math.min(parent.width, empty.implicitWidth + 40)
        height: 46
        radius: 23
        color: "#ce14151a"
        Label {
            id: empty
            anchors.centerIn: parent
            text: !hud.picker.library.enabled ? qsTr("Configure wallpaper folders in DMS")
                : !hud.picker.library.loaded ? qsTr("Loading…") : qsTr("No matches · Ctrl+F for filters")
        }
    }
}
