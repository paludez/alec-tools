# Tool patterns

## Macros

- Every macro is one call into `lib/common.ms`, and the tool's entry is `Alec<Tool>_run`, the prefix spelled like the tool's name:
  - `AlecTools_runTool file call`: a tool without a caddy.
  - `AlecTools_toggleTool section file call`: a tool that opens its caddy at once; pressed again, the caddy closes (as Cancel).
  - `AlecTools_runCaddyTool section file fnName`: a click applies at once with the last settings, Shift+Click or a right click on its toolbar button opens the caddy (Universal Converter, Map Converter, Light Converter).
  - `AlecTools_switchTool section file call`: Move, Rotate, Scale, Transform Popup and Material Create, which give way to each other: the open one is accepted, then the new one opens. Their caddies know each other's shortcuts from Max's hotkey file (`ToggleKey` in `lib/AlecTools_caddy.py`).
  - `AlecTools_runPython file`: a tool that is only a `.py`; a caddy made this way toggles itself (see the end of `tools/setup/maxSettings.py`).
- `file` is relative to `tools/` (`"transform/midBetween.ms"`). A tool's files go in the folder of its macro group: `create`, `transform`, `measure`, `dimension`, `material`, `convert`, `setup`; Visibility and Layer share `scene`. A new group gets a new folder; lib/common.ms puts every folder of `tools/` on `sys.path`, so a `.py` imports a module of another folder by its name alone.
- Reload Alec Tools is the one exception: it must work when lib is broken.
- **One name per action, the same everywhere.** `toolTip` and `buttonText` are the same text, `Group - Name` (`Pivot - Center`, `Transform - Move`, `Measure - Angle`; groups so far: Pivot, Transform, Measure, Dimension, Create, Material, Convert, Visibility, Layer, Setup), short, with no description in it. That is the name in the Hotkey Editor, on the toolbar and in the Edit Toolbar list. A new macro joins an existing group when one fits, and is named like its siblings. Inside a tool (caddy section and title, prompt line, undo entry, help texts) the same name is used without the group (`Move`, `Measure Angle`), or with it and no dash when the name alone says too little (`Material Create`). A macro's `macroScript` name is the one thing that may differ (`Grab` for Move): shortcuts are saved by it, so it is never renamed. How a tool is used goes in its caddy's `HELP`.
- Every macro has an `iconName:`: the icon the user named, or else a real Max icon that fits, checked to exist (the Icon Browser macro lists them) and not used by another macro. A tool the user starts by hand also goes into `DEFAULTS["buttons"]` in `tools/setup/AlecToolbar.py`.

## Caddy tools

- A tool with options and a preview has a caddy (see `bbox.ms` + `bboxCaddy.py`, `distribute.ms` + `distributeCaddy.py`). The `.ms` holds the logic and small functions the caddy calls; the `.py` only builds the caddy.
- Settings struct kept with `lib/settings.ms`, plus a session struct. Preview with `undo off`, OK redoes it in one `undo "Name" on`, Cancel/close restores.
- The tool file calls `AlecTools_closeCaddy()` on load and before a new session.
- BBox, Distribute, Mid Between and Measure Angle share one behavior:
  - The caddy opens as soon as the tool starts. With nothing selected, `AlecTools_hasSelection()` shows "Select objects first" for 2 s and the tool does not start (Measure Angle needs no selection and skips it).
  - Reset, OK and Cancel buttons and the help icon.
  - Enter = OK (`ENTER_WATCH = True` when the tool keeps the keyboard in a viewport), right click or Esc = Cancel.
  - BBox and Distribute also take a left click in a viewport as OK and a right click or Esc as Cancel, with no quad menu: after the caddy is shown their `_run` calls `AlecTools_clickLoop()` (`lib/viewportClicks.ms`, a mouse tool). The caddy's `closed()` calls `AlecTools_clickEnd()`, and a pick of its own is wrapped in `AlecTools_clickPause()`.
