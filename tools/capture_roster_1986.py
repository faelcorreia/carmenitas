#!/usr/bin/env python3
"""F30b-1 captures: roster (CTRL-L), Hall of Fame (CTRL-F), CTRL-D menu, and
the sign-on refusal of a 14th record, from the original 1986 CARMEN.EXE under
DOSBox.

Reuses the driver of tools/capture_dosbox_1986.py (XTEST keys, native Ctrl+F5
screenshots, stability waits).  Each scenario starts a fresh DOSBox on a copy
of ``assets/originals/1986/`` placed in the run's temporary directory, so the repository copy
is never written by the game.  Scenarios that need a state the game cannot
reach in one session (a non-empty Hall, a count with two digits, a full roster,
an empty roster) change only the copied DETECTIV.DAT / HALLFAME.DAT, as listed
in FIXTURES; the manifest records every change.

The CTRL-D menu states beyond the initial highlight are captured too: the
empty menu (count 0), the highlight moved to the second row (arrow Down) and
the roster just after ENTER deleted a record (the highlight does not come back
before the menu closes).  ``SOURCE_DATE_EPOCH`` fixes ``generated_at_utc`` when
the manifest itself has to be compared between invocations.

Output: assets/extracted/1986/captures/roster/ (ignored), one PNG per capture plus
manifest.json with SHA-256 per run.  Usage:

    python3 tools/capture_roster_1986.py --runs 2
"""

from __future__ import annotations

import argparse
import datetime
import hashlib
import importlib.util
import json
import os
import shutil
import struct
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WIWICS = ROOT / "assets" / "originals" / "1986"
DEFAULT_OUT = ROOT / "assets" / "extracted" / "1986" / "captures" / "roster"
DISPLAY = ":98"

_spec = importlib.util.spec_from_file_location(
    "cap", str(ROOT / "tools" / "capture_dosbox_1986.py"))
cap = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cap)

# Roster file: word count, then 13 records of 22 bytes (name 20, cases word).
REC_LEN, NAME_LEN, ROSTER_SLOTS = 0x16, 0x14, 13
# Hall file: word count, then 28 names of 20 bytes.
HALL_NAME_LEN = 0x14

SCENARIOS = [
    "hall_empty", "hall_names", "roster_current", "roster_two_digits",
    "roster_long_name", "signon_roster_full", "signon_hall_name",
    "ctrl_d_menu", "ctrl_d_menu_empty", "ctrl_d_menu_move",
    "ctrl_d_menu_after_delete",
]

FIXTURES = {
    "hall_names": "HALLFAME.DAT: count set to 3, names 'gregory', "
                  "'nicholas', 'slayerfan' in slots 0..2",
    "signon_hall_name": "HALLFAME.DAT: count set to 3, names 'test', "
                        "'gregory', 'nicholas' in slots 0..2",
    "roster_two_digits": "DETECTIV.DAT: cases of slot 1 set to 10 and of "
                         "slot 2 set to 12 (names unchanged)",
    "signon_roster_full": "DETECTIV.DAT: count set to 13; slots 11 and 12 "
                          "get the names 'fill12' and 'fill13' with 0 cases",
    "ctrl_d_menu_empty": "DETECTIV.DAT: count set to 0 (empty roster); the "
                         "sign-on registers the typed name (only way into the "
                         "city) and CTRL-D deletes that single record before "
                         "the capture, so the menu opens with count 0",
}


def _roster_bytes(data: bytes, count: int) -> bytearray:
    out = bytearray(data)
    out[0:2] = struct.pack("<H", count)
    return out


