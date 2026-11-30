-- Create Box: the math, the box state driven by direct calls in place of the mouse, the caddy's keys, and real runs with a timer
-- in place of the mouse. The mouse itself, snaps, AutoGrid on a real face and the caddy keeping the keyboard are hand checks.
-- The UCS, the Create settings and the Box segments of this session are put back at the end.

global CB_fails = #()
global CB_value = undefined
global CB_check = fn check label ok = (format "% %\n" (if ok then "PASS" else "FAIL") label; if not ok do append CB_fails label)
global CB_near = fn near a b = distance a b < 0.01
global CB_py = fn py code = (CB_value = undefined; python.Execute code; CB_value)
global CB_bounds = fn bounds n m = nodeGetBoundingBox n m
global CB_screen = fn screen p = (gw.setTransform (matrix3 1); local s = gw.wTransPoint p; [s.x, s.y])
-- the object the state would make has these world bounds
global CB_spans = fn spans lo hi =
(
	local n = AlecTools_createMake (AlecTools_createBody()) (AlecTools_createSizeNow())
	local bb = nodeGetBoundingBox n (matrix3 1)
	delete n
	distance bb[1] lo < 0.01 and distance bb[2] hi < 0.01
)

fileIn (AlecTools_path "tools/create/createBox.ms")
global CB_saved = #(AlecTools_createUcs, AlecTools_recallSettings "Create" (AlecTools_CreateSettings()), deepCopy AlecCreateBox_segs)

python.Execute @"
import re
import AlecTools_caddy
from pymxs import runtime as rt
from PySide6 import QtCore, QtGui, QtWidgets

def cb_caddy():
    return next((c for c in AlecTools_caddy.open_caddies() if c.section == 'CreateBox'), None)

def cb_key(key, text, mods=QtCore.Qt.NoModifier):
    c = cb_caddy()
    QtWidgets.QApplication.sendEvent(c.lines[c.current], QtGui.QKeyEvent(QtCore.QEvent.KeyPress, key, mods, text))

def cb_icon():
    macro = open(rt.AlecTools_path('macros/Alec Tools-CreateBox.mcr')).read()
    rt.CB_value = QtCore.QFile.exists(re.search(r'iconName:\x22([^\x22]+)\x22', macro).group(1))

# the shortcuts read from a hotkey file holding one for Create Sphere and one for Move
def cb_hotkeys():
    import os, tempfile
    path = os.path.join(tempfile.gettempdir(), 'cb_hotkeys.hsx')
    with open(path, 'w') as f:
        f.write('<ADSK_HOTKEYS><Assign_Hotkey Id=\x22647394-CreateSphere`Alec Tools\x22 Shortcut=\x22Alt+S\x22/>'
                '<Assign_Hotkey Id=\x22647394-Grab`Alec Tools\x22 Shortcut=\x22Alt+G\x22/></ADSK_HOTKEYS>')
    found = AlecTools_caddy.shortcuts_in(path)
    os.remove(path)
    rt.CB_value = sorted(found) == ['CreateSphere', 'Move']

cb_timer = QtCore.QTimer()
cb_timer.setInterval(100)
cb_timer.timeout.connect(lambda: rt.CB_tick())
"

