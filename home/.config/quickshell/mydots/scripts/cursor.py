#!/usr/bin/env python3
"""cursor.py — global cursor theme/size/Hyprland options + Windows import.

All commands print one JSON object and exit 0.

  cursor.py state
      installed XCursor/Hyprcursor themes, active theme/size/options
  cursor.py set '<json>'
      {"theme": "...", "size": 24, "options": {
          "hide_on_key_press": false,
          "inactive_timeout": 0.0,
          "enable_hyprcursor": true}}
      validates, persists into ~/.config/hypr/hyprland.lua (XCURSOR_THEME,
      XCURSOR_SIZE, HYPRCURSOR_SIZE + a managed hl.config cursor block) and
      applies live with `hyprctl eval` + `hyprctl setcursor`.
  cursor.py reset
      reset to Bibata-Modern-Ice, 24 px, default options
  cursor.py sources
      find cursor archives/folders in ~/Downloads
  cursor.py import <path> [--name NAME] [--no-apply]
      convert a Windows .cur/.ani set (zip, folder, or single file) into
      ~/.local/share/icons/mydots-<slug>/ theme and apply it.
"""
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import time
import zipfile
from pathlib import Path

SCRIPTS_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPTS_DIR not in sys.path:
    sys.path.insert(0, SCRIPTS_DIR)

import cursor_import as ci  # noqa: E402

HOME = Path.home()
XDG_DATA = Path(os.environ.get("XDG_DATA_HOME") or str(HOME / ".local" / "share"))
XDG_STATE = Path(os.environ.get("XDG_STATE_HOME") or str(HOME / ".local" / "state"))
STATE_DIR = Path(os.environ.get("MYDOTS_STATE") or str(XDG_STATE / "mydots"))
LUA_PATH = Path(os.environ.get("MYDOTS_HYPR_LUA")
                or str(HOME / ".config" / "hypr" / "hyprland.lua"))
ICON_ROOTS = [XDG_DATA / "icons", HOME / ".icons"]
for _d in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":"):
    if _d and (Path(_d) / "icons") not in ICON_ROOTS:
        ICON_ROOTS.append(Path(_d) / "icons")

DEFAULT_THEME = "Bibata-Modern-Ice"
DEFAULT_SIZE = 24
DEFAULT_OPTIONS = {
    "hide_on_key_press": False,
    "inactive_timeout": 0.0,
    "enable_hyprcursor": True,
}
BLOCK_START = "-- mydots-cursor-options:start"
BLOCK_END = "-- mydots-cursor-options:end"

ROLE_ALIASES = {
    "arrow": ["default", "left_ptr", "arrow", "top_left_arrow", "left-ptr"],
    "help": ["help", "question_arrow", "whats_this", "left_ptr_help"],
    "progress": ["progress", "left_ptr_watch", "half-busy"],
    "wait": ["wait", "watch"],
    "crosshair": ["crosshair", "cross", "tcross"],
    "text": ["text", "xterm", "ibeam", "vertical-text"],
    "pencil": ["pencil", "nwpen"],
    "not-allowed": ["not-allowed", "crossed_circle", "no-drop", "forbidden"],
    "ns-resize": ["ns-resize", "size_ver", "v_double_arrow", "n-resize", "s-resize",
                  "row-resize", "top_side", "bottom_side"],
    "ew-resize": ["ew-resize", "size_hor", "h_double_arrow", "e-resize", "w-resize",
                  "col-resize", "left_side", "right_side"],
    "nwse-resize": ["nwse-resize", "size_fdiag", "nw-resize", "se-resize",
                    "top_left_corner", "bottom_right_corner", "bd_double_arrow"],
    "nesw-resize": ["nesw-resize", "size_bdiag", "ne-resize", "sw-resize",
                    "top_right_corner", "bottom_left_corner", "fd_double_arrow"],
    "move": ["move", "fleur", "size_all", "all-scroll"],
    "pointer": ["pointer", "hand2", "hand", "hand1", "pointing_hand", "link"],
    "grab": ["grab", "openhand", "open-hand"],
    "grabbing": ["grabbing", "closedhand", "closed-hand"],
    "pin": ["pin", "dnd-pin"],
    "up-arrow": ["up-arrow", "uparrow", "center_ptr"],
}


def err(message):
    return {"ok": False, "error": str(message)}


def _norm_key(value):
    return re.sub(r"[^a-z0-9]+", "", str(value or "").lower())


