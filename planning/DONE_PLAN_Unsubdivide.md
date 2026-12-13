# PLAN: Unsubdivide

## Context
A mesh collapsed after TurboSmooth (and maybe edited a little) is too heavy to model further. Model - Unsubdivide finds the
TurboSmooth pattern, rebuilds the low-poly cage and fits its vertices so that TurboSmooth on top gives back the shape from before.
A caddy with a live preview; OK leaves the low-poly + TurboSmooth on the same node.

## Decisions
- Survives moved vertices and small topology edits (a cut, a weld, a deleted edge): what follows the pattern is unsubdivided,
  broken spots are closed with a polygon from the coarse vertices around them, counted in the caddy, selected after OK.
- Preview: the result live on a temp copy (original hidden), plus a "Show original" ghost wire toggle.
- OK: same node (name, material, layer, links, transform kept), stack replaced by Editable Poly low-poly + TurboSmooth
  (Iterations = Levels; "Add TurboSmooth" toggle). Cancel: temp copy deleted, original shown, untouched.
- Levels: field starting at 1, max = levels the mesh allows ("of N").
- Kept: material IDs and smoothing groups always (majority of the child faces); "Keep maps" toggle: every map channel
  (UVs 1..n, vertex color 0, illum -1, alpha -2), each coarse corner takes its old vertex's value, seams stay.
- One object only; reads the stack's final result (anything that converts to poly). Not a mesh: "Select a mesh object".
  No pattern: "No subdivision pattern found", tool does not start.