def apply_fixture(name: str, wiwics_copy: Path):
    if name in ("hall_names", "hall_with_test"):
        path = wiwics_copy / "HALLFAME.DAT"
        data = bytearray(path.read_bytes())
        names = ([b"gregory", b"nicholas", b"slayerfan"]
                 if name == "hall_names"
                 else [b"test", b"gregory", b"nicholas"])
        data[0:2] = struct.pack("<H", len(names))
        for slot, text in enumerate(names):
            off = 2 + slot * HALL_NAME_LEN
            data[off:off + HALL_NAME_LEN] = text.ljust(HALL_NAME_LEN, b"\0")
        path.write_bytes(bytes(data))
    elif name == "roster_two_digits":
        path = wiwics_copy / "DETECTIV.DAT"
        data = bytearray(path.read_bytes())
        for slot, cases in ((1, 10), (2, 12)):
            off = 2 + slot * REC_LEN + NAME_LEN
            data[off:off + 2] = struct.pack("<H", cases)
        path.write_bytes(bytes(data))
    elif name == "ctrl_d_menu_empty":
        path = wiwics_copy / "DETECTIV.DAT"
        path.write_bytes(bytes(_roster_bytes(path.read_bytes(), 0)))
    elif name == "signon_roster_full":
        path = wiwics_copy / "DETECTIV.DAT"
        data = _roster_bytes(path.read_bytes(), ROSTER_SLOTS)
        for slot, text in ((11, b"fill12"), (12, b"fill13")):
            off = 2 + slot * REC_LEN
            data[off:off + REC_LEN] = b"\0" * REC_LEN
            data[off:off + len(text)] = text
        path.write_bytes(bytes(data))


def start_dosbox(xinput, env, run_dir: Path, fixture: str | None):
    wiwics_copy = run_dir / "wiwics"
    shutil.copytree(WIWICS, wiwics_copy)
    if fixture:
        apply_fixture(fixture, wiwics_copy)
    captures = run_dir / "native"
    captures.mkdir(parents=True, exist_ok=True)
    conf = run_dir / "dosbox.conf"
    conf.write_text(cap.DOSBOX_CONFIG_TEMPLATE.format(
        captures=captures, wiwics=wiwics_copy))
    proc = cap.subprocess.Popen(
        ["dosbox", "-conf", str(conf)],
        stdout=(run_dir / "dosbox.log").open("w"),
        stderr=cap.subprocess.STDOUT, stdin=cap.subprocess.DEVNULL, env=env)
    window = None
    for _ in range(125):
        window = xinput.find_window("DOSBox")
        if window:
            break
        cap.time.sleep(0.2)
    if not window:
        cap.stop_process(proc)
        raise cap.CaptureError("DOSBox window not found")
    cap.time.sleep(1.0)
    xinput.focus(window)
    image = cap.wait_until(cap.is_title_screen, env, timeout=90.0)
    if not cap.is_title_screen(image):
        cap.stop_process(proc)
        raise cap.CaptureError("title screen not detected")
    image = cap.wait_stable(env)
    return proc, captures, image


def save(captures: Path, save_dir: Path, name: str, out: dict):
    target = save_dir / f"{name}.png"
    cap.native_screenshot(XINPUT[0], captures, target)
    out[name] = target
    print(f"  saved {name}.png")


XINPUT = [None]


def advance_to_city(xinput, env, image):
    """Space through the assignment pages until the city screen shows."""
    for _ in range(10):
        xinput.tap("space")
        image = cap.wait_change(image, env)
        image = cap.wait_stable(env)
        if cap.is_city_screen(image):
            return image
    raise cap.CaptureError("city screen not reached")


def to_city(xinput, env, captures, save_dir, out, name_keys="TEST"):
    """Title -> sign-on with an existing name -> assignment -> city."""
    image = cap.sample_screen(env)
    xinput.tap("space")
    image = cap.wait_change(image, env)
    image = cap.wait_stable(env)
    for char in name_keys:
        xinput.tap(char, delay=0.12)
    image = cap.wait_stable(env)
    xinput.tap("Return")
    image = cap.wait_change(image, env)
    image = cap.wait_stable(env)
    xinput.tap("Return")
    image = cap.wait_change(image, env)
    image = cap.wait_stable(env)
    return advance_to_city(xinput, env, image)


def to_city_new_name(xinput, env, name_keys="TEST"):
    """Title -> sign-on with a name the roster does not have -> Y -> city.

    An empty roster has no name to load, so the sign-on always registers the
    typed one; ``Y`` + Return accepts it, the welcome pages follow.
    """
    image = cap.sample_screen(env)
    xinput.tap("space")
    image = cap.wait_change(image, env)
    image = cap.wait_stable(env)
    for char in name_keys:
        xinput.tap(char, delay=0.12)
    image = cap.wait_stable(env)
    xinput.tap("Return")
    image = cap.wait_change(image, env)
    image = cap.wait_stable(env)
    xinput.chord(["Shift_L"], "y", delay=0.3)
    image = cap.wait_change(image, env)
    image = cap.wait_stable(env)
    xinput.tap("Return")
    image = cap.wait_change(image, env)
    image = cap.wait_stable(env)
    return advance_to_city(xinput, env, image)


