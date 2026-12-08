-- Node helpers shared by the tools: groups, the frame of a node, tight bounds, bounds and average of points, transforms and vertices.

-- geometry and shapes; camera and light targets are geometry too, so they are left out by class
fn AlecTools_isMeasurable node =
(
	local sc = superClassOf node
	(sc == GeometryClass or sc == shape) and classOf node != Targetobject
)

-- the layer called name, made when there is none
fn AlecTools_layerNamed name =
(
	local lay = LayerManager.getLayerFromName name
	if lay == undefined then LayerManager.newLayerFromName name else lay
)

fn AlecTools_inClosedGroup node = isGroupMember node and not (isOpenGroupMember node)

-- the head of a group whose members are not open
fn AlecTools_isClosedHead node = isGroupHead node and node.children.count > 0 and not (isOpenGroupMember node.children[1])

-- every member of a group, nested groups (their heads and members) included
fn AlecTools_groupMembers head =
(
	local members = #()
	for c in head.children where isGroupMember c do
	(
		append members c
		join members (AlecTools_groupMembers c)
	)
	members
)

-- the nodes whose geometry makes up an object: the geometry and shapes of a group, or the node itself
fn AlecTools_parts node =
(
	if not (isGroupHead node) then #(node)
	else
	(
		local parts = #()
		for m in AlecTools_groupMembers node where AlecTools_isMeasurable m do append parts m
		parts
	)
)

-- the rotation and position of a node, without its scale
fn AlecTools_localFrame node =
(
	local frame = node.transform.rotation as matrix3
	frame.row4 = node.transform.row4
	frame
)

-- #(min, max) of points, per axis
fn AlecTools_pointsBounds points =
(
	local lo = points[1]
	local hi = points[1]
	for p in points do
	(
		lo = [amin lo.x p.x, amin lo.y p.y, amin lo.z p.z]
		hi = [amax hi.x p.x, amax hi.y p.y, amax hi.z p.z]
	)
	#(lo, hi)
)

fn AlecTools_average points =
(
	local sum = [0, 0, 0]
	for p in points do sum += p
	sum / points.count
)

-- the middle of a #(min, max) pair
fn AlecTools_boundsCenter b = (b[1] + b[2]) / 2

-- #(min, max) of all the nodes, expressed in frame
fn AlecTools_bounds nodes frame =
(
	local corners = #()
	for n in nodes do join corners (nodeGetBoundingBox n frame)
	AlecTools_pointsBounds corners
)

-- a prim of a USD stage: its controller has no pos or scale to set (docs/verified/nodes.md)
fn AlecTools_isUsdPrim node = classOf node.controller == USDXformableController

-- true when an ancestor of node (its parent, or a parent further up) is in nodes
fn AlecTools_hasAncestorIn node nodes =
(
	local p = node.parent
	while p != undefined and findItem nodes p == 0 do p = p.parent
	p != undefined
)

-- the nodes that move on their own: a node with an ancestor in nodes follows it
fn AlecTools_topLevel nodes = for n in nodes where not (AlecTools_hasAncestorIn n nodes) collect n

-- a node and everything linked under it
fn AlecTools_withDescendants n =
(
	local all = #(n)
	for c in n.children do join all (AlecTools_withDescendants c)
	all
)

-- the valid nodes with everything linked under them
fn AlecTools_familyOf nodes =
(
	local all = #()
	for n in nodes where isValidNode n do join all (AlecTools_withDescendants n)
	all
)

-- the selected nodes a tool may move: no USD prims (no pos or scale to set), no node that follows a selected ancestor
fn AlecTools_movableSelection = AlecTools_topLevel (for o in selection where not (AlecTools_isUsdPrim o) collect o)

