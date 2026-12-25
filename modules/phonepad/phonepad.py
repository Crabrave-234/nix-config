#!/usr/bin/env python3
"""Minimal low-latency WebSocket -> Linux uinput virtual Xbox 360 controller."""

import asyncio
import json
import os
import socket
import sys
from pathlib import Path

from aiohttp import WSMsgType, web
from evdev import AbsInfo, UInput, ecodes as e

PORT = int(os.environ.get("PHONEPAD_PORT", "8765"))
STATIC_DIR = Path(__file__).parent

# Exact button mapping for Xbox 360 controller
BUTTONS = {
    "a": e.BTN_SOUTH,
    "b": e.BTN_EAST,
    "x": e.BTN_NORTH,
    "y": e.BTN_WEST,
    "lb": e.BTN_TL,
    "rb": e.BTN_TR,
    "back": e.BTN_SELECT,
    "start": e.BTN_START,
    "guide": e.BTN_MODE,
    "l3": e.BTN_THUMBL,
    "r3": e.BTN_THUMBR,
}

# Analog stick & trigger ranges matching Xbox 360 pad
STICK_INFO = AbsInfo(value=0, min=-32768, max=32767, fuzz=16, flat=128, resolution=0)
TRIG_INFO = AbsInfo(value=0, min=0, max=255, fuzz=0, flat=0, resolution=0)
HAT_INFO = AbsInfo(value=0, min=-1, max=1, fuzz=0, flat=0, resolution=0)

CAPABILITIES = {
    e.EV_KEY: list(BUTTONS.values()),
    e.EV_ABS: [
        (e.ABS_X, STICK_INFO),
        (e.ABS_Y, STICK_INFO),
        (e.ABS_RX, STICK_INFO),
        (e.ABS_RY, STICK_INFO),
        (e.ABS_Z, TRIG_INFO),
        (e.ABS_RZ, TRIG_INFO),
        (e.ABS_HAT0X, HAT_INFO),
        (e.ABS_HAT0Y, HAT_INFO),
    ],
}


def get_lan_ip() -> str:
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("8.8.8.8", 80))
            return s.getsockname()[0]
    except OSError:
        return "localhost"


def clamp_int(val, lo: int, hi: int) -> int:
    try:
        n = int(round(float(val)))
    except (TypeError, ValueError):
        return 0
    return max(lo, min(hi, n))


def create_gamepad() -> UInput:
    try:
        return UInput(
            CAPABILITIES,
            name="Microsoft X-Box 360 pad",
            vendor=0x045E,
            product=0x028E,
            version=0x0114,
            bustype=e.BUS_USB,
        )
    except PermissionError:
        print(
            "ERROR: Permission denied opening /dev/uinput.\n"
            "Make sure you rebuilt NixOS after enabling hardware.uinput.enable = true,\n"
            "and logged out/back in so the 'uinput' group applies.",
            file=sys.stderr,
        )
        sys.exit(1)
    except FileNotFoundError:
        print(
            "ERROR: /dev/uinput not found. Enable hardware.uinput.enable = true and rebuild NixOS.",
            file=sys.stderr,
        )
        sys.exit(1)


def reset_gamepad(ui: UInput) -> None:
    for code in BUTTONS.values():
        ui.write(e.EV_KEY, code, 0)
    for axis in (
        e.ABS_X,
        e.ABS_Y,
        e.ABS_RX,
        e.ABS_RY,
        e.ABS_Z,
        e.ABS_RZ,
        e.ABS_HAT0X,
        e.ABS_HAT0Y,
    ):
        ui.write(e.EV_ABS, axis, 0)
    ui.syn()


def apply_event(ui: UInput, data: dict) -> None:
    t = data.get("t")
    if t == "b":
        code = BUTTONS.get(data.get("k"))
        if code is not None:
            ui.write(e.EV_KEY, code, 1 if data.get("v") else 0)
            ui.syn()
    elif t == "s":
        side = data.get("k")
        x = clamp_int(float(data.get("x", 0.0)) * 32767, -32768, 32767)
        y = clamp_int(float(data.get("y", 0.0)) * 32767, -32768, 32767)
        if side == "l":
            ui.write(e.EV_ABS, e.ABS_X, x)
            ui.write(e.EV_ABS, e.ABS_Y, y)
            ui.syn()
        elif side == "r":
            ui.write(e.EV_ABS, e.ABS_RX, x)
            ui.write(e.EV_ABS, e.ABS_RY, y)
            ui.syn()
    elif t == "tr":
        side = data.get("k")
        v = clamp_int(data.get("v", 0), 0, 255)
        if side == "lt":
            ui.write(e.EV_ABS, e.ABS_Z, v)
            ui.syn()
        elif side == "rt":
            ui.write(e.EV_ABS, e.ABS_RZ, v)
            ui.syn()
    elif t == "d":
        ui.write(e.EV_ABS, e.ABS_HAT0X, clamp_int(data.get("x", 0), -1, 1))
        ui.write(e.EV_ABS, e.ABS_HAT0Y, clamp_int(data.get("y", 0), -1, 1))
        ui.syn()
    elif t == "rst":
        reset_gamepad(ui)


async def handle_index(_request: web.Request) -> web.Response:
    html = (STATIC_DIR / "index.html").read_text(encoding="utf-8")
    return web.Response(text=html, content_type="text/html")


async def handle_ws(request: web.Request) -> web.WebSocketResponse:
    ui: UInput = request.app["gamepad"]
    ws = web.WebSocketResponse(heartbeat=15)
    await ws.prepare(request)
    peer = request.remote or "unknown"
    print(f"[phonepad] connected: {peer}", flush=True)
    try:
        async for msg in ws:
            if msg.type == WSMsgType.TEXT:
                try:
                    data = json.loads(msg.data)
                    if isinstance(data, dict):
                        apply_event(ui, data)
                except json.JSONDecodeError:
                    pass
            elif msg.type == WSMsgType.ERROR:
                break
    finally:
        reset_gamepad(ui)
        print(f"[phonepad] disconnected: {peer} (inputs reset)", flush=True)
    return ws


async def on_cleanup(app: web.Application) -> None:
    ui: UInput = app["gamepad"]
    reset_gamepad(ui)
    ui.close()


def main() -> None:
    ui = create_gamepad()
    app = web.Application()
    app["gamepad"] = ui
    app.router.add_get("/", handle_index)
    app.router.add_get("/ws", handle_ws)
    app.on_cleanup.append(on_cleanup)

    ip = get_lan_ip()
    print(f"[phonepad] Virtual Xbox 360 controller active ({ui.device.path})")
    print(f"[phonepad] Open on your Android phone: http://{ip}:{PORT}")
    print("[phonepad] Press Ctrl+C to stop.", flush=True)
    web.run_app(app, host="0.0.0.0", port=PORT, print=None)


if __name__ == "__main__":
    main()
