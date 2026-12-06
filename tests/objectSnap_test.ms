-- lib/objectSnap.ms: the outline of what a snap belongs to, on a Box and an Editable Poly, and the mark's style

global SM_touches = fn touches lines p = (for l in lines where distance l[1] p < 0.01 or distance l[2] p < 0.01 collect l).count == lines.count

global SM_checkOwner = fn checkOwner node tag =
(
	local corner = AlecTools_snapOwner node [50, 50, 100]
	T_check (tag + " vertex: its edges") (corner.count >= 3 and SM_touches corner [50, 50, 100])
	local edge = AlecTools_snapOwner node [50, 0, 100]
	T_check (tag + " edge middle: one edge") (edge.count == 1 and T_near (distance edge[1][1] edge[1][2]) 100)
	local face = AlecTools_snapOwner node [0, 0, 100]
	T_check (tag + " face center: the polygon's 4 edges") (face.count == 4 and (for l in face where T_near l[1].z 100 and T_near l[2].z 100 collect l).count == 4)
	T_check (tag + " inside its box: the box") ((AlecTools_snapOwner node [0, 0, 50]).count == 12)
	T_check (tag + " away from it: nothing") ((AlecTools_snapOwner node [500, 500, 0]).count == 0)
)

b = Box length:100 width:100 height:100
SM_checkOwner b "Box"
p = Box length:100 width:100 height:100
convertToPoly p
SM_checkOwner p "Editable Poly"
T_check "deleted node: nothing" ((AlecTools_snapOwner (delete p; p) [0, 0, 100]).count == 0)
delete b
-- a dense mesh (45000 faces): its edges, not only its box
b = Plane length:100 width:100 lengthsegs:150 widthsegs:150
global SM_dense = AlecTools_snapOwner b [-50, -50, 0]
T_check "dense mesh vertex: its edges" (SM_dense.count == 2 and SM_touches SM_dense [-50, -50, 0])
T_check "the mesh kept for the next snap" (AlecTools_pickCache[1][1] == b and AlecTools_usePick b == AlecTools_pickCache[1])
delete b
AlecTools_freePick()
T_check "freePick empties the cache" (AlecTools_pickCache.count == 0)

T_check "hex color" (AlecTools_hexColor "#FF8000" == color 255 128 0)
AlecTools_readSnapStyle()
T_check "style read" (classOf AlecTools_snapColor == Color and AlecTools_snapPixels > 0)
AlecTools_beginOverlayTool (fn SM_noDraw = ()) undefined
AlecTools_endOverlayTool()
T_check "a tool starts with the snap style" true

-- the snapped point read while the mouse moves
T_check "snapMode.worldHitpoint exists" (isProperty snapMode #worldHitpoint)
T_check "no snap: the tool's own point" (snapMode.hit == true or AlecTools_snappedWorld [1, 2, 3] == [1, 2, 3])
T_check "no snap: no snap point" (snapMode.hit == true or AlecTools_snapPoint [1, 2, 3] == undefined)
T_check "the cursor on the home grid" (abs (AlecTools_cursorOnPlane [1, 2, 3]).z < 0.001)
-- the snap toggle stays the user's: a tool started with snaps off runs with them off, and on stays on
global SM_snapWas = snapMode.active
snapMode.active = false
T_check "snaps off stay off in a tool" ((AlecTools_withSnaps (fn SM_active = snapMode.active) ownMark:true) == false and snapMode.active == false)
snapMode.active = true
T_check "snaps on stay on in a tool" ((AlecTools_withSnaps (fn SM_active = snapMode.active)) == true and snapMode.active == true)
snapMode.active = SM_snapWas
T_end()
