-- Type Transform at sub-object level: Editable Poly, Edit Poly, Editable Mesh, Editable Spline, and the Gizmo / Center of a modifier.
-- The caddy is not opened: the begin / preview / accept / end functions of tools/transform/typeTransform.ms are called as the caddy calls them.
-- Every result is read after an accept: the pending operation of the Edit Poly modifier is not in a snapshot before it.

fileIn (AlecTools_path "tools/transform/typeTransform.ms")

global TT_failed = #()

global TT_check = fn f label ok =
(
	if ok then format "PASS %\n" label
	else (format "FAIL %\n" label; append TT_failed label)
)

global TT_near = fn f a b = (distance a b) < 0.01

-- the world position of one id, read the way the test knows, not the way the tool does
global TT_pos = fn f obj cls id =
(
	case cls of
	(
		#poly: polyop.getVert obj id node:obj
		#editPoly: (local m = snapshotAsMesh obj; local p = getVert m id; delete m; p)
		#mesh: (getVert obj id) * obj.transform
		#spline: (getKnotPoint obj 1 id) * obj.transform
	)
)

global TT_count = fn f obj cls =
(
	case cls of
	(
		#spline: numKnots obj 1
		#mesh: obj.numverts
		#poly: polyop.getNumVerts obj
		default: (local m = snapshotAsMesh obj; local n = m.numverts; delete m; n)
	)
)

-- the world positions of all the points of the object
global TT_points = fn f obj cls = for i = 1 to (TT_count obj cls) collect (TT_pos obj cls i)

global TT_size = fn f pts = (local b = AlecTools_pointsBounds pts; b[2] - b[1])

global TT_center = fn f pts = AlecTools_boundsCenter (AlecTools_pointsBounds pts)

global TT_sameAll = fn f a b =
(
	local ok = a.count == b.count
	if ok do for i = 1 to a.count where not (TT_near a[i] b[i]) do ok = false
	ok
)

global TT_makeBox = fn f x =
(
	local n = Box length:20 width:20 height:20 pos:[100, 50, 0] lengthsegs:1 widthsegs:1 heightsegs:1
	rotate n (eulerAngles 20 0 30)
	select n
	max modify mode
	n
)

global TT_cleanup = fn f x = (subObjectLevel = 0; delete objects)

-- the objects with their sub-object selection made; each returns #(node, class)
global TT_makePoly = fn f x =
(
	local n = TT_makeBox 0
	convertToPoly n
	subObjectLevel = 4
	polyop.setFaceSelection n #{1}
	#(n, #poly)
)

global TT_makeEditPoly = fn f x =
(
	local n = TT_makeBox 0
	local ep = Edit_Poly()
	addModifier n ep
	modPanel.setCurrentObject ep
	subObjectLevel = 4
	local bits = #{1}
	ep.Select #Face bits
	#(n, #editPoly)
)

global TT_makeMesh = fn f x =
(
	local n = TT_makeBox 0
	convertToMesh n
	subObjectLevel = 4
	setFaceSelection n #{1, 2}
	#(n, #mesh)
)

global TT_makeSpline = fn f x =
(
	local n = Circle radius:20 pos:[100, 50, 0]
	rotate n (eulerAngles 20 0 30)
	convertToSplineShape n
	select n
	max modify mode
	subObjectLevel = 1
	setKnotSelection n 1 #(1, 2)
	#(n, #spline)
)

-- a box with segments, a soft selection on its first vertex
global TT_softBox = fn f x =
(
	local n = Box length:20 width:20 height:20 pos:[100, 50, 0] lengthsegs:2 widthsegs:2 heightsegs:2
	rotate n (eulerAngles 20 0 30)
	select n
	max modify mode
	n
)

global TT_makeSoftPoly = fn f x =
(
	local n = TT_softBox 0
	convertToPoly n
	subObjectLevel = 1
	polyop.setVertSelection n #{1}
	n.useSoftSel = true
	n.falloff = 30
	#(n, #poly)
)

global TT_makeSoftEditPoly = fn f x =
(
	local n = TT_softBox 0
	local ep = Edit_Poly()
	addModifier n ep
	modPanel.setCurrentObject ep
	subObjectLevel = 1
	local bits = #{1}
	ep.Select #Vertex bits
	ep.useSoftSel = true
	ep.falloff = 30
	#(n, #editPoly)
)

