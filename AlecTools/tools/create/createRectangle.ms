-- The Rectangle type of Create Box (tools/create/createBox.ms): a parametric Rectangle spline.
--   Sizes X / Y and the corner radius (typed or measured with Alt+Z, at most half the shorter side, kept for the next ones). Interpolation steps
--   (kept for the session). Pivot places: the corners, edge middles and center of its box.

-- kept for the session: this file is loaded again at every run, so it is only set when missing
global AlecCreateRectangle_segs
if AlecCreateRectangle_segs == undefined do AlecCreateRectangle_segs = #(6)

struct AlecCreateRectangle_Shape
(
	name = "Rectangle",
	caddy = "create/createBoxCaddy.py",
	baseText = "click the other corner",
	sizeCount = 3,
	shared = 2,
	held = #(),
	keptSizes = #(3),
	flat = true,
	hasDiameter = false,
	signedAxes = [1, 1, 0],

	-- [x, y, corner radius]
	fn sizeNow =
	(
		local s = AlecTools_createRectSize()
		local r = AlecTools_createTyped[3]
		s.z = if r == undefined then 0.0 else amin (amax 0 r) ((amin (abs s.x) (abs s.y)) / 2)
		s
	),
	fn fromBase p = AlecTools_createRectFromBase p,
	fn sizeOk s = abs s.x >= AlecTools_tiny and abs s.y >= AlecTools_tiny,
	fn baseOk s = sizeOk s,
	fn needsHeight = false,
	fn corners s = AlecTools_createRectCorners s 0,
	fn pivotFracs = AlecTools_createRectFracs(),
	fn segs = AlecCreateRectangle_segs,
	fn measured i d = #(i, d),
	fn fieldValues s = #(abs s.x, abs s.y, s.z),

	-- hatched outline, size labels
	fn overlay ov s f =
	(
		local c0 = (corners s)[1]
		AlecTools_addRectHatch ov c0 s s.z f
		AlecTools_addRectOutline ov c0 s s.z f
		AlecTools_createLabel ov ((c0 + [s.x / 2, 0, 0]) * f) "X" (abs s.x) 1
		AlecTools_createLabel ov ((c0 + [0, s.y / 2, 0]) * f) "Y" (abs s.y) 2
		if s.z >= AlecTools_tiny do AlecTools_createLabel ov ((c0 + [s.x, s.y, 0]) * f) "Rad" s.z 3
	),

	-- the Rectangle, pivot at its center
	fn make s =
	(
		local c = corners s
		local b = Rectangle width:(abs s.x) length:(abs s.y) cornerRadius:s.z steps:AlecCreateRectangle_segs[1]
		b.pos = (c[1] + c[2]) / 2
		b
	)
)
