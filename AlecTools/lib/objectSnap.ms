-- Loads after nodes.ms and before overlay.ms / overlayTool.ms / pickLines.ms, which call it (a lib file can only call what loaded before it).
-- The snap mark of the tools that draw their own (AlecTools_withSnaps ownMark:true): a square with a cross where a snap caught the
-- mouse, in the size and color set in Settings - Alec Tools, and the outline of what the snap belongs to (the vertex's edges, the
-- edge, the polygon, else the object's box), drawn on top, so a snap on something behind shows what it is.

global AlecTools_snapColor = yellow       -- the mark's color, read from the settings when a tool starts
global AlecTools_snapPixels = 16          -- the mark's side on screen
global AlecTools_pickCache = #()          -- #(node, world mesh, ray grid) each, most recent first; AlecTools_freePick ends it
global AlecTools_snapOwnerKey = undefined -- #(node, point) the outline was found for
global AlecTools_snapOwnerLines = #()     -- #(p1, p2) world segments of what the snap belongs to

-- "#rrggbb" as a color
fn AlecTools_hexColor h = color (bit.hexAsInt (substring h 2 2)) (bit.hexAsInt (substring h 4 2)) (bit.hexAsInt (substring h 6 2))

-- the mark's size and color from the settings file; called when a viewport tool starts
fn AlecTools_readSnapStyle =
(
	local caddy = python.import "AlecTools_caddy"
	AlecTools_snapPixels = caddy.snap_size()
	AlecTools_snapColor = AlecTools_hexColor (caddy.snap_color())
	AlecTools_snapOwnerKey = undefined
)

fn AlecTools_freePickEntry e =
(
	e[3].free()
	delete e[2]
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

-- the distance from p to the segment a-b (also used by pickLines.ms)
fn AlecTools_segmentDistance p a b =
(
	local d = b - a
	local t = if dot d d == 0 then 0 else amax 0 (amin 1 ((dot (p - a) d) / (dot d d)))
	distance p (a + d * t)
)

fn AlecTools_inTriangle p a b c tol =
(
	local n = cross (b - a) (c - a)
	if length n == 0 then false else
	(
		n = normalize n
		abs (dot (p - a) n) < tol and dot (cross (b - a) (p - a)) n >= 0 and dot (cross (c - b) (p - b)) n >= 0 and dot (cross (a - c) (p - c)) n >= 0
	)
)

-- the visible edges of face f of mesh m as #(i, j) vertex pairs
fn AlecTools_snapFaceEdges m f =
(
	local fv = getFace m f
	for e = 1 to 3 where getEdgeVis m f e collect #(fv[e] as integer, fv[(mod e 3) + 1] as integer)
)

fn AlecTools_snapEdgeLines m pairs = for e in pairs collect #(getVert m e[1], getVert m e[2])

-- the face of a ray grid nearest to p, 0 for none
fn AlecTools_nearestFace grid p = if (grid.closestFace p) == 0 then 0 else grid.getHitFace (grid.getClosestHit())

-- what of mesh m (world) holds p, looked for on face f, the nearest to p: the visible edges at a vertex, an edge, the polygon
-- around the face; #() for none
fn AlecTools_meshOwner m f p tol =
(
	local fv = getFace m f
	for i = 1 to 3 where distance (getVert m fv[i]) p < tol do
	(
		local v = fv[i] as integer
		local pairs = #()
		for g in (meshop.getFacesUsingVert m #{v}) do join pairs (for e in (AlecTools_snapFaceEdges m g) where e[1] == v or e[2] == v collect e)
		return AlecTools_snapEdgeLines m pairs
	)
	for e in (AlecTools_snapFaceEdges m f) where AlecTools_segmentDistance p (getVert m e[1]) (getVert m e[2]) < tol do
		return AlecTools_snapEdgeLines m #(e)
	if not (AlecTools_inTriangle p (getVert m fv[1]) (getVert m fv[2]) (getVert m fv[3]) tol) then #()
	else
	(
		local pairs = #()
		for g in (meshop.getPolysUsingFace m #{f}) do join pairs (AlecTools_snapFaceEdges m g)
		AlecTools_snapEdgeLines m pairs
	)
)

-- the 12 edges of node's box, world segments
fn AlecTools_boxLines node b =
(
	local lo = b[1], hi = b[2], tm = node.transform
	local c = for z in #(lo.z, hi.z) collect (for xy in #([lo.x, lo.y], [hi.x, lo.y], [hi.x, hi.y], [lo.x, hi.y]) collect [xy.x, xy.y, z] * tm)
	join (for i = 1 to 4 collect #(c[1][i], c[1][(mod i 4) + 1])) (join (for i = 1 to 4 collect #(c[2][i], c[2][(mod i 4) + 1])) (for i = 1 to 4 collect #(c[1][i], c[2][i])))
)

-- world segments of what the snap at p on node belongs to; #() when node is gone or p is not on it (a grid snap)
fn AlecTools_snapOwner node p =
(
	if not isValidNode node then #() else
	(
		local b = AlecTools_bounds #(node) node.transform
		local tol = amax 0.0001 (0.001 * distance b[1] b[2])
		local lines = #()
		if superClassOf node == GeometryClass and canConvertTo node TriMeshGeometry do
		(
			local e = AlecTools_usePick node
			local f = AlecTools_nearestFace e[3] p
			if f > 0 do lines = AlecTools_meshOwner e[2] f p tol
		)
		local q = p * (inverse node.transform)
		local onNode = distance p node.pos < tol or (for i = 1 to 3 where q[i] < b[1][i] - tol or q[i] > b[2][i] + tol collect i).count == 0
		if lines.count == 0 and onNode then AlecTools_boxLines node b else lines
	)
)

-- the mark at p (world) and the outline of what it belongs to, on top of the geometry; drawn now
fn AlecTools_drawSnapMark p =
(
	local node = snapMode.node
	if AlecTools_snapOwnerKey == undefined or AlecTools_snapOwnerKey[1] != node or AlecTools_snapOwnerKey[2] != p do
	(
		AlecTools_snapOwnerKey = #(node, p)
		AlecTools_snapOwnerLines = AlecTools_snapOwner node p
	)
	gw.setColor #line AlecTools_snapColor
	for l in AlecTools_snapOwnerLines do gw.hPolyline #(gw.hTransPoint l[1], gw.hTransPoint l[2]) false
	local c = gw.hTransPoint p
	local r = AlecTools_snapPixels / 2
	gw.hPolyline #(c + [-r, -r, 0], c + [r, -r, 0], c + [r, r, 0], c + [-r, r, 0]) true
	gw.hPolyline #(c + [-r / 2, 0, 0], c + [r / 2, 0, 0]) false
	gw.hPolyline #(c + [0, -r / 2, 0], c + [0, r / 2, 0]) false
)
