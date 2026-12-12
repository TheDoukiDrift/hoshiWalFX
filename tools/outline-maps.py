#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
# Outline map generation adapted from diegoMalagrida/pocket-dots; see NOTICE.
import fcntl
import hashlib
import json
import os
import sys
from pathlib import Path
from tempfile import NamedTemporaryFile

import numpy as np
from PIL import Image

MAP_VERSION = b"hoshi-outline-2\0"
LEGACY_VERSION = b"hoshi-outline-1\0"
FIELD_MAX = 1280
SD_RANGE = 16.0
SUFFIXES = {".avif", ".bmp", ".heic", ".heif", ".jpeg", ".jpg",
            ".jxl", ".png", ".tif", ".tiff", ".webp"}


def fingerprint(path, version=MAP_VERSION):
    digest = hashlib.sha256(version)
    with path.open("rb") as source:
        while chunk := source.read(1024 * 1024):
            digest.update(chunk)
    return digest.hexdigest()


def value_noise(rng, w, h, scale):
    lattice = rng.random((int(h / scale) + 3, int(w / scale) + 3))
    xs, ys = np.arange(w) / scale, np.arange(h) / scale
    ix, iy = xs.astype(int), ys.astype(int)
    fx, fy = xs - ix, ys - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    top = lattice[iy][:, ix] * (1 - fx) + lattice[iy][:, ix + 1] * fx
    bottom = lattice[iy + 1][:, ix] * (1 - fx) + lattice[iy + 1][:, ix + 1] * fx
    return top * (1 - fy)[:, None] + bottom * fy[:, None]


def make_maps(mask, seed):
    import cv2

    h, w = mask.shape
    foreground = (mask > 0.5).astype(np.uint8)
    _, labels, stats, _ = cv2.connectedComponentsWithStats(foreground, connectivity=8)
    foreground = ((labels != 0) & (stats[labels, cv2.CC_STAT_AREA] >= 0.002 * w * h)).astype(np.uint8)
    inside = foreground > 0
    outside = ~inside
    if not (0.008 <= inside.mean() <= 0.72) or ((mask > 0.1) & (mask < 0.9)).mean() > 0.06:
        return None

    din = cv2.distanceTransform(foreground, cv2.DIST_L2, 5)
    dout = cv2.distanceTransform(1 - foreground, cv2.DIST_L2, 5)
    signed = dout - din
    inner = np.clip(din / max(np.percentile(din[inside], 99), 1.0), 0, 1)

    rng = np.random.default_rng(seed)
    noise = 0.6 * value_noise(rng, w, h, w / 9) + 0.4 * value_noise(rng, w, h, w / 28)
    warped = dout * (0.75 + 0.5 * noise) + noise * 0.08 * max(w, h)
    order = np.zeros((h, w), np.float32)
    ranks = np.empty(outside.sum())
    ranks[np.argsort(warped[outside], kind="stable")] = np.arange(ranks.size)
    order[outside] = ranks / max(ranks.size - 1, 1)

    edge = np.zeros((h, w), np.uint8)
    parameter = np.zeros((h, w), np.float32)
    contours, _ = cv2.findContours(foreground, cv2.RETR_LIST, cv2.CHAIN_APPROX_NONE)
    for contour in contours:
        if len(contour) < 40 or abs(cv2.contourArea(contour)) < 0.0008 * w * h:
            continue
        x, y = contour[:, 0, :].T
        segment = np.hypot(np.roll(x, -1) - x, np.roll(y, -1) - y)
        length = segment.sum()
        distance = np.r_[0, np.cumsum(segment)[:-1]]
        distance = (distance - distance[y.argmin()]) % length
        phase = np.minimum(distance, length - distance) / (length / 2)
        phase[(x <= 1) | (x >= w - 2) | (y <= 1) | (y >= h - 2)] = -1
        edge[y, x] = 1
        parameter[y, x] = phase
    if not edge.any():
        return None

    _, nearest = cv2.distanceTransformWithLabels(1 - edge, cv2.DIST_L2, 5,
                                                  labelType=cv2.DIST_LABEL_PIXEL)
    phase_by_label = np.full(nearest.max() + 1, -1.0)
    phase_by_label[nearest[edge > 0]] = parameter[edge > 0]
    near = abs(signed) < SD_RANGE
    phases = phase_by_label[nearest[near]]
    field = np.zeros((h, w, 3), np.uint8)
    field[..., 1] = (inner * 255).astype(np.uint8)
    field[..., 2] = np.clip(np.rint((signed + SD_RANGE) * 255 / (2 * SD_RANGE)), 0, 255)
    line = np.zeros_like(field)
    packed = np.where(phases < 0, 0, np.clip(np.rint(phases * 65534) + 1, 1, 65535)).astype(np.uint16)
    field[..., 0][near] = packed >> 8
    line[..., 0][near] = packed & 255
    smooth = np.clip(np.rint(cv2.GaussianBlur(order, (0, 0), 4.0) * 65535), 0, 65535).astype(np.uint16)
    line[..., 1], line[..., 2] = smooth >> 8, smooth & 255
    return field, line


