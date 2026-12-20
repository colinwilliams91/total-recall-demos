# demo-a: full flow — install → init → repo → serve → commit → recall quiz
# (doubles as the render-time reference for the other variants' shared profile)

Output demo-a-full-flow.gif
Output demo-a-full-flow.txt

Set Shell bash
Set FontSize 20
Set Width 1100
Set Height 640
Set Theme "TokyoNight"
Set WindowBar Colorful
Set BorderRadius 10
Set Margin 16
Set MarginFill "#1a1b26"
Set CursorBlink true
Set TypingSpeed 60ms
Set PlaybackSpeed 1.0
Set WaitTimeout 60s

Require git
Require go

# ── setup (off-camera): env only — the daemon must not exist during the
# go-install scene (install + live daemon wedges the later huh forms) ──
Hide
Type ". ./harness/env.sh && clear"
Enter
Wait                       # prompt back: env ready
Show

# ── install ──
Type "go install github.com/colinwilliams91/total-recall/cmd/torec@latest"
Enter
Hide
Wait                       # hidden: wait for install to finish
Show
Type "torec --version"
Enter
Wait
Sleep 600ms

Hide
Type "clear"               # screen reset — the go-install scene leaves vhs's screen model stale;
Enter                      # the form scenes ahead need a clean slate (invisible to the viewer)
Wait
Show

# ── init (real huh forms) ──
Type "torec init"
Enter
Wait+Screen /conversation analysis/
Sleep 800ms
Left
Enter
Wait+Screen /AI Provider/
Sleep 800ms
Enter
Wait+Screen /API Key/
Sleep 600ms
Backspace 22
Type "env:TR_DEMO_KEY"
Tab
Enter
Wait+Screen /Start the daemon automatically/
Sleep 1000ms
Type "n"               # decline: the serve scene below starts it manually
Wait
Sleep 1000ms

# ── hooks in this repo ──
Sleep 600ms
Type "torec repo"
Enter
Wait+Screen /recall check on every commit/
Sleep 500ms
Enter
Sleep 500ms
Enter
Sleep 500ms
Enter
Sleep 500ms
Enter
Wait
Sleep 900ms

# ── daemon (the repo boot log just said: run 'torec serve') ──
Type "torec serve"
Sleep 700ms
Hide
Ctrl+U                    # drop the theater line: a plain "&" job wedges later TUI scenes (upstream bug)
Type "(setsid torec serve >/dev/null 2>&1 </dev/null &)"  # subshell: never a shell job — no [1]/Done noise, no TUI hang
Enter
Sleep 1400ms
Type "clear"               # wipe the job notice from the visible screen
Enter
Sleep 400ms
Show
Sleep 400ms

# ── daemon live ──
Type "torec status"
Enter
Wait
Sleep 900ms

# ── commit → recall question ──
Hide
Type ". ./harness/seed.sh && clear"
Enter
Wait
Show
Sleep 400ms
Type "git commit -m 'feat: exponential backoff note'"
Enter
Wait+Screen /Total-Recall Check/
Sleep 800ms
Type "1"
Wait+Screen /Evaluating/
Sleep 400ms
Wait+Screen /Press any key/
Type "x"
Sleep 1200ms

# the dismissing "x" leaks onto the fresh prompt line — wipe it off-camera
Hide
Ctrl+U
Sleep 300ms
Show

# hold on the final frame
Sleep 1400ms

# cleanup
Hide
Type "pkill -x torec 2>/dev/null"
Enter
Wait
Sleep 400ms
