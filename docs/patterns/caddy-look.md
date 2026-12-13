# Caddy look

One visual language for every caddy. Build from the pieces in `lib/AlecTools_caddy.py`; never style a caddy's widgets by hand.

- **Colors:** only `COLORS` (and `AXIS_COLORS` for X / Y / Z). The look is `STYLE`; a caddy adds to it only for widgets `STYLE` lacks (a combo box, a tree).
- **Title:** the macro's `buttonText`, `Group - Name` (`Create - BBox`, `Settings - Overlays`). The ini `section` may differ and stays as it is (it keeps where the caddy was left).
- **Title band:** help icon right after the title; Reset ↺ (when there are defaults), OK ✓, Cancel ✕ at the right end. A caddy whose own buttons do the work (`buttons=False`) and the bare popups at the mouse (Move, Rotate, Scale, Transform Popup, Material Create) are the only ones without OK / Cancel. A bar (`AlecTools_commandBar.py`) puts help, ✓, ✕ at the end of its input line.
- **Choices (one of several):** `add_choice`, chips in `chip_grid`: equal columns, a short last line stretches its last chip. Pick `columns` so lines come out full where possible.
- **Several on / off chips** (X Y Z): `add_toggles`, also `chip_grid`.
- **One on / off option:** `add_toggle` = `switch` (a small box, blue when on, the text beside it). Never a wide checkable button: it shouts.
- **Actions:** `add_button` (a plain chip); a section that opens and closes is an `add_button` whose text ends in ▸ / ▾.
- **Not available yet:** `setEnabled(False)`; it stays a quiet chip (`chip_off`, `disabled` text), never vanishes.
- **Shortcut keys:** `KeyChip` (and `key_text` for a label): the key bold in blue, underlined where the text has it, else after the text (`Pick V`); dark on a lit chip. One shortcut per chip; a chip named by its value only (Box, Top) has no key.
- **Text case:** chips and labels start with a capital (`World`, `Mid`), units and math stay as written (`cm`, `h = d`).
- **Value boxes:** `add_value` (`ValueField`) or `INPUT_STYLE` boxes; they fill their column. A live value is shown with `show_live` (grey placeholder, a thin space before it).
- **Colors picked by the user:** a small swatch (40 × 18) with the hex value as its tooltip.
- **Results and prompts:** `add_result` (yellow); errors in `COLORS["error"]`.
