#!/usr/bin/env python3
"""Reproducible headless capture of the 1986 Carmen Sandiego screens in DOSBox.

Runs the original ``assets/originals/1986/CARMEN.EXE`` inside DOSBox 0.74-3 on a private Xvfb
display, injects a fixed keyboard sequence through XTEST (xdotool is not
required), and saves DOSBox's own Ctrl+F5 screenshots.

The four screens required by the F5 reference work are captured as:

    title.png        static title / credits frame of the intro attract loop
    signon.png       sign-on prompt
    assignment.png   first assignment page
    city.png         first city screen of the documented case

Supporting captures from the same deterministic run:

    signon_typed.png       sign-on prompt with the typed name
    signon_identified.png  sign-on confirmation after Return
    city_connections.png   connections overlay
    city_destination4.png  city screen after flying to the 4th destination

Every image is a native DOSBox screenshot (320x200, 4-colour CGA palette), so
the SHA-256 is stable while the screen is static.  ``--runs N`` repeats the
whole flow in fresh DOSBox instances, compares the hashes and records the
result in ``manifest.json``.

Output goes only to an ignored directory (default ``assets/extracted/1986/captures``).
No image or text from the original game is embedded in this script.

Dependencies: python3, Pillow, numpy, ImageMagick ``import``, Xvfb, DOSBox
0.74-3, libX11, libXtst.  See ``--help`` for options.

Usage:
    python3 tools/capture_dosbox_1986.py --runs 2
"""

from __future__ import annotations

import argparse
import ctypes
import ctypes.util
import datetime
import hashlib
import io
import json
import os
import platform
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

try:
    import numpy as np
    from PIL import Image
except ImportError as exc:  # pragma: no cover
    raise SystemExit(f"missing dependency: {exc}") from exc

ROOT = Path(__file__).resolve().parents[1]
WIWICS = ROOT / "assets" / "originals" / "1986"
DEFAULT_OUT = ROOT / "assets" / "extracted" / "1986" / "captures"

# Name typed on the sign-on screen (XTEST sends the unshifted key, i.e. "test").
DETECTIVE_NAME = "TEST"

# Names of the images written by the flow, in capture order.
SCREEN_ORDER = [
    "title",
    "signon",
    "signon_typed",
    "signon_identified",
    "assignment",
    "city",
    "city_connections",
    "city_destination4",
]

SCREEN_INFO = {
    "title": {
        "screen": "título (créditos iniciais)",
        "state": "static title/credits frame of the intro attract loop",
    },
    "signon": {
        "screen": "sign-on (prompt)",
        "state": "sign-on prompt with the graphical keyboard",
    },
    "signon_typed": {
        "screen": "sign-on (nome digitado)",
        "state": "same prompt after typing the detective name",
    },
    "signon_identified": {
        "screen": "sign-on (confirmação)",
        "state": "after Return, name echoed back as identified",
    },
    "assignment": {
        "screen": "atribuição (primeira página)",
        "state": "first assignment page",
    },
    "city": {
        "screen": "cidade",
        "state": "first city screen of the documented case",
    },
    "city_connections": {
        "screen": "cidade (conexões)",
        "state": "connections overlay opened with Return",
    },
    "city_destination4": {
        "screen": "cidade (destino 4)",
        "state": "city screen after selecting the plane-travel menu item and "
                 "the 4th destination; the destination list comes from the "
                 "RNG-built travel graph",
    },
}

