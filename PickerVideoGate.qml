// SPDX-License-Identifier: GPL-3.0-only
import QtQuick

Item {
    id: gate
    property string clip: ""
    property string readyClip: ""
    property bool fullscreen: false
    readonly property string activeClip: fullscreen ? clip : readyClip

    onClipChanged: {
        readyClip = "";
        delay.stop();
        if (clip)
            delay.start();
    }

    Timer {
        id: delay
        interval: 500
        onTriggered: gate.readyClip = gate.clip
    }
}
