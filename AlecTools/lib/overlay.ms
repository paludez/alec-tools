-- Viewport overlay shared by the tools: boxes, lines and text, in world space, drawn with gw.* from the tool's redraw callback:
--   fn AlecX_draw = if <the tool is running> do AlecTools_drawOverlay ov
--   AlecTools_beginOverlayTool AlecX_draw ctrlAction ... AlecTools_endOverlayTool() (lib/overlayTool.ms, never the callback directly)
-- The overlay is filled when something changes, not on every redraw. Lengths are written with units.formatValue (scene units).

-- boxes = #(bottom 4 corners, top 4 corners), lines = #(p1, p2) (in lineColor) or #(p1, p2, color), labels = #(point, text), #(point, text, pixel shift) or #(point, text, pixel shift, color),
-- points = world points (in pointColor) or #(point, color), drawn as markers that keep their size on screen, on top of the geometry (a pivot sits inside its object)
struct AlecTools_Overlay (boxes = #(), lines = #(), labels = #(), points = #(), boxColor = green, lineColor = yellow, textColor = yellow, pointColor = yellow, pointMarker = #bigBox)

-- the box lo..hi of frame, as world corners
fn AlecTools_addBox ov lo hi frame =
(
	append ov.boxes #( \
		#([lo.x, lo.y, lo.z] * frame, [hi.x, lo.y, lo.z] * frame, [hi.x, hi.y, lo.z] * frame, [lo.x, hi.y, lo.z] * frame), \
		#([lo.x, lo.y, hi.z] * frame, [hi.x, lo.y, hi.z] * frame, [hi.x, hi.y, hi.z] * frame, [lo.x, hi.y, hi.z] * frame))
)

-- a dimension from p1 to p2 (world): the line, a tick (the vector tick, both ways) at each end, and length written past the middle on the tick side
fn AlecTools_addDimension ov p1 p2 tick length =
(
	append ov.lines #(p1, p2)
	append ov.lines #(p1 - tick, p1 + tick)
	append ov.lines #(p2 - tick, p2 + tick)
	append ov.labels #((p1 + p2) / 2 + tick * 1.5, units.formatValue length)
)

-- text at a world point, moved by shift pixels, with a black outline (drawn shifted 1 pixel around it), so it reads on any background
fn AlecTools_drawLabel p text col shift =
(
	local s = (gw.hTransPoint p) + shift
	for d in #([-1, 0, 0], [1, 0, 0], [0, -1, 0], [0, 1, 0], [-1, -1, 0], [1, 1, 0], [-1, 1, 0], [1, -1, 0]) do
		gw.hText (s + d) text color:black
	gw.hText s text color:col
)

-- an entry of ov.lines, in its own color when it has one
fn AlecTools_drawLine ov l =
(
	gw.setColor #line (if l.count > 2 then l[3] else ov.lineColor)
	gw.polyline #(l[1], l[2]) false
)

-- an entry of ov.points: a plain Point3, or #(point, color)
fn AlecTools_drawPoint ov p =
(
	local plain = classOf p == Point3
	gw.hMarker (gw.hTransPoint (if plain then p else p[1])) (ov.pointMarker) color:(if plain then ov.pointColor else p[2])
)

fn AlecTools_drawOverlay ov =
(
	gw.setTransform (matrix3 1)
	gw.setColor #line ov.boxColor
	for b in ov.boxes do
	(
		gw.polyline b[1] true
		gw.polyline b[2] true
		for i = 1 to 4 do gw.polyline #(b[1][i], b[2][i]) false
	)
	for l in ov.lines do AlecTools_drawLine ov l
	for p in ov.points do AlecTools_drawPoint ov p
	for t in ov.labels do AlecTools_drawLabel t[1] t[2] (if t.count > 3 then t[4] else ov.textColor) (if t.count > 2 then t[3] else [0, 0, 0])
	gw.enlargeUpdateRect #whole
	gw.updateScreen()
)
