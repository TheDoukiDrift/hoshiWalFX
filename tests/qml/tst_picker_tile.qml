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

    function countNamed(item, name) {
        let found = 0;
        for (let i = 0; i < item.children.length; i++) {
            const child = item.children[i];
            if (child.objectName === name)
                found++;
            found += countNamed(child, name);
        }
        return found;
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
        compare(countNamed(tile, "vinyl-perforation"), 0,
                "stamp perforation must not leak into other layouts");
        tile.mode = "vinyl";
        tile.selected = false;
        tile.motion = 0;
        tile.caption = "sakura.jpg";
        const record = findChild(tile, "vinyl-record");
        verify(record.width > tile.width * 0.75, "vinyl needs a record");
        verify(!tile.vinylOut, "unselected records must stay tucked behind their sleeves");
        verify(record.x + record.width > tile.width, "record should peek past the right edge");
        verify(record.y < 0, "record should peek above the sleeve");
        const stamp = findChild(tile, "vinyl-stamp");
        verify(countNamed(tile, "vinyl-perforation") > 0, "vinyl stamp needs perforation");
        verify(stamp.width < tile.width * 0.8, "preview should sit on the sleeve like a stamp");
        verify(stamp.rotation !== 0, "stamp should be stuck on slightly crooked");
        const restX = record.x;
        tile.selected = true;
        tryVerify(() => tile.vinylOut && record.x > restX, 500, "selected record should slide further out");
        compare(findChild(tile, "vinyl-name").text, "sakura.jpg");
        compare(findChild(tile, "vinyl-caption").text, "sakura.jpg");
        tile.motion = 230;
        tryVerify(() => findChild(tile, "vinyl-spin").running, 500, "selected record should spin");
        tile.fade = 1;
        verify(findChild(tile, "vinyl-fog-sleeve").opacity > 0.5, "edge sleeve should fog over");
        verify(findChild(tile, "vinyl-fog-record").opacity > 0.5, "edge record should fog over");
        tile.fade = 0;
        compare(findChild(tile, "vinyl-fog-sleeve").opacity, 0);
    }

    function test_slant_frame_has_a_number() {
        tile.mode = "slant";
        tile.selected = false;
        tile.indexLabel = "007/044";
        compare(findChild(tile, "slant-frame-number").text, "007");
    }
}