- The popups at the mouse (Move, Rotate, Scale, Transform Popup, Material Create) take Enter or a left click in a viewport as accept and a right click as cancel through the `ViewportClicks` class in `lib/AlecTools_caddy.py`.
- Esc on any caddy is Cancel; a subclass adds nothing for it (see "Esc on a caddy" below).
- A caddy with value boxes sets `KEY_TOGGLES = True`, so the tool's shortcut closes it while typing.
- A mouse tool of your own that runs beside a caddy skips its events while `AlecTools_overCaddy()`.
- The create tools (Box with Box / Plane / Rectangle, Cylinder with Cylinder / Sphere / Circle) share their tool and caddy (`lib/shapes.ms`, `lib/AlecTools_createCaddy.py`, bases in `lib/shapesBases.ms`); a tool gives one shape struct and one caddy subclass per type, and changing the type opens the other caddy in its place (`let_go`). A defined object stays editable: right click or Enter makes it, N makes it and starts the next one, a left click does nothing; Esc cancels, also in a pick; Ctrl+Z / Ctrl+Y are handed to Max. A macro for one type (Create - Rectangle, Create - Sphere) toggles the tool on that type and is not on the toolbar. Started while another create tool runs (its button, or its shortcut through `CREATE_MACROS` in `lib/AlecTools_caddy.py`), that one is cancelled and the new one starts after it.
- A caddy that takes keys while its mouse tool runs (the create tools: sizes and command letters) keeps the focus in one of its text boxes, and the tool hands it back after each viewport click with `tell_open "take_keys"`; the tool feeds it live values the same way (`AlecTools_caddy.tell_open method args...` runs that method on the open caddy that has it). A click of the tool on the caddy goes through `AlecTools_caddyClick()` (`lib/overlayTool.ms`).

## Esc on a caddy

The rule: Esc does what Cancel does, on every caddy, wherever the focus is. All of it lives in the `Caddy` base class (`lib/AlecTools_caddy.py`); a new caddy gets it for free by overriding `closed()` (undo the preview) and, if needed, `cancel()`.

How Esc gets there (three ways, all needed; facts in the "Esc and timers" section of `max-verified.md`):

- **A text box of the caddy has the focus:** Qt delivers the key, the box passes it up, `Caddy.keyPressEvent` calls `cancel()`.
- **The caddy is the active window but no text box has the focus** (a button was clicked, an empty part, a caddy without boxes): no key event arrives at all. `Caddy.check_keys` (a 50 ms timer that every caddy starts in `showEvent`) reads Esc from Windows and posts `CANCEL_EVENT`; `Caddy.event` then calls `cancel()`. It does nothing while a pick tag is up (`pick_tag_shown()`), because that Esc belongs to the pick.
- **A viewport has the keyboard** (the Max window is active): Max gives Esc to whatever runs there, and that code closes the caddy: the click tool of `lib/viewportClicks.ms` in its `on stop` (BBox, Distribute), a `tool` of the tool itself in its `on stop` (Measure Angle), a pick loop when `pickObject` / `pickPoint` returns `undefined` / `#escape` (Mid Between).

When writing or changing a caddy:

- Do not add Esc code to a subclass, and do not reimplement `keyPressEvent` or `event` without calling the base class for the keys and events it does not take (`ViewportClicks.event` is the example).
- One exception: Max gives a running `tool` the same abort for Esc and for a right click, and in the create tools a right click makes the object, so `AlecTools_createRightClick` first asks whether Esc is down (`key_down`) and cancels then.
- The create tools run their picks (F, D, M, I, Q, V, Align, Alt+axis) inside their own `tool`, with no tag: a right click ends the pick, Esc cancels the whole tool.
- A pick started from a caddy button (`add_pick`) goes through `AlecTools_withPickTag`: the tag is what tells `check_keys` to leave Esc to the pick, so the pick ends and the caddy stays. A pick loop that *is* the tool (Mid Between) shows no tag, and Esc there cancels the whole tool.
- A caddy with a click tool (`AlecTools_clickLoop`) calls `AlecTools_clickPause()` before a pick of its own. `max select` in the pause does not end the click tool at once when it is called from a caddy's handler: its `on stop` comes only after the handler has returned (seen in the Listener, 2026-11-12). So the pause leaves the tool quiet (clicks ignored, its stop closes nothing) until `AlecTools_clickLoop` starts it again, which it does once both mouse buttons are up.
- A dialog, menu or Qt popup of a tool is a plain Qt class and closes on Esc by itself. While a dialog of the caddy is open the caddy is not the active window, so `check_keys` leaves it alone.
- No guard around Esc: no "is Esc down" test, no waiting for the key to come up, no `escapeEnable` switching. Callbacks call MAXScript directly. `escapeEnable = false` in `AlecTools_load` is what makes that safe.
- Say it in the texts: the caddy's `HELP` lists Esc next to Cancel.