# Fixed keyboard sequence, described for the manifest.  The sign-on name and
# the space loop are handled explicitly below; this list documents the intent.
INPUT_SEQUENCE = [
    {"step": 1, "mode": "wait", "keys": [],
     "state": "wait for the title screen to become stable (no key)"},
    {"step": 2, "mode": "key", "keys": ["space"],
     "state": "title -> sign-on prompt"},
    {"step": 3, "mode": "type", "keys": list(DETECTIVE_NAME),
     "state": "sign-on prompt -> name typed (keysyms T,E,S,T; the game "
              "echoes the unshifted name, 'test')"},
    {"step": 4, "mode": "key", "keys": ["Return"],
     "state": "name typed -> confirmation"},
    {"step": 5, "mode": "key", "keys": ["Return"],
     "state": "confirmation -> first assignment page"},
    {"step": 6, "mode": "repeat", "keys": ["space"],
     "state": "advance assignment pages until the city screen is detected "
              "(3 presses on the documented run)"},
    {"step": 7, "mode": "key", "keys": ["Return"],
     "state": "city -> connections overlay"},
    {"step": 8, "mode": "key", "keys": ["Return"],
     "state": "connections overlay -> city"},
    {"step": 9, "mode": "key", "keys": ["Down"],
     "state": "select the plane-travel menu item"},
    {"step": 10, "mode": "key", "keys": ["Return"],
     "state": "city -> travel map"},
    {"step": 11, "mode": "key", "keys": ["Down", "Down", "Down"],
     "state": "select the 4th destination of the documented case"},
    {"step": 12, "mode": "key", "keys": ["Return"],
     "state": "fly to the selected destination and wait for the city screen"},
]

DOSBOX_CONFIG_TEMPLATE = """\
[sdl]
fullscreen=false
windowresolution=original
output=surface
autolock=false
waitonerror=false
[dosbox]
machine=cga
captures={captures}
memsize=16
[render]
frameskip=0
aspect=false
scaler=none
[cpu]
core=normal
cycles=fixed 1000
[mixer]
nosound=true
[autoexec]
mount c {wiwics}
c:
CARMEN.EXE
"""


class CaptureError(RuntimeError):
    pass


# --------------------------------------------------------------------------
# X11 / XTEST


class X11Input:
    """Minimal X11/XTEST driver (focus, key taps, window discovery)."""

    def __init__(self, display: str):
        self.display_name = display
        x11 = ctypes.CDLL(ctypes.util.find_library("X11"))
        xtst = ctypes.CDLL(ctypes.util.find_library("Xtst"))
        self.x11, self.xtst = x11, xtst

        x11.XOpenDisplay.restype = ctypes.c_void_p
        x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
        x11.XDefaultRootWindow.restype = ctypes.c_ulong
        x11.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
        x11.XQueryTree.argtypes = [
            ctypes.c_void_p, ctypes.c_ulong,
            ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_ulong),
            ctypes.POINTER(ctypes.POINTER(ctypes.c_ulong)),
            ctypes.POINTER(ctypes.c_uint),
        ]
        x11.XFetchName.argtypes = [
            ctypes.c_void_p, ctypes.c_ulong, ctypes.POINTER(ctypes.c_char_p)
        ]
        x11.XSetInputFocus.argtypes = [
            ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_ulong
        ]
        x11.XStringToKeysym.restype = ctypes.c_ulong
        x11.XStringToKeysym.argtypes = [ctypes.c_char_p]
        x11.XKeysymToKeycode.restype = ctypes.c_ubyte
        x11.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
        x11.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]
        xtst.XTestFakeKeyEvent.argtypes = [
            ctypes.c_void_p, ctypes.c_uint, ctypes.c_int, ctypes.c_ulong
        ]

        self.disp = x11.XOpenDisplay(display.encode())
        if not self.disp:
            raise CaptureError(f"cannot open X display {display}")
        self.root = x11.XDefaultRootWindow(self.disp)

    def _children(self, window):
        root_ret = ctypes.c_ulong()
        parent_ret = ctypes.c_ulong()
        kids = ctypes.POINTER(ctypes.c_ulong)()
        count = ctypes.c_uint()
        if not self.x11.XQueryTree(
                self.disp, window, ctypes.byref(root_ret),
                ctypes.byref(parent_ret), ctypes.byref(kids),
                ctypes.byref(count)):
            return []
        return [kids[i] for i in range(count.value)]

    def find_window(self, substring: str):
        stack = list(self._children(self.root))
        while stack:
            win = stack.pop()
            name = ctypes.c_char_p()
            self.x11.XFetchName(self.disp, win, ctypes.byref(name))
            text = name.value.decode("latin-1") if name.value else ""
            if substring.lower() in text.lower():
                return win
            stack.extend(self._children(win))
        return None

    def focus(self, window):
        self.x11.XSetInputFocus(self.disp, window, 2, 0)
        self.x11.XSync(self.disp, 0)

    def keycode(self, name: str) -> int:
        keysym = self.x11.XStringToKeysym(name.encode())
        if not keysym:
            raise CaptureError(f"unknown keysym {name!r}")
        code = self.x11.XKeysymToKeycode(self.disp, keysym)
        if not code:
            raise CaptureError(f"no keycode for {name!r}")
        return code

    def tap(self, name: str, delay: float = 0.12):
        code = self.keycode(name)
        self.xtst.XTestFakeKeyEvent(self.disp, code, 1, 0)
        self.x11.XSync(self.disp, 0)
        time.sleep(0.05)
        self.xtst.XTestFakeKeyEvent(self.disp, code, 0, 0)
        self.x11.XSync(self.disp, 0)
        time.sleep(delay)

    def chord(self, mods, name, delay=0.5):
        codes = [self.keycode(m) for m in mods] + [self.keycode(name)]
        for code in codes[:-1]:
            self.xtst.XTestFakeKeyEvent(self.disp, code, 1, 0)
        self.x11.XSync(self.disp, 0)
        time.sleep(0.05)
        self.xtst.XTestFakeKeyEvent(self.disp, codes[-1], 1, 0)
        self.x11.XSync(self.disp, 0)
        time.sleep(0.05)
        self.xtst.XTestFakeKeyEvent(self.disp, codes[-1], 0, 0)
        self.x11.XSync(self.disp, 0)
        for code in reversed(codes[:-1]):
            self.xtst.XTestFakeKeyEvent(self.disp, code, 0, 0)
        self.x11.XSync(self.disp, 0)
        time.sleep(delay)


