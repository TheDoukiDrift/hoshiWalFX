#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
import argparse
import hashlib
import json
import sys
from pathlib import Path
from tempfile import NamedTemporaryFile
from urllib.request import urlopen

MODEL_URL = ("https://github.com/danielgatis/rembg/releases/download/v0.0.0/"
             "BiRefNet-general-bb_swin_v1_tiny-epoch_232.onnx")
MODEL_BYTES = 224005088


def download_model(target: Path, url: str, sha256: str, size: int, progress=None) -> bool:
    if target.is_file() and target.stat().st_size == size:
        with target.open("rb") as stream:
            if hashlib.file_digest(stream, "sha256").hexdigest() == sha256:
                return False
    if progress:
        progress(0, size)
    target.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile(dir=target.parent, prefix=".model-", delete=False) as tmp:
        candidate = Path(tmp.name)
    try:
        digest = hashlib.sha256()
        total = 0
        with candidate.open("wb") as stream, urlopen(url, timeout=30) as response:
            while chunk := response.read(1024 * 1024):
                total += len(chunk)
                if total > size:
                    raise ValueError(f"Unexpected model size (more than {size} bytes)")
                digest.update(chunk)
                stream.write(chunk)
                if progress and total < size:
                    progress(total, size)
        if total != size:
            raise ValueError(f"Unexpected model size: {total} bytes, expected {size}")
        if digest.hexdigest() != sha256:
            raise ValueError("Model SHA-256 verification failed")
        candidate.replace(target)
        if progress:
            progress(size, size)
        return True
    finally:
        candidate.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description="Provision the local HoshiWalFX Outline model.")
    parser.add_argument("target", type=Path)
    args = parser.parse_args()
    try:
        import cv2, numpy, onnxruntime, PIL  # Validate the optional runtime before downloading.

        model_sha = Path(__file__).with_name("outline-model.sha256").read_text().strip()
        def report(done, total):
            print(json.dumps({"event": "download", "completed": done, "total": total}), flush=True)

        download_model(args.target, MODEL_URL, model_sha, MODEL_BYTES, report)
    except (ImportError, OSError, ValueError) as error:
        print(f"Outline setup: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
