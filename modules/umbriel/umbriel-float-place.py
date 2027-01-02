#!/usr/bin/env python3
"""Apply floating.lua's geometry to Umbriel stacking windows as they open."""
import json
import os
import socket
import subprocess
import time

MARGIN = 20
BAR_HEIGHT = 24
RIGHT_APPS = ("wezterm", "luciole", "xdg-desktop-portal-gtk")
LEFT_APPS = ("code",)
SKIP_APPS = ("brave",)
POLL_INTERVAL = 0.05
UMBRIEL_SOCKET = os.environ.get("UMBRIEL_SOCKET") or os.path.join(
    os.environ.get("XDG_RUNTIME_DIR") or "/run/user/1000",
    "umbriel-" + os.environ.get("WAYLAND_DISPLAY", "wayland-0") + ".sock",
)


def connect():
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    sock.connect(UMBRIEL_SOCKET)
    return sock.makefile("rwb", buffering=0)


def query(*args):
    return json.loads(subprocess.check_output(["umbriel", *args, "--json"], text=True))


def has(app, words):
    return any(word in app.lower() for word in words)


def send(stream, request):
    stream.write((json.dumps(request) + "\n").encode())
    line = stream.readline()
    if not line or json.loads(line).get("err"):
        raise RuntimeError(f"umbriel rejected {request['action']}: {line!r}")


def place(stream, window, windows, output):
    wid = window["id"]
    app = (window.get("app_id") or "").lower()
    usable = output["usable_area"]
    x0, y0 = usable["x"], usable["y"]
    aw, ah = usable["width"], usable["height"]
    # In stacking, Umbriel's usable_area already excludes the dock's exclusive
    # zone; do not subtract it a second time.
    left = x0
    top = y0
    width_area = aw
    height_area = ah
    if has(app, RIGHT_APPS):
        width = width_area // 2 - MARGIN * 2
        height = height_area - MARGIN * 2 - BAR_HEIGHT
        x = left + width_area // 2 + MARGIN
        y = top + MARGIN + BAR_HEIGHT
    elif has(app, LEFT_APPS):
        width = width_area // 2 - MARGIN * 2
        height = height_area - MARGIN * 2 - BAR_HEIGHT
        x = left + MARGIN
        y = top + MARGIN + BAR_HEIGHT
    else:
        width = int(width_area * 0.6)
        height = int(height_area * 0.6) - BAR_HEIGHT
        x = left + (width_area - width) // 2
        y = top + (height_area - height - BAR_HEIGHT) // 2 + BAR_HEIGHT
    width = min(width_area, max(1, min(width, width_area - MARGIN * 2)))
    height = min(height_area, max(1, min(height, height_area - MARGIN * 2 - BAR_HEIGHT)))
    taken = {(o["x"], o["y"]) for o in windows
             if o["id"] != wid and o.get("floating")
             and o.get("workspace") == window.get("workspace")}
    step = max(1, int(width * 0.2))
    while (x, y) in taken and x > left:
        x = max(left, x - step)
    x = max(left, min(x, left + width_area - width))
    y = max(top + BAR_HEIGHT, min(y, max(top + BAR_HEIGHT, top + height_area - height)))
    send(stream, {"cmd": "action", "action": "window-set-primary-extent", "fraction": width / aw})
    send(stream, {"cmd": "action", "action": "window-set-secondary-extent", "fraction": height / ah})
    send(stream, {
        "cmd": "action",
        "action": "window-move-to",
        "anchor": "top_left",
        "x": x - x0,
        "y": y - y0,
        "window": wid,
    })


def loop(stream):
    seen = set()
    while True:
        try:
            windows = query("windows")
            outputs = query("outputs")
            workspaces = query("workspaces")
        except (subprocess.CalledProcessError, json.JSONDecodeError, KeyError):
            time.sleep(0.2)
            continue
        by_output = {o["name"]: o for o in outputs if o.get("enabled")}
        by_ws = {ws["id"]: ws for ws in workspaces}
        live = {w["id"] for w in windows}
        for wid in list(seen):
            if wid not in live:
                seen.remove(wid)
        for w in windows:
            wid = w["id"]
            output = by_output.get(w.get("output"))
            ws = by_ws.get(w.get("workspace"))
            if not output or not ws or ws.get("layout") != "stacking":
                continue
            if (not w.get("floating") or not w.get("visible") or w.get("minimized")
                    or w.get("maximized") or w.get("fullscreen") or w.get("pinned")):
                continue
            if has(w.get("app_id") or "", SKIP_APPS):
                continue
            if wid in seen:
                continue
            seen.add(wid)
            send(stream, {"cmd": "action", "action": "window-focus", "window": wid})
            try:
                place(stream, w, windows, output)
            except (OSError, ValueError, RuntimeError):
                seen.discard(wid)
                stream = connect()
        time.sleep(POLL_INTERVAL)


def main():
    stream = connect()
    loop(stream)


if __name__ == "__main__":
    main()
