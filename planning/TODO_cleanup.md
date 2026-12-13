# Cleanup to review (from /simplify, 2026-12-08)

Skipped because each is a bigger redesign or would change behavior. Pick what is worth doing.

## Bigger redesigns

- [ ] **Command bar rebuilt on every mouse move.** `AlecTools_commandBar.py` `show_state` (and `transformBarCaddy.py`'s) runs from `AlecTools_ptShow` on every mouse move: about 15 calls into MAXScript plus widget updates each time. Split it: a light update (live text, cursor) per move, the full one only after a click, a command or a mode change.
- [ ] **Transform Bar repeats its math per mouse move.** `AlecTransformBar_second`, `_amount` and `_prompt` run 2-3 times per move (`_track`, then `_readout` via `live_text`). Keep the second point and amount from `_track`; push the prompt only when the state changes. Also skip `applyFromStart (matrix3 1)` while there is no second point and nothing moved.
- [ ] **Restart loop copied.** `lib/typedPointTool.ms` copies the create tools' tool loop from `lib/shapes.ms` (`AlecTools_createLoop`, `_createToolClick`, `_createEnd`, the restart-after-click and stop handling). One shared "restart tool" helper with callbacks would serve both. The "wait until both mouse buttons are up" loop is also in `viewportClicks.ms`.
- [ ] **Chip and keyboard keeping copied.** `AlecTools_commandBar.py` `KeyChip` copies `AlecTools_createCaddy.Chip`; its `take_keys` / `keep_keys` timer copies `CreateCaddy`'s. One chip class and a small shared mixin.
- [ ] **Shared help lines in two bars.** About 15 help lines (point options, Ortho / Polar, UCS, Plane, 2D / 2.5D / 3D, right click) are in both `polylineCaddy.py` and `transformBarCaddy.py`, already worded differently. A shared block in `AlecTools_commandBar.py` (as `HELP_PICKS` in `AlecTools_createCaddy.py`); the help text would change and reorder.
- [ ] **Tool names in the shared caddy module.** `AlecTools_caddy.py` `MODE_MACROS` names the Move / Rotate / Scale Bar macros, a third registry beside `SWITCH_MACROS` and `CREATE_MACROS`. Better: a class attribute on the caddy (e.g. `SHORTCUT_GROUP`) that `ToggleKey` reads. `AlecTools_toggleModeTool` (common.ms) also builds function names from strings and does not call `note_shortcut` as `switchTool` does.
- [ ] **Python modules listed by hand for Reload.** `lib/common.ms` lists each shared `.py` module to reload; a forgotten one runs stale code until a Max restart. Reload every loaded module whose file is under `AlecTools_root` instead.
- [ ] **Toolbar title room per widget type.** `AlecToolbar.py`: each child type (button stylesheet, `TransformFields`, separator) reserves `TITLE_HEIGHT` itself. Reserve it once at the toolbar level.

## Smaller

- [ ] **Snap helper adds the children itself.** `AlecTools_keepFromSnaps` could expand descendants so callers cannot forget; it is in `common.ms`, which loads before `nodes.ms`, so it would have to move to `nodes.ms` (with `AlecTools_releaseSnaps`).
- [ ] **Overlay Settings toggle by hand.** `overlaySettings.py` (and `maxSettings.py`) close themselves when already open. Let `AlecTools_toggleTool` run a `.py` file as `switchTool` does; both macros then use it.
- [ ] **Text padding default in two places.** `4` in `lib/overlay.ms` and `OUTLINE_DEFAULT` in `overlaySettings.py`; the key `"labelOutline"` in `prefs.ms` and `overlaySettings.py`. Keep both in one place; maybe an `AlecTools_writePref` next to `AlecTools_readPref`.
- [ ] **Two screen refreshes per redraw.** `AlecTools_drawOverlay` (overlay.ms) flushes, then `AlecTools_ptDraw` (typedPointOptions.ms) draws more and flushes again. A `flush:false` keyword, one flush at the end.
- [ ] **Text height measured per label.** `AlecTools_drawLabel` (overlay.ms) calls `gw.getTextExtent "|Agy"` for every label on every redraw; measure once per `drawOverlay`.
- [ ] **`python.import` on every move.** `AlecTools_ptShow` imports `AlecTools_caddy` on every mouse move (also per click in `typedPointTool.ms`); keep the module in a global.
- [ ] **Dock check timer.** `AlecTools_commandBar.py` `keep_keys` runs `layout_now()` (5 MAXScript calls) every 60 ms while the bar is open; compare cheaper Qt values or re-dock from Max callbacks.
