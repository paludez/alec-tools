# PROGRESS: dimensionStyles

## Decided on the way (changes to the plan, still true)
- No conversion of old dimensions (user: files from before don't matter). `overridesOn`, `lineMult`, `endMult`, `textMult` stay in the attribute, unused, so old files load.
- The Styles caddy runs no viewport tool (user): the viewports select as usual while it is open; Esc in the caddy is Cancel.
- Apply to selected / all and Clear overrides are pending in the style copy (`nodes`, `names`, `cleared`) until OK, like the values.
- Save to style clears the overrides of the edited dimensions of that style only.
- DimensionSettings is on the toolbar after DimensionRadius, no longer in the Settings menu.

## Phases
- Phase 1: one model, visible overrides (edit caddy): done, 0 h 14 min
- Phase 2: Dimension - Styles, live, Apply, Save to style: done, 0 h 10 min (asked to finish in the same window as phase 1)

## Total: 0 h 24 min (phase 1 0 h 14 min, phase 2 0 h 10 min)
- Files: dimensionBuild.ms (AlecDimension_StyleCopy + styleCopy* fns, build over:), dimensionSettings.ms (rewritten), dimensionSettingsCaddy.py, dimension.ms (session copy, editSaveToStyle, editNewStyle), dimensionCaddy.py, dimensionStyleRows.py, macro DimensionSettings, AlecToolbar.py; tests dimensionSettings, dimension_edit, caddyPattern, overlaySettings
- Test: passed. overlaySettings_test fails on "every default button is real" (TimelineStart, TimelineEnd, TimelineFps missing): not from this plan
- Hand checks (user, not done yet): orange names, right click on a name, Clear overrides (edit caddy); Apply to all confirmation, a drag on a value showing live, click and window selection in a viewport with the Styles caddy open, one Ctrl+Z after OK
