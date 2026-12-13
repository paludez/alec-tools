# PROGRESS: Unsubdivide

## Phase 1: engine, levels, fit, caddy: done
- Took: ~10 min active (counted by hand with the script's rule: `plan_time.ps1` missed this window, its first message began with a background note)
- Files: new `tools/model/Unsubdivide.cs`, `tools/model/unsubdivide.ms`, `tools/model/unsubdivideCaddy.py`, `macros/Alec Tools-Unsubdivide.mcr`
  (icon `:/Icons/MainUI/TurboSmooth_24.png`), `tests/unsubdivide_test.ms`, `docs/verified/turbosmooth.md`; changed `tools/setup/AlecToolbar.py`
  (own group after Create), `tests/caddyPattern_test.ms` (Esc block, not run yet), group lists in `CLAUDE.md`, `docs/patterns/macros.md`.
- Test: `unsubdivide_test.ms` passed (0 failed, first run).
- Hand checks for the user (all OK): preview follows Levels and Add TurboSmooth; Enter / left click = OK, Esc / right click = Cancel; the macro again
  closes it (also while typing in Levels); Ctrl+Z after OK brings the original back in one step; on the laptop the engine compiles.
- Decided on the way: MAXScript cannot leave out optional .NET parameters, so Roslyn is called by reflection (`AlecUnsubdivide_invoke`,
  ~0.1 s compile). Mesh in/out through MAXScript flat arrays (MAXScript arrays pass straight to `double[]` / `int[]`, returned arrays
  come back as MAXScript arrays). The cage is built as a mesh of fan triangles with only face outlines visible, then `convertToPoly`
  (`polyop.createPolygon` was 822 ms for 6k quads). Preview cage is in world space on a new node; OK collapses the node, empties it and
  `polyop.attach`es a new cage. Classification prefers V on odd-valence verts (closed meshes allow a V/F swap). Engine state is static
  (one session at a time); the compiled class is kept in `AlecUnsubdivide_engine` until a Reload.
- For the next phase: TurboSmooth rules are in `docs/verified/turbosmooth.md` (single-face border verts stay fixed). Phase 1 refuses
  any conflict (`Spread` returns null); Phase 2 has to count conflicts instead. `Classify` clones the label array per piece × 4
  rotations (slow with many loose pieces). Speed not measured yet.
- Read next: `Unsubdivide.cs:90 Unsubdivide`, `:119 Classify`, `:160 Spread`, `:201 Build`, `:276 Operator`, `:425 Fit`, `:450 Triangulate`;
  `unsubdivide.ms:81 AlecUnsubdivide_load`, `:112 AlecUnsubdivide_buildCage`, `:142 AlecUnsubdivide_updatePreview`, `:184 AlecUnsubdivide_accept`,
  `:216 AlecUnsubdivide_readout`; `unsubdivideCaddy.py:35 build`, `:47 show_readout`; `tests/unsubdivide_test.ms`.

## Phase 2: broken spots, ghost, speed: done
- Took: ~40 min active (estimated by hand: `plan_time.ps1` found 0 windows, this one began with a background note)
- Files: changed `tools/model/Unsubdivide.cs` (tolerant classify, `Close` / `Fill` broken spots, masked fit), `tools/model/unsubdivide.ms`
  (ghost, broken faces selected after OK, readout, reading switch), `tools/model/unsubdivideCaddy.py` (Swap reading, Show original, "N broken spots"),
  `tests/unsubdivide_test.ms`.
- Test: `unsubdivide_test.ms` passed (0 failed) on the second run (first run: two checks expected 1 level on a 4-segment box, which holds 3).
  Rerun after "Swap reading" was added: passed (0 failed).
- Speed (102 400-face plane): preview (Solve + cage) 0.33 s; opening 2.1 s = MAXScript reading the mesh 1.4 s + engine 0.68 s (both readings)
  (engine was 5.4 s for one: `long.GetHashCode` is high ^ low, so packed edge keys collided; `LongKeys` comparer fixed it).
- Hand checks for the user (all OK): Swap reading toggle (other cage, "of N" follows, Reset goes back to the pick); Show original toggle (is the ghost a readable gray wire?); a real model with a cut / weld (broken spots closed and
  selected after OK); preview speed on a heavy model of yours.
- Decided on the way: a quad is broken when no rotation fits its labels or an E point has valence != 4 (3 on a border); a level needs 80 %
  of the finer faces inside whole F rings (`MinUsed`). Closing polygons come last in the cage (`OutBroken` = their 1-based indices, kept by
  `convertToPoly`). Fine vertices whose TurboSmooth rule touches a closing face are left out of the fit and the deviation (`Trusted`).
  The ghost is a frozen see-through `snapshot` with a Standard wire material, not renderable; toggling it does not rebuild the preview.
  User asked for both an automatic pick and a toggle between the two readings of a closed mesh (V / F swapped = seed rotation + 2, only
  on the first level): `Load` builds both (`readings`), keeps the swapped one only if its 1-level deviation is under 99 % of the plain one;
  `UseReading` switches; "Swap reading" toggle (disabled when `CanSwap` is false), not remembered.
- For the next phase: map channels go through `AlecUnsubdivide_load` / `buildCage`; closing faces have no child quads (their map values
  must come from the coarse corners' old vertices).
- Read next: `Unsubdivide.cs` (grep `Load`, `UseReading`, `Solve`, `Build`, `Ring`, `AddFill`, `Triangulate`); `unsubdivide.ms:84 AlecUnsubdivide_load`,
  `:115 AlecUnsubdivide_buildCage`, `:214 AlecUnsubdivide_accept`, `:238 AlecUnsubdivide_change`; `unsubdivideCaddy.py:43 build`, `:69 store`.

## Phase 3: Keep maps: done
- Took: ~25 min active (estimated by hand: `plan_time.ps1` found 0 windows, this one began with a background note)
- Files: changed `tools/model/Unsubdivide.cs` (`Mesh.Src` per corner, `Sources`, `OutTriSrc`), `tools/model/unsubdivide.ms` (`AlecUnsubdivide_Map`,
  `readMaps`, `getMaps`, `setMaps`, `clearMaps`, `cageMaps`; `keepMaps` setting; `buildCage eng maps`; `change` takes keepMaps 3rd),
  `tools/model/unsubdivideCaddy.py` (Keep maps toggle, help, reset), `tests/unsubdivide_test.ms`, `docs/verified/poly-build.md` (map channels).
- Test: `unsubdivide_test.ms` passed (0 failed, first run).
- Speed (102 400-face plane with UVs): reading the maps 1.4 s (once per caddy, the first time Keep maps needs them); the cage with UVs
  1.45 s instead of 0.4 s, so each preview rebuild of a heavy mapped mesh takes ~1 s more (per-triangle `meshop.setMapFace` in MAXScript).
- Hand checks for the user (all OK): a textured model (UVs with seams, maybe vertex colors) looks the same after OK; Keep maps off → the cage has no
  UVs; preview speed with Keep maps on, on a heavy mapped model.
- Decided on the way: each coarse corner takes the map vertex of the corner of its old vertex in the child quad of that coarse face (through
  every level); a closing face's corner takes any corner at its old vertex. Maps are written on the fan triangles before `convertToPoly`;
  channels not carried are switched off on the cage and on the node after `polyop.attach` (attach would fill them otherwise).
- For the next phase: none, this is the last phase.

Total: ~1 h 15 min active (Phase 1 ~10 min, Phase 2 ~40 min, Phase 3 ~25 min; all estimated by hand, the script saw no windows). Unsubdivide is finished.
