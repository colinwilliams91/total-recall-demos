# Upstream bugs — handoff for the total-recall (CLI app) repo

**Audience:** an agent session working in `~/Projects/oss/total-recall-group/total-recall`
(the `torec` app). This file lives in the demos repo, written 2026-12-18 after all
three VHS tapes were re-rendered against the styles merge (`main @ fb0e03d`,
"TUI boot-log styling"). Everything below reproduced with `bin/torec` built from
that commit, driven through raw pty probes (fast, seconds) — not vhs renders.

Both bugs already have **workarounds baked into the demo tapes** (listed at the
bottom — keep them until app fixes land). The task is to reproduce, diagnose,
and fix or file issues in the app repo.

---

## Bug 1 — a backgrounded `torec serve` hangs later huh TUI forms

**Symptom.** When the daemon runs as a background job of the same shell
(`torec serve >/dev/null 2>&1 &`), a later `torec repo` in that shell prints
nothing after the command echo and never draws its confirm form — the process
hangs, prompt never returns, no error. Same for the ask-flow TUI fired by the
pre-commit hook during `git commit` (`Total-Recall Check` never appears).

**Real-world shape:** `torec serve &` in one shell, then `torec repo` in that
same shell → silent hang.

**Evidence matrix** (fb0e03d build, demos repo, `harness/env.sh` isolation;
"raw pty" = scripted probe terminal, "vhs" = a real tape render):

| how the daemon is running when the form starts | raw pty: repo/quiz form | vhs render: next TUI |
|---|---|---|
| not running (or started after the scene) | renders | renders |
| launched from *outside* the shell (`subprocess.Popen(start_new_session=True)`) | renders | untested |
| plain background job, stdin = tty | hangs (n=3+, 0 bytes after echo) | hangs (demo-a failures ×3) |
| background job, stdin = /dev/null | hangs | — |
| `setsid torec serve >/dev/null 2>&1 </dev/null &` typed in the same shell | **hangs** (n=4, gaps 5.5–12 s) | **renders** (tape renders 3/3) |
| `(setsid torec serve >/dev/null 2>&1 </dev/null &)` — subshell-wrapped, typed in the same shell | **renders** | **renders** (all tape renders since 2026-12-18) |

The key correlation sharpened by the subshell row: the form hangs whenever the
daemon (or even a sub-second `setsid` wrapper) *registers as a job of the
interactive shell* — the job-table membership itself appears to poison the tty
for later bubbletea forms. A background process that never enters the
interactive shell's job table (spawned from outside, or wrapped in a
subshell so the `&` belongs to a non-interactive subshell) is harmless —
even though it runs in the same session and on the same tty.

**Ruled out:**

- stdin consumption — closing the daemon's stdin does not help.
- port/process — the same binary/port is fine when never jobbed; the
  differentiator is session membership, not the daemon's work.
- `runRepo`'s own code — it has no daemon interaction; the hang emits zero
  output, i.e. it dies inside the huh/bubbletea startup path, before any draw.
- terminal geometry — forms render fine at 17×76 and 17×102 in a raw pty when
  no job-daemon has existed.
- time decay — a 12 s gap between the typed `setsid ... &` line and `torec repo`
  still hangs in the raw pty.

**Unexplained asymmetries (good leads for diagnosis):**

- `torec init`'s forms rendered fine in vhs *while a job daemon ran* (three
  failing demo renders each got all the way through init before repo hung).
  Init writes stdout (splash header, boot-log lines) before/between its forms;
  `torec repo` writes nothing before its form. Does any stdout write before
  `form.Run()` mask the hang?
- The typed `setsid ... &` line hangs a raw pty but not the vhs/ttyd renders.
  Something about ttyd's terminal differs (it answers OSC/DSR queries natively;
  the raw probes answer manually — see reproducer notes).

**Regression suspicion (unproven):** the 2026-12-10 demo renders (previous
binary) completed the same vhs scene with a job daemon. No pty probe was run
against that build — treat as a hint, not fact.

**Suggested investigation:** bubbletea's terminal-query round-trip (OSC 11 /
CSI 6n) at form startup, and what a background job membership changes about the
tty (process-group ownership, `tcgetpgrp`, stopped-group state); also diff
`runInit` vs `runRepo` startup paths around `newHuhForm`/`form.Run()`.

---

## Bug 2 — the ask-flow dismissal keystroke leaks onto the shell prompt

**Symptom.** After the recall-check TUI's "Press any key to continue..." is
dismissed, the keystroke *also* lands on the shell prompt's input line once the
hook/commit finishes and the prompt returns. Visible in the demos' ASCII frame
dumps as a literal `x` sitting at the prompt (`> x`).

**Consequence (this bit the demos repo for a week):** anything scripted after the
dismissal gets prefixed. Our cleanup command `pkill -x torec` executed as
`xpkill -x torec` → command not found → every render silently leaked a daemon
from 2026-12-10 until 2026-12-18.

**Mechanism hypothesis:** the dismissing key is still in the tty input buffer
when the TUI exits; the parent shell's readline then consumes it. Draining input
on exit (or consuming the dismissal key) in the ask flow is the likely fix area.