VAR_ROLES = {}
for _names, _role in [
    (("pointer", "normal", "normalselect", "arrow", "leftptr"), "arrow"),
    (("help", "helpselect", "whatsthis"), "help"),
    (("work", "working", "workinginbackground", "appstarting"), "progress"),
    (("busy", "wait"), "wait"),
    (("cross", "crosshair", "precision", "precisionselect"), "crosshair"),
    (("text", "ibeam", "textselect"), "text"),
    (("hand", "nwpen", "handwriting", "pencil"), "pencil"),
    (("unavail", "unavailable", "no", "unavailable", "notallowed"), "not-allowed"),
    (("vert", "vertical", "verticalresize", "sizens"), "ns-resize"),
    (("horz", "horizontal", "horizontalresize", "sizewe"), "ew-resize"),
    (("dgn1", "diagonal1", "diagonalresize1", "sizenwse"), "nwse-resize"),
    (("dgn2", "diagonal2", "diagonalresize2", "sizenesw"), "nesw-resize"),
    (("move", "sizeall"), "move"),
    (("alternate", "alternateselect", "link", "linkselect"), "pointer"),
    (("pin",), "pin"),
    (("person",), "person"),
    (("up", "uparrow"), "up-arrow"),
]:
    for _n in _names:
        VAR_ROLES[_norm_key(_n)] = _role

ROLE_HINTS = [
    ("unavailable", "not-allowed"), ("notallowed", "not-allowed"),
    ("forbidden", "not-allowed"), ("unavail", "not-allowed"),
    ("workinginbackground", "progress"), ("appstarting", "progress"),
    ("working", "progress"), ("background", "progress"),
    ("precisionselect", "crosshair"), ("precision", "crosshair"),
    ("crosshair", "crosshair"),
    ("handwriting", "pencil"), ("nwpen", "pencil"),
    ("textselect", "text"), ("ibeam", "text"), ("text", "text"),
    ("diagonalresize2", "nesw-resize"), ("diagonal2", "nesw-resize"),
    ("nesw", "nesw-resize"),
    ("diagonalresize1", "nwse-resize"), ("diagonal1", "nwse-resize"),
    ("nwse", "nwse-resize"),
    ("verticalresize", "ns-resize"), ("vertical", "ns-resize"),
    ("sizens", "ns-resize"),
    ("horizontalresize", "ew-resize"), ("horizontal", "ew-resize"),
    ("sizewe", "ew-resize"),
    ("sizeall", "move"), ("move", "move"), ("fleur", "move"),
    ("linkselect", "pointer"), ("alternateselect", "pointer"),
    ("link", "pointer"), ("alternate", "pointer"), ("hand", "pointer"),
    ("help", "help"),
    ("busy", "wait"), ("wait", "wait"), ("loading", "wait"),
    ("normalselect", "arrow"), ("normal", "arrow"), ("arrow", "arrow"),
    ("default", "arrow"), ("leftptr", "arrow"), ("pointer", "arrow"),
    ("pin", "pin"), ("person", "person"),
    ("uparrow", "up-arrow"), ("up", "up-arrow"),
]


# ── theme discovery ────────────────────────────────────────────────────

def _theme_meta(entry):
    label = entry.name
    comment = ""
    for fname in ("index.theme", "cursor.theme"):
        p = entry / fname
        if not p.is_file():
            continue
        try:
            text = p.read_text(errors="replace")
        except OSError:
            continue
        for line in text.splitlines():
            if line.startswith("Name=") and not comment:
                val = line.split("=", 1)[1].strip()
                if val:
                    label = val
            elif line.startswith("Comment="):
                val = line.split("=", 1)[1].strip()
                if val:
                    comment = val
    return label, comment


def scan_themes():
    seen = set()
    out = []
    for root in ICON_ROOTS:
        if not root.is_dir():
            continue
        try:
            entries = sorted(root.iterdir(), key=lambda p: p.name.lower())
        except OSError:
            continue
        for entry in entries:
            if not entry.is_dir():
                continue
            name = entry.name
            if name in seen:
                continue
            xdir = entry / "cursors"
            hdir = entry / "hyprcursors"
            has_x = xdir.is_dir() and any(xdir.iterdir())
            has_h = hdir.is_dir() and any(p.name.endswith(".hlc") for p in hdir.iterdir())
            if not has_x and not has_h:
                continue
            seen.add(name)
            label, comment = _theme_meta(entry)
            source = "user" if str(entry).startswith(str(HOME)) else "system"
            out.append({
                "name": name,
                "label": label or name,
                "comment": comment,
                "path": str(entry),
                "source": source,
                "xcursor": bool(has_x),
                "hyprcursor": bool(has_h),
            })
    out.sort(key=lambda t: t["name"].lower())
    return out


