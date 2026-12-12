import contextlib
import io
import json
import runpy
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]


class OutlineMapsTest(unittest.TestCase):
    def worker(self):
        file = ROOT / "tools/outline-maps.py"
        self.assertTrue(file.is_file(), "missing Outline map worker")
        return runpy.run_path(str(file))

    def test_v3_encodes_16_bit_phase_without_reusing_older_fingerprints(self):
        worker = self.worker()
        self.assertEqual(worker["MAP_VERSION"], b"hoshi-outline-3\0")
        mask = Image.new("L", (640, 480))
        ImageDraw.Draw(mask).ellipse((100, 40, 540, 440), fill=255)
        field, line = worker["make_maps"](np.asarray(mask, dtype=np.float32) / 255, 7)
        phase = field[..., 0].astype(np.uint16) * 256 + line[..., 0]
        self.assertGreater(len(np.unique(phase[phase > 0])), 256)
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "wall.png"
            path.write_bytes(b"wall")
            self.assertNotEqual(worker["fingerprint"](path), worker["fingerprint"](path, worker["V2_VERSION"]))

    def test_maps_encode_contour_fill_and_outside(self):
        worker = self.worker()
        mask = Image.new("L", (160, 120))
        ImageDraw.Draw(mask).ellipse((35, 18, 123, 108), fill=255)
        field, line = worker["make_maps"](np.asarray(mask, dtype=np.float32) / 255, 7)
        self.assertEqual(field.shape, (120, 160, 3))
        self.assertEqual(line.shape, field.shape)
        self.assertEqual(field.dtype, np.uint8)
        self.assertLess(field[64, 80, 2], 128)
        self.assertGreater(field[2, 2, 2], 127)
        self.assertGreater(field[64, 80, 1], field[22, 80, 1])
        self.assertGreater(line[18, 79, 0], 0)
        self.assertEqual(line[64, 80, 0], 0)
        outside = line[..., 1].astype(np.uint16) * 256 + line[..., 2]
        self.assertGreater(outside[2, 2], outside[13, 80])

    def test_rejects_empty_and_full_masks(self):
        worker = self.worker()
        for value in (0, 1):
            self.assertIsNone(worker["make_maps"](np.full((120, 160), value, dtype=np.float32), 7))

    def test_small_character_keeps_a_map(self):
        worker = self.worker()
        mask = Image.new("L", (640, 480))
        ImageDraw.Draw(mask).ellipse((300, 180, 330, 260), fill=255)
        self.assertIsNotNone(worker["make_maps"](np.asarray(mask, dtype=np.float32) / 255, 7))

    def test_scattered_text_is_rejected(self):
        worker = self.worker()
        mask = Image.new("L", (640, 480))
        draw = ImageDraw.Draw(mask)
        for i in range(6):
            draw.rectangle((60 + i * 90, 200, 110 + i * 90, 280), fill=255)
        self.assertIsNone(worker["make_maps"](np.asarray(mask, dtype=np.float32) / 255, 7))

    def test_soft_edges_are_accepted(self):
        worker = self.worker()
        mask = Image.new("L", (640, 480))
        ImageDraw.Draw(mask).ellipse((200, 120, 440, 360), fill=255)
        values = np.asarray(mask.filter(ImageFilter.GaussianBlur(12)), dtype=np.float32) / 255
        self.assertGreater(((values > 0.1) & (values < 0.9)).mean(), 0.06)
        self.assertIsNotNone(worker["make_maps"](values, 7))

    def test_holes_are_filled(self):
        worker = self.worker()
        mask = Image.new("L", (640, 480))
        draw = ImageDraw.Draw(mask)
        draw.ellipse((200, 120, 440, 360), fill=255)
        draw.ellipse((300, 220, 340, 260), fill=0)
        field, _ = worker["make_maps"](np.asarray(mask, dtype=np.float32) / 255, 7)
        self.assertGreater(field[240, 320, 1], 0)

    def test_horizon_band_is_rejected(self):
        worker = self.worker()
        mask = Image.new("L", (640, 480))
        ImageDraw.Draw(mask).rectangle((0, 340, 639, 479), fill=255)
        self.assertIsNone(worker["make_maps"](np.asarray(mask, dtype=np.float32) / 255, 7))

    def test_only_complete_results_match_the_content_fingerprint(self):
        worker = self.worker()
        with tempfile.TemporaryDirectory() as directory:
            cache = Path(directory)
            path = cache / "wall.png"
            path.write_bytes(b"first")
            old_key = worker["fingerprint"](path)
            field, line = (np.zeros((20, 20, 3), dtype=np.uint8),) * 2
            worker["publish"](cache, old_key, (field, line))
            record = worker["lookup"](cache, old_key)
            self.assertEqual(record["status"], "ready")
            Path(record["line"]).unlink()
            self.assertIsNone(worker["lookup"](cache, old_key))
            path.write_bytes(b"second")
            self.assertNotEqual(worker["fingerprint"](path), old_key)
            self.assertIsNone(worker["lookup"](cache, worker["fingerprint"](path)))

    def test_no_subject_is_cached_without_maps(self):
        worker = self.worker()
        with tempfile.TemporaryDirectory() as directory:
            cache = Path(directory)
            worker["publish"](cache, "no-subject", None)
            self.assertEqual(worker["lookup"](cache, "no-subject"), {"status": "no-subject"})

    def test_existing_v1_map_is_available_while_a_newer_map_is_generated(self):
        worker = self.worker()
        warm = worker["warm"]
        warm.__globals__["Segmenter"] = lambda path: lambda image: np.zeros(image.size[::-1], np.float32)
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            old, new = root / "maps-v1", root / "maps-v3"
            old.mkdir()
            new.mkdir()
            path = root / "wall.png"
            Image.new("RGB", (32, 32)).save(path)
            field = np.zeros((32, 32, 3), dtype=np.uint8)
            worker["publish"](old, worker["fingerprint"](path, worker["LEGACY_VERSION"]), (field, field))
            capture = io.StringIO()
            with contextlib.redirect_stdout(capture):
                warm([str(path)], new, root / "unused.onnx")
            maps = [json.loads(row) for row in capture.getvalue().splitlines() if json.loads(row)["event"] == "map"]
            self.assertEqual([event["version"] for event in maps], [1, 2])
            self.assertEqual([event["status"] for event in maps], ["ready", "no-subject"])

    def test_progress_counts_new_images_but_not_cached_ones(self):
        worker = self.worker()
        warm = worker["warm"]
        warm.__globals__["Segmenter"] = lambda path: lambda image: np.zeros(image.size[::-1], np.float32)
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            paths = [root / f"{i}.png" for i in range(3)]
            for i, path in enumerate(paths):
                Image.new("RGB", (32, 32), (3, 5, i)).save(path)
            worker["publish"](root, worker["fingerprint"](paths[0]), None)
            capture = io.StringIO()
            with contextlib.redirect_stdout(capture):
                warm([str(path) for path in paths], root, root / "unused.onnx")
            events = [json.loads(row) for row in capture.getvalue().splitlines()]
            self.assertEqual([x["count"] for x in events if x["event"] == "start"], [2])
            self.assertEqual([x["completed"] for x in events if x["event"] == "progress"], [1, 2])
