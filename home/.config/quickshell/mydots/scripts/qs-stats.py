#!/usr/bin/env python3
"""qs-stats.py — one JSON line per second with everything the bar needs.

CPU %, memory, swap, backlight, temps, fans, wifi SSID/signal and network
throughput are all read from /proc and /sys so the process stays cheap.
"""
import fcntl
import glob
import json
import os
import socket
import struct
import subprocess
import sys
import time


def read_int(path):
    try:
        with open(path) as f:
            return int(f.read().strip())
    except Exception:
        return None


def read_str(path):
    try:
        with open(path) as f:
            return f.read().strip()
    except Exception:
        return None


def cpu_times():
    with open("/proc/stat") as f:
        parts = f.readline().split()[1:9]
    vals = [int(x) for x in parts]
    idle = vals[3] + vals[4]
    return idle, sum(vals)


def meminfo():
    info = {}
    try:
        with open("/proc/meminfo") as f:
            for line in f:
                key, _, rest = line.partition(":")
                info[key] = int(rest.strip().split()[0]) * 1024
    except Exception:
        pass
    total = info.get("MemTotal", 0)
    avail = info.get("MemAvailable", info.get("MemFree", 0))
    swap_total = info.get("SwapTotal", 0)
    swap_free = info.get("SwapFree", 0)
    return total - avail, total, swap_total - swap_free, swap_total


def temps():
    cpu = dgpu = igpu = None
    for path in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
        name = read_str(os.path.join(path, "name"))
        if name == "k10temp":
            raw = read_int(os.path.join(path, "temp1_input"))
            cpu = round(raw / 1000) if raw else None
        elif name == "amdgpu":
            is_dgpu = os.path.realpath(os.path.join(path, "device")).endswith(
                "0000:03:00.0"
            ) or os.path.exists(os.path.join(path, "temp2_input"))
            raw = read_int(os.path.join(path, "temp1_input"))
            val = round(raw / 1000) if raw else None
            if is_dgpu:
                dgpu = val
            else:
                igpu = val
    return cpu, dgpu, igpu


def fans():
    for path in glob.glob("/sys/class/hwmon/hwmon*"):
        if read_str(os.path.join(path, "name")) == "asus":
            return (
                read_int(os.path.join(path, "fan1_input")) or 0,
                read_int(os.path.join(path, "fan2_input")) or 0,
            )
    return 0, 0


def backlight():
    for path in sorted(glob.glob("/sys/class/backlight/*")):
        cur = read_int(os.path.join(path, "brightness"))
        mx = read_int(os.path.join(path, "max_brightness"))
        if cur is not None and mx:
            return round(cur * 100 / mx)
    return None


def kbd_backlight():
    for path in sorted(glob.glob("/sys/class/leds/*kbd_backlight*")):
        cur = read_int(os.path.join(path, "brightness"))
        mx = read_int(os.path.join(path, "max_brightness"))
        if cur is not None and mx:
            return cur, mx
    return None, None


def wifi_signal(iface):
    """Link quality percentage from /proc/net/wireless (53/70 -> 76%)."""
    try:
        with open("/proc/net/wireless") as f:
            for line in f:
                if line.strip().startswith(iface + ":"):
                    quality = float(line.split()[2].rstrip("."))
                    return round(quality / 70 * 100)
    except Exception:
        pass
    return None


def wifi(iface):
    """SSID of the active connection, via the connection profile name."""
    if not iface or not os.path.isdir("/sys/class/net/" + iface + "/wireless"):
        return None, None
    ssid = None
    try:
        out = subprocess.run(
            ["nmcli", "-g", "GENERAL.CONNECTION", "dev", "show", iface],
            capture_output=True,
            text=True,
            timeout=2,
        ).stdout.strip()
        if out and out != "--":
            ssid = out
    except Exception:
        pass
    if not ssid:
        try:
            out = subprocess.run(
                ["nmcli", "-t", "-f", "ACTIVE,SSID", "dev", "wifi"],
                capture_output=True,
                text=True,
                timeout=2,
            ).stdout
            for line in out.splitlines():
                parts = line.split(":")
                if parts and parts[0] == "yes":
                    ssid = ":".join(parts[1:])
                    break
        except Exception:
            pass
    if not ssid:
        return None, None
    return ssid, wifi_signal(iface)