# --------------------------------------------------------------------------
# Screen sampling and native screenshots


def sample_screen(env) -> np.ndarray:
    out = subprocess.check_output(
        ["import", "-window", "root", "png:-"],
        env=env, stderr=subprocess.DEVNULL)
    image = Image.open(io.BytesIO(out)).convert("RGB")
    return np.asarray(image)[0:200, 0:320]


def screen_stats(image: np.ndarray):
    rgb = image.astype(int)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    colored = ((abs(r - g) > 20) | (abs(g - b) > 20) | (abs(r - b) > 20))
    white = np.all(image == 170, axis=2)
    return int(colored.sum()), int(white.sum())


def is_city_screen(image: np.ndarray) -> bool:
    colored, _ = screen_stats(image)
    return colored > 3000


def is_title_screen(image: np.ndarray) -> bool:
    """True title/credits screen (logo plus the magenta globe at the bottom).

    The intro attract loop shows other screens with magenta artwork; the globe
    band (rows 148-199) is what identifies the title.
    """
    _, white = screen_stats(image)
    magenta = np.all(image == (170, 0, 170), axis=2)
    copyright_band = int(np.all(image[118:130] == 170, axis=2).sum())
    return (magenta.sum() > 800 and white > 1500
            and copyright_band > 150 and magenta[148:200].sum() > 1000)


def wait_change(before: np.ndarray, env, timeout: float = 20.0):
    deadline = time.time() + timeout
    image = before
    while time.time() < deadline:
        image = sample_screen(env)
        if not np.array_equal(image, before):
            return image
        time.sleep(0.2)
    return image


def wait_stable(env, timeout: float = 25.0, samples: int = 4,
                interval: float = 0.3):
    deadline = time.time() + timeout
    previous = None
    same = 0
    image = None
    while time.time() < deadline:
        image = sample_screen(env)
        digest = image.tobytes()
        if digest == previous:
            same += 1
            if same >= samples:
                return image
        else:
            previous = digest
            same = 0
        time.sleep(interval)
    return image


