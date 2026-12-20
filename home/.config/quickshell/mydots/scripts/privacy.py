#!/usr/bin/env python3
"""privacy.py — stream microphone/screenshare usage as JSON (one line / 2s).

Watches audio-in capture streams and
screen share streams from PipeWire, with the same exclusions (cava visualizer
and OBS screen shares).
"""
import json
import subprocess
import sys
import time

IGNORE = {
    "audio": {"cava"},
    "video": {"obs"},
}


def nodes():
    try:
        out = subprocess.run(
            ["pw-cli", "ls", "Node"], capture_output=True, text=True, timeout=2
        ).stdout
    except Exception:
        return []

    found = []
    app = ""
    media_class = ""
    for line in out.splitlines():
        line = line.strip()
        if line.startswith("application.name ="):
            app = line.split("=", 1)[1].strip().strip('"')
        elif line.startswith("media.class ="):
            media_class = line.split("=", 1)[1].strip().strip('"')
            if media_class.startswith("Stream/Input/"):
                found.append((app, media_class))
            app = ""
            media_class = ""
    return found


def main():
    while True:
        audio = video = False
        for app, media_class in nodes():
            if media_class == "Stream/Input/Audio":
                if app.lower() not in IGNORE["audio"]:
                    audio = True
            elif media_class.startswith("Stream/Input/Video"):
                if app.lower() not in IGNORE["video"]:
                    video = True
        sys.stdout.write(json.dumps({"audio": audio, "video": video}) + "\n")
        sys.stdout.flush()
        time.sleep(2)


if __name__ == "__main__":
    main()
