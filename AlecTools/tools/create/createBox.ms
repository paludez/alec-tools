-- Create Box: a parametric Box, Plane or Rectangle on the shared create tool (lib/shapes.ms: clicks, UCS, picks, pivot, types,
-- caddy keys).
--   Steps: origin A, opposite corner B, height (a Box). T: A is the middle of the base. Sizes X / Y / Z (typed negative: the
--   minus side); Alt+X / Y / Z = 2 clicks, their distance.
--   W cube: Y = Z = X (a square for a Plane or Rectangle). Segs (kept for the session). The Rectangle is in createRectangle.ms.
--   Pivot places: the corners, edge middles and middle of the base; on a Box also at the middle height and the top.

AlecTools_closeCaddy()
fileIn (AlecTools_path "tools/create/createRectangle.ms")

-- kept for the session: this file is loaded again at every run, so it is only set when missing
global AlecCreateBox_segs
if AlecCreateBox_segs == undefined do AlecCreateBox_segs = #(1, 1, 1)

-- the start of edge (i, j) along axis 1-3 of the unit box
fn AlecCreateBox_edgeStart axis i j = case axis of
(
	1: [0, i, j]
	2: [i, 0, j]
	default: [i, j, 0]
)

-- the 12 edges of the box from corner c0, teal; the 3 from that corner in the axis colors; flat: only the base
fn AlecCreateBox_edges ov c0 s f =
(
	local flat = abs s.z < AlecTools_tiny
	local dirs = #([1, 0, 0], [0, 1, 0], [0, 0, 1])
	for axis = 1 to (if flat then 2 else 3) do
		for i = 0 to 1 do for j = 0 to 1 where not flat or j == 0 do
		(
			local start = AlecCreateBox_edgeStart axis i j
			local col = if i == 0 and j == 0 then AlecTools_axisColors[axis] else AlecTools_drawColor
			append ov.lines #((c0 + start * s) * f, (c0 + (start + dirs[axis]) * s) * f, col)
		)
)

-- pivot places of a Box: those of its base at the bottom, the middle height and the top
fn AlecCreateBox_pivotFracs =
(
	local fracs = #()
	for z in #(0.0, 0.5, 1.0) do for f in AlecTools_createRectFracs() do append fracs [f.x, f.y, z]
	fracs
)

-- the Box type, and with asPlane the Plane type
struct AlecCreateBox_Shape
(
	name = "Box",
	caddy = "create/createBoxCaddy.py",
	baseText = "click the other corner",
	asPlane = false,
	sizeCount = 3,
	shared = 2,
	held = #(),
	keptSizes = #(),
	flat = false,
	hasDiameter = false,
	signedAxes = [1, 1, 1],

	-- a cube takes X for all three, a plane has no height
	fn sizeNow =
	(
		local s = AlecTools_createRectSize()
		if not asPlane do
			s.z = AlecTools_createSigned (if AlecTools_createEven then abs s.x else AlecTools_createTyped[3]) AlecTools_createClicked.z
		s
	),
	fn fromBase p = AlecTools_createRectFromBase p,
	fn baseOk s = abs s.x >= AlecTools_tiny and abs s.y >= AlecTools_tiny,
	fn sizeOk s = baseOk s and (asPlane or abs s.z >= AlecTools_tiny),
	fn needsHeight = not asPlane and AlecTools_createTyped[3] == undefined and not AlecTools_createEven,
	fn corners s = AlecTools_createRectCorners s s.z,
	-- the corner across the base from the first one
	fn heightAnchor s =
	(
		local c = (corners s)[2]
		[c.x, c.y, 0]
	),
	fn pivotFracs = if asPlane then AlecTools_createRectFracs() else AlecCreateBox_pivotFracs(),
	fn segs = AlecCreateBox_segs,
	fn measured i d = #(i, d),
	fn fieldValues s = #(abs s.x, abs s.y, abs s.z),

	-- box, hatched base, size labels
	fn overlay ov s f =
	(
		local c0 = (corners s)[1]
		AlecTools_addRectHatch ov c0 s 0 f
		AlecCreateBox_edges ov c0 s f
		local names = #("X", "Y", "Z")
		local spots = #([s.x / 2, 0, 0], [0, s.y / 2, 0], [0, 0, s.z / 2])
		for i = 1 to 3 where i < 3 or abs s.z >= AlecTools_tiny do AlecTools_createLabel ov ((c0 + spots[i]) * f) names[i] (abs s[i]) i
	),

	-- the Box, or the Plane, pivot at the middle of its base
	fn make s =
	(
		local sg = AlecCreateBox_segs
		local b = if asPlane then Plane width:(abs s.x) length:(abs s.y) widthsegs:sg[1] lengthsegs:sg[2]
			else Box width:(abs s.x) length:(abs s.y) height:s.z widthsegs:sg[1] lengthsegs:sg[2] heightsegs:sg[3]
		b.pos = (corners s)[1] + [s.x / 2, s.y / 2, 0]
		b
	)
)

fn AlecCreateBox_shapes =
	#(AlecCreateBox_Shape(), AlecCreateBox_Shape name:"Plane" asPlane:true flat:true sizeCount:2 signedAxes:[1, 1, 0], AlecCreateRectangle_Shape())

-- macro entry: typeName "Rectangle" for its own macro, else the type used last
fn AlecCreateBox_run typeName:undefined = AlecTools_createRun (AlecCreateBox_shapes()) typeName
