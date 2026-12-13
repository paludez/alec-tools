# PROGRESS: Transform Bar

## Decided on the way (changes to the plan, still true)
- Lib files `typedPoint.ms`, `typedPointOptions.ms`, `typedPointTool.ms` (must sort after `settings.ms`); prefix `AlecTools_pt`.
- State `AlecTools_pt` = `AlecTools_PointState` (`typedPoint.ms:11`): a tool sets name, `commands`, `words`, `addFn`, `commandFn`,
  `finishFn`, `cancelFn`, `trackFn` in its reset; shared words `AlecTools_ptWords` / `AlecTools_ptCommand`, a tool's `commandFn` passes the rest.
- Tool loop in lib: `AlecTools_ptRun caddyFile`, `AlecTools_ptEnd` (Polyline uses it too).
- Python `CommandBar(Caddy)` (`lib/AlecTools_commandBar.py`): class attrs `OPTIONS`, `HELP`, `FIRST_PROMPT`, `NEXT_PROMPT`, `LIVE`,
  `OK_TIP`, `CANCEL_TIP`, `CHOICES`; subclass gives `ok()` / `closed()`. It must stay in the reload list at the top of `lib/common.ms`.
- What moves is kept from snaps while points are asked (`AlecTools_keepFromSnaps` / `AlecTools_releaseSnaps`), except Reference points.
- Live typing: the typed point replaces the mouse's until Enter or a click (`AlecTools_ptPreview`, `AlecTools_ptCompleted`).
- S stays Max's Snaps Toggle; UCS from 3 points is N. Caddy section / remembered settings: "Transform Bar".
- Copy (user's call): C = what moves is a preview copy; the 2nd point makes one copy (one undo), selects it, bar closes. No U.
- Scale (user's call): Reference on at start, 2 clicks = length to change, then 2 clicks or a number = new length; pivot = 1st
  point or J; K = plain factor. Reference key K; mode keys V, O, L.

## Phases
- Phase 0: shared bar and point options: done, not measured
- Phase 1: Move, with Copy: done, 0 h 35 min

## Phase 2: Rotate and Scale, Reference: waiting for hand checks
- Files: new macros `Alec Tools-RotateBar.mcr` (`:/Icons/MainUI/SelectAndRotate_24.png`), `Alec Tools-ScaleBar.mcr`
  (`:/Icons/MainUI/UniformScale_24.png`); changed `transformBar.ms`, `transformBarCaddy.py`, `Alec Tools-MoveBar.mcr`,
  `lib/typedPoint.ms` (`parseFn`), `lib/AlecTools_commandBar.py` (`CHOICES`, `next_prompt()`, `live_text()`), `lib/AlecTools_caddy.py`
  (`MODE_MACROS`), `lib/common.ms` (`AlecTools_toggleModeTool`), `AlecToolbar.py` (RotateBar, ScaleBar after MoveBar), `docs/lib-index.md`.
- Test: `transformBar_test` 0 failed (11 new checks); `caddyPattern_test`, `polyline_test` 0 failed.
- Hand checks for the user: see the reply of this window.
- Decided on the way:
  - Reference key K (R is Ortho / Polar). Mode keys V, O, L as planned; chips from `CommandBar.CHOICES`.
  - Rotate / Scale reuse the point flow: a typed angle becomes `#(#polar, [r, a])`, a factor `#(#polar, [f, angle to the mouse])`
    through `AlecTools_pt.parseFn`; the math reads the second point (`AlecTransformBar_amount`, `AlecTransformBar_change`: a world matrix).
  - Rotation about the plane's normal: `inverse ((angleAxis a n) as matrix3)` (counterclockwise, as lib `AlecTools_rotationBetween`), in `AlecTransformBar_change`.
  - The base in `AlecTransformBar_basePoint`; `AlecTools_pt.points` is only the live line's start (the Reference's 1st point while its 2nd is asked).
  - The 3 macros: `AlecTools_toggleModeTool`: own mode closes, another switches; their shortcuts reach the bar while it types (`MODE_MACROS`, others checked before own in `ToggleKey`).
  - pa refused in Scale.
- Fixed after the hand checks:
  - Reload did not reload `AlecTools_commandBar.py` (missing from the module list at the top of `lib/common.ms`): every change to it
    needed a Max restart since Phase 0. Added; rule in `docs/patterns/caddy.md`.
  - Copy changed (user's call): C means "what I move is a copy". A preview copy (no undo, `AlecTransformBar_ghosts`) follows the
    mouse, the originals stay and can be snapped to; the second point makes one copy (one undo), selects it, and the bar closes.
    No more repeated copies, U removed. What follows the mouse: `AlecTransformBar_moved` / `movedStart`.
  - Scale rethought (user's call): Scale starts with Reference on and asks no base: 2 clicks = the length to change (kept drawn
    with its value, `AlecTransformBar_drawOverlay` through the new lib hook `AlecTools_pt.overlayFn`), then 2 clicks (or a typed
    number) = the length it becomes; no live line from the 1st point while the 3rd is asked. Pivot = the 1st point, or J at any
    step: the next click (marked red "Pivot"). With the pivot given first, the length to change may be typed (`#refLength`).
    K: Reference off, a plain factor (the mouse's distance from the base, as AutoCAD). K, C, J show from the first prompt
    (option `fewest` 0: `CommandBar` shows such an option before any point).
  - Reference snapped badly: the selection was frozen (kept from snaps) while its Reference points were clicked. Now
    `AlecTransformBar_holdSnaps` gives it back while the Reference points or the new length's 1st point are asked (it sits at its
    start then), and keeps it out again once the new length follows the mouse. Rotate's Reference gets the same.
  - Test: Scale checks rewritten for this flow (pivot = 1st point, 4 points, typed lengths, J, snaps), 0 failed.
  - max-test runner: no copy of the open scene saved any more (user's call); it still resets the scene.
- For the next phase: Rotate overlay is still the shared line + distance label (no arc); the history line shows the angle.
- Read next: `lib/typedPoint.ms` `AlecTools_ptHoldDir`, `AlecTools_ptMeet`; `lib/typedPointOptions.ms` `AlecTools_ptPickLine`
  (pa, x), `AlecTools_ptPickInt`, `AlecTools_ptExtFrom`, `AlecTools_ptBuildOverlay` (grep), `AlecTools_ptCommand`;
  `circleSolve.ms:7-20`, `pickLines.ms:18-60`; `tests/polyline_test.ms` (grep the pick checks).