def wait_until(predicate, env, timeout: float, interval: float = 0.3):
    deadline = time.time() + timeout
    image = None
    while time.time() < deadline:
        image = sample_screen(env)
        if predicate(image):
            return image
        time.sleep(interval)
    return image


def native_screenshot(xinput: X11Input, captures_dir: Path, target: Path):
    """Save a DOSBox native screenshot (Ctrl+F5) and copy it to ``target``."""
    before = set(captures_dir.glob("carmen_*.png"))
    xinput.chord(["Control_L"], "F5", delay=0.5)
    deadline = time.time() + 5.0
    newest = None
    while time.time() < deadline:
        pngs = [p for p in captures_dir.glob("carmen_*.png")
                if p not in before and p.stat().st_size > 0]
        if pngs:
            newest = max(pngs, key=lambda p: p.name)
            break
        time.sleep(0.1)
    if newest is None:
        raise CaptureError("DOSBox did not produce a screenshot")
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(newest, target)
    return target


# --------------------------------------------------------------------------
# Display / DOSBox lifecycle


def start_xvfb(display: str, log_path: Path):
    proc = subprocess.Popen(
        ["Xvfb", display, "-screen", "0", "640x400x24", "-nolisten", "tcp"],
        stdout=log_path.open("w"), stderr=subprocess.STDOUT,
        stdin=subprocess.DEVNULL)
    x11 = ctypes.CDLL(ctypes.util.find_library("X11"))
    x11.XOpenDisplay.restype = ctypes.c_void_p
    x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
    x11.XCloseDisplay.argtypes = [ctypes.c_void_p]
    deadline = time.time() + 10.0
    while time.time() < deadline:
        handle = x11.XOpenDisplay(display.encode())
        if handle:
            x11.XCloseDisplay(handle)
            return proc
        if proc.poll() is not None:
            raise CaptureError(f"Xvfb failed to start on {display}")
        time.sleep(0.1)
    stop_process(proc)
    raise CaptureError(f"Xvfb did not become ready on {display}")


def stop_process(proc):
    if proc is None or proc.poll() is not None:
        return
    try:
        proc.terminate()
        proc.wait(timeout=5)
    except Exception:
        try:
            proc.kill()
        except Exception:
            pass


def tool_version():
    versions = {
        "python": sys.version.split()[0],
        "pillow": _module_version("PIL"),
        "numpy": _module_version("numpy"),
        "dosbox": _first_line(["dosbox", "-version"], fallback="unknown"),
        "imagemagick": _first_line(["import", "-version"], fallback="unknown"),
        "xvfb_package": _pacman_version("xorg-server-xvfb"),
        "dosbox_package": _pacman_version("dosbox"),
        "imagemagick_package": _pacman_version("imagemagick"),
        "libX11": ctypes.util.find_library("X11") or "unknown",
        "libXtst": ctypes.util.find_library("Xtst") or "unknown",
        "os": platform.platform(),
    }
    return versions


def _module_version(name):
    module = __import__(name)
    return getattr(module, "__version__", "unknown")


def _first_line(command, fallback):
    try:
        out = subprocess.check_output(command, stderr=subprocess.STDOUT, text=True)
        return out.strip().splitlines()[0]
    except Exception:
        return fallback


def _pacman_version(package):
    try:
        out = subprocess.check_output(["pacman", "-Q", package], text=True)
        return out.strip()
    except Exception:
        return "unknown"


# --------------------------------------------------------------------------
# Capture flow


