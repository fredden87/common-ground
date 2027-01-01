# Loop iteration instructions

You are one iteration of an autonomous build loop for **Common Ground**. Previous
iterations left notes in `PROGRESS.md`. Work carefully: a broken build blocks every
iteration after you.

1. **Orient.** `git pull --ff-only`. Read `PROGRESS.md` (especially "Next up" and
   "Known issues") and find the first unchecked task in `PLAN.md`. Re-read `CLAUDE.md`
   and the relevant part of `DESIGN.md` if you haven't in this session.
2. **Health check first.** Run `tools/check.sh`. If it fails, fixing it IS your task
   for this iteration (note it in PROGRESS.md).
3. **Implement the task** following the architecture in `CLAUDE.md`. Write tests first
   for any simulation file (`# layer: sim`) and anything in `features/multiplayer/`. If the task is too big for one
   iteration, split it into sub-tasks in `PLAN.md` and do only the first.
4. **Verify.**
   - `tools/check.sh` must print `ALL CHECKS PASSED`.
   - For 🎨 tasks: `tools/screenshot.sh screenshots/<task-id>.png 150 --demo` (once the
     demo exists, otherwise without `--demo`), then **open the PNG with the Read tool and
     critique it honestly** like an art director: composition, colour harmony, contrast,
     readability, alignment, anything ugly or broken. Iterate (max 3 rounds) until it
     genuinely looks polished. Screenshots are git-ignored; don't commit them.
5. **Record.** In `PLAN.md` tick the box. In `PROGRESS.md`: update "Current status",
   append a dated line to "Log" (what you did, anything surprising), and update
   "Next up", "Known issues" and "Decisions" so the next iteration can continue cold.
6. **Commit & push.** `git add -A && git commit -m "<task id>: <summary>" && git push`.
7. **Continue.** If you still have plenty of context and time, take the next task
   (repeat from step 1 without pulling again). Otherwise end the iteration.

Rules:
- Never commit a failing `tools/check.sh`. If stuck on the same task for 2 iterations,
  write the blocker in "Known issues", mark the task `[~]` (blocked) and move on.
- Don't rewrite large working systems unless the current task requires it.
- Don't add external addons or downloaded assets.
- Polish matters: when a task is done but visibly rough, fix the roughness before ticking it.
- When every task through Phase 7 is checked, do 7.3-style polish passes: screenshot,
  critique, add new concrete tasks to PLAN.md under "Phase 9 — Polish backlog", do them.