-- the world rotation (no translation) that turns the direction a onto the direction b; identity when a direction has no length or both are
-- the same, 180 degrees about a fixed axis perpendicular to a when they are opposite
fn AlecTools_rotationBetween a b =
(
	if (length a) < AlecTools_tiny or (length b) < AlecTools_tiny then matrix3 1
	else
	(
		a = normalize a
		b = normalize b
		local d = dot a b
		if d > 0.999999 then matrix3 1
		else if d < -0.999999 then
		(
			local axis = cross a [0, 0, 1]
			if (length axis) < 0.0001 do axis = cross a [1, 0, 0]
			(angleAxis 180 (normalize axis)) as matrix3
		)
		else inverse ((angleAxis (acos d) (normalize (cross a b))) as matrix3)
	)
)

-- where Max's Use Center turns or scales these nodes about: the center of their bounds (Selection Center), the world origin
-- (Transform Coordinate Center), or undefined for each node's own pivot (Pivot Point Center)
fn AlecTools_useCenter nodes = case getCoordCenter() of
(
	#selection: AlecTools_boundsCenter (AlecTools_bounds nodes (matrix3 1))
	#system: [0, 0, 0]
	default: undefined
)

-- applies the world matrix m (a rotation or a scale, no translation) to a node about a world point
fn AlecTools_transformAbout n m center =
	n.transform = n.transform * transMatrix (-center) * m * transMatrix center

-- the nodes put back at their start transforms (one per node) without keys or undo: under Auto Key a preview and its restore leave none
fn AlecTools_restoreTransforms nodes starts =
(
	undo off
	(
		with animate off
		(
			for i = 1 to nodes.count where isValidNode nodes[i] do nodes[i].transform = starts[i]
		)
	)
)

-- the frame of a plane from 3 points: origin p1, X toward p2, Z the normal, p3 on the side of +Y, no scale; undefined when p2 is on p1
-- or p3 on the line p1 p2
fn AlecTools_threePointFrame p1 p2 p3 =
(
	local x = p2 - p1
	local n = cross x (p3 - p1)
	if length x < AlecTools_tiny or length n < AlecTools_tiny * (length x) then undefined
	else
	(
		local z = normalize n
		x = normalize x
		matrix3 x (cross z x) z p1
	)
)

-- the world positions of vertices ids of cur (Editable Poly or the Edit Poly modifier) on node. The Edit Poly modifier reads along Max's
-- reference coordinate system even with node:, so it reads in World and the user's system is put back after.
-- A plain loop: "for ... collect" with a function parameter inside raises "Bad free thunk"
fn AlecTools_worldVerts cur node ids =
(
	local pts = #()
	if classOf cur == Edit_Poly then
	(
		local system = getRefCoordSys()
		setRefCoordSys #world
		for v in ids do append pts (cur.GetVertex v node:node)
		setRefCoordSys system
	)
	else for v in ids do append pts (polyop.getVert node v node:node)
	pts
)

-- the Edit Poly modifier ep's pending transform replaced by a new one: op #move (amount a world vector), #rotate (a quat) or #scale (a
-- point3 of factors) about axis (a matrix3, as RotateSelection / ScaleSelection take it); commit: made permanent. These follow Max's
-- reference coordinate system, so they run in World and the user's system is put back after, also on an error
fn AlecTools_editPolyPending ep op amount axis:undefined commit:false =
(
	local system = getRefCoordSys()
	setRefCoordSys #world
	try
	(
		ep.Cancel()
		ep.SetOperation #Transform
		case op of
		(
			#move: ep.MoveSelection amount
			#rotate: ep.RotateSelection amount axis:axis
			default: ep.ScaleSelection amount axis:axis
		)
		if commit do ep.Commit()
	)
	catch (setRefCoordSys system; throw())
	setRefCoordSys system
)