def default_iface():
    try:
        with open("/proc/net/route") as f:
            next(f)
            for line in f:
                parts = line.split()
                if len(parts) > 2 and parts[1] == "00000000":
                    return parts[0]
    except Exception:
        pass
    return ""


def iface_ip(iface):
    """IPv4 address of the interface, without shelling out."""
    if not iface:
        return None
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        packed = struct.pack("256s", iface[:15].encode())
        return socket.inet_ntoa(fcntl.ioctl(sock.fileno(), 0x8915, packed)[20:24])
    except Exception:
        return None


def net_bytes(iface):
    base = "/sys/class/net/" + iface + "/statistics/"
    try:
        with open(base + "rx_bytes") as f:
            rx = int(f.read().strip())
        with open(base + "tx_bytes") as f:
            tx = int(f.read().strip())
        return rx, tx
    except Exception:
        return 0, 0


def main():
    prev_idle, prev_total = cpu_times()
    rx_prev, tx_prev = net_bytes(default_iface())
    time_prev = time.monotonic()
    ssid, signal, iface = None, None, ""
    tick = 0

    while True:
        if tick % 5 == 0:
            iface = default_iface()
            new_ssid, new_signal = wifi(iface)
            if new_ssid:
                ssid, signal = new_ssid, new_signal
            else:
                ssid, signal = None, None

        time.sleep(1)
        tick += 1

        idle, total = cpu_times()
        d_total = total - prev_total
        d_idle = idle - prev_idle
        cpu = round(100 * (d_total - d_idle) / d_total) if d_total > 0 else 0
        prev_idle, prev_total = idle, total

        used, mem_total, swap_used, swap_total = meminfo()
        rx, tx = net_bytes(iface or default_iface())
        now = time.monotonic()
        dt = max(now - time_prev, 0.001)
        rx_rate = max(0.0, (rx - rx_prev) / dt)
        tx_rate = max(0.0, (tx - tx_prev) / dt)
        rx_prev, tx_prev, time_prev = rx, tx, now

        cpu_temp, dgpu_temp, igpu_temp = temps()
        fan_cpu, fan_gpu = fans()
        kbd_cur, kbd_max = kbd_backlight()

        try:
            with open("/proc/uptime") as f:
                uptime = int(float(f.read().split()[0]))
        except Exception:
            uptime = 0
        try:
            load = [round(v, 2) for v in os.getloadavg()]
        except Exception:
            load = [0, 0, 0]

        payload = {
            "cpu": cpu,
            "uptime": uptime,
            "load": load,
            "mem_used": round(used / 1024**3, 1),
            "mem_total": round(mem_total / 1024**3, 1),
            "mem_pct": round(100 * used / mem_total) if mem_total else 0,
            "swap_used": round(swap_used / 1024**3, 1),
            "swap_total": round(swap_total / 1024**3, 1),
            "backlight": backlight(),
            "kbd_backlight": kbd_cur,
            "kbd_backlight_max": kbd_max,
            "temps": [cpu_temp, dgpu_temp, igpu_temp],
            "fans": [fan_cpu, fan_gpu],
            "wifi": {"ssid": ssid, "signal": signal} if ssid else None,
            "iface": iface,
            "ip": iface_ip(iface),
            "rx": round(rx_rate),
            "tx": round(tx_rate),
        }
        sys.stdout.write(json.dumps(payload) + "\n")
        sys.stdout.flush()


if __name__ == "__main__":
    main()
