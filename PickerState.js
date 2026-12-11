// SPDX-License-Identifier: GPL-3.0-only
.pragma library

const views = ["slant", "grid", "hex", "vinyl", "coverflow", "deck", "cinema"];
const names = ["Slant", "Gallery", "Honeycomb", "Vinyl", "Coverflow", "Deck", "Cinema"];

function view(key) {
    return views.includes(key) ? key : "slant";
}

function shuffle(paths, current) {
    const cycle = Array.from(new Set(paths));
    for (let i = cycle.length - 1; i > 0; i--) {
        const j = Math.floor(Math.random() * (i + 1));
        [cycle[i], cycle[j]] = [cycle[j], cycle[i]];
    }
    if (cycle.length > 1 && cycle[0] === current)
        cycle.push(cycle.shift());
    return cycle;
}

function remember(paths, path, limit) {
    return [path, ...paths.filter(p => p !== path)].slice(0, limit);
}
