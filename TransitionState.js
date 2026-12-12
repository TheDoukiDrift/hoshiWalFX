// SPDX-License-Identifier: GPL-3.0-only
.pragma library

function imageUrl(path, cropped) {
    if (!cropped || !/\.(avif|bmp|heic|heif|jpe?g|jxl|png|tiff?|webp)$/i.test(path))
        return "";
    if (path.startsWith("file:///"))
        return path;
    if (!path.startsWith("/") || path.startsWith("//"))
        return "";
    return "file://" + path.split("/").map(encodeURIComponent).join("/");
}

function renderUrl(path, cropped, isVideo, poster, pending) {
    if (!isVideo)
        return imageUrl(path, cropped);
    if (!cropped || !(path.startsWith("/") || path.startsWith("file:///")))
        return "";
    return imageUrl(poster, true) || (pending ? null : "");
}

const modes = {
    contagion: {id: "contagion", maps: "order", fallback: null, minDuration: 0},
    outline: {id: "outline", maps: "phase", fallback: "contagion", minDuration: 1700},
    dissolve: {id: "dissolve", variant: 1, maps: "order", fallback: null, minDuration: 0},
    push: {id: "push", variant: 2, maps: "none", fallback: null, minDuration: 0},
    dither: {id: "dither", variant: 3, maps: "none", fallback: null, minDuration: 0},
    scan: {id: "scan", variant: 4, maps: "none", fallback: null, minDuration: 0},
    luma: {id: "luma", variant: 5, maps: "order", fallback: null, minDuration: 0},
    hold: {id: "hold", variant: 6, maps: "subject", fallback: "dissolve", minDuration: 1500},
    trace: {id: "trace", variant: 7, maps: "phase", fallback: "outline", minDuration: 2000},
    depth: {id: "depth", variant: 8, maps: "subject", fallback: "hold", minDuration: 1500}
};

function resolveMode(id, hasMaps) {
    let mode = Object.prototype.hasOwnProperty.call(modes, id) ? modes[id] : modes.contagion;
    while (!hasMaps && (mode.maps === "subject" || mode.maps === "phase"))
        mode = modes[mode.fallback];
    return mode;
}

function parameters(url) {
    let hash = 2166136261;
    for (let i = 0; i < url.length; i++)
        hash = Math.imul(hash ^ url.charCodeAt(i), 16777619) >>> 0;
    return {slot: hash % 3, seed: (hash % 100000) / 1000};
}

function mapPair(mode, cache, url) {
    const config = Object.prototype.hasOwnProperty.call(modes, mode) ? modes[mode] : null;
    const pair = config && (config.maps === "subject" || config.maps === "phase") ? cache[url] : null;
    return pair && pair.field && pair.line ? pair : null;
}

function outlinePair(mode, cache, url) {
    return mode === "outline" ? mapPair(mode, cache, url) : null;
}

function empty() {
    return {phase: "empty", front: 0, paths: ["", ""]};
}

function finish(state) {
    const front = 1 - state.front;
    const paths = state.paths.slice();
    paths[state.front] = "";
    return {phase: "idle", front, paths};
}

function request(state, url) {
    if (url === null)
        return state;
    if (!url)
        return empty();
    if (state.phase === "running")
        state = finish(state);
    const initial = state.phase === "empty" || state.phase === "bootstrap";
    const paths = state.paths.slice();
    if (initial) {
        paths[state.front] = url;
        return {phase: "bootstrap", front: state.front, paths};
    }
    if (paths[state.front] === url) {
        paths[1 - state.front] = "";
        return {phase: "idle", front: state.front, paths};
    }
    paths[1 - state.front] = url;
    return {phase: "loading", front: state.front, paths};
}

function resolve(state, ready, animate) {
    if (!ready)
        return empty();
    if (state.phase === "bootstrap")
        return {phase: "idle", front: state.front, paths: state.paths};
    if (!animate)
        return finish(state);
    return {phase: "running", front: state.front, paths: state.paths};
}
