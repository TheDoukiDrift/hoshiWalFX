const assert = require("node:assert/strict");
const {readFileSync} = require("node:fs");
const {test} = require("node:test");
const vm = require("node:vm");
const picker = {};
vm.runInNewContext(readFileSync(`${__dirname}/../picker/PickerState.js`, "utf8").replace(/^\.pragma library$/m, ""), picker);

test("saved layouts survive upgrades and removed Honeycomb migrates to Deck", () => {
    for (const key of ["vinyl", "grid", "slant", "deck", "cinema", "coverflow"])
        assert.equal(picker.view(key), key);
    assert.equal(picker.view("hex"), "deck");
    assert.equal(picker.view("?"), "deck");
});

test("Tab cycles only the four primary layouts", () => {
    assert.equal(picker.nextView("deck"), "grid");
    assert.equal(picker.nextView("grid"), "slant");
    assert.equal(picker.nextView("slant"), "cinema");
    assert.equal(picker.nextView("cinema"), "deck");
    assert.equal(picker.nextView("vinyl"), "deck");
});

test("search returns case-insensitive substring matches or all items for an empty query", () => {
    const names = ["Forest.png", "Cat.jpg", "forest cat.png"];
    assert.deepEqual([...picker.matchNames(names, "")], [0, 1, 2]);
    assert.deepEqual([...picker.matchNames(names, "FoReST")], [0, 2]);
    assert.deepEqual([...picker.matchNames(names, "dog")], []);
});

test("search falls back to compact subsequences in stable order", () => {
    const names = ["c---t.jpg", "cat.jpg", "xcut.jpg", "cat2.jpg"];
    assert.deepEqual([...picker.matchNames(names, "ct")], [1, 3, 2, 0]);
    assert.deepEqual([...picker.matchNames(["c---cat.png", "c-at.png"], "ct")], [0, 1]);
    assert.deepEqual([...picker.matchNames(["a cat", "cart"], "cat")], [0]);
});

test("search appends within the timeout and restarts after it or on a fresh match", () => {
    const names = ["cat", "forest"];
    assert.equal(picker.nextQuery("c", "a", 1199, names), "ca");
    assert.equal(picker.nextQuery("cat", "f", 1200, names), "f");
    assert.equal(picker.nextQuery("cat", "f", 100, names), "f");
    assert.equal(picker.nextQuery("cat", "z", 100, names), "catz");
});

test("shuffle handles short lists and visits each unique result before repeating", () => {
    assert.deepEqual([...picker.shuffle([], "")], []);
    assert.deepEqual([...picker.shuffle(["x"], "x")], ["x"]);
    for (let i = 0; i < 30; i++) {
        const cycle = picker.shuffle(["a", "b", "c", "a"], "c");
        assert.notEqual(cycle[0], "c");
        assert.deepEqual([...cycle].sort(), ["a", "b", "c"]);
    }
});

test("history promotes a duplicate and evicts the oldest entry at 50", () => {
    let history = [];
    for (let i = 0; i <= 50; i++)
        history = picker.remember(history, `/a ${i}`, 50);
    history = picker.remember(history, "/a 2", 50);
    assert.equal(history.length, 50);
    assert.deepEqual([...history.slice(0, 2)], ["/a 2", "/a 50"]);
    assert.equal(history.at(-1), "/a 1");
    assert.equal(new Set(history).size, 50);
});

test("gallery keeps portrait and landscape proportions and handles unknown sizes", () => {
    const rows = picker.rows([0.5, 1.5, 0], 206, 100);
    assert.equal(rows[0].cells.length, 2);
    assert.equal(rows[0].cells[0].width, 50);
    assert.equal(rows[0].cells[1].width, 150);
    assert.equal(rows[1].cells[0].width, 100 * (16 / 9));
    assert.equal(picker.rows([], 0, 100).length, 0);
});

test("gallery supports one-pixel gutters without changing aspect ratios", () => {
    const row = picker.rows([1, 1], 201, 100, 1)[0];
    assert.equal(row.cells.length, 2);
    assert.equal(row.cells[0].width, 100);
    assert.equal(row.cells[1].x, 101);
});

test("gallery folder count follows the filtered results", () => {
    assert.equal(picker.folderCount([]), 0);
    assert.equal(picker.folderCount(["/a/one.jpg", "/a/two.jpg"]), 1);
    assert.equal(picker.folderCount(["/a/one.jpg", "/b/three.jpg"]), 2);
});

test("a movement beyond the threshold counts as a drag, a wobble does not", () => {
    assert.equal(picker.isDrag(3, 2), false);
    assert.equal(picker.isDrag(0, 8), false);
    assert.equal(picker.isDrag(6, 6), true);
});

test("print rotation jitter is stable and bounded for each path", () => {
    const first = picker.printJitter("/photos/sakura.jpg");
    assert.equal(first, picker.printJitter("/photos/sakura.jpg"));
    assert.ok(first >= -0.4 && first <= 0.4);
    assert.notEqual(first, picker.printJitter("/photos/forest.jpg"));
});