- Engine: C# (`Unsubdivide.cs`) compiled in memory once per session with Max's own Roslyn
  (`bin/assemblies/Microsoft.CodeAnalysis.CSharp.dll`, Max 2027 runs .NET 10; numpy is not in Max 2027's Python).
- Name: Model - Unsubdivide, new group and folder `tools/model/`, on the toolbar as its own group after Create.

## Analysis
- **Pattern (one level):** after one Catmull-Clark step every quad has one old vertex (V), one face point (F) at the opposite
  corner, two edge points (E). Classify by propagation across shared edges from a seed quad; extraordinary vertices
  (valence != 4) are V. Try the seed quad's 4 corner choices per connected piece, keep the one with fewest conflicts.
  Levels max = how many times this works in a row.
- **Coarse mesh:** vertices = V points; one face per F point, its corners = the V points across the E points around F
  (n-gon originals give F of valence n). Borders: an E point with one face lies on an open coarse edge.
- **Broken spots (Phase 2):** quads with conflicts are voted out; extra verts of a cut inside a coarse face/edge are dropped;
  a coarse face that cannot be built is closed from the ring of coarse verts around the hole.
- **Fit:** minimize ||S^n C - P||^2 (S = one TurboSmooth step as a sparse operator: CC interior rules, B-spline rules on
  open borders, exactly what TurboSmooth does, checked by the test), solved with conjugate gradients on the normal equations,
  started from the V positions, x/y/z together, ~30 iterations. S^n is applied level by level, never formed.
  Deviation readout = max |S^n C - P| in cm.
- **Speed:** topology per level is built once per session and cached; changing Levels only re-fits.

## UI
```
Unsubdivide  (?)                          ↺ ✓ ✕
 Levels        [ 1 ] of 2
 ☑ Add TurboSmooth
 ☑ Keep maps (UVs, vertex colors)
 ☐ Show original (ghost wire)
 12 480 → 3 120 faces · max deviation 0.04 cm · 3 broken spots
```
Same behavior as BBox / Distribute (`docs/patterns/caddy.md`): Enter or left click in a viewport = OK (one undo
"Unsubdivide"), Esc / right click = Cancel, the macro again = Cancel (`KEY_TOGGLES = True`). Preview with `undo off`.
Remembered in memory: Add TurboSmooth, Keep maps, Show original. Reset = defaults above.

## Phases

### Phase 1: engine, levels, fit, caddy
- Goal: Unsubdivide works on clean subdivided meshes (closed and open, quads and n-gon originals), 1..N levels, with fit,
  live preview, OK/Cancel, TurboSmooth, material IDs and smoothing groups. Reachable from the toolbar.
- New: `tools/model/Unsubdivide.cs` (classify, coarse topology, S operator, fit), `tools/model/unsubdivide.ms` (compile once,
  session, temp copy, preview, OK/Cancel), `tools/model/unsubdivideCaddy.py` (Levels, Add TurboSmooth, readout),
  `macros/Alec Tools-Unsubdivide.mcr` (`AlecTools_toggleTool "Unsubdivide" "model/unsubdivide.ms" "AlecUnsubdivide_run()"`),
  icon (a real `:/Icons/...`, unused by other macros), `tools/setup/AlecToolbar.py` DEFAULTS: SEPARATOR, "Unsubdivide" after "BBox".
  "Keep maps" and "Show original" are not shown yet.
- Reuse: `AlecTools_toggleTool`, `AlecTools_hasSelection`, `AlecTools_hint`, `AlecTools_closeCaddy`,
  `AlecTools_rememberSettings` / `AlecTools_recallSettings`, `AlecTools_clickLoop` / `AlecTools_clickEnd`, `Caddy`.
- Read first: `docs/patterns/caddy.md`, `docs/patterns/macros.md`, `tools/create/bbox.ms:14-30, 136-271`,
  `tools/create/bboxCaddy.py:1-95`, `docs/verified/poly-build.md`, `tools/setup/AlecToolbar.py:31-50`.
- Test `tests/unsubdivide_test.ms`: C# compiles; box + TurboSmooth 1 collapsed → max levels 1, result 6 faces / 8 verts;
  TurboSmooth 1 on result vs original < 0.01 cm (box, cylinder with n-gon caps, open plane); TurboSmooth 2 → levels 2,
  original face count, < 0.01 cm; noise on 20 % of verts still unsubdivides with small deviation; triangulated mesh → 0
  levels; Cancel leaves verts, faces, positions identical; OK: one undo, same node/name/material, TurboSmooth Iterations =
  Levels; material IDs and smoothing groups carried.
- Hand checks: preview follows Levels and Add TurboSmooth; Enter / left click / Esc / right click; macro toggles; on the
  laptop the engine compiles (first use).
- Done when: test passes and the user OKs the hand checks.

### Phase 2: broken spots, ghost, speed
- Goal: small cuts / welds / deleted edges survive (Analysis "Broken spots"), count in the readout, broken faces selected
  after OK; "Show original" ghost wire (temp see-through wire copy, deleted when the caddy closes); speed pass so a ~100k-face
  mesh previews in about 1 s (exact number written in PROGRESS after measuring).
- Changed: `Unsubdivide.cs`, `unsubdivide.ms`, `unsubdivideCaddy.py`.
- Read first: PROGRESS "Read next".
- Test: a cut on a subdivided box → unsubdivides, broken spots >= 1, those faces selected after OK; a welded vertex → same;
  ghost exists while open and is gone after OK and Cancel; 100k-face timing printed and under the limit.
- Hand checks: ghost toggle; preview speed on a real heavy model of the user's.
- Done when: test passes and the user OKs the hand checks.

### Phase 3: Keep maps
- Goal: "Keep maps" toggle carries every map channel (1..n, 0, -1, -2) with seams.
- Changed: `Unsubdivide.cs` (per-corner map values from the V corner of the child face), `unsubdivide.ms`, `unsubdivideCaddy.py`.
- Read first: PROGRESS "Read next".
- Test: UV channel 1 at coarse corners equals the original's V corners; a seam stays split; vertex color channel 0 kept;
  toggle off → no extra channels.
- Hand checks: a textured model looks the same after OK.
- Done when: test passes and the user OKs the hand checks.

## Later, to pick
- Fitting UVs too (so TurboSmooth's smoothed UVs match the original exactly, not only at corners): only if the corner copy
  shows visible drift.
- Several objects at once: one object was decided; easy to loop later.

## Checks before writing (one batch, Phase 1)
- Roslyn from MAXScript: `CSharpCompilation` + emit to memory + `Assembly.Load(bytes)`, references from the running
  runtime; how MAXScript calls a static method with `double[]` / `int[]` arguments.
- Mesh in/out: can the compiled C# reach the node's MNMesh through `Autodesk.Max.dll` (read verts/faces, write a new poly)?
  Fallback: MAXScript reads `polyop.getFaceVerts` / `polyop.getVerts` into flat arrays, writes with `polyop.createPolygon`
  on level change and `polyop.setVert` (all verts in one call) on re-fit; time both on 25k faces.
- TurboSmooth rules on open borders and n-gons (compare one step of `Unsubdivide.cs` S to a real TurboSmooth on a plane and
  a cylinder) → `docs/verified/turbosmooth.md`.

Windows: each phase starts the next one itself, see planning/planning_readme.md.
