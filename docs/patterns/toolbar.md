# Toolbar

- The Alec Tools toolbar is a Qt `QToolBar` on the Max main window: `tools/setup/AlecToolbar.py`, created by `tools/setup/toolbar.py` at the end of `AlecTools_load`. The field rows, also used by the Transform Popup, are in `tools/setup/AlecToolbarFields.py`, the editor in `tools/setup/AlecToolbarEditor.py`.
- Each button runs a macro (`macros.run "Alec Tools" name`) with the macro's own text and `iconName:`.
- The buttons, order, separators and looks are kept in `AlecTools.toolbar.json` in `getDir #userScripts` (defaults in `DEFAULTS`), edited with the Edit Toolbar macro; the dock edge is in the ini. A right click on the toolbar opens no menu.
- Buttons whose macro reads `AlecTools_wantsOptions()` are listed in `WITH_OPTIONS` (right click = options, corner triangle).
- Checked buttons and fields refresh on Max's own events (`tools/setup/toolbarEvents.ms`: a NodeEventCallback for selection, transform and geometry, plus units and scene changes) and when the mouse enters the toolbar (Use Center has no event); no timer.
