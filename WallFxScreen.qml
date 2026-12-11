// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import Quickshell
import Quickshell.Wayland
import "TransitionState.js" as Transition

PanelWindow {
    id: root

    required property string wallpaperPath
    required property bool videoSource
    required property string videoPoster
    required property bool videoPending
    required property bool cropEnabled
    required property bool effectsAllowed
    required property int duration
    required property color accent
    required property color outlineInk
    required property string transitionMode
    required property var outlineMaps

    readonly property var wallpaperUrl: Transition.renderUrl(wallpaperPath, cropEnabled, videoSource, videoPoster, videoPending)
    property var requestedUrl: null
    property var state: Transition.empty()
    property bool initialized: false
    property real progress: 0
    property int mapSlot: 0
    property real sparkSeed: 0
    property color transitionAccent: accent
    property var activeOutline: null
    readonly property Image frontImage: state.front === 0 ? imageA : imageB
    readonly property Image incomingImage: state.front === 0 ? imageB : imageA
    readonly property bool covering: state.phase === "loading" || state.phase === "running"

    color: "transparent"
    visible: wallpaperUrl !== null && effectsAllowed && covering && frontImage.status === Image.Ready
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "hoshiwalfx"

    Component.onCompleted: {
        initialized = true;
        receiveWallpaper();
    }
    onWallpaperUrlChanged: if (initialized) Qt.callLater(receiveWallpaper)
    onEffectsAllowedChanged: {
        if (!effectsAllowed && state.phase === "running") {
            animation.stop();
            state = Transition.finish(state);
            activeOutline = null;
        }
        Qt.callLater(checkImages);
    }

    function receiveWallpaper() {
        if (wallpaperUrl === null || wallpaperUrl === requestedUrl)
            return;
        requestedUrl = wallpaperUrl;
        animation.stop();
        deadline.stop();
        progress = 0;
        state = Transition.request(state, wallpaperUrl);
        activeOutline = state.phase === "loading" ? Transition.outlinePair(transitionMode, outlineMaps, wallpaperUrl) : null;
        if (state.phase === "loading") {
            mapSlot = (mapSlot + 1 + Math.floor(Math.random() * 2)) % 3;
            sparkSeed = Math.random() * 100;
            deadline.restart();
        }
        Qt.callLater(checkImages);
    }

    function checkImages() {
        if (state.phase !== "bootstrap" && state.phase !== "loading")
            return;
        const boot = state.phase === "bootstrap";
        const image = boot ? frontImage : incomingImage;
        const expected = Qt.resolvedUrl(state.paths[boot ? state.front : 1 - state.front]);
        if (image.source.toString() !== expected.toString())
            return;
        if (image.status === Image.Error) {
            deadline.stop();
            state = Transition.resolve(state, false, false);
            activeOutline = null;
            return;
        }
        if (image.status !== Image.Ready)
            return;
        const mapsReady = fieldImage.status === Image.Ready && lineImage.status === Image.Ready;
        const mapFailed = fieldImage.status === Image.Error || lineImage.status === Image.Error;
        if (!boot && activeOutline && (mapFailed || (mapsReady && (fieldImage.implicitWidth !== lineImage.implicitWidth
                                                                   || fieldImage.implicitHeight !== lineImage.implicitHeight)))) {
            activeOutline = null;
            Qt.callLater(checkImages);
            return;
        }
        if (!boot && effectsAllowed && !mapsReady && !mapFailed)
            return;
        deadline.stop();
        transitionAccent = activeOutline ? outlineInk : accent;
        state = Transition.resolve(state, true, effectsAllowed && mapsReady && frontImage.status === Image.Ready);
        if (state.phase === "running")
            animation.start();
        else
            activeOutline = null;
    }

    function crop(image) {
        const w = Math.max(image.implicitWidth, 1);
        const h = Math.max(image.implicitHeight, 1);
        const windowWidth = Math.max(root.width, 1);
        const windowHeight = Math.max(root.height, 1);
        const scale = Math.max(windowWidth / w, windowHeight / h);
        const x = windowWidth / (w * scale);
        const y = windowHeight / (h * scale);
        return Qt.vector4d((1 - x) / 2, (1 - y) / 2, x, y);
    }

    Timer {
        id: deadline
        interval: 1500
        onTriggered: {
            if (root.state.phase === "loading") {
                root.state = Transition.resolve(root.state, root.incomingImage.status === Image.Ready, false);
                root.activeOutline = null;
            }
        }
    }

    NumberAnimation {
        id: animation
        target: root
        property: "progress"
        from: 0
        to: 1
        duration: root.activeOutline ? Math.max(1700, root.duration) : root.duration
        onFinished: {
            root.state = Transition.finish(root.state);
            root.activeOutline = null;
        }
    }

    component WallpaperImage: Image {
        anchors.fill: parent
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(Math.ceil(root.screen.width * root.screen.devicePixelRatio),
                            Math.ceil(root.screen.height * root.screen.devicePixelRatio))
        visible: root.state.phase === "loading" && root.frontImage === this
        onStatusChanged: Qt.callLater(root.checkImages)
    }

    WallpaperImage {
        id: imageA
        source: root.state.paths[0]
    }

    WallpaperImage {
        id: imageB
        source: root.state.paths[1]
    }

    component MapImage: Image {
        visible: false
        smooth: root.activeOutline !== null
        asynchronous: true
        onStatusChanged: Qt.callLater(root.checkImages)
    }

    MapImage {
        id: fieldImage
        source: root.activeOutline ? root.activeOutline.field : Qt.resolvedUrl("assets/field-" + root.mapSlot + ".png")
    }

    MapImage {
        id: lineImage
        source: root.activeOutline ? root.activeOutline.line : Qt.resolvedUrl("assets/line-" + root.mapSlot + ".png")
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root.state.phase === "running"
        fragmentShader: Qt.resolvedUrl(root.activeOutline ? "shaders/outline.frag.qsb" : "shaders/contagion.frag.qsb")
        property var oldTex: root.frontImage
        property var newTex: root.incomingImage
        property var fieldTex: fieldImage
        property var lineTex: lineImage
        property real t: root.progress
        property real sw: Math.max(root.width, 1)
        property real sh: Math.max(root.height, 1)
        property real fw: Math.max(fieldImage.implicitWidth, 1)
        property real fh: Math.max(fieldImage.implicitHeight, 1)
        property real lw: Math.max(lineImage.implicitWidth, 1)
        property real lh: Math.max(lineImage.implicitHeight, 1)
        property real glow: 1
        property real seed: root.sparkSeed
        property vector4d cropOld: root.crop(root.frontImage)
        property vector4d cropNew: root.crop(root.incomingImage)
        property color ember: root.transitionAccent
        property color ink: root.transitionAccent
    }
}