Checking it:

- `tests/caddyPattern_test.ms` sends an Esc key event (`cp_escape`) and the watcher's `CANCEL_EVENT` (`cp_escape_watched`) to each caddy. **This proves the code path, not the keyboard:** a sent event reaches a button or the caddy itself, a real Esc does not. Every Esc change therefore ends with hand checks by the user: Esc with the focus in a text box, after a click on a button or an empty part of the caddy, with the mouse in a viewport, held for a second, and during a pick started from the caddy.
- A new caddy is added to the Esc block of that test (`CP_escTest`).
- Do not test "this name is gone from the module" in a live session: `importlib.reload` keeps names that were removed from the file.
- An exception between creating a caddy or popup and showing it leaves a hidden one behind as a child of the Max window; code that walks those children then meets an object of the old class. If a test fails on such a leftover, delete the hidden ones in Max and fix what threw.

## Caddy help

- Every caddy has a mini help: `add_help(HELP)` puts a small info icon at the right end of the title band (top right corner on a bare caddy; `help_icon(HELP)` to place it in a row instead), with the help as its tooltip; a click shows the tooltip.
- `HELP` is a module constant, `"\n".join([...])` of short lines (at most about 90 characters): one line per row or button saying what it does (`Name: ...`, the name turns bold; a continuation line is indented with four spaces), then what the mouse and keys do on the boxes (type a value or arithmetic + Enter, middle drag = ladder, right click = reset) and what OK / Enter, Cancel / Esc and the macro again do. Only what the code really does.
- Buttons and choices whose meaning is not obvious also get their own `setToolTip`.

## Viewport tools

- A tool that waits for a click (`pickObject` / `pickPoint`) runs it through `AlecTools_withPickTag text f`, so the bright tag shows in the viewport while it waits; the tag never closes a caddy.
- A tool that measures in the viewport is a `tool` started with `startTool` (see `measure*.ms`): the first click comes twice, skip `clickno == 2`; a right click ends and clears.
- Status messages go to `displayTempPrompt` / `replacePrompt`, starting with the tool's name. Lengths through `units.formatValue`.
- Viewport drawing goes through `lib/overlay.ms`: fill an `AlecTools_Overlay` with its `AlecTools_add*` helpers (arcs, hatches, size labels, pivot places, pick paths) when something changes, draw it with `AlecTools_drawOverlay` in the redraw callback. A tool keeps only what decides what to draw (its state); the shapes, colors and labels themselves are shared, so a new tool (Edit Pivot, for example) looks like the create tools.
- A `tool` that clicks points with snaps runs through `AlecTools_withSnaps f ownMark:true` and draws its own snap mark: in `freeMove` / `mouseMove` it keeps `AlecTools_snapPoint worldPoint` and puts it in its overlay's `snap`, and the clicked points go into `points` (squares). Max's own snap marker can sit on another snap than the point the tool gets (a vertex caught, the marker on the middle of an edge), so it stays hidden.

## Toolbar

- The Alec Tools toolbar is a Qt `QToolBar` on the Max main window: `tools/setup/AlecToolbar.py`, created by `tools/setup/toolbar.py` at the end of `AlecTools_load`. The field rows, also used by the Transform Popup, are in `tools/setup/AlecToolbarFields.py`, the editor in `tools/setup/AlecToolbarEditor.py`.
- Each button runs a macro (`macros.run "Alec Tools" name`) with the macro's own text and `iconName:`.
- The buttons, order, separators and looks are kept in `AlecTools.toolbar.json` in `getDir #userScripts` (defaults in `DEFAULTS`), edited with the Edit Toolbar macro; the dock edge is in the ini. A right click on the toolbar opens no menu.
- Buttons whose macro reads `AlecTools_wantsOptions()` are listed in `WITH_OPTIONS` (right click = options, corner triangle).
- Checked buttons and fields refresh on Max's own events (`tools/setup/toolbarEvents.ms`: a NodeEventCallback for selection, transform and geometry, plus units and scene changes) and when the mouse enters the toolbar (Use Center has no event); no timer.