-- begins a mode on the current selection: what the tool says, undefined when it is ready
global TT_begin = fn f mode =
(
	AlecTypeTransform_mode = mode
	AlecTypeTransform_accepted = false
	if AlecTypeTransform_atSubObject() then AlecTypeTransform_beginSub() else "not at a sub-object level"
)

-- one accepted change on a fresh object: #(what begin said, points before, points after, the node's rotation); the scene is cleaned after
global TT_run = fn f make mode v system =
(
	local made = make 0
	local obj = made[1]
	setRefCoordSys system
	setCoordCenter #selection
	local problem = TT_begin mode
	local before = TT_points obj made[2]
	AlecTypeTransform_accept v
	AlecTypeTransform_end()
	local after = TT_points obj made[2]
	local rot = obj.transform.rotation as matrix3
	setRefCoordSys #world
	TT_cleanup 0
	#(problem, before, after, matrix3 rot.row1 rot.row2 rot.row3 [0, 0, 0])
)

-- the indices of the points that moved
global TT_moved = fn f r = for i = 1 to r[2].count where not (TT_near r[2][i] r[3][i]) collect i

global TT_vertChecks = fn f label make =
(
	local r = TT_run make #move [10, 0, 0] #world
	local moved = TT_moved r
	TT_check (label + " begins") (r[1] == undefined)
	TT_check (label + " World move moves the selection only") (moved.count > 0 and moved.count < r[2].count)
	TT_check (label + " World move by 10") (TT_near (r[3][moved[1]] - r[2][moved[1]]) [10, 0, 0])

	r = TT_run make #move [10, 0, 0] #local
	TT_check (label + " Local move") (TT_near (r[3][moved[1]] - r[2][moved[1]]) ([10, 0, 0] * r[4]))

	r = TT_run make #rotate [0, 0, 90] #world
	local part = TT_moved r
	local before = for i in part collect r[2][i]
	local after = for i in part collect r[3][i]
	TT_check (label + " rotate moves points") (part.count > 0)
	TT_check (label + " rotate keeps the center") (TT_near (TT_center before) (TT_center after))

	r = TT_run make #scale [200, 200, 200] #world
	part = TT_moved r
	before = for i in part collect r[2][i]
	after = for i in part collect r[3][i]
	TT_check (label + " scale doubles the size") (TT_near (TT_size after) ((TT_size before) * 2))
	TT_check (label + " scale keeps the center") (TT_near (TT_center before) (TT_center after))

	-- along the local X only: in the object's frame the size doubles in X and stays in Y and Z
	r = TT_run make #scale [200, 100, 100] #local
	part = TT_moved r
	before = for i in part collect (r[2][i] * (inverse r[4]))
	after = for i in part collect (r[3][i] * (inverse r[4]))
	local sb = TT_size before
	local sa = TT_size after
	TT_check (label + " Local scale doubles X") (abs (sa.x - sb.x * 2) < 0.01)
	TT_check (label + " Local scale keeps Y and Z") (abs (sa.y - sb.y) < 0.01 and abs (sa.z - sb.z) < 0.01)

	-- a cancel puts everything back
	local made = make 0
	TT_begin #move
	local start = TT_points made[1] made[2]
	AlecTypeTransform_preview [10, 0, 0]
	AlecTypeTransform_preview [0, 20, 0]
	AlecTypeTransform_end()
	TT_check (label + " Cancel puts it back") (TT_sameAll (TT_points made[1] made[2]) start)
	TT_cleanup 0
)

-- a soft selection on one vertex: Max's weights decide how far the others follow (weights: Max's own, or undefined when not readable)
global TT_softChecks = fn f label make weights =
(
	local r = TT_run make #move [0, 0, 10] #world
	local moved = TT_moved r
	TT_check (label + " soft selection moves more than the selection") (moved.count > 1)
	local full = for i in moved where (distance r[2][i] r[3][i]) > 9.99 collect i
	TT_check (label + " the selected vertex moves all of it") (full.count == 1)
	local partial = for i in moved where (distance r[2][i] r[3][i]) < 9.99 collect i
	TT_check (label + " the others move less") (partial.count > 0)
	if weights != undefined do
	(
		local ok = true
		for i in partial where abs ((distance r[2][i] r[3][i]) - 10 * weights[i]) > 0.01 do ok = false
		TT_check (label + " each moves by Max's weight") ok
	)
)

