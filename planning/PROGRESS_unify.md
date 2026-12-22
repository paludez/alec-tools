# PROGRESS: unify

## Decided on the way (changes to the plan, still true)
- 23 icons of our own, not 20: Create Box, Cylinder and Polyline are ours too, turquoise with no fill (the user). Files are named by `macroScript` name, made by `tools/build_icons.ps1`.

## Phases
- Phase 1: icons, Icon Browser: done, time not measured

## Phase 2: names and messages: done
- Took: not measured
- Files: new `tools/check_names.py`; `lib/common.ms` (`AlecTools_say`, `AlecTools_report name summary details`); the 7 renamed macros, every file
  with a message, viewport prompt or undo label, `HELP` texts, docs, `tests/selectSameMaterial_test.ms`.
- Test: `check_names.py` and pyflakes clean, `selectSameMaterial_test` 0 failures, the changed tool `.ms` files load.
- Differences from the plan: `AlecTypeTransform_name` stays (it is the caddy section), the full name is the new `AlecTypeTransform_label`.
- Hand checks: not reported one by one, the user said to take them as passed (the renamed tools keep their shortcuts; the Edit menu shows the new undo names).
