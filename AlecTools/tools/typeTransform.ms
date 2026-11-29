-- Type Transform (the Move, Rotate and Scale macros): a transform typed on a small panel at the mouse (tools/typeTransformCaddy.py), one field
-- per axis, all applied together:
-- a distance in scene units (move), an angle in degrees (rotate, X then Y then Z), a percent (scale, 100 = unchanged), e.g. "-100",
-- "15+28". Scale also has an XYZ field for the axes left empty. Scale always opens on XYZ, move and rotate on X.
-- The selection changes live while typing (undo off), Enter or a left click in a viewport accepts as one undo step (the click selects
-- nothing), a right click, Esc or the shortcut again puts it back.
-- The axes follow Max's reference coordinate system (View, Screen, World, Parent, Local, Gimbal; Grid and Working Pivot use the world);
-- rotate and scale follow Max's Use Center. Objects with a selected ancestor follow it; USD prims are left out.
-- What moves is the object selection, or at a sub-object level (#verts) the selected vertices of Editable Poly, Edit Poly, Editable Mesh and
-- Editable Spline (a knot with its two handles), or (#gizmo) the Gizmo or Center of a modifier (UVW Map, Bend, Taper...). Local and Parent
-- are the object's own frames there; Use Center is the center of the selected points (Selection), the world origin (Transform Coordinate
-- Center) or the object's pivot (Pivot Point). Soft selection works on Editable Poly (the weights Max gives) and Edit Poly (its own
-- transform), not on Editable Mesh and splines. Edit Mesh, Edit Spline and Unwrap UVW are not supported.
-- The preview runs with animate off and undo off, so a cancel leaves no keys; the accepted change is made with the user's Auto Key state, like Max's own Move.
-- No viewport tool runs: a MAXScript tool gets no keys. The caddy sees the clicks itself (AlecTools_caddy.ViewportClicks).

AlecTools_closeCaddy()

global AlecTypeTransform_mode = #move
global AlecTypeTransform_kind = #objects -- #objects, #verts (points set by this tool), #pending (the Edit Poly modifier moves them) or #gizmo
global AlecTypeTransform_accepted = false
-- #objects
global AlecTypeTransform_nodes = #()
global AlecTypeTransform_start = #()
global AlecTypeTransform_center = undefined
-- #verts and #gizmo: the node, the class of its vertices (#poly, #editPoly, #mesh or #spline), what moves in them and where it started
global AlecTypeTransform_node = undefined
global AlecTypeTransform_cur = undefined
global AlecTypeTransform_cls = undefined
global AlecTypeTransform_ids = #()
global AlecTypeTransform_pts = #()
global AlecTypeTransform_weights = #() -- one per point: 1, or the soft selection weight Max gives it (Editable Poly)
global AlecTypeTransform_committing = false
-- #gizmo: the controller of the gizmo (a transform) or of the center (a position) and its transform in world space at the start
global AlecTypeTransform_ctrl = undefined
global AlecTypeTransform_startTM = undefined