def _find_theme(name):
    for t in scan_themes():
        if t["name"] == name:
            return t
    return None


# ── hyprland.lua persistence ───────────────────────────────────────────

def _read_env(text, name):
    pat = re.compile(r'hl\.env\(\s*"' + re.escape(name) + r'"\s*,\s*"((?:[^"\\]|\\.)*)"\s*\)')
    m = pat.search(text)
    return m.group(1) if m else ""


def _set_env(text, name, value):
    line = f'hl.env("{name}", "{value}")'
    pat = re.compile(
        r'^[ \t]*hl\.env\(\s*"' + re.escape(name) + r'"\s*,[^\n]*\)[ \t]*$', re.M)
    if pat.search(text):
        return pat.sub(lambda _m: line, text, count=1)
    return text.rstrip() + "\n" + line + "\n"


def _read_options(text):
    opts = dict(DEFAULT_OPTIONS)
    m = re.search(re.escape(BLOCK_START) + r"(.*?)" + re.escape(BLOCK_END), text, re.S)
    block = m.group(1) if m else text
    for key, default in DEFAULT_OPTIONS.items():
        mm = re.search(r"\b" + key + r"\s*=\s*(true|false|-?\d+(?:\.\d+)?)", block)
        if not mm:
            continue
        raw = mm.group(1)
        if isinstance(default, bool):
            opts[key] = raw == "true"
        else:
            try:
                opts[key] = float(raw)
            except ValueError:
                pass
    return _sanitize_options(opts)


def _sanitize_options(opts):
    src = opts if isinstance(opts, dict) else {}
    hide = src.get("hide_on_key_press", DEFAULT_OPTIONS["hide_on_key_press"])
    hypr = src.get("enable_hyprcursor", DEFAULT_OPTIONS["enable_hyprcursor"])
    timeout = src.get("inactive_timeout", DEFAULT_OPTIONS["inactive_timeout"])
    try:
        timeout = max(0.0, min(30.0, float(timeout)))
    except (TypeError, ValueError):
        timeout = 0.0
    timeout = round(timeout * 10) / 10.0
    return {
        "hide_on_key_press": bool(hide) if not isinstance(hide, str)
            else hide.lower() not in ("false", "0", "off", ""),
        "inactive_timeout": timeout,
        "enable_hyprcursor": bool(hypr) if not isinstance(hypr, str)
            else hypr.lower() not in ("false", "0", "off", ""),
    }


def _options_block(opts):
    return (
        f"{BLOCK_START}\n"
        "hl.config({\n"
        "  cursor = {\n"
        f"    hide_on_key_press = {'true' if opts['hide_on_key_press'] else 'false'},\n"
        f"    inactive_timeout = {opts['inactive_timeout']:.1f},\n"
        f"    enable_hyprcursor = {'true' if opts['enable_hyprcursor'] else 'false'},\n"
        "  },\n"
        "})\n"
        f"{BLOCK_END}"
    )


def _write_options(text, opts):
    block = _options_block(opts)
    pat = re.compile(
        r"[ \t]*" + re.escape(BLOCK_START) + r".*?" + re.escape(BLOCK_END) + r"[ \t]*\n?",
        re.S)
    if pat.search(text):
        return pat.sub(block + "\n", text, count=1)
    return text.rstrip() + "\n\n" + block + "\n"


def _write_lua(text):
    LUA_PATH.parent.mkdir(parents=True, exist_ok=True)
    mode = None
    try:
        mode = LUA_PATH.stat().st_mode & 0o7777
    except OSError:
        pass
    tmp = LUA_PATH.with_name(LUA_PATH.name + ".mydots-cursor.tmp")
    tmp.write_text(text)
    if mode is not None:
        os.chmod(tmp, mode)
    os.replace(tmp, LUA_PATH)


def _read_lua():
    try:
        return LUA_PATH.read_text()
    except OSError:
        return ""


# ── live apply ─────────────────────────────────────────────────────────

