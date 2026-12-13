# Writing a phased plan

Read in a planning session only (plan mode, or the user asks for a plan). Build windows read `planning_readme.md`.

## When
- Every plan is a phased plan: a small tool gets one phase, same files and flow. A fix with no plan is done in one window, no plan files.

## Planning session
- Talk first: answer what the user asks. **The user says when the plan is ready.**
- Ask the user's decisions (what goes in, behavior choices) with buttons; write the answers in the plan as decided.
- Keep only what is relevant to Max and this user. Something hard or doubtful in Max is not cut silently: say why, let the user
  choose (later phase, or out).
- Look in `lib/` and the existing tools first: what can be reused, and what moves to `lib/` because the new tool is its 2nd user.
- Before the user approves, review the draft once: each phase fits one window (not tiny, not too big), risk first, each phase
  usable, every phase has "Read first" with line ranges, tests only what the phase adds, no step that retypes movable code, every
  decision lands in a phase or in "Later", no placeholders (TBD, "like phase 2", "handle errors" without how). Write what the
  review changed in one short list at the top of this session's plan file (not in PLAN_<tool>.md).
- On approval: save `planning/PLAN_<tool>.md` and an empty `planning/PROGRESS_<tool>.md` (only its `# PROGRESS: <tool>` line).

## Plan layout (under ~10 KB; points to code and docs, never copies them)
1. **Context**: why the tool, what it does, a few lines.
2. **Decisions**: what the user chose.
3. **Analysis**: only what we build and how it maps to Max.
4. **UI**: where it sits, a text sketch, keys, buttons.
5. **Phases**, each: goal; files (new / changed); lib functions to reuse; "Read first" (files with line ranges); test
   (`tests/<tool>_test.ms`, only that phase's checks); hand checks; done when the test passes and the user OKs the hand checks.
   The plan ends with: "Windows: each phase starts the next one itself, see planning/planning_readme.md."
6. **Later, to pick**: ideas left for after, with why.
7. **Checks before writing**: facts to probe in Max (one batch), only what `docs/verified/` does not say.

## Phase rules
- A move to `lib/` is done first, inside the phase that needs it; a Phase 0 of its own only when big. Tests of the tools it
  touches must still pass.
- Every phase ends usable: no button that does nothing yet. Phase 1 already makes the command reachable (macro, icon, toolbar).
- Phase size: what one window finishes before its conversation gets long. A tiny phase joins the one that needs it (each window
  rereads code from zero); one that will not fit is split in the plan.
