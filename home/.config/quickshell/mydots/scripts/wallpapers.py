#!/usr/bin/env python3
"""wallpapers.py — wallpaper picker data: images, folders, saved selection.

Commands (all print JSON):
  state                     current saved folder + wallpaper path + style
  list <folder>             image files in a folder (for the style)
  dirs <folder>             immediate subfolders (for the folder picker)
  save <folder> [path] [style]  remember chosen folder / wallpaper / style
"""
import hashlib
import json
import os
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.parse import quote

HOME = Path.home()
DEFAULT_DIR = HOME / "Documents" / "Wallpapers"
STATE_DIR = Path(os.environ.get("XDG_STATE_HOME") or str(HOME / ".local" / "state")) / "mydots"
STATE_FILE = STATE_DIR / "wallpaper.json"
CACHE_DIR = Path(os.environ.get("XDG_CACHE_HOME") or str(HOME / ".cache")) / "mydots" / "wallpapers"
IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".gif", ".bmp"}
STYLES = {"fan", "louver", "mobile", "carousel"}
DEFAULT_STYLE = "fan"

# Cached picker thumbnails: tiny pre-decoded images so the panel opens
# instantly instead of decoding multi-megapixel originals on every open.
# The fan variant is pre-rounded (alpha corners) so QML needs no mask effect.
FAN_THUMB = (504, 700, 29)   # 2.2x the 228x316 card, baked corner radius
STRIP_THUMB = (440, 280)     # 2x the 220x140 strip card
LAND_THUMB = (560, 360, 24)  # landscape card for Mobile, baked corner radius
THUMB_VERSION = 1
MAGICK = shutil.which("magick") or shutil.which("convert")


def resolve(value):
    return Path(os.path.expanduser(str(value or ""))).resolve(strict=False)


def image_url(path):
    return "file://" + quote(str(path))


def normalize_style(value):
    value = str(value or "").strip()
    return value if value in STYLES else DEFAULT_STYLE


def read_state():
    folder = DEFAULT_DIR
    path = ""
    style = DEFAULT_STYLE
    try:
        data = json.loads(STATE_FILE.read_text())
        if data.get("folder"):
            folder = resolve(data["folder"])
        path = str(data.get("path") or "")
        style = normalize_style(data.get("style"))
    except Exception:
        pass
    if not folder.is_dir():
        folder = DEFAULT_DIR
    return {
        "ok": True,
        "home": str(HOME),
        "folder": str(folder),
        "path": path,
        "style": style,
    }


def write_state(folder, path, style=None):
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    folder = resolve(folder) if folder else DEFAULT_DIR
    payload = {
        "folder": str(folder),
        "path": str(path or ""),
        "style": normalize_style(style),
    }
    STATE_FILE.write_text(json.dumps(payload))
    return {"ok": True, **payload}


def thumb_paths(p):
    st = p.stat()
    raw = f"{p}|{st.st_mtime_ns}|{st.st_size}|{THUMB_VERSION}"
    key = hashlib.sha1(raw.encode()).hexdigest()[:20]
    return (CACHE_DIR / f"{key}_fan.png", CACHE_DIR / f"{key}_strip.jpg",
            CACHE_DIR / f"{key}_land.png")


def _run(cmd):
    try:
        subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL, timeout=30)
        return True
    except Exception:
        return False


def _rounded_cmd(src, out, w, h, r):
    return [MAGICK, "-define", f"jpeg:size={w * 2}x{h * 2}", f"{src}[0]",
            "-auto-orient", "-thumbnail", f"{w}x{h}^", "-gravity", "center",
            "-extent", f"{w}x{h}",
            "(", "-size", f"{w}x{h}", "xc:none", "-fill", "white",
            "-draw", f"roundrectangle 0,0 {w - 1},{h - 1} {r},{r}", ")",
            "-alpha", "off", "-compose", "CopyOpacity", "-composite",
            "-strip", f"PNG32:{out}"]


def _fan_cmd(src, out):
    return _rounded_cmd(src, out, *FAN_THUMB)


def _land_cmd(src, out):
    return _rounded_cmd(src, out, *LAND_THUMB)


