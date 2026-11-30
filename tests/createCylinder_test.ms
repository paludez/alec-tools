-- Create Cylinder: its shape on the shared create tool (lib/shapes.ms, tested with Create Box): the Cylinder made, the flow
-- driven by direct calls in place of the mouse, the pivot places, the caddy's boxes and keys. The mouse itself is a hand check.
-- The UCS, the Create settings and the Cylinder segments of this session are put back at the end.

global CC_fails = #()
global CC_value = undefined
global CC_check = fn check label ok = (format "% %\n" (if ok then "PASS" else "FAIL") label; if not ok do append CC_fails label)
global CC_near = fn near a b = distance a b < 0.01
global CC_py = fn py code = (CC_value = undefined; python.Execute code; CC_value)
global CC_bounds = fn bounds n = nodeGetBoundingBox n (matrix3 1)
global CC_screen = fn screen p = (gw.setTransform (matrix3 1); local s = gw.wTransPoint p; [s.x, s.y])

fileIn (AlecTools_path "tools/create/createCylinder.ms")
global CC_saved = #(AlecTools_createUcs, AlecTools_recallSettings "Create" (AlecTools_CreateSettings()), deepCopy AlecCreateCylinder_segs)

python.Execute @"
import re
import AlecTools_caddy
from pymxs import runtime as rt
from PySide6 import QtCore, QtGui, QtWidgets

def cc_caddy():
    return next((c for c in AlecTools_caddy.open_caddies() if c.section == 'CreateCylinder'), None)

def cc_key(key, text, mods=QtCore.Qt.NoModifier):
    c = cc_caddy()
    QtWidgets.QApplication.sendEvent(c.lines[c.current], QtGui.QKeyEvent(QtCore.QEvent.KeyPress, key, mods, text))

def cc_icon():
    macro = open(rt.AlecTools_path('macros/Alec Tools-CreateCylinder.mcr')).read()
    rt.CC_value = QtCore.QFile.exists(re.search(r'iconName:\x22([^\x22]+)\x22', macro).group(1))
"

CC_check "macro icon exists" ((CC_py "cc_icon()") == true)

AlecTools_createShapes = AlecCreateCylinder_shapes()
AlecTools_createShape = AlecTools_createShapes[1]
AlecTools_createOptions = AlecTools_CreateSettings()
AlecTools_createUcs = matrix3 1
AlecTools_createReset()

-- the Cylinder made: parametric, sizes, place, negative height, pivots, segments
global CC_frame = transMatrix [10, 20, 0]
global CC_c = AlecTools_createMake CC_frame [10, 30, 0]
CC_check "make: a Cylinder" (classOf CC_c == Cylinder)
CC_check "make: sizes" (CC_c.radius == 10 and CC_c.height == 30)
CC_check "make: pivot at the base middle" (CC_near CC_c.pos [10, 20, 0])
global CC_bb = CC_bounds CC_c
CC_check "make: bounds" (CC_near CC_bb[1] [0, 10, 0] and CC_near CC_bb[2] [20, 30, 30])
delete CC_c
AlecTools_createPivot = [0.5, 0.5, 0.5]
CC_c = AlecTools_createMake CC_frame [10, 30, 0]
CC_bb = CC_bounds CC_c
CC_check "make center: pivot, bounds unchanged, still a Cylinder" (CC_near CC_c.pos [10, 20, 15] and CC_near CC_bb[1] [0, 10, 0] and CC_near CC_bb[2] [20, 30, 30] and classOf CC_c == Cylinder)
delete CC_c
AlecTools_createPivot = [0.5, 0.5, 0]
CC_c = AlecTools_createMake CC_frame [10, -30, 0]
CC_bb = CC_bounds CC_c
CC_check "make: negative height goes down" (CC_c.height == -30 and CC_near CC_bb[1] [0, 10, -30] and CC_near CC_bb[2] [20, 30, 0])
delete CC_c
AlecCreateCylinder_segs = #(2, 3, 12)
CC_c = AlecTools_createMake CC_frame [10, 10, 0]
CC_check "make: segments" (CC_c.heightsegs == 2 and CC_c.capsegs == 3 and CC_c.sides == 12)
delete CC_c
AlecCreateCylinder_segs = #(1, 1, 24)
CC_check "pivot places: 15 (center and 4 circle points on base, middle, top)" ((AlecTools_createShape.pivotFracs()).count == 15)

