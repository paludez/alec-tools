---
name: max-dev
description: Step-by-step workflow for writing or changing any Alec Tools code for 3ds Max 2027 — MAXScript tools, Python caddies, lib helpers, macros or their tests. Use it at the start of every coding task in this repo, before writing or editing any .ms or .py file, even for a small fix or a one-line change. It says which docs to read for the kind of tool at hand, which existing file to copy as the template, how to verify Max class and property names through 3dsmax-mcp instead of guessing, and how to run probes and tests without wasting runs.
---

# Writing Alec Tools code

CLAUDE.md holds the rules (naming, renderers, Esc, lib reuse). This skill is the order of work. Skipping a step here usually costs more time than the step: a guessed property name or an unread pattern section turns into whole debug cycles inside Max.

## 1. Read before writing

Pick the rows that match the task and read those doc sections first:

| Task touches | Read | Copy as template |
|---|---|---|
| any MAXScript at all | `docs/max-verified.md` § MAXScript language (short, always) | — |
| a caddy (Qt panel with options) | `docs/patterns.md` § Caddy tools, § Caddy help | `tools/create/bbox.ms` + `tools/create/bboxCaddy.py`, or `tools/transform/distribute.ms` + `tools/transform/distributeCaddy.py` |
| Esc, Cancel, key handling, closing | `docs/patterns.md` § Esc on a caddy — mandatory, no exceptions | — |
| a popup at the mouse | `docs/patterns.md` § Caddy tools | `tools/transform/typeTransform.ms` + `tools/transform/typeTransformCaddy.py` |
| picks or clicks in a viewport | `docs/patterns.md` § Viewport tools; `docs/max-verified.md` § Viewport tools and picks | `tools/transform/midBetween.ms` (picks), `tools/measure/measureAngle.ms` (a measuring `tool`) |
| macros, shortcuts, icons | `docs/patterns.md` § Macros | any `AlecTools/macros/*.mcr` |
| the toolbar | `docs/patterns.md` § Toolbar | — |
| materials, maps, lights, render | `docs/max-verified.md` § Materials and maps | `tools/convert/universalConverter.ms` |
| poly/mesh/spline editing | `docs/max-verified.md` § Edit Poly; cover Editable Poly AND the Edit Poly modifier | — |
| nodes, bounds, rays, layers | `docs/max-verified.md` § Nodes, bounds and rays | — |

Then grep `AlecTools/lib/` for an existing helper before writing one. The lib list in CLAUDE.md is the map; the function you are about to write often exists.

## 2. Verify names in Max — never guess

Any class, property, method or behavior you have not seen in `docs/max-verified.md`, in this repo's code, or in the Autodesk MAXScript docs is unverified. Code written from an unverified name fails inside Max, where every retry is slow — so verify first, in one cheap call.

- Batch every question into **one** MCP `execute_maxscript` call (or one probe file) that prints labeled lines; one round trip instead of five.
- Typical probes: `classOf x`, `superClassOf x`, `getPropNames x`, `isProperty x #name`, `showClass "VRay*"`, `hasProperty`, creating the object and reading a default back.
- A probe that creates scene objects, changes settings or assigns materials must run through the `max-test` skill's runner (it holds the user's scene and works in an empty one). A pure lookup (`showClass`, `classOf` of a new material) may run directly.
- Check the Autodesk online MAXScript docs before concluding something is impossible or asking the user.
- A newly verified fact that cost real effort goes into `docs/max-verified.md`, in its section, only after it was actually checked in Max.
- Renderers: V-Ray and Arnold are not on every machine. Guard with `AlecTools_hasVRay()` / `AlecTools_hasArnold()`, and everything created must work on GPU.

## 3. Probe, then write

For behavior questions ("does `polyop` work on an Edit Poly modifier?", "what does this return on Esc?"), write a small `.ms` snippet to the scratchpad, run it through the `max-test` skill, and read the printed lines. Do this *before* designing the tool around an assumption. Never run experimental code in the user's scene directly.

## 4. Write the tool and its test together

The test is part of the change, not an afterthought. Rules for the test file are in `.claude/skills/max-test/SKILL.md` § Writing a test — read it before writing the first test of the session. The non-negotiables:

- `tests/<tool>_test.ms`, creates and deletes its own objects, never saves the scene.
- `PASS <label>` / `FAIL <label>` per check; the last lines are the failure count, then one `FAIL <label>` per failure.
- Helpers as `global X = fn ...` (MCP runs in global scope).
- A tool that touches poly/mesh/spline covers both the editable object and the modifier.

## 5. Iterate without waste

- Run the test through the `max-test` skill. It reloads Alec Tools itself and returns only failures — do not write another log reader or re-read the log.
- Fix **all** reported failures from one run before re-running; re-run only the one test.
- A change in `core/` needs a Max restart: stop and tell the user instead of re-running into stale code.
- For `.py` files, run pyflakes before touching Max: `.tools/python/python.exe -m pyflakes AlecTools`. A syntax error found in Max costs a full round trip; pyflakes finds it in a second.
- If a test fails on a leftover hidden caddy (an old-class child of the Max window), the cause is an earlier exception between create and show — fix that, don't patch the test.

## 6. Done means

- The test ran via `max-test` with **0 failures** — never claim a tool works before that.
- Anything involving real key presses or mouse (Esc, shortcuts, clicks, drags) additionally gets a short list of hand checks for the user; a passing test does not prove a real key press.
- Macro is thin (one call into `lib/common.ms`), names follow `AlecTools_` / `Alec<Tool>_`, no empty `try...catch()`, no dead code, everything in English.
- No commit, no mzp build, no push — those happen only through the user's `/release`.
