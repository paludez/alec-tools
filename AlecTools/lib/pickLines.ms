-- Picking the faces, edges and straight lines under the mouse (Measure Angle's edges and faces, the create tools' TTR / TTT lines).
--   A mesh face: the object under the mouse with its world mesh and a ray grid, the last 2 objects kept (AlecTools_freePick ends it).
--   A line: a real edge (not a hidden diagonal) of Editable Poly, Edit Poly or Editable Mesh, or a straight segment of a Line or
--   Editable Spline without modifiers, near the mouse on screen.
-- Named to load after nodes.ms and overlay.ms.

global AlecTools_pickCache = #()           -- #(node, world mesh, ray grid) each, most recent first
global AlecTools_splineLinesCache = undefined -- the straight spline segments of the scene, #(a, b) each, world

fn AlecTools_freePickEntry e =
(
	e[3].free()
	delete e[2]
)

fn AlecTools_freePick =
(
	for e in AlecTools_pickCache do AlecTools_freePickEntry e
	AlecTools_pickCache = #()
	AlecTools_splineLinesCache = undefined
)

-- the cache entry of node, made when missing (the oldest of 2 freed)
fn AlecTools_usePick node =
(
	local k = 0
	for i = 1 to AlecTools_pickCache.count where AlecTools_pickCache[i][1] == node do k = i
	local e
	if k > 0 then
	(
		e = AlecTools_pickCache[k]
		deleteItem AlecTools_pickCache k
	)
	else
	(
		local grid = RayMeshGridIntersect()
		grid.Initialize 10
		grid.addNode node
		grid.buildGrid()
		e = #(node, snapshotAsMesh node, grid)
		if AlecTools_pickCache.count == 2 do
		(
			AlecTools_freePickEntry AlecTools_pickCache[2]
			deleteItem AlecTools_pickCache 2
		)
	)
	insertItem e AlecTools_pickCache 1
	e
)

-- the face under a screen point as #(hit pos, face index, world mesh), or undefined
fn AlecTools_faceAt screenPoint =
(
	local hit = AlecTools_surfaceAt screenPoint
	if hit == undefined then undefined
	else
	(
		local e = AlecTools_usePick hit[1]
		local grid = e[3]
		local r = mapScreenToWorldRay screenPoint
		if (grid.intersectRay r.pos r.dir false) == 0 then undefined
		else #(hit[2].pos, grid.getHitFace (grid.getClosestHit()), e[2])
	)
)

-- the edges of a mesh triangle as #(a, b) each, world space; only the real ones (not hidden diagonals) when realOnly
fn AlecTools_triangleEdges m face realOnly:false =
(
	local fv = getFace m face
	local v = #(getVert m fv.x, getVert m fv.y, getVert m fv.z)
	for i = 1 to 3 where not realOnly or getEdgeVis m face i collect #(v[i], v[(mod i 3) + 1])
)

-- the real edges of the whole polygon a mesh triangle is part of, as #(a, b) each, world space; the triangle's 3 edges when none
-- is real. The nearest real edge to the mouse may lie on another triangle of that polygon
fn AlecTools_faceEdges m face =
(
	local edges = #()
	for f in meshop.getPolysUsingFace m #{face} do join edges (AlecTools_triangleEdges m f realOnly:true)
	if edges.count == 0 then AlecTools_triangleEdges m face else edges
)

fn AlecTools_segmentDistance p a b =
(
	local ab = b - a
	local t = amax 0.0 (amin 1.0 ((dot (p - a) ab) / (dot ab ab)))
	distance p (a + ab * t)
)

-- the face under a screen point as #(hit pos, its normal, the real edges of its polygon), or undefined
fn AlecTools_faceUnder screenPoint =
(
	local f = AlecTools_faceAt screenPoint
	if f != undefined then #(f[1], getFaceNormal f[3] f[2], AlecTools_faceEdges f[3] f[2])
)

-- the edge (#(a, b)) nearest to p
fn AlecTools_nearestEdge edges p =
(
	local best = edges[1]
	for e in edges where (AlecTools_segmentDistance p e[1] e[2]) < (AlecTools_segmentDistance p best[1] best[2]) do best = e
	best
)

-- the distance in pixels from screen point viewPt to the segment a b (world) as drawn in the active viewport
fn AlecTools_screenDistance viewPt a b =
(
	gw.setTransform (matrix3 1)
	local sa = gw.wTransPoint a
	local sb = gw.wTransPoint b
	local p = [viewPt.x, viewPt.y, 0]
	if distance [sa.x, sa.y, 0] [sb.x, sb.y, 0] < 0.5 then distance p [sa.x, sa.y, 0]
	else AlecTools_segmentDistance p [sa.x, sa.y, 0] [sb.x, sb.y, 0]
)

-- the handle h of a knot at k lies on the segment from k to other (a straight segment there)
fn AlecTools_handleOnChord h k other = AlecTools_segmentDistance h k other < AlecTools_tiny

-- the straight segments of spline s of node n, world
fn AlecTools_straightSegments n s =
(
	local found = #()
	local count = numKnots n s
	local segs = if isClosed n s then count else count - 1
	for k = 1 to segs do
	(
		local k2 = if k == count then 1 else k + 1
		local a = getKnotPoint n s k
		local b = getKnotPoint n s k2
		local straight = getSegmentType n s k == #line or \
			((getKnotType n s k == #corner or AlecTools_handleOnChord (getOutVec n s k) a b) and \
			 (getKnotType n s k2 == #corner or AlecTools_handleOnChord (getInVec n s k2) b a))
		if straight and distance a b >= AlecTools_tiny do append found #(a, b)
	)
	found
)

-- the straight segments of every shown Line and Editable Spline without modifiers, kept until AlecTools_freePick
fn AlecTools_splineLines =
(
	if AlecTools_splineLinesCache == undefined do
	(
		AlecTools_splineLinesCache = #()
		for n in shapes where not n.isHidden and n.modifiers.count == 0 and (classOf n.baseObject == SplineShape or classOf n.baseObject == line) do
			in coordsys world (for s = 1 to numSplines n do join AlecTools_splineLinesCache (AlecTools_straightSegments n s))
	)
	AlecTools_splineLinesCache
)

-- the line under screen point viewPt, at most pixels away: a real edge of the mesh under the mouse, or a straight spline segment;
-- #(a, b) world, or undefined
fn AlecTools_lineAt viewPt pixels =
(
	local best = undefined
	local bestDist = pixels
	local f = AlecTools_faceAt viewPt
	if f != undefined do
	(
		local e = AlecTools_nearestEdge (AlecTools_faceEdges f[3] f[2]) f[1]
		local d = AlecTools_screenDistance viewPt e[1] e[2]
		if d <= bestDist do (best = e; bestDist = d)
	)
	for e in AlecTools_splineLines() do
	(
		local d = AlecTools_screenDistance viewPt e[1] e[2]
		if d < bestDist do (best = e; bestDist = d)
	)
	best
)
