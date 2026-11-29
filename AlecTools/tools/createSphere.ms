-- The Sphere type of Create Cylinder (tools/createCylinder.ms): a parametric Sphere; no height.
--   Size Radius (Diameter). H: a hemisphere. Segs (kept for the session).
--   The pivot is the anchor: it sits on A and the sphere around it. Its places are the middles of the sides of the cube the sphere fits
--   in, and its center: B bottom (on the plane), C center. The hatched circle is on the plane, under the center: the sphere's section
--   when the plane cuts it, else the circle it stands on (or hangs from).

-- kept for the session: this file is loaded again at every run, so it is only set when missing
global AlecCreateSphere_segs
if AlecCreateSphere_segs == undefined do AlecCreateSphere_segs = #(32)

-- the size of the box around the sphere (a hemisphere: half of it)
fn AlecCreateSphere_boxSize r = [2 * r, 2 * r, (if AlecTools_createHalf then r else 2 * r)]

-- the center (a hemisphere: of its flat side) for corner c0 of its box
fn AlecCreateSphere_center c0 r = c0 + [r, r, (if AlecTools_createHalf then 0 else r)]

-- the radius of the hatched circle for center c: the section of the plane z = 0, r where the sphere only touches it
fn AlecCreateSphere_sectionRadius c r = if abs c.z < r then sqrt (r * r - c.z * c.z) else r

-- pivot places: the middles of the 6 sides of its box and its center
fn AlecCreateSphere_pivotFracs = #([0.5, 0.5, 0], [0.5, 0.5, 1], [0, 0.5, 0.5], [1, 0.5, 0.5], [0.5, 0, 0.5], [0.5, 1, 0.5], [0.5, 0.5, 0.5])

struct AlecCreateSphere_Shape
(
	name = "Sphere",
	caddy = "createCylinderCaddy.py",
	baseText = "click the radius",
	sizeCount = 1,
	shared = 1,
	held = #(),
	keptSizes = #(),
	flat = false,
	hasDiameter = true,

	-- [radius, 0, 0]
	fn sizeNow = [AlecTools_createRadius AlecTools_createClicked.x, 0, 0],
	fn fromBase p = AlecTools_createRoundFromBase p,
	fn baseOk s = s.x >= AlecTools_createTiny,
	fn sizeOk s = baseOk s,
	fn needsHeight = false,
	fn heightAnchor s = [0, 0, 0],
	-- placed so that the pivot is on A
	fn corners s =
	(
		local d = AlecCreateSphere_boxSize s.x
		local c0 = -(AlecTools_createPivot * d)
		#(c0, c0 + d)
	),
	fn pivotFracs = AlecCreateSphere_pivotFracs(),
	fn segs = AlecCreateSphere_segs,
	fn measured i d = AlecTools_createRadiusMeasured d,
	fn fieldValues s = #(AlecTools_createRadiusShown s.x),

	-- the hatched circle on the plane, the equator and two meridians (halves on a hemisphere), the radius in X, its label
	fn overlay ov s f =
	(
		local r = s.x
		local c = AlecCreateSphere_center (corners s)[1] r
		local rs = AlecCreateSphere_sectionRadius c r
		local x = [1, 0, 0]
		local y = [0, 1, 0]
		local z = [0, 0, 1]
		local col = AlecTools_createColor
		local top = if AlecTools_createHalf then 180 else 360
		AlecTools_createDiscHatch ov [c.x, c.y, 0] rs f
		AlecTools_createArc ov [c.x, c.y, 0] x y rs f AlecTools_createHatchColor
		AlecTools_createArc ov c x y r f col
		AlecTools_createArc ov c x z r f col a1:top
		AlecTools_createArc ov c y z r f col a1:top
		append ov.lines #(c * f, (c + x * r) * f, AlecTools_createAxisColors[1])
		AlecTools_createRadiusLabel ov ((c + x * (r / 2)) * f) r
	),

	-- the Sphere, pivot at its center
	fn make s =
	(
		local r = s.x
		local b = Sphere radius:r segs:AlecCreateSphere_segs[1] hemisphere:(if AlecTools_createHalf then 0.5 else 0.0)
		b.pos = AlecCreateSphere_center (corners s)[1] r
		b
	)
)