def run_flow(xinput: X11Input, env, run_dir: Path, save_dir: Path):
    """One full deterministic flow; returns {name: path} for saved images."""
    captures_dir = run_dir / "native"
    captures_dir.mkdir(parents=True, exist_ok=True)
    config_path = run_dir / "dosbox.conf"
    config_path.write_text(DOSBOX_CONFIG_TEMPLATE.format(
        captures=captures_dir, wiwics=WIWICS))

    images = {}

    def save(name):
        target = save_dir / f"{name}.png"
        native_screenshot(xinput, captures_dir, target)
        images[name] = target
        print(f"  saved {name}.png")

    log_handle = (run_dir / "dosbox.log").open("w")
    proc = subprocess.Popen(
        ["dosbox", "-conf", str(config_path)],
        stdout=log_handle, stderr=subprocess.STDOUT,
        stdin=subprocess.DEVNULL, env=env)
    try:
        window = None
        deadline = time.time() + 25.0
        while time.time() < deadline:
            window = xinput.find_window("DOSBox")
            if window:
                break
            time.sleep(0.2)
        if not window:
            raise CaptureError("DOSBox window not found")
        time.sleep(0.5)
        xinput.focus(window)

        print("  waiting for title screen ...")
        image = wait_until(is_title_screen, env, timeout=90.0)
        if not is_title_screen(image):
            raise CaptureError("title screen not detected")
        image = wait_stable(env)
        save("title")

        xinput.tap("space")
        image = wait_change(image, env)
        image = wait_stable(env)
        save("signon")

        for char in DETECTIVE_NAME:
            xinput.tap(char, delay=0.12)
        image = wait_stable(env)
        save("signon_typed")

        xinput.tap("Return")
        image = wait_change(image, env)
        image = wait_stable(env)
        save("signon_identified")

        xinput.tap("Return")
        image = wait_change(image, env)
        image = wait_stable(env)
        save("assignment")

        spaces = 0
        for _ in range(10):
            xinput.tap("space")
            spaces += 1
            image = wait_change(image, env)
            image = wait_stable(env)
            if is_city_screen(image):
                break
        else:
            raise CaptureError("city screen not reached")
        save("city")

        xinput.tap("Return")
        image = wait_change(image, env)
        image = wait_stable(env)
        save("city_connections")

        xinput.tap("Return")
        image = wait_change(image, env)
        image = wait_stable(env)

        xinput.tap("Down")
        xinput.tap("Return")
        image = wait_change(image, env)
        image = wait_stable(env)

        for _ in range(3):
            xinput.tap("Down")
        xinput.tap("Return")
        image = wait_until(is_city_screen, env, timeout=35.0)
        image = wait_stable(env)
        if not is_city_screen(image):
            raise CaptureError("destination city screen not reached")
        save("city_destination4")
    finally:
        stop_process(proc)
        log_handle.close()
    return images, {
        "spaces_to_city": spaces,
        "destination_selected": 4,
    }


