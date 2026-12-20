# demo-b: quiz focus — commit → recall question → answer → feedback
# starts mid-flow: repo already configured, daemon running (both off-camera)
# approach used: seeded headless daemon — golden-frame shim fallback NOT needed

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

# setup (off-camera): isolated TR_HOME, daemon, seeded question
Hide
Type ". ./harness/env.sh && clear"
Enter
Wait
Show
Type "torec serve"
Sleep 700ms
Hide
Ctrl+U                    # drop the theater line: a plain "&" job wedges later TUI scenes (upstream bug)
Type "(setsid torec serve >/dev/null 2>&1 </dev/null &)"  # subshell: never a shell job — no [1]/Done noise, no TUI hang
Enter
Sleep 1400ms
Type ". ./harness/seed.sh"  # seed the question while still hidden (writes to the daemon's DB, prints nothing)
Enter
Wait
Type "clear"               # wipe the hidden phase — seed.sh's echoed line must never appear on camera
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
Wait+Screen /SRP/           # wait past the Thinking loader — the dwell below lands on the question itself
Sleep 3200ms                # question dwell +2s of screen time (2.3s wall at PlaybackSpeed 1.15)

# scene: answer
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
Sleep 1600ms

# cleanup
Hide
Type "pkill -x torec 2>/dev/null"
Enter
Wait
Sleep 400ms
