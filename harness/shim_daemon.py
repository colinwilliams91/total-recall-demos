#!/usr/bin/env python3
# Scripted shim daemon for the quiz-flow tape (demo-b).
#
# The real daemon's answer-time feedback comes from a live AI call; the demo
# harness has no provider key, so that call fails and the TUI drops the
# explanation line. The tape spec (add-vhs-tui-demos, tui-demo-tapes)
# sanctions a scripted shim mirroring the real TUI frames: this server answers
# the routes the ask session and the hooks actually hit. No key, no network,
# no DB — the real `torec ask` binary renders every frame.
#
# Route shapes mirrored from cmd/torec/ask.go + internal/engine/server.go:
#   GET  /health                                 -> {"ok":true}
#   POST /hooks/pre-commit|commit-msg|pre-push   -> {"ok":true}
#   GET  /recall/next?repo&branch                -> the canned question
#   POST /recall/select?feedback=true&repo&branch -> verdict + canned
#        explanation, after a short pause so the "Evaluating..." frame
#        renders with the same beat the real AI call has
#   GET  /recall/bonus                           -> 204 (no offer; the ask
#        session ends exactly as it does without resurfacing)
#
# Launch hidden from the tape, wrapped in a subshell so it never registers
# as the render shell's job:
#   (setsid python3 harness/shim_daemon.py >/dev/null 2>&1 </dev/null &)
# Stale instances are pkilled by harness/env.sh at render start.

import json, os, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = int(os.environ.get("SHIM_PORT", "7331"))
EVAL_DELAY = float(os.environ.get("SHIM_EVAL_DELAY", "1.1"))
DEBUG = os.environ.get("SHIM_DEBUG") == "1"

QUESTION = "What does the S in SOLID stand for?"
CHOICES = [
    "Single Responsibility Principle",
    "Sequential Retrieval Pattern",
    "Safe Refactoring Protocol",
    "Stable Release Policy",
]
CORRECT_INDEX = 0
# Trailing newline: the TUI renders the feedback verbatim below the verdict —
# the extra row separates the explanation from the shell output that follows
# (the commit summary), per maintainer request.
FEEDBACK = ("The S in SOLID is Single Responsibility — "
            "a module should have one reason to change.\n")


class Shim(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        if DEBUG:
            print("[shim] %s" % (fmt % args), file=sys.stderr)

    def _json(self, code, obj):
        body = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _drain(self):
        try:
            n = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            n = 0
        if n:
            self.rfile.read(n)

    def do_GET(self):
        path = self.path.split("?")[0]
        if path == "/health":
            # real daemon shape: {"status":"ok"} — torec status rejects anything else
            self._json(200, {"status": "ok"})
        elif path == "/recall/next":
            self._json(200, {
                "id": 1,
                "question_type": "multiple_choice",
                "question": QUESTION,
                "choices": CHOICES,
            })
        elif path == "/recall/bonus":
            self.send_response(204)
            self.end_headers()
        else:
            self._json(404, {"error": "not found"})

    def do_POST(self):
        self._drain()
        path = self.path.split("?")[0]
        if path.startswith("/hooks/"):
            self._json(200, {"ok": True})
        elif path == "/recall/select":
            time.sleep(EVAL_DELAY)  # mirror the real AI-call beat
            self._json(200, {
                "ok": True,
                "correct": True,  # the tape answers "1" -> choice 0
                "correct_index": CORRECT_INDEX,
                "correct_answer": CHOICES[CORRECT_INDEX],
                "feedback": FEEDBACK,
            })
        elif path.startswith("/recall/bonus/"):
            self._json(200, {"ok": True})
        else:
            self._json(404, {"error": "not found"})


if __name__ == "__main__":
    print(f"[shim] listening on 127.0.0.1:{PORT}", file=sys.stderr)
    sys.stderr.flush()
    ThreadingHTTPServer(("127.0.0.1", PORT), Shim).serve_forever()
