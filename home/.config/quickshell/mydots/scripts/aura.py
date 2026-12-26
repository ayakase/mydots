#!/usr/bin/env python3
"""aura.py — ASUS Aura keyboard lighting helper.

Reads state from asusd's D-Bus Aura interface and applies changes through
asusctl (the supported owner of the Aura device while asusd runs).

CLI:
    aura.py status
    aura.py apply <mode-id> <colour1> <colour2> <speed> <direction>
"""
import json
import re
import subprocess
import sys

BUS = "xyz.ljones.Asusd"
IFACE = "xyz.ljones.Aura"

MODE_KEYS = {
    0: "static",
    1: "breathe",
    2: "cycle",
    3: "wave",
    10: "pulse",
}

SPEED_MAP = {
    "slow": "low",
    "low": "low",
    "med": "med",
    "medium": "med",
    "fast": "high",
    "high": "high",
}

DIRECTIONS = ("up", "down", "left", "right")


def run(cmd, timeout=5):
    try:
        return subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=timeout,
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        return subprocess.CompletedProcess(cmd, 1, "", str(exc))


def norm_speed(value):
    return SPEED_MAP.get(str(value).strip().lower(), "med")


def norm_direction(value):
    v = str(value).strip().lower()
    return v if v in DIRECTIONS else "right"


def norm_hex(value):
    v = str(value).strip().lstrip("#").lower()
    if not re.fullmatch(r"[0-9a-f]{6}", v):
        return "ffffff"
    return v


def rgb_hex(rgb):
    try:
        r, g, b = (max(0, min(255, int(x))) for x in rgb[:3])
    except Exception:
        return "#ffffff"
    return "#%02x%02x%02x" % (r, g, b)


def aura_path():
    r = run(["busctl", "--system", "tree", BUS])
    if r.returncode != 0:
        return None
    paths = re.findall(r"/xyz/ljones/aura/[A-Za-z0-9_.-]+", r.stdout)
    return max(paths, key=len) if paths else None


def get_prop(path, prop):
    r = run(["busctl", "--system", "--json=short", "get-property", BUS, path, IFACE, prop])
    if r.returncode != 0:
        raise RuntimeError(r.stderr.strip() or "busctl failed")
    payload = json.loads(r.stdout)
    return payload.get("data")


def status():
    path = aura_path()
    if not path:
        return {"available": False}
    try:
        mode = int(get_prop(path, "LedMode"))
        data = get_prop(path, "LedModeData")
        brightness = int(get_prop(path, "Brightness"))
        supported = get_prop(path, "SupportedBasicModes")
    except Exception:
        return {"available": False}

    if not isinstance(data, list) or len(data) < 6:
        return {"available": False}

    return {
        "available": True,
        "mode": mode,
        "modeKey": MODE_KEYS.get(mode, "static"),
        "colour1": rgb_hex(data[2]),
        "colour2": rgb_hex(data[3]),
        "speed": norm_speed(data[4]),
        "direction": norm_direction(data[5]),
        "brightness": brightness,
        "supportedModes": [int(x) for x in (supported or [])],
    }


def apply(args):
    if len(args) < 5:
        return {"available": False, "ok": False, "error": "missing arguments"}
    try:
        mode = int(args[0])
    except ValueError:
        return {"available": False, "ok": False, "error": "bad mode"}
    colour1 = norm_hex(args[1])
    colour2 = norm_hex(args[2])
    speed = norm_speed(args[3])
    direction = norm_direction(args[4])
    key = MODE_KEYS.get(mode)
    if key is None:
        return {"available": False, "ok": False, "error": "unsupported mode"}

    base = ["asusctl", "aura", "effect"]
    if key == "static":
        cmd = base + ["static", "-c", colour1]
    elif key == "breathe":
        cmd = base + ["breathe", "--colour", colour1, "--colour2", colour2,
                       "--speed", speed]
    elif key == "cycle":
        cmd = base + ["rainbow-cycle", "--speed", speed]
    elif key == "wave":
        cmd = base + ["rainbow-wave", "--direction", direction, "--speed", speed]
    else:
        cmd = base + ["pulse", "-c", colour1]

    before = status()
    before_brightness = int(before.get("brightness", -1)) if before.get("available") else -1

    r = run(cmd, timeout=6)
    result = status()
    if r.returncode == 0 and 0 <= before_brightness <= 3 and result.get("available") \
            and int(result.get("brightness", -1)) != before_brightness:
        # aura effect commands can fall back to asusd's saved brightness; keep
        # the level chosen from the System tab (brightnessctl writes sysfs only).
        level = ("off", "low", "med", "high")[before_brightness]
        run(["asusctl", "leds", "set", level], timeout=4)
        result = status()
    result["ok"] = r.returncode == 0
    if r.returncode != 0:
        result["error"] = (r.stderr or r.stdout or "").strip()
    return result


def main():
    if len(sys.argv) < 2:
        print(json.dumps({"available": False, "error": "usage"}))
        return 1
    cmd = sys.argv[1]
    if cmd == "status":
        print(json.dumps(status()))
        return 0
    if cmd == "apply":
        result = apply(sys.argv[2:])
        print(json.dumps(result))
        return 0 if result.get("ok") else 1
    print(json.dumps({"available": False, "error": "unknown command"}))
    return 1


if __name__ == "__main__":
    sys.exit(main())
