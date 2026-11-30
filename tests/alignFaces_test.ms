-- Align Faces: the math, and the preview / commit / restore, the Ctrl switch, the clicks and the overlay on boxes (no mouse).

fileIn (AlecTools_path "tools/transform/alignFaces.ms")

global AF_failed = #()

fn AF_check label ok =
(
	if ok then format "PASS %\n" label
	else (format "FAIL %\n" label; append AF_failed label)
)

fn AF_near a b = (length (a - b)) < 0.001

fn AF_sameMatrix a b = (AF_near a.row1 b.row1) and (AF_near a.row2 b.row2) and (AF_near a.row3 b.row3) and (AF_near a.row4 b.row4)

-- the top face of a 20 x 20 x 20 box at the origin (base at the corner, axis along x, plane point along y), and the +x face of a box at [200, 0, 0]
fn AF_mov = #([-10, -10, 20], [10, -10, 20], [-10, 10, 20])

fn AF_tgt = #([210, -10, 0], [210, 10, 0], [210, -10, 20])

-- a session by hand: the nodes, the moving points, the preview on
fn AF_session nodes =
(
	select nodes
	AlecAlignFaces_begin()
	AlecAlignFaces_points = AF_mov()
	AlecAlignFaces_cursor = undefined
	AlecAlignFaces_previewOn = true
	AlecAlignFaces_committed = false
)

-- the three target points, the moving ones carried by the matrix: base on base, axis on the ray, plane point in the plane on its side
fn AF_checkSet label mov tgt =
(
	local m = AlecAlignFaces_matrix mov tgt
	local nb = mov[1] * m
	local na = mov[2] * m
	local np = mov[3] * m
	local ft = AlecTools_threePointFrame tgt[1] tgt[2] tgt[3]
	AF_check (label + ": base on base") (AF_near nb tgt[1])
	AF_check (label + ": axis on the target axis") (AF_near na (tgt[1] + (normalize (tgt[2] - tgt[1])) * (distance mov[1] mov[2])))
	AF_check (label + ": plane point in the plane") ((abs (dot (np - tgt[1]) ft.row3)) < 0.001)
	AF_check (label + ": plane point on the side of the target one") ((dot (np - tgt[1]) ft.row2) > 0 and (dot (tgt[3] - tgt[1]) ft.row2) > 0)
	AF_check (label + ": rigid") (abs ((distance nb np) - (distance mov[1] mov[3])) < 0.001)
)

