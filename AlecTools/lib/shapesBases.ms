-- The bases the types of a create tool share (lib/shapes.ms).
--   Rectangular (Box, Plane, Rectangle): sizes, the box from a corner or from the middle (T), pivot places, the hatch and the
--   outline with rounded corners. c0 is the corner the sides s.x and s.y start from (signed), r the corner radius (0 to half the
--   shorter side).
--   Round (Cylinder, Sphere, Circle): the radius from the mouse, the points of a circle, the drawn base.
-- Named to load after shapes.ms: its functions are used here.

-- [x, y, 0]: typed where typed, else from the mouse and clicks; the even toggle takes X for both
fn AlecTools_createRectSize =
(
	local c = AlecTools_createClicked
	local t = AlecTools_createTyped
	local x = AlecTools_createSigned t[1] c.x
	[x, AlecTools_createSigned (if AlecTools_createEven then abs x else t[2]) c.y, 0]
)

-- from the middle the mouse gives half sides
fn AlecTools_createRectFromBase p = if AlecTools_createOptions.centered then 2 * p else p

-- two opposite corners of the box of sides s and height h: from the origin, or around it (T)
fn AlecTools_createRectCorners s h =
(
	local half = if AlecTools_createOptions.centered then [s.x / 2, s.y / 2, 0] else [0, 0, 0]
	#(-half, [s.x, s.y, h] - half)
)

-- pivot fractions on a rectangle: corners, edge middles, center
fn AlecTools_createRectFracs =
(
	local steps = #(0.0, 0.5, 1.0)
	local fracs = #()
	for i = 1 to 3 do for j = 1 to 3 do append fracs [steps[i], steps[j], 0]
	fracs
)

-- the end a of a line toward b, both in the rectangle [0, size]: pulled onto the corner circle when it is outside it; undefined
-- when the line misses the circle
fn AlecTools_createRectClipEnd a b size r =
(
	local k = [amax r (amin a.x (size.x - r)), amax r (amin a.y (size.y - r)), 0]
	if distance a k <= r + AlecTools_createTiny then a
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

-- lines u + v = c across the unit square, cut to the rounded corners
fn AlecTools_createRectHatch ov c0 s r f =
(
	local n = AlecTools_createHatchLines
	local size = [abs s.x, abs s.y, 0]
	-- from the rectangle [0, size] to the side of c0 the sides go
	local turn = [(if s.x < 0 then -1 else 1), (if s.y < 0 then -1 else 1), 0]
	if size.x >= AlecTools_createTiny and size.y >= AlecTools_createTiny do
		for i = 1 to 2 * n - 1 do
		(
			local c = i as float / n
			local a = (if c <= 1 then [c, 0, 0] else [1, c - 1, 0]) * size
			local b = (if c <= 1 then [0, c, 0] else [c - 1, 1, 0]) * size
			local p = AlecTools_createRectClipEnd a b size r
			local q = AlecTools_createRectClipEnd b a size r
			if p != undefined and q != undefined do
				append ov.lines #((c0 + p * turn) * f, (c0 + q * turn) * f, AlecTools_createHatchColor)
		)
)

-- the 4 sides (the 2 from c0 in the axis colors) and the arcs of the corners
fn AlecTools_createRectOutline ov c0 s r f =
(
	local x = [(if s.x < 0 then -1 else 1), 0, 0]
	local y = [0, (if s.y < 0 then -1 else 1), 0]
	local w = abs s.x
	local h = abs s.y
	for j = 0 to 1 do
	(
		local start = c0 + y * (j * h)
		local col = if j == 0 then AlecTools_createAxisColors[1] else AlecTools_createColor
		append ov.lines #((start + x * r) * f, (start + x * (w - r)) * f, col)
	)
	for i = 0 to 1 do
	(
		local start = c0 + x * (i * w)
		local col = if i == 0 then AlecTools_createAxisColors[2] else AlecTools_createColor
		append ov.lines #((start + y * r) * f, (start + y * (h - r)) * f, col)
	)
	if r >= AlecTools_createTiny do
		for i = 0 to 1 do for j = 0 to 1 do
		(
			local center = c0 + x * (if i == 0 then r else w - r) + y * (if j == 0 then r else h - r)
			local u = if i == 0 then -x else x
			local v = if j == 0 then -y else y
			AlecTools_createArc ov center u v r f AlecTools_createColor a1:90
		)
)

-- [radius, 0, 0] clicked from a point of the base plane
fn AlecTools_createRoundFromBase p = [length p, 0, 0]

-- pivot fractions on a circle at height fraction z: the center and the 4 points on the X and Y axes
fn AlecTools_createCircleFracs z = #([0.5, 0.5, z], [1, 0.5, z], [0, 0.5, z], [0.5, 1, z], [0.5, 0, z])

-- the base circle of radius r at the origin: hatch, circle, the radius in X and its label
fn AlecTools_createCircleBase ov r f =
(
	AlecTools_createDiscHatch ov [0, 0, 0] r f
	AlecTools_createArc ov [0, 0, 0] [1, 0, 0] [0, 1, 0] r f AlecTools_createColor
	append ov.lines #([0, 0, 0] * f, [r, 0, 0] * f, AlecTools_createAxisColors[1])
	AlecTools_createRadiusLabel ov ([r / 2, 0, 0] * f) r
)
