-- Create Cylinder: a parametric Cylinder, Sphere or Circle on the shared create tool (lib/shapes.ms: clicks, UCS, picks, pivot,
-- types, caddy keys).
--   Steps: the base circle, height (a Cylinder). T base mode (lib/shapes.ms): Center (A, the radius), 2P (A and the second click
--   are the ends of a diameter), 3P (A and 2 more points, in their plane), TTR / TTT (tangent to 2 lines and a radius, or to 3
--   lines). O: Radius or Diameter in the size box.
--   Sizes Radius (Diameter) / Height (typed negative: down); Alt+X / Y = 2 clicks, their distance is R (D), Alt+Z the height.
--   W: the height follows the diameter. Segs Height / Cap / Sides (kept for the session). The Sphere is in createSphere.ms, the
--   Circle in createCircle.ms.
--   Pivot places: on the base, the middle height and the top, the center and the 4 points of the circle on the X and Y axes;
--   the cylinder stays on the plane.

AlecTools_closeCaddy()
fileIn (AlecTools_path "tools/create/createSphere.ms")
fileIn (AlecTools_path "tools/create/createCircle.ms")

-- pivot places: the points of a circle on the base, the middle height and the top
fn AlecCreateCylinder_pivotFracs =
(
	local fracs = #()
	for z in #(0.0, 0.5, 1.0) do join fracs (AlecTools_createCircleFracs z)
	fracs
)

-- kept for the session: this file is loaded again at every run, so it is only set when missing
global AlecCreateCylinder_segs
if AlecCreateCylinder_segs == undefined do AlecCreateCylinder_segs = #(1, 1, 24)

struct AlecCreateCylinder_Shape
(
	name = "Cylinder",
	caddy = "create/createCylinderCaddy.py",
	baseText = "click the radius",
	sizeCount = 2,
	shared = 1,
	held = #(),
	keptSizes = #(),
	flat = false,
	hasDiameter = true,
	signedAxes = [0, 0, 1],

	-- [radius, height, 0]: typed where typed, else from the mouse and clicks; W: the height is the diameter
	fn sizeNow =
	(
		local c = AlecTools_createClicked
		local r = AlecTools_createRadius c.x
		[r, AlecTools_createSigned (if AlecTools_createEven then 2 * r else AlecTools_createTyped[2]) c.z, 0]
	),
	fn fromBase p = AlecTools_createRoundFromBase p,
	fn baseOk s = s.x >= AlecTools_tiny,
	fn sizeOk s = baseOk s and abs s.y >= AlecTools_tiny,
	fn needsHeight = AlecTools_createTyped[2] == undefined and not AlecTools_createEven,
	-- the axis
	fn heightAnchor s = [0, 0, 0],
	fn corners s = #([-s.x, -s.x, 0], [s.x, s.x, s.y]),
	fn pivotFracs = AlecCreateCylinder_pivotFracs(),
	fn segs = AlecCreateCylinder_segs,
	fn measured i d = #(if i == 3 then 2 else 1, d),
	fn fieldValues s = #(AlecTools_createRadiusShown s.x, abs s.y),

	-- the base circle, the top, 4 side lines, the axis in Z, size labels
	fn overlay ov s f =
	(
		local r = s.x
		local h = s.y
		local x = [1, 0, 0]
		local y = [0, 1, 0]
		local col = AlecTools_drawColor
		AlecTools_createCircleBase ov r f
		if abs h >= AlecTools_tiny do
		(
			AlecTools_addArc ov [0, 0, h] x y r f col
			for d in #(x, -x, y, -y) do append ov.lines #((d * r) * f, (d * r + [0, 0, h]) * f, col)
			append ov.lines #([0, 0, 0] * f, [0, 0, h] * f, AlecTools_axisColors[3])
			AlecTools_createLabel ov ([r, 0, h / 2] * f) "H" (abs h) 2
		)
	),

	-- the Cylinder, pivot at the middle of its base
	fn make s =
	(
		local sg = AlecCreateCylinder_segs
		Cylinder radius:s.x height:s.y heightsegs:sg[1] capsegs:sg[2] sides:sg[3]
	)
)

fn AlecCreateCylinder_shapes = #(AlecCreateCylinder_Shape(), AlecCreateSphere_Shape(), AlecCreateCircle_Shape())

-- macro entry: typeName "Sphere" for its own macro, else the type used last
fn AlecCreateCylinder_run typeName:undefined = AlecTools_createRun (AlecCreateCylinder_shapes()) typeName
