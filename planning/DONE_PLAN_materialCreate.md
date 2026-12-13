# PLAN: Material Create rework

## Context
`Material - Create` (`tools/material/materialCreatePopup.py` + `materialCreate.ms`) is hard to scan (stacked 2-column grids, "Misc"), its Slate selection wiring is hidden (yellow + hover tip), it carries OSL maps not proven on V-Ray GPU, and viewport vs Slate behave differently. Rework it in place for V-Ray GPU, with presets and Alt+click to Slate.

## Decisions
- V-Ray GPU only. No V-Ray (`AlecTools_hasVRay`): the macro shows a prompt, no popup.
- Same macro, icon `:/Icons/MainUI/Material_24.png`, already on the toolbar; still a toggle (click away, Esc, macro again).
- Four columns, one button per row: Presets | Materials | Maps | Combine & utility (table in UI).
- Over a viewport: only Presets and Materials; title "Assign to N objects" (nodes that take a material: geometry, renderable shapes, group members, heads skipped; stack type irrelevant); none: buttons off, "Select objects first".
- Over Slate: node at the mouse (placeholder via `smeCursor.py`, as today), or wired into the selection; the button text says it (`CompTex ← 2 maps`), the tip keeps the full sentence; yellow as today.
- Presets (VRayMtl, name = button text). Values are rendering-space (0.7 = swatch 179, OCIO_Default, `docs/verified/materials.md`):
  - White: diffuse 0.7. Matte: reflection black. Shiny: reflection white, gloss 1.0. Glossy 0.7: reflection white, gloss 0.7.
  - Metal: metalness 1, diffuse 0.9, reflection white, gloss 1.0 / 0.7.
  - Glass: diffuse black, reflection white, refraction white, IOR 1.5, reflection and refraction gloss 1.0 / 0.7.
- Preset reuse: exact name found in `sceneMaterials` or any Slate view → that material (instance); else new. Text gets `(reuse)`. Over Slate, already in the active view → selected, no second node. Renamed → new one.
- Removed: UberBitmap, OSL Mix, OpenPBR from files, "Misc". A class not supported by V-Ray GPU (Chaos supported-features list) is dropped and the user told.
- One undo step per click.
- Alt+click over a viewport (Presets, Materials): normal click, then Slate opens/comes to front showing the material: in a view → that view active, node selected and zoomed; in none → into the view "Alec Tools" (made once, found by name after), selected and zoomed. Over Slate Alt adds nothing. Hint in the title over a viewport and in the tips.

## UI
```
Assign to 3 objects        Alt+click: also open in Slate          (?)
Presets               Materials            Maps              Combine & utility
White 0.7 matte       VRayMtl              VRayBitmap        CompTex
White 0.7 shiny       VRayMtl from files   VRayColor         Mix
White 0.7 glossy 0.7  OpenPBR              VRayNoiseTex      Falloff
Metal shiny           Multi/Sub            Noise             Color Correction
Metal glossy 0.7                           Gradient Ramp     NormalMap
Glass shiny                                Triplanar         Bump2Normal
Glass glossy 0.7                           UVW Randomizer    Color2Bump
                                           Multi/Sub map     Dirt
                                                             EdgesTex
                                                             Swap order
```
Over a viewport the last two columns are not shown. Wiring labels over Slate: `CompTex / Mix / Falloff ← 2 maps`; `Triplanar / Color Correction / Color2Bump / Bump2Normal / UVW Randomizer ← map` (UVW only if it has an input slot); `NormalMap → VRayMtl`, `NormalMap ← map → VRayMtl`; `Multi/Sub ← 3 mtls`, `Multi/Sub map ← 4 maps` (real counts); `VRayBitmap → VRayMtl`; `VRayMtl from files → fill VRayMtl`. Swap order on with one CompTex or Mix selected. Grey only when not installed (tip says so). The popup is moved to stay on the screen.

## Phases

