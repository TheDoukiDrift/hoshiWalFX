// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtMultimedia

VideoOutput {
    id: output
    property url clip
    fillMode: VideoOutput.PreserveAspectCrop
    MediaPlayer {
        source: output.clip
        videoOutput: output
        loops: MediaPlayer.Infinite
        autoPlay: true
        audioOutput: AudioOutput { muted: true }
    }
}