fn AF_run =
(
	-- frame
	local p1 = [10, 20, 5]
	local p2 = [40, 10, 30]
	local p3 = [25, 50, -10]
	local f = AlecTools_threePointFrame p1 p2 p3
	AF_check "frame: x along the axis" (AF_near f.row1 (normalize (p2 - p1)))
	AF_check "frame: unit axes" (abs ((length f.row1) - 1) < 0.0001 and abs ((length f.row2) - 1) < 0.0001 and abs ((length f.row3) - 1) < 0.0001)
	AF_check "frame: orthogonal axes" ((abs (dot f.row1 f.row2)) < 0.0001 and (abs (dot f.row1 f.row3)) < 0.0001 and (abs (dot f.row2 f.row3)) < 0.0001)
	AF_check "frame: origin at p1" (AF_near f.row4 p1)
	local q = p3 * (inverse f)
	AF_check "frame: p3 in the plane, y > 0 (not at 90 degrees)" ((abs q.z) < 0.001 and q.y > 0)
	local axisLength = length (p2 - p1)
	AF_check "frame: p2 on x" (AF_near (p2 * (inverse f)) [axisLength, 0, 0])
	AF_check "frame: p2 on p1 is undefined" (classOf (AlecTools_threePointFrame p1 p1 p3) == UndefinedClass)
	AF_check "frame: collinear is undefined" (classOf (AlecTools_threePointFrame p1 p2 (p1 + (p2 - p1) * 3)) == UndefinedClass)

	-- matrix, 3 target points
	AF_checkSet "axis aligned" #([0, 0, 0], [10, 0, 0], [0, 5, 0]) #([0, 0, 0], [0, 10, 0], [-5, 0, 0])
	AF_checkSet "oblique" #([10, 20, 5], [40, 10, 30], [25, 50, -10]) #([-100, 30, 70], [-60, 90, 20], [-120, 40, 10])
	AF_checkSet "far apart" #([1, 2, 3], [5, 2, 3], [1, 9, 3]) #([5000, -3000, 800], [5000, -3000, 900], [5100, -3000, 800])

	-- 1 and 2 target points
	local mov = #([10, 20, 5], [40, 10, 30], [25, 50, -10])
	local m1 = AlecAlignFaces_matrix mov #([100, 0, 0])
	AF_check "1 point: base on the point" (AF_near (mov[1] * m1) [100, 0, 0])
	AF_check "1 point: a pure move" (AF_near (([5, 5, 5] * m1) - ([0, 0, 0] * m1)) [5, 5, 5])
	local m2 = AlecAlignFaces_matrix mov #([100, 0, 0], [100, 50, 0])
	AF_check "2 points: base on base" (AF_near (mov[1] * m2) [100, 0, 0])
	AF_check "2 points: axis on axis" (AF_near (mov[2] * m2) ([100, 0, 0] + [0, 1, 0] * (distance mov[1] mov[2])))
	local m3 = AlecAlignFaces_matrix mov #([100, 0, 0], [100, 50, 0], [100, 150, 0])
	AF_check "3 points, collinear third: the 2 point matrix" (AF_sameMatrix m3 m2)

	-- boxes: preview, restore, commit
	local a = Box length:20 width:20 height:20 pos:[0, 0, 0]
	local b = Box length:20 width:20 height:20 pos:[200, 0, 0]
	local c = Box length:20 width:20 height:20 pos:[50, 30, 0]
	local kid = Box length:20 width:20 height:20 pos:[0, 50, 0]
	AF_session #(a)
	AlecAlignFaces_preview (AF_tgt())
	AF_check "preview: top face corner on the target base" (AF_near ([-10, -10, 20] * a.transform) [210, -10, 0])
	AlecAlignFaces_restore()
	AF_check "restore: the start" (AF_sameMatrix a.transform (matrix3 1))
	AlecAlignFaces_commit (AF_tgt())
	AF_check "commit: base corner" (AF_near ([-10, -10, 20] * a.transform) [210, -10, 0])
	AF_check "commit: axis corner" (AF_near ([10, -10, 20] * a.transform) [210, 10, 0])
	AF_check "commit: plane corner" (AF_near ([-10, 10, 20] * a.transform) [210, -10, 20])
	AF_check "commit: top normal turned onto +x" (AF_near a.transform.row3 [1, 0, 0])
	AF_check "commit: scale stays 1" (AF_near a.scale [1, 1, 1])
	AF_check "commit flag" AlecAlignFaces_committed

	-- two selected boxes keep their relative transform
	a.transform = matrix3 1
	local before = c.transform * (inverse a.transform)
	AF_session #(a, c)
	AlecAlignFaces_commit (AF_tgt())
	AF_check "two boxes: the nodes are both moved" (AlecAlignFaces_nodes.count == 2 and (AF_near ([-10, -10, 20] * a.transform) [210, -10, 0]))
	AF_check "two boxes: same relative transform" (AF_sameMatrix (c.transform * (inverse a.transform)) before)
	AF_check "two boxes: same distance" (abs ((distance a.pos c.pos) - (distance [0, 0, 0] [50, 30, 0])) < 0.001)

	-- a child of a selected parent is moved once
	a.transform = matrix3 1
	c.transform = transMatrix [50, 30, 0]
	kid.parent = a
	kid.transform = transMatrix [0, 50, 0]
	local kidStart = kid.transform
	AF_session #(a, kid)
	AF_check "top level: only the parent" (AlecAlignFaces_nodes.count == 1 and AlecAlignFaces_nodes[1] == a)
	AlecAlignFaces_commit (AF_tgt())
	AF_check "top level: child moved once" (AF_sameMatrix kid.transform (kidStart * (AlecAlignFaces_matrix (AF_mov()) (AF_tgt()))))
	kid.parent = undefined

	-- a rotated, non-uniformly scaled box keeps its scale
	a.transform = (scaleMatrix [2, 1, 0.5]) * (rotateZMatrix 30) * (transMatrix [10, 20, 5])
	local scaleBefore = a.scale
	local posBefore = a.pos
	AF_session #(a)
	AlecAlignFaces_commit (AF_tgt())
	AF_check "scaled box: scale kept" (AF_near a.scale scaleBefore)
	AF_check "scaled box: pivot carried by the matrix" (AF_near a.pos (posBefore * (AlecAlignFaces_matrix (AF_mov()) (AF_tgt()))))

	-- preview switch
	a.transform = matrix3 1
	AF_session #(a)
	AlecAlignFaces_previewOn = false
	AlecAlignFaces_track [100, 0, 0]
	AF_check "preview off: the nodes stay at the start" (AF_sameMatrix a.transform (matrix3 1))
	AF_check "preview off: current is identity" (AF_sameMatrix (AlecAlignFaces_current()) (matrix3 1))
	AlecAlignFaces_togglePreview()
	AF_check "toggle: the preview is on" AlecAlignFaces_previewOn
	AF_check "toggle: base on the cursor" (AF_near ([-10, -10, 20] * a.transform) [100, 0, 0])
	AlecAlignFaces_togglePreview()
	AF_check "toggle: off again, the start is back" (not AlecAlignFaces_previewOn and AF_sameMatrix a.transform (matrix3 1))
	AlecAlignFaces_commit (AF_tgt())
	AF_check "commit with the preview off still applies" (AF_near ([-10, -10, 20] * a.transform) [210, -10, 0])

	-- the snaps are kept off what moves while the preview is on: frozen, not gray, still selected, children too; given back after
	a.transform = matrix3 1
	kid.parent = a
	local toFrozenWas = snapMode.toFrozen
	snapMode.toFrozen = true
	AF_session #(a)
	AlecAlignFaces_track [100, 0, 0]
	AF_check "shield: frozen while the preview is on, child too" (a.isFrozen and kid.isFrozen and not a.showFrozenInGray)
	AF_check "shield: still selected and still following" (a.isSelected and AF_near ([-10, -10, 20] * a.transform) [100, 0, 0])
	AF_check "shield: snap to frozen objects is off" (not snapMode.toFrozen)
	AlecAlignFaces_togglePreview()
	AF_check "shield: preview off gives the nodes back to the snaps" (not a.isFrozen and not kid.isFrozen and a.showFrozenInGray and snapMode.toFrozen)
	AlecAlignFaces_togglePreview()
	AF_check "shield: on again with the preview" (a.isFrozen and kid.isFrozen)
	AlecAlignFaces_commit (AF_tgt())
	AF_check "shield: gone after the commit" (not a.isFrozen and not kid.isFrozen and a.showFrozenInGray and snapMode.toFrozen)
	AlecAlignFaces_points = AF_mov() + #()
	AlecAlignFaces_track [100, 0, 0]
	AlecAlignFaces_points = #([0, 0, 0])
	AlecAlignFaces_track [5, 5, 5]
	AF_check "shield: off while the moving plane is picked" (not a.isFrozen)
	snapMode.toFrozen = toFrozenWas
	kid.parent = undefined

	-- preview stages: base on the cursor, then the axis turned, then the full alignment
	a.transform = matrix3 1
	AF_session #(a)
	AlecAlignFaces_points = AF_mov() + #([300, 0, 0])
	AlecAlignFaces_track [300, 100, 0]
	AF_check "stage 5: base on the target base" (AF_near ([-10, -10, 20] * a.transform) [300, 0, 0])
	AF_check "stage 5: axis turned onto the cursor direction" (AF_near ([10, -10, 20] * a.transform) [300, 20, 0])
	AlecAlignFaces_points = AF_mov() + #([300, 0, 0], [300, 100, 0])
	AlecAlignFaces_track [300, 0, 50]
	AF_check "stage 6: plane point toward the cursor" (AF_near ([-10, 10, 20] * a.transform) [300, 0, 20])
	AlecAlignFaces_track [300, 50, 0]
	AF_check "stage 6: cursor on the axis shows the stage 5 result" (AF_near ([10, -10, 20] * a.transform) [300, 20, 0])
	AlecAlignFaces_shield false
	AlecAlignFaces_restore()

	-- clicks: the two rejections leave the count, six good clicks end on the last
	a.transform = matrix3 1
	AF_session #(a)
	AlecAlignFaces_points = #()
	AlecAlignFaces_click [0, 0, 0]
	AlecAlignFaces_click [0.0005, 0, 0]
	AF_check "click: axis point on the base is rejected" (AlecAlignFaces_points.count == 1)
	AlecAlignFaces_click [10, 0, 0]
	AlecAlignFaces_click [20, 0, 0]
	AF_check "click: plane point on the axis is rejected" (AlecAlignFaces_points.count == 2)
	AlecAlignFaces_click [0, 10, 0]
	AlecAlignFaces_click [100, 0, 0]
	AlecAlignFaces_click [100, 0, 0.0001]
	AF_check "click: target axis point on the base is rejected" (AlecAlignFaces_points.count == 4)
	AlecAlignFaces_click [100, 10, 0]
	AlecAlignFaces_click [100, 20, 0]
	AF_check "click: target plane point on the axis is rejected" (AlecAlignFaces_points.count == 5)
	AF_check "click: nothing committed before the sixth" (not AlecAlignFaces_committed)
	AlecAlignFaces_points = #()
	local results = for pt in #([0, 0, 0], [10, 0, 0], [0, 10, 0], [100, 0, 0], [100, 10, 0], [100, 0, 10]) collect AlecAlignFaces_click pt
	AF_check "click: six good clicks, true on the last only" (results.count == 6 and results[6] and (for r in results where r collect r).count == 1)
	AF_check "click: the sixth commits" (AlecAlignFaces_committed and AlecAlignFaces_points.count == 6)

	-- overlay: colors of the markers and of the axis line, old form entries still draw
	AlecAlignFaces_previewOn = false
	AlecAlignFaces_cursor = [1, 1, 1]
	AlecAlignFaces_show()
	local ov = AlecAlignFaces_overlay
	AF_check "overlay: six markers" (ov.points.count == 6)
	AF_check "overlay: marker colors white green yellow, twice" (ov.points[1][2] == white and ov.points[2][2] == green and ov.points[3][2] == yellow and ov.points[4][2] == white and ov.points[5][2] == green and ov.points[6][2] == yellow)
	AF_check "overlay: the axis lines are green" (ov.lines.count == 2 and ov.lines[1][3] == green and ov.lines[2][3] == green)
	AlecAlignFaces_previewOn = true
	AlecAlignFaces_show()
	AF_check "overlay: moving markers follow the preview matrix" (AF_near (AlecAlignFaces_overlay.points[1][1]) (AlecAlignFaces_points[1] * (AlecAlignFaces_current())))
	AlecAlignFaces_points = AF_mov() + #([300, 0, 0])
	AlecAlignFaces_cursor = [300, 100, 0]
	AlecAlignFaces_show()
	AF_check "overlay: rubber line follows the cursor, green for the axis point" (AlecAlignFaces_overlay.lines.count == 2 and AlecAlignFaces_overlay.lines[2][3] == green and AF_near (AlecAlignFaces_overlay.lines[2][2]) ([300, 100, 0]))
	local old = AlecTools_Overlay()
	old.points = #([0, 0, 0], [5, 5, 5])
	old.lines = #(#([0, 0, 0], [10, 0, 0]))
	local drew = true
	try (AlecTools_drawOverlay old) catch (drew = false)
	AF_check "overlay: old form entries draw" drew

	-- empty selection: no session
	clearSelection()
	AF_check "empty selection: begin says no" (not (AlecAlignFaces_begin()))

	-- Auto Key: the preview and the restore leave no keys
	a.transform = matrix3 1
	AF_session #(a)
	local wasKey = animButtonState
	animButtonState = true
	AlecAlignFaces_preview (AF_tgt())
	AlecAlignFaces_restore()
	animButtonState = wasKey
	AF_check "auto key: no keys from preview and restore" (numKeys a.controller == 0 or a.pos.controller.keys.count == 0)

	delete #(a, b, c, kid)
	AlecAlignFaces_previewOn = true

	format "FAILED: %\n" AF_failed.count
	for label in AF_failed do format "FAIL %\n" label
)

AF_run()
