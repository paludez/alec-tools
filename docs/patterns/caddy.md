# Caddy tools

- A tool with options and a preview has a caddy (see `bbox.ms` + `bboxCaddy.py`, `distribute.ms` + `distributeCaddy.py`). The `.ms` holds the logic and small functions the caddy calls; the `.py` only builds the caddy.
- Settings struct kept with `lib/settings.ms`, plus a session struct. Preview with `undo off`, OK redoes it in one `undo "Name" on`, Cancel/close restores.
- The tool file calls `AlecTools_closeCaddy()` on load and before a new session.
- BBox, Distribute, Mid Between and Measure Angle share one behavior:
  - The caddy opens as soon as the tool starts. With nothing selected, `AlecTools_hasSelection()` shows "Select objects first" for 2 s and the tool does not start (Measure Angle needs no selection and skips it).
  - Reset, OK and Cancel buttons and the help icon.
  - Enter = OK (`ENTER_WATCH = True` when the tool keeps the keyboard in a viewport), right click or Esc = Cancel.
  - BBox and Distribute also take a left click in a viewport as OK and a right click or Esc as Cancel, with no quad menu: after the caddy is shown their `_run` calls `AlecTools_clickLoop()` (`lib/viewportClicks.ms`, a mouse tool). The caddy's `closed()` calls `AlecTools_clickEnd()`, and a pick of its own is wrapped in `AlecTools_clickPause()`.
- The popups at the mouse (Move, Rotate, Scale, Transform Popup, Material Create) take Enter or a left click in a viewport as accept and a right click as cancel through the `ViewportClicks` class in `lib/AlecTools_caddy.py`.
- Esc on any caddy is Cancel; a subclass adds nothing for it (see `esc.md`).
- A caddy with value boxes sets `KEY_TOGGLES = True`, so the tool's shortcut closes it while typing.
- A mouse tool of your own that runs beside a caddy skips its events while `AlecTools_overCaddy()`.
- The create tools (Box with Box / Plane / Rectangle, Cylinder with Cylinder / Sphere / Circle) share their tool and caddy (`lib/shapes.ms`, `lib/AlecTools_createCaddy.py`, bases in `lib/shapesBases.ms`); a tool gives one shape struct and one caddy subclass per type, and changing the type opens the other caddy in its place (`let_go`). A defined object stays editable: right click or Enter makes it, N makes it and starts the next one, a left click does nothing; Esc cancels, also in a pick; Ctrl+Z / Ctrl+Y are handed to Max. A macro for one type (Create - Rectangle, Create - Sphere) toggles the tool on that type and is not on the toolbar. Started while another create tool runs (its button, or its shortcut through `CREATE_MACROS` in `lib/AlecTools_caddy.py`), that one is cancelled and the new one starts after it.
- A caddy that takes keys while its mouse tool runs (the create tools: sizes and command letters) keeps the focus in one of its text boxes, and the tool hands it back after each viewport click with `tell_open "take_keys"`; the tool feeds it live values the same way (`AlecTools_caddy.tell_open method args...` runs that method on the open caddy that has it). A click of the tool on the caddy goes through `AlecTools_caddyClick()` (`lib/overlayTool.ms`).
