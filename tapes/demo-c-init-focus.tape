# demo-c: init focus — real `torec init` huh forms → hooks → status
# the "getting started is easy" cut

Output demo-c-init-focus.gif
Output demo-c-init-focus.txt

Set Shell bash
Set FontSize 18
Set Width 1000
Set Height 640
Set Theme "TokyoNight"
Set WindowBar Colorful
Set BorderRadius 10
Set Margin 16
Set MarginFill "#1a1b26"
Set CursorBlink true
Set TypingSpeed 60ms
Set PlaybackSpeed 1.0

Require git

# setup (off-camera): isolated TR_HOME (no daemon yet — status shows "not running" briefly)
Hide
Type ". ./harness/env.sh && clear"
Enter
Wait
Show

# scene: init — provider, env-safe key, model, autostart decline (real huh forms)
Sleep 800ms
Type "torec init"
Enter
Wait+Screen /conversation analysis/
Sleep 2000ms
Left
Enter
Wait+Screen /AI Provider/
Sleep 1500ms
# browse, then return to anthropic — Backspace 22 below assumes the anthropic key hint
Down
Sleep 700ms
Down
Sleep 600ms
Up
Sleep 500ms
Up
Sleep 700ms
Enter
Wait+Screen /API Key/
Sleep 800ms
Backspace 22
Type "env:TR_DEMO_KEY"
Tab
Enter
Wait+Screen /Start the daemon automatically/
Sleep 1200ms
Type "n"                   # decline: the daemon scene below starts it manually
Wait
Sleep 1500ms

# scene: hooks (one confirm form, real TUI)
Type "torec repo"
Enter
Wait+Screen /recall check on every commit/
Sleep 900ms
Enter
Sleep 900ms
Enter
Sleep 900ms
Enter
Sleep 900ms
Enter
Wait
Sleep 1200ms

# scene: daemon + resolved config
Show
Type "torec serve"
Sleep 900ms
Hide
Ctrl+U                    # drop the theater line: a plain "&" job wedges later TUI scenes (upstream bug)
Type "(setsid torec serve >/dev/null 2>&1 </dev/null &)"  # subshell: never a shell job — no [1]/Done noise, no TUI hang
Enter
Sleep 1400ms
Type "clear"               # wipe redirects + job PID from the visible screen
Enter
Sleep 400ms
Show
Sleep 600ms
Type "torec status"
Enter
Wait
Sleep 1200ms
# one-row reveal: the typed command sits just above the fold in scrollback
ScrollUp 2
Sleep 1400ms
ScrollDown 2              # settle back to the live prompt (extra step clamps harmlessly)
Sleep 2000ms

# hold on the final frame
Sleep 2000ms

# cleanup
Hide
Type "pkill -x torec 2>/dev/null || true"
Enter
Wait
Sleep 400ms