def _strip_cmd(src, out):
    w, h = STRIP_THUMB
    return [MAGICK, "-define", f"jpeg:size={w * 2}x{h * 2}", f"{src}[0]",
            "-auto-orient", "-thumbnail", f"{w}x{h}^", "-gravity", "center",
            "-extent", f"{w}x{h}", "-strip", "-quality", "82", f"JPG:{out}"]


def _make_thumb(builder, src, out):
    tmp = out.with_name(out.stem + f".{os.getpid()}.tmp" + out.suffix)
    try:
        if not _run(builder(src, tmp)):
            return False
        os.replace(tmp, out)
        return True
    except OSError:
        return False
    finally:
        try:
            tmp.unlink(missing_ok=True)
        except OSError:
            pass


def build_thumbs(paths):
    """Generate any missing cached thumbnails in parallel (one-time per file)."""
    if not MAGICK or not paths:
        return
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    jobs = []
    for p in paths:
        try:
            fan, strip, land = thumb_paths(p)
        except OSError:
            continue
        if not fan.exists():
            jobs.append((_fan_cmd, p, fan))
        if not strip.exists():
            jobs.append((_strip_cmd, p, strip))
        if not land.exists():
            jobs.append((_land_cmd, p, land))
    if not jobs:
        return
    workers = min(8, max(2, os.cpu_count() or 2))
    with ThreadPoolExecutor(max_workers=workers) as pool:
        list(pool.map(lambda j: _make_thumb(j[0], j[1], j[2]), jobs))


def list_images(folder):
    f = resolve(folder)
    paths = []
    if f.is_dir():
        for p in sorted(f.iterdir(), key=lambda x: x.name.lower()):
            if p.is_file() and p.suffix.lower() in IMAGE_EXTS:
                paths.append(p)
    build_thumbs(paths)
    files = []
    for p in paths:
        try:
            fan, strip, land = thumb_paths(p)
        except OSError:
            fan = strip = land = None
        files.append({
            "name": p.name,
            "path": str(p),
            "url": image_url(p),
            "thumb": image_url(fan) if fan and fan.exists() else "",
            "strip": image_url(strip) if strip and strip.exists() else "",
            "land": image_url(land) if land and land.exists() else "",
        })
    return {
        "ok": f.is_dir(),
        "home": str(HOME),
        "folder": str(f),
        "files": files,
        "count": len(files),
    }


def list_dirs(folder):
    f = resolve(folder)
    dirs = []
    if f.is_dir():
        for p in sorted(f.iterdir(), key=lambda x: x.name.lower()):
            if p.is_dir() and not p.name.startswith("."):
                dirs.append({"name": p.name, "path": str(p)})
    parent = str(f.parent) if f.parent != f else str(f)
    return {
        "ok": f.is_dir(),
        "home": str(HOME),
        "folder": str(f),
        "parent": parent,
        "dirs": dirs,
    }


def cmd_save(args):
    payload = read_state()
    if not args:
        return write_state(payload["folder"], payload["path"], payload["style"])
    folder = resolve(args[0])
    if len(args) > 1:
        path = args[1]
    elif str(folder) == payload["folder"]:
        path = payload["path"]
    else:
        path = ""
    style = args[2] if len(args) > 2 else payload["style"]
    return write_state(folder, path, style)


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else "state"
    rest = args[1:]
    if cmd == "state":
        out = read_state()
    elif cmd == "list":
        out = list_images(rest[0] if rest else read_state()["folder"])
    elif cmd == "dirs":
        out = list_dirs(rest[0] if rest else read_state()["folder"])
    elif cmd == "save":
        out = cmd_save(rest)
    elif cmd == "style":
        payload = read_state()
        style = str(rest[0]).strip() if rest else ""
        if style not in STYLES:
            out = {"ok": False, "error": "unknown style", "style": payload["style"]}
        else:
            out = write_state(payload["folder"], payload["path"], style)
    else:
        out = {"ok": False, "error": f"unknown command {cmd}"}
    sys.stdout.write(json.dumps(out, ensure_ascii=False) + "\n")
    sys.stdout.flush()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