-- the Gizmo or Center of a modifier: the world transform of its controller
global TT_gizmoWorld = fn f obj ctrl = (if classOf ctrl.value == Point3 then transMatrix ctrl.value else ctrl.value) * obj.transform

global TT_gizmoChecks = fn f label obj ctrl =
(
	setRefCoordSys #world
	setCoordCenter #selection
	local start = TT_gizmoWorld obj ctrl
	TT_check (label + " begins") ((TT_begin #move) == undefined)
	AlecTypeTransform_preview [10, 0, 0]
	TT_check (label + " World move") (TT_near ((TT_gizmoWorld obj ctrl).row4 - start.row4) [10, 0, 0])
	AlecTypeTransform_end()
	TT_check (label + " Cancel puts it back") (TT_near (TT_gizmoWorld obj ctrl).row4 start.row4)
	if classOf ctrl.value == Point3 then TT_check (label + " does not rotate") ((TT_begin #rotate) != undefined)
	else
	(
		TT_begin #rotate
		AlecTypeTransform_preview [0, 0, 90]
		local now = TT_gizmoWorld obj ctrl
		TT_check (label + " rotates about its own origin") (TT_near now.row4 start.row4 and not (TT_near now.row1 start.row1))
		AlecTypeTransform_end()
	)
)

TT_vertChecks "Editable Poly face" TT_makePoly
TT_vertChecks "Edit Poly face" TT_makeEditPoly
TT_vertChecks "Editable Mesh" TT_makeMesh
TT_vertChecks "Editable Spline" TT_makeSpline

-- the weights Max holds for the Editable Poly, read from an object of the same make
TT_n = (TT_makeSoftPoly 0)[1]
global TT_weights = for v = 1 to (polyop.getNumVerts TT_n) collect (polyop.getVDataValue TT_n 1 v)
TT_cleanup 0
TT_softChecks "Editable Poly soft" TT_makeSoftPoly TT_weights
TT_softChecks "Edit Poly soft" TT_makeSoftEditPoly undefined

-- the Gizmo of UVW Map and the Center of Bend
TT_n = TT_makeBox 0
global TT_uv = Uvwmap()
addModifier TT_n TT_uv
modPanel.setCurrentObject TT_uv
subObjectLevel = 1
TT_gizmoChecks "UVW Map gizmo" TT_n (AlecTypeTransform_subCtrl TT_uv "Gizmo")
TT_cleanup 0

TT_n = TT_makeBox 0
global TT_bend = Bend()
addModifier TT_n TT_bend
modPanel.setCurrentObject TT_bend
subObjectLevel = 2
TT_gizmoChecks "Bend center" TT_n (AlecTypeTransform_subCtrl TT_bend "Center")
TT_cleanup 0

-- whole objects still work (the three modes), and a cancel puts them back
TT_n = TT_makeBox 0
for mode in #(#move, #rotate, #scale) do
(
	subObjectLevel = 0
	AlecTypeTransform_mode = mode
	AlecTypeTransform_accepted = false
	AlecTypeTransform_beginObjects()
	local_before = TT_n.transform
	AlecTypeTransform_preview [50, 50, 50]
	TT_check ("objects " + (mode as string) + " preview changes the object") (TT_n.transform != local_before)
	AlecTypeTransform_end()
	TT_check ("objects " + (mode as string) + " cancel puts it back") (TT_near TT_n.transform.row4 local_before.row4 and TT_near TT_n.transform.row1 local_before.row1 and TT_near TT_n.transform.row2 local_before.row2 and TT_near TT_n.transform.row3 local_before.row3)
)
TT_cleanup 0

-- what cannot be moved says so and does not start
TT_n = TT_makeBox 0
addModifier TT_n (Edit_Mesh())
modPanel.setCurrentObject TT_n.modifiers[1]
subObjectLevel = 1
TT_check "Edit Mesh is refused" ((TT_begin #move) != undefined)
TT_cleanup 0

TT_n = TT_makeBox 0
convertToPoly TT_n
subObjectLevel = 4
polyop.setFaceSelection TT_n #{}
TT_check "empty selection is refused" ((TT_begin #move) != undefined)
TT_cleanup 0

setRefCoordSys #local
format "failures: %\n" TT_failed.count
for label in TT_failed do format "FAIL %\n" label
