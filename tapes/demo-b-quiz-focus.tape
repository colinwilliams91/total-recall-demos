# demo-b: quiz focus — commit → recall question → answer → feedback
# starts mid-flow: repo already configured, daemon running (both off-camera)
# approach: scripted shim daemon (spec-sanctioned fallback for the feedback
# line) — canned question + canned explanation, no key, no network, no DB;
# the real torec ask binary renders every frame

Output demo-b-quiz-focus.gif
Output demo-b-quiz-focus.txt

Set Shell bash
Set FontSize 20
Set Width 1000
Set Height 640
Set Theme "TokyoNight"
Set WindowBar Colorful
Set BorderRadius 10
Set Margin 16
Set MarginFill "#1a1b26"
Set CursorBlink false
Set TypingSpeed 60ms
Set PlaybackSpeed 1.15

Require git

# setup (off-camera): isolated TR_HOME
Hide
Type ". ./harness/env.sh && clear"
Enter
Wait
Show

# scene: daemon boots — real serve on camera (the binary prints its own boot line)
Type "torec serve"
Enter
Wait+Screen /daemon running/
Sleep 1000ms               # hold on the boot line
Hide
Ctrl+C                     # stop the real serve off-camera; :7331 passes to the shim
Sleep 600ms
Type "(setsid python3 harness/shim_daemon.py >/dev/null 2>&1 </dev/null &)"  # shim: canned quiz + feedback, no key, no network
Enter
Sleep 1400ms
Type "clear"               # wipe the hidden phase — echoed lines must never appear on camera
Enter
Sleep 400ms
Show

# scene: work → git add . → commit → recall check pops up
Sleep 600ms
Type "git add ."
Enter
Wait
# theater safety: a real "git add ." would sweep the demo repo's own renders and
# tape edits into the on-camera commit — quietly undo the staging, keep the work file
Hide
Type "git reset -q && git add scratch-note.md"
Enter
Wait
Show
Type "git commit -m 'fix: handle race in cache.Save'"
Enter
Wait+Screen /Total-Recall Check/
Wait+Screen /S in SOLID/    # wait past the Thinking loader — the dwell below lands on the question itself
Sleep 3900ms                # question dwell +2s of screen time (2.3s wall at PlaybackSpeed 1.15)

# scene: answer
Type "1"
Wait+Screen /Evaluating/
Sleep 400ms
Wait+Screen /Press any key/
Type "1"
Sleep 1200ms

# the dismissing "x" leaks onto the fresh prompt line — wipe it off-camera
Hide
Ctrl+U
Sleep 300ms
Show

# hold on the final frame
Sleep 1600ms

# cleanup
Hide
Type "pkill -x torec 2>/dev/null || true; pkill -f harness/shim_daemon 2>/dev/null || true"
Enter
Wait
Sleep 400ms