-- the vertices (a bitarray) of the sub-object selection of cur, the current object of the modify panel, at sub-object level level of node;
-- edges and faces count by their vertices. undefined for a class without vertices to read (splines, other modifiers)
fn AlecTools_selectedVerts cur node level =
(
	if classOf cur == Editable_Poly then
	(
		if level == 1 then polyop.getVertSelection node
		else if level <= 3 then polyop.getVertsUsingEdge node (polyop.getEdgeSelection node)
		else polyop.getVertsUsingFace node (polyop.getFaceSelection node)
	)
	else if classOf cur == Edit_Poly then
	(
		-- read through the edges and faces, not ConvertSelection, which would leave the user's vertex selection changed
		if level == 1 then cur.GetSelection #Vertex
		else if level <= 3 then
		(
			local verts = #{}
			for e in cur.GetSelection #Edge do (verts[cur.GetEdgeVertex e 1 node:node] = true; verts[cur.GetEdgeVertex e 2 node:node] = true)
			verts
		)
		else
		(
			local verts = #{}
			for f in cur.GetSelection #Face do for i = 1 to cur.GetFaceDegree f node:node do verts[cur.GetFaceVertex f i node:node] = true
			verts
		)
	)
	else if classOf cur == Editable_Mesh then
	(
		if level == 1 then getVertSelection node
		else if level == 2 then
		(
			-- edge e is side ((e - 1) mod 3) + 1 of face ((e - 1) / 3) + 1
			local verts = #{}
			for e in getEdgeSelection node do
			(
				local f = getFace node (((e - 1) / 3) + 1)
				local k = ((mod (e - 1) 3) as integer) + 1
				verts[f[k] as integer] = true
				verts[f[((mod k 3) as integer) + 1] as integer] = true
			)
			verts
		)
		else meshop.getVertsUsingFace node (getFaceSelection node)
	)
)

-- the object a node belongs to: the head of its closed group, or the node itself
fn AlecTools_groupObject node =
(
	while AlecTools_inClosedGroup node do node = node.parent
	node
)

-- the closest visible geometry hit by a ray, as #(node, hit ray) with the hit ray's dir the surface normal, or undefined.
-- intersectRayScene does not hit back faces, and from very far (100000) it hits nothing
fn AlecTools_rayHit r =
(
	local best = undefined
	local bestDist = 1e30
	for hit in intersectRayScene r where not hit[1].isHidden and AlecTools_isMeasurable hit[1] do
	(
		local d = distance r.pos hit[2].pos
		if d < bestDist do
		(
			bestDist = d
			best = hit
		)
	)
	best
)

-- the surface under a screen point, as AlecTools_rayHit gives it
fn AlecTools_surfaceAt screenPoint = AlecTools_rayHit (mapScreenToWorldRay screenPoint)

-- the object under a screen point (the head of its closed group), or undefined; only surfaces a ray hits count
fn AlecTools_objectAt screenPoint =
(
	local hit = AlecTools_surfaceAt screenPoint
	if hit == undefined then undefined else AlecTools_groupObject hit[1]
)

-- the closest points of the lines through p1 p2 and p3 p4: #(on the first, on the second), or undefined when they are parallel
fn AlecTools_closestOnLines p1 p2 p3 p4 =
(
	local u = p2 - p1
	local v = p4 - p3
	local w = p1 - p3
	local a = dot u u
	local b = dot u v
	local c = dot v v
	local den = a * c - b * b
	if den < 1e-9 * a * c then undefined
	else
	(
		local d = dot u w
		local e = dot v w
		#(p1 + u * ((b * e - c * d) / den), p3 + v * ((a * e - b * d) / den))
	)
)

-- the angle between two directions, 0..180 degrees
fn AlecTools_angleBetween u v =
(
	local d = dot (normalize u) (normalize v)
	acos (amax -1.0 (amin 1.0 d))
)

-- the end of the segment a b farther from p
fn AlecTools_farEnd a b p = if distance a p > distance b p then a else b

-- the points moved onto the plane of the given normal through the first one
fn AlecTools_projectToPlane points normal =
(
	local n = normalize normal
	for p in points collect p - n * (dot (p - points[1]) n)
)