### Phase 1: new popup and presets
- Goal: the four columns from one table, viewport mode, the new list (new maps as plain nodes at the mouse, no new wiring yet; existing wiring for CompTex, NormalMap, Triplanar, Multi/Sub, files keeps working with its current tips), the 7 presets with reuse, OSL and OpenPBR-from-files removed, no-V-Ray prompt, popup kept on screen, short HELP.
- Files: `tools/material/materialCreatePopup.py` (rewrite of `GROUPS` / `build`), `tools/material/materialCreate.ms` (preset table, `AlecCreate_preset name`, scene + Slate lookup; OSL paths out), `docs/verified/materials.md`.
- Read first: `materialCreatePopup.py:1-233` (whole, 11 KB, in two reads); `materialCreate.ms:1-75` (class, make, place, assign), `:347-412` (placeholder, addToSme), `:601-640` (`AlecCreate_add`); grep `osl|UBER|OSL` for what to cut; `docs/patterns/caddy.md`.
- Test: new `tests/materialCreate_test.ms` (testLib): each preset's class, name, values; reuse vs new after rename; viewport assign on geometry and group members, head skipped, one undo removes it; every class in the table installed.
- Hand checks: open over a viewport (2 columns, title count) and over Slate (4 columns), node at the mouse, popup at a screen edge, Esc / click away / macro closes it, GPU render of the presets.

### Phase 2: Slate wiring
- Goal: labels in the button text from `AlecCreate_composeTip` (split into short label + full tip); new rules for Mix, Falloff, Color Correction, Color2Bump, Bump2Normal, UVW Randomizer; Swap order for Mix.
- Files: `materialCreate.ms` (`AlecCreate_slots`, inputs, link, composeTip, swap), `materialCreatePopup.py` (label in text).
- Read first: PROGRESS "Read next"; `materialCreate.ms:113-295` (selection, slots, swap, inputs, wire, link, Multi/Sub tex, composeTip).
- Test: labels with 2 maps / a VRayMtl / nothing selected; Mix and Falloff take 2 maps, Triplanar and Color Correction 1, NormalMap into the bump slot, Multi/Sub takes materials; Swap on Mix.
- Hand checks: each wiring button over real Slate selections, labels readable, undo of each.

### Phase 3: Alt+click to Slate
- Goal: Alt read on click (`QApplication.keyboardModifiers()`), `AlecCreate_showInSlate mat`: open / front Slate, find the node in any view or put it in "Alec Tools" (made once), select, zoom; title hint and tips.
- Files: `materialCreate.ms`, `materialCreatePopup.py`, `docs/verified/sme.md`.
- Read first: PROGRESS "Read next"; `materialCreate.ms:31-62` (active view, place node); `docs/verified/sme.md`; `smeCursor.py` (grep `def `).
- Test: material in no view lands in "Alec Tools"; a second call keeps the view count; a material already in a view is not added again.
- Hand checks: Alt+click with Slate closed, open on another view, floating; zoom lands on the node.

## Later, to pick
- Type-to-filter box, Enter repeats last, cm defaults for Noise/Triplanar/Dirt: offered, not chosen now.
- Arnold / OpenPBR+OSL version of the popup: out (V-Ray GPU only).

## Checks before writing (one probe batch per phase, only what `docs/verified/` lacks)
- Phase 1: class names `VRayNoiseTex`, `VRayUVWRandomizer`, `VRayDirt`, `VRayBump2Normal`, `VRayColor2Bump`, `Mix`, `Falloff`, `Color_Correction`, `Noise`, `Gradient_Ramp`; VRayMtl metalness / reflection / refraction / glossiness / IOR property names; a swatch 179 read in the rendering space; materials of the Slate views by name; GPU support list (Chaos docs, not Max).
- Phase 2: input slot names of Mix, Falloff, Color_Correction, VRayColor2Bump, VRayBump2Normal, VRayUVWRandomizer.
- Phase 3: SME view by name, create view, set active view, select a node and zoom to it, open/front of a floating Slate.

Windows: each phase starts the next one itself, see planning/planning_readme.md.
