import QtQuick
import QtTest
import "picker" as WallFx

TestCase {
    name: "PickerVideoGate"
    when: windowShown

    WallFx.PickerVideoGate { id: gate }

    function test_rapid_selection_plays_only_after_settling() {
        gate.clip = "file:///first.mp4";
        compare(gate.activeClip, "");
        wait(100);
        gate.clip = "file:///second.mp4";
        wait(200);
        compare(gate.activeClip, "");
        tryCompare(gate, "activeClip", "file:///second.mp4", 1000);
        gate.clip = "";
        compare(gate.activeClip, "");
    }

    function test_fullscreen_starts_without_waiting() {
        gate.fullscreen = true;
        gate.clip = "file:///third.mp4";
        compare(gate.activeClip, "file:///third.mp4");
        gate.clip = "";
        gate.fullscreen = false;
    }
}
