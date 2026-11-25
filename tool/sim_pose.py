#!/usr/bin/env python3
"""Pose helper for the iOS Simulator (development only).

Apple Vision's body-pose request cannot run in the iOS Simulator, so AI Analiz would show
no skeleton there. Simulator builds of the app (see `SimulatorPose` in
ios/Runner/AppDelegate.swift) instead send the video's file path to this helper on
127.0.0.1:8765; it runs the same Vision request on the Mac (tool/sim_pose/pose.swift) and
returns the same JSON. Real iPhones never use it.

usage: python3 tool/sim_pose.py        (leave it running while testing in the simulator)
"""
import json
import os
import subprocess
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tool" / "sim_pose" / "pose.swift"
BIN = ROOT / "build" / "sim_pose" / "pose"
PORT = 8765


def ensure_binary() -> None:
    if BIN.exists() and BIN.stat().st_mtime >= SRC.stat().st_mtime:
        return
    BIN.parent.mkdir(parents=True, exist_ok=True)
    print("compiling", SRC.relative_to(ROOT), "…", flush=True)
    subprocess.run(["xcrun", "swiftc", "-O", str(SRC), "-o", str(BIN)], check=True)


class Handler(BaseHTTPRequestHandler):
    def do_GET(self) -> None:
        url = urlparse(self.path)
        if url.path == "/health":
            return self._send(200, {"ok": True})
        if url.path != "/pose":
            return self._send(404, {"error": "not found"})
        q = parse_qs(url.query)
        path = (q.get("path") or [""])[0]
        fps = (q.get("fps") or ["15"])[0]
        # Only files inside a simulator's data folder (the app's own recordings).
        sims = os.path.expanduser("~/Library/Developer/CoreSimulator/Devices/")
        real = os.path.realpath(path)
        if not real.startswith(sims) or not os.path.isfile(real):
            return self._send(400, {"error": f"not a simulator file: {path}"})
        try:
            float(fps)
        except ValueError:
            return self._send(400, {"error": "bad fps"})
        r = subprocess.run([str(BIN), real, fps], capture_output=True, timeout=300)
        if r.returncode != 0:
            return self._send(500, {"error": r.stderr.decode(errors="replace").strip()})
        track = json.loads(r.stdout)
        print(f"pose ok: {Path(real).name}  frames={len(track['frames'])}", flush=True)
        self._send(200, track)

    def _send(self, code: int, body: dict) -> None:
        data = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *_args) -> None:
        pass


def main() -> int:
    ensure_binary()
    server = ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    print(f"Simulator pose helper on http://127.0.0.1:{PORT} (Ctrl-C to stop)", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
