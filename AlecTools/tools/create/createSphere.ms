-- The Sphere type of Create Cylinder (tools/create/createCylinder.ms): a parametric Sphere; no height.
--   Size Radius (Diameter). H: a hemisphere. U: a quad sphere (a cube pushed round, Editable Poly). Segs and U kept for the session.
--   The pivot is always on A, the sphere around it. Its places are the middles of the sides of the cube the sphere fits
--   in, and its center: B bottom (on the plane), C center. The hatched circle is on the plane, under the center: the sphere's section
--   when the plane cuts it, else the circle it stands on (or hangs from).

-- kept for the session: this file is loaded again at every run, so it is only set when missing
global AlecCreateSphere_segs
if AlecCreateSphere_segs == undefined do AlecCreateSphere_segs = #(32)
global AlecCreateSphere_quad            -- U: a quad sphere, kept for the session
if AlecCreateSphere_quad == undefined do AlecCreateSphere_quad = false

fn AlecCreateSphere_toggleQuad =
(
	AlecCreateSphere_quad = not AlecCreateSphere_quad
	AlecTools_createToggled()
)

-- a point p of the cube [-1, 1] on the unit sphere, spread so that the faces come out of near equal size
fn AlecCreateSphere_cubeToSphere p =
(
	local x2 = p.x * p.x
	local y2 = p.y * p.y
	local z2 = p.z * p.z
	[p.x * sqrt (1 - y2 / 2 - z2 / 2 + y2 * z2 / 3), p.y * sqrt (1 - z2 / 2 - x2 / 2 + z2 * x2 / 3), p.z * sqrt (1 - x2 / 2 - y2 / 2 + x2 * y2 / 3)]
)

-- a quad sphere of radius r, n segments around, pivot at its center; half: the top half, open (n made even for its equator)
fn AlecCreateSphere_quadSphere r n half =
(
	local k = amax 1 (n / 4)
	if half and mod k 2 == 1 do k += 1
	local b = convertToPoly (Box length:2.0 width:2.0 height:2.0 lengthsegs:k widthsegs:k heightsegs:k)
	local pts = for i = 1 to polyop.getNumVerts b collect (AlecCreateSphere_cubeToSphere ((polyop.getVert b i) - [0, 0, 1])) * r
	polyop.setVert b #{1..pts.count} pts
	if half do polyop.deleteFaces b (for f = 1 to polyop.getNumFaces b where (polyop.getFaceCenter b f).z < 0 collect f)
	polyop.setFaceSmoothGroup b #{1..(polyop.getNumFaces b)} 1
	polyop.setFaceMatID b #{1..(polyop.getNumFaces b)} 1
	b.name = uniqueName "QuadSphere"
	b
)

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
	caddy = "create/createCylinderCaddy.py",
	baseText = "click the radius",
	sizeCount = 1,
	shared = 1,
	held = #(),
	keptSizes = #(),
	flat = false,
	hasDiameter = true,
	signedAxes = [0, 0, 0],

	-- [radius, 0, 0]
	fn sizeNow = [AlecTools_createRadius AlecTools_createClicked.x, 0, 0],
	fn fromBase p = AlecTools_createRoundFromBase p,
	fn baseOk s = s.x >= AlecTools_tiny,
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
	fn measured i d = #(1, d),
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
		local col = AlecTools_drawColor
		local top = if AlecTools_createHalf then 180 else 360
		AlecTools_addDiscHatch ov [c.x, c.y, 0] rs f
		AlecTools_addArc ov [c.x, c.y, 0] x y rs f AlecTools_hatchColor
		AlecTools_addArc ov c x y r f col
		AlecTools_addArc ov c x z r f col a1:top
		AlecTools_addArc ov c y z r f col a1:top
		append ov.lines #(c * f, (c + x * r) * f, AlecTools_axisColors[1])
		AlecTools_createRadiusLabel ov ((c + x * (r / 2)) * f) r
	),

	-- the Sphere (U: a quad sphere), pivot at its center
	fn make s =
	(
		local r = s.x
		local b = if AlecCreateSphere_quad then AlecCreateSphere_quadSphere r AlecCreateSphere_segs[1] AlecTools_createHalf \
			else Sphere radius:r segs:AlecCreateSphere_segs[1] hemisphere:(if AlecTools_createHalf then 0.5 else 0.0)
		b.pos = AlecCreateSphere_center (corners s)[1] r
		b
	)
)
