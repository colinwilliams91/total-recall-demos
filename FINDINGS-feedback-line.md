# Findings: the missing explanation line in recorded quiz frames

For the VHS agent. Written 2026-12-20 after verifying the feature's history
and the live path in the main repo (`total-recall`). Everything below is
confirmed against code on `main`, not inferred.

## TL;DR

The post-answer explanation line ("DRY exists to keep one source of truth…")
is a **real, still-implemented feature** — but it is generated **at answer
time by a live AI call**, not stored with the question. Our tape harness
seeds the question via SQL and configures a **dummy API key**, so the
answer-time call fails silently and the TUI degrades to `✓ Correct.` with no
explanation. Pre-seeding a `feedback` value into `memory.db` **cannot** make
the line render — the TUI reads it from the HTTP response body, never the
DB. The spec-compliant fix is the scripted-shim option the tape spec already
sanctions (details below).

## Verified facts (main repo, current `main`)

- **Feature origin**: `openspec/changes/archive/2026-06-23-answer-feedback/`
  ("Phase 4C closes the loop"). Contract: after a terminal answer, the AI
  generates "a brief, direct explanation — naming the correct answer
  explicitly, explaining why it is right"; the ask session blocks on it
  ("Evaluating…") and renders it below the verdict.
- **The path today**:
  1. `cmd/torec/ask.go:427` — the TUI posts the answer to
     `POST /recall/select?feedback=true&repo=…&branch=…` (always; hardcoded).
  2. `internal/engine/server.go:379-385` — the daemon evaluates correctness
     server-side (choice `is_correct` — this is why the seeded question still
     renders the checkmark) and, when `feedback=true`, calls
     `recallEngine.GenerateFeedback` — a **real completion call** against the
     configured provider/model.
  3. `internal/recall/engine.go:218-225` — on any provider error it logs
     `[recall] feedback AI call failed: …` and returns `""` (graceful
     degradation by design: correctness is still recorded).
  4. `cmd/torec/ask.go:560-562` — the view renders the explanation **only
     when the response's `feedback` field is non-empty**.
- **Why our tapes degrade**: `harness/env.sh` writes
  `api_key: env:TR_DEMO_KEY` — a dummy key. The answer-time call goes out
  against the real Anthropic endpoint, fails (401), and the line is dropped.
  The golden view the landing site pins (`TestGoldenAskOfferView.golden`)
  shows the explanation because the golden test seeds the model state
  directly — the view code fully supports the line.
- **Why seeding can't fix it**: the render path is response-body-driven
  (`feedbackMsg.feedback` ← HTTP response). The `questions.feedback` DB
  column is written *by* the answer flow for history/MCP resources; nothing in
  the ask render reads it. A seeded `feedback` value will sit in the DB
  unretrieved.

## What the tape spec allows (and requires)

From the change that governs the tapes (`add-vhs-tui-demos`, spec
`tui-demo-tapes`):

> "Live AI provider calls SHALL NOT occur in any demo (no API key, no network
> to a provider); daemon-dependent flows SHALL use an isolated, pre-seeded
> daemon **or, as a fallback, a scripted shim mirroring the real TUI frames**."
>
> Scenario: No API key required — WHEN the recording environment has no AI
> provider key configured THEN the tape still renders to completion.

So: making the *real* provider call work (real key) is off-limits. The
pre-seeded-daemon option can never produce the explanation line (its
answer-time call always fails under the dummy key). **The scripted shim is
the sanctioned path to a frame that includes the explanation.**

## Recommended approach: shim daemon with a canned feedback payload

Run the real `torec ask` binary against a small stub daemon instead of
`torec serve` for the quiz-flow tape. The stub answers the routes the ask
session actually hits (route inventory from `internal/engine/server.go:105-118`):

- `GET  /health` → `{"ok":true}`
- `POST /hooks/pre-commit`, `/hooks/commit-msg`, `/hooks/pre-push` → ok
  (only if the tape keeps the on-camera commit; hook clients are thin and
  tolerate a simple ok)
- `GET  /recall/next?repo&branch` → the queued question + choices
  (shape: mirror the real handler; or keep `seed.sh` + the real daemon's
  next-handler behavior in mind when scripting it)
- `POST /recall/select?feedback=true&repo&branch` → the verdict + **the
  canned explanation**, JSON keys (from the client decoder,
  `cmd/torec/ask.go:433-437`):
  `{"ok":true, "correct":true, "correct_index":0, "correct_answer":"…", "feedback":"…"}`
- `GET  /recall/bonus` (and `POST /recall/bonus/accept|decline`) → only if
  the tape shows the bonus offer; 204/no-offer otherwise keeps the session
  ending cleanly

The TUI frames are then 100% real (the actual binary renders), the data is
scripted, no keys, no network — exactly the spec's "scripted shim mirroring
the real TUI frames."

## Consistency note: match the site's golden frame if you can

The landing site's demo preview is byte-pinned to the ask goldens, whose
question is the DRY one:

```
What does DRY stand for?
…
✓ Correct.
  DRY exists to keep one source of truth — duplication is where divergent bugs breed.
```

Our seed currently uses the SOLID question.
Switch the seed/shim to the SOLID question if it is not already switched
so the GIF and the site frame tell the same story; write a matching SOLID 
explanation ("The S in SOLID is Single Responsibility — a module should have
one reason to change."). Matching the question and explanation makes the site's swap-in 
(one marked `<img>` line in `site/index.html`, when `demos-v2` publishes) visually continuous.

## Confirming the diagnosis during a render

Run the daemon in a visible split while answering: the failed call prints

```
[recall] feedback AI call failed: …
```

at the moment of submission. That line appearing = this diagnosis confirmed.
If you ever see a missing explanation *without* that log line, the provider
returned empty content instead of erroring (a known failure class with
reasoning-model slugs — see the stats e2e notes in the main repo's
`openspec/changes/archive/2026-12-16-torec-stats/notes.md`) — not applicable
to the dummy-key harness, but worth knowing when testing with real configs.

## Non-options

- Real API key in the harness — violates the tape spec ("no API key, no
  network to a provider") and makes renders nondeterministic/paid.
- Seeding the feedback column — never rendered; see above.
- Recording the degraded checkmark-only frame — would force the landing
  site's golden-pinned preview to be degraded to match, which is the worse
  trade.
