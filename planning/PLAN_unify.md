# PLAN: Unify (Alec Tools looks and reads as one product)

## Context
The tools already share one panel (`lib/AlecTools_caddy.py`), one palette and `Group - Name` macro names. What still feels homemade:
commands with no icon, or with one that does not say what they do, messages and undo entries that use other names than the buttons, one window
(Icon Browser) with its own look, and code copied between tools. For the user's own two PCs.

## Decisions
- Order: icons first, then names, then code.
- Icons: the 32 Max icons that fit stay. 20 are redrawn as SVG from Max's shapes, in Max's own style (solid light gray shapes, turquoise
  accent, orange for the action), with our part added. No Max image is copied into the repo.
- Transform: typed amount, points and values are three different tools; all stay, only the visible names change:
  - `Transform - Move / Rotate / Scale` -> `Move Typed / Rotate Typed / Scale Typed`
  - `Transform - Move / Rotate / Scale Bar` -> `Move by Points / Rotate by Points / Scale by Points`
  - `Transform - Popup` -> `Transform - Values`
- Cleanup: only copied code. The speed items stay in `planning/TODO_cleanup.md`.
- Out: Max menu, About box, one settings window.
- (default) Messages and undo entries use the macro's full name: `Material - Match: select something first`, undo `Material - Match`.
  A tool with several actions adds the action: `Material - Create: Swap Inputs`. Toolbar field undos (`World Position`) stay.
- (default) `macroScript` names, caddy ini sections and remembered settings keys never change, so shortcuts, positions and the saved
  toolbar survive.

## Analysis
- Messages: 40 `displayTempPrompt` calls, each with its own prefix and time. New `AlecTools_say name text error:false` in
  `lib/common.ms`: `name + ": " + text`, 3 s, 5 s for an error. Python calls it through `rt`.
  `AlecTools_report` (the converters) goes through it too, 5 s.
- Viewport prompts (`replacePrompt`: Measure, Align Faces, Create): same text, only the name in front changes (`Measure - Gap:`).
- Undo labels built in code: `AlecTransformBar_label`, `AlecTypeTransform_name`, the `"Create " + name` in
  `shapes.ms:503`, `UNDO_NAME` in `AlecUsdMtlxBuild.py`, the cancel in
  `transformPopup.py:211`. They return the full name; a label stays a variable (an expression there is
  read as on / off). `AlecDimension_title` is already right and is a settings key: not touched.
- The compact popups at the mouse keep their short title (`Move`): it is the caddy section, which does not change.
- Name check: `tools/check_names.py` (plain Python, no Max) reads every macro's `buttonText`, then fails on a macro whose `toolTip`
  differs, on a say or undo label that does not start with a macro name (allowed: the toolbar fields, and the label functions above,
  named in the script), and on any `displayTempPrompt` outside the helper.
- Icons: sources in `icons/*.svg` (repo root, not installed, made by `tools/make_icons.py`), named as the macro. `tools/build_icons.ps1`
  packs them with `.tools/python/Scripts/pyside6-rcc.exe --binary` into `AlecTools/icons/AlecTools.rcc`, committed. The Python block at
  the top of `lib/common.ms` (runs before the macros load) registers it from memory (`QResource.registerResourceData`, bytes kept on
  `sys`, so a reload can unregister the old ones), so the file is not locked while Max runs. The 20 macros use
  `iconName:":/AlecTools/<Macro>.svg"`.
- Fallback if Max's own buttons refuse the resource: macros keep a Max `iconName:`, and our toolbar and menus take the SVG by macro name.

## UI
Icon rules: 24 x 24 grid, solid shapes, no outlines, 1 px gap between parts; the gray, turquoise and orange are read from Max's icons
(`UI_ln/IconsDark.rcc`: `MainUI/Move_48`, `MainUI/SpacingTool_48`, `MainUI/TransformType-In_48`), not guessed.

| Icons (20) | Max shape it starts from | Our part |
|---|---|---|
| Move / Rotate / Scale Typed (`Grab`, `Rotate`, `Scale`) | Move, RotateCW, UniformScale | a turquoise text box with a cursor |
| Move / Rotate / Scale by Points | the same three | two turquoise points |
| Convert Materials, Maps, Lights, USD | checker sphere, picture, light, cube | an orange arrow |
| Dimension Linear, Baseline, Angle, Radius | none | gray extension lines, turquoise dimension line with arrows |
| Measure BBox | BoundingBox | a small turquoise ruler |
| Overlays, Max Settings, Icon Browser | letter A on a label, gear, grid of icons | the turquoise part |
| Hide Unselected | the eye, off | one turquoise object kept |
| Timeline Start at 0 | the `[` of its siblings | a turquoise 0 |

## Saving tokens (every phase)
- Read only the phase's own "Read first" ranges; anything else by grep. No subagents, no second look at a file already read.
- Mass edits by script, never file by file: icon lines in the macros (phase 1), names and messages (phase 2).
- Icons come from one small script, `tools/make_icons.py`: shared pieces (arrows, points, text box, sphere, eye) and one short line per icon,
  so no SVG is written by hand and a style change is one edit. At most 2 correction rounds per sheet, all remarks at once.