# --------------------------------------------------------------------------
# Manifest


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def build_manifest(out_dir: Path, run_hashes, command, display, config_text,
                   started_utc, observed=None):
    versions = tool_version()
    hashes = run_hashes[0]
    captures = []
    for name in SCREEN_ORDER:
        path = out_dir / f"{name}.png"
        info = SCREEN_INFO[name]
        captures.append({
            "file": f"{name}.png",
            "sha256": sha256_file(path),
            "bytes": path.stat().st_size,
            "screen": info["screen"],
            "state": info["state"],
            "provenance": {
                "method": "DOSBox 0.74-3 native screenshot (Ctrl+F5), "
                          "320x200 CGA framebuffer",
                "flow": "tools/capture_dosbox_1986.py deterministic flow",
                "input_sequence": INPUT_SEQUENCE,
                "dosbox_config": config_text,
                "environment": versions,
            },
            "runs": [
                {"run": index + 1, "sha256": run_hashes[index].get(name),
                 "identical_to_run_1":
                     run_hashes[index].get(name) == hashes.get(name)}
                for index in range(len(run_hashes))
            ],
        })
    identical = all(
        len({run.get(name) for run in run_hashes}) == 1
        for name in SCREEN_ORDER)
    return {
        "format": "carmen-sandiego-1986-dosbox-captures",
        "format_version": 1,
        "generated_at_utc": started_utc,
        "generator": "tools/capture_dosbox_1986.py",
        "command": command,
        "display": display,
        "dosbox_config": config_text,
        "captures_path_note": (
            "The captures= path in dosbox_config is the tool's temporary run "
            "directory; the completed images are copied to this manifest's "
            "directory.  The path differs on every invocation and is not part "
            "of the reproducible state."
        ),
        "input_sequence": INPUT_SEQUENCE,
        "detective_name_typed": DETECTIVE_NAME,
        "detective_name_displayed": DETECTIVE_NAME.lower(),
        "documented_run": observed or {},
        "environment": versions,
        "captures": captures,
        "determinism": {
            "runs": len(run_hashes),
            "screens": list(SCREEN_ORDER),
            "identical_across_runs": identical,
            "caveat": (
                "The initial case is drawn from an RNG seeded by the PIT "
                "counter read during start-up, and the travel graph is built "
                "from RNG draws.  On the documented environment (same DOSBox "
                "version, fixed cycles, Xvfb, fixed flow) repeated runs "
                "reproduce the same hashes; a different host timing or DOSBox "
                "build may select a different case/city and change the "
                "RNG-dependent screens."
            ),
        },
    }


# --------------------------------------------------------------------------


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT,
                        help="output directory (default: assets/extracted/1986/captures)")
    parser.add_argument("--display", default=":97",
                        help="private Xvfb display (default: :97)")
    parser.add_argument("--runs", type=int, default=1,
                        help="number of full runs for the determinism check")
    parser.add_argument("--keep-native", action="store_true",
                        help="keep the temporary run directories")
    args = parser.parse_args()

    if not (WIWICS / "CARMEN.EXE").is_file():
        raise SystemExit(f"missing {WIWICS / 'CARMEN.EXE'}")

    out_dir = args.out.resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    started_utc = datetime.datetime.now(datetime.timezone.utc).isoformat()
    command = " ".join([sys.executable, *sys.argv])

    temp_root = Path(tempfile.mkdtemp(prefix="carmen-capture-"))
    xvfb = None
    run_hashes = []
    try:
        xvfb_log = temp_root / "xvfb.log"
        xvfb = start_xvfb(args.display, xvfb_log)
        env = dict(os.environ)
        env["DISPLAY"] = args.display
        env.pop("WAYLAND_DISPLAY", None)
        env["SDL_VIDEODRIVER"] = "x11"
        xinput = X11Input(args.display)

        observed = None
        for run_index in range(args.runs):
            print(f"run {run_index + 1}/{args.runs}")
            run_dir = temp_root / f"run{run_index + 1}"
            run_dir.mkdir()
            save_dir = out_dir if run_index == 0 else run_dir / "shots"
            images, run_observed = run_flow(
                xinput, env, run_dir, save_dir)
            if observed is None:
                observed = run_observed
            hashes = {name: sha256_file(path)
                      for name, path in images.items()}
            run_hashes.append(hashes)
            print("  hashes:")
            for name in SCREEN_ORDER:
                print(f"    {name}: {hashes.get(name)}")

        config_text = (temp_root / "run1" / "dosbox.conf").read_text()
        manifest = build_manifest(
            out_dir, run_hashes, command, args.display, config_text,
            started_utc, observed)
        manifest_path = out_dir / "manifest.json"
        manifest_path.write_text(
            json.dumps(manifest, indent=2, ensure_ascii=False) + "\n")
        print(f"wrote {manifest_path}")
        print("identical across runs:",
              manifest["determinism"]["identical_across_runs"])
    finally:
        stop_process(xvfb)
        if args.keep_native:
            print(f"temporary files kept in {temp_root}")
        else:
            shutil.rmtree(temp_root, ignore_errors=True)


if __name__ == "__main__":
    main()
