import QtQuick
import QtTest
import "." as WallFx

TestCase {
    name: "PickerTilePreview"
    width: 400
    height: 300
    when: windowShown

    WallFx.PickerTile {
        id: tile
        width: 240
        height: 135
        mode: "deck"
        selected: false
        imageUrl: Qt.resolvedUrl("asset.png")
    }

    function test_reflection_loads_only_in_coverflow() {
        const reflection = tile.children[0].children[0].children[0];
        compare(reflection.source.toString(), "", "Deck must not load a hidden full-size reflection");
        tile.mode = "coverflow";
        tryCompare(reflection, "status", Image.Ready);
        tile.mode = "deck";
        compare(reflection.source.toString(), "");
    }

    function test_vinyl_label_does_not_decode_full_resolution() {
        tile.mode = "vinyl";
        tile.selected = true;
        const label = tile.children[0].children[2].item.children[1];
        tryCompare(label, "status", Image.Ready);
        verify(label.sourceSize.width <= Math.ceil(label.width * 1.5),
               "vinyl label decoded an unnecessarily large image");
        verify(label.sourceSize.height <= Math.ceil(label.height * 1.5),
               "vinyl label decoded an unnecessarily large image");
    }
}