def _hyprctl(*args):
    try:
        r = subprocess.run(["hyprctl", *args], capture_output=True, text=True, timeout=5)
        out = (r.stdout or "").strip()
        if r.returncode != 0:
            return False, out or (r.stderr or "").strip()
        if "unknown request" in out.lower():
            return False, out
        return True, out
    except Exception as exc:
        return False, str(exc)


def apply_live(theme, size, opts):
    lua = (
        "hl.config({ cursor = { "
        f"hide_on_key_press = {'true' if opts['hide_on_key_press'] else 'false'}, "
        f"inactive_timeout = {opts['inactive_timeout']:.1f}, "
        f"enable_hyprcursor = {'true' if opts['enable_hyprcursor'] else 'false'}"
        " } })"
    )
    ok_cfg, msg_cfg = _hyprctl("eval", lua)
    ok_cur, msg_cur = _hyprctl("setcursor", theme, str(size))
    # toggling Hyprcursor can require a fresh setcursor after the config update
    if ok_cfg and ok_cur:
        ok_cur, msg_cur = _hyprctl("setcursor", theme, str(size))
    return ok_cfg and ok_cur, (msg_cfg if not ok_cfg else msg_cur)


def read_state():
    text = _read_lua()
    theme = _read_env(text, "XCURSOR_THEME") or DEFAULT_THEME
    size_raw = _read_env(text, "XCURSOR_SIZE") or _read_env(text, "HYPRCURSOR_SIZE")
    try:
        size = int(size_raw)
    except (TypeError, ValueError):
        size = DEFAULT_SIZE
    size = max(16, min(64, size))
    opts = _read_options(text)
    themes = scan_themes()
    for t in themes:
        t["active"] = t["name"] == theme
    # Keep the active theme first so opening the drawer and clicking the top
    # row can never switch to an unrelated theme by accident.
    themes.sort(key=lambda t: (not t["active"], t["name"].lower()))
    return {
        "ok": True,
        "theme": theme,
        "size": size,
        "options": opts,
        "themes": themes,
        "defaults": {"theme": DEFAULT_THEME, "size": DEFAULT_SIZE,
                     "options": dict(DEFAULT_OPTIONS)},
        "config": str(LUA_PATH),
        "home": str(HOME),
    }


# ── commands ───────────────────────────────────────────────────────────

def set_values(theme, size, options):
    if not _find_theme(theme):
        return err(f"theme not installed: {theme}")
    try:
        size = int(round(float(size)))
    except (TypeError, ValueError):
        size = DEFAULT_SIZE
    size = max(16, min(64, size))
    opts = _sanitize_options(options)
    text = _read_lua()
    text = _set_env(text, "XCURSOR_THEME", theme)
    text = _set_env(text, "XCURSOR_SIZE", str(size))
    text = _set_env(text, "HYPRCURSOR_SIZE", str(size))
    text = _write_options(text, opts)
    _write_lua(text)
    live_ok, live_msg = apply_live(theme, size, opts)
    state = read_state()
    if not live_ok:
        state["warning"] = f"saved; live apply failed: {live_msg}"
    return state


def cmd_state(_args):
    return read_state()


def cmd_set(args):
    if not args:
        return err("usage: cursor.py set '<json>'")
    try:
        payload = json.loads(args[0])
    except Exception as exc:
        return err(f"invalid json: {exc}")
    if not isinstance(payload, dict):
        return err("payload must be an object")
    state = read_state()
    theme = str(payload.get("theme") or state["theme"])
    size = payload.get("size", state["size"])
    options = payload.get("options", state["options"])
    return set_values(theme, size, options)


def cmd_reset(_args):
    themes = {t["name"] for t in scan_themes()}
    theme = DEFAULT_THEME if DEFAULT_THEME in themes else (
        sorted(themes)[0] if themes else DEFAULT_THEME)
    return set_values(theme, DEFAULT_SIZE, dict(DEFAULT_OPTIONS))


# ── Windows cursor import ──────────────────────────────────────────────

def _cursor_role_from_inf(inf_text):
    """Return {basename_lower: role} from a Windows cursor install.inf."""
    out = {}
    in_strings = False
    for raw in inf_text.splitlines():
        line = raw.strip()
        if line.startswith("[") and line.endswith("]"):
            in_strings = line.lower() == "[strings]"
            continue
        if not in_strings:
            continue
        m = re.match(r'^([A-Za-z0-9_.\-]+)\s*=\s*"([^"]+)"', line)
        if not m:
            continue
        var, value = m.group(1), m.group(2)
        if not value.lower().endswith((".cur", ".ani")):
            continue
        role = VAR_ROLES.get(_norm_key(var))
        if role:
            out[Path(value.replace("\\", "/")).name.lower()] = role
    return out


