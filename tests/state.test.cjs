const assert = require("node:assert/strict");
const {existsSync, readFileSync} = require("node:fs");
const path = require("node:path");
const {test} = require("node:test");
const vm = require("node:vm");
const source = path.join(__dirname, "../transitions/TransitionState.js");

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

test("transition modes select their documented fallback when subject maps are missing", () => {
    const m = machine();
    const pair = {field: "/field.png", line: "/line.png"};
    for (const id of ["contagion", "dissolve", "push", "dither", "scan", "luma"])
        assert.equal(m.resolveMode(id, false).id, id);
    for (const [id, fallback] of [["outline", "contagion"], ["hold", "dissolve"], ["trace", "contagion"], ["depth", "dissolve"]]) {
        assert.equal(m.resolveMode(id, false).id, fallback);
        assert.equal(m.resolveMode(id, true).id, id);
        assert.equal(m.mapPair(id, {wall: pair}, "wall"), pair);
    }
    assert.equal(m.resolveMode("unknown", false).id, "contagion");
    assert.equal(m.mapPair("hold", {wall: {field: "/field.png"}}, "wall"), null);
});

test("the same wallpaper produces the same synthetic map and seed", () => {
    const m = machine();
    const first = m.parameters("file:///wall.png");
    const second = m.parameters("file:///wall.png");
    assert.equal(first.slot, second.slot);
    assert.equal(first.seed, second.seed);
    assert.ok(first.slot >= 0 && first.slot < 3);
    assert.notEqual(first.seed, m.parameters("file:///other.png").seed);
});

test("video resolves to its DMS poster, never to the media file", () => {
    const m = machine();
    assert.equal(m.renderUrl("/tmp/loop.mp4", true, true, "/tmp/preview a.jpg", false), "file:///tmp/preview%20a.jpg");
    assert.equal(m.renderUrl("/tmp/loop.mp4", true, true, "", true), null);
    assert.equal(m.renderUrl("/tmp/loop.mp4", true, true, "", false), "");
    assert.equal(m.renderUrl("/tmp/loop.mp4", false, true, "/tmp/preview.jpg", false), "");
    assert.equal(m.renderUrl("/tmp/wall.png", true, false, "/tmp/other.jpg", true), "file:///tmp/wall.png");
});

test("waiting for a video poster does not erase the ready wallpaper", () => {
    const m = machine();
    const ready = m.resolve(m.request(m.empty(), "file:///A.jpg"), true, true);
    assert.equal(m.request(ready, null), ready);
    assert.equal(m.request(ready, "").phase, "empty");
});
