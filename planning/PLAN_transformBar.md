# PLAN: Transform Bar

## Context
Move / Rotate / Scale with the Polyline command bar, AutoCAD style: a base point, then a second point or a typed value. A new tool;
Type Transform (`tools/transform/typeTransform.ms`, macros "Transform - Move / Rotate / Scale") and Ref Transform stay as they are.
The bar and the point options become shared, so Polyline and the new tool use the same code.

## Decisions
- One tool (`AlecTransformBar_run #move | #rotate | #scale`), three macros that start it in a mode: "Transform - Move Bar",
  "Transform - Rotate Bar", "Transform - Scale Bar". Mode chips switch inside the bar, the base point kept. The same macro again
  closes it; another mode's macro switches.
- The bar, the typed input, Ortho / Polar, UCS / plane, 2D / 2.5D / 3D and the point options (words, Point menu on Z, picks,
  prompts, words line, filters) go to `lib/`; Polyline switched to them with no change of behavior.
- Point options in two kinds:
  - give a point: Mid, From, BBox, Fraction, Intersection, Extension, filters, pp, ac, av, fc: every tool, every point asked
    (base, second, Reference clicks);
  - hold a direction: Parallel, p (90° to the last segment): only from a point. Move: Parallel = along the line. Rotate:
    Parallel = turned parallel to the line. Scale: none. p: Polyline only.
- Line pick, shared (Parallel, Extension, pp, Intersection): an edge, a straight spline segment, or 2 points. Rule as `i` today:
  a click on an edge with no snap takes the edge; a snapped click or one off any edge is a point, the next click the 2nd point.
- Extension: the line (edge or 2 points) extended, the point on it past the end nearer the click.
- pp (new): from the last point (Move: the base) perpendicular onto a line; the point is the foot on it. p stays as now.
- Centers (new, clicks with snaps, not the selection): ac = circle center through 3+ clicks; av = average of the clicks (both end
  on Enter or right click); fc = the center of a clicked face.
- Copy (C): the original stays, copies one after another until Enter; U takes the last copy back.
- Objects first; sub-objects in their own phase.

## Analysis
- Polyline today: parse `polyline.ms:73-145`, resolve / Ortho / Polar `:147-225`, words `:32`, meet / filters `:229-258`,
  overlay `:259-347`, picks `:500-660`, send `:688-728`, setters `:729-782`. Caddy: `polylineCaddy.py` `chip`, `marked`,
  `popup_above`, `KeyChip` (:84-150), dock / keep keys / input (:296-404).
- To lib: `lib/AlecTools_commandBar.py` (class `CommandBar(Caddy)`: dock, keep keys, input eventFilter, key letters, KeyChip,
  prompt / history / words line, mode / held / UCS / plane rows; a tool subclasses it); `lib/pointInput.ms` (parse, resolve,
  Ortho / Polar, modes); `lib/pointOptions.ms` (words, picks, line pick, their overlay). Shared state in one struct global
  (one tool at a time); a tool gives its words list, prompts, and a callback for a finished point.
- Already in lib: `circleSolve.ms:7 AlecTools_circle3P` (ac with 3 points; more: least-squares fit in their plane),
  `pickLines.ms:116 AlecTools_lineAt`, `:32 AlecTools_faceAt` (fc), `objectSnap.ms`, `overlayTool.ms`, `lib/ucs/planeUcs.ms`,
  `AlecTools_restoreTransforms`, `AlecTools_bounds`.
- Move: offset = second - base. Rotate: about the base, axis = the drawing plane's normal, angle typed or by a click (from the
  plane's X, counterclockwise). Scale: uniform about the base, factor typed (2, 0.5, 1/3) or a click (distance / 1 unit).
- Reference: old angle / length by 2 points, then the new one; math as `refTransform.ms:32 AlecRefTransform_factor`,
  `:51 applyFromStart`. Preview from the start transforms, undo off; the result in one undo (`refTransform.ms:68-93`).
- Copy: `maxOps.cloneNodes` (copy), the original back to its start transform.
- Sub-objects: `typeTransform.ms:194-260` (apply objects / verts / pending Edit Poly / gizmo) to lib in that phase; the snap
  skips what is moving.

