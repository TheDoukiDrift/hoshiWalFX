const assert = require("node:assert/strict");
const {readFileSync} = require("node:fs");
const {test} = require("node:test");
const vm = require("node:vm");
const picker = {};
vm.runInNewContext(readFileSync(`${__dirname}/../PickerState.js`, "utf8").replace(/^\.pragma library$/m, ""), picker);

test("saved layouts survive upgrades and unknown values open Slant", () => {
    for (const key of ["vinyl", "hex", "grid", "slant"])
        assert.equal(picker.view(key), key);
    assert.equal(picker.view("?"), "slant");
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
