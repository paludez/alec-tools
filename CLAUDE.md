# Alec Tools

Personal tools for **3ds Max 2027** (2027.1, scene units in cm), used through macroScript buttons and shortcuts, category "Alec Tools". Only Max 2027 matters.

Renderers: **V-Ray and Arnold** (MAXtoA installed). Tools that touch materials, maps, lights or render settings must not assume Standard/Physical materials.

- **V-Ray:** VRayMtl and **OpenPBR**, almost exclusively **V-Ray GPU**: every material and map a tool creates must work on GPU.
- **Arnold:** only **OpenPBR**, with **OSL maps** (not Arnold's own maps unless strictly necessary). Must work on GPU too.

Check real class names in Max before using them, and do not assume both renderers are installed on every machine (`AlecTools_hasVRay` / `AlecTools_hasArnold`).

## Layout

```
AlecTools/            payload, what gets installed
  core/               AlecTools_core.ms: AlecTools_root, AlecTools_path, AlecTools_load, AlecTools_reload
  lib/                shared helpers (AlecTools_*), loaded before the macros, in file-name order (folders too: lib/ucs/ the shared UCS)
  tools/              the tools' logic, loaded on demand by their macros, one folder per macro group:
                      create, model, transform, measure, dimension, material, convert, setup (toolbar, settings), scene (layers, visibility)
  macros/             thin .mcr files: buttons and shortcuts only, they call into tools/
installer/            AlecTools_Load.ms (startup loader), AlecTools_install.ms + mzp.run
tests/                *_test.ms, run inside Max, print PASS/FAIL
tools/build_icons.ps1 draws (make_icons.py) and packs our own icons: icons/*.svg -> AlecTools/icons/AlecTools.rcc
tools/build_mzp.ps1   builds AlecTools.mzp in the repo root (build.bat)
docs/                 patterns/, verified/ (one file per topic), lib-index.md
planning/             every plan is a phased plan: PLAN_<tool>.md + PROGRESS_<tool>.md (DONE_ prefix once finished, never read unasked); writing a plan: read planning/planning_write.md; "Continue planning/PLAN_<tool>.md": read planning/planning_readme.md; each finished phase starts the next window itself; in plan mode, first ask whether to brainstorm (`brainstorm` skill)
alec-docs/            the user's own notes, off limits unless asked
```

**`alec-docs/` is for the user, not for me.** Never read, search or edit it, or use it as context, unless the user asks for it in the current request. Write there only when told to.

## Deployment

- This PC: live. `<userStartupScripts>\AlecTools_Load.ms` loads from the folder in `<userScripts>\AlecTools.root.txt` (the `AlecTools` folder here). After editing, the user presses the "Reload Alec Tools" macro. A change in `core/` needs a Max restart.
- Work laptop (no admin): the user downloads `AlecTools.mzp` from the private GitHub repo `paludez/alec-tools` and drags it into Max.
- Commit, mzp build and push happen only through the user's `/release` skill: **never ask, suggest or remind about them.**
- Never copy files into `usermacros`, never hardcode `getDir #userMacros` or `D:` paths. Reach files with `AlecTools_path "tools/<group>/x.ms"`. Only exception: `AlecTools_removeSavedMacros` in the core.

## Rules for code

- **Before writing or changing any `.ms` or `.py` file, run the `max-dev` skill** and follow its steps.
- **Only the user writes Romanian. Everything of mine is English**: replies, code, comments, UI text, tests, commits, docs.
- MAXScript for macros and anything that touches the scene. Python (pymxs) for files, images, JSON and Qt UI.
- Names: `AlecTools_` for shared helpers, `Alec<ToolName>_` for a tool's own functions.
- Short functions, no unused functions, no dead or commented-out code.
- No empty `try ... catch ()`. Let errors reach the Listener, or report `getCurrentException()`.
- Macros stay thin: one call into `lib/common.ms`, nothing more.
- **Names are consistent:** one name per action, `Group - Name`, the same in `toolTip` and `buttonText`; a new macro joins an existing group (`docs/patterns/macros.md`).
- **A new command is finished only when the user can reach it, unasked:** a macro in `AlecTools/macros/`; an `iconName:` (if none was named, a real Max `:/Icons/...` icon that fits, checked to exist (never a guessed path), not used by another macro; none fits: our own SVG in Max's style, `docs/patterns/macros.md`); on the toolbar (`DEFAULTS["buttons"]` in `tools/setup/AlecToolbar.py`) when it is a tool started by hand (not a helper or a shortcut-only variant), next to its group; the next Reload brings it to the user's saved toolbar. The final reply says its name in the list, its icon, and whether it is on the toolbar.
- **Every caddy is a toggle:** its macro or shortcut again closes it, also while typing (the macro calls `AlecTools_toggleTool` / `AlecTools_switchTool` / `AlecTools_runCaddyTool`; `KEY_TOGGLES = True` for a caddy with text boxes).
- **`escapeEnable = false` for the whole session (set in `AlecTools_load`) must stay; no code turns it back on.** With it on, Esc near MAXScript run from Qt or Python crashes Max; with it off, Esc is safe, tested (`docs/verified/esc-timers.md`).
- **Esc on a caddy is Cancel, Esc in a viewport cancels the caddy's click tool or pick; no guard around Esc.** Menus, dialogs and Qt popups close on Esc the plain Qt way; a viewport `tool` gets no Esc code of its own and ends with a right click. Before touching Esc or a caddy's keys, read `docs/patterns/esc.md`; a passing test does not prove a real key press, so such a change ends with hand checks.
- Prefer Max callbacks (`NodeEventCallback`, `callbacks.addScript`) to a Qt timer for refreshing; a timer that runs MAXScript is allowed.
- **Editable Poly vs Edit Poly, Editable Mesh vs Edit Mesh, spline vs Edit Spline do not share all commands** (`polyop.*` is Editable Poly only). Check on both before writing code, and test both.
- One tool at a time.

## Shared code (lib/)

Look in `lib/` before writing a helper (grep for it; `docs/lib-index.md` lists what each lib file offers). When the same logic would appear in a second tool, move it to `lib/` as `AlecTools_*` and switch the first tool in the same change. A macro starts its tool with one call: `AlecTools_runTool`, `AlecTools_toggleTool`, `AlecTools_switchTool`, `AlecTools_runCaddyTool`, `AlecTools_runPython`.

- Bounds come from `AlecTools_bounds`, not `node.min/max` or `selection.center`.
- Every drawing `tool` calls `AlecTools_beginOverlayTool drawFn ctrlFn` in `on start` and `AlecTools_endOverlayTool()` in `on stop`; never `registerRedrawViewsCallback` or `AlecTools_watchCtrl` directly.
- A tool with Ctrl as a switch calls `AlecTools_ctrlSeen()` first in `freeMove` and `mouseMove`.
- Every tool with options uses the Qt caddy (`AlecTools_caddy.py`), no MAXScript rollouts. Other Qt popups, dialogs and menus are plain Qt classes.
- Remembered settings (`AlecTools_rememberSettings` / `AlecTools_recallSettings`) stay in memory, forgotten when the scene changes, never in the ini.

Docs, one small file per topic (read only the one you need): `docs/patterns/` (how tools are built), `docs/verified/` (facts checked in Max 2027; add new ones only after checking). `docs/patterns.md` and `docs/max-verified.md` are their indexes.

## Saving tokens

- Never read a whole file over ~10 KB: `Grep -n`, then `Read` that range (`.claude/hooks/read_guard.py` blocks it anyway). Don't re-read a file already read this session.
- No Explore/Plan subagents in this repo unless the user asks.

## Testing

- **I run the tests myself** with the `max-test` skill (through `3dsmax-mcp`); it returns only the failures. Only checks that need the user's mouse or keyboard go to the user.
- **Run budget, per task:**
  - No Max run for docs, renames, UI text, comments, macro/icon/toolbar edits, or `.py` changes pyflakes covers.
  - Otherwise **one** run, at the end, after all code is written and pyflakes passes. Fix all failures, rerun only that file. After 2 failed reruns, stop and tell the user.
  - At most one batch of probes before writing, only for a missing fact. No probes for what `docs/verified/` or the code already shows. No other tools' tests "to be safe" (`caddyPattern_test` only when `AlecTools_caddy.py` changed).
- **Test size:** a fix or rename gets no test; a behavior change adds only the checks for that behavior; a new tool gets a short test (10-20 checks). New tests use `tests/testLib.ms`.
- **Say it before anything runs in Max, and say when it is over.** Before the first run, ask with a button (`AskUserQuestion`: "I need to run in Max now, hands off Windows until I say done. Start?") and wait for the click, run nothing in Max before it: a run takes Max's focus, and the user does not keep the Claude window open. Batch the runs so this happens once per task. After the last run send `PushNotification`: "Done in Max, you can use Windows again" and write the same line in the reply.
- Tests live in `tests/`, create and delete their own objects, never save the user's scene, and end with the failure count, then one `FAIL <label>` line per failed check.
- Check the Autodesk MAXScript docs before asking the user for a check. Do not claim a tool works before its test ran.
- Static check of `.py` files: `.tools/python/python.exe -m pyflakes AlecTools` (no `pymxs`/`qtmax` there).
