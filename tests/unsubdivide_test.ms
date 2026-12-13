-- Model - Unsubdivide: engine compiles, levels found, the fitted cage gives the original back under a real TurboSmooth,
-- caddy flow (Cancel / Esc leave the node untouched, OK puts the cage + TurboSmooth on the same node, IDs and smoothing kept);
-- broken spots (a cut, a weld) closed and selected, the ghost of the original, the two readings of a closed mesh, timing on 100k faces;
-- Keep maps (UVs with seams, vertex colors, toggle off)
fileIn (AlecTools_path "tools/model/unsubdivide.ms")

python.Execute @"
import AlecTools_caddy
from PySide6 import QtCore, QtGui, QtWidgets
def us_caddy():
    for c in AlecTools_caddy.GetQMaxMainWindow().findChildren(QtWidgets.QFrame, 'AlecToolsCaddy'):
        if c.isVisible():
            return c
def us_ok():
    us_caddy().ok()
def us_escape():
    QtWidgets.QApplication.sendEvent(us_caddy(), QtGui.QKeyEvent(QtCore.QEvent.KeyPress, QtCore.Qt.Key_Escape, QtCore.Qt.NoModifier))
"

global US_verts = fn usVerts node = (local c = copy node; convertToPoly c; local p = polyop.getVerts c #{1..(polyop.getNumVerts c)}; delete c; p)

-- the largest distance from a point of a to the nearest point of b
global US_maxNearest = fn usMaxNearest a b =
(
	local worst = 0.0
	for p in a do
	(
		local best = 1e9
		for q in b do best = amin best (distance p q)
		worst = amax worst best
	)
	worst
)

-- obj jittered, n TurboSmooth iterations collapsed to Editable Poly
global US_subdivided = fn usSubdivided obj n =
(
	convertToPoly obj
	seed 11
	for i = 1 to (polyop.getNumVerts obj) do polyop.setVert obj i ((polyop.getVert obj i) + (random [-2,-2,-2] [2,2,2]))
	addModifier obj (TurboSmooth iterations:n)
	convertToPoly obj
	obj
)

-- loads obj, fits n levels, and gives the distance of a real TurboSmooth on the cage from obj
global US_roundTrip = fn usRoundTrip obj n =
(
	local eng = AlecUnsubdivide_getEngine()
	AlecUnsubdivide_load eng obj
	eng.Solve n
	local cage = AlecUnsubdivide_buildCage eng #()
	addModifier cage (TurboSmooth iterations:n)
	local smooth = US_verts cage
	local orig = US_verts obj
	delete cage
	if smooth.count == orig.count then US_maxNearest smooth orig else 1e9
)

-- map channel ch of cage matches fine at the old vertices: each cage corner holds the value of the fine vertex nearest it (its
-- old vertex on a box corner) in the fine face of the same material ID
global US_mapsMatch = fn usMapsMatch cage fine ch =
(
	local finePos = US_verts fine
	local ok = polyop.getMapSupport cage ch
	for f = 1 to polyop.getNumFaces cage while ok do
	(
		local id = polyop.getFaceMatID cage f
		local fv = polyop.getFaceVerts cage f
		local mf = polyop.getMapFace cage ch f
		for k = 1 to fv.count while ok do
		(
			local p = polyop.getVert cage fv[k]
			local v = 1
			for i = 2 to finePos.count where distance finePos[i] p < distance finePos[v] p do v = i
			local want = undefined
			for g = 1 to polyop.getNumFaces fine while want == undefined where polyop.getFaceMatID fine g == id do
			(
				local k2 = findItem (polyop.getFaceVerts fine g) v
				if k2 > 0 do want = polyop.getMapVert fine ch (polyop.getMapFace fine ch g)[k2]
			)
			ok = want != undefined and distance want (polyop.getMapVert cage ch mf[k]) < 0.0001
		)
	)
	ok
)

-- a cube (its old vertices are the fine vertices nearest its corners) with UVs (one island per side, IDs 1..6) and vertex colors, TurboSmooth 1 collapsed
global US_mappedBox = fn usMappedBox =
(
	local b = Box length:30 width:30 height:30 mapcoords:true
	convertToPoly b
	polyop.defaultMapFaces b 0
	for i = 1 to polyop.getNumMapVerts b 0 do polyop.setMapVert b 0 i [i * 0.1, 0.5, 1 - i * 0.1]
	addModifier b (TurboSmooth iterations:1)
	convertToPoly b
	b
)

global US_anyMaps = fn usAnyMaps node = (for ch in #(-2, -1, 0, 1) where polyop.getMapSupport node ch collect ch).count > 0

(
	local eng = AlecUnsubdivide_getEngine()
	T_check "engine compiles" (eng != undefined)

	local b1 = US_subdivided (Box length:30 width:40 height:20) 1
	T_check "box TS1: 1 level" (AlecUnsubdivide_load eng b1 == 1)
	eng.Solve 1
	T_check "box TS1: 6 faces, 8 verts" (eng.CoarseFaces == 6 and eng.OutPos.count == 24)
	T_check "box TS1: TurboSmooth on the cage matches" (US_roundTrip b1 1 < 0.01)
	T_check "cylinder with n-gon caps matches" (US_roundTrip (US_subdivided (Cylinder radius:20 height:40 heightsegs:2 capsegs:1 sides:7) 1) 1 < 0.01)
	T_check "open plane matches" (US_roundTrip (US_subdivided (Plane length:60 width:90 lengthsegs:2 widthsegs:3) 1) 1 < 0.01)

	-- two readings: the box picked plain (cube), the swapped one an octahedron that fits worse; a torus has no odd corners to tell
	AlecUnsubdivide_load eng b1
	eng.Solve 1
	local plainDev = eng.Deviation
	T_check "box: two readings, the plain one picked" (eng.CanSwap and not eng.Swapped)
	eng.UseReading true
	eng.Solve 1
	T_check "box swapped: octahedron, fits worse" (eng.Swapped and eng.CoarseFaces == 8 and eng.Deviation > plainDev)
	T_check "torus: the closer reading picked" (US_roundTrip (US_subdivided (Torus radius1:30 radius2:10 segs:12 sides:8) 1) 1 < 0.01)

	local b2 = US_subdivided (Box length:30 width:40 height:20) 2
	T_check "box TS2: 2 levels" (AlecUnsubdivide_load eng b2 == 2)
	eng.Solve 2
	T_check "box TS2: 6 faces at level 2" (eng.CoarseFaces == 6)
	T_check "box TS2: TurboSmooth 2 on the cage matches" (US_roundTrip b2 2 < 0.01)

	seed 5
	for i = 1 to (polyop.getNumVerts b2) where random 0.0 1.0 < 0.2 do polyop.setVert b2 i ((polyop.getVert b2 i) + (random [-0.3,-0.3,-0.3] [0.3,0.3,0.3]))
	T_check "noise: still 2 levels" (AlecUnsubdivide_load eng b2 == 2)
	eng.Solve 1
	T_check "noise: small deviation" (eng.Deviation > 0.0 and eng.Deviation < 0.6)
	format "RESULT noise: deviation %, faces %\n" (formattedPrint eng.Deviation format:".17g") eng.CoarseFaces

	local sph = Sphere radius:10 segs:8
	convertToPoly sph
	T_check "triangles at the poles: 0 levels" (AlecUnsubdivide_load eng sph == 0)
	select sph
	T_check "no pattern: the caddy does not open" (not (AlecUnsubdivide_open()) and AlecTools_caddyOpen != "Unsubdivide")

	-- the caddy flow on a box with a material, IDs 1..6 and one smoothing group per ID
	local node = Box length:30 width:40 height:20 name:"US_box"
	convertToPoly node
	for f = 1 to 6 do polyop.setFaceMatID node #{f} f
	local mat = Multimaterial numsubs:6
	node.material = mat
	addModifier node (TurboSmooth iterations:2)
	convertToPoly node
	for f = 1 to (polyop.getNumFaces node) do polyop.setFaceSmoothGroup node #{f} (bit.set 0 (polyop.getFaceMatID node f) true)
	local before = US_verts node
	local faces = polyop.getNumFaces node

	select node
	T_check "opens" (AlecUnsubdivide_open() and AlecTools_caddyOpen == "Unsubdivide")
	local sess = AlecUnsubdivide_active
	T_check "preview shown, original hidden" (isValidNode sess.preview and node.isHidden and sess.maxLevels == 2)
	AlecTools_closeCaddy()
	T_check "Cancel: preview gone, original shown" (not (isValidNode sess.preview) and not node.isHidden)
	T_check "Cancel: original untouched" (polyop.getNumFaces node == faces and node.modifiers.count == 0 and US_maxNearest (US_verts node) before < 0.0001)

	AlecUnsubdivide_open()
	python.Execute "us_escape()"
	T_check "Esc: closed, original untouched" (AlecTools_caddyOpen != "Unsubdivide" and not node.isHidden and polyop.getNumFaces node == faces)

	AlecUnsubdivide_open()
	sess = AlecUnsubdivide_active
	AlecUnsubdivide_change 2 false true false false
	T_check "Add TurboSmooth off: no modifier on the preview" (sess.preview.modifiers.count == 0 and polyop.getNumFaces sess.preview == 6)
	AlecUnsubdivide_change 1 false true false true
	T_check "Swap reading: the other cage shown" (sess.swapped and polyop.getNumFaces sess.preview != 6)
	AlecUnsubdivide_change 2 true true false false
	T_check "Levels 2: preview TurboSmooth Iterations 2" (sess.preview.modifiers.count == 1 and sess.preview.modifiers[1].iterations == 2)
	python.Execute "us_ok()"
	T_check "OK: same node, name, material" (isValidNode node and node.name == "US_box" and node.material == mat and not node.isHidden)
	T_check "OK: cage of 6 faces + TurboSmooth 2" (polyop.getNumFaces node.baseObject == 6 and node.modifiers.count == 1 and classOf node.modifiers[1] == TurboSmooth and node.modifiers[1].iterations == 2)
	local ids = for f = 1 to 6 collect polyop.getFaceMatID node.baseObject f
	local sgOk = (for f = 1 to 6 where polyop.getFaceSmoothGroup node.baseObject f != bit.set 0 ids[f] true collect f).count == 0
	T_check "OK: material IDs 1..6 and their smoothing groups kept" ((makeUniqueArray ids).count == 6 and sgOk)
	T_check "OK: the result matches the original" (US_maxNearest (US_verts node) before < 0.01)
	T_check "OK: no preview left" ((for o in objects where matchPattern o.name pattern:"US_box_unsubdivide*" collect o).count == 0)
	T_check "OK on a clean mesh: no faces selected" ((polyop.getFaceSelection node.baseObject).numberSet == 0)

	-- broken spots: a cut across one quad of a subdivided box, a weld of two neighbor vertices on another
	local cut = US_subdivided (Box length:30 width:40 height:20 lengthsegs:4 widthsegs:4 heightsegs:4) 1
	local fe = polyop.getFaceEdges cut 50
	polyop.createEdge cut (polyop.divideEdge cut fe[1] 0.5) (polyop.divideEdge cut fe[3] 0.5)
	T_check "cut: still subdivided" (AlecUnsubdivide_load eng cut >= 1)
	eng.Solve 1
	local brokenCut = (eng.OutBroken).count
	T_check "cut: broken spots counted" (brokenCut >= 1)
	T_check "cut: small deviation elsewhere" (eng.Deviation < 0.05)
	local weld = US_subdivided (Box length:30 width:40 height:20 lengthsegs:4 widthsegs:4 heightsegs:4) 1
	local wv = polyop.getFaceVerts weld 200
	polyop.collapseVerts weld #{wv[1], wv[2]}
	local weldLevels = AlecUnsubdivide_load eng weld
	if weldLevels > 0 do eng.Solve 1
	T_check "weld: still subdivided, broken spots counted" (weldLevels >= 1 and (eng.OutBroken).count >= 1)

	select cut
	AlecUnsubdivide_open()
	sess = AlecUnsubdivide_active
	AlecUnsubdivide_change 1 true true true false
	T_check "ghost shown" (isValidNode sess.ghost and sess.ghost.isFrozen)
	local ghost = sess.ghost
	AlecTools_closeCaddy()
	T_check "Cancel: ghost gone" (not (isValidNode ghost))
	AlecUnsubdivide_open()
	sess = AlecUnsubdivide_active
	T_check "ghost remembered" (isValidNode sess.ghost)
	ghost = sess.ghost
	python.Execute "us_ok()"
	local sel = polyop.getFaceSelection cut.baseObject
	T_check "OK: ghost gone" (not (isValidNode ghost))
	T_check "OK: the closing faces selected" (sel.numberSet == brokenCut)
	AlecUnsubdivide_open()
	AlecUnsubdivide_change 1 true true false false
	AlecTools_closeCaddy()

	-- Keep maps
	local mb = US_mappedBox()
	AlecUnsubdivide_load eng mb
	eng.Solve 1
	local cage = AlecUnsubdivide_buildCage eng (AlecUnsubdivide_readMaps mb)
	T_check "maps: UV channel 1 at the corners equals the old vertices'" (US_mapsMatch cage mb 1)
	T_check "maps: UV seams stay split (24 map verts on 8 verts)" (polyop.getNumMapVerts cage 1 == 24 and polyop.getNumVerts cage == 8)
	T_check "maps: vertex color channel 0 kept" (US_mapsMatch cage mb 0)
	T_check "maps: no channel the original lacked" (not (polyop.getMapSupport cage -1) and not (polyop.getMapSupport cage -2))
	delete cage
	cage = AlecUnsubdivide_buildCage eng #()
	T_check "maps off: no map channels" (not (US_anyMaps cage))
	delete cage
	local mb2 = copy mb
	select mb
	AlecUnsubdivide_open()
	python.Execute "us_ok()"
	T_check "maps: OK keeps UVs and vertex colors on the node" (US_mapsMatch mb.baseObject mb2 1 and US_mapsMatch mb.baseObject mb2 0)
	select mb2
	AlecUnsubdivide_open()
	AlecUnsubdivide_change 1 true false false false
	python.Execute "us_ok()"
	T_check "maps off: OK leaves no map channels on the node" (not (US_anyMaps mb2.baseObject))
	select mb2
	AlecUnsubdivide_open()
	T_check "maps: Keep maps off remembered" (not AlecUnsubdivide_active.settings.keepMaps)
	AlecUnsubdivide_change 1 true true false false
	AlecTools_closeCaddy()

	-- speed: 102 400 faces
	local big = Plane length:1000 width:1000 lengthsegs:160 widthsegs:160 mapcoords:true
	convertToPoly big
	addModifier big (TurboSmooth iterations:1)
	convertToPoly big
	local t0 = timeStamp()
	AlecUnsubdivide_load eng big
	local t1 = timeStamp()
	eng.Solve 1
	local t2 = timeStamp()
	delete (AlecUnsubdivide_buildCage eng #())
	local t3 = timeStamp()
	format "TIMING 100k: open % ms (engine %), solve % ms, cage % ms\n" (t1 - t0) eng.LoadMs (t2 - t1) (t3 - t2)
	format "RESULT 100k: deviation %, faces %\n" (formattedPrint eng.Deviation format:".17g") eng.CoarseFaces
	T_check "100k: preview (solve + cage) under 1 s" (t3 - t1 < 1000)
	local maps = AlecUnsubdivide_readMaps big
	local t4 = timeStamp()
	delete (AlecUnsubdivide_buildCage eng maps)
	format "TIMING 100k maps: read % ms, cage with UVs % ms\n" (t4 - t3) (timeStamp() - t4)

)

T_end()