---

## Reproducer (Bug 1)

Run from the demos repo root (needs `harness/env.sh` + `bin/torec`).
Save as `repro-serve-hang.py`:

```python
#!/usr/bin/env python3
# MODE=job (default; expected: hang) | setsid (expected: hang)
#      | subshell (expected: renders) | popen (control; expected: renders)
#      | none  (control; expected: renders)
import os, pty, select, struct, fcntl, termios, subprocess, time

MODE = os.environ.get("MODE", "job")
DEMO_ROOT = os.path.realpath(os.getcwd())
pid, fd = pty.fork()
if pid == 0:
    os.execvp("bash", ["bash"])
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 120, 0, 0))

buf = b""
def service(sec):
    global buf
    end = time.time() + sec
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.05)
        if not r:
            continue
        try:
            data = os.read(fd, 65536)
        except OSError:
            return
        if not data:
            return
        buf += data
        if b"\x1b]11;?" in data:
            os.write(fd, b"\x1b]11;rgb:1a1a/1b1b/2626\x1b\\")   # dark bg reply
        if b"\x1b[6n" in data:
            os.write(fd, b"\x1b[1;1R")                            # cursor report

def send(s):
    os.write(fd, s.encode())

service(2.0)
send(". ./harness/env.sh\r"); service(2.5)
if MODE == "job":
    send("torec serve >/dev/null 2>&1 &\r")
elif MODE == "setsid":
    send("setsid torec serve >/dev/null 2>&1 </dev/null &\r")
elif MODE == "subshell":
    send("(setsid torec serve >/dev/null 2>&1 </dev/null &)\r")
elif MODE == "popen":
    subprocess.Popen(
        [os.path.join(DEMO_ROOT, "bin", "torec"), "serve"],
        cwd=DEMO_ROOT, stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        start_new_session=True,
        env={**os.environ,
             "TR_HOME": os.path.join(DEMO_ROOT, ".tmp-tr-home"),
             "PATH": os.path.join(DEMO_ROOT, "bin") + ":" + os.environ["PATH"]})
service(2.5)
send("clear\r"); service(1.0)
buf = b""
send("torec repo\r")

deadline, saw = time.time() + 8.0, False
while time.time() < deadline:
    service(0.3)
    if b"Enable pre-commit hook?" in buf or b"recall check on every commit" in buf:
        saw = True
        break
print(f"MODE={MODE} -> repo form rendered: {saw}")

os.system("pkill -x torec 2>/dev/null")
send("\x03"); service(0.5)
send("exit\r"); time.sleep(0.2)
try:
    os.kill(pid, 15)
except ProcessLookupError:
    pass
```

Machine-verified expectations on the fb0e03d build:
`job -> False`, `setsid -> False`, `subshell -> True`, `popen -> True`,
`none -> True`.

Quirks that cost us hours — don't repeat them: a raw pty needs a real window
size (a 0×0 pty breaks huh's layout silently); probe keystrokes must be real
terminal bytes — `\r` for Enter (raw-mode bubbletea reads `\n` as Ctrl+J),
`\x7f` for Backspace; and the OSC 11 / CSI 6n replies above are required or
the TUI stalls at a bare footer line.

---

## Demos-repo workarounds currently in place (do not remove prematurely)

- **All three tapes** keep the on-camera `torec serve` theater but launch the
  real daemon via a subshell: hidden `Ctrl+U` discards the typed line, then
  `(setsid torec serve >/dev/null 2>&1 </dev/null &)` runs it. This form is
  belt-and-braces: the daemon never enters the interactive shell's job table,
  so no `[1] PID` / `[1]+ Done` notices leak onto the screen (bash reports
  finished jobs one prompt *after* any `clear`, so job notices otherwise
  survive into the visible scenes), and the raw-pty form hang does not
  trigger either.
- **demo-a** additionally: daemon boots *after* the repo scene, and a hidden
  `clear` follows the `go install` scene (see appendix).
- **Both quiz tapes** wipe the leaked dismissal key with a hidden `Ctrl+U`
  after the final hold, and cleanup is `pkill -x torec` followed by a `Wait`
  so the kill completes before the tape ends.

## Appendix — vhs screen-model corruption (NOT an app bug; context only)

While isolating Bug 1 we hit a separate, vhs-internal issue: a `go install`
scene (long foreground child writing to the tty) corrupts vhs v0.12.1's screen
model when window chrome (`Set Margin/WindowBar/BorderRadius`) or a live
daemon is present; the next output-less TUI (`torec repo`) then never matches
`Wait+Screen` and the render fails with stale "last value" lines. Raw pty
probes of identical sequences always pass — the app is fine. The demo tape
works around it with a hidden `clear` after the install scene. Do not chase
this in the app repo; if it recurs it belongs upstream at charmbracelet/vhs.

Environment for all of the above: app `main @ fb0e03d`; demos repo `master-03`
(on-camera commits up to `e707b0c`); vhs v0.12.1, ttyd, ffmpeg; Linux; TERM
xterm-256color; terminals measured 17 rows × 76 cols under demo chrome.