-- facts the tool relies on
CB_check "snapMode.hit, snapMode.display exist" (isProperty snapMode #hit and isProperty snapMode #display)
CB_check "getCPTM gives a matrix" (classOf (getCPTM()) == Matrix3)
CB_check "macro icon exists" ((CB_py "cb_icon()") == true)
global CB_ray = mapScreenToWorldRay (CB_screen [30, -20, 10])
CB_check "screen point of a world point is where the mouse ray goes" (length (cross CB_ray.dir ([30, -20, 10] - CB_ray.pos)) < 1)

-- axes: the picked one exact, all three unit, perpendicular, right-handed
global CB_axes0 = #([1, 0, 0], [0, 1, 0], [0, 0, 1])
for i = 1 to 3 do for d in #([1, 1, 0], [0, 0, 1], [1, 0, 0], [0.3, -2, 5]) do
(
	local a = AlecTools_createWithAxis CB_axes0 i d
	local tl = "withAxis " + i as string + " " + d as string
	CB_check (tl + " picked axis exact") (CB_near a[i] (normalize d))
	CB_check (tl + " orthonormal") (abs (dot a[1] a[2]) < 1e-4 and abs (dot a[2] a[3]) < 1e-4 and abs (dot a[1] a[3]) < 1e-4 and abs (length a[1] - 1) < 1e-4 and abs (length a[2] - 1) < 1e-4)
	CB_check (tl + " right-handed") (CB_near (cross a[1] a[2]) a[3])
)

AlecTools_createShapes = AlecCreateBox_shapes()
AlecTools_createShape = AlecTools_createShapes[1]
CB_check "pivot places: 9 on each of 3 levels" ((AlecTools_createShape.pivotFracs()).count == 27 and findItem (AlecTools_createShape.pivotFracs()) [0.5, 0.5, 0.5] > 0)
CB_check "pivot places: a Plane has no center" (findItem (AlecTools_createShapes[2].pivotFracs()) [0.5, 0.5, 0.5] == 0)
AlecTools_createReset()

-- the Box made: parametric, sizes, place, negative directions, pivots
global CB_frame = matrix3 [1, 0, 0] [0, 1, 0] [0, 0, 1] [10, 20, 0]
global CB_b = AlecTools_createMake CB_frame [-30, 40, -10]
CB_check "make: a Box" (classOf CB_b == Box)
CB_check "make: sizes" (CB_b.width == 30 and CB_b.length == 40 and CB_b.height == -10)
CB_check "make: pivot at the base middle" (CB_near CB_b.pos [-5, 40, 0])
global CB_bb = CB_bounds CB_b (matrix3 1)
CB_check "make: bounds" (CB_near CB_bb[1] [-20, 20, -10] and CB_near CB_bb[2] [10, 60, 0])
delete CB_b
AlecTools_createPivot = [0.5, 0.5, 0.5]
CB_b = AlecTools_createMake CB_frame [-30, 40, -10]
CB_check "make center: pivot, still a Box" (CB_near CB_b.pos [-5, 40, -5] and classOf CB_b == Box)
CB_bb = CB_bounds CB_b (matrix3 1)
CB_check "make center: bounds unchanged" (CB_near CB_bb[1] [-20, 20, -10] and CB_near CB_bb[2] [10, 60, 0])
delete CB_b
global CB_axesR = AlecTools_createWithAxis CB_axes0 1 [1, 1, 0.5]
global CB_frameR = matrix3 CB_axesR[1] CB_axesR[2] CB_axesR[3] [5, 5, 5]
AlecTools_createPivot = [1, 1, 1]
CB_b = AlecTools_createMake CB_frameR [30, -40, 10]
CB_bb = CB_bounds CB_b CB_frameR
CB_check "make rotated: bounds in its frame" (CB_near CB_bb[1] [0, -40, 0] and CB_near CB_bb[2] [30, 0, 10])
CB_check "make rotated: pivot at the corner" (CB_near CB_b.pos ([30, -40, 10] * CB_frameR))
CB_check "make rotated: axes" (CB_near CB_b.transform.row1 CB_axesR[1] and CB_near CB_b.transform.row3 CB_axesR[3])
delete CB_b
AlecCreateBox_segs = #(2, 3, 4)
AlecTools_createPivot = [0.5, 0.5, 0]
CB_b = AlecTools_createMake CB_frame [10, 10, 10]
CB_check "make: segments" (CB_b.widthsegs == 2 and CB_b.lengthsegs == 3 and CB_b.heightsegs == 4)
delete CB_b
AlecCreateBox_segs = #(1, 1, 1)

-- the mouse on the plane, the height
global CB_plane = matrix3 [1, 0, 0] [0, 1, 0] [0, 0, 1] [0, 0, 10]
global CB_p = AlecTools_createPlanePoint CB_plane ((getViewSize()) / 2) [0, 0, 0] false
CB_check "planePoint: ray meets the plane" (abs (CB_p.z - 10) < 0.01)
CB_check "planePoint: snapped point moved onto it" (CB_near (AlecTools_createPlanePoint CB_plane [0, 0] [5, 5, 30] true) [5, 5, 10])
CB_check "heightAt: snapped" (abs ((AlecTools_createHeightAt CB_plane [10, 10, 0] [0, 0] [0, 0, 25] true) - 15) < 0.01)

-- the flow, with direct calls in place of the mouse
AlecTools_createOptions = AlecTools_CreateSettings()
AlecTools_createUcs = matrix3 1
AlecTools_createReset()
AlecTools_createRunning = true
global CB_count = objects.count
AlecTools_createSetPivot 2
CB_check "pivot before A: refused" (AlecTools_createPivot == [0.5, 0.5, 0] and AlecTools_createSub == undefined)
AlecTools_createClick [0, 0] [0, 0, 0] true
CB_check "A: base step" (AlecTools_createStep == #base and CB_near AlecTools_createFrame.row4 [0, 0, 0])
AlecTools_createType 1 30
AlecTools_createTrack [0, 0] [-100, 50, 0] true
CB_check "typed X follows the mouse side" (CB_near (AlecTools_createSizeNow()) [-30, 50, 0])
AlecTools_createClick [0, 0] [-100, 50, 0] true
CB_check "B: height step" (AlecTools_createStep == #height)
AlecTools_createType 3 20
AlecTools_createEnter()
CB_check "Enter: defined, no box yet" (AlecTools_createStep == #defined and objects.count == CB_count)
AlecTools_createType 1 40
CB_check "X changed after the box is defined" (CB_near (AlecTools_createSizeNow()) [-40, 50, 20])
AlecTools_createSetPivot 2
CB_check "C: pivot center" (AlecTools_createPivot == [0.5, 0.5, 0.5])
AlecTools_createPickAxis 1
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [0, 10, 0] true
CB_check "X axis changed on the defined box" (AlecTools_createStep == #defined and AlecTools_createSub == undefined and CB_near AlecTools_createFrame.row1 [0, 1, 0])
CB_check "axis pick changed the UCS" (CB_near AlecTools_createUcs.row1 [0, 1, 0])
AlecTools_createResetUcs()
CB_check "R: UCS back to world, the box too" (AlecTools_createUcs == matrix3 1 and CB_near AlecTools_createFrame.row1 [1, 0, 0])
AlecTools_createClick (CB_screen ([-20, 25, 10] * AlecTools_createFrame)) [0, 0, 0] false
CB_check "click on the box: still editing" (AlecTools_createStep == #defined and objects.count == CB_count)
AlecTools_createClick [2, 2] [0, 0, 0] false
CB_check "a left click outside it: still editing" (AlecTools_createStep == #defined and objects.count == CB_count and AlecTools_createRunning)
AlecTools_createRightClick()
global CB_made = selection[1]
CB_check "right click on the defined box: made, tool ends" (objects.count == CB_count + 1 and CB_made != undefined and classOf CB_made == Box and not AlecTools_createRunning)
if CB_made != undefined do
(
	CB_check "box sizes" (CB_made.width == 40 and CB_made.length == 50 and CB_made.height == 20)
	CB_check "box pivot at its center" (CB_near CB_made.pos [-20, 25, 10])
	CB_bb = CB_bounds CB_made (matrix3 1)
	CB_check "box place" (CB_near CB_bb[1] [-40, 0, 0] and CB_near CB_bb[2] [0, 50, 20])
	delete CB_made
)

AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createType 3 15
AlecTools_createClick [0, 0] [40, 30, 0] true
CB_check "typed Z: B goes straight to defined" (AlecTools_createStep == #defined)
AlecTools_createEnter()
CB_made = selection[1]
CB_check "Enter on the defined box makes it" (CB_made != undefined and CB_made.height == 15 and CB_made.width == 40 and not AlecTools_createRunning)
if CB_made != undefined do delete CB_made

AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createToggleEven()
AlecTools_createClick [0, 0] [40, 30, 0] true
CB_check "cube: B goes straight to defined, all sides X" (AlecTools_createStep == #defined and CB_near (AlecTools_createSizeNow()) [40, 40, 40])
AlecTools_createShape = AlecTools_createShapes[2]
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
CB_check "plane: B goes straight to defined" (AlecTools_createStep == #defined)
AlecTools_createEnter()
CB_made = selection[1]
CB_check "plane: a Plane made" (CB_made != undefined and classOf CB_made == Plane and CB_made.width == 40 and CB_made.length == 30 and CB_near CB_made.pos [20, 15, 0])
if CB_made != undefined do delete CB_made
AlecTools_createShape = AlecTools_createShapes[1]

-- T: the origin is the middle of the base
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createToggleCenter()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [20, 10, 0] true
AlecTools_createClick [0, 0] [20, 10, 5] true
AlecTools_createEnter()
CB_made = selection[1]
CB_check "T: box from the middle of its base" (CB_made != undefined and CB_made.width == 40 and CB_made.length == 20 and CB_made.height == 5 and CB_near CB_made.pos [0, 0, 0])
if CB_made != undefined do delete CB_made
AlecTools_createToggleCenter()

-- N: made, and the next one started with the same pivot and toggles
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createAndNext()
CB_check "N before the sizes are set: nothing" (AlecTools_createStep == #base and objects.count == CB_count)
AlecTools_createType 3 10
AlecTools_createClick [0, 0] [20, 10, 0] true
AlecTools_createSetPivot 2
AlecTools_createAndNext()
CB_made = selection[1]
CB_check "N: made, the tool goes on from the origin" (objects.count == CB_count + 1 and CB_made != undefined and AlecTools_createRunning and AlecTools_createStep == #corner)
CB_check "N: typed sizes cleared, pivot kept" (AlecTools_createTyped[3] == undefined and AlecTools_createPivot == [0.5, 0.5, 0.5])
if CB_made != undefined do delete CB_made
AlecTools_createCancel()

AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createMoveA()
AlecTools_createTrack [0, 0] [10, 0, 0] true
CB_check "move origin: a line from the origin to the mouse" ((for l in (AlecTools_createBuildOverlay()).lines where CB_near l[1] [0, 0, 0] and CB_near l[2] [10, 0, 0] collect l).count == 1)
AlecTools_createReset()

AlecTools_createReset()
AlecTools_createRunning = true
snapMode.active = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createClick [0, 0] [40, 30, 25] true
AlecTools_createSetPivot 3
CB_check "V: pivot pick, snaps off" (AlecTools_createSub == #pivot and snapMode.active == false)
AlecTools_createTrack (CB_screen [20, 0, 0]) [20, 0, 0] true
CB_check "V: edge middle under the mouse" (AlecTools_createHoverPivot == [0.5, 0, 0])
AlecTools_createClick (CB_screen [40, 30, 0]) [40, 30, 0] true
CB_check "V: far corner picked: the origin there, snaps back" (AlecTools_createPivot == [0, 0, 0] and CB_near AlecTools_createFrame.row4 [40, 30, 0] and AlecTools_createSub == undefined and snapMode.active == true)
AlecTools_createEnter()
CB_made = selection[1]
CB_check "picked pivot on the box made" (CB_made != undefined and CB_near CB_made.pos [40, 30, 0])
if CB_made != undefined do delete CB_made

AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createMeasure 2
CB_check "measure before A" (AlecTools_createSub == #measure and AlecTools_createSubAxis == 2)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [0, 30, 40] true
CB_check "measure: distance becomes the Y size" (AlecTools_createStep == #corner and AlecTools_createSub == undefined and AlecTools_createTyped[2] == 50)
AlecTools_createPickAxis 3
AlecTools_createRightClick()
CB_check "right click in a pick: back" (AlecTools_createSub == undefined and AlecTools_createRunning)
AlecTools_createRightClick()
CB_check "right click: cancel" (not AlecTools_createRunning)

-- no size of 0 is made; a skipped height step comes back; typed sizes before the origin and negative ones
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
CB_check "height 0 clicked: still the height step" (AlecTools_createStep == #height)
AlecTools_createToggleEven()
AlecTools_createToggleEven()
CB_check "W on and off at the height step: the height step again" (AlecTools_createStep == #height)
AlecTools_createType 3 10
AlecTools_createEnter()
AlecTools_createType 3 undefined
CB_check "typed height cleared on the defined box: the height step again" (AlecTools_createStep == #height)
AlecTools_createType 3 10
AlecTools_createEnter()
AlecTools_createType 1 0
AlecTools_createEnter()
CB_check "X typed 0: Enter makes nothing" (AlecTools_createRunning and objects.count == CB_count)
AlecTools_createRightClick()
CB_check "X typed 0: right click makes nothing" (AlecTools_createRunning and objects.count == CB_count)
AlecTools_createCancel()
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createType 1 25
AlecTools_createType 2 15
AlecTools_createType 3 -20
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [-5, -5, 0] true
CB_check "sizes typed before the origin; Z typed negative goes down" (AlecTools_createStep == #defined and CB_near (AlecTools_createSizeNow()) [-25, -15, -20])
AlecTools_createCancel()

-- a rotated UCS: the pivot picked under the mouse
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createUcs = rotateZMatrix 45
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] ([40, 30, 0] * AlecTools_createUcs) true
AlecTools_createType 3 10
AlecTools_createEnter()
AlecTools_createSetPivot 3
AlecTools_createTrack (CB_screen ([40, 30, 0] * AlecTools_createFrame)) [0, 0, 0] false
CB_check "rotated UCS: far corner under the mouse" (AlecTools_createHoverPivot == [1, 1, 0])
AlecTools_createRightClick()
AlecTools_createCancel()
AlecTools_createUcs = matrix3 1

-- picks off a snap land on the object's plane; Q and Align keep a plane that is not the UCS's (AutoGrid)
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createUcs = transMatrix [0, 0, 50]
AlecTools_createPickMid()
AlecTools_createClick ((getViewSize()) / 2) [0, 0, 0] false
AlecTools_createClick ((getViewSize()) / 2 + [40, 0]) [40, 0, 0] false
CB_check "M off a snap: the origin on the UCS plane" (AlecTools_createStep == #base and abs (AlecTools_createFrame.row4.z - 50) < 0.01)
AlecTools_createUcs = matrix3 1
AlecTools_createFrame = matrix3 [1, 0, 0] [0, 0, 1] [0, -1, 0] [0, 0, 30]
AlecTools_createMoveA()
AlecTools_createClick ((getViewSize()) / 2) [0, 0, 0] false
CB_check "Q off a snap: the new origin on the object's plane, its axes kept" (AlecTools_createSub == undefined and abs (dot (AlecTools_createFrame.row4 - [0, 0, 30]) [0, -1, 0]) < 0.01 and CB_near AlecTools_createFrame.row3 [0, -1, 0])
AlecTools_createPickAxis 1
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [10, 0, 10] true
CB_check "Align X: turned from the object's axes, its Z kept" (CB_near AlecTools_createFrame.row1 (normalize [1, 0, 1]) and CB_near AlecTools_createFrame.row3 [0, -1, 0])
AlecTools_createRightClick()
AlecTools_createUcs = matrix3 1
CB_check "hotkey file: the create tools' shortcuts are read" ((CB_py "cb_hotkeys()") == true)

-- UCS: kept when the file loads again, A on its plane, 3 points, face, move A
AlecTools_createUcs = transMatrix [0, 0, 50]
fileIn (AlecTools_path "tools/create/createBox.ms")
AlecTools_createShapes = AlecCreateBox_shapes()
AlecTools_createShape = AlecTools_createShapes[1]
CB_check "UCS kept for the next run" (CB_near AlecTools_createUcs.row4 [0, 0, 50])
AlecTools_createOptions = AlecTools_CreateSettings()
global CB_m = AlecTools_createCornerFrame ((getViewSize()) / 2) [0, 0, 0] false AlecTools_createUcs
CB_check "A on the UCS plane" (abs (CB_m.row4.z - 50) < 0.01)
CB_m = AlecTools_createCornerFrame [0, 0] [10, 10, 0] true AlecTools_createUcs
CB_check "snapped A stays where it snapped" (CB_near CB_m.row4 [10, 10, 0] and CB_near CB_m.row3 [0, 0, 1])
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createPickThree()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [0, 10, 0] true
AlecTools_createClick [0, 0] [0, 0, 10] true
CB_check "3 points: UCS" (AlecTools_createSub == undefined and CB_near AlecTools_createUcs.row1 [0, 1, 0] and CB_near AlecTools_createUcs.row3 [1, 0, 0] and CB_near AlecTools_createUcs.row4 [0, 0, 0])
AlecTools_createPickThree()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [10, 0, 0] true
AlecTools_createClick [0, 0] [20, 0, 0] true
CB_check "3 points on a line: third not taken" (AlecTools_createSub == #three and AlecTools_createSubPoints.count == 2)
AlecTools_createRightClick()
AlecTools_createResetUcs()
CB_check "R: world" (AlecTools_createUcs == matrix3 1)
AlecTools_createPickFace()
AlecTools_createClick [3, 3] [0, 0, 0] false
CB_check "face pick on nothing: still picking" (AlecTools_createSub == #face and AlecTools_createUcs == matrix3 1)
global CB_target = Box width:200 length:200 height:50 pos:[0, 0, -25]
global CB_hit = AlecTools_surfaceAt ((getViewSize()) / 2)
if CB_hit == undefined then CB_check "test setup: a face under the view center" false
else
(
	AlecTools_createClick ((getViewSize()) / 2) [0, 0, 0] false
	CB_check "face pick: UCS on the face" (AlecTools_createSub == undefined and CB_near AlecTools_createUcs.row3 (normalize CB_hit[2].dir) and CB_near AlecTools_createUcs.row4 CB_hit[2].pos)
)
delete CB_target
AlecTools_createResetUcs()
AlecTools_createLeaveSub()
AlecTools_createMoveA()
CB_check "move A before A: refused" (AlecTools_createSub == undefined)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createMoveA()
AlecTools_createClick [0, 0] [5, 5, 0] true
CB_check "move A" (AlecTools_createSub == undefined and AlecTools_createStep == #height and CB_near AlecTools_createFrame.row4 [5, 5, 0])

-- the origin from picks: the middle of 2 clicks, the intersection of 2 lines (before A it sets A, after it moves it)
AlecTools_createReset()
AlecTools_createPickMid()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createTrack [0, 0] [10, 20, 0] true
CB_check "M: the middle drawn" ((for p in (AlecTools_createBuildOverlay()).points where classOf p == Array and CB_near p[1] [5, 10, 0] collect p).count == 1)
AlecTools_createClick [0, 0] [10, 20, 0] true
CB_check "M before A: A in the middle" (AlecTools_createSub == undefined and AlecTools_createStep == #base and CB_near AlecTools_createFrame.row4 [5, 10, 0])
AlecTools_createPickCross()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [10, 0, 0] true
AlecTools_createClick [0, 0] [7, -5, 3] true
AlecTools_createClick [0, 0] [17, -5, 3] true
CB_check "I: parallel 2nd line, its end not taken" (AlecTools_createSub == #cross and AlecTools_createSubPoints.count == 3)
AlecTools_createClick [0, 0] [7, 5, 3] true
CB_check "I after A: A moved to the crossing (middle of the closest points)" (AlecTools_createSub == undefined and AlecTools_createStep == #base and CB_near AlecTools_createFrame.row4 [7, 0, 1.5])

-- AutoGrid: only before A
AlecTools_createReset()
AlecTools_createToggleAutoGrid()
CB_check "G before A: on" (AlecTools_createOptions.autoGrid == true)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createToggleAutoGrid()
CB_check "G after A: refused" (AlecTools_createOptions.autoGrid == true)
AlecTools_createReset()
AlecTools_createToggleAutoGrid()
CB_check "G again: off" (AlecTools_createOptions.autoGrid == false)

-- a picked pivot is the origin: A moves to it, the object stays and sizes grow from the new A
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createTrack [0, 0] [40, 30, 0] true
AlecTools_createSetPivot 1
CB_check "picked while drawing the base: A moves, the base stays" (CB_near AlecTools_createFrame.row4 [20, 15, 0] and CB_near (AlecTools_createBody()).row4 [0, 0, 0] and CB_near (AlecTools_createSizeNow()) [40, 30, 0])
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createAnchor [0.5, 0, 0]
AlecTools_createClick [0, 0] [20, 10, 0] true
CB_check "edge middle before the base: X grows both ways" (CB_near (AlecTools_createSizeNow()) [40, 10, 0] and CB_near AlecTools_createFrame.row4 [0, 0, 0])
AlecTools_createTrack [0, 0] [20, 10, 6] true
CB_check "edge middle: box around A in X" (CB_spans [-20, 0, 0] [20, 10, 6])
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createClick [0, 0] [40, 30, 10] true
AlecTools_createAnchor [1, 0.5, 1]
CB_check "picked on the defined box: it stays, A moves" (CB_spans [0, 0, 0] [40, 30, 10] and CB_near AlecTools_createFrame.row4 [40, 15, 10] and AlecTools_createPivot == [0, 0.5, 0])
AlecTools_createType 1 20
CB_check "typed X grows from the new origin" (CB_spans [20, 0, 0] [40, 30, 10])
AlecTools_createType 3 5
CB_check "top picked: a typed height grows from it into the box" (CB_spans [20, 0, 5] [40, 30, 10])
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createType 3 20
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createAnchor [0, 0, 1]
CB_check "top picked with a typed height: the box stays" (CB_spans [0, 0, 0] [40, 30, 20] and AlecTools_createTyped[3] == 20)
AlecTools_createType 3 undefined
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createClick [0, 0] [40, 30, 10] true
AlecTools_createAnchor [0, 0, 0.5]
AlecTools_createType 3 20
CB_check "middle height: Z grows both ways" (CB_spans [0, 0, -5] [40, 30, 15])
AlecTools_createSetPivot 1
CB_check "B: the box stays, A at the base middle" (CB_spans [0, 0, -5] [40, 30, 15] and CB_near AlecTools_createFrame.row4 [20, 15, -5])
AlecTools_createToggleCenter()
CB_check "T drops the picked origin" (not AlecTools_createByPivot)
AlecTools_createToggleCenter()
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createAnchor [0, 0, 0.5]
AlecTools_createClick [0, 0] [40, 30, 0] true
AlecTools_createTrack [0, 0] [40, 30, 6] true
CB_check "middle height before the base: the mouse gives half" (CB_spans [0, 0, -6] [40, 30, 6])
AlecTools_createCancel()

-- the caddy and its keys
AlecTools_createReset()
AlecTools_runPython "create/createBoxCaddy.py"
AlecTools_createRunning = true
CB_check "caddy open" (AlecTools_caddyOpen == "CreateBox")
CB_py "cb_key(QtCore.Qt.Key_A, 'a')"
CB_check "A: AutoGrid on" (AlecTools_createOptions.autoGrid == true)
CB_py "cb_key(QtCore.Qt.Key_A, 'a')"
CB_check "A again: AutoGrid off" (AlecTools_createOptions.autoGrid == false)
CB_py "cb_key(QtCore.Qt.Key_Y, 'y')"
CB_check "Y: axis pick, chip lit" (AlecTools_createSub == #axis and AlecTools_createSubAxis == 2 and (CB_py "rt.CB_value = cb_caddy().chips['Y'].isChecked()") == true)
AlecTools_createRightClick()
CB_py "cb_key(QtCore.Qt.Key_X, '', QtCore.Qt.AltModifier)"
CB_check "Alt+X: measure X" (AlecTools_createSub == #measure and AlecTools_createSubAxis == 1)
CB_check "Alt+X: no align chip lit" ((CB_py "rt.CB_value = cb_caddy().chips['X'].isChecked()") == false)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [12, 0, 0] true
CB_check "measured X shown in the caddy" (AlecTools_createTyped[1] == 12 and (CB_py "rt.CB_value = cb_caddy().lines[0].text()") == "12")
CB_py "cb_key(QtCore.Qt.Key_Tab, '\\t')"
CB_check "Tab: next box" ((CB_py "rt.CB_value = cb_caddy().current") == 1)
CB_py "cb_key(QtCore.Qt.Key_D, '', QtCore.Qt.AltModifier)"
CB_check "Alt+D: next size box" ((CB_py "rt.CB_value = cb_caddy().current") == 2)
CB_py "cb_key(QtCore.Qt.Key_D, '', QtCore.Qt.AltModifier); cb_key(QtCore.Qt.Key_D, '', QtCore.Qt.AltModifier)"
CB_check "Alt+D: wraps after Z, then Y, no UCS pick" ((CB_py "rt.CB_value = cb_caddy().current") == 1 and AlecTools_createSub == undefined)
CB_py "cb_key(QtCore.Qt.Key_2, '2'); cb_key(QtCore.Qt.Key_Plus, '+'); cb_key(QtCore.Qt.Key_3, '3')"
CB_check "typed 2+3 in Y" (AlecTools_createTyped[2] == 5)
CB_py "cb_key(QtCore.Qt.Key_Return, '\\r')"
CB_check "Enter before A: nothing" (AlecTools_createStep == #corner)
CB_py "cb_key(QtCore.Qt.Key_C, 'c')"
CB_check "C before A: refused" (AlecTools_createPivot == [0.5, 0.5, 0])
CB_check "before the origin: pivot and move origin greyed, auto not" ((CB_py "c = cb_caddy(); rt.CB_value = (not c.chips['B'].isEnabled()) and (not c.chips['Q'].isEnabled()) and c.chips['A'].isEnabled()") == true)
CB_py "cb_key(QtCore.Qt.Key_M, 'm')"
AlecTools_createRightClick()
CB_check "right click in a pick: the pick ends, the caddy stays" (AlecTools_createSub == undefined and AlecTools_caddyOpen == "CreateBox")
CB_py "cb_key(QtCore.Qt.Key_D, 'd')"
CB_check "D: define by 3 points, its chip lit" (AlecTools_createSub == #three and (CB_py "rt.CB_value = cb_caddy().chips['D'].isChecked()") == true)
AlecTools_createRightClick()
CB_py "cb_key(QtCore.Qt.Key_M, 'm')"
CB_check "M: mid pick, its chip lit" (AlecTools_createSub == #mid and (CB_py "rt.CB_value = cb_caddy().chips['M'].isChecked()") == true)
AlecTools_createRightClick()
CB_py "cb_key(QtCore.Qt.Key_I, 'i')"
CB_check "I: intersection pick, its chip lit" (AlecTools_createSub == #cross and (CB_py "rt.CB_value = cb_caddy().chips['I'].isChecked()") == true)
AlecTools_createRightClick()
AlecTools_createUcs = transMatrix [0, 0, 10]
CB_py "cb_key(QtCore.Qt.Key_R, 'r')"
CB_check "R: UCS world" (AlecTools_createUcs == matrix3 1)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [20, 20, 0] true
CB_check "after B: Z takes the keys" ((CB_py "rt.CB_value = cb_caddy().current") == 2)
CB_check "Box caddy: 3 sizes, 3 segments, its chip lit" ((CB_py "c = cb_caddy(); rt.CB_value = len(c.lines) == 6 and c.chips['Box'].isChecked() and not c.chips['N'].isEnabled()") == true)
CB_py "cb_key(QtCore.Qt.Key_E, 'e')"
CB_check "E at the height step: Plane, its own caddy, defined" (AlecTools_createShape.name == "Plane" and AlecTools_createStep == #defined and AlecTools_createRunning and AlecTools_caddyOpen == "CreateBox")
CB_check "Plane caddy: X and Y only, C and V, N on" ((CB_py "c = cb_caddy(); rt.CB_value = len(c.lines) == 4 and c.chips['Plane'].isChecked() and 'B' not in c.chips and c.chips['N'].isEnabled()") == true)
CB_py "cb_key(QtCore.Qt.Key_E, 'e')"
CB_check "E: Rectangle, Rad takes the keys, in teal" (AlecTools_createShape.name == "Rectangle" and (CB_py "c = cb_caddy(); rt.CB_value = len(c.lines) == 4 and c.current == 2 and c.letters[2][0].text() == 'Rad' and c.letters[2][1] == AlecTools_caddy.AXIS_COLORS['teal']") == true)
CB_py "cb_caddy().chips['Box'].click()"
CB_check "Box chip: Box again, the height step back" (AlecTools_createShape.name == "Box" and AlecTools_createStep == #height and (CB_py "rt.CB_value = cb_caddy().current") == 2)
CB_check "after B: pivot and move origin on, auto greyed" ((CB_py "c = cb_caddy(); rt.CB_value = c.chips['B'].isEnabled() and c.chips['Q'].isEnabled() and not c.chips['A'].isEnabled()") == true)
CB_py "cb_key(QtCore.Qt.Key_Q, 'q')"
CB_check "Q: move origin, its chip lit" (AlecTools_createSub == #moveA and (CB_py "rt.CB_value = cb_caddy().chips['Q'].isChecked()") == true)
AlecTools_createRightClick()
CB_py "cb_key(QtCore.Qt.Key_W, 'w')"
CB_check "W: cube, Y and Z follow X" (AlecTools_createEven and abs (AlecTools_createSizeNow()).y == abs (AlecTools_createSizeNow()).x and abs (AlecTools_createSizeNow()).z == abs (AlecTools_createSizeNow()).x and (CB_py "rt.CB_value = cb_caddy().chips['W'].isChecked()") == true)
CB_py "cb_key(QtCore.Qt.Key_W, 'w')"
CB_py "c = cb_caddy(); c.field_clicked(c.lines[4]); cb_key(QtCore.Qt.Key_3, '3')"
CB_check "segs: clicked box takes the keys, Y segments 3" (AlecCreateBox_segs[2] == 3 and (CB_py "rt.CB_value = cb_caddy().current") == 4)
CB_py "c = cb_caddy(); c.lines[4].setText('999')"
CB_check "segs: at most 200" (AlecCreateBox_segs[2] == 200)
CB_py "cb_caddy().go_to(0)"
CB_check "segs: the box left shows 200" ((CB_py "rt.CB_value = cb_caddy().lines[4].text()") == "200")
CB_py "c = cb_caddy(); c.lines[4].setText('')"
CB_check "segs: empty is 1" (AlecCreateBox_segs[2] == 1)
CB_py "c = cb_caddy(); c.lines[0].setText('20'); c.lines[0].drag_start(); c.lines[0].drag_preview([1], 3)"
CB_check "ladder on X: 20 + 3" (AlecTools_createTyped[1] == 23)
CB_py "c = cb_caddy(); c.lines[3].drag_start(); c.lines[3].drag_preview([1], -5)"
CB_check "ladder on segs: never below 1" (AlecCreateBox_segs[1] == 1)
CB_py "cb_caddy().reset_field(0)"
CB_check "right click on X: follows the mouse again" (AlecTools_createTyped[1] == undefined)
CB_py "c = cb_caddy(); c.lines[0].setText('15'); c.lines[2].setText('7')"
CB_py "cb_caddy().chips['Plane'].click()"
CB_check "type change: X kept and shown" (AlecTools_createTyped[1] == 15 and (CB_py "rt.CB_value = cb_caddy().lines[0].text()") == "15")
CB_py "cb_caddy().chips['Box'].click()"
CB_check "back to Box: its height kept and shown" (AlecTools_createTyped[3] == 7 and (CB_py "rt.CB_value = cb_caddy().lines[2].text()") == "7")
CB_py "c = cb_caddy(); c.reset_field(0); c.reset_field(2)"
CB_py "cb_key(QtCore.Qt.Key_C, 'c')"
CB_check "C: pivot center" (AlecTools_createPivot == [0.5, 0.5, 0.5])
CB_check "live size shown" ((CB_py "rt.CB_value = cb_caddy().lines[0].placeholderText()") == "20")
CB_check "no buttons at the bottom" ((CB_py "rt.CB_value = len([b for b in cb_caddy().findChildren(QtWidgets.QPushButton) if b.objectName() in ('ok', 'cancel', 'reset')])") == 0)
CB_check "keyboard watcher runs" ((CB_py "rt.CB_value = cb_caddy().keep_timer.isActive()") == true)
CB_py "cb_key(QtCore.Qt.Key_Escape, '')"
CB_check "Esc closes, no box" (AlecTools_caddyOpen == "" and AlecTools_createRunning == false and objects.count == CB_count)

-- a real run: a timer in place of the mouse. Once the tool runs, the origin click ends it as a real click does (restart);
-- once it runs again, the rest of the box and a click outside it
global CB_driver = undefined
global CB_step = 0
global CB_tick = fn tick = if CB_driver != undefined do CB_driver()
global CB_drive = fn drive =
(
	if AlecTools_createToolOn do
	(
		CB_step += 1
		if CB_step == 1 then
		(
			AlecTools_createClick [0, 0] [0, 0, 0] true
			AlecTools_createRestart = true
			max select
		)
		else
		(
			CB_driver = undefined
			AlecTools_createClick [0, 0] [20, 10, 0] true
			AlecTools_createClick [0, 0] [20, 10, 5] true
			AlecTools_createRightClick()
		)
	)
)
CB_driver = CB_drive
python.Execute "cb_timer.start()"
global CB_err = try (AlecCreateBox_run(); "") catch (getCurrentException())
python.Execute "cb_timer.stop()"
CB_driver = undefined
CB_check ("real run returns without an error " + CB_err) (CB_err == "")
CB_made = selection[1]
CB_check "real run: one box made" (objects.count == CB_count + 1 and CB_made != undefined and CB_made.width == 20 and CB_made.length == 10 and CB_made.height == 5)
CB_check "real run: caddy closed, tool ended" (AlecTools_caddyOpen == "" and not AlecTools_createToolOn and not AlecTools_createRunning)
if CB_made != undefined do delete CB_made

-- a real run ended by Esc on the caddy after the origin: no box, the tool stops
CB_step = 0
CB_drive = fn drive =
(
	if AlecTools_createToolOn do
	(
		CB_step += 1
		if CB_step == 1 then
		(
			AlecTools_createClick [0, 0] [0, 0, 0] true
			AlecTools_createRestart = true
			max select
		)
		else
		(
			CB_driver = undefined
			CB_py "cb_key(QtCore.Qt.Key_Escape, '')"
		)
	)
)
CB_driver = CB_drive
python.Execute "cb_timer.start()"
CB_err = try (AlecCreateBox_run(); "") catch (getCurrentException())
python.Execute "cb_timer.stop()"
CB_driver = undefined
CB_check ("Esc run returns without an error " + CB_err) (CB_err == "")
CB_check "Esc run: no box, caddy closed, tool ended" (objects.count == CB_count and AlecTools_caddyOpen == "" and not AlecTools_createToolOn and not AlecTools_createRunning)

AlecTools_createShape = AlecTools_createShapes[1]
AlecTools_createReset()
AlecTools_runPython "create/createBoxCaddy.py"
AlecTools_createRunning = true
CB_py "cb_key(QtCore.Qt.Key_M, 'm'); cb_key(QtCore.Qt.Key_Escape, '')"
CB_check "Esc in a pick: cancel" (AlecTools_caddyOpen == "" and not AlecTools_createRunning and objects.count == CB_count)
AlecTools_createLeaveSub()

AlecTools_closeCaddy()
AlecTools_createUcs = CB_saved[1]
AlecTools_createOptions = CB_saved[2]
AlecTools_rememberSettings "Create" CB_saved[2]
AlecCreateBox_segs = CB_saved[3]
format "failures: %\n" CB_fails.count
for f in CB_fails do format "FAIL %\n" f
