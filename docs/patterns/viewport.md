# Viewport tools

- A tool that waits for a click (`pickObject` / `pickPoint`) runs it through `AlecTools_withPickTag text f`, so the bright tag shows in the viewport while it waits; the tag never closes a caddy.
- A tool that measures in the viewport is a `tool` started with `startTool` (see `measure*.ms`): the first click comes twice, skip `clickno == 2`; a right click ends and clears.
- Status messages go to `displayTempPrompt` / `replacePrompt`, starting with the tool's name. Lengths through `units.formatValue`.
- Viewport drawing goes through `lib/overlay.ms`: fill an `AlecTools_Overlay` with its `AlecTools_add*` helpers (arcs, hatches, size labels, pivot places, pick paths) when something changes, draw it with `AlecTools_drawOverlay` in the redraw callback. A tool keeps only what decides what to draw (its state); the shapes, colors and labels themselves are shared, so a new tool (Edit Pivot, for example) looks like the create tools.
- A `tool` that clicks points with snaps runs through `AlecTools_withSnaps f ownMark:true` and draws its own snap mark: in `freeMove` / `mouseMove` it keeps `AlecTools_snapPoint worldPoint` and puts it in its overlay's `snap`, and the clicked points go into `points` (squares). Max's own snap marker can sit on another snap than the point the tool gets (a vertex caught, the marker on the middle of an edge), so it stays hidden.
