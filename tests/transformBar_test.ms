-- Transform - Move / Rotate / Scale by Points (tools/transform/transformBar.ms): typed base and second point, Polar, a distance toward the
-- mouse, a base by Mid, Parallel, the live preview, Copy (a copy follows, the original stays), Cancel, Rotate, Scale, Reference.
fileIn (AlecTools_path "tools/transform/transformBar.ms")
AlecTools_ucs = matrix3 1
AlecTools_ucsPlane = #top

global TB_box = Box pos:[0, 0, 0] name:"TB_box"
global TB_child = Sphere pos:[0, 0, 50] name:"TB_child"
TB_child.parent = TB_box
global TB_snapWas = snapMode.toFrozen
snapMode.toFrozen = true
-- a new bar on the box, 2D, no Ortho / Polar
global TB_start = fn start = (select TB_box; AlecTransformBar_reset #move; AlecTools_pt.options = AlecTools_PointSettings mode:#twoD)

TB_start()
T_check "reset: the box is what moves" (AlecTransformBar_nodes.count == 1 and AlecTransformBar_nodes[1] == TB_box)
T_check "base: a distance refused" ((AlecTools_ptSend "10") != "")
AlecTools_ptSend "0,0"
T_check "base taken" (AlecTools_pt.points.count == 1)
T_check "base: what moves kept out of the snaps" (TB_box.isFrozen and TB_child.isFrozen and not snapMode.toFrozen)
AlecTools_pt.cursor = [30, 0, 0]
AlecTransformBar_track()
T_check "preview: the box at the mouse" (T_near TB_box.pos [30, 0, 0])
T_check "the base again refused" ((AlecTools_ptSend "@0,0") != "")
AlecTools_ptSend "@100,50"
T_check "move: @100,50, the child follows" (T_near TB_box.pos [100, 50, 0] and T_near TB_child.pos [100, 50, 50])
T_check "move: the snaps given back" (not TB_box.isFrozen and not TB_child.isFrozen and snapMode.toFrozen)

TB_start()
AlecTools_ptSend "100,50"
AlecTools_ptSend "@20<90"
T_check "move: @20<90" (T_near TB_box.pos [100, 70, 0])
TB_start()
AlecTools_ptSend "0,0"
AlecTools_pt.cursor = [3, 4, 0]
AlecTools_ptSend "10"
T_check "move: 10 toward the mouse" (T_near TB_box.pos [106, 78, 0])

TB_start()
AlecTools_ptSend "m"
AlecTools_ptPickMid [0, 0, 0]
AlecTools_ptPickMid [20, 0, 0]
T_check "base by Mid" (AlecTools_pt.points.count == 1 and T_near AlecTools_pt.points[1] [10, 0, 0])
AlecTools_ptSend "@-106,-78"
T_check "move from the Mid base" (T_near TB_box.pos [0, 0, 0])

TB_start()
AlecTools_ptSend "0,0"
AlecTools_ptParaTo [0, 0, 0] [10, 10, 0]
AlecTools_pt.cursor = [10, 0, 0]
AlecTools_ptSend "10"
T_check "Parallel: 10 along the line" (T_near TB_box.pos [7.071, 7.071, 0])
TB_box.pos = [0, 0, 0]

TB_start()
AlecTools_ptSend "0,0"
AlecTools_ptSend "c"
T_check "C: Copy on" AlecTransformBar_copy
global TB_ghost = AlecTransformBar_moved[1]
AlecTools_pt.cursor = [30, 0, 0]
AlecTransformBar_track()
T_check "C: a copy follows the mouse, the box stays, only the copy kept out of the snaps" (TB_ghost != TB_box and \
	T_near TB_ghost.pos [30, 0, 0] and T_near TB_box.pos [0, 0, 0] and TB_ghost.isFrozen and not TB_box.isFrozen)
AlecTools_ptSend "c"
T_check "C again: the copy gone, the box follows" (not isValidNode TB_ghost and AlecTransformBar_moved[1] == TB_box)
AlecTools_ptSend "c"
AlecTools_ptSend "@50,0"
global TB_copy = selection as array
T_check "copy: one copy at 50, selected, the box stays, the preview copy gone" (TB_copy.count == 1 and TB_copy[1] != TB_box and \
	T_near TB_copy[1].pos [50, 0, 0] and T_near TB_box.pos [0, 0, 0] and not TB_copy[1].isFrozen and not TB_box.isFrozen and \
	objects.count == 3)
delete TB_copy

TB_start()
AlecTools_pt.options.mode = #threeD
AlecTools_ptSend "0,0"
AlecTools_ptPreview "@10,10,10"
T_check "typing: the box at the typed point, not taken yet" (T_near TB_box.pos [10, 10, 10] and AlecTools_pt.points.count == 1)
AlecTools_ptPreview "@1"
T_check "typing @1: a missing coordinate is 0" (T_near TB_box.pos [1, 0, 0])
AlecTools_ptPreview "@10,10,"
T_check "typing @10,10,: so far" (T_near TB_box.pos [10, 10, 0])
AlecTools_ptPreview "@"
T_check "typing: no point yet, the box back" (T_near TB_box.pos [0, 0, 0])
AlecTools_ptPreview "@10,10,10"
AlecTools_ptSend "@10,10,10"
T_check "typing then Enter: moved there" (T_near TB_box.pos [10, 10, 10] and AlecTools_pt.typed == undefined)
TB_box.pos = [0, 0, 0]

TB_start()
AlecTools_ptSend "0,0"
AlecTools_pt.cursor = [40, 0, 0]
AlecTransformBar_track()
AlecTransformBar_finish()
T_check "cancel: the box back, the snaps given back" (T_near TB_box.pos [0, 0, 0] and not TB_box.isFrozen and snapMode.toFrozen)

-- Rotate, Scale, Reference, the modes
global TB_home = fn home = TB_box.transform = matrix3 1

TB_start()
AlecTools_ptSend "0,0"
T_check "Move: Reference refused" ((AlecTools_ptSend "k") != "")
AlecTools_ptSend "l"
T_check "L: Scale, the base kept as the pivot" (AlecTransformBar_mode == #scale and T_near (AlecTransformBar_base()) [0, 0, 0])
T_check "Scale: Parallel refused" ((AlecTools_ptSend "pa") != "")
T_check "Scale: a factor of 0 refused" ((AlecTools_ptSend "0") != "")
T_check "switch: another mode switches, its own does not" ((AlecTransformBar_switch #rotate) and not (AlecTransformBar_switch #rotate))
AlecTools_ptPreview "90"
T_check "Rotate: typing 90, the box turned live" (T_near TB_box.transform.row1 [0, 1, 0] and AlecTools_pt.points.count == 1)
AlecTransformBar_finish()
T_check "cancel in Rotate: the box back" (T_near TB_box.transform.row1 [1, 0, 0])

TB_start()
AlecTools_ptSend "o"
AlecTools_ptSend "100,0"
AlecTools_ptSend "90"
T_check "rotate 90 about the base, counterclockwise, the child follows" (T_near TB_box.pos [100, -100, 0] and \
	T_near TB_box.transform.row1 [0, 1, 0] and T_near TB_child.pos [100, -100, 50])
TB_home()

TB_start()
AlecTools_ptSend "o"
AlecTools_ptSend "0,0"
AlecTools_ptSend "k"
T_check "K: Reference asks its 2 points" (AlecTransformBar_refPicking())
AlecTools_ptSend "10,0"
AlecTools_ptSend "10,10"
T_check "Reference: the live line from the base again" (not (AlecTransformBar_refPicking()) and T_near AlecTools_pt.points[1] [0, 0, 0])
AlecTools_ptSend "180"
T_check "rotate Reference: from 90 to 180" (T_near TB_box.transform.row1 [0, 1, 0] and T_near TB_box.pos [0, 0, 0])
TB_home()

TB_start()
AlecTools_ptSend "l"
T_check "K in Scale: Reference off" ((AlecTools_ptSend "k") == "" and not AlecTransformBar_ref)
AlecTools_ptSend "10,0"
AlecTools_ptSend "2"
T_check "scale 2 about the base" (T_near TB_box.pos [-10, 0, 0] and abs ((length TB_box.transform.row1) - 2) < 0.001)
TB_home()

TB_start()
AlecTools_ptSend "l"
AlecTools_ptSend "k"
AlecTools_ptSend "0,0"
AlecTools_ptSend "1/3"
T_check "scale 1/3" (abs ((length TB_box.transform.row3) - 1.0 / 3) < 0.001)
TB_home()

TB_start()
AlecTools_ptSend "l"
T_check "Scale: Reference on, the 1st click asked before any base" (AlecTransformBar_ref and AlecTransformBar_base() == undefined and AlecTransformBar_refPicking())
AlecTools_ptSend "10,0"
T_check "the 1st point is the pivot and the Reference's 1st; what moves can be snapped to" \
	(T_near (AlecTransformBar_base()) [10, 0, 0] and AlecTransformBar_refPoints.count == 1 and not TB_box.isFrozen)
AlecTools_ptSend "20,0"
T_check "the new length's 1st point asked, still snappable, no line from the 1st point" 	(AlecTransformBar_newPicking() and not TB_box.isFrozen and AlecTools_pt.points.count == 0)
AlecTools_ptSend "100,0"
T_check "the live line from the new length's 1st point, what moves kept from the snaps" (T_near AlecTools_pt.points[1] [100, 0, 0] and TB_box.isFrozen)
AlecTools_ptSend "100,30"
T_check "10 to 30 by 4 points: scale 3 about the 1st point" (abs ((length TB_box.transform.row1) - 3) < 0.001 and T_near TB_box.pos [-20, 0, 0])
TB_home()

TB_start()
AlecTools_ptSend "l"
AlecTools_ptSend "10,0"
AlecTools_ptSend "20,0"
AlecTools_ptSend "25"
T_check "a typed new length: 10 to 25, about the 1st point" (abs ((length TB_box.transform.row1) - 2.5) < 0.001 and T_near TB_box.pos [-15, 0, 0])
TB_home()

TB_start()
AlecTools_ptSend "l"
T_check "J: a pivot of its own" ((AlecTools_ptSend "j") == "" and AlecTransformBar_pivotAsked)
AlecTools_ptSend "0,0"
T_check "J: the pivot only, the length to change still asked" (AlecTransformBar_refPicking() and AlecTransformBar_refPoints.count == 0)
AlecTools_ptSend "10"
AlecTools_ptSend "100,0"
AlecTools_ptSend "100,40"
T_check "J first: typed 10 to 40 by 2 points, about the pivot" (abs ((length TB_box.transform.row1) - 4) < 0.001 and T_near TB_box.pos [0, 0, 0])
TB_home()

TB_start()
AlecTools_ptSend "l"
AlecTools_ptSend "10,0"
AlecTools_ptSend "20,0"
AlecTools_ptSend "j"
AlecTools_ptSend "0,0"
AlecTools_ptBuildOverlay()
T_check "J after the length: the pivot moved, the length line and the Pivot mark drawn" (T_near (AlecTransformBar_base()) [0, 0, 0] and 	AlecTransformBar_newPicking() and AlecTools_pt.overlay.lines.count == 1 and 	(for l in AlecTools_pt.overlay.labels where l[2] == "Pivot" collect l).count == 1)
AlecTools_ptSend "25"
T_check "J after the length: 10 to 25 about the new pivot" (abs ((length TB_box.transform.row1) - 2.5) < 0.001 and T_near TB_box.pos [0, 0, 0])
TB_home()

TB_start()
AlecTools_ptSend "o"
AlecTools_ptSend "100,0"
AlecTools_ptSend "c"
AlecTools_ptSend "90"
global TB_copy = selection as array
T_check "rotate copy: at 90, selected, the box stays" (TB_copy.count == 1 and T_near TB_copy[1].pos [100, -100, 0] and \
	T_near TB_box.pos [0, 0, 0] and objects.count == 3)
delete TB_copy

snapMode.toFrozen = TB_snapWas
delete #(TB_child, TB_box)
T_end()
