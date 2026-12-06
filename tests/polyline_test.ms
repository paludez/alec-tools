-- Create - Polyline (tools/create/polyline.ms): typed input read and resolved, the modes, Close, Undo, the built spline, Esc on the bar.
fileIn (AlecTools_path "tools/create/polyline.ms")
AlecTools_ucs = matrix3 1
AlecTools_ucsPlane = #top

-- the parser
global PL_is = fn is text kind value = (local r = AlecPolyline_parse text; r[1] == kind and (value == undefined or r[2] == value))
T_check "parse: 10 = distance" (PL_is "10" #distance 10.0)
T_check "parse: -2.5 = distance" (PL_is " -2.5 " #distance -2.5)
T_check "parse: 10,15 = absolute, z 0" (PL_is "10,15" #point [10, 15, 0])
T_check "parse: 10,15,5 = absolute" (PL_is "10,15,5" #point [10, 15, 5])
T_check "parse: @10,-15 = relative" (PL_is "@10,-15" #relative [10, -15, 0])
T_check "parse: @10<45 = relative polar" (PL_is "@10<45" #polar [10, 45])
T_check "parse: 10<45 = absolute polar" (PL_is "10<45" #absPolar [10, 45])
T_check "parse: C, u, e = commands" (PL_is "C" #command #close and PL_is "u" #command #undo and PL_is "e" #command #face)
T_check "parse: bad inputs" ((for t in #("abc", "10,", "@10", "@<45", "1,2,3,4", "1.2.3", "1-2", ",") where (AlecPolyline_parse t)[1] != #bad collect t).count == 0)

-- resolve: World, then a moved and turned UCS
T_check "resolve: 2D drops a typed Z" (T_near (AlecPolyline_resolve #(#point, [10, 15, 5]) undefined undefined #twoD) [10, 15, 0])
T_check "resolve: 3D keeps a typed Z" (T_near (AlecPolyline_resolve #(#point, [10, 15, 5]) [0, 0, 0] undefined #threeD) [10, 15, 5])
T_check "resolve: distance toward the mouse" (T_near (AlecPolyline_resolve #(#distance, 10) [0, 0, 0] [3, 4, 0] #twoD) [6, 8, 0])
T_check "resolve: distance with the mouse on the last point" (isKindOf (AlecPolyline_resolve #(#distance, 10) [0, 0, 0] [0, 0, 0] #twoD) String)
T_check "resolve: relative before the start point" (isKindOf (AlecPolyline_resolve #(#relative, [1, 0, 0]) undefined undefined #twoD) String)
AlecTools_ucs = (rotateZMatrix 90) * (transMatrix [100, 0, 0])
T_check "resolve UCS: absolute" (T_near (AlecPolyline_resolve #(#point, [10, 0, 0]) undefined undefined #twoD) [100, 10, 0])
T_check "resolve UCS: relative polar" (T_near (AlecPolyline_resolve #(#polar, [10, 90]) [100, 0, 0] undefined #twoD) [90, 0, 0])
T_check "resolve UCS: absolute polar" (T_near (AlecPolyline_resolve #(#absPolar, [10, 0]) undefined undefined #twoD) [100, 10, 0])
AlecTools_ucs = matrix3 1

-- the mouse with a snap 50 above the plane
global PL_c = AlecPolyline_cursorAt [0, 0] [10, 10, 50] true #twoD undefined
T_check "2D: a snap off the plane is ignored" (PL_c[2] == undefined and abs PL_c[1].z < 0.01)
PL_c = AlecPolyline_cursorAt [0, 0] [10, 10, 0] true #twoD undefined
T_check "2D: a snap on the plane is taken" (T_near PL_c[1] [10, 10, 0] and PL_c[2] != undefined)
PL_c = AlecPolyline_cursorAt [0, 0] [10, 10, 50] true #twoFiveD undefined
T_check "2.5D: a snap projected onto the plane" (T_near PL_c[1] [10, 10, 0] and T_near PL_c[2] [10, 10, 50])
PL_c = AlecPolyline_cursorAt [0, 0] [10, 10, 50] true #threeD undefined
T_check "3D: a snap as it is" (T_near PL_c[1] [10, 10, 50])

-- a session without the mouse: typed points, Undo, Close
AlecPolyline_reset()
AlecPolyline_options.mode = #twoD
T_check "start point: a distance refused" ((AlecPolyline_send "10") != "")
AlecPolyline_send "0,0"
AlecPolyline_send "@100,0"
T_check "close needs 3 points" ((AlecPolyline_send "c") != "")
AlecPolyline_send "@0,50"
AlecPolyline_send "@0,50"
AlecPolyline_send "u"
T_check "undo takes the last point" (AlecPolyline_points.count == 3 and T_near AlecPolyline_points[3] [100, 50, 0])
T_check "the same point refused" ((AlecPolyline_send "100,50") != "")
AlecPolyline_send "@-100,0"
AlecPolyline_send "c"
global PL_s = getNodeByName "Polyline001"
T_check "close: a closed spline made and selected" (PL_s != undefined and classOf PL_s == SplineShape and isClosed PL_s 1 and selection[1] == PL_s)
if PL_s != undefined do
(
	T_check "close: 4 corner knots" (numKnots PL_s 1 == 4 and getKnotType PL_s 1 2 == #corner)
	T_check "close: knots in place" (in coordsys world T_near (getKnotPoint PL_s 1 3) [100, 50, 0])
	T_check "close: pivot on the start point" (T_near PL_s.pos [0, 0, 0])
	delete PL_s
)

-- undo back to the start point; a turned UCS gives the pivot's axes; empty Enter finishes an open line
AlecPolyline_reset()
AlecTools_ucs = (rotateXMatrix 90) * (transMatrix [0, 0, 20])
AlecPolyline_send "0,0"
T_check "undo stops at the start point" ((AlecPolyline_send "u") != "" and AlecPolyline_points.count == 1)
AlecPolyline_send "@30,0"
AlecPolyline_send "@0,40"
AlecPolyline_send ""
PL_s = getNodeByName "Polyline001"
T_check "finish: an open spline" (PL_s != undefined and not (isClosed PL_s 1) and numKnots PL_s 1 == 3)
if PL_s != undefined do
(
	T_check "finish: pivot on the UCS plane" (T_near PL_s.transform.row3 AlecTools_ucs.row3 and T_near PL_s.pos [0, 0, 20])
	T_check "finish: knots on the UCS plane" (in coordsys world T_near (getKnotPoint PL_s 1 3) [30, 0, 60])
	delete PL_s
)
AlecPolyline_reset()
AlecPolyline_send "0,0"
AlecPolyline_send ""
T_check "one point: nothing made" ((getNodeByName "Polyline001") == undefined)
AlecTools_ucs = matrix3 1

-- M: the point halfway between 2 clicks, the start point too
AlecPolyline_reset()
T_check "M starts the mid pick" ((AlecPolyline_send "m") == "" and AlecPolyline_sub == #mid)
AlecPolyline_pickMid [0, 0, 0]
AlecPolyline_pickMid [20, 10, 0]
T_check "mid: the start point" (AlecPolyline_points.count == 1 and T_near AlecPolyline_points[1] [10, 5, 0] and AlecPolyline_sub == undefined)
AlecPolyline_send "m"
AlecPolyline_pickMid [50, 0, 0]
T_check "mid: one click, no point yet" (AlecPolyline_points.count == 1 and AlecPolyline_subPoints.count == 1)
AlecPolyline_pickMid [50, 40, 0]
T_check "mid: the next point" (AlecPolyline_points.count == 2 and T_near AlecPolyline_points[2] [50, 20, 0])
AlecPolyline_reset()

-- the point words: whole words only
T_check "parse: words m f bb p pa" (PL_is "m" #command #mid and PL_is "F" #command #base and PL_is "bb" #command #bbox \
	and PL_is "p" #command #perp and PL_is "pa" #command #para)
T_check "parse: an unknown word is bad" (PL_is "pb" #bad undefined and PL_is "b" #bad undefined)

-- f: a base point, then @ or < from it
AlecPolyline_options.mode = #twoD
AlecPolyline_send "0,0"
AlecPolyline_send "@100,0"
T_check "f starts the base pick" ((AlecPolyline_send "f") == "" and AlecPolyline_sub == #base)
AlecPolyline_pickFrom [50, 50, 0]
T_check "f: the prompt asks for the point" (AlecPolyline_sub == undefined and AlecPolyline_asked() != "")
AlecPolyline_send "@10,0"
T_check "f: @10,0 from the base, then lets go" (T_near AlecPolyline_points[3] [60, 50, 0] and AlecPolyline_fromBase == undefined)
AlecPolyline_send "f"
AlecPolyline_pickFrom [0, 0, 0]
AlecPolyline_send "@10<90"
T_check "f: @10<90 from the base" (T_near AlecPolyline_points[4] [0, 10, 0])

-- p: 90 degrees to the last segment, the mouse picks the side
AlecPolyline_reset()
AlecPolyline_send "0,0"
T_check "p: needs a segment" ((AlecPolyline_send "p") != "")
AlecPolyline_send "@100,0"
T_check "p: taken" ((AlecPolyline_send "p") == "")
T_check "p: the mouse's side" (T_near (AlecPolyline_heldDir [3, 5, 0]) [0, 1, 0] and T_near (AlecPolyline_heldDir [3, -5, 0]) [0, -1, 0])
AlecPolyline_send "20"
T_check "p: a number gives the length" (T_near AlecPolyline_points[3] [100, 20, 0] and AlecPolyline_lockDir == undefined)

-- phase 2 words
T_check "parse: words fr i x .x .xy .yz" (PL_is "fr" #command #fraction and PL_is "I" #command #int and PL_is "x" #command #ext \
	and PL_is ".x" #command #filter and PL_is ".XY" #command #filter and (AlecPolyline_parse ".yz")[3] == ".yz")
T_check "parse: .5 is still a distance, .w is bad" (PL_is ".5" #distance 0.5 and PL_is ".w" #bad undefined)

-- fr: a value, then 2 clicks
T_check "fr: values" (T_near (AlecPolyline_fractionValue "0.25") 0.25 and T_near (AlecPolyline_fractionValue " 1/3 ") (1 / 3.0) \
	and AlecPolyline_fractionValue "1/0" == undefined and AlecPolyline_fractionValue "1/" == undefined and AlecPolyline_fractionValue "1/2/3" == undefined)
AlecPolyline_reset()
AlecPolyline_options.mode = #twoD
AlecPolyline_send "0,0"
T_check "fr asks for the value" ((AlecPolyline_send "fr") == "" and AlecPolyline_fractionAsked and AlecPolyline_asked() != "")
T_check "fr: a bad value is refused" ((AlecPolyline_send "1/0") != "" and AlecPolyline_fractionAsked)
T_check "fr: 1/4 starts the pick" ((AlecPolyline_send "1/4") == "" and AlecPolyline_sub == #fraction and T_near AlecPolyline_factor 0.25)
AlecPolyline_pickMid [0, 40, 0]
AlecPolyline_pickMid [100, 40, 0]
T_check "fr: the point at 1/4 from the 1st click" (AlecPolyline_points.count == 2 and T_near AlecPolyline_points[2] [25, 40, 0] and AlecPolyline_factor == 0.5)

-- i: 2 lines of 2 clicks each, in the drawing plane
AlecPolyline_send "i"
AlecPolyline_pickInt [0, 0] [0, 0, 0] true
AlecPolyline_pickInt [0, 0] [10, 0, 0] true
T_check "i: one line taken" (AlecPolyline_intLines.count == 1 and AlecPolyline_subPoints.count == 0)
AlecPolyline_pickInt [0, 0] [0, 5, 0] true
AlecPolyline_pickInt [0, 0] [10, 5, 0] true
T_check "i: a parallel 2nd line is refused" (AlecPolyline_sub == #int and AlecPolyline_intLines.count == 1)
AlecPolyline_pickInt [0, 0] [70, -5, 0] true
AlecPolyline_pickInt [0, 0] [70, 5, 0] true
T_check "i: crossing lines" (AlecPolyline_sub == undefined and AlecPolyline_points.count == 3 and T_near AlecPolyline_points[3] [70, 0, 0])
T_check "i: lines that do not touch meet in the plane" (T_near (AlecPolyline_meet [0, 0, 0] [10, 0, 0] [5, -5, 30] [5, 5, 30]) [5, 0, 0])

-- .x ...: the named UCS coordinates from the 1st click
AlecPolyline_send ".x"
AlecPolyline_pickFilter [30, 5, 0]
AlecPolyline_pickFilter [7, 40, 0]
T_check ".x: X from the 1st, Y from the 2nd" (AlecPolyline_sub == undefined and T_near AlecPolyline_points[4] [30, 40, 0])
AlecPolyline_options.mode = #threeD
AlecPolyline_send ".xz"
AlecPolyline_pickFilter [1, 2, 9]
AlecPolyline_pickFilter [5, 6, 7]
T_check ".xz in 3D: X and Z from the 1st" (T_near AlecPolyline_points[5] [1, 6, 9])
AlecPolyline_reset()

-- pa and bb on a box turned 30 degrees, at [50, 0, 0], seen from the top
global PL_screen = fn screen p = (gw.setTransform (matrix3 1); local s = gw.wTransPoint p; [s.x, s.y])
global PL_box = Box length:40 width:40 height:20 pos:[50, 0, 0]
rotate PL_box (eulerAngles 0 0 30)
convertToPoly PL_box
viewport.setType #view_top
select PL_box
max zoomext sel
clearSelection()
completeRedraw()
AlecTools_freePick()
AlecPolyline_reset()
T_check "pa: needs the start point" ((AlecPolyline_send "pa") != "")
AlecPolyline_send "0,0"
AlecPolyline_send "pa"
AlecPolyline_pickPara (PL_screen [60, -17.3205, 20])
T_check "pa: held along the clicked edge" (AlecPolyline_sub == undefined and AlecPolyline_lockDir != undefined \
	and abs (abs (dot AlecPolyline_lockDir [cos 30, sin 30, 0]) - 1) < 0.001)
T_check "bb: the center, 3D as it is" (AlecPolyline_options.mode = #threeD; T_near (AlecPolyline_bboxPoint PL_box) [50, 0, 10])
AlecPolyline_options.mode = #twoD
AlecPolyline_send "bb"
AlecPolyline_pickBBox (PL_screen [50, 0, 20])
T_check "bb: the center on the drawing plane is the next point" (AlecPolyline_points.count == 2 and T_near AlecPolyline_points[2] [50, 0, 0])
-- i on 2 edges of the box's top, x on its edge near the corner [77.32, -7.32]
AlecPolyline_reset()
AlecPolyline_options.mode = #twoD
AlecPolyline_send "0,0"
AlecPolyline_send "i"
AlecPolyline_pickInt (PL_screen [60, -17.3205, 20]) [0, 0, 0] false
AlecPolyline_pickInt (PL_screen [67.3205, 10, 20]) [0, 0, 0] false
T_check "i: 2 edges meet at their corner, on the plane" (AlecPolyline_points.count == 2 and T_near AlecPolyline_points[2] [77.3205, -7.3205, 0])
AlecPolyline_send "x"
T_check "x: snaps off during the pick" (AlecPolyline_sub == #ext and not snapMode.active)
AlecPolyline_pickExt (PL_screen [73.8564, -9.3205, 20])
T_check "x: held from the nearer end" (AlecPolyline_sub == undefined and T_near AlecPolyline_fromBase [77.3205, -7.3205, 0] \
	and abs (abs (dot AlecPolyline_lockDir [cos 30, sin 30, 0]) - 1) < 0.001)
AlecPolyline_send "10"
T_check "x: a number goes on past the end" (T_near AlecPolyline_points[3] [85.9808, -2.3205, 0] and AlecPolyline_fromBase == undefined and AlecPolyline_lockDir == undefined)
delete PL_box
AlecPolyline_reset()

-- Top, Front, Left: the drawing plane in the UCS in use (3 points, turned 90 around Z, at [100,0,0]); the UCS stays
AlecTools_ucsSet ((rotateZMatrix 90) * (transMatrix [100, 0, 0])) #three
AlecPolyline_setPlane #front
global PL_f = AlecTools_ucsDrawFrame()
T_check "Front of a UCS: its XZ, seen from its -Y; the UCS stays" (T_near PL_f.row1 [0, 1, 0] and T_near PL_f.row2 [0, 0, 1] and T_near PL_f.row3 [1, 0, 0] and T_near PL_f.row4 [100, 0, 0] and AlecTools_ucsKind == #three and T_near AlecTools_ucs.row3 [0, 0, 1])
AlecPolyline_setPlane #left
PL_f = AlecTools_ucsDrawFrame()
T_check "Left of a UCS: its YZ, seen from its -X" (T_near PL_f.row1 [1, 0, 0] and T_near PL_f.row3 [0, -1, 0])
PL_f = AlecTools_ucsFromDraw PL_f
T_check "back from the Left plane: the UCS" (T_near PL_f.row1 AlecTools_ucs.row1 and T_near PL_f.row2 AlecTools_ucs.row2 and T_near PL_f.row3 AlecTools_ucs.row3)
AlecPolyline_setWorld()
T_check "R: UCS world, the plane stays" (AlecTools_ucs == matrix3 1 and AlecTools_ucsPlane == #left)

-- Front of World through the last point: 2 numbers in the plane (X, Z), 3 in the UCS, put onto the plane in 2.5D
AlecPolyline_options.mode = #twoFiveD
AlecPolyline_setPlane #top
AlecPolyline_reset()
AlecPolyline_send "0,0"
AlecPolyline_send "@50,30"
AlecPolyline_setPlane #front
AlecPolyline_send "@0,20"
T_check "Front through the last point: @0,20 goes up" (T_near AlecPolyline_points[3] [50, 30, 20])
AlecPolyline_send "10,5"
T_check "Front: 10,5 = X, Z on the plane through the last point" (T_near AlecPolyline_points[4] [10, 30, 5])
AlecPolyline_send "@1,7,0"
T_check "Front: x,y,z in the UCS, put onto the plane" (T_near AlecPolyline_points[5] [11, 30, 5])
T_check "Front: a snap projected onto the plane through the last point" (T_near (AlecPolyline_cursorAt [0, 0] [0, 99, 0] true #twoFiveD [11, 30, 5])[1] [0, 30, 0])
AlecPolyline_setPlane #top
T_check "a new plane keeps the points" (AlecPolyline_points.count == 5)
AlecPolyline_reset()
AlecPolyline_setPlane #front
AlecPolyline_send "0,0"
T_check "Front: the pivot on the plane" (T_near AlecPolyline_frame.row3 [0, -1, 0])
AlecPolyline_setPlane #top
AlecPolyline_reset()

-- Ortho, Polar: the held direction for mouse angles near and away from the steps (World UCS)
AlecTools_ucs = matrix3 1
global PL_at = fn dirAt a = [cos a, sin a, 0] * 10
AlecPolyline_reset()
AlecPolyline_options.ortho = true
T_check "Ortho: 60 degrees held to Y" (T_near (AlecPolyline_heldDir (PL_at 60)) [0, 1, 0])
T_check "Ortho: 170 degrees held to -X" (T_near (AlecPolyline_heldDir (PL_at 170)) [-1, 0, 0])
AlecPolyline_options.ortho = false
AlecPolyline_options.polar = true
T_check "Polar 45: 42 degrees caught at 45" (T_near (AlecPolyline_heldDir (PL_at 42)) (PL_at 45 / 10))
T_check "Polar 45: 30 degrees free" ((AlecPolyline_heldDir (PL_at 30)) == undefined)
AlecPolyline_options.polarStep = 5
T_check "Polar 5: 31 degrees caught at 30" (T_near (AlecPolyline_heldDir (PL_at 31)) (PL_at 30 / 10))
AlecPolyline_options.polarStep = 45
PL_c = AlecPolyline_hold [10, 9, 0] undefined [0, 0, 0]
T_check "Polar: the mouse onto the ray, a ray drawn" (T_near PL_c[1] [9.5, 9.5, 0] and PL_c[2] != undefined)
T_check "Polar: a snap wins" (T_near (AlecPolyline_hold [10, 9, 0] [10, 9, 0] [0, 0, 0])[1] [10, 9, 0])
T_check "resolve: a number along the held direction" (T_near (AlecPolyline_resolve #(#distance, 10) [0, 0, 0] [3, 4, 0] #twoD dir:[0, 1, 0]) [0, 10, 0])
AlecPolyline_options.polar = false
global PL_held = fn held = (AlecPolyline_nextHeld(); #(AlecPolyline_options.ortho, AlecPolyline_options.polar))
T_check "R: Ortho, Polar, free in turn" ((PL_held()) as string == #(true, false) as string and (PL_held()) as string == #(false, true) as string \
	and (PL_held()) as string == #(false, false) as string)
AlecPolyline_options.mode = #threeD
AlecPolyline_nextMode()
T_check "D: after 3D comes 2D" (AlecPolyline_options.mode == #twoD)
AlecPolyline_nextMode()
T_check "D: after 2D comes 2.5D" (AlecPolyline_options.mode == #twoFiveD)
AlecTools_ucsSetPlane #left
AlecPolyline_nextPlane()
T_check "T: after Left comes Top" (AlecTools_ucsPlane == #top)
AlecPolyline_nextPlane()
T_check "T: after Top comes Front" (AlecTools_ucsPlane == #front)
AlecTools_ucsSetPlane #top

-- <a and Length in a session
AlecPolyline_reset()
T_check "parse: <45 = angle lock" (PL_is "<45" #angle 45.0 and PL_is "<a" #bad undefined)
T_check "angle lock: refused before the start point" ((AlecPolyline_send "<45") != "")
AlecPolyline_send "0,0"
AlecPolyline_send "<90"
T_check "angle lock: the prompt asks for the point" (AlecPolyline_asked() != "")
AlecPolyline_send "20"
T_check "angle lock: a number goes along it, then lets go" (T_near AlecPolyline_points[2] [0, 20, 0] and AlecPolyline_lockDir == undefined)
AlecPolyline_send "<0"
T_check "angle lock: a snap taken onto its line" (T_near (AlecPolyline_hold [5, 30, 0] [5, 30, 0] [0, 20, 0])[1] [5, 20, 0])
AlecPolyline_send "u"
T_check "undo lets the lock go" (AlecPolyline_lockDir == undefined)
AlecPolyline_send "@0,20"
AlecPolyline_send "l"
T_check "Length: only a number" ((AlecPolyline_send "5,5") != "" and AlecPolyline_lengthAsked)
AlecPolyline_send "15"
T_check "Length: the last segment continued" (AlecPolyline_points.count == 3 and T_near AlecPolyline_points[3] [0, 35, 0] and not AlecPolyline_lengthAsked)
AlecPolyline_send "l"
T_check "Length: a click goes forward by its distance" (T_near (AlecPolyline_hold [3, 31, 0] undefined [0, 35, 0])[1] [0, 40, 0])
AlecPolyline_reset()
AlecPolyline_send "0,0"
T_check "Length: needs a segment" ((AlecPolyline_send "l") != "")
AlecPolyline_reset()

-- the bar: open, docked at the bottom middle of the active viewport, Esc closes it
AlecPolyline_reset()
python.ExecuteFile (AlecTools_path "tools/create/polylineCaddy.py")
T_check "bar open" (AlecTools_caddyOpen == "Polyline")
python.Execute "
import AlecTools_caddy
from PySide6 import QtCore, QtGui, QtWidgets
c = [w for w in AlecTools_caddy.open_caddies() if w.section == 'Polyline'][0]
v = AlecTools_caddy.view_rect()
rt.PL_docked = abs(c.geometry().bottom() - v.bottom()) <= 1 and c.width() <= v.width() and abs(c.geometry().center().x() - v.center().x()) <= 1
rt.PL_menu = len([a for a in c.point_menu.actions() + c.point_menu.actions()[-1].menu().actions() if not a.isSeparator() and not a.menu()])
def key(k, t):
    QtWidgets.QApplication.sendEvent(c.input, QtGui.QKeyEvent(QtCore.QEvent.KeyPress, k, QtCore.Qt.NoModifier, t))
c.input.clear()
mode = str(rt.AlecPolyline_options.mode)
key(QtCore.Qt.Key_D, 'd')
rt.PL_instant = c.input.text() == '' and str(rt.AlecPolyline_options.mode) != mode
mode = str(rt.AlecPolyline_options.mode)
key(QtCore.Qt.Key_P, 'p')
key(QtCore.Qt.Key_D, 'd')
rt.PL_typed = c.input.text() == 'pd' and str(rt.AlecPolyline_options.mode) == mode
c.input.clear()
c.input.setFocus()
QtWidgets.QApplication.sendEvent(c.input, QtGui.QKeyEvent(QtCore.QEvent.KeyPress, QtCore.Qt.Key_Escape, QtCore.Qt.NoModifier))
"
T_check "bar docked at the bottom middle of the viewport" (PL_docked == true)
T_check "the Point menu: one entry per word" (PL_menu == AlecPolyline_words.count)
T_check "a key letter on an empty box acts at once" (PL_instant == true)
T_check "after a typed letter, a key letter is typed" (PL_typed == true)
T_check "Esc closes the bar" (AlecTools_caddyOpen == "")

T_end()
