---
name: brainstorm
description: Use in plan mode (ask first whether to brainstorm) or when the user types /brainstorm: a new Alec Tools idea that needs its design settled before planning or code.
---

# Brainstorm a tool

Goal: settle the decisions that otherwise surface mid-coding (and cost Max runs) while they are still cheap. No code, no edits to the repo until the user approves the design.

## In plan mode: ask first

First message of a plan-mode task: `AskUserQuestion` "Brainstorm first or straight to the plan?" with two options: "Brainstorm first", "Straight to the plan". Ask once. On "Straight to the plan", stop following this skill.

## 1. Look before asking

Read only what the idea touches: the closest existing tool in `tools/<group>/`, `docs/lib-index.md` for helpers to reuse, the matching `docs/patterns/` file (`caddy.md`, `viewport.md`, `esc.md`, `macros.md`, `toolbar.md`). Don't ask what the code or the user's message already answers. If the idea is really several tools, say so and brainstorm the first one only.

## 2. One round of questions

Ask only what changes the design and that you can't settle from the code or a sensible default, all in one `AskUserQuestion` call (up to 4 questions, recommended option first). Decide everything else yourself and mark it as a default in the design. If nothing is open, skip the questions.

## 3. The whole design at once

One message, a few lines per section, skipping sections that don't apply. Mark each choice you made yourself `(default)` so the user corrects only what is wrong. If there is a real choice between ways to build it, name the one you picked and the alternative in one line; add no options or modes the user didn't ask for.

1. **What it does** and how it starts: direct action, viewport click tool, or caddy.
2. **Caddy options** (if any): fields, defaults, what is remembered (in memory only).
3. **Keys and mouse**: what a click, right click, Ctrl and Esc do (per `docs/patterns/esc.md`); the macro toggles the caddy.
4. **Objects**: which types it accepts. Editable Poly vs Edit Poly, Editable Mesh vs Edit Mesh, spline vs Edit Spline handled explicitly; V-Ray / Arnold if it touches materials, maps, lights or render settings.
5. **Reuse**: `lib/` helpers it calls; logic that should move to `lib/`.
6. **Reach**: `Group - Name`, icon (a real `:/Icons/...`, to be checked during coding), on the toolbar or not.
7. **Test**: the 10-20 checks the test will make; what only a hand check can cover.

Apply the user's corrections and show only the sections that changed. No TBD left when the user approves.

## 4. Result

- In plan mode: read `planning/planning_write.md`; the design becomes the Decisions and UI of a phased `PLAN_<tool>.md` (one phase for a small tool), written in the plan file and saved to `planning/` with an empty `PROGRESS_<tool>.md` on approval. The user says when the plan is ready.
- Outside plan mode: write it to `planning/<TOOL>_design.md` and stop. The user decides what comes next (build it, or a phased plan).

No commit, no code, no starting `max-dev` from here.
