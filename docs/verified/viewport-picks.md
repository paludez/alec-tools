# Viewport tools and picks

- A right click calls a scripted tool's `on mouseAbort`, before the first click and after it (posted `WM_RBUTTONDOWN` / `UP`, 2026-11-29); per Autodesk's docs Esc does too.

- In a `tool` started with `startTool`, `on mousePoint clickno` fires twice for the first click (press = 1, release = 2, same point), then once per click (3, 4, ...).
- A scripted `tool` gets no key events: only mouse handlers, with `ctrlKey` / `shiftKey` / `altKey` true or false at each mouse event. A `WM_MOUSEMOVE` posted (`PostMessageW`) to the window under the cursor did not reach the tool's `freeMove`; moving the real cursor 1 pixel with `SetCursorPos` (and back at the next tick) did. That is how `lib/ctrlKey.py` makes Ctrl switch at once.
- A `tool` started with `startTool` holds the mouse: a click on a caddy (a Qt window over the viewport) reaches the tool's `mousePoint`, and the Qt button is never pressed. The tool hands it on with `AlecTools_caddy.click_caddy()` (the button under the cursor gets `click()`), as in Measure Angle.
- `toolMode.axisConstraints` reads and writes Max's axis constraint (`#x`, `#y`, `#z`, `#xy`, `#yz`, `#zx`); a `tool` can read it on every mouse move, so F5-F8 work inside a running tool without reading keys.
- A pure-Python `QTimer` that posts `WM_RBUTTONDOWN` + `WM_RBUTTONUP` (`PostMessageW`) to `viewport.getHWnd()` ends a running `pickPoint`, which returns `#rightClick` (tests use it).
- A `registerRedrawViewsCallback` function draws in every viewport with `gw.setTransform (matrix3 1)`, `gw.setColor #line`, `gw.polyline`, `gw.text` (world points), `gw.enlargeUpdateRect #whole`, `gw.updateScreen()`; the drawing stays in place when orbiting and goes with `unregisterRedrawViewsCallback fn` + `redrawViews()`.
- `gw.wTransPoint p` gives the pixel a `tool`'s `viewPoint` uses (Y from the top, within 1 pixel); `gw.hTransPoint p` counts Y from the bottom of the viewport (y = height - mouse y), and is what `gw.hMarker` / `gw.hText` take. Comparing a projected point with the mouse needs `wTransPoint` (2026-11-28, Create pivot pick).
- `viewport.getViewportFromScreenCoord [x, y]` (screen pixels) gives `#(panel, viewport index, id, hwnd, point inside the viewport, undefined)` for a point on a viewport; with `viewport.activeViewport` and `getViewSize()` it gives the active viewport's screen rectangle (`AlecTools_activeViewRect`).
- `completeRedraw()` is needed after a script assigns a material to objects, or the viewport shows it only after the next click.
- `(inverse (viewport.getTM())).row3` points toward the viewer (Top: +Z, Front: -Y), `row1` is the view's right (2026-11-30).