def open_ctrl_d_menu(xinput, env, image):
    """Ctrl-D on the city screen; returns the menu's still frame."""
    xinput.chord(["Control_L"], "d", delay=0.5)
    image = cap.wait_change(image, env)
    return cap.wait_stable(env)


def is_ctrl_d_menu_after_delete(image) -> bool:
    """Menu frame just after a delete: roster redrawn, no highlight bar.

    The record that moved off the last row leaves the band of the 11th row
    (cap-top 36 + 11*10 = 146) empty.  The highlight bar covers a whole band
    with grey, so the band check rejects the blink phases too; the city
    screen is rejected by its colour.  The title band tells the restored
    (blank) frame of the redraw apart from the roster, and the 10th row band
    (cap-top 36 + 11*9 = 135) is drawn last, so its ink means the redraw is
    complete.
    """
    if cap.is_city_screen(image):
        return False
    title = image[4:18, 20:300].any()
    tenth_row = image[135:143, 20:300].any()
    last_row = image[146:153, 20:300].any()
    return bool(title) and bool(tenth_row) and not last_row


def saved_capture(path: Path):
    """A saved PNG in the array shape the screen checks use (PIL/numpy are
    the reused driver's dependencies)."""
    return cap.np.asarray(cap.Image.open(path).convert("RGB"))[0:200, 0:320]


def scenario_city(name, xinput, env, run_dir, save_dir, out, fixture):
    proc, captures, _ = start_dosbox(xinput, env, run_dir, fixture)
    try:
        image = to_city(xinput, env, captures, save_dir, out)
        if name == "hall_empty" or name == "hall_names":
            xinput.chord(["Control_L"], "f", delay=0.5)
            image = cap.wait_change(image, env)
            image = cap.wait_stable(env)
            save(captures, save_dir, name, out)
        elif name in ("roster_current", "roster_two_digits"):
            xinput.chord(["Control_L"], "l", delay=0.5)
            image = cap.wait_change(image, env)
            image = cap.wait_stable(env)
            save(captures, save_dir, name, out)
        elif name == "ctrl_d_menu":
            open_ctrl_d_menu(xinput, env, image)
            save(captures, save_dir, name, out)
        elif name == "ctrl_d_menu_move":
            image = open_ctrl_d_menu(xinput, env, image)
            # One down arrow: the highlight moves to the second record
            # (0x234dc, AH=0x50); the roster itself is not redrawn.
            xinput.tap("Down")
            image = cap.wait_change(image, env)
            image = cap.wait_stable(env)
            save(captures, save_dir, name, out)
        elif name == "ctrl_d_menu_after_delete":
            image = open_ctrl_d_menu(xinput, env, image)
            # ENTER blinks the highlight six times (0x225b4) and then
            # redraws the roster without it; the menu closes after a short
            # delay (0x211b6, 0x48 ticks), so the redrawn frame is detected
            # and captured at once, and the saved PNG is checked afterwards.
            # The restore before the redraw (0x211a4) brings back a blank
            # page, so the ENTER/ESC footer is not on screen in this state.
            xinput.tap("Return")
            image = cap.wait_until(is_ctrl_d_menu_after_delete, env,
                                   timeout=10.0, interval=0.05)
            if not is_ctrl_d_menu_after_delete(image):
                raise cap.CaptureError("delete frame not detected")
            save(captures, save_dir, name, out)
            if not is_ctrl_d_menu_after_delete(saved_capture(out[name])):
                raise cap.CaptureError("delete frame not in the capture")
    finally:
        cap.stop_process(proc)


def scenario_ctrl_d_empty(name, xinput, env, run_dir, save_dir, out, fixture):
    """CTRL-D menu with count 0.

    An empty DETECTIV.DAT has no name to sign on with, so the typed name is
    registered (that is the only way into the city) and deleted again through
    the menu; the second Ctrl-D then opens the menu with count 0.
    """
    proc, captures, _ = start_dosbox(xinput, env, run_dir, fixture)
    try:
        image = to_city_new_name(xinput, env)
        image = open_ctrl_d_menu(xinput, env, image)
        xinput.tap("Return")
        image = cap.wait_until(cap.is_city_screen, env, timeout=30.0)
        if not cap.is_city_screen(image):
            raise cap.CaptureError("CTRL-D menu did not return to the city")
        image = cap.wait_stable(env)
        image = open_ctrl_d_menu(xinput, env, image)
        save(captures, save_dir, name, out)
    finally:
        cap.stop_process(proc)