-- the flow: center, radius, height, Enter
AlecTools_createReset()
AlecTools_createRunning = true
global CC_count = objects.count
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createTrack [0, 0] [30, 40, 0] true
CC_check "radius from the mouse" (CC_near (AlecTools_createSizeNow()) [50, 0, 0])
AlecTools_createClick [0, 0] [30, 40, 0] true
CC_check "radius: height step" (AlecTools_createStep == #height)
AlecTools_createTrack [0, 0] [0, 0, 20] true
CC_check "height from the mouse" (CC_near (AlecTools_createSizeNow()) [50, 20, 0])
CC_check "drawing: hatch, circles, lines" ((AlecTools_createBuildOverlay()).lines.count > 100)
AlecTools_createClick [0, 0] [0, 0, 20] true
CC_check "height: defined, no cylinder yet" (AlecTools_createStep == #defined and objects.count == CC_count)
AlecTools_createSetPivot 3
AlecTools_createTrack (CC_screen [0, 0, 20]) [0, 0, 0] false
CC_check "V: top middle under the mouse" (AlecTools_createHoverPivot == [0.5, 0.5, 1])
AlecTools_createClick (CC_screen [0, 0, 20]) [0, 0, 0] false
CC_check "V: top middle picked: the origin there, the height goes down" (AlecTools_createPivot == [0.5, 0.5, 0] and CC_near AlecTools_createFrame.row4 [0, 0, 20] and (AlecTools_createSizeNow()).y == -20 and AlecTools_createSub == undefined)
AlecTools_createSetPivot 3
for t in #(#([50, 0, 0], [1, 0.5, 1]), #([0, -50, 20], [0.5, 0, 0]), #([-50, 0, 10], [0, 0.5, 0.5])) do
(
	AlecTools_createTrack (CC_screen t[1]) [0, 0, 0] false
	CC_check ("V: circle point under the mouse " + t[1] as string) (AlecTools_createHoverPivot == t[2])
)
AlecTools_createClick (CC_screen [50, 0, 0]) [0, 0, 0] false
CC_check "V: base circle point picked" (AlecTools_createPivot == [1, 0.5, 0])
AlecTools_createSetPivot 3
AlecTools_createClick (CC_screen [0, 0, 20]) [0, 0, 0] false
AlecTools_createEnter()
global CC_made = selection[1]
CC_check "Enter: Cylinder made, tool ends" (objects.count == CC_count + 1 and CC_made != undefined and classOf CC_made == Cylinder and not AlecTools_createRunning)
if CC_made != undefined do
(
	CC_check "cylinder sizes" (CC_made.radius == 50 and CC_made.height == -20)
	CC_check "cylinder pivot on top" (CC_near CC_made.pos [0, 0, 20])
	delete CC_made
)

-- typed radius, W: the height follows the diameter, the height step skipped
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createType 1 5
AlecTools_createClick [0, 0] [100, 0, 0] true
AlecTools_createToggleEven()
CC_check "W at the height step: defined, height = diameter" (AlecTools_createStep == #defined and CC_near (AlecTools_createSizeNow()) [5, 10, 0])
AlecTools_createEnter()
CC_made = selection[1]
CC_check "W: cylinder made" (CC_made != undefined and CC_made.radius == 5 and CC_made.height == 10)
if CC_made != undefined do delete CC_made

-- typed height: the radius goes straight to defined; measures
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createMeasure 3
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [0, 0, 7] true
CC_check "Alt+Z: the height" (AlecTools_createTyped[2] == 7)
AlecTools_createMeasure 1
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [8, 0, 0] true
CC_check "Alt+X: the distance is the radius" (AlecTools_createTyped[1] == 8)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [1, 0, 0] true
CC_check "typed height: radius goes straight to defined" (AlecTools_createStep == #defined and CC_near (AlecTools_createSizeNow()) [8, 7, 0])
AlecTools_createRightClick()
CC_made = selection[1]
CC_check "right click on the defined cylinder: made" (not AlecTools_createRunning and objects.count == CC_count + 1 and CC_made.height == 7)
if CC_made != undefined do delete CC_made

-- 2P (shown as a diameter, O): A and the second click are the ends of a diameter; A moves to the center
AlecTools_createReset()
AlecTools_createOptions.diameter = true
AlecTools_createOptions.baseMode = #twoP
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createTrack [0, 0] [0, 20, 0] true
CC_check "diameter: radius half the distance" (CC_near (AlecTools_createSizeNow()) [10, 0, 0])
CC_check "diameter: drawn around the middle, A kept" (CC_near (AlecTools_createBody()).row4 [0, 10, 0] and CC_near AlecTools_createFrame.row4 [0, 0, 0])
AlecTools_createClick [0, 0] [0, 20, 0] true
CC_check "diameter: A at the center after the click" (AlecTools_createStep == #height and CC_near AlecTools_createFrame.row4 [0, 10, 0] and AlecTools_createShift == [0, 0, 0])
AlecTools_createType 2 5
AlecTools_createEnter()
AlecTools_createEnter()
CC_made = selection[1]
CC_check "diameter: cylinder made on the diameter" (CC_made != undefined and CC_made.radius == 10 and CC_made.height == 5 and CC_near CC_made.pos [0, 10, 0])
if CC_made != undefined do delete CC_made
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createType 1 30
AlecTools_createTrack [0, 0] [-50, 0, 0] true
CC_check "typed diameter: radius 15 toward the mouse" (CC_near (AlecTools_createSizeNow()) [15, 0, 0] and CC_near (AlecTools_createBody()).row4 [-15, 0, 0])
CC_check "typed diameter: the box shows the diameter" ((AlecTools_createShape.fieldValues (AlecTools_createSizeNow()))[1] == 30)
AlecTools_createRightClick()

-- 2P changed to Center in the radius step: no shift left, the radius from A
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createTrack [0, 0] [20, 0, 0] true
AlecTools_createSetBase #center
CC_check "Center in the radius step: centered on A, radius 20" (AlecTools_createShift == [0, 0, 0] and CC_near (AlecTools_createBody()).row4 [0, 0, 0] and CC_near (AlecTools_createSizeNow()) [20, 0, 0])
AlecTools_createClick [0, 0] [20, 0, 0] true
CC_check "Center: A stays the center after the click" (CC_near AlecTools_createFrame.row4 [0, 0, 0])
AlecTools_createType 2 -10
CC_check "H typed negative goes down" (CC_near (AlecTools_createSizeNow()) [20, -10, 0])
AlecTools_createRightClick()
AlecTools_createOptions.diameter = false

-- the circle through 3 points
global CC_c3 = AlecTools_circle3P [0, 0, 0] [10, 0, 0] [0, 10, 10]
CC_check "circle3P: center, radius, normal" (CC_c3 != undefined and CC_near CC_c3[1] [5, 5, 5] and abs (CC_c3[2] - sqrt 75) < 0.001 and CC_near CC_c3[3] (normalize [0, -1, 1]))
CC_check "circle3P: none on one line" (AlecTools_circle3P [0, 0, 0] [10, 0, 0] [25, 0, 0] == undefined)

-- 3P: A and 2 more points, the cylinder in their plane
AlecTools_createReset()
AlecTools_createOptions.baseMode = #threeP
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createEnter()
CC_check "3P: Enter before the points does nothing" (AlecTools_createStep == #base)
AlecTools_createSetPivot 1
CC_check "3P: no pivot before the 3 points" (not AlecTools_createByPivot)
AlecTools_createTrack [0, 0] [20, 0, 0] true
CC_check "3P, 2 points: the circle on their diameter" (CC_near (AlecTools_createSizeNow()) [10, 0, 0] and CC_near (AlecTools_createBody()).row4 [10, 0, 0])
AlecTools_createClick [0, 0] [10, 0, 0] true
CC_check "3P: second point taken" (AlecTools_createStep == #base and AlecTools_createBasePoints.count == 1)
AlecTools_createTrack [0, 0] [25, 0, 0] true
CC_check "3P: on one line, no circle" ((AlecTools_createSizeNow()).x == 0)
AlecTools_createClick [0, 0] [25, 0, 0] true
CC_check "3P: a click on one line is not taken" (AlecTools_createStep == #base)
AlecTools_createTrack [0, 0] [0, 10, 10] true
CC_check "3P: the circle through the 3, in their plane" (abs ((AlecTools_createSizeNow()).x - sqrt 75) < 0.001 and CC_near (AlecTools_createBody()).row4 [5, 5, 5] and CC_near (AlecTools_createBody()).row3 (normalize [0, -1, 1]))
CC_check "3P: drawn with its points" ((AlecTools_createBuildOverlay()).points.count >= 2)
AlecTools_createClick [0, 0] [0, 10, 10] true
CC_check "3P: A at the center, height step" (AlecTools_createStep == #height and CC_near AlecTools_createFrame.row4 [5, 5, 5] and AlecTools_createBasePoints.count == 0 and AlecTools_createCircle == undefined)
AlecTools_createType 2 5
AlecTools_createEnter()
AlecTools_createEnter()
CC_made = selection[1]
CC_check "3P: cylinder made in the plane" (CC_made != undefined and abs (CC_made.radius - sqrt 75) < 0.001 and CC_near CC_made.pos [5, 5, 5] and CC_near (normalize CC_made.transform.row3) (normalize [0, -1, 1]))
if CC_made != undefined do delete CC_made
AlecTools_createOptions.baseMode = #center

-- tangent circles: the X and Y axes, 2 parallel lines, a 3-4-5 triangle
global CC_lx = AlecTools_lineEq [0, 0, 0] [10, 0, 0]
global CC_ly = AlecTools_lineEq [0, 0, 0] [0, 10, 0]
global CC_t = AlecTools_circleTanTwo CC_lx CC_ly [3, 5, 0] undefined
CC_check "TTR from the mouse: on the bisector" (CC_t != undefined and CC_near CC_t[1] [4, 4, 0] and abs (CC_t[2] - 4) < 0.001)
CC_t = AlecTools_circleTanTwo CC_lx CC_ly [3, 5, 0] 2
CC_check "TTR typed 2: in the mouse's corner" (CC_t != undefined and CC_near CC_t[1] [2, 2, 0] and CC_t[2] == 2)
CC_t = AlecTools_circleTanTwo CC_lx CC_ly [-3, 5, 0] 2
CC_check "TTR typed 2: the other corner" (CC_t != undefined and CC_near CC_t[1] [-2, 2, 0])
CC_t = AlecTools_circleTanTwo CC_lx (AlecTools_lineEq [0, 10, 0] [10, 10, 0]) [7, 3, 0] 2
CC_check "TTR parallel: half the gap, the mouse slides it" (CC_t != undefined and CC_near CC_t[1] [7, 5, 0] and abs (CC_t[2] - 5) < 0.001)
global CC_hyp = AlecTools_lineEq [4, 0, 0] [0, 3, 0]
CC_t = AlecTools_circleTanThree CC_lx CC_ly CC_hyp [1.2, 0.8, 0]
CC_check "TTT: the incircle of 3-4-5" (CC_t != undefined and CC_near CC_t[1] [1, 1, 0] and abs (CC_t[2] - 1) < 0.001)
CC_t = AlecTools_circleTanThree CC_lx CC_ly CC_hyp [6, 6, 0]
CC_check "TTT: the escribed circle the mouse is in" (CC_t != undefined and CC_near CC_t[1] [6, 6, 0] and abs (CC_t[2] - 6) < 0.001)

-- TTR: 2 lines of 2 clicks (no edge under the mouse in an empty scene), the radius from the mouse, then typed
global CC_lines2 = fn lines2 =
(
	for p in #([0, 0, 0], [10, 0, 0], [0, 0, 0], [0, 10, 0]) do AlecTools_createClick [0, 0] p true
)
AlecTools_createReset()
AlecTools_createOptions.baseMode = #ttr
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
CC_check "TTR: the first point of a line" (AlecTools_createStep == #corner and AlecTools_createLinePoint != undefined)
AlecTools_createRightClick()
CC_check "TTR: right click drops it, the tool goes on" (AlecTools_createRunning and AlecTools_createLinePoint == undefined)
AlecTools_createPickMid()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [4, 0, 0] true
CC_check "TTR: no origin from M" (AlecTools_createStep == #corner)
CC_lines2()
CC_check "TTR: 2 lines, base step" (AlecTools_createStep == #base and AlecTools_createLines.count == 2)
AlecTools_createTrack [0, 0] [3, 5, 0] true
CC_check "TTR: radius from the mouse" (CC_near (AlecTools_createSizeNow()) [4, 0, 0] and CC_near (AlecTools_createBody()).row4 [4, 4, 0])
CC_check "TTR: the lines drawn" ((AlecTools_createBuildOverlay()).lines.count > 50)
AlecTools_createSetPivot 2
CC_check "TTR: no pivot before the circle" (not AlecTools_createByPivot)
AlecTools_createType 1 2
CC_check "TTR: typed radius in the mouse's corner" (CC_near (AlecTools_createSizeNow()) [2, 0, 0] and CC_near (AlecTools_createBody()).row4 [2, 2, 0])
AlecTools_createType 1 undefined
AlecTools_createClick [0, 0] [3, 5, 0] true
CC_check "TTR: the circle set, height step" (AlecTools_createStep == #height and CC_near AlecTools_createFrame.row4 [4, 4, 0] and AlecTools_createLines.count == 0)
AlecTools_createType 2 5
AlecTools_createEnter()
AlecTools_createEnter()
CC_made = selection[1]
CC_check "TTR: cylinder made" (CC_made != undefined and abs (CC_made.radius - 4) < 0.001 and CC_near CC_made.pos [4, 4, 0])
if CC_made != undefined do delete CC_made

-- TTT on a Circle, then T back to Center starts again
AlecTools_createShape = AlecTools_createShapes[3]
AlecTools_createReset()
AlecTools_createOptions.baseMode = #ttt
AlecTools_createRunning = true
CC_lines2()
CC_check "TTT: 2 lines, still picking" (AlecTools_createStep == #corner and AlecTools_createLines.count == 2)
AlecTools_createClick [0, 0] [4, 0, 0] true
AlecTools_createClick [0, 0] [0, 3, 0] true
AlecTools_createTrack [0, 0] [1.2, 0.8, 0] true
CC_check "TTT: the incircle" (CC_near (AlecTools_createSizeNow()) [1, 0, 0] and CC_near (AlecTools_createBody()).row4 [1, 1, 0])
AlecTools_createClick [0, 0] [1.2, 0.8, 0] true
AlecTools_createEnter()
CC_made = selection[1]
CC_check "TTT: circle made" (CC_made != undefined and classOf CC_made == Circle and abs (CC_made.radius - 1) < 0.001 and CC_near CC_made.pos [1, 1, 0])
if CC_made != undefined do delete CC_made
AlecTools_createReset()
AlecTools_createRunning = true
CC_lines2()
AlecTools_createSetBase #center
CC_check "TTT to Center in the base step: back to the origin step" (AlecTools_createStep == #corner and AlecTools_createLines.count == 0 and AlecTools_createFrame == undefined)
AlecTools_createCancel()
AlecTools_createShape = AlecTools_createShapes[1]
AlecTools_createOptions.baseMode = #center

-- lines under the mouse: an edge of Editable Poly and of an Edit Poly modifier, straight spline segments
global CC_edgeAt = fn edgeAt node =
(
	select node
	max zoomext sel
	clearSelection()
	completeRedraw()
	AlecTools_freePick()
	local e = AlecTools_lineAt (CC_screen [0, -19.9, 20]) 10
	e != undefined and ((CC_near e[1] [-20, -20, 20] and CC_near e[2] [20, -20, 20]) or (CC_near e[2] [-20, -20, 20] and CC_near e[1] [20, -20, 20]))
)
global CC_box = Box length:40 width:40 height:20
convertToPoly CC_box
CC_check "edge under the mouse: Editable Poly" (CC_edgeAt CC_box)
CC_check "far from an edge: none" (AlecTools_lineAt (CC_screen [0, 0, 20]) 10 == undefined)
delete CC_box
CC_box = Box length:40 width:40 height:20
addModifier CC_box (Edit_Poly())
CC_check "edge under the mouse: Edit Poly modifier" (CC_edgeAt CC_box)
delete CC_box
global CC_sp = SplineShape()
addNewSpline CC_sp
addKnot CC_sp 1 #corner #line [0, 0, 0]
addKnot CC_sp 1 #corner #line [30, 0, 0]
addKnot CC_sp 1 #smooth #curve [30, 20, 0]
addKnot CC_sp 1 #smooth #curve [0, 40, 0]
addKnot CC_sp 1 #smooth #curve [-20, 10, 0]
updateShape CC_sp
move CC_sp [0, 0, 5]
AlecTools_freePick()
global CC_segs = AlecTools_splineLines()
CC_check "spline: the straight segments, world" (CC_segs.count == 2 and CC_near CC_segs[1][1] [0, 0, 5] and CC_near CC_segs[1][2] [30, 0, 5] and CC_near CC_segs[2][2] [30, 20, 5])
delete CC_sp
AlecTools_freePick()

-- a picked side point is the origin: the cylinder stays, a typed radius grows from it
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [10, 0, 0] true
AlecTools_createClick [0, 0] [10, 0, 20] true
AlecTools_createAnchor [1, 0.5, 0]
CC_check "side picked: A on it, the cylinder stays" (CC_near AlecTools_createFrame.row4 [10, 0, 0] and CC_near (AlecTools_createBody()).row4 [0, 0, 0])
AlecTools_createType 1 5
CC_check "side origin: typed radius grows from it" (CC_near (AlecTools_createBody()).row4 [5, 0, 0])
AlecTools_createType 1 undefined
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createAnchor [1, 0.5, 0]
AlecTools_createTrack [0, 0] [-20, 0, 0] true
CC_check "side origin before the base: the mouse gives the diameter" (CC_near (AlecTools_createSizeNow()) [10, 0, 0] and CC_near (AlecTools_createBody()).row4 [-10, 0, 0])
AlecTools_createClick [0, 0] [-20, 0, 0] true
CC_check "side origin: A stays on the side after the click" (AlecTools_createStep == #height and CC_near AlecTools_createFrame.row4 [0, 0, 0])
AlecTools_createCancel()

-- the caddy and its keys
AlecTools_createReset()
AlecTools_runPython "create/createCylinderCaddy.py"
AlecTools_createRunning = true
CC_check "caddy open" (AlecTools_caddyOpen == "CreateCylinder")
CC_check "caddy: 2 size boxes, 3 segment boxes, W and no H" ((CC_py "c = cc_caddy(); rt.CC_value = len(c.lines) == 5 and 'W' in c.chips and 'H' not in c.chips and c.chips['Cylinder'].isChecked()") == true)
CC_check "caddy: sides shown" ((CC_py "rt.CC_value = cc_caddy().lines[4].text()") == "24")
CC_py "cc_key(QtCore.Qt.Key_D, '', QtCore.Qt.AltModifier)"
CC_check "Alt+D: from R to H" ((CC_py "rt.CC_value = cc_caddy().current") == 1)
CC_py "cc_key(QtCore.Qt.Key_D, '', QtCore.Qt.AltModifier)"
CC_check "Alt+D: from H back to R, no UCS pick" ((CC_py "rt.CC_value = cc_caddy().current") == 0 and AlecTools_createSub == undefined)
CC_py "cc_caddy().go_to(4); cc_key(QtCore.Qt.Key_D, '', QtCore.Qt.AltModifier)"
CC_check "Alt+D: from a segments box to R" ((CC_py "rt.CC_value = cc_caddy().current") == 0)
CC_py "cc_key(QtCore.Qt.Key_1, '1'); cc_key(QtCore.Qt.Key_2, '2')"
CC_check "typed 12 in R" (AlecTools_createTyped[1] == 12)
CC_py "cc_key(QtCore.Qt.Key_O, 'o')"
CC_check "O: 12 becomes a diameter of 24, the box is D" (AlecTools_createOptions.diameter and AlecTools_createTyped[1] == 24 and (CC_py "c = cc_caddy(); rt.CC_value = c.lines[0].text() == '24' and c.letters[0][0].text() == 'D' and c.chips['O'].isChecked()") == true)
CC_py "cc_key(QtCore.Qt.Key_O, 'o')"
CC_check "O again: radius 12, the box is R" (not AlecTools_createOptions.diameter and AlecTools_createTyped[1] == 12 and (CC_py "rt.CC_value = cc_caddy().letters[0][0].text()") == "R")
CC_check "Base: Center lit" ((CC_py "c = cc_caddy(); rt.CC_value = c.chips['Center'].isChecked() and not c.chips['2P'].isChecked()") == true)
CC_py "cc_key(QtCore.Qt.Key_T, 't')"
CC_check "T: 2P, its chip lit" (AlecTools_createOptions.baseMode == #twoP and (CC_py "c = cc_caddy(); rt.CC_value = c.chips['2P'].isChecked() and not c.chips['Center'].isChecked()") == true)
CC_py "cc_key(QtCore.Qt.Key_T, 't'); cc_key(QtCore.Qt.Key_T, 't')"
CC_check "T twice more: TTR, its chip lit" (AlecTools_createOptions.baseMode == #ttr and (CC_py "rt.CC_value = cc_caddy().chips['TTR'].isChecked()") == true)
CC_py "cc_key(QtCore.Qt.Key_T, 't'); cc_key(QtCore.Qt.Key_T, 't')"
CC_check "T twice more: TTT, then Center" (AlecTools_createOptions.baseMode == #center)
CC_py "cc_caddy().chips['3P'].click()"
CC_check "3P chip click: 3P" (AlecTools_createOptions.baseMode == #threeP and (CC_py "rt.CC_value = cc_caddy().chips['3P'].isChecked()") == true)
AlecTools_createSetBase #center
CC_py "c = cc_caddy(); c.lines[4].setText('')"
CC_check "sides: empty is the default" (AlecCreateCylinder_segs[3] == 24)
CC_py "cc_caddy().reset_field(4)"
CC_check "sides: right click = the default" ((CC_py "rt.CC_value = cc_caddy().lines[4].text()") == "24")
CC_py "c = cc_caddy(); c.lines[4].setText('1')"
CC_check "sides: at least 3" (AlecCreateCylinder_segs[3] == 3)
CC_py "c = cc_caddy(); c.go_to(0); c.reset_field(4)"
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [5, 0, 0] true
CC_check "height step: H takes the keys" ((CC_py "rt.CC_value = cc_caddy().current") == 1)
CC_py "cc_key(QtCore.Qt.Key_Escape, '')"
CC_check "Esc closes, no cylinder" (AlecTools_caddyOpen == "" and AlecTools_createRunning == false and objects.count == CC_count)

-- the Circle type, and the types changed from the caddy with the radius kept
AlecTools_createShape = AlecTools_createShapes[3]
AlecCreateCircle_segs = #(6)
AlecTools_createReset()
CC_c = AlecTools_createMake CC_frame [10, 0, 0]
CC_check "make: a Circle, radius, steps, centered" (classOf CC_c == Circle and CC_c.radius == 10 and CC_c.steps == 6 and CC_near CC_c.pos [10, 20, 0])
delete CC_c
CC_check "circle pivot places: 5" ((AlecTools_createShape.pivotFracs()).count == 5)
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [6, 8, 0] true
CC_check "circle: the 2nd click defines it" (AlecTools_createStep == #defined and objects.count == CC_count and (AlecTools_createBuildOverlay()).lines.count > 50)
AlecTools_createEnter()
CC_made = selection[1]
CC_check "circle made" (CC_made != undefined and classOf CC_made == Circle and CC_made.radius == 10)
if CC_made != undefined do delete CC_made
AlecTools_createReset()
AlecTools_createOptions.baseMode = #threeP
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [10, 0, 0] true
AlecTools_createClick [0, 0] [0, 10, 10] true
CC_check "circle 3P: the 3rd point defines it" (AlecTools_createStep == #defined)
AlecTools_createEnter()
CC_made = selection[1]
CC_check "circle 3P made in the plane" (CC_made != undefined and classOf CC_made == Circle and abs (CC_made.radius - sqrt 75) < 0.001 and CC_near CC_made.pos [5, 5, 5])
if CC_made != undefined do delete CC_made
AlecTools_createOptions.baseMode = #center

AlecTools_createShape = AlecTools_createShapes[1]
AlecTools_createReset()
AlecTools_runPython "create/createCylinderCaddy.py"
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
CC_py "cc_caddy().lines[0].setText('9')"
CC_py "cc_key(QtCore.Qt.Key_E, 'e')"
CC_check "E: Sphere, radius kept, its caddy" (AlecTools_createShape.name == "Sphere" and AlecTools_createTyped[1] == 9 and (CC_py "c = cc_caddy(); rt.CC_value = len(c.lines) == 2 and c.lines[0].text() == '9' and 'H' in c.chips") == true)
CC_py "cc_key(QtCore.Qt.Key_E, 'e')"
CC_check "E: Circle, steps, no H or W, C and V" (AlecTools_createShape.name == "Circle" and (CC_py "c = cc_caddy(); rt.CC_value = len(c.lines) == 2 and c.lines[1].text() == '6' and 'H' not in c.chips and 'W' not in c.chips and 'B' not in c.chips") == true)
CC_py "cc_key(QtCore.Qt.Key_E, 'e')"
CC_check "E: Cylinder again, the tool still on" (AlecTools_createShape.name == "Cylinder" and AlecTools_createRunning and AlecTools_createStep == #base)
CC_py "cc_key(QtCore.Qt.Key_Escape, '')"
CC_check "Esc after type changes: closed" (AlecTools_caddyOpen == "" and not AlecTools_createRunning and objects.count == CC_count)

AlecTools_closeCaddy()
AlecTools_createUcs = CC_saved[1]
AlecTools_createOptions = CC_saved[2]
AlecTools_rememberSettings "Create" CC_saved[2]
AlecCreateCylinder_segs = CC_saved[3]
format "failures: %\n" CC_fails.count
for f in CC_fails do format "FAIL %\n" f
