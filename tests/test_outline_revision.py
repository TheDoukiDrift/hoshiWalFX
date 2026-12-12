import runpy
import unittest
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw


class OutlineRevisionTest(unittest.TestCase):
    def test_v3_accepts_subject_above_point_fifteen_percent(self):
        worker = runpy.run_path(str(Path(__file__).resolve().parents[1] / "tools/outline-maps.py"))
        mask = Image.new("L", (640, 480))
        ImageDraw.Draw(mask).ellipse((300, 200, 326, 226), fill=255)
        values = np.asarray(mask, dtype=np.float32) / 255
        self.assertGreater((values > 0.5).mean(), 0.0015)
        self.assertIsNotNone(worker["make_maps"](values, 7))
