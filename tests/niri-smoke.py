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


def wait_for(probe, process, timeout=15):
    until = time.monotonic() + timeout
    while time.monotonic() < until and process.poll() is None:
        if result := probe():
            return result
        time.sleep(0.1)
    raise RuntimeError(f"timed out waiting for PID {process.pid}; exit={process.poll()}")


def main(shell, work, backdrop, outline_runtime, video, picker, showcase, subject_modes, light, still, picker_only):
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
    if picker or subject_modes or showcase:
        plugin = conf / "hoshiWalFX"
        shutil.copytree(ROOT, plugin, ignore=shutil.ignore_patterns(".git", ".superpowers", "__pycache__"))
        manifest = json.loads((plugin / "plugin.json").read_text())
        manifest["component"] = "./SmokeHost.qml"
        (plugin / "plugin.json").write_text(json.dumps(manifest))
        shutil.copy(plugin / "tests/SmokeHost.qml", plugin)
    else:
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
    if video:
        for name, rgb in (("blue loop.mp4", BLUE), ("green loop.mp4", GREEN)):
            color = "".join(f"{channel:02x}" for channel in rgb)
            subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-filter_complex_threads", "1",
                            "-f", "lavfi", "-i", f"color=0x{color}:s=640x480:r=24:d=3",
                            "-f", "lavfi", "-i", "testsrc2=s=128x96:r=24:d=3",
                            "-filter_complex", "overlay=256:192:shortest=1",
                            "-c:v", "libx264", "-pix_fmt", "yuv420p", "-threads", "2",
                            str(wallpapers / name)], check=True)
        (wallpapers / "broken.mp4").write_text("not a video")
    session = work / "state/dms/session.json"
    session.parent.mkdir()
    prefs = {"wallpaperPath": str(wallpapers / "from.png")}
    if light:
        prefs["isLightMode"] = True
    if picker:
        Image.new("RGB", (480, 720), GREEN).save(wallpapers / "forest.png")
        (conf.parent / "plugin_settings.json").write_text(json.dumps({
            "hoshiWalFX": {"enabled": False, "transition": "outline", "pickerView": "deck",
                           "pickerSpeed": 0 if still else 100}
        }))
        for i in range(40):
            Image.new("RGB", (320, 480) if i % 3 == 0 else (640, 360), (40 + 4*i, 150 - 3*i, 100 + 3*i)).save(wallpapers / f"scene {i:02}.png")
    if picker or outline_runtime:
        prefs["wallpaperFolders"] = [{"path": str(wallpapers), "recursive": False}]
    if showcase:
        prefs["wallpaperFolders"] = [{"path": str(showcase.parent), "recursive": False}]
        prefs["wallpaperPath"] = str(showcase)
        (conf.parent / "plugin_settings.json").write_text(json.dumps({
            "hoshiWalFX": {"enabled": False, "pickerView": "deck"}
        }))
    if outline_runtime:
        (conf.parent / "plugin_settings.json").write_text(json.dumps({
            "hoshiWalFX": {"enabled": False, "transition": "outline"}
        }))
        worker = runpy.run_path(str(ROOT / "tools/outline-maps.py"))
        warm_cache = work / "cache/dms/hoshiWalFX/outline"
        maps = warm_cache / "maps-v3"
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
                result = ipc("wallpaper", "set", str(wallpapers / (name if name.endswith(".mp4") else name + ".png")))
                assert result.startswith("SUCCESS:"), result
                print("wallpaper", name, result, flush=True)

            def layers():
                return subprocess.check_output(["niri", "msg", "layers"], env=env, text=True)

            def sample(full=False):
                frame = work / "frame.png"
                subprocess.run(["grim", str(frame)], env=env, check=True, stdout=subprocess.DEVNULL)
                with Image.open(frame) as img:
                    mid = (img if full else img.crop((0, 7 * img.height // 10, img.width, 9 * img.height // 10))).convert("RGB")
                    pixels = np.asarray(mid, dtype=np.int16)
                    # Compositing and video conversion can round individual channels.
                    tolerance = 4
                    coverage = {c: np.all(np.abs(pixels - c) <= tolerance, axis=-1).mean() for c in (RED, BLUE, GREEN)}
                    coverage["red_green_mix"] = np.all(
                        (pixels > (35, 45, 40)) & (pixels < (170, 130, 80)), axis=-1
                    ).mean()
                    if outline_runtime:
                        center = img.convert("RGB").crop((img.width // 6, img.height // 5,
                                                         5 * img.width // 6, 4 * img.height // 5))
                        coverage["ink"] = sum(n for n, (r, g, b) in center.getcolors(center.width * center.height)
                                              if min(r, g, b) > 102 and max(r, g, b) - min(r, g, b) < 70)
                    return coverage

            # Do not let early IPC calls race DMS's extraction of its embedded Qt runtime.
            wait_for(lambda: next(iter(runtime.glob("quickshell/by-id/*/log.qslog")), None), ui)
            wait_for(lambda: "hoshiWalFX" in ipc("plugins", "list", check=False), ui)
            result = ipc("plugins", "enable", "hoshiWalFX")
            assert result == "PLUGIN_ENABLE_SUCCESS: hoshiWalFX", result
            ipc("dash", "close")
            modes = ("deck", "grid", "slant", "cinema")
            if showcase:
                ipc("hoshiWalFX", "toggle")
                wait_for(lambda: "hoshiwalfx-picker" in layers(), ui)
                time.sleep(1)
                subprocess.run(["wtype", "-k", "Right"], env=env, check=True)
                for index, mode in enumerate(modes):
                    time.sleep(1)
                    current_view = json.loads((conf.parent / "plugin_settings.json").read_text())["hoshiWalFX"].get("pickerView", "deck")
                    assert current_view == mode, f"showcase captured {current_view} as {mode}"
                    subprocess.run(["grim", str(work / f"{mode}.png")], env=env, check=True)
                    if index < len(modes) - 1:
                        subprocess.run(["wtype", "-k", "Tab"], env=env, check=True)
                for mode in ("coverflow", "vinyl"):
                    ipc("wallfxTest", "settings")
                    time.sleep(.65)
                    assert ipc("wallfxTest", "choose", mode) == mode
                    time.sleep(.5)
                    subprocess.run(["grim", str(work / f"{mode}.png")], env=env, check=True)
                return
            try:
                wait_for(lambda: sample()[RED] > 0.95, ui)
            except RuntimeError:
                subprocess.run(["niri", "msg", "layers"], env=env, check=False)
                raise
            if picker:
                def toggle():
                    ipc("hoshiWalFX", "toggle")

                def keys(*args):
                    subprocess.run(["wtype", *args], env=env, check=True)

                def opened():
                    return "hoshiwalfx-picker" in layers()

                def picker_at_rest():
                    sample()
                    with Image.open(work / "frame.png") as img:
                        w, h = img.size
                        r, g, _ = img.convert("RGB").getpixel((w // 20, h // 8))
                        return 50 < r < 100 and g < 30

                status = lambda: json.loads(ipc("wallfxTest", "transitionStatus"))
                assert status()["active"], "Outline should start when the new setting is absent"
                ipc("wallfxTest", "transition", "dissolve")
                wait_for(lambda: status()["mode"] == "dissolve", ui)
                toggle()
                wait_for(opened, ui)
                wait_for(picker_at_rest, ui)
                keys("forest")
                wait_for(lambda: sample(True)[GREEN] > .005, ui)
                keys("-M", "ctrl", "p", "-m", "ctrl")
                wait_for(lambda: (s := sample(True))[RED] > .1 and s[GREEN] > .1, ui)
                ipc("wallfxTest", "transitionsEnabled", "false")
                wait_for(lambda: not status()["active"] and picker_at_rest(), ui)
                keys("-M", "ctrl", "p", "-m", "ctrl")
                time.sleep(.5)
                assert opened() and picker_at_rest(), "disabled transition preview changed the picker"
                keys("-k", "Return")
                wait_for(lambda: not opened(), ui)
                wait_for(lambda: sample()[GREEN] > .95, ui)
                assert "hoshiwalfx" not in layers(), "disabled transition created a layer"
                set_wall("from")
                wait_for(lambda: sample()[RED] > .95, ui)
                ipc("wallfxTest", "transitionsEnabled", "true")
                wait_for(lambda: status()["active"], ui)
                assert status()["mode"] == "dissolve", "reenabling lost the selected transition"
                print("Picker-only toggle, apply and restore passed", flush=True)
                if picker_only:
                    return

                toggle()
                wait_for(opened, ui)
                wait_for(lambda: sample(True)[RED] > .005, ui)
                keys("forest")
                wait_for(lambda: sample(True)[GREEN] > .005, ui)
                shutil.copy(work / "frame.png", work / "query.png")
                keys("-k", "Tab")
                wait_for(lambda: json.loads((conf.parent / "plugin_settings.json").read_text())["hoshiWalFX"]["pickerView"] == "grid", ui)
                keys("-k", "Tab", "-k", "Tab", "-k", "Tab")
                wait_for(lambda: json.loads((conf.parent / "plugin_settings.json").read_text())["hoshiWalFX"]["pickerView"] == "deck", ui)
                time.sleep(1.4)
                keys("to wall")
                wait_for(lambda: sample(True)[BLUE] > .005, ui, timeout=5)
                keys("-k", "Escape")
                wait_for(lambda: not opened(), ui)
                assert json.loads(session.read_text())["wallpaperPath"].endswith("from.png"), "typing applied a wallpaper"
                toggle()
                wait_for(opened, ui)
                wait_for(picker_at_rest, ui)
                sample()
                with Image.open(work / "frame.png") as img:
                    pixel = img.convert("RGB").getpixel((img.width // 10, 48))
                    assert 50 < pixel[0] < 100 and pixel[1] < 30, f"top bar still covers wallpaper: {pixel}"
                    w, h = img.size
                from virtual_pointer import point
                display = runtime / env["WAYLAND_DISPLAY"]
                px = lambda x: round(1000 * x / w)
                py = lambda y: round(1000 * y / h)
                bar_right = (w + min(w - 48, 780)) / 2
                bar_top = h - 60
                point(display, px(bar_right - 245), py(bar_top + 24))
                point(display, px(bar_right - 245), py(bar_top + 24), click=True)
                time.sleep(.3)
                sample()
                shutil.copy(work / "frame.png", work / "layouts.png")
                point(display, px(bar_right - 180), py(bar_top - 8 - 251 + 8 + 4*38 + 9 + 18), click=True)
                wait_for(lambda: json.loads((conf.parent / "plugin_settings.json").read_text())["hoshiWalFX"]["pickerView"] == "coverflow", ui)
                keys("-k", "Tab")
                wait_for(lambda: json.loads((conf.parent / "plugin_settings.json").read_text())["hoshiWalFX"]["pickerView"] == "deck", ui)
                keys("-M", "ctrl", "f", "-m", "ctrl")
                keys("-k", "Down", "-k", "Return")
                wait_for(lambda: opened() and sample(True)[RED] < .005, ui, timeout=5)
                keys("-k", "Return")
                wait_for(lambda: sample(True)[RED] > .005, ui)
                keys("-M", "ctrl", "f", "-m", "ctrl")
                point(display, px(bar_right - 302), py(bar_top + 24))
                point(display, px(bar_right - 302), py(bar_top + 24), click=True)
                time.sleep(.3)
                sample()
                shutil.copy(work / "frame.png", work / "filters.png")
                with Image.open(work / "filters.png") as img:
                    popup_color = np.array(img.convert("RGB").getpixel((int(bar_right - 270), int(bar_top - 190))))

                def filter_popup_visible():
                    sample()
                    with Image.open(work / "frame.png") as img:
                        color = np.array(img.convert("RGB").getpixel((int(bar_right - 270), int(bar_top - 190))))
                        return np.max(np.abs(color.astype(int) - popup_color.astype(int))) < 5

                filter_y = bar_top - 8 - 204 + 8 + 18
                point(display, px(bar_right - 180), py(filter_y), click=True)
                wait_for(lambda: sample(True)[RED] < .005, ui)
                if light:
                    with Image.open(work / "frame.png") as img:
                        center = img.convert("RGB").crop((w // 2 - 100, h // 2 - 12, w // 2 + 100, h // 2 + 12))
                        assert np.asarray(center).mean() > 100, "empty state has no contrasting light surface"
                point(display, px(100), py(150), click=True)
                wait_for(lambda: not filter_popup_visible(), ui)
                point(display, px(bar_right - 302), py(bar_top + 24), click=True)
                wait_for(filter_popup_visible, ui)
                point(display, px(bar_right - 180), py(filter_y), click=True)
                wait_for(lambda: sample(True)[RED] > .005, ui)
                point(display, px(100), py(150), click=True)
                for mode in modes:
                    if mode != "deck":
                        keys("-k", "Tab")
                    time.sleep(0.5)
                    current_view = json.loads((conf.parent / "plugin_settings.json").read_text())["hoshiWalFX"].get("pickerView", "deck")
                    assert current_view == mode, f"Tab selected {current_view}, expected {mode}"
                    wait_for(lambda: sample(True)[RED] > .005, ui)
                    shutil.copy(work / "frame.png", work / f"{mode}.png")
                    with Image.open(work / "frame.png") as img:
                        w, h = img.size
                        corner = img.convert("RGB").getpixel((w // 20, h // 8))
                        assert 50 < corner[0] < 100 and corner[1] < 30, (mode, corner)
                        colors = np.asarray(img.convert("RGB"), dtype=np.int16)
                        assert np.all(np.abs(colors - RED) <= 3, axis=-1).mean() > 0.005, mode
                        if mode == "grid":
                            red = np.all(np.abs(colors - RED) <= 3, axis=-1)
                            ys, xs = np.where(red)
                            caption = colors[ys.max()+1:ys.max()+19, xs.min():xs.max()+1]
                            assert np.all(caption < 90, axis=-1).mean() > .5, "selected gallery print lacks its caption"
                assert len({(work / f"{mode}.png").read_bytes() for mode in modes}) == len(modes)
                keys("-k", "Tab")
                time.sleep(.4)
                from virtual_pointer import drag
                drag(runtime / env["WAYLAND_DISPLAY"])
                time.sleep(.35)
                assert opened(), "drag applied the focused wallpaper"
                keys("-k", "Tab")
                time.sleep(.4)
                drag(runtime / env["WAYLAND_DISPLAY"], 40, 5)
                time.sleep(.4)
                assert opened(), "a short drag inside the grid tile applied it"
                keys("-k", "Tab", "-k", "Tab", "-k", "Tab")
                time.sleep(.4)
                sample()
                with Image.open(work / "frame.png") as img:
                    assert img.convert("RGB").getpixel((w//2, h//2)) != RED, "drag did not browse"
                keys("forest", "-k", "Return")
                wait_for(lambda: sample()[GREEN] > 0.95, ui)
                wait_for(lambda: not opened(), ui)
                assert json.loads(session.read_text())["wallpaperPath"].endswith("forest.png")
                set_wall("from")
                wait_for(lambda: "hoshiwalfx" not in layers() and sample()[RED] > 0.95, ui)
                toggle()
                wait_for(opened, ui)
                time.sleep(.4)
                keys("-M", "ctrl", "d", "-m", "ctrl")
                state = work / "state/dms/plugins/hoshiWalFX_state.json"
                wait_for(lambda: state.exists() and json.loads(state.read_text()).get("favorites"), ui)
                saved = json.loads(state.read_text())
                assert saved["favorites"] == [str(wallpapers / "from.png")]
                assert [Path(p).name for p in saved["recent"][:2]] == ["from.png", "forest.png"]
                time.sleep(.3)
                sample()
                shutil.copy(work / "frame.png", work / "controls.png")
                time.sleep(2.7)
                sample()
                with Image.open(work / "controls.png") as a, Image.open(work / "frame.png") as b:
                    box = (0, int(h*.83), w, int(h*.965))
                    assert a.crop(box).tobytes() != b.crop(box).tobytes(), "controls failed to hide"
                keys("-k", "Right", "-k", "space")
                wait_for(lambda: sample()[GREEN] > 0.90, ui)
                compare = subprocess.Popen(["wtype", "-P", "Alt_L", "-s", "850", "-p", "Alt_L"], env=env)
                wait_for(lambda: sample()[RED] > 0.90, ui)
                compare.wait(timeout=2)
                wait_for(lambda: sample()[GREEN] > 0.90, ui)
                ipc("wallfxTest", "transition", "dissolve")
                keys("-k", "space", "-M", "ctrl", "p", "-m", "ctrl")
                wait_for(lambda: (s := sample(True))[RED] > .1 and s[GREEN] > .1, ui)
                shutil.copy(work / "frame.png", work / "effect.png")
                wait_for(picker_at_rest, ui)
                for transition in ("push", "dither", "scan", "luma"):
                    print("preview", transition, flush=True)
                    ipc("wallfxTest", "transition", transition)
                    keys("-M", "ctrl", "p", "-m", "ctrl")
                    wait_for(lambda: ((s := sample(True))[RED] > .1 and s[GREEN] > .1)
                             or (transition == "luma" and s["red_green_mix"] > .2), ui)
                    wait_for(picker_at_rest, ui)
                ipc("wallfxTest", "transition", "dissolve")
                keys("-M", "ctrl", "p", "-m", "ctrl")
                wait_for(lambda: (s := sample(True))[RED] > .1 and s[GREEN] > .1, ui)
                keys("-k", "End")
                time.sleep(.4)
                assert opened() and sample()[GREEN] < .1, "selection did not cancel preview"
                assert json.loads(session.read_text())["wallpaperPath"].endswith("from.png")
                assert json.loads(state.read_text()) == saved, "preview changed recent or favorite paths"
                keys("-M", "ctrl", "p", "-m", "ctrl")
                wait_for(lambda: (s := sample())[RED] > .1 and s[BLUE] > .1, ui)
                keys("-k", "Escape")
                wait_for(lambda: not opened() and sample()[RED] > .95, ui)
                assert json.loads(state.read_text()) == saved
                toggle()
                wait_for(opened, ui)
                time.sleep(0.3)
                keys("-k", "End")
                time.sleep(0.5)
                sample()
                shutil.copy(work / "frame.png", work / "end.png")
                assert json.loads((conf.parent / "plugin_settings.json").read_text())["hoshiWalFX"]["pickerView"] == "deck"
                keys("-k", "Right", "-k", "Escape")
                wait_for(lambda: not opened() and sample()[RED] > 0.95, ui)
                ipc("wallfxTest", "settings")
                time.sleep(0.65)
                sample()
                shutil.copy(work / "frame.png", work / "settings.png")
                assert ipc("wallfxTest", "choose", "vinyl") == "vinyl"
                toggle()
                wait_for(opened, ui)
                time.sleep(0.5)
                if video:
                    keys("broken", "-k", "Tab", "-M", "ctrl", "p", "-m", "ctrl")
                    time.sleep(.35)
                    assert opened() and json.loads(state.read_text()) == saved
                    keys("-k", "Escape")
                    wait_for(lambda: not opened(), ui)
                    toggle()
                    wait_for(opened, ui)
                    time.sleep(.4)
                    keys("-k", "slash", "blue loop")
                    wait_for(lambda: sample(True)[BLUE] > .005, ui)
                    time.sleep(1)
                    sample()
                    shutil.copy(work / "frame.png", work / "preview.png")
                    with Image.open(work / "preview.png") as img:
                        w, h = img.size
                        box = (w * 47 // 100, h * 47 // 100, w * 53 // 100, h * 53 // 100)
                        first_frame = img.convert("RGB").crop(box).tobytes()
                    time.sleep(.6)
                    sample()
                    with Image.open(work / "frame.png") as img:
                        assert img.convert("RGB").crop(box).tobytes() != first_frame, "selected video preview did not play"
                    keys("-k", "Escape")
                    wait_for(lambda: not opened(), ui)
                    toggle()
                    wait_for(opened, ui)
                    time.sleep(0.5)
                keys("-k", "slash", "to wall", "-k", "Return")
                wait_for(lambda: "hoshiwalfx" not in layers() and sample()[BLUE] > 0.95, ui)
                assert "hoshiWalFX/" not in (work / "dms.log").read_text(), "check plugin diagnostics in dms.log"
                print("Picker cancel and search/apply passed")
                return
            if subject_modes:
                status = lambda: json.loads(ipc("wallfxTest", "transitionStatus"))
                wait_for(lambda: any("to%20wall.png" in path for path in status()["maps"]), ui)
                time.sleep(1.0)
                for mode, minimum in (("hold", 1.5), ("trace", 2.0), ("depth", 1.5)):
                    ipc("wallfxTest", "transition", mode)
                    wait_for(lambda: status()["mode"] == mode, ui)
                    started = time.monotonic()
                    pending = subprocess.Popen([*dms, "ipc", "call", "wallpaper", "set", str(wallpapers / "to wall.png")],
                                               env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
                    wait_for(lambda: "hoshiwalfx" in layers(), ui, timeout=45)
                    visible_at = time.monotonic()
                    if mode == "hold":
                        separated = False
                        while time.monotonic() - visible_at < 1.4:
                            sample(True)
                            with Image.open(work / "frame.png") as img:
                                pixels = np.asarray(img.convert("RGB"), dtype=np.int16)
                                h, w = pixels.shape[:2]
                                center = pixels[h*4//10:h*6//10, w*4//10:w*6//10]
                                side = pixels[h*4//10:h*6//10, w//20:w//8]
                                old_subject = np.all(np.abs(center - RED) <= 4, axis=-1).mean()
                                new_background = np.all(np.abs(side - BLUE) <= 4, axis=-1).mean()
                                if old_subject > .7 and new_background > .7:
                                    separated = True
                                    break
                        assert separated, "Hold did not keep the old subject while revealing the background"
                    else:
                        time.sleep(.45)
                        sample(True)
                    shutil.copy(work / "frame.png", work / f"{mode}.png")
                    wait_for(lambda: sample()[BLUE] > .95 and "hoshiwalfx" not in layers(), ui)
                    elapsed = time.monotonic() - started
                    assert elapsed >= minimum - .1, (mode, elapsed)
                    output, error = pending.communicate(timeout=30)
                    assert pending.returncode == 0 and output.startswith("SUCCESS:"), error or output
                    print(f"{mode}: silhouette map used, duration {elapsed:.2f}s", flush=True)
                    set_wall("from")
                    wait_for(lambda: sample()[RED] > .95 and "hoshiwalfx" not in layers(), ui)
                assert "hoshiWalFX/" not in (work / "dms.log").read_text(), "check plugin diagnostics in dms.log"
                print("Subject transition smoke test passed", flush=True)
                return
            if video:
                def no_layer():
                    return "hoshiwalfx" not in layers()

                def motion_region():
                    sample()
                    with Image.open(work / "frame.png") as frame:
                        w, h = frame.size
                        return frame.crop((w * 9 // 20, h * 9 // 20, w * 11 // 20, h * 11 // 20)).tobytes()

                for name, color in (("blue loop.mp4", BLUE), ("green loop.mp4", GREEN), ("from", RED)):
                    set_wall(name)
                    wait_for(lambda: not no_layer(), ui)
                    wait_for(lambda: no_layer() and sample()[color] > 0.9, ui)
                    if name.endswith(".mp4"):
                        before = motion_region()
                        wait_for(lambda: motion_region() != before, ui)
                    print(f"Video transition and handoff verified: {name}", flush=True)
                set_wall("broken.mp4")
                time.sleep(0.5)
                assert no_layer(), "a broken video left a transition covering DMS"
                set_wall("blue loop.mp4")
                set_wall("from")
                wait_for(lambda: no_layer() and sample()[RED] > 0.9, ui)
                print("Niri video smoke test passed", flush=True)
                return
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
            assert "hoshiwalfx" not in layers() and sample()[GREEN] > 0.95, "rapid replacement did not settle on the newest wallpaper"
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
    parser.add_argument("--video", action="store_true", help="test transitions to, from and between native video wallpapers")
    parser.add_argument("--picker", action="store_true", help="exercise the overlay with wtype")
    parser.add_argument("--picker-only", action="store_true", help="test the picker with shader transitions disabled")
    parser.add_argument("--showcase", type=Path, help="capture all six views using this wallpaper and its folder")
    parser.add_argument("--subject-modes", action="store_true", help="exercise Hold, Trace and Depth with prewarmed maps")
    parser.add_argument("--light", action="store_true", help="start DMS with its light theme")
    parser.add_argument("--still", action="store_true", help="disable picker motion")
    args = parser.parse_args()
    if args.video and args.outline_runtime:
        parser.error("--video and --outline-runtime are separate smoke scenarios")
    if args.showcase and (not args.showcase.is_file() or args.video or args.picker or args.picker_only or args.outline_runtime):
        parser.error("--showcase takes an existing image and runs separately")
    if args.subject_modes and (not args.outline_runtime or args.picker or args.picker_only or args.video or args.showcase):
        parser.error("--subject-modes requires --outline-runtime and runs separately")
    main(args.shell.resolve(), args.work.resolve(), args.backdrop, args.outline_runtime, args.video, args.picker or args.picker_only,
         args.showcase.resolve() if args.showcase else None, args.subject_modes, args.light, args.still, args.picker_only)
