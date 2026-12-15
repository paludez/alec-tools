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
- Rotate / Scale reuse the point flow (`AlecTools_pt.parseFn`); math `AlecTransformBar_amount` / `_change`; base in
  `AlecTransformBar_basePoint`, `AlecTools_pt.points` = the live line's start only; Reference points snap to the selection
  (`AlecTransformBar_holdSnaps`); pa refused in Scale; overlay hook `AlecTools_pt.overlayFn`.

## Phases
- Phase 0: shared bar and point options: done, not measured
- Phase 1: Move, with Copy: done, 0 h 35 min
- Phase 2: Rotate and Scale, Reference: done, not measured (macros Rotate Bar / Scale Bar, `AlecTools_toggleModeTool`, `MODE_MACROS`)

## Phase 3: new point options: done
- Took: not measured (plan_time.ps1 found no window)
- Files: `lib/typedPointOptions.ms` (line pick `AlecTools_ptLineFromClick` for i, pa, x, pp; `AlecTools_ptPerpTo`, `ptPickCenter`,
  `ptEndCenter`, `ptFaceCenter`, `ptPickFaceCenter`; Enter / right click end ac, av), `lib/typedPoint.ms` (words ac, av, fc, pp),
  `lib/circleSolve.ms` (`AlecTools_circleFit`, `AlecTools_pointsNormal`), `lib/AlecTools_commandBar.py` (prompts), both caddies'
  help, `polyline.ms` (p inserted before pa by search), headers, `docs/lib-index.md`.
- Test: `polyline_test` 0 failed (15 new checks), `transformBar_test` 0 failed.
- Decided on the way: pa and x keep snaps on now (2 points may snap); fc turns them off. x from 2 points goes on past the 2nd.
  ac / av: Enter or right click ends; right click with too few points leaves the pick. fc = the polygon's corners' average.
- Hand checks: ac on a low-poly cylinder ring, fc on a polygon, pp onto an edge, pa / x from 2 points, in both tools: passed.
- Read next: `typedPointOptions.ms` `AlecTools_ptLineFromClick:304`; `transformBar.ms:112-150` (`applyFromStart`, `setMoved`),
  `:278 AlecTransformBar_add`; `typeTransform.ms:119-260`, `:312-410`.
