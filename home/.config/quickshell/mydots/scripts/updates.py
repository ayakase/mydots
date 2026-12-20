#!/usr/bin/env python3
"""Package-update counter (JSON for the bar).
Prints JSON with the number of pending official-repo updates.
No network access, no package-manager wrapper, no desktop-environment helper.
"""
import json
import subprocess


def main() -> None:
    try:
        out = subprocess.run(
            ["checkupdates"],
            capture_output=True,
            text=True,
            timeout=30,
        )
        lines = [ln for ln in out.stdout.splitlines() if ln.strip()]
        count = len(lines)
    except Exception:
        count = 0

    if count > 0:
        print(json.dumps({
            "text": f" 󰚰 {count}",
            "tooltip": f"{count} package update(s) available\n(checkupdates)",
            "class": "pending",
        }, ensure_ascii=False))
    else:
        print(json.dumps({"text": "", "tooltip": "No updates", "class": "clean"}, ensure_ascii=False))


if __name__ == "__main__":
    main()