-- the axes of the reference coordinate system for a thing with the world transform tm (parentTm: its parent's, or undefined), as the rows of a rotation matrix
fn AlecTypeTransform_screenFrame =
(
	local v = inverse (getViewTM())
	matrix3 v.row1 v.row2 v.row3 [0, 0, 0]
)

fn AlecTypeTransform_rotationOf tm =
(
	local r = tm.rotation as matrix3
	matrix3 r.row1 r.row2 r.row3 [0, 0, 0]
)

fn AlecTypeTransform_axes tm parentTm =
(
	case (getRefCoordSys()) of
	(
		#local: AlecTypeTransform_rotationOf tm
		#gimbal: AlecTypeTransform_rotationOf tm
		#parent: if parentTm != undefined then AlecTypeTransform_rotationOf parentTm else matrix3 1
		#screen: AlecTypeTransform_screenFrame()
		#view: if viewport.IsPerspView() then matrix3 1 else AlecTypeTransform_screenFrame()
		default: matrix3 1
	)
)

fn AlecTypeTransform_parentTM obj = if obj.parent != undefined then obj.parent.transform

-- a rotation about, or a scale along, the axes of the frame f, as a world matrix; v: degrees or percents per axis
-- w: how much of it a point takes (a soft selection weight), 1 for all of it
fn AlecTypeTransform_matrix f v w =
(
	local m = if AlecTypeTransform_mode == #rotate then (local k = v * w; rotateXMatrix k.x * rotateYMatrix k.y * rotateZMatrix k.z)
		else scaleMatrix (([100, 100, 100] + (v - [100, 100, 100]) * w) / 100.0)
	inverse f * m * f
)

-- the sub-object selection

-- the class of the vertices of the current object of the modify panel, undefined when there is none to move
fn AlecTypeTransform_vertClass cur =
(
	if classOf cur == Editable_Poly then #poly
	else if classOf cur == Edit_Poly then #editPoly
	else if classOf cur == Editable_Mesh then #mesh
	else if classOf cur == SplineShape or classOf cur == Line then #spline
)

-- the controller of the sub-anim called name of a modifier (its Gizmo, its Center), undefined while Max has made none
fn AlecTypeTransform_subCtrl cur name =
(
	local found = undefined
	for i = 1 to cur.numSubs where cur[i].name == name do found = cur[i].controller
	if classOf found == UndefinedClass then undefined else found
)

-- the knots of the selection of a spline, as #(spline, knot, has handles): level 1 knots, 2 segments (by their two knots), 3 splines
fn AlecTypeTransform_splineIds obj level =
(
	local ids = #()
	local selectedSplines = getSplineSelection obj
	for s = 1 to numSplines obj do
	(
		local knots = #{}
		local count = numKnots obj s
		if level == 1 then knots = (getKnotSelection obj s) as bitArray
		else if level == 2 then
		(
			for j in (getSegSelection obj s) do (knots[j] = true; knots[if j == count then 1 else j + 1] = true)
		)
		else if findItem selectedSplines s != 0 do knots = #{1..count}
		for k in knots do
		(
			local t = getKnotType obj s k
			append ids #(s, k, t == #bezier or t == #bezierCorner)
		)
	)
	ids
)

-- the world positions of the ids: a vertex each, or a knot and, with handles, its in and out handles
fn AlecTypeTransform_readPoints =
(
	local obj = AlecTypeTransform_node
	local ids = AlecTypeTransform_ids
	local pts = #()
	local tm = obj.transform
	case AlecTypeTransform_cls of
	(
		#poly: for v in ids do append pts (polyop.getVert obj v node:obj)
		#editPoly:
		(
			-- the Edit Poly modifier reads and sets along Max's reference coordinate system: World for that time
			local system = getRefCoordSys()
			setRefCoordSys #world
			for v in ids do append pts (AlecTypeTransform_cur.GetVertex v node:obj)
			setRefCoordSys system
		)
		#mesh: for v in ids do append pts ((getVert obj v) * tm)
		#spline:
		(
			for id in ids do
			(
				append pts ((getKnotPoint obj id[1] id[2]) * tm)
				if id[3] do (append pts ((getInVec obj id[1] id[2]) * tm); append pts ((getOutVec obj id[1] id[2]) * tm))
			)
		)
	)
	pts
)

fn AlecTypeTransform_writePoints pts =
(
	local obj = AlecTypeTransform_node
	local ids = AlecTypeTransform_ids
	local back = inverse obj.transform
	case AlecTypeTransform_cls of
	(
		#poly: for i = 1 to ids.count do polyop.setVert obj ids[i] pts[i] node:obj
		#mesh:
		(
			for i = 1 to ids.count do setVert obj ids[i] (pts[i] * back)
			update obj
		)
		#spline:
		(
			local j = 1
			for id in ids do
			(
				setKnotPoint obj id[1] id[2] (pts[j] * back)
				j += 1
				if id[3] do
				(
					setInVec obj id[1] id[2] (pts[j] * back)
					setOutVec obj id[1] id[2] (pts[j + 1] * back)
					j += 2
				)
			)
			updateShape obj
		)
	)
)

-- the gizmo (or center) put at the world transform tm
fn AlecTypeTransform_setGizmo tm =
(
	local inNode = tm * inverse AlecTypeTransform_node.transform
	AlecTypeTransform_ctrl.value = if classOf AlecTypeTransform_ctrl.value == Point3 then inNode.row4 else inNode
)

-- the start put back without keys: under Auto Key the preview and the restore must not leave any behind
fn AlecTypeTransform_restore =
(
	undo off
	(
		with animate off
		(
			case AlecTypeTransform_kind of
			(
				#verts: AlecTypeTransform_writePoints AlecTypeTransform_pts
				#pending: AlecTypeTransform_cur.Cancel()
				#gizmo: AlecTypeTransform_setGizmo AlecTypeTransform_startTM
				default: for i = 1 to AlecTypeTransform_nodes.count where isValidNode AlecTypeTransform_nodes[i] do AlecTypeTransform_nodes[i].transform = AlecTypeTransform_start[i]
			)
		)
	)
)

-- v on the nodes as they are, with the animate state the caller has: under Auto Key the move keys what Max's own Move keys
fn AlecTypeTransform_applyObjects v =
(
	for i = 1 to AlecTypeTransform_nodes.count where isValidNode AlecTypeTransform_nodes[i] do
	(
		local n = AlecTypeTransform_nodes[i]
		local f = AlecTypeTransform_axes n.transform (AlecTypeTransform_parentTM n)
		if AlecTypeTransform_mode == #move then in coordsys world move n (v * f)
		else AlecTools_transformAbout n (AlecTypeTransform_matrix f v 1.0) (if AlecTypeTransform_center == undefined then n.pos else AlecTypeTransform_center)
	)
)

fn AlecTypeTransform_applyVerts v =
(
	local obj = AlecTypeTransform_node
	local f = AlecTypeTransform_axes obj.transform (AlecTypeTransform_parentTM obj)
	local c = AlecTypeTransform_center
	local out = #()
	for i = 1 to AlecTypeTransform_pts.count do
	(
		local p = AlecTypeTransform_pts[i]
		local w = AlecTypeTransform_weights[i]
		append out (if AlecTypeTransform_mode == #move then p + v * f * w else (p - c) * (AlecTypeTransform_matrix f v w) + c)
	)
	AlecTypeTransform_writePoints out
)

-- the Edit Poly modifier's own pending transform (Max applies its soft selection); the axes and center are the tool's, the same as for
-- the other points: a move in world space, a rotation about the center, a scale along the frame about the center
fn AlecTypeTransform_applyPending v =
(
	local ep = AlecTypeTransform_cur
	local f = AlecTypeTransform_axes AlecTypeTransform_node.transform (AlecTypeTransform_parentTM AlecTypeTransform_node)
	local c = AlecTypeTransform_center
	local system = getRefCoordSys()
	setRefCoordSys #world
	ep.Cancel()
	ep.SetOperation #Transform
	case AlecTypeTransform_mode of
	(
		#move: ep.MoveSelection (v * f)
		#rotate: ep.RotateSelection ((AlecTypeTransform_matrix f v 1.0).rotation) axis:(transMatrix c)
		default: ep.ScaleSelection (v / 100.0) axis:(matrix3 f.row1 f.row2 f.row3 c)
	)
	if AlecTypeTransform_committing do ep.Commit()
	setRefCoordSys system
)

fn AlecTypeTransform_applyGizmo v =
(
	local w = AlecTypeTransform_startTM
	local f = AlecTypeTransform_axes w AlecTypeTransform_node.transform
	local c = AlecTypeTransform_center
	local out = copy w
	if AlecTypeTransform_mode == #move then out.row4 = w.row4 + v * f
	else out = w * transMatrix (-c) * (AlecTypeTransform_matrix f v 1.0) * transMatrix c
	AlecTypeTransform_setGizmo out
)

-- v on what is selected as it is, with the animate state the caller has
fn AlecTypeTransform_applyFromStart v =
(
	case AlecTypeTransform_kind of
	(
		#verts: AlecTypeTransform_applyVerts v
		#pending: AlecTypeTransform_applyPending v
		#gizmo: AlecTypeTransform_applyGizmo v
		default: AlecTypeTransform_applyObjects v
	)
)

-- the nodes go back to the start first, because their axes are read after it (a Local frame read from the last preview would drift).
-- Points and gizmos are not put back first: they are set to absolute values from their start, and the Edit Poly modifier takes a second
-- setVert in the same call as a move from the position it last drew, which is the previous preview, not the start
fn AlecTypeTransform_prepare =
(
	if AlecTypeTransform_kind == #objects do AlecTypeTransform_restore()
)

fn AlecTypeTransform_apply v =
(
	AlecTypeTransform_prepare()
	AlecTypeTransform_applyFromStart v
)

-- a scale that reaches 0 would flatten the objects for good: they stay as they started
fn AlecTypeTransform_usable v = AlecTypeTransform_mode != #scale or (abs v.x > 0.01 and abs v.y > 0.01 and abs v.z > 0.01)

fn AlecTypeTransform_name = case AlecTypeTransform_mode of (#rotate: "Rotate"; #scale: "Scale"; default: "Move")

-- what the caddy calls on every change: v is a point3 of scene units, degrees or percents per axis
fn AlecTypeTransform_preview v =
(
	if AlecTypeTransform_usable v then with animate off (undo off (AlecTypeTransform_apply v)) else AlecTypeTransform_restore()
	redrawViews()
)

fn AlecTypeTransform_accept v =
(
	if AlecTypeTransform_usable v then
	(
		AlecTypeTransform_prepare()
		AlecTypeTransform_committing = true
		-- the undo name has to be a literal: undo takes an expression in that place for on/off
		case AlecTypeTransform_mode of
		(
			#rotate: undo "Rotate" on AlecTypeTransform_applyFromStart v
			#scale: undo "Scale" on AlecTypeTransform_applyFromStart v
			default: undo "Move" on AlecTypeTransform_applyFromStart v
		)
		AlecTypeTransform_committing = false
	)
	else AlecTypeTransform_restore()
	AlecTypeTransform_accepted = true
	redrawViews()
)

-- when the caddy closes: back to the start unless accepted
fn AlecTypeTransform_end =
(
	if not AlecTypeTransform_accepted do AlecTypeTransform_restore()
	AlecTypeTransform_nodes = #()
	AlecTypeTransform_node = undefined
	AlecTypeTransform_cur = undefined
	AlecTypeTransform_ctrl = undefined
	redrawViews()
)

-- beginning: each returns undefined when ready, or the reason it cannot start

-- the moved nodes: no USD prims (no pos or scale to set), no node that follows a selected ancestor
fn AlecTypeTransform_beginObjects =
(
	AlecTypeTransform_kind = #objects
	AlecTypeTransform_nodes = AlecTools_movableSelection()
	AlecTypeTransform_start = for o in AlecTypeTransform_nodes collect o.transform
	AlecTypeTransform_center = AlecTools_useCenter AlecTypeTransform_nodes
	if AlecTypeTransform_nodes.count == 0 then "USD prims cannot be moved, select other objects"
)

-- Use Center for points: their bounds center, the world origin or the pivot of the node
fn AlecTypeTransform_pointsCenter pts =
(
	case getCoordCenter() of
	(
		#selection: AlecTools_boundsCenter (AlecTools_pointsBounds pts)
		#system: [0, 0, 0]
		default: AlecTypeTransform_node.pos
	)
)

-- the points the center is taken from: the vertices, or the knots of a spline without their handles
fn AlecTypeTransform_centerPoints =
(
	if AlecTypeTransform_cls != #spline then AlecTypeTransform_pts
	else
	(
		local knots = #()
		local j = 1
		for id in AlecTypeTransform_ids do
		(
			append knots AlecTypeTransform_pts[j]
			j += if id[3] then 3 else 1
		)
		knots
	)
)

-- Editable Poly with a soft selection: every vertex Max gives a weight above 0 moves, by that weight (vertex data channel 1 holds the
-- weights while the soft selection is on); the center stays that of the selected vertices
fn AlecTypeTransform_addSoftSelection =
(
	local obj = AlecTypeTransform_node
	if AlecTypeTransform_cls == #poly and obj.useSoftSel and polyop.getVDataChannelSupport obj 1 do
	(
		AlecTypeTransform_ids = for v = 1 to polyop.getNumVerts obj where (polyop.getVDataValue obj 1 v) > 0 collect v
		AlecTypeTransform_pts = AlecTypeTransform_readPoints()
		AlecTypeTransform_weights = for v in AlecTypeTransform_ids collect (polyop.getVDataValue obj 1 v)
	)
)

fn AlecTypeTransform_beginVerts cls =
(
	AlecTypeTransform_kind = if cls == #editPoly then #pending else #verts
	AlecTypeTransform_cls = cls
	AlecTypeTransform_ids = if cls == #spline then AlecTypeTransform_splineIds AlecTypeTransform_node subObjectLevel
		else (AlecTools_selectedVerts AlecTypeTransform_cur AlecTypeTransform_node subObjectLevel) as array
	if AlecTypeTransform_ids.count == 0 then "select something first"
	else
	(
		AlecTypeTransform_pts = AlecTypeTransform_readPoints()
		AlecTypeTransform_center = AlecTypeTransform_pointsCenter (AlecTypeTransform_centerPoints())
		AlecTypeTransform_weights = for p in AlecTypeTransform_pts collect 1.0
		AlecTypeTransform_addSoftSelection()
		undefined
	)
)

fn AlecTypeTransform_beginGizmo ctrl =
(
	AlecTypeTransform_kind = #gizmo
	AlecTypeTransform_ctrl = ctrl
	local isCenter = classOf ctrl.value == Point3
	if isCenter and AlecTypeTransform_mode != #move then "a Center only moves"
	else
	(
		local tm = if isCenter then transMatrix ctrl.value else ctrl.value
		AlecTypeTransform_startTM = tm * AlecTypeTransform_node.transform
		AlecTypeTransform_center = if getCoordCenter() == #system then [0, 0, 0] else AlecTypeTransform_startTM.row4
		undefined
	)
)

-- a sub-object level of the modify panel
fn AlecTypeTransform_atSubObject = getCommandPanelTaskMode() == #modify and subObjectLevel != undefined and subObjectLevel > 0

fn AlecTypeTransform_beginSub =
(
	AlecTypeTransform_node = selection[1]
	AlecTypeTransform_cur = modPanel.getCurrentObject()
	local cls = AlecTypeTransform_vertClass AlecTypeTransform_cur
	local names = #("Gizmo", "Center")
	local ctrl = if superClassOf AlecTypeTransform_cur == modifier and subObjectLevel <= 2 then AlecTypeTransform_subCtrl AlecTypeTransform_cur names[subObjectLevel]
	if cls != undefined then AlecTypeTransform_beginVerts cls
	else if ctrl != undefined then AlecTypeTransform_beginGizmo ctrl
	else (classOf AlecTypeTransform_cur) as string + " sub-objects are not supported"
)

-- mode: #move, #rotate or #scale
fn AlecTypeTransform_run mode =
(
	AlecTools_closeCaddy()
	AlecTypeTransform_mode = mode
	AlecTypeTransform_accepted = false
	local name = AlecTypeTransform_name()
	if selection.count == 0 then displayTempPrompt (name + ": select something first") 3000
	else
	(
		local problem = if AlecTypeTransform_atSubObject() then AlecTypeTransform_beginSub() else AlecTypeTransform_beginObjects()
		if problem != undefined then displayTempPrompt (name + ": " + problem) 3000
		else python.ExecuteFile (AlecTools_path "tools/typeTransformCaddy.py")
	)
)
