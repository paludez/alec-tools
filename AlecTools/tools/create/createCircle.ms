-- The Circle type of Create Cylinder (tools/create/createCylinder.ms): a parametric Circle spline.
--   Size Radius (Diameter). Interpolation steps (kept for the session). Pivot places: the center and the 4 points on the X and Y axes.

-- kept for the session: this file is loaded again at every run, so it is only set when missing
global AlecCreateCircle_segs
if AlecCreateCircle_segs == undefined do AlecCreateCircle_segs = #(6)

struct AlecCreateCircle_Shape
(
	name = "Circle",
	caddy = "create/createCylinderCaddy.py",
	baseText = "click the radius",
	sizeCount = 1,
	shared = 1,
	held = #(),
	keptSizes = #(),
	flat = true,
	hasDiameter = true,
	signedAxes = [0, 0, 0],

	-- [radius, 0, 0]
	fn sizeNow = [AlecTools_createRadius AlecTools_createClicked.x, 0, 0],
	fn fromBase p = AlecTools_createRoundFromBase p,
	fn sizeOk s = s.x >= AlecTools_tiny,
	fn baseOk s = sizeOk s,
	fn needsHeight = false,
	fn corners s = #([-s.x, -s.x, 0], [s.x, s.x, 0]),
	fn pivotFracs = AlecTools_createCircleFracs 0,
	fn segs = AlecCreateCircle_segs,
	fn measured i d = #(1, d),
	fn fieldValues s = #(AlecTools_createRadiusShown s.x),

	fn overlay ov s f = AlecTools_createCircleBase ov s.x f,

	-- the Circle, pivot at its center
	fn make s = Circle radius:s.x steps:AlecCreateCircle_segs[1]
)
