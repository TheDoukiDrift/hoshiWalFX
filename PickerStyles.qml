// SPDX-License-Identifier: GPL-3.0-only
pragma ComponentBehavior: Bound
import QtQuick
import qs.Common
import "PickerState.js" as Picker

Grid {
    id: styles
    required property string current
    signal chosen(string key)
    columns: Math.max(1, Math.min(7, Math.floor(width / 104)))
    spacing: 6
    Repeater {
        model: Picker.views
        Rectangle {
            id: option
            required property string modelData
            required property int index
            readonly property bool checked: styles.current === modelData
            width: Math.floor((styles.width - (styles.columns - 1) * styles.spacing) / styles.columns)
            height: 82
            radius: 12
            color: checked ? Qt.tint(Theme.surface, Qt.alpha(Theme.primary, 0.18)) : Theme.surfaceContainer
            border.color: activeFocus || checked || mouse.containsMouse ? Theme.primary : "transparent"
            border.width: activeFocus ? 2 : 1
            activeFocusOnTab: true
            Accessible.role: Accessible.RadioButton
            Accessible.name: label.text
            Accessible.checked: checked
            Accessible.onPressAction: styles.chosen(modelData)
            Keys.onReturnPressed: styles.chosen(modelData)
            Keys.onSpacePressed: styles.chosen(modelData)
            Canvas {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 8
                width: 88
                height: 46
                property color ink: option.checked ? Theme.primary : Theme.surfaceText
                onInkChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d");
                    c.reset();
                    function shape(points, alpha) {
                        c.beginPath();
                        for (let i = 0; i < points.length; i += 2)
                            c.lineTo(points[i], points[i+1]);
                        c.closePath();
                        c.fillStyle = Qt.alpha(ink, alpha);
                        c.fill();
                    }
                    function box(x,y,w,h,a) { shape([x,y,x+w,y,x+w,y+h,x,y+h],a); }
                    const mode = option.modelData;
                    if (mode === "grid") {
                        box(6,5,21,17,.4); box(29,5,34,17,1); box(65,5,17,17,.5);
                        box(6,24,44,17,.7); box(52,24,30,17,.35);
                    } else if (mode === "hex") {
                        for (let i = -2; i <= 2; i++) {
                            const x = 44 + i*16, y = 16 + Math.abs(i%2)*14;
                            shape([x-9,y,x-5,y-8,x+5,y-8,x+9,y,x+5,y+8,x-5,y+8], i ? .45 : 1);
                        }
                    } else if (mode === "vinyl") {
                        for (const i of [-1,1,0]) {
                            c.beginPath();
                            c.arc(44+i*22,23,i ? 15 : 19,0,Math.PI*2);
                            c.arc(44+i*22,23,5,0,Math.PI*2,true);
                            c.fillStyle = Qt.alpha(ink, i ? .38 : 1);
                            c.fill();
                        }
                    } else if (mode === "deck") {
                        for (let i = 0; i < 3; i++)
                            box(25-i*4,4+i*6,46,26,.28+i*.32);
                    } else if (mode === "cinema") {
                        box(16,3,56,28,1);
                        for (let i = 0; i < 5; i++) box(5+i*16,34,14,9,i === 2 ? 1 : .4);
                    } else if (mode === "coverflow") {
                        shape([5,12,22,6,22,40,5,34],.5);
                        box(25,6,38,34,1);
                        shape([66,6,83,12,83,34,66,40],.5);
                    } else {
                        for (const x of [6,16,26,64,74]) {
                            const w = x === 26 ? 36 : 8;
                            shape([x+4,8,x+4+w,8,x+w-2,38,x-2,38],w === 36 ? 1 : .48);
                        }
                    }
                }
            }
            Text {
                id: label
                anchors.horizontalCenter: parent.horizontalCenter
                y: 57
                text: Picker.names[option.index]
                font.pixelSize: 12
                font.bold: option.checked
                color: option.checked ? Theme.primary : Theme.surfaceText
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: styles.chosen(option.modelData)
            }
        }
    }
}
