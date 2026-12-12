// SPDX-License-Identifier: GPL-3.0-only
.pragma library

const mainViews = ["deck", "grid", "slant", "cinema"];
const experimentalViews = ["coverflow", "vinyl"];
const views = mainViews.concat(experimentalViews);
const names = ["Deck", "Gallery", "Slant", "Cinema", "Coverflow", "Vinyl"];

function view(key) {
    return views.includes(key) ? key : "deck";
}

function nextView(key) {
    return mainViews[(mainViews.indexOf(key) + 1) % mainViews.length];
}

function matchNames(names, query) {
    const needle = query.toLowerCase();
    const matches = [];
    for (let i = 0; i < names.length; i++) {
        if (names[i].toLowerCase().includes(needle))
            matches.push(i);
    }
    if (matches.length || needle.length < 2)
        return matches;

    const ranked = [];
    for (let i = 0; i < names.length; i++) {
        const name = names[i].toLowerCase();
        let bestSpan = Infinity, bestStart = Infinity;
        for (let start = name.indexOf(needle[0]); start !== -1; start = name.indexOf(needle[0], start + 1)) {
            let end = start;
            for (let j = 1; j < needle.length && end !== -1; j++)
                end = name.indexOf(needle[j], end + 1);
            if (end !== -1 && end - start + 1 < bestSpan) {
                bestSpan = end - start + 1;
                bestStart = start;
            }
        }
        if (bestSpan !== Infinity)
            ranked.push({index: i, span: bestSpan, start: bestStart});
    }
    ranked.sort((a, b) => a.span - b.span || a.start - b.start || a.index - b.index);
    return ranked.map(match => match.index);
}

function nextQuery(query, character, elapsed, names) {
    const combined = elapsed >= 1200 ? character : query + character;
    return combined !== character && !matchNames(names, combined).length && matchNames(names, character).length
        ? character : combined;
}

function printJitter(path) {
    let hash = 0;
    for (let i = 0; i < path.length; i++)
        hash = (Math.imul(hash, 31) + path.charCodeAt(i)) >>> 0;
    return (hash % 801) / 1000 - 0.4;
}

function folderCount(paths) {
    return new Set(paths.map(path => path.slice(0, path.lastIndexOf("/")))).size;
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

function rows(ratios, width, target, gap = 6) {
    const result = [];
    if (width <= 0)
        return result;
    for (let start = 0; start < ratios.length;) {
        let sum = 0;
        const cells = [];
        do {
            const index = start + cells.length;
            const ratio = ratios[index] || 16/9;
            cells.push({index, ratio});
            sum += ratio;
        } while (start + cells.length < ratios.length && sum * target + gap * (cells.length - 1) < width);
        const room = width - gap * (cells.length - 1);
        const height = Math.min(target, room / sum);
        let x = 0;
        for (const cell of cells) {
            cell.x = x;
            cell.width = cell.ratio * height;
            x += cell.width + gap;
        }
        result.push({start, cells, height});
        start += cells.length;
    }
    return result;
}

function isDrag(dx, dy) {
    return Math.hypot(dx, dy) > 8;
}
