import QtQuick
import QtTest
import "picker" as WallFx

TestCase {
    name: "PickerTilePreview"
    width: 400
    height: 300
    when: windowShown

    WallFx.PickerTile {
        id: tile
        width: 240
        height: 240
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

    function test_vinyl_sleeve_reveals_a_spinning_record() {
        tile.mode = "vinyl";
        tile.selected = false;
        tile.motion = 0;
        tile.caption = "sakura.jpg";
        const record = findChild(tile, "vinyl-record");
        verify(record.width > tile.width * 0.75, "vinyl needs a record");
        verify(record.x + record.width > tile.width, "record should peek past the right edge");
        verify(record.y < 0, "record should peek above the sleeve");
        const restX = record.x;
        tile.selected = true;
        tryVerify(() => record.x > restX, 500, "selected record should slide further out");
        compare(findChild(tile, "vinyl-name").text, "sakura.jpg");
        compare(findChild(tile, "vinyl-caption").text, "sakura.jpg");
        tile.motion = 230;
        tryVerify(() => findChild(tile, "vinyl-spin").running, 500, "selected record should spin");
    }
}
