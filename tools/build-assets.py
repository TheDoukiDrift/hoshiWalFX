#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
# Contagion map generation adapted from diegoMalagrida/pocket-dots; see NOTICE.
import argparse
import heapq
from pathlib import Path

import numpy as np
from PIL import Image

WIDTH, HEIGHT = 480, 270
SEEDS = (13, 4099, 23591)
STEPS = [
    (-1, 0, 1.0), (1, 0, 1.0), (0, -1, 1.0), (0, 1, 1.0),
    (-1, -1, 1.4142), (1, -1, 1.4142), (-1, 1, 1.4142), (1, 1, 1.4142),
]


def value_noise(rng, w, h, scale):
    lattice = rng.random((int(h / scale) + 3, int(w / scale) + 3))
    xs, ys = np.arange(w) / scale, np.arange(h) / scale
    ix, iy = xs.astype(int), ys.astype(int)
    fx, fy = xs - ix, ys - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    top = lattice[iy][:, ix] * (1 - fx) + lattice[iy][:, ix + 1] * fx
    bottom = lattice[iy + 1][:, ix] * (1 - fx) + lattice[iy + 1][:, ix + 1] * fx
    return top * (1 - fy)[:, None] + bottom * fy[:, None]


def contagion_map(seed):
    w, h = WIDTH, HEIGHT
    rng = np.random.default_rng(seed)
    noise = (0.52 * value_noise(rng, w, h, rng.uniform(18, 65))
             + 0.30 * value_noise(rng, w, h, rng.uniform(7, 20))
             + 0.18 * value_noise(rng, w, h, rng.uniform(2, 6)))
    cost = 0.12 + np.exp(rng.uniform(5, 9) * (noise - 0.5)) + rng.uniform(0.15, 0.65) * rng.random((h, w))
    cost = cost.ravel().tolist()
    arrival = [float("inf")] * (w * h)
    heap = []
    for _ in range(int(rng.integers(6, 13))):
        x, y = int(rng.uniform(0.06, 0.94) * w), int(rng.uniform(0.08, 0.92) * h)
        i, start = y * w + x, float(rng.uniform(0, (w * h) ** 0.5 * 0.12))
        if start < arrival[i]:
            arrival[i] = start
            heapq.heappush(heap, (start, i))
    while heap:
        time, i = heapq.heappop(heap)
        if time != arrival[i]:
            continue
        x, y = i % w, i // w
        for dx, dy, distance in STEPS:
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h:
                j = ny * w + nx
                candidate = time + (cost[i] + cost[j]) * 0.5 * distance
                if candidate < arrival[j]:
                    arrival[j] = candidate
                    heapq.heappush(heap, (candidate, j))

    rank = np.empty(w * h)
    rank[np.argsort(arrival, kind="stable")] = np.arange(w * h)
    return (rank / (rank.size - 1) * 65535).astype(np.uint16).reshape(h, w)


def blur(values, sigma=2.5):
    radius = int(3 * sigma) + 1
    offsets = np.arange(-radius, radius + 1)
    kernel = np.exp(-offsets * offsets / (2 * sigma * sigma))
    kernel /= kernel.sum()
    padded = np.pad(values, radius, mode="edge")
    rows = sum(k * padded[:, i:i + WIDTH] for i, k in enumerate(kernel))
    return sum(k * rows[i:i + HEIGHT] for i, k in enumerate(kernel))


def write_map(path, values, channel):
    # Keep both bytes exact: no alpha channel or premultiplication.
    rgb = np.zeros((*values.shape, 3), dtype=np.uint8)
    rgb[..., channel] = values >> 8
    rgb[..., channel + 1] = values & 255
    Image.fromarray(rgb).save(path)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Rebuild the bundled Contagion maps.")
    parser.add_argument("output", type=Path)
    output = parser.parse_args().output
    output.mkdir(parents=True, exist_ok=True)
    for slot, seed in enumerate(SEEDS):
        field = contagion_map(seed)
        write_map(output / f"field-{slot}.png", field, 0)
        smooth = np.rint(blur(field.astype(float))).clip(0, 65535).astype(np.uint16)
        write_map(output / f"line-{slot}.png", smooth, 1)
