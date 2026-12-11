#!/usr/bin/env python3
"""Run with dbus-run-session; starts nested Niri and stock DMS QML with private XDG dirs."""
import argparse
import json
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import time

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
RED = (185, 38, 42)
BLUE = (25, 82, 188)
GREEN = (22, 145, 78)


def wait_for(probe, process):
    until = time.monotonic() + 15
    while time.monotonic() < until and process.poll() is None:
        if result := probe():
            return result
        time.sleep(0.1)
    raise RuntimeError(f"timed out waiting for PID {process.pid}; exit={process.poll()}")


def main(shell, work, backdrop, outline_runtime):
    runtime = work / "run"
    runtime.mkdir(mode=0o700)
    env = os.environ.copy()
    parent_display = Path(env["XDG_RUNTIME_DIR"]) / env["WAYLAND_DISPLAY"]
    for key in ("DISPLAY", "NIRI_SOCKET", "DMS_SOCKET", "SWAYSOCK", "HYPRLAND_INSTANCE_SIGNATURE",
                "NOTIFY_SOCKET", "QS_CONFIG_NAME", "QS_CONFIG_PATH", "QS_MANIFEST"):
        env.pop(key, None)
    env.update(XDG_RUNTIME_DIR=str(runtime), WAYLAND_DISPLAY=str(parent_display),
               XDG_CURRENT_DESKTOP="niri", XDG_SESSION_TYPE="wayland")
    (work / "home").mkdir()
    env["HOME"] = str(work / "home")
    for key in ("CONFIG", "STATE", "CACHE", "DATA"):
        directory = work / key.lower()
        directory.mkdir()
        env[f"XDG_{key}_HOME"] = str(directory)
    conf = work / "config/dms/plugins"
    conf.mkdir(parents=True)
    (conf / "hoshiWalFX").symlink_to(ROOT, target_is_directory=True)
    cfg = work / "config/niri/config.kdl"
    cfg.parent.mkdir()
    cfg.write_text('hotkey-overlay {\n skip-at-startup\n}\n' + (
        'layout {\n background-color "transparent"\n}\n'
        'layer-rule {\n match namespace="^quickshell$"\n place-within-backdrop true\n}\n'
        if backdrop else ""))
    names = ("from", "to wall", "last wall")
    wallpapers = work / "wallpapers"
    wallpapers.mkdir()
    for name, rgb in zip(names, (RED, BLUE, GREEN)):
        Image.new("RGB", (1920, 1080), rgb).save(wallpapers / (name + ".png"))
    session = work / "state/dms/session.json"
    session.parent.mkdir()
    prefs = {"wallpaperPath": str(wallpapers / "from.png")}
    if outline_runtime:
        prefs["wallpaperFolders"] = [{"path": str(wallpapers), "recursive": False}]
        (conf.parent / "plugin_settings.json").write_text(json.dumps({
            "hoshiWalFX": {"enabled": False, "transition": "outline"}
        }))
        worker = runpy.run_path(str(ROOT / "tools/outline-maps.py"))
        warm_cache = work / "cache/dms/hoshiWalFX/outline"
        maps = warm_cache / "maps-v1"
        maps.mkdir(parents=True)
        (warm_cache / ("runtime" if Path("/etc/NIXOS").is_file() else "venv")).symlink_to(outline_runtime)
        # All three files are cached in this render smoke test; ONNX is not run here.
        (warm_cache / "birefnet-general-lite.onnx").write_bytes(b"fixture")
        for name in names:
            path = wallpapers / (name + ".png")
            pair = None
            if name == "to wall":
                mask = Image.new("L", (480, 270))
                ImageDraw.Draw(mask).ellipse((157, 36, 323, 233), fill=255)
                pair = worker["make_maps"](np.asarray(mask, np.float32) / 255, 7)
                assert pair is not None
            worker["publish"](maps, worker["fingerprint"](path), pair)
    session.write_text(json.dumps(prefs))

    with (work / "niri.log").open("w") as niri_log, (work / "dms.log").open("w") as dms_log:
        niri = subprocess.Popen(["niri", "-c", str(cfg)], env=env, stdout=niri_log, stderr=niri_log)
        ui = None
        try:
            env["WAYLAND_DISPLAY"] = wait_for(lambda: next(iter(runtime.glob("wayland-*[0-9]")), None), niri).name
            env["NIRI_SOCKET"] = str(wait_for(lambda: next(iter(runtime.glob("niri.*.sock")), None), niri))
            dms = ["dms", "-c", str(shell)]
            ui = subprocess.Popen([*dms, "run"], env=env, stdout=dms_log, stderr=dms_log)

            def ipc(*cmd, check=True):
                result = subprocess.run([*dms, "ipc", "call", *cmd],
                                        env=env, capture_output=True, text=True)
                if check and result.returncode:
                    raise RuntimeError(result.stderr or result.stdout)
                return result.stdout.strip() if result.returncode == 0 else ""

            def set_wall(name):
                result = ipc("wallpaper", "set", str(wallpapers / (name + ".png")))
                assert result.startswith("SUCCESS:"), result
                print("wallpaper", name, result, flush=True)

            def layers():
                return subprocess.check_output(["niri", "msg", "layers"], env=env, text=True)

            def sample():
                frame = work / "frame.png"
                subprocess.run(["grim", str(frame)], env=env, check=True, stdout=subprocess.DEVNULL)
                with Image.open(frame) as img:
                    mid = img.crop((0, 7 * img.height // 10, img.width, 9 * img.height // 10)).convert("RGB")
                    pixels = np.asarray(mid, dtype=np.int16)
                    # The nested compositor can round a solid color by one channel value.
                    coverage = {c: np.all(np.abs(pixels - c) <= 1, axis=-1).mean() for c in (RED, BLUE, GREEN)}
                    if outline_runtime:
                        center = img.convert("RGB").crop((img.width // 6, img.height // 5,
                                                         5 * img.width // 6, 4 * img.height // 5))
                        coverage["ink"] = sum(n for n, (r, g, b) in center.getcolors(center.width * center.height)
                                              if min(r, g, b) > 102 and max(r, g, b) - min(r, g, b) < 70)
                    return coverage

            wait_for(lambda: "hoshiWalFX" in ipc("plugins", "list", check=False), ui)
            result = ipc("plugins", "enable", "hoshiWalFX")
            assert result == "PLUGIN_ENABLE_SUCCESS: hoshiWalFX", result
            ipc("dash", "close")
            try:
                wait_for(lambda: sample()[RED] > 0.95, ui)
            except RuntimeError:
                subprocess.run(["niri", "msg", "layers"], env=env, check=False)
                raise
            if outline_runtime:
                # The worker must read the precomputed cache after the DMS library is ready.
                time.sleep(1.0)
            set_wall("to wall")
            samples = []
            started = time.monotonic()
            while time.monotonic() - started < (2.1 if outline_runtime else 1.8):
                colors = sample()
                samples.append(colors)
                print(f"{time.monotonic() - started:.2f}", *(round(colors[c], 2) for c in (RED, BLUE, GREEN)), flush=True)
                outline = outline_runtime and colors["ink"] > 45 and colors[BLUE] < 0.01 and colors[RED] < 0.5
                contagion = not outline_runtime and colors[RED] > 0.1 and colors[BLUE] > 0.1
                capture = work / ("outline.png" if outline_runtime else "contagion.png")
                if (outline or contagion) and not capture.exists():
                    shutil.copyfile(work / "frame.png", capture)
                    assert "hoshiwalfx" in layers(), "mixed frame did not come from the plugin layer"
            assert capture.is_file(), f"did not capture the expected {capture.stem} frame"
            started_at = next(i for i, s in enumerate(samples) if s[RED] < 0.9)
            assert all(s[BLUE] < 0.95 for s in samples[:started_at + 1]), "new wallpaper flashed before the effect"
            assert samples[-1][BLUE] > 0.95, "new wallpaper was not handed back to DMS"
            assert "hoshiwalfx" not in layers(), "transition layer did not unmap"
            if outline_runtime:
                set_wall("from")
                wait_for(lambda: (s := sample())[RED] > 0.1 and s[BLUE] > 0.1, ui)
                wait_for(lambda: sample()[RED] > 0.95, ui)
                print("No-subject wallpaper fell back to Contagion", flush=True)
                set_wall("to wall")
            else:
                set_wall("from")
            set_wall("last wall")
            time.sleep(1.9)
            assert sample()[GREEN] > 0.95, "rapid replacement did not settle on the newest wallpaper"
            set_wall("missing")
            time.sleep(1.7)
            assert "hoshiwalfx" not in layers(), "broken image left an overlay"
            set_wall("last wall")
            wait_for(lambda: sample()[GREEN] > 0.95, ui)
            subprocess.run(["niri", "msg", "action", "open-overview"], env=env, check=True)
            time.sleep(0.35)
            set_wall("from")
            time.sleep(0.35)
            assert "hoshiwalfx" not in layers(), "transition layer appeared over Niri Overview"
            subprocess.run(["niri", "msg", "action", "close-overview"], env=env, check=True)
            wait_for(lambda: sample()[RED] > 0.95, ui)
            subprocess.run(["niri", "msg", "action", "focus-workspace-down"], env=env, check=True)
            wait_for(lambda: sample()[RED] > 0.95, ui)
            assert "hoshiwalfx" not in layers(), "workspace switch left an overlay"
            print("Niri smoke test passed", flush=True)
        finally:
            for process in (ui, niri):
                if process is not None and process.poll() is None:
                    process.terminate()
                    try:
                        process.wait(timeout=5)
                    except subprocess.TimeoutExpired:
                        process.kill()
                        process.wait()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("shell", type=Path, help="directory with the installed DMS shell.qml")
    parser.add_argument("work", type=Path, help="existing empty directory for logs and test state")
    parser.add_argument("--backdrop", action="store_true", help="use a transparent workspace over the DMS backdrop")
    parser.add_argument("--outline-runtime", type=Path, help="test Outline using a prepared runtime and synthetic cached maps")
    args = parser.parse_args()
    main(args.shell.resolve(), args.work.resolve(), args.backdrop, args.outline_runtime)