SCENARIO_FIXTURE = {
    "hall_empty": None,
    "hall_names": "hall_names",
    "roster_current": None,
    "roster_two_digits": "roster_two_digits",
    "ctrl_d_menu": None,
    "ctrl_d_menu_empty": "ctrl_d_menu_empty",
    "ctrl_d_menu_move": None,
    "ctrl_d_menu_after_delete": None,
}


LONG_NAME = "abcdefghijklmnopqrs"  # 19 letters: the longest name that
# still leaves the NUL of the 20-byte field free (the input limit is not
# probed here; see reference/screens-1986.md 9.11).


def scenario_new_name(name, xinput, env, run_dir, save_dir, out, fixture,
                      tail):
    """Sign-on with a name that is not in the roster, answered with Y.

    ``tail`` is "city" (finish the flow and capture CTRL-L on the city screen)
    or "refusal" (stop on the screen that follows the Y answer).
    """
    proc, captures, _ = start_dosbox(xinput, env, run_dir, fixture)
    try:
        image = cap.sample_screen(env)
        xinput.tap("space")
        image = cap.wait_change(image, env)
        image = cap.wait_stable(env)
        for char in name:
            xinput.tap(char, delay=0.12)
        image = cap.wait_stable(env)
        xinput.tap("Return")
        image = cap.wait_change(image, env)
        image = cap.wait_stable(env)
        save(captures, save_dir, f"{tail}_prompt_new", out)
        xinput.chord(["Shift_L"], "y", delay=0.3)
        image = cap.wait_change(image, env)
        image = cap.wait_stable(env)
        xinput.tap("Return")
        image = cap.wait_change(image, env)
        image = cap.wait_stable(env)
        if tail == "refusal":
            save(captures, save_dir, "signon_roster_full", out)
            return
        save(captures, save_dir, "signon_created", out)
        xinput.tap("Return")
        image = cap.wait_change(image, env)
        image = cap.wait_stable(env)
        for _ in range(10):
            xinput.tap("space")
            image = cap.wait_change(image, env)
            image = cap.wait_stable(env)
            if cap.is_city_screen(image):
                break
        else:
            raise cap.CaptureError("city screen not reached")
        xinput.chord(["Control_L"], "l", delay=0.5)
        image = cap.wait_change(image, env)
        image = cap.wait_stable(env)
        save(captures, save_dir, "roster_long_name", out)
    finally:
        cap.stop_process(proc)


def run_flow(xinput, env, temp_root: Path, save_dir: Path, scenario: str):
    run_dir = Path(tempfile.mkdtemp(prefix=f"{scenario}-", dir=temp_root))
    out = {}
    if scenario == "roster_long_name":
        scenario_new_name(LONG_NAME, xinput, env, run_dir, save_dir, out,
                          None, "city")
    elif scenario == "signon_roster_full":
        scenario_new_name("newcomer", xinput, env, run_dir, save_dir, out,
                          "signon_roster_full", "refusal")
    elif scenario == "ctrl_d_menu_empty":
        scenario_ctrl_d_empty(scenario, xinput, env, run_dir, save_dir, out,
                              SCENARIO_FIXTURE[scenario])
    elif scenario == "signon_hall_name":
        proc, captures, _ = start_dosbox(xinput, env, run_dir,
                                         "hall_with_test")
        try:
            image = cap.sample_screen(env)
            xinput.tap("space")
            image = cap.wait_change(image, env)
            image = cap.wait_stable(env)
            for char in "TEST":
                xinput.tap(char, delay=0.12)
            image = cap.wait_stable(env)
            xinput.tap("Return")
            image = cap.wait_change(image, env)
            image = cap.wait_stable(env)
            save(captures, save_dir, "signon_hall_name", out)
        finally:
            cap.stop_process(proc)
    else:
        scenario_city(scenario, xinput, env, run_dir, save_dir, out,
                      SCENARIO_FIXTURE[scenario])
    return out


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def wiwics_digest() -> dict:
    return {p.name: sha256_file(p) for p in sorted(WIWICS.iterdir())
            if p.is_file()}


