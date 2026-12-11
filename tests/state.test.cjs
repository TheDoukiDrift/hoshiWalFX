const assert = require("node:assert/strict");
const {existsSync, readFileSync} = require("node:fs");
const path = require("node:path");
const {test} = require("node:test");
const vm = require("node:vm");
const source = path.join(__dirname, "../TransitionState.js");

function machine() {
    assert.ok(existsSync(source), "missing wallpaper state machine");
    const state = {};
    vm.runInNewContext(readFileSync(source, "utf8").replace(/^\.pragma library$/m, ""), state);
    return state;
}

test("first wallpaper is preloaded without animating", () => {
    const m = machine();
    const s = m.request(m.empty(), "A");
    assert.equal(s.phase, "bootstrap");
    assert.equal(m.resolve(s, true, true).phase, "idle");
});

test("a missing incoming image drops the overlay instead of covering DMS", () => {
    const m = machine();
    const a = m.resolve(m.request(m.empty(), "A"), true, true);
    const b = m.request(a, "B");
    assert.equal(b.paths[b.front], "A");
    assert.equal(b.phase, "loading");
    assert.equal(m.resolve(b, false, true).phase, "empty");
});

test("rapid replacement during load keeps the last ready image", () => {
    const m = machine();
    const a = m.resolve(m.request(m.empty(), "A"), true, true);
    const c = m.request(m.request(a, "B"), "C");
    assert.equal(c.paths[c.front], "A");
    assert.equal(c.paths[1 - c.front], "C");
    assert.equal(m.finish(m.resolve(c, true, true)).paths[1 - c.front], "C");
});

test("a running transition can be replaced without restoring stale wallpaper", () => {
    const m = machine();
    const a = m.resolve(m.request(m.empty(), "A"), true, true);
    const b = m.resolve(m.request(a, "B"), true, true);
    assert.equal(b.phase, "running");
    const c = m.request(b, "C");
    assert.equal(c.paths[c.front], "B");
    assert.equal(c.paths[1 - c.front], "C");
    assert.equal(m.request(c, "").phase, "empty");
});

test("local file URLs preserve path punctuation and skip unsupported sources", () => {
    const m = machine();
    assert.equal(m.imageUrl("/tmp/壁 #1?.png", true), "file:///tmp/%E5%A3%81%20%231%3F.png");
    assert.equal(m.imageUrl("file:///tmp/%23.png", true), "file:///tmp/%23.png");
    for (const p of ["", "#88ffaa", "we:123", "/tmp/file.mp4", "https://example.test/a.jpg", "file://host/a.png"])
        assert.equal(m.imageUrl(p, true), "");
    assert.equal(m.imageUrl("/tmp/wall.png", false), "");
});

test("Outline only uses a complete map pair for the incoming wallpaper", () => {
    const m = machine();
    const pair = {field: "/tmp/field.png", line: "/tmp/line.png"};
    const cache = {"file:///B.png": pair, "file:///C.png": {field: "/tmp/field.png"}};
    assert.equal(m.outlinePair("outline", cache, "file:///B.png"), pair);
    assert.equal(m.outlinePair("contagion", cache, "file:///B.png"), null);
    assert.equal(m.outlinePair("outline", cache, "file:///C.png"), null);
    assert.equal(m.outlinePair("outline", cache, "file:///D.png"), null);
});