def lookup(cache, key):
    status = cache / f"{key}.json"
    try:
        kind = json.loads(status.read_text()).get("status")
    except (OSError, ValueError, AttributeError):
        return None
    if kind == "no-subject":
        return {"status": kind}
    field, line = (cache / f"{key}-{part}.png" for part in ("field", "line"))
    if kind == "ready" and all(file.is_file() for file in (field, line)):
        return {"status": kind, "field": str(field), "line": str(line)}
    return None


def atomic_write(target, writer):
    with NamedTemporaryFile(dir=target.parent, prefix=".outline-", delete=False) as tmp:
        candidate = Path(tmp.name)
    try:
        writer(candidate)
        candidate.replace(target)
    finally:
        candidate.unlink(missing_ok=True)


def publish(cache, key, maps):
    if maps is not None:
        for part, image in zip(("field", "line"), maps):
            atomic_write(cache / f"{key}-{part}.png",
                         lambda dest: Image.fromarray(image).save(dest, format="PNG"))
    status = {"status": "ready" if maps is not None else "no-subject"}
    atomic_write(cache / f"{key}.json", lambda dest: dest.write_text(json.dumps(status)))


class Segmenter:
    def __init__(self, path):
        import onnxruntime as ort

        options = ort.SessionOptions()
        options.intra_op_num_threads = min(4, os.cpu_count() or 1)
        options.inter_op_num_threads = 1
        self.session = ort.InferenceSession(str(path), sess_options=options, providers=["CPUExecutionProvider"])

    def __call__(self, image):
        pixels = np.asarray(image.resize((1024, 1024), Image.Resampling.LANCZOS), dtype=np.float32)
        pixels /= max(pixels.max(), 1)
        pixels -= np.array((0.485, 0.456, 0.406), dtype=np.float32)
        pixels /= np.array((0.229, 0.224, 0.225), dtype=np.float32)
        inputs = {self.session.get_inputs()[0].name: np.ascontiguousarray(pixels.transpose(2, 0, 1)[None])}
        logits = self.session.run(None, inputs)[0][0, 0]
        mask = 1 / (1 + np.exp(-np.clip(logits, -80, 80)))
        mask = (mask - mask.min()) / max(mask.max() - mask.min(), 1e-6)
        out = Image.fromarray((mask * 255).astype(np.uint8)).resize(image.size, Image.Resampling.LANCZOS)
        return np.asarray(out, np.float32) / 255


def emit(event, **fields):
    print(json.dumps({"event": event, **fields}), flush=True)


def warm(paths, cache, model):
    waiting = {}
    failures = 0
    for filename in dict.fromkeys(paths):
        path = Path(filename)
        if not path.is_absolute() or path.suffix.lower() not in SUFFIXES or not path.is_file():
            continue
        try:
            key = fingerprint(path)
            cached = lookup(cache, key)
            if cached is None and cache.name == "maps-v2":
                legacy = lookup(cache.parent / "maps-v1", fingerprint(path, LEGACY_VERSION))
                if legacy is not None:
                    emit("map", path=filename, version=1, **legacy)
        except OSError:
            failures += 1
            continue
        if cached is not None:
            emit("map", path=filename, version=2, **cached)
        else:
            waiting.setdefault(key, []).append(path)
    if not waiting:
        return
    emit("start", count=len(waiting))
    segment = Segmenter(model)
    for completed, (key, matching) in enumerate(waiting.items(), 1):
        path = matching[0]
        try:
            with Image.open(path) as source:
                image = source.convert("RGB")
            image.thumbnail((FIELD_MAX, FIELD_MAX))
            maps = make_maps(segment(image), int(key[:8], 16))
            if fingerprint(path) != key:
                continue
            publish(cache, key, maps)
            record = lookup(cache, key)
            for candidate in matching:
                if fingerprint(candidate) == key:
                    emit("map", path=str(candidate), version=2, **record)
        except (OSError, ValueError) as error:
            failures += 1
            print(f"{path.name}: {error}", file=sys.stderr)
        finally:
            emit("progress", completed=completed)
    emit("done", failed=failures)


if __name__ == "__main__":
    cache = Path(sys.argv[1]) / "maps-v2"
    cache.mkdir(parents=True, exist_ok=True)
    with (cache / "worker.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        warm(json.loads(sys.stdin.readline()), cache, Path(sys.argv[2]))
