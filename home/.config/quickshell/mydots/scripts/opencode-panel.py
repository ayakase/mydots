#!/usr/bin/env python3
"""opencode-panel.py — OpenCode usage + Go limits for the Quickshell panel.

Calls:
  * OpenCode Console API usage export (CSV, 90d) using
    OPENCODE_CONSOLE_API_KEY (Bearer token; never printed).
  * Local OpenCode service usage/limits endpoint using the credentials in
    $XDG_STATE_HOME/opencode/service.json (Basic auth).

Prints one JSON object and always exits 0. On a fatal error it prints
{"ok": false, "error": "...", "pill": "󰘦 N/A"}.
"""
import base64
import csv
import io
import json
import os
import sys
import time
import urllib.error
import urllib.request
from collections import defaultdict
from datetime import datetime, timedelta, timezone
from pathlib import Path

ICON = "󰘦"
PILL_NA = f"{ICON} N/A"
USAGE_URL = "https://opencode.ai/console/api/v2/usage/export?range=90d"
STATE_DIR = Path(os.environ.get("XDG_STATE_HOME") or str(Path.home() / ".local" / "state"))
SERVICE_FILE = STATE_DIR / "opencode" / "service.json"
TIMEOUT = 12


def fail(message):
    return {"ok": False, "error": str(message), "pill": PILL_NA}


def http_get(url, headers, timeout=TIMEOUT):
    request = urllib.request.Request(url, headers=headers, method="GET")
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return response.read()


def fetch_usage_csv(key):
    headers = {
        "Authorization": f"Bearer {key}",
        "Accept": "text/csv, */*",
        "User-Agent": "mydots/1.0",
    }
    last_exc = None
    for attempt in range(2):
        try:
            raw = http_get(USAGE_URL, headers)
            return raw.decode("utf-8-sig", errors="replace")
        except urllib.error.HTTPError as exc:
            last_exc = exc
            if exc.code == 503 and attempt == 0:
                time.sleep(0.6)
                continue
            raise
    raise last_exc


def _number(value, default=0.0):
    try:
        return float(value)
    except (TypeError, ValueError):
        return default


def parse_usage_csv(text, now_utc=None):
    """Aggregate CSV rows into today/month/30d, 7 days and top models."""
    now_utc = now_utc or datetime.now(timezone.utc)
    today = now_utc.date()
    month_prefix = today.strftime("%Y-%m")
    start_30d = today - timedelta(days=29)

    reader = csv.DictReader(io.StringIO(text))
    if not reader.fieldnames:
        raise ValueError("empty usage CSV")
    reader.fieldnames = [str(name).strip() for name in reader.fieldnames]

    day_cost = defaultdict(float)
    day_requests = defaultdict(int)
    model_cost = defaultdict(float)
    model_requests = defaultdict(int)

    for row in reader:
        day = str(row.get("day") or "").strip()[:10]
        if not day:
            continue
        cost = _number(row.get("cost_usd"), None)
        if cost is None:
            cost = _number(row.get("cost_micro_cents"), 0.0) / 1e8
        requests = int(_number(row.get("requests"), 0.0))

        day_cost[day] += cost
        day_requests[day] += requests

        provider = str(row.get("provider") or "").strip()
        model = str(row.get("model") or "").strip()
        if provider or model:
            key = (provider, model)
            model_cost[key] += cost
            model_requests[key] += requests

    today_key = today.isoformat()
    month_cost = sum(cost for day, cost in day_cost.items() if day.startswith(month_prefix))
    month_requests = sum(req for day, req in day_requests.items() if day.startswith(month_prefix))
    start_key = start_30d.isoformat()
    d30_cost = sum(cost for day, cost in day_cost.items() if start_key <= day <= today_key)
    d30_requests = sum(req for day, req in day_requests.items() if start_key <= day <= today_key)

    week = []
    for offset in range(6, -1, -1):
        day = (today - timedelta(days=offset)).isoformat()
        week.append(
            {
                "date": day,
                "cost": round(day_cost.get(day, 0.0), 4),
                "requests": int(day_requests.get(day, 0)),
                "today": offset == 0,
            }
        )

    ranked = sorted(
        model_cost.items(),
        key=lambda item: (-item[1], -model_requests[item[0]], item[0]),
    )
    top_models = []
    for (provider, model), cost in ranked[:8]:
        top_models.append(
            {
                "provider": provider,
                "model": model,
                "cost": round(cost, 4),
                "requests": int(model_requests[(provider, model)]),
            }
        )

    today_cost = round(day_cost.get(today_key, 0.0), 4)
    month_cost = round(month_cost, 4)
    return {
        "today": today_cost,
        "today_requests": int(day_requests.get(today_key, 0)),
        "month": month_cost,
        "month_requests": int(month_requests),
        "d30": round(d30_cost, 4),
        "d30_requests": int(d30_requests),
        "week": week,
        "top_models": top_models,
        "pill": f"{ICON} ${today_cost:.2f} · ${month_cost:.2f}",
    }


def fetch_limits():
    """Read Go allowance + budgets from the local OpenCode service."""
    try:
        service = json.loads(SERVICE_FILE.read_text())
        url = str(service.get("url") or "").rstrip("/")
        password = str(service.get("password") or "")
        if not url:
            return None, None, []
        token = base64.b64encode(f"opencode:{password}".encode()).decode()
        raw = http_get(
            url + "/api/experimental/usage/limits",
            {"Authorization": f"Basic {token}", "Accept": "application/json"},
            timeout=6,
        )
        payload = json.loads(raw.decode("utf-8"))
        data = payload.get("data")
        if not isinstance(data, dict):
            return None, None, []
        workspace = data.get("workspace")
        if isinstance(workspace, dict):
            workspace = {
                "id": workspace.get("id"),
                "name": workspace.get("name"),
                "usageURL": workspace.get("usageURL"),
            }
        else:
            workspace = None
        go = data.get("go") if isinstance(data.get("go"), dict) else None
        budgets = data.get("budgets") if isinstance(data.get("budgets"), list) else []
        return workspace, go, budgets
    except Exception:
        # Limits are optional: keep showing usage if the local service is down.
        return None, None, []


def main():
    key = os.environ.get("OPENCODE_CONSOLE_API_KEY", "").strip()
    if not key:
        print(json.dumps(fail("OPENCODE_CONSOLE_API_KEY is not set"), ensure_ascii=False))
        return 0

    try:
        text = fetch_usage_csv(key)
        usage = parse_usage_csv(text)
    except urllib.error.HTTPError as exc:
        if exc.code in (401, 403):
            message = f"console API auth failed (HTTP {exc.code})"
        else:
            message = f"console API HTTP {exc.code}"
        print(json.dumps(fail(message), ensure_ascii=False))
        return 0
    except urllib.error.URLError as exc:
        reason = getattr(exc, "reason", exc)
        print(json.dumps(fail(f"console API connection error ({reason})"), ensure_ascii=False))
        return 0
    except Exception as exc:
        print(json.dumps(fail(f"console API error ({type(exc).__name__})"), ensure_ascii=False))
        return 0

    workspace, go, budgets = fetch_limits()
    now = datetime.now().astimezone()
    out = {"ok": True, "updated": now.strftime("%H:%M")}
    out.update(usage)
    out["workspace"] = workspace
    out["go"] = go
    out["budgets"] = budgets
    print(json.dumps(out, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
