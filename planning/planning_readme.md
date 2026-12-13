# Building a phased plan

For a window started with `Continue planning/PLAN_<tool>.md`. Writing a plan: `planning_write.md`.

## Files
- `PLAN_<tool>.md`: the plan; the user owns it. Read only; changed only when the user asks.
- `PROGRESS_<tool>.md`: what was built (format below). One window at a time on a plan.
- `DONE_PLAN_<tool>.md`, `DONE_PROGRESS_<tool>.md`: a finished tool. Never read unless the user asks.

## What the window reads (each once)
This file; the plan's Decisions, its own phase and the Analysis / UI parts that phase builds; PROGRESS whole (it is kept short).
Then the "Read next" ranges first, grep only for what they miss. Never a whole file over ~10 KB.

## Steps
Do the first phase not "done" in PROGRESS, only that one ("waiting for hand checks" is not done: go on with it).
Code and PROGRESS win over the plan's later names; differences go under "For the next phase".
1. Code and test (`max-dev`, `CLAUDE.md` run budget: all code, pyflakes, one Max run). When it passes, write the phase section
   as "waiting for hand checks" and give the hand checks. A phase with none is done here.
2. The user tries it; fixes happen in this window, one line each in the section.
3. User says it works: section becomes "done", run `tools/plan_time.ps1 <tool>` and write `Took:`. Then **compress PROGRESS**:
   the previous phase's full section becomes one line in "Phases"; anything in it a later phase still needs moves to
   "Decided on the way" in one line. Only this phase stays full.
4. Start the next window: `mcp__ccd_session__start_session`, initiation "user_asked", context "fresh", this folder, no worktree,
   prompt `Continue planning/PLAN_<tool>.md`, title naming the next phase. Stop work on the plan; say in one line it is open, with
   its link. If the app refuses, end with that line in a code block.
5. **Last phase:** no new window. Compress this section too, add `Total:` (the script's total, per phase), rename both files to
   `DONE_PLAN_<tool>.md` / `DONE_PROGRESS_<tool>.md`, and say "That was the last phase, <tool> is finished."

Something broken from an earlier phase is fixed where it is found, one line under "Fixed from earlier phases". A decision that
changes the plan is asked of the user, then written in PROGRESS "Decided on the way". A Max fact found by a probe goes to
`docs/verified/`; PROGRESS only points to it. Moving code: cut line ranges with a script, rename with a scripted replace, read
only the seams; never retype a moved block.

## Time
`tools/plan_time.ps1 <tool>` sums the gaps between events of the "Continue" windows, leaving out gaps over 15 min.

## PROGRESS format (current section about 12 lines, facts, no story)
```
# PROGRESS: <tool>

## Decided on the way (changes to the plan, still true)
- one line each

## Phases
- Phase 0: <name>: done, 0 h 40 min
- Phase 1: <name>: done, 1 h 05 min

## Phase 2: <name>: done | waiting for hand checks | not done
- Took: 1 h 05 min active
- Files: new / changed
- Test: passed | what still fails
- Hand checks: ... (results)
- Fixed after the hand checks: ...
- Fixed from earlier phases: ...
- For the next phase: ...
- Read next: files and functions the next phase needs, with line numbers
```
