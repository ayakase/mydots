#!/usr/bin/env python3
"""openrouter-panel.py — JSON chi tiết cho panel OpenRouter của Quickshell.

Dùng lại các hàm API trong openrouter.py (cùng key, cùng cách tính UTC day
bucket) rồi bổ sung danh sách 7 ngày gần nhất.
"""
import importlib.util
import json
import os
import sys
from datetime import datetime, timedelta, timezone

HERE = os.path.dirname(os.path.abspath(__file__))
CLIENT_SCRIPT = os.path.join(HERE, "openrouter.py")


def load_client_module():
    spec = importlib.util.spec_from_file_location("openrouter_client", CLIENT_SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def main():
    out = {"ok": False}
    key = os.environ.get("OPENROUTER_MANAGEMENT_KEY", "").strip()
    if not key:
        out["error"] = "OPENROUTER_MANAGEMENT_KEY is not set"
        print(json.dumps(out))
        return 0

    try:
        orbar = load_client_module()
        credits, usage = orbar.fetch_credits(key)

        now = datetime.now().astimezone()
        month_start = orbar.local_midnight(now).replace(day=1)
        start_30d = orbar.local_midnight(now) - timedelta(days=29)
        month_days = orbar.usage_by_day(key, month_start, now)
        days_30d = orbar.usage_by_day(key, start_30d, now)
    except Exception as exc:  # network, auth, bad json...
        out["error"] = f"{type(exc).__name__}: {exc}"
        print(json.dumps(out))
        return 0

    month = sum(day["usage"] for day in month_days.values())
    usage_30d = sum(day["usage"] for day in days_30d.values())
    requests_30d = sum(day["requests"] for day in days_30d.values())

    remaining = credits - usage
    percent_left = (remaining / credits * 100) if credits > 0 else 0

    today_utc = now.astimezone(timezone.utc).date()
    days = []
    usage_7d = 0.0
    for offset in range(6, -1, -1):
        day = today_utc - timedelta(days=offset)
        bucket = days_30d.get(day.strftime("%Y-%m-%d"), {"usage": 0.0, "requests": 0})
        usage_7d += bucket["usage"]
        days.append(
            {
                "date": day.strftime("%d/%m"),
                "usage": round(bucket["usage"], 4),
                "requests": bucket["requests"],
                "today": offset == 0,
            }
        )

    avg_7d = usage_7d / 7
    days_left = int(remaining / avg_7d) if avg_7d > 0.001 else None

    out.update(
        {
            "ok": True,
            "updated": now.strftime("%H:%M"),
            "credits": round(credits, 2),
            "spent": round(usage, 2),
            "remaining": round(remaining, 2),
            "percent_left": round(percent_left),
            "month": round(month, 2),
            "d30": round(usage_30d, 2),
            "req30": requests_30d,
            "avg7": round(avg_7d, 3),
            "days_left": days_left,
            "pill": f"󰚩 ${month:.2f} | ${remaining:.2f} left",
            "days": days,
        }
    )
    print(json.dumps(out, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
