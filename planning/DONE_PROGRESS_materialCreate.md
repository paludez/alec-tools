# PROGRESS: Material Create rework

## Phase 1: new popup and presets: done
- Took: 0 h 16 min active
- Files: changed `tools/material/materialCreatePopup.py` (rewritten: 4 columns from `AlecCreate_columns`, title row, handlers as module functions), `tools/material/materialCreate.ms` (OSL / Uber / OpenPBR-files code out; presets, assign targets, button table at the end), `tools/material/smeCursor.py` (`hide_all_maps` removed, no user left), `docs/verified/materials.md`, `docs/verified/sme.md`; new `tests/materialCreate_test.ms`.
- Test: passed (20 checks).
- Hand checks for the user: viewport (2 columns, count, assign, undo), Slate (4 columns, node at the mouse, preset reselected), screen edge, closing, GPU render of the presets: OK.
- Decided on the way: VRayUVWRandomizer and VRayBump2Normal dropped (not on Chaos's GPU list, user's choice); VRayNoiseTex kept. Falloff's class is `falloff`. Class lookup ignores case. "VRayMtl from files" fills only a selected VRayMtl. Over Slate the title says "New node at the mouse".
- For the next phase: the button table is `AlecCreate_columns` (materialCreate.ms, end of file), entries `#(text, what, class)`; the popup only reads it. Compose tips still come whole from `AlecCreate_composeTip` (highlight + tip), no labels yet. Swap order only knows CompTex (`AlecCreate_slots`). Undo per click is not testable through MCP (undo is off there).
- Read next: `materialCreate.ms` grep `fn AlecCreate_slots`, `fn AlecCreate_inputs`, `fn AlecCreate_composeTip`, `fn AlecCreate_link`, `fn AlecCreate_columns`; `materialCreatePopup.py` `def tip`, `def button`.

## Phase 2: Slate wiring: done
- Took: not counted (`plan_time.ps1` does not find this window: it was started by the Phase 1 window, its first line is not the "Continue" line)
- Files: changed `tools/material/materialCreate.ms` (`AlecCreate_compose` replaces `AlecCreate_composeTip`: #(takes, into, tip); `AlecCreate_countText`; inputs for Mix, falloff, Color_Correction, VRayColor2Bump; swap for Mix), `tools/material/materialCreatePopup.py` (`compose_label`, `action` replaces `tip`: label in the button text), `tests/materialCreate_test.ms` (+12 checks), `docs/verified/materials.md` (slot names).
- Test: passed (32 checks).
- Hand checks for the user (OK): over Slate with 2 maps / 1 map / a map + VRayMtl / a VRayMtl / 3 materials selected: labels (`CompTex ← 2 maps`, `NormalMap ← map → VRayMtl`, `VRayBitmap → VRayMtl`, `VRayMtl from files → fill VRayMtl`, `Multi/Sub ← 3 mtls`) readable; each wiring button wires; Swap order on a Mix; Ctrl+Z undoes each in one step.
- Decided on the way: arrows are added in Python (MAXScript gives words only, no non-ASCII in .ms). Color2Bump only takes a map, it does not go into the bump slot (the plan's label list). Falloff has no Swap (plan: CompTex or Mix).
- For the next phase: nothing open.
- Read next: `materialCreate.ms` grep `fn AlecCreate_activeView`, `fn AlecCreate_placeNode`, `fn AlecCreate_presetAssign`, `fn AlecCreate_assign`; `materialCreatePopup.py` `def press`, `def preset`, `def title_text`; `docs/verified/sme.md`.

## Phase 3: Alt+click to Slate: done
- Took: not counted (started by the Phase 2 window, like Phase 2: `plan_time.ps1` does not find it)
- Files: changed `tools/material/materialCreate.ms` (`AlecCreate_slateView`, `AlecCreate_showInSlate`; `AlecCreate_presetAssign`, `AlecCreate_add`, `AlecCreate_fromFiles` give the material), `tools/material/materialCreatePopup.py` (Alt read in `press`, hint in the title and tips over a viewport, HELP line), `tests/materialCreate_test.ms` (+4 checks), `docs/verified/sme.md`.
- Test: passed (36 checks).
- Hand checks for the user (OK): Alt+click a preset / VRayMtl over a viewport with Slate closed, open on another view, floating; the node selected and zoomed to; a material already in a view opens that view.
- Decided on the way: the active view wins when it already shows the material; the "Alec Tools" node is not part of the click's undo step (only the assign is).

Total: 0 h 17 min counted by `plan_time.ps1` (Phase 1 only; Phases 2 and 3 were started by the window before them and are not found). Material Create is finished.
