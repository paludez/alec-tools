-- The bases the types of a create tool share (lib/shapes.ms).
--   Rectangular (Box, Plane, Rectangle): sizes, the box from a corner or from the middle (T), pivot places. c0 is the corner the
--   sides s.x and s.y start from (signed). The hatch and outline are AlecTools_addRectHatch / AlecTools_addRectOutline (lib/overlay.ms).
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

-- from a middle the mouse gives half sides: a picked origin per axis (fraction 0 or 0.5), else both with T
fn AlecTools_createRectFromBase p =
	if AlecTools_createByPivot then p * (2 * AlecTools_createPivot + [1, 1, 1])
	else if AlecTools_createOptions.centered then 2 * p else p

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

-- [radius, 0, 0] clicked from a point of the base plane; from an origin picked off the axis the distance is the diameter
fn AlecTools_createRoundFromBase p =
(
	local f = AlecTools_createPivot
	local onSide = AlecTools_createByPivot and (f.x != 0.5 or f.y != 0.5)
	[(length p) / (if onSide then 2.0 else 1.0), 0, 0]
)

-- pivot fractions on a circle at height fraction z: the center and the 4 points on the X and Y axes
fn AlecTools_createCircleFracs z = #([0.5, 0.5, z], [1, 0.5, z], [0, 0.5, z], [0.5, 1, z], [0.5, 0, z])

-- the base circle of radius r at the origin: hatch, circle, the radius in X and its label
fn AlecTools_createCircleBase ov r f =
(
	AlecTools_addDiscHatch ov [0, 0, 0] r f
	AlecTools_addArc ov [0, 0, 0] [1, 0, 0] [0, 1, 0] r f AlecTools_drawColor
	append ov.lines #([0, 0, 0] * f, [r, 0, 0] * f, AlecTools_axisColors[1])
	AlecTools_createRadiusLabel ov ([r / 2, 0, 0] * f) r
)
