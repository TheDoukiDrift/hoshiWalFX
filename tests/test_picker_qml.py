import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]


class PickerQmlTest(unittest.TestCase):
    @unittest.skipUnless(shutil.which("qmltestrunner"), "qmltestrunner is not installed")
    def test_preview_loading(self):
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            (work / "picker").mkdir()
            (work / "assets").mkdir()
            for name in ("PickerTile.qml", "PickerState.js", "PickerTheme.js", "PickerVideoGate.qml"):
                shutil.copy(ROOT / "picker" / name, work / "picker")
            shutil.copy(ROOT / "assets/vinyl-mask.png", work / "assets")
            for test in (ROOT / "tests/qml").glob("tst_*.qml"):
                shutil.copy(test, work)
            shutil.copy(ROOT / "assets/field-0.png", work / "asset.png")
            result = subprocess.run(
                ["qmltestrunner", "-input", str(work),
                 "-import", str(ROOT / "tests/qml")],
                env={**os.environ, "QT_QPA_PLATFORM": "offscreen"},
                text=True, capture_output=True, timeout=30,
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