- One screenshot per sheet, at half size. One Max run per phase, only the failures read; no other tools' tests.
- Phase 2 is mechanical: its window starts on Sonnet. The others on the user's usual model.
- Phase 3 does not start by itself: it shows nothing new and reads the most code. Phase 2 ends by saying it is left, nothing more.

## Phases

### Phase 1: icons, Icon Browser
- Goal: every macro has an icon that fits, all in one style; the Icon Browser in the shared look.
- Steps: 1. draw 3 (Move by Points, Move Typed, Dimension Linear), show them at 24 and 48 px next to Max's own, wait for the user's OK;
  2. probe the resource (see Checks); 3. the other 17 on one sheet, the user's OK; 4. build script, registration, macros.
- Files: new `tools/make_icons.py`, `icons/*.svg`, `tools/build_icons.ps1`, `AlecTools/icons/AlecTools.rcc`; `lib/common.ms`
  (registration); the 20 macros; `tools/build_mzp.ps1` (calls the icon build); `tools/setup/iconBrowser.py` (`STYLE` colors, also lists
  our icons); the icon rule in `CLAUDE.md` and `docs/patterns/macros.md` (a Max icon that fits, else our own SVG in Max's style).
- Read first: `common.ms:1-20`; `iconBrowser.py:15-125`.
- Test: `tests/icons_test.ms`: every macro has an icon that loads and is not empty, none used twice; a second reload still finds them.
- Hand checks: sharp on the user's display scaling, at home next to Max's own, shown on a button dragged to a Max toolbar; the Icon
  Browser opens, filters and copies.

### Phase 2: names and messages
- Goal: one name per tool everywhere.
- Files: new `tools/check_names.py`; `lib/common.ms` (`AlecTools_say`); the 7 renamed macros; every file with a message, a viewport prompt or an undo label (the
  check lists them; e.g. `smartVisibility.ms`, `getMaterials.ms`, `universalConverter.ms`, `moveToLayer.py`); caddy titles and `HELP`
  texts that name the renamed tools; `docs/patterns/macros.md` (naming rule), `caddy-look.md`, `caddy.md`, `toolbar.md`,
  `docs/verified/esc-timers.md` (old names), `docs/lib-index.md`.
- Steps: 1. `check_names.py` lists every wrong line; 2. one script with an old -> new table changes them all; 3. only what the check
  still reports is opened and fixed by hand.
- Read first: `lib/common.ms:285-300`; the naming rule in `docs/patterns/macros.md` (grep "One name per action").
- Test: `check_names.py` and pyflakes clean; one Max run of `selectSameMaterial_test` with 2 added checks (say text, undo name).
- Hand checks: the renamed tools keep their shortcuts; the Edit menu shows the new undo names.

### Phase 3: copied code (only when the user starts it)
- Goal: each copied piece in one place, nothing changes for the user.
- Steps:
  1. `AlecTools_waitButtonsUp()` for the wait loop copied in `shapes.ms`, `typedPointTool.ms`, `viewportClicks.ms`.
  2. `AlecTools_restartLoop runningFn startFn rightClickFn` for `AlecTools_createLoop` and `AlecTools_ptLoop`; each keeps its own `tool`.
  3. The help lines that Polyline and Transform Bar share (point options, Ortho / Polar, UCS, Plane, 2D / 3D) in one block in
     `AlecTools_commandBar.py`, one wording; the lines that differ (Parallel, Extension) stay in each tool.
  4. `SWITCH_MACROS`, `CREATE_MACROS`, `MODE_MACROS` in one table in `AlecTools_caddy.py`.
  5. Reload: every module whose file is under `AlecTools_root` is dropped from `sys.modules`, so the next import loads it new and in the
     right order; the hand-kept list in `common.ms` goes, and the separate reloads in `toolbar.py`, `toolbarEditor.py`, `usdMaterialX.py`.
- Files: those above; the two loop helpers go in `lib/overlayTool.ms` (loads before all three);
  `docs/lib-index.md`; `planning/TODO_cleanup.md` (done items ticked, the chip item removed as already done).
- Read first: `shapes.ms:1001-1105`; `typedPointTool.ms`; `viewportClicks.ms`; `AlecTools_caddy.py:465-660`; `common.ms:1-20`;
  `polylineCaddy.py:15-50`; `transformBarCaddy.py:25-70`; `docs/patterns/esc.md`.
- Test: `caddyPattern_test`, `createBox_run_test`, `createBox_flow_test`, `polyline_test`, `transformBar_test`.
- Hand checks (real keys): several boxes in a row, a polyline, a move by points; right click and Esc end each one; the macro's shortcut
  again and another tool's shortcut, on a create tool, a bar and a typed tool; a Reload after a changed `.py` picks it up.

Windows: phase 1 starts phase 2 itself, see planning/planning_readme.md; phase 3 waits for the user.

## Later, to pick
- Sub-objects for the bars (`PLAN_transformBar.md`, phase 4): after this plan, not at the same time, both change the same files.
- Speed items of `TODO_cleanup.md`; Max menu, About box, one settings window.

## Checks before writing (one batch, phase 1)
- A registered `.rcc` icon (from memory) shows on a macro button and survives a second registration after a reload.
- An SVG from it is sharp at the user's display scaling.