def _guess_role(filename):
    n = _norm_key(Path(filename).stem)
    for token, role in ROLE_HINTS:
        if token in n:
            return role
    return ""


def _extract_cursor_archive(src, dest):
    """Extract only .cur/.ani/.inf members from a zip (safe names)."""
    extracted = 0
    total = 0
    with zipfile.ZipFile(src) as zf:
        for info in zf.infolist():
            if info.is_dir():
                continue
            name = info.filename.replace("\\", "/")
            if name.startswith("/") or ".." in Path(name).parts:
                continue
            if not name.lower().endswith((".cur", ".ani", ".inf")):
                continue
            if info.file_size > 20 * 1024 * 1024:
                continue
            total += info.file_size
            if total > 120 * 1024 * 1024 or extracted > 500:
                break
            target = dest / Path(name).name
            # keep unique names if the archive has duplicate basenames
            base = target.stem
            suffix = target.suffix
            n = 1
            while target.exists():
                target = dest / f"{base}_{n}{suffix}"
                n += 1
            with zf.open(info) as fh, open(target, "wb") as out:
                shutil.copyfileobj(fh, out)
            extracted += 1
    return extracted


def _collect_import(src_path):
    """Return (tempdir, folder, list_of_cursor_files) for an import source."""
    src = Path(src_path).expanduser()
    if not src.exists():
        raise ValueError(f"path not found: {src_path}")
    tmp = Path(tempfile.mkdtemp(prefix="mydots-cursor-import-",
                                dir=str(STATE_DIR if STATE_DIR.exists() else None)))
    try:
        if src.is_dir():
            shutil.copytree(src, tmp / "src", symlinks=False,
                            ignore=shutil.ignore_patterns("__MACOSX", ".*"))
            work = tmp / "src"
        elif src.suffix.lower() == ".zip":
            work = tmp / "src"
            work.mkdir(parents=True, exist_ok=True)
            if _extract_cursor_archive(src, work) == 0:
                raise ValueError("no .cur/.ani files in archive")
        else:
            work = tmp / "src"
            work.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, work / src.name)
        files = sorted(p for p in work.rglob("*")
                       if p.is_file() and p.suffix.lower() in (".cur", ".ani"))
        if not files:
            raise ValueError("no .cur/.ani files found")
        return tmp, work, files
    except Exception:
        shutil.rmtree(tmp, ignore_errors=True)
        raise


def _slugify(value):
    s = re.sub(r"[^a-z0-9]+", "-", str(value or "").lower()).strip("-")
    return s or "cursors"