XERROR_HANDLER = []


def _ignore_x_error(display, event):
    """A DOSBox window can close while the window tree is being walked; the
    default Xlib handler would end the process, so the error is ignored and
    find_window simply does not see that window."""
    return 0


def install_x_error_handler():
    import ctypes
    import ctypes.util
    handler_type = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_void_p,
                                    ctypes.c_void_p)
    handler = handler_type(_ignore_x_error)
    XERROR_HANDLER.append(handler)
    x11 = ctypes.CDLL(ctypes.util.find_library("X11"))
    x11.XSetErrorHandler.restype = ctypes.c_void_p
    x11.XSetErrorHandler.argtypes = [handler_type]
    x11.XSetErrorHandler(handler)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--runs", type=int, default=1)
    parser.add_argument("--only", nargs="*", default=None)
    args = parser.parse_args()

    if not (WIWICS / "CARMEN.EXE").is_file():
        raise SystemExit(f"missing {WIWICS / 'CARMEN.EXE'}")
    out_dir = args.out.resolve()
    out_dir.mkdir(parents=True, exist_ok=True)
    scenarios = args.only or SCENARIOS
    epoch = os.environ.get("SOURCE_DATE_EPOCH")
    if epoch:
        # Deterministic manifest for reproducibility checks: the timestamp
        # comes from the standard SOURCE_DATE_EPOCH knob.
        started = datetime.datetime.fromtimestamp(
            int(epoch), datetime.timezone.utc).isoformat()
    else:
        started = datetime.datetime.now(
            datetime.timezone.utc).isoformat()
    before = wiwics_digest()

    temp_root = Path(tempfile.mkdtemp(prefix="roster-capture-"))
    xvfb = cap.start_xvfb(DISPLAY, temp_root / "xvfb.log")
    results: dict[str, list[dict]] = {}
    scenario_of: dict[str, str] = {}
    try:
        env = dict(os.environ)
        env["DISPLAY"] = DISPLAY
        env.pop("WAYLAND_DISPLAY", None)
        env["SDL_VIDEODRIVER"] = "x11"
        install_x_error_handler()
        xinput = cap.X11Input(DISPLAY)
        XINPUT[0] = xinput
        for run_index in range(args.runs):
            save_dir = out_dir if run_index == 0 else temp_root / f"r{run_index+1}"
            save_dir.mkdir(parents=True, exist_ok=True)
            for scenario in scenarios:
                print(f"run {run_index + 1}/{args.runs} {scenario}")
                images = None
                for attempt in range(1, 4):
                    try:
                        images = run_flow(xinput, env, temp_root, save_dir,
                                          scenario)
                        break
                    except cap.CaptureError as exc:
                        print(f"  attempt {attempt} failed: {exc}")
                if images is None:
                    raise cap.CaptureError(f"{scenario}: 3 attempts failed")
                for name, path in images.items():
                    scenario_of[name] = scenario
                    results.setdefault(name, []).append(sha256_file(path))
    finally:
        cap.stop_process(xvfb)
        after = wiwics_digest()
        shutil.rmtree(temp_root, ignore_errors=True)

    captures = []
    for name in sorted(results):
        hashes = results[name]
        scenario = scenario_of[name]
        captures.append({
            "file": f"{name}.png",
            "scenario": scenario,
            "sha256": sha256_file(out_dir / f"{name}.png"),
            "fixture": FIXTURES.get(scenario, "none (copy of assets/originals/1986/ as shipped)"),
            "runs": [{"run": i + 1, "sha256": h} for i, h in enumerate(hashes)],
            "identical_across_runs": len(set(hashes)) == 1,
        })
    manifest = {
        "format": "carmen-sandiego-1986-roster-captures",
        "format_version": 1,
        "generated_at_utc": started,
        "generator": "tools/capture_roster_1986.py",
        "command": " ".join([sys.executable, *sys.argv]),
        "display": DISPLAY,
        "dosbox_config_template": cap.DOSBOX_CONFIG_TEMPLATE,
        "environment": cap.tool_version(),
        "wiwics_unchanged": before == after,
        "captures": captures,
    }
    (out_dir / "manifest.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n")
    print(f"wrote {out_dir / 'manifest.json'}")
    print("wiwics unchanged:", before == after)


if __name__ == "__main__":
    main()
