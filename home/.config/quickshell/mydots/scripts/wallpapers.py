#!/usr/bin/env python3
"""wallpapers.py — wallpaper picker data: images, folders, saved selection.

Commands (all print JSON):
  state                     current saved folder + wallpaper path + style
  list <folder>             image files in a folder (for the style)
  dirs <folder>             immediate subfolders (for the folder picker)
  save <folder> [path] [style]  remember chosen folder / wallpaper / style
"""
import json
import os
import sys
from pathlib import Path
from urllib.parse import quote

HOME = Path.home()
DEFAULT_DIR = HOME / "Documents" / "Wallpapers"
STATE_DIR = Path(os.environ.get("XDG_STATE_HOME") or str(HOME / ".local" / "state")) / "mydots"
STATE_FILE = STATE_DIR / "wallpaper.json"
IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".gif", ".bmp"}
STYLES = {"fan", "carousel"}
DEFAULT_STYLE = "fan"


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


def list_images(folder):
    f = resolve(folder)
    files = []
    if f.is_dir():
        for p in sorted(f.iterdir(), key=lambda x: x.name.lower()):
            if p.is_file() and p.suffix.lower() in IMAGE_EXTS:
                files.append({"name": p.name, "path": str(p), "url": image_url(p)})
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
    else:
        out = {"ok": False, "error": f"unknown command {cmd}"}
    sys.stdout.write(json.dumps(out, ensure_ascii=False) + "\n")
    sys.stdout.flush()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
