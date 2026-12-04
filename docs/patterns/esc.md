# Esc on a caddy

The rule: Esc does what Cancel does, on every caddy, wherever the focus is. All of it lives in the `Caddy` base class (`lib/AlecTools_caddy.py`); a new caddy gets it for free by overriding `closed()` (undo the preview) and, if needed, `cancel()`.

How Esc gets there (three ways, all needed; facts in `docs/verified/esc-timers.md`):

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
