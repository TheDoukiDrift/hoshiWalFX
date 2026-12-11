import hashlib
import importlib.util
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class OutlineSetupTest(unittest.TestCase):
    def installer(self):
        source = ROOT / "tools/outline-setup.py"
        self.assertTrue(source.is_file(), "missing Outline setup helper")
        spec = importlib.util.spec_from_file_location("outline_setup", source)
        helper = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(helper)
        return helper

    def test_verified_model_is_published_and_a_warm_cache_is_reused(self):
        helper = self.installer()
        with tempfile.TemporaryDirectory() as work:
            p = Path(work)
            source, target = p / "origin.onnx", p / "cache/model.onnx"
            source.write_bytes(b"fixture")
            digest = hashlib.sha256(b"fixture").hexdigest()
            self.assertTrue(helper.download_model(target, source.as_uri(), digest, 7))
            self.assertEqual(target.read_bytes(), b"fixture")
            source.unlink()
            self.assertFalse(helper.download_model(target, source.as_uri(), digest, 7))

    def test_rejects_bad_hash_and_does_not_leave_partial_model(self):
        helper = self.installer()
        with tempfile.TemporaryDirectory() as work:
            p = Path(work)
            source, target = p / "origin.onnx", p / "cache/model.onnx"
            source.write_bytes(b"fixture")
            with self.assertRaisesRegex(ValueError, "SHA-256"):
                helper.download_model(target, source.as_uri(), "0" * 64, 7)
            self.assertEqual(list(target.parent.iterdir()), [])

    def test_rejects_truncated_file(self):
        helper = self.installer()
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            source, target = root / "origin.onnx", root / "cache/model.onnx"
            source.write_bytes(b"fixture")
            with self.assertRaisesRegex(ValueError, "size"):
                helper.download_model(target, source.as_uri(), hashlib.sha256(b"fixture").hexdigest(), 100)
            self.assertFalse(target.exists())

    def test_progress_reports_bytes_and_does_not_finish_before_publish(self):
        helper = self.installer()
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            source, target = root / "origin.onnx", root / "cache/model.onnx"
            payload = b"a" * (1024 * 1024 + 128)
            source.write_bytes(payload)
            events = []
            helper.download_model(target, source.as_uri(), hashlib.sha256(payload).hexdigest(),
                                  len(payload), lambda done, total: events.append((done, total, target.is_file())))
            self.assertEqual(events, [(0, len(payload), False), (1024 * 1024, len(payload), False),
                                      (len(payload), len(payload), True)])
