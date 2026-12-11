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

function outlinePair(mode, cache, url) {
    const pair = mode === "outline" ? cache[url] : null;
    return pair && pair.field && pair.line ? pair : null;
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