def import_cursors(path, name=None, apply=True):
    ml_state = read_state()
    size = ml_state["size"]
    options = ml_state["options"]
    current_theme = ml_state["theme"]

    tmp, work, files = _collect_import(path)
    try:
        inf_map = {}
        for inf in work.rglob("*.inf"):
            try:
                inf_map.update(_cursor_role_from_inf(inf.read_text(errors="replace")))
            except OSError:
                continue
        by_base = {p.name.lower(): p for p in files}
        role_to_path = {}
        for base, role in inf_map.items():
            p = by_base.get(base)
            if p and role not in role_to_path:
                role_to_path[role] = p
        for p in files:
            role = _guess_role(p.name)
            if role and role not in role_to_path:
                role_to_path[role] = p
        if not role_to_path:
            raise ValueError("could not map any .cur/.ani files to cursor shapes")
        # When the set only has a hand cursor, reuse it for grab/grabbing so
        # the drag preview stays in the imported style.
        if "pointer" in role_to_path:
            role_to_path.setdefault("grab", role_to_path["pointer"])
            role_to_path.setdefault("grabbing", role_to_path["pointer"])
        elif "grab" in role_to_path:
            role_to_path.setdefault("grabbing", role_to_path["grab"])

        if name:
            display_name = name
        elif Path(path).is_dir():
            display_name = Path(path).name
        else:
            display_name = Path(path).stem
        slug = _slugify(display_name)
        theme_id = "mydots-" + slug
        icons_dir = XDG_DATA / "icons"
        icons_dir.mkdir(parents=True, exist_ok=True)
        dest = icons_dir / theme_id
        if dest.exists():
            if dest.parent != icons_dir or not dest.name.startswith("mydots-"):
                raise ValueError("refusing to overwrite unexpected theme path")
            shutil.rmtree(dest)
        (dest / "cursors").mkdir(parents=True, exist_ok=True)

        base_theme = current_theme if current_theme != theme_id else DEFAULT_THEME
        if not _find_theme(base_theme):
            themes = scan_themes()
            base_theme = DEFAULT_THEME if any(t["name"] == DEFAULT_THEME for t in themes) \
                else (themes[0]["name"] if themes else "")

        blob_cache = {}
        converted = {}
        for role, src in role_to_path.items():
            aliases = ROLE_ALIASES.get(role, [role])
            key = str(src)
            if key not in blob_cache:
                try:
                    blob_cache[key] = ci.load_windows_cursor(key)
                except Exception as exc:
                    continue
            w, h, xh, yh, rgba = blob_cache[key]
            blob = ci.build_xcursor(w, h, xh, yh, rgba)
            for alias in aliases:
                try:
                    (dest / "cursors" / alias).write_bytes(blob)
                except OSError:
                    continue
            converted[role] = {"file": src.name, "width": w, "height": h,
                               "hotspot": [xh, yh]}
        if not converted:
            shutil.rmtree(dest, ignore_errors=True)
            raise ValueError("no cursor file could be decoded")

        meta = (
            "[Icon Theme]\n"
            f"Name={display_name}\n"
            "Comment=Imported Windows cursors (first frame for .ani)\n"
            f"Inherits={base_theme}\n"
        )
        (dest / "index.theme").write_text(meta)
        (dest / "cursor.theme").write_text(meta)

        imported = {
            "theme": theme_id,
            "name": display_name,
            "roles": sorted(converted.keys()),
            "converted": converted,
            "source": str(path),
            "base": base_theme,
        }
        if apply:
            state = set_values(theme_id, size, options)
            state["imported"] = imported
            return state
        state = read_state()
        state["imported"] = imported
        return state
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def cmd_import(args):
    if not args:
        return err("usage: cursor.py import <path> [--name NAME] [--no-apply]")
    path = args[0]
    name = None
    apply = True
    i = 1
    while i < len(args):
        if args[i] == "--name" and i + 1 < len(args):
            name = args[i + 1]
            i += 2
        elif args[i] == "--no-apply":
            apply = False
            i += 1
        else:
            i += 1
    try:
        return import_cursors(path, name=name, apply=apply)
    except Exception as exc:
        return err(exc)


def scan_import_sources():
    out = []
    downloads = HOME / "Downloads"
    if not downloads.is_dir():
        return out
    try:
        entries = sorted(downloads.iterdir(), key=lambda p: p.name.lower())
    except OSError:
        return out
    for entry in entries:
        if entry.is_file() and entry.suffix.lower() == ".zip":
            try:
                with zipfile.ZipFile(entry) as zf:
                    names = [n for n in zf.namelist()
                             if n.lower().endswith((".cur", ".ani"))
                             and "__MACOSX" not in n]
                    if names:
                        out.append({"name": entry.name, "path": str(entry),
                                    "kind": "zip", "count": len(names)})
            except Exception:
                pass
        elif entry.is_dir():
            count = 0
            try:
                for p in entry.rglob("*"):
                    if len(p.relative_to(entry).parts) > 4:
                        continue
                    if p.is_file() and p.suffix.lower() in (".cur", ".ani"):
                        count += 1
                        if count >= 500:
                            break
            except OSError:
                pass
            if count:
                out.append({"name": entry.name, "path": str(entry),
                            "kind": "folder", "count": count})
        if len(out) >= 20:
            break
    return out


def cmd_sources(_args):
    return {"ok": True, "sources": scan_import_sources()}


COMMANDS = {
    "state": cmd_state,
    "set": cmd_set,
    "reset": cmd_reset,
    "sources": cmd_sources,
    "import": cmd_import,
}


def main(argv):
    if not argv or argv[0] not in COMMANDS:
        print(json.dumps({"ok": False, "error": "unknown command"}))
        return 0
    try:
        result = COMMANDS[argv[0]](argv[1:])
    except Exception as exc:
        result = err(f"{exc.__class__.__name__}: {exc}")
    print(json.dumps(result, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
