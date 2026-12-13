---
name: max-dev
description: Step-by-step workflow for writing or changing any Alec Tools code for 3ds Max 2027 — MAXScript tools, Python caddies, lib helpers, macros or their tests. Use it at the start of every coding task in this repo, before writing or editing any .ms or .py file, even for a small fix or a one-line change. It says which docs to read for the kind of tool at hand, which existing file to copy as the template, how to verify Max class and property names through 3dsmax-mcp instead of guessing, and how to run probes and tests without wasting runs.
---

# Writing Alec Tools code

CLAUDE.md holds the rules (naming, renderers, Esc, lib reuse). This skill is the order of work. Skipping a step here usually costs more time than the step: a guessed property name or an unread pattern section turns into whole debug cycles inside Max.

One task per session. Plan mode only for big tasks.

## 1. Read before writing

Pick the rows that match the task and read those doc sections first:

| Task touches | Read | Copy as template |
|---|---|---|
| any MAXScript at all | `docs/verified/maxscript.md` (always) | — |
| a caddy (Qt panel with options) | `docs/patterns/caddy.md`, `docs/patterns/caddy-help.md`, `docs/patterns/caddy-look.md` | `tools/create/bbox.ms` + `tools/create/bboxCaddy.py`, or `tools/transform/distribute.ms` + `tools/transform/distributeCaddy.py` |
| Esc, Cancel, key handling, closing | `docs/patterns/esc.md` (Esc near MAXScript run from Qt can crash Max) | — |
| a popup at the mouse | `docs/patterns/caddy.md` | `tools/transform/typeTransform.ms` + `tools/transform/typeTransformCaddy.py` |
| picks or clicks in a viewport | `docs/patterns/viewport.md`, `docs/verified/viewport-picks.md` | `tools/transform/distribute.ms` (picks from a caddy), `tools/measure/measureAngle.ms` (a measuring `tool`) |
| macros, shortcuts, icons | `docs/patterns/macros.md`, `docs/verified/macros.md` | any `AlecTools/macros/*.mcr` |
| the toolbar | `docs/patterns/toolbar.md` | — |
| materials, maps, lights, render | `docs/verified/materials.md` (+ `sme.md`, `lights.md`) | `tools/convert/universalConverter.ms` |
| poly/mesh/spline editing | `docs/verified/edit-poly.md` (+ `splines.md`, `poly-build.md`); cover Editable Poly AND the Edit Poly modifier | — |
| nodes, bounds, rays, layers | `docs/verified/nodes.md` | — |

Other topics: `docs/max-verified.md` and `docs/patterns.md` are indexes of those folders. Read only the files the task needs.

Then grep `AlecTools/lib/` for an existing helper before writing one (`docs/lib-index.md` is the map). Never read a whole file over ~10 KB: grep, then read the range.

## 2. Verify names in Max — never guess

Any class, property, method or behavior you have not seen in `docs/verified/`, in this repo's code, or in the Autodesk MAXScript docs is unverified. Verify it first: the docs, then one probe call (§ 3).

- Batch every question into **one** `run_python` call (`mx.tools.execute_maxscript(code=...)`, see `max-test`) (or one probe file) that prints labeled lines; one round trip instead of five.
- Typical probes: `classOf x`, `superClassOf x`, `getPropNames x`, `isProperty x #name`, `showClass "VRay*"`, `hasProperty`, creating the object and reading a default back.
- A probe that creates scene objects, changes settings or assigns materials must run through the `max-test` skill's runner (it works in an empty one). A pure lookup (`showClass`, `classOf` of a new material) may run directly.
- Check the Autodesk online MAXScript docs before concluding something is impossible or asking the user.
- A newly verified fact that cost real effort goes into the matching `docs/verified/*.md` file only after it was actually checked in Max.
- Renderers: V-Ray and Arnold are not on every machine. Guard with `AlecTools_hasVRay()` / `AlecTools_hasArnold()`, and everything created must work on GPU.

## 3. Probe only a missing fact

Probe only when `docs/verified/`, the repo's code and the Autodesk docs do not answer it: **one** batch per task, before writing. Ask the user with a button before the first use of Max (CLAUDE.md "Testing"); that one yes covers the probe batch and the final test run. Tell them when Max is free: after the probes if a long stretch of writing follows, and after the last run.

For behavior questions ("does `polyop` work on an Edit Poly modifier?", "what does this return on Esc?"), write a small `.ms` snippet to the scratchpad, run it through the `max-test` skill, and read the printed lines. Do this *before* designing the tool around an assumption. Never run experimental code in the user's scene directly.

## 4. Write the test only as big as the change

- A fix, rename, text or UI change: no test (pyflakes for `.py`).
- A behavior change: add only the checks for that behavior to the existing test (grep the label, read that range, append).
- A new tool: a short `tests/<tool>_test.ms`, 10-20 checks, built on `tests/testLib.ms` (`T_check`, `T_near`, `T_end`). Creates and deletes its own objects, never saves the scene. Helpers as `global X = fn ...`.
- A tool that touches poly/mesh/spline covers both the editable object and the modifier.

## 5. Run budget

- Default: **one** test run per task (the probe batch of § 3 is apart), at the end, after all code is written and pyflakes passed: `.tools/python/python.exe -m pyflakes AlecTools`.
- No run for docs, renames, text, macros/icons/toolbar, or what pyflakes already checks.
- Fix **all** failures from one run, then rerun only that file. After 2 failed reruns, stop and report to the user.
- Never run other tools' tests to be safe. `caddyPattern_test` only when `AlecTools_caddy.py` changed.
- `max-test` reloads Alec Tools and returns only failures: no other log reader, no re-reading the log.
- A change in `core/` needs a Max restart: stop and tell the user instead of re-running into stale code.
- A test failing on a leftover hidden caddy means an exception between create and show: fix that, not the test.

When a test fails or the user reports a bug, find the cause before changing code:
- Read the whole failure and any Listener exception; check the recent diff and compare with a similar tool that works.
- Write one hypothesis in the reply: "X fails because Y". If the code can't confirm it, one probe batch (§ 3), not a guessed fix inside a test run.
- One fix for that cause; no extra changes bundled in.
- A second fix that fails means the approach is likely wrong: stop and talk it over with the user instead of trying a third.

## 6. Done means

- If the change needed a test, it ran via `max-test` with **0 failures** — never claim a tool works before that.
- A bug counts as fixed only when the original symptom was checked (a test check for it, or a hand check for the user), not because the code changed.
- Before the final reply, go back through the request (or the plan phase) point by point: say what is done, what is not, what only the user can check by hand.
- No "should work" / "probably fixed" in the final reply: either "the test passed" or "not tested, because ...".
- Anything involving real key presses or mouse (Esc, shortcuts, clicks, drags) additionally gets a short list of hand checks for the user; a passing test does not prove a real key press.
- Macro is thin (one call into `lib/common.ms`), names follow `AlecTools_` / `Alec<Tool>_`, no empty `try...catch()`, no dead code, everything in English.
- No commit, no mzp build, no push — those happen only through the user's `/release`.
