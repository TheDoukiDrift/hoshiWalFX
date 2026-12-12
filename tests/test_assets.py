import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


class AssetsTest(unittest.TestCase):
    def test_multi_transition_shader_has_standard_texture_bindings(self):
        source = ROOT / "shaders/transitions.frag"
        self.assertTrue(source.is_file(), "missing multi-transition shader")
        glsl = source.read_text()
        self.assertEqual(
            re.findall(r"binding = (\d+)\) uniform sampler2D (\w+)", glsl),
            [("1", "oldTex"), ("2", "newTex"), ("3", "fieldTex"), ("4", "lineTex")],
        )
        self.assertTrue(source.with_suffix(".frag.qsb").is_file(), "missing baked shader")

    def test_all_shaders_have_standard_texture_bindings_and_baked_assets(self):
        sources = list((ROOT / "shaders").glob("*.frag"))
        self.assertTrue(sources, "missing shader sources")
        for source in sources:
            with self.subTest(shader=source.name):
                glsl = source.read_text()
                self.assertEqual(
                    re.findall(r"binding = (\d+)\) uniform sampler2D (\w+)", glsl),
                    [("1", "oldTex"), ("2", "newTex"), ("3", "fieldTex"), ("4", "lineTex")],
                )
                self.assertTrue(source.with_suffix(".frag.qsb").is_file(), "missing baked shader")

    def test_shipped_maps_are_reproducible_opaque_packed_rgb(self):
        builder = ROOT / "tools/build-assets.py"
        self.assertTrue(builder.is_file(), "missing map builder")
        with tempfile.TemporaryDirectory() as output:
            subprocess.run([sys.executable, str(builder), output], check=True)
            for slot in range(3):
                images = []
                for kind in ("field", "line"):
                    name = f"{kind}-{slot}.png"
                    with Image.open(Path(output) / name) as rebuilt, Image.open(ROOT / "assets" / name) as shipped:
                        self.assertEqual(rebuilt.mode, "RGB")
                        self.assertEqual(rebuilt.size, (480, 270))
                        self.assertEqual(rebuilt.tobytes(), shipped.tobytes())
                        images.append(np.asarray(rebuilt, dtype=np.uint16))
                field, line = images
                arrival = field[..., 0] * 256 + field[..., 1]
                surface = line[..., 1] * 256 + line[..., 2]
                self.assertEqual((arrival.min(), arrival.max()), (0, 65535))
                self.assertFalse(line[..., 0].any())
                self.assertTrue(np.all(np.abs(surface.astype(int) - arrival) < 32768))
