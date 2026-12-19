#!/usr/bin/env python3
"""Small OpenAI-compatible mock server for local SAM Chat integration checks."""

import argparse
import html
import json
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

API_KEY = "test-key"


class Handler(BaseHTTPRequestHandler):
    server_version = "SAMChatMock/1.0"

    def log_message(self, format, *args):
        sys.stderr.write("[mock] " + (format % args) + "\n")

    def _json(self, status, payload):
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _authorized(self):
        return self.headers.get("Authorization") == f"Bearer {API_KEY}"

    def _unauthorized(self):
        self._json(401, {"error": {"message": "mock: invalid api key"}})

    def do_GET(self):
        parsed = urlsplit(self.path)
        if self.path == "/health":
            self._json(200, {"ok": True})
            return
        if parsed.path.rstrip("/") == "/search":
            query = parse_qs(parsed.query).get("q", [""])[0].strip()
            if not query:
                self._json(400, {"error": {"message": "mock: missing search query"}})
                return
            escaped = html.escape(query, quote=True)
            rss = f"""<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0"><channel><title>SAM Chat mock search</title>
<item>
<title>Mock result for {escaped}</title>
<link>https://example.com/mock-search</link>
<description>&lt;p&gt;Mock search snippet for {escaped}&lt;/p&gt;</description>
</item>
<item>
<title>Second result for {escaped}</title>
<link>https://example.org/second</link>
<description>Another mock result.</description>
</item>
</channel></rss>""".encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/rss+xml; charset=utf-8")
            self.send_header("Content-Length", str(len(rss)))
            self.end_headers()
            self.wfile.write(rss)
            return
        if self.path.rstrip("/") == "/v1/models":
            if not self._authorized():
                self._unauthorized()
                return
            self._json(
                200,
                {
                    "object": "list",
                    "data": [
                        {"id": "mock-stream", "object": "model"},
                        {"id": "mock-json", "object": "model"},
                    ],
                },
            )
            return
        self._json(404, {"error": {"message": "mock: unknown GET endpoint"}})

    def do_POST(self):
        if self.path.rstrip("/") != "/v1/chat/completions":
            self._json(404, {"error": {"message": "mock: unknown POST endpoint"}})
            return
        if not self._authorized():
            self._unauthorized()
            return

        try:
            length = int(self.headers.get("Content-Length", "0"))
            payload = json.loads(self.rfile.read(length) or b"{}")
        except (ValueError, json.JSONDecodeError):
            self._json(400, {"error": {"message": "mock: invalid request JSON"}})
            return

        if payload.get("stream") is not True:
            self._json(400, {"error": {"message": "mock: expected stream=true"}})
            return

        model = payload.get("model")
        if model == "mock-json":
            self._json(
                200,
                {
                    "choices": [
                        {
                            "index": 0,
                            "message": {"role": "assistant", "content": "非流式回复"},
                        }
                    ]
                },
            )
            return

        if model != "mock-stream":
            self._json(404, {"error": {"message": "mock: unknown mock model"}})
            return

        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream; charset=utf-8")
        self.send_header("Cache-Control", "no-cache")
        self.send_header("Connection", "close")
        self.end_headers()

        events = [
            ": mock keepalive",
            json.dumps({"choices": [{"index": 0, "delta": {"role": "assistant"}}]}),
            json.dumps({"choices": [{"index": 0, "delta": {"content": "你"}}]}),
            json.dumps(
                {"choices": [{"index": 0, "delta": {"reasoning_content": "internal"}}]},
                ensure_ascii=False,
            ),
            json.dumps({"choices": [{"index": 0, "delta": {"content": "好，"}}]}),
        ]
        try:
            for event in events:
                prefix = "" if event.startswith(":") else "data: "
                self.wfile.write((prefix + event + "\n\n").encode("utf-8"))
                self.wfile.flush()
                time.sleep(0.02)
            self.wfile.write(
                (
                    "data: "
                    + json.dumps(
                        {"choices": [{"index": 0, "delta": {"content": "我是 SAM。"}}]},
                        ensure_ascii=False,
                    )
                    + "\n\n"
                ).encode("utf-8")
            )
            self.wfile.write(b"data: [DONE]\n\n")
            self.wfile.flush()
        except (BrokenPipeError, ConnectionResetError):
            pass


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()
    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    print(f"Mock OpenAI server listening on http://127.0.0.1:{args.port}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
