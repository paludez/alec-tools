# PLAN: dimensionStyles

## 1. Context
The Dimension styles and overrides are hard to follow. There are two ways to change one dimension (Line/End/Text multipliers plus overrides). Overrides are switched with pressed name buttons and keep hidden values while off. Styles are edited in a separate caddy with a pick-to-preview viewport tool, and a dimension's overrides can't be turned into a style. The new system: a **style** sets the look, **overrides** are visible exceptions on the object, the Styles caddy edits the rule and pushes it onto dimensions, and the edit caddy edits the exceptions and can turn them into a style.

## 2. Decisions
- A dimension stores `styleName` + `overrides` (JSON). A key that is present is overridden; a missing key follows the style. No on/off list.
- Line / End / Text size multipliers are dropped; a dimension overrides `Scale` or any other value instead.
- Old dimensions are converted when they are read (`AlecDimension_stateOf`): overrides that were on stay, the ones that were off are dropped, and a multiplier other than 1 becomes overrides (line: extOffset, extBeyond, lineBeyond, lineThick; end: endSize, endThick; text: textHeight, textGap, unitGap), each = the base style value x the multiplier.
- Overridden values are shown orange (`AlecTools_typedColor`, 255 160 40). Changing a value overrides it; a right click on the value's name removes that override.
- **Clear overrides**: the same name in both caddies.
- Styles caddy: live preview on every dimension of the chosen style, rebuilt on every change (drags too, there are never hundreds of dimensions). OK keeps the changes in one undo step, Cancel puts everything back. The viewport pick tool goes away.
- Styles caddy buttons: **Apply to selected** (selected dimensions get the style, overrides cleared), **Apply to all** (every dimension in the scene, after a confirmation showing the count), **Clear overrides** (this style's dimensions), **Select dimensions** (selects every dimension of this style; the caddy stays open and the selection stays after it closes).
- Edit caddy: **Clear overrides**, **Save to style** (the first edited dimension's overrides go into its style; all its dimensions update, the edited ones are left with none), **New style from this** (asks for a name, the current look becomes a style, assigned, overrides cleared). Both go into a pending copy of the styles: OK writes them, Cancel drops them.
- Match style copies the style + overrides.
- The macro ID stays `DimensionSettings`. Visible name, toolTip and buttonText become "Dimension - Styles". Same icon, same toolbar slot. File names stay the same.

## 3. Analysis
- `AlecDimension_def` (dimensionBuild.ms:10-33): `overrides` stays. `overridesOn`, `lineMult`, `endMult` and `textMult` stay as parameters, read only by the conversion, which then sets them to `#()` / 1.0. `AlecDimension_sizes` (270-281) drops the multipliers: the size is the style value x `scale`.
- `AlecDimension_overridesOn` (262-268) becomes the plain `AlecDimension_fromJson ca.overrides`. `AlecDimension_State` (dimension.ms:49) loses `overridesOn` and the multipliers.
- `AlecDimension_editOverride key enabled value` (693-709): enabled sets the key, disabled deletes it. `AlecDimension_editInfo` (711-727): "on" = the keys of the first dimension's overrides; the multipliers leave the key list.
- Style copy shared by both caddies (phase 2): `AlecDimensionSettings_styles/origin/before`, preview and restore (dimensionSettings.ms:21-126) become `AlecDimension_styleCopy*` functions in dimensionBuild.ms: open a copy, set a value, preview the dimensions of a style, restore them, write the copy plus renames and deletes in one undo step (the body of `AlecDimensionSettings_apply`, 166-197).
- Edit session (`AlecDimension_Edit`): Save to style / New style put the styles copy in the session. `AlecDimension_editAccept` (901-916) writes the copy and rebuilds the other dimensions of the touched styles inside the same undo. `AlecDimension_editEnd` restores the previewed ones.

## 4. UI
```
Dimension - Styles                    Edit (dimensions selected)
Style [Standard v] New Rename Delete  Style [Standard v]
  used by 12                          Geometry      | Text
Save as default                       Scale 1.00    | Font Arial
Geometry      | Text                  Ends (orange) | Text height 9.00 (orange)
...           | ...                   ...
Apply to selected  Apply to all       Clear overrides  Save to style
Clear overrides  Select dimensions    New style from this   Match style ...
OK  Cancel  Reset                     OK  Cancel  Reset
```
Right click on an orange name: that override is removed. Esc / right click in a viewport: Cancel (docs/patterns/esc.md). The macro again: closes the caddy.

## 5. Phases

### Phase 1: one model, visible overrides (edit caddy)
- Goal: dimensions use only style + overrides; old ones convert; the edit caddy shows overrides orange, right click removes one, Clear overrides; the multiplier rows are gone. The Settings caddy keeps working with the new rows (no override buttons there).
- Files: `tools/dimension/dimensionBuild.ms`, `tools/dimension/dimension.ms`, `tools/dimension/dimensionStyleRows.py` (`StyleRow`: name is a QLabel; orange when overridden; a right click calls `on_change(key, False, value)` when overridable), `tools/dimension/dimensionCaddy.py` (multiplier rows out, Clear overrides button, help), tests.
- Reuse: `AlecDimension_fromJson/toJson/merge`, `AlecTools_caddy.COLORS`.
- Read first: dimensionBuild.ms 1-40, 250-282; dimension.ms 45-60, 199-240, 686-728, 765-778; dimensionStyleRows.py 60-194; dimensionCaddy.py 90-125, 171-302.
- Test: `tests/dimension_style_test.ms` (replace the checks at 84-95), `tests/dimension_edit_test.ms`. Checks: override set; override removed; Clear overrides on 2 dimensions; Scale override doubles the sizes; an old dimension with an off override, an on override and textMult 2 converts (on kept, off gone, textHeight = 2 x style, multiplier back to 1); Match copies the overrides.
- Hand checks: the orange names, right click on a name, Clear overrides in the caddy.
- Done when the tests pass and the user OKs the hand checks.

### Phase 2: Dimension - Styles, live, with Apply and Save to style
- Goal: the shared style copy; the Styles caddy previews live on every dimension of the chosen style, with no viewport tool; Apply to selected / Apply to all (confirmation with the count) / Clear overrides / Select dimensions; the edit caddy's Save to style and New style from this; the visible name "Dimension - Styles".
- Files: `tools/dimension/dimensionBuild.ms` (style copy), `tools/dimension/dimensionSettings.ms` (rewritten on the copy; the tool, pause and pick code removed), `tools/dimension/dimensionSettingsCaddy.py` (no watch_tool; usage count; the three buttons; help), `tools/dimension/dimension.ms` + `dimensionCaddy.py` (the two buttons, the copy in the session, editAccept / editEnd), `macros/Alec Tools-DimensionSettings.mcr` (toolTip, buttonText), `docs/lib-index.md` if it names these files, tests.
- Note: the "selected" in Apply to selected = `for n in selection where AlecDimension_data n != undefined`.
- Read first: dimensionSettings.ms 1-263; dimensionSettingsCaddy.py 1-197; dimension.ms 669-728, 885-950; dimensionCaddy.py 171-302; tests/dimensionSettings_test.ms 55-120; tests/caddyPattern_test.ms 315-365.
- Test: `tests/dimensionSettings_test.ms` (the pick-preview checks out). Checks: a value change shows at once on this style's dimensions only; Cancel restores them; OK in one undo; Apply to selected; Apply to all covers every style; Clear overrides only on this style; Select dimensions selects exactly this style's dimensions; Save to style updates another dimension of the style and clears the edited ones; New style from this assigned with no overrides; Cancel of the edit drops both. `caddyPattern_test` only for its Dimension Settings part (the caddy file changed).
- Hand checks: the Apply to all confirmation, a drag on a value showing live, Esc in a viewport while the Styles caddy is open.
- Done when the tests pass and the user OKs the hand checks.

Windows: each phase starts the next one itself, see planning/planning_readme.md.

## 6. Later, to pick
- Nothing left.

## 7. Checks before writing
- None: the attribute keeps its parameters (no redefinition probe needed); Qt right click on a QLabel is plain Qt.
