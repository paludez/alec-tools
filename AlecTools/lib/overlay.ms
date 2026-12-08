-- Viewport overlay shared by the tools: boxes, lines and text, in world space, drawn with gw.* from the tool's redraw callback:
--   fn AlecX_draw = if <the tool is running> do AlecTools_drawOverlay ov
--   AlecTools_beginOverlayTool AlecX_draw ctrlAction ... AlecTools_endOverlayTool() (lib/overlayTool.ms, never the callback directly)
-- The overlay is filled when something changes, not on every redraw. Lengths are written with units.formatValue (scene units).

-- boxes = #(bottom 4 corners, top 4 corners), lines = #(p1, p2) (in lineColor) or #(p1, p2, color), labels = #(point, text), #(point, text, pixel shift) or #(point, text, pixel shift, color),
-- points = world points (in pointColor) or #(point, color), drawn as markers that keep their size on screen, on top of the geometry (a pivot sits inside its object),
-- outline = #(p1, p2) world segments of the face under the mouse (a face pick), drawn on top in outlineColor,
-- frames = matrix3s drawn as colored axes at their origin (AlecTools_drawFrame), on top of everything but the labels,
-- snap = the world point where a snap caught the mouse (AlecTools_snapPoint), drawn by AlecTools_drawSnapMark (lib/objectSnap.ms), or undefined
struct AlecTools_Overlay (boxes = #(), lines = #(), labels = #(), points = #(), outline = #(), frames = #(), snap = undefined, outlineColor = color 255 200 40, boxColor = green, lineColor = yellow, textColor = yellow, pointColor = yellow, pointMarker = #bigBox)

-- the drawing style of the tools that build or edit a shape (the create tools)
global AlecTools_axisColors = #(color 224 80 80, color 96 192 96, color 80 128 224)  -- X, Y, Z
global AlecTools_drawColor = color 0 200 190      -- the outline of a shape
global AlecTools_hatchColor = color 0 110 105
global AlecTools_typedColor = color 255 160 40    -- a size label whose value was typed
global AlecTools_pivotColor = color 0 220 255
global AlecTools_hatchLines = 14                  -- hatch lines across a shape
global AlecTools_axisPixels = 40                  -- drawn axis length on screen
global AlecTools_circleSegs = 48                  -- lines of a drawn circle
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

-- the sides of the polygon through the points (world), closed back to the first
fn AlecTools_addPolygon ov points =
	for i = 1 to points.count do append ov.lines #(points[i], points[(mod i points.count) + 1])

-- an arc of radius r around c in the plane of the unit vectors u, v (frame coords), from angle a0 to a1 (degrees)
fn AlecTools_addArc ov c u v r frame col a0:0 a1:360 =
(
	local n = amax 4 ((AlecTools_circleSegs * (a1 - a0) / 360) as integer)
	local prev = undefined
	for i = 0 to n do
	(
		local a = a0 + (a1 - a0) * (i as float / n)
		local p = (c + (u * (cos a) + v * (sin a)) * r) * frame
		if prev != undefined do append ov.lines #(prev, p, col)
		prev = p
	)
)

-- the hatch of the disc of radius r around c (frame coords, in the plane z = c.z): lines x - y = const across it
fn AlecTools_addDiscHatch ov c r frame =
(
	local n = AlecTools_hatchLines
	local across = [1, 1, 0] / (sqrt 2.0)
	local along = [-1, 1, 0] / (sqrt 2.0)
	for i = 1 to 2 * n - 1 do
	(
		local d = (i as float / n - 1) * r
		local half = sqrt (r * r - d * d)
		local m = c + across * d
		append ov.lines #((m - along * half) * frame, (m + along * half) * frame, AlecTools_hatchColor)
	)
)

-- the end a of a line toward b, both in the rectangle [0, size]: pulled onto the corner circle of radius r when it is outside it;
-- undefined when the line misses the circle
fn AlecTools_rectClipEnd a b size r =
(
	local k = [amax r (amin a.x (size.x - r)), amax r (amin a.y (size.y - r)), 0]
	if distance a k <= r + AlecTools_tiny then a
	else
	(
		local d = b - a
		local w = a - k
		local qa = dot d d
		local qb = 2 * (dot w d)
		local disc = qb * qb - 4 * qa * ((dot w w) - r * r)
		local t = if disc < 0 then -1 else (-qb - sqrt disc) / (2 * qa)
		if t < 0 or t > 1 then undefined else a + d * t
	)
)

-- the hatch of the rectangle of signed sides s.x, s.y from corner c0 (frame coords), corners rounded by r: lines u + v = const
fn AlecTools_addRectHatch ov c0 s r frame =
(
	local n = AlecTools_hatchLines
	local size = [abs s.x, abs s.y, 0]
	-- from the rectangle [0, size] to the side of c0 the sides go
	local turn = [(if s.x < 0 then -1 else 1), (if s.y < 0 then -1 else 1), 0]
	if size.x >= AlecTools_tiny and size.y >= AlecTools_tiny do
		for i = 1 to 2 * n - 1 do
		(
			local c = i as float / n
			local a = (if c <= 1 then [c, 0, 0] else [1, c - 1, 0]) * size
			local b = (if c <= 1 then [0, c, 0] else [c - 1, 1, 0]) * size
			local p = AlecTools_rectClipEnd a b size r
			local q = AlecTools_rectClipEnd b a size r
			if p != undefined and q != undefined do
				append ov.lines #((c0 + p * turn) * frame, (c0 + q * turn) * frame, AlecTools_hatchColor)
		)
)

-- the outline of that rectangle: the 4 sides (the 2 from c0 in the X and Y colors) and the arcs of the rounded corners
fn AlecTools_addRectOutline ov c0 s r frame =
(
	local x = [(if s.x < 0 then -1 else 1), 0, 0]
	local y = [0, (if s.y < 0 then -1 else 1), 0]
	local w = abs s.x
	local h = abs s.y
	for j = 0 to 1 do
	(
		local start = c0 + y * (j * h)
		local col = if j == 0 then AlecTools_axisColors[1] else AlecTools_drawColor
		append ov.lines #((start + x * r) * frame, (start + x * (w - r)) * frame, col)
	)
	for i = 0 to 1 do
	(
		local start = c0 + x * (i * w)
		local col = if i == 0 then AlecTools_axisColors[2] else AlecTools_drawColor
		append ov.lines #((start + y * r) * frame, (start + y * (h - r)) * frame, col)
	)
	if r >= AlecTools_tiny do
		for i = 0 to 1 do for j = 0 to 1 do
		(
			local center = c0 + x * (if i == 0 then r else w - r) + y * (if j == 0 then r else h - r)
			local u = if i == 0 then -x else x
			local v = if j == 0 then -y else y
			AlecTools_addArc ov center u v r frame AlecTools_drawColor a1:90
		)
)

-- the label "name value" of a size at p (world): orange when the value was typed, yellow when measured
fn AlecTools_addSizeLabel ov p name value typed =
	append ov.labels #(p, name + " " + units.formatValue value, [6, -6, 0], (if typed then AlecTools_typedColor else yellow))

-- the pivot places to pick from (world points): yellow, the one at index hovered red
fn AlecTools_addPivotPlaces ov places hovered =
	for i = 1 to places.count do append ov.points #(places[i], (if i == hovered then red else yellow))

-- the pivot at p (world)
fn AlecTools_addPivot ov p = append ov.points #(p, AlecTools_pivotColor)

-- the points of a pick so far (world), joined in col; no line into the point at index gapAt (the second line of an intersection)
fn AlecTools_addPickPath ov points col gapAt:0 =
	for i = 2 to points.count where i != gapAt do append ov.lines #(points[i - 1], points[i], col)

-- the distance from p1 to p2, written at their middle
fn AlecTools_addDistanceLabel ov p1 p2 = append ov.labels #((p1 + p2) / 2, units.formatValue (distance p1 p2), [6, -6, 0])

-- the point a pick found (a middle, an intersection)
fn AlecTools_addFoundPoint ov p = append ov.points #(p, white)

global AlecTools_labelOutline = 4  -- padding of the black box behind overlay text, in pixels

-- text at a world point, moved by shift pixels, on a solid black box AlecTools_labelOutline pixels larger on each side, so it
-- reads on any background (shifted black copies of the text let the background show through: its edges are half transparent).
-- While drawing, gw.getTextExtent gives the size of the ink alone, so the height comes from "|Agy" (tallest and lowest letters,
-- one height for every label); their ink starts 2 px above the point. gw.hRect fills one pixel less than its box's width and height
fn AlecTools_drawLabel p text col shift =
(
	local s = (gw.hTransPoint p) + shift
	local w = AlecTools_labelOutline
	local wide = (gw.getTextExtent text).x
	local high = (gw.getTextExtent "|Agy").y
	gw.hRect (box2 (s.x - w) (s.y - 2 - w) (wide + 2 * w + 1) (high + 2 * w + 1)) black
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

-- the axes of frame m at its origin, a fixed length on screen, and a square at the origin; drawn now, in a redraw callback.
-- An axis's screen direction comes from a tenth of the view's width: a 1-unit step can be under a pixel and turn with rounding
fn AlecTools_drawFrame m =
(
	local o = gw.hTransPoint m.row4
	local axes = #(m.row1, m.row2, m.row3)
	local len = (gw.getVPWorldWidth m.row4) / 10
	for i = 1 to 3 do
	(
		local e = gw.hTransPoint (m.row4 + axes[i] * len)
		local d = [e.x - o.x, e.y - o.y, 0]
		if length d > 0.01 do
		(
			gw.setColor #line AlecTools_axisColors[i]
			gw.hPolyline #(o, o + (normalize d) * AlecTools_axisPixels) false
		)
	)
	gw.hMarker o #hollowBox color:white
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
	gw.setColor #line ov.outlineColor
	for l in ov.outline do gw.hPolyline #(gw.hTransPoint l[1], gw.hTransPoint l[2]) false
	if ov.snap != undefined do AlecTools_drawSnapMark ov.snap
	for m in ov.frames do AlecTools_drawFrame m
	for t in ov.labels do AlecTools_drawLabel t[1] t[2] (if t.count > 3 then t[4] else ov.textColor) (if t.count > 2 then t[3] else [0, 0, 0])
	gw.enlargeUpdateRect #whole
	gw.updateScreen()
)