## UI
The Polyline bar, docked at the bottom middle of the active viewport:
```
last: base 0,0,0  |  Move 120.00 < 30.0°                                        error
Second point or  [Copy C] [Undo U] [Point ▾]  [ input .................... ]  x, y, z
[Move V] [Rotate O] [Scale L]  [2D] [2.5D] [3D]  [Ortho] [Polar] [15° ▾]  [World] [Face] [3 pts]  [Plane Top]  Words ? ✓ ✕
m Mid  f From  bb BBox  fr Fraction  i Int  x Ext  pa Para  pp Perp to  ac Arc ctr  av Avg  fc Face  .xyz
```
Keys as Polyline (D, R, T, W, E, S, Z, U, C). Modes V, O, L (moVe, rOtate, scaLe). A key acts at once on an empty box, so no key
is the first letter of a word (m, f, b, p, i, x, a, .): hence `ac`, not `cc`. Prompts: "Base point:", "Second point or",
"Angle or", "Factor or", "Reference: point 1 of 2", "New angle or" / "New length or".

## Phases
### Phase 0: shared bar and point options
- Goal: Polyline on the lib pieces, same behavior.
- How: move the line ranges above by script into the new files, rename `AlecPolyline_` → `AlecTools_` there by scripted replace,
  then fix only the seams (state struct, callbacks). Python: the same for `polylineCaddy.py:84-150` and the dock / input part.
- Files: new `lib/AlecTools_commandBar.py`, `lib/pointInput.ms`, `lib/pointOptions.ms`; changed `tools/create/polyline.ms`,
  `tools/create/polylineCaddy.py`, `docs/lib-index.md`.
- Read first: the ranges in Analysis; `docs/patterns/caddy.md`; `tests/polyline_test.ms` (grep the names it calls).
- Test: `tests/polyline_test.ms` passes (only names updated); `caddyPattern_test` if `AlecTools_caddy.py` changed.
- Hand checks: Polyline as before: typing, keys, Point menu, words line, Ortho / Polar, UCS / plane.

### Phase 1: Move, with Copy
- Goal: Move Bar: base, second point, typed / options / Ortho / Polar / Parallel, live preview, one undo; C copies.
- Files: new `tools/transform/transformBar.ms`, `tools/transform/transformBarCaddy.py`, macro "Transform - Move Bar" (a real
  `:/Icons/...` icon, unused), toolbar next to the Transform group; help.
- Read first: PROGRESS "Read next"; `refTransform.ms:51-160` (preview, commit, click); `docs/patterns/macros.md`.
- Test: new `tests/transformBar_test.ms` (~15 checks: @x,y / d<a, base by an option, copy count, undo, cancel restores).
- Hand checks: move with snaps in Top and Front, Parallel along an edge, copies with typed distances, Esc, macro again closes.

### Phase 2: Rotate and Scale, Reference
- Goal: the two modes, the mode chips and two macros + toolbar; Reference; Rotate Parallel; Copy in both.
- Files: `transformBar.ms`, `transformBarCaddy.py`, macros "Transform - Rotate Bar", "Transform - Scale Bar".
- Read first: PROGRESS "Read next"; `refTransform.ms:32-66`.
- Test: rotate typed / Reference, scale 2 / 1/3 / Reference, mode switch keeps the base.
- Hand checks: rotate to match an edge with Reference, scale to a known length.

### Phase 3: new point options
- Goal: line pick shared (edge or 2 points) for Parallel, Extension, Intersection; pp; ac, av, fc. In lib: Polyline and the bar.
- Files: `lib/pointOptions.ms`, the words lists and prompts in both tools, help.
- Read first: PROGRESS "Read next"; `circleSolve.ms:7-20`, `pickLines.ms:18-60`.
- Test: added to `polyline_test.ms`: para / ext from 2 points, pp foot, ac on 3 and 5 points, av, fc.
- Hand checks: ac on a low-poly cylinder ring, fc on a polygon, pp onto an edge, in both tools.

### Phase 4: sub-objects
- Goal: vertices / edges / faces on Editable Poly, Edit Poly, Editable Mesh, Edit Mesh, spline, Edit Spline; snap skips the
  moving part.
- Files: apply layer `typeTransform.ms:194-260` → `lib/transformApply.ms`, Type Transform switched; `transformBar.ms`.
- Read first: PROGRESS "Read next"; `typeTransform.ms:119-260`, `:312-410`.
- Test: each of the six, move / rotate / scale; the Type Transform test still passes.
- Hand checks: soft selection, Edit Poly preview, snaps on the same object.

## Checks before writing
- Phases 0-3: none, `docs/verified/` and Polyline cover them.
- Phase 4: Edit Poly live preview with the snap on the same object (one probe batch).
