// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "TransitionState.js" as Transition

Item {
    id: root

    required property var display
    required property var wallpaperUrl
    required property bool effectsAllowed
    required property int duration
    required property color accent
    required property color outlineInk
    required property string transitionMode
    required property var outlineMaps

    signal bootstrapped()
    signal settled()
    property var requestedUrl: null
    property var frameState: Transition.empty()
    property bool initialized: false
    property real progress: 0
    property int mapSlot: 0
    property real sparkSeed: 0
    property color transitionAccent: accent
    property var activeOutline: null
    property var activeMode: Transition.resolveMode("contagion", false)
    readonly property Image frontImage: frameState.front === 0 ? imageA : imageB
    readonly property Image incomingImage: frameState.front === 0 ? imageB : imageA
    readonly property bool covering: frameState.phase === "loading" || frameState.phase === "running"

    Component.onCompleted: {
        initialized = true;
        receiveWallpaper();
    }
    onWallpaperUrlChanged: if (initialized) Qt.callLater(receiveWallpaper)
    onEffectsAllowedChanged: {
        if (!effectsAllowed && frameState.phase === "running") {
            animation.stop();
            frameState = Transition.finish(frameState);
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
        frameState = Transition.request(frameState, wallpaperUrl);
        activeOutline = frameState.phase === "loading" ? Transition.mapPair(transitionMode, outlineMaps, wallpaperUrl) : null;
        activeMode = Transition.resolveMode(transitionMode, activeOutline !== null);
        if (frameState.phase === "loading") {
            const params = Transition.parameters(wallpaperUrl);
            mapSlot = params.slot;
            sparkSeed = params.seed;
            deadline.restart();
        }
        Qt.callLater(checkImages);
    }

    function checkImages() {
        if (frameState.phase !== "bootstrap" && frameState.phase !== "loading")
            return;
        const boot = frameState.phase === "bootstrap";
        const image = boot ? frontImage : incomingImage;
        const expected = Qt.resolvedUrl(frameState.paths[boot ? frameState.front : 1 - frameState.front]);
        if (image.source.toString() !== expected.toString())
            return;
        if (image.status === Image.Error) {
            deadline.stop();
            frameState = Transition.resolve(frameState, false, false);
            activeOutline = null;
            activeMode = Transition.resolveMode(transitionMode, false);
            settled();
            return;
        }
        if (image.status !== Image.Ready)
            return;
        const mapsReady = fieldImage.status === Image.Ready && lineImage.status === Image.Ready;
        const mapFailed = fieldImage.status === Image.Error || lineImage.status === Image.Error;
        if (!boot && activeOutline && (mapFailed || (mapsReady && (fieldImage.implicitWidth !== lineImage.implicitWidth
                                                                   || fieldImage.implicitHeight !== lineImage.implicitHeight)))) {
            activeOutline = null;
            activeMode = Transition.resolveMode(transitionMode, false);
            Qt.callLater(checkImages);
            return;
        }
        if (!boot && effectsAllowed && !mapsReady && !mapFailed)
            return;
        deadline.stop();
        transitionAccent = activeMode.id === "outline" ? outlineInk : accent;
        frameState = Transition.resolve(frameState, true, effectsAllowed && mapsReady && frontImage.status === Image.Ready);
        if (frameState.phase === "running")
            animation.start();
        else {
            activeOutline = null;
            if (boot) bootstrapped();
            else settled();
        }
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
            if (root.frameState.phase === "loading") {
                root.frameState = Transition.resolve(root.frameState, root.incomingImage.status === Image.Ready, false);
                root.activeOutline = null;
                root.settled();
            }
        }
    }

    NumberAnimation {
        id: animation
        target: root
        property: "progress"
        from: 0
        to: 1
        duration: Math.max(root.activeMode.minDuration, root.duration)
        onFinished: {
            root.frameState = Transition.finish(root.frameState);
            root.activeOutline = null;
            root.settled();
        }
    }

    component WallpaperImage: Image {
        anchors.fill: parent
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(Math.ceil(root.display.width * root.display.devicePixelRatio),
                            Math.ceil(root.display.height * root.display.devicePixelRatio))
        visible: root.frameState.phase === "loading" && root.frontImage === this
        onStatusChanged: Qt.callLater(root.checkImages)
    }

    WallpaperImage {
        id: imageA
        source: root.frameState.paths[0]
    }

    WallpaperImage {
        id: imageB
        source: root.frameState.paths[1]
    }

    component MapImage: Image {
        visible: false
        smooth: root.activeOutline !== null
        asynchronous: true
        onStatusChanged: Qt.callLater(root.checkImages)
    }

    MapImage {
        id: fieldImage
        source: root.activeOutline ? root.activeOutline.field : Qt.resolvedUrl("../assets/field-" + root.mapSlot + ".png")
    }

    MapImage {
        id: lineImage
        source: root.activeOutline ? root.activeOutline.line : Qt.resolvedUrl("../assets/line-" + root.mapSlot + ".png")
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root.frameState.phase === "running"
        fragmentShader: Qt.resolvedUrl(root.activeMode.id === "outline" ? "../shaders/outline.frag.qsb"
                                      : root.activeMode.id === "contagion" ? "../shaders/contagion.frag.qsb"
                                      : "../shaders/transitions.frag.qsb")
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
        property real mapVersion: root.activeOutline?.version ?? 1
        property vector4d cropOld: root.crop(root.frontImage)
        property vector4d cropNew: root.crop(root.incomingImage)
        property color ember: root.accent
        property color ink: root.transitionAccent
        property vector4d params: Qt.vector4d(root.activeMode.variant ?? 0, root.sparkSeed, 0, 0)
    }
}
