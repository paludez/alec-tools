-- Create Cylinder's Sphere type, on the shared create tool (lib/shapes.ms, tested with Create Box): the Sphere placed by its pivot,
-- the hatched circle on the plane, the flow driven by direct calls in place of the mouse, the caddy, and a real run where Create Sphere
-- is started while Create Box runs (a timer in place of the mouse). The mouse itself is a hand check.
-- The UCS, the Create settings and the Sphere segments of this session are put back at the end.

global CS_value = undefined
global CS_py = fn py code = (CS_value = undefined; python.Execute code; CS_value)
global CS_bounds = fn bounds n = nodeGetBoundingBox n (matrix3 1)
global CS_screen = fn screen p = (gw.setTransform (matrix3 1); local s = gw.wTransPoint p; [s.x, s.y])
-- the hatch lines of the overlay (the hatch color)
global CS_hatch = fn hatch = for l in (AlecTools_createBuildOverlay()).lines where l.count > 2 and l[3] == AlecTools_hatchColor collect l

fileIn (AlecTools_path "tools/create/createCylinder.ms")
global CS_saved = #(AlecTools_ucs, AlecTools_recallSettings "Create" (AlecTools_CreateSettings()), deepCopy AlecCreateSphere_segs)

python.Execute @"
import re
import AlecTools_caddy
from pymxs import runtime as rt
from PySide6 import QtCore, QtGui, QtWidgets

def cs_caddy():
    return next((c for c in AlecTools_caddy.open_caddies() if c.section == 'CreateCylinder'), None)

def cs_key(key, text, mods=QtCore.Qt.NoModifier):
    c = cs_caddy()
    QtWidgets.QApplication.sendEvent(c.lines[c.current], QtGui.QKeyEvent(QtCore.QEvent.KeyPress, key, mods, text))

def cs_icon():
    macro = open(rt.AlecTools_path('macros/Alec Tools-CreateSphere.mcr')).read()
    rt.CS_value = QtCore.QFile.exists(re.search(r'iconName:\x22([^\x22]+)\x22', macro).group(1))

cs_timer = QtCore.QTimer()
cs_timer.setInterval(100)
cs_timer.timeout.connect(lambda: rt.CS_tick())
"

T_check "macro icon exists" ((CS_py "cs_icon()") == true)

AlecTools_createShapes = AlecCreateCylinder_shapes()
AlecTools_createShape = AlecTools_createShapes[2]
AlecTools_createOptions = AlecTools_CreateSettings()
AlecTools_ucs = matrix3 1
AlecTools_ucsPlane = #top
AlecTools_createReset()

-- the Sphere made: the pivot (the global, which places it) is on the frame's origin, the sphere around it
global CS_frame = transMatrix [10, 20, 0]
global CS_s = AlecTools_createMake CS_frame [10, 0, 0]
global CS_bb = CS_bounds CS_s
T_check "make: a Sphere, radius" (classOf CS_s == Sphere and CS_s.radius == 10)
T_check "make bottom: on the plane, pivot at the bottom" (T_near CS_bb[1] [0, 10, 0] and T_near CS_bb[2] [20, 30, 20] and T_near CS_s.pos [10, 20, 0])
delete CS_s
AlecTools_createPivot = [0.5, 0.5, 0.5]
CS_s = AlecTools_createMake CS_frame [10, 0, 0]
CS_bb = CS_bounds CS_s
T_check "make center: around the origin" (T_near CS_bb[1] [0, 10, -10] and T_near CS_bb[2] [20, 30, 10] and T_near CS_s.pos [10, 20, 0])
delete CS_s
AlecTools_createPivot = [1, 0.5, 0.5]
CS_s = AlecTools_createMake CS_frame [10, 0, 0]
CS_bb = CS_bounds CS_s
T_check "make +X side: sphere on the -X side" (T_near CS_bb[1] [-10, 10, -10] and T_near CS_bb[2] [10, 30, 10] and T_near CS_s.pos [10, 20, 0])
delete CS_s
AlecTools_createPivot = [0.5, 0.5, 0]
AlecTools_createHalf = true
CS_s = AlecTools_createMake CS_frame [10, 0, 0]
CS_bb = CS_bounds CS_s
T_check "make hemisphere: the half above the plane" (CS_s.hemisphere == 0.5 and T_near CS_bb[1] [0, 10, 0] and T_near CS_bb[2] [20, 30, 10] and T_near CS_s.pos [10, 20, 0])
delete CS_s
AlecTools_createHalf = false
AlecCreateSphere_segs = #(12)
CS_s = AlecTools_createMake CS_frame [10, 0, 0]
T_check "make: segments" (CS_s.segs == 12)
delete CS_s
AlecCreateSphere_segs = #(32)
-- U: a quad sphere, 32 around = 8 a side: 6 * 64 quads, every vertex on the sphere, same bounds and pivot as the Sphere
AlecCreateSphere_quad = true
CS_s = AlecTools_createMake CS_frame [10, 0, 0]
CS_bb = CS_bounds CS_s
global CS_off = for v = 1 to polyop.getNumVerts CS_s where abs (distance (polyop.getVert CS_s v) [10, 20, 10] - 10) > 0.001 collect v
T_check "quad: Editable Poly, 384 quads, all on the sphere" (classOf CS_s == Editable_Poly and polyop.getNumFaces CS_s == 384 and \
	(for f = 1 to 384 where polyop.getFaceDeg CS_s f != 4 collect f).count == 0 and CS_off.count == 0)
T_check "quad: around the center, one smoothing group" (T_near CS_bb[1] [0, 10, 0] and T_near CS_bb[2] [20, 30, 20] and \
	T_near CS_s.pos [10, 20, 0] and polyop.getFaceSmoothGroup CS_s 1 == 1 and polyop.getFaceSmoothGroup CS_s 384 == 1)
global CS_areas = for f = 1 to 384 collect polyop.getFaceArea CS_s f
T_check "quad: faces of near equal size" (amax CS_areas < 2.0 * amin CS_areas)
delete CS_s
AlecTools_createHalf = true
AlecCreateSphere_segs = #(12)
CS_s = AlecTools_createMake CS_frame [10, 0, 0]
CS_bb = CS_bounds CS_s
T_check "quad half: 3 a side made 4, the top half, open" (polyop.getNumFaces CS_s == 48 and T_near CS_bb[1] [0, 10, 0] and \
	T_near CS_bb[2] [20, 30, 10] and (polyop.getOpenEdges CS_s).numberSet == 16)
delete CS_s
AlecTools_createHalf = false
AlecCreateSphere_segs = #(32)
AlecCreateSphere_quad = false

-- the flow: A, radius, defined at once; the hatched circle on the plane for every pivot
AlecTools_createReset()
AlecTools_createRunning = true
global CS_count = objects.count
global CS_lines = #()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createTrack [0, 0] [6, 8, 0] true
T_check "radius from the mouse" (T_near (AlecTools_createSizeNow()) [10, 0, 0])
AlecTools_createClick [0, 0] [6, 8, 0] true
T_check "radius: defined, no sphere yet" (AlecTools_createStep == #defined and objects.count == CS_count)
for frac in #([0.5, 0.5, 0], [0.5, 0.5, 1], [0.5, 0.5, 0.5], [1, 0.5, 0.5]) do
(
	AlecTools_createPivot = frac
	local lines = CS_hatch()
	local c = AlecTools_createPivotAt [0.5, 0.5, 0.5] [10, 0, 0]
	local flat = for l in lines where abs l[1].z < 0.01 and abs l[2].z < 0.01 collect l
	local inside = for l in lines where distance [l[1].x, l[1].y, 0] [c.x, c.y, 0] < 10.01 collect l
	T_check ("hatched circle on the plane, under the center, pivot " + frac as string) (lines.count > 0 and flat.count == lines.count and inside.count == lines.count)
)
-- a hemisphere centered on the plane is cut half way up: its hatched circle is that section, not the full radius
AlecTools_createHalf = true
AlecTools_createPivot = [0.5, 0.5, 0.5]
CS_lines = CS_hatch()
T_check "hemisphere, pivot C: hatched circle is the section" (CS_lines.count > 0 and \
	(for l in CS_lines where distance [l[1].x, l[1].y, 0] [0, 0, 0] > (sqrt 75.0) + 0.01 collect l).count == 0 and \
	(for l in CS_lines where distance [l[1].x, l[1].y, 0] [0, 0, 0] > 8 collect l).count > 0)
AlecTools_createHalf = false
AlecTools_createPivot = [0.5, 0.5, 0]
AlecTools_createSetPivot 3
AlecTools_createTrack (CS_screen [0, 0, 20]) [0, 0, 0] false
T_check "V: the top under the mouse" (AlecTools_createHoverPivot == [0.5, 0.5, 1])
AlecTools_createClick (CS_screen [0, 0, 20]) [0, 0, 0] false
T_check "V: top picked, the sphere stays and A moves to its top" (AlecTools_createPivot == [0.5, 0.5, 1] and T_near AlecTools_createFrame.row4 [0, 0, 20] and T_near (AlecTools_createPivotAt [0.5, 0.5, 0.5] [10, 0, 0]) [0, 0, -10])
AlecTools_createEnter()
global CS_made = selection[1]
T_check "Enter: Sphere made, tool ends" (objects.count == CS_count + 1 and CS_made != undefined and classOf CS_made == Sphere and not AlecTools_createRunning)
if CS_made != undefined do
(
	CS_bb = CS_bounds CS_made
	T_check "sphere stayed on the plane, pivot on top" (CS_made.radius == 10 and T_near CS_made.pos [0, 0, 20] and T_near CS_bb[1] [-10, -10, 0] and T_near CS_bb[2] [10, 10, 20])
	delete CS_made
)

-- measured and typed radius, H
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createMeasure 2
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [0, 12, 0] true
T_check "Alt+Y: the distance is the radius" (AlecTools_createTyped[1] == 12)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createToggleHalf()
AlecTools_createClick [0, 0] [1, 0, 0] true
AlecTools_createEnter()
CS_made = selection[1]
T_check "H: hemisphere of the typed radius" (CS_made != undefined and CS_made.radius == 12 and CS_made.hemisphere == 0.5)
if CS_made != undefined do delete CS_made

-- diameter mode: the sphere's hatched circle spans A and the second click; bottom pivot: it stands on the circle's middle
AlecTools_createReset()
AlecTools_createOptions.diameter = true
AlecTools_createOptions.baseMode = #twoP
AlecTools_createRunning = true
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createTrack [0, 0] [0, 8, 0] true
CS_lines = CS_hatch()
T_check "diameter: radius 4, hatched circle between the clicks" (T_near (AlecTools_createSizeNow()) [4, 0, 0] and CS_lines.count > 0 and \
	(for l in CS_lines where distance l[1] [0, 4, 0] < 4.01 and distance l[2] [0, 4, 0] < 4.01 collect l).count == CS_lines.count)
AlecTools_createClick [0, 0] [0, 8, 0] true
AlecTools_createEnter()
CS_made = selection[1]
T_check "diameter: sphere made" (CS_made != undefined and CS_made.radius == 4 and T_near CS_made.pos [0, 4, 0])
if CS_made != undefined do
(
	CS_bb = CS_bounds CS_made
	T_check "diameter: on the plane" (T_near CS_bb[1] [-4, 0, 0] and T_near CS_bb[2] [4, 8, 8])
	delete CS_made
)
AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createMeasure 1
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [12, 0, 0] true
T_check "diameter mode, Alt+X: the box is the distance, the radius half" (AlecTools_createTyped[1] == 12 and T_near (AlecTools_createSizeNow()) [6, 0, 0])
AlecTools_createRightClick()
AlecTools_createOptions.diameter = false
AlecTools_createOptions.baseMode = #center

-- the caddy and its keys
AlecTools_createReset()
AlecTools_runPython "create/createCylinderCaddy.py"
AlecTools_createRunning = true
T_check "caddy open" (AlecTools_caddyOpen == "CreateCylinder")
T_check "caddy: 1 size box, 1 segment box, H and no W" ((CS_py "c = cs_caddy(); rt.CS_value = len(c.lines) == 2 and 'H' in c.chips and 'W' not in c.chips and c.lines[1].text() == '32'") == true)
CS_py "cs_key(QtCore.Qt.Key_7, '7')"
T_check "typed 7 in R" (AlecTools_createTyped[1] == 7)
CS_py "cs_key(QtCore.Qt.Key_O, 'o')"
T_check "O: the box is the diameter, 14" (AlecTools_createTyped[1] == 14 and (CS_py "c = cs_caddy(); rt.CS_value = c.lines[0].text() == '14' and c.letters[0][0].text() == 'D'") == true)
CS_py "cs_key(QtCore.Qt.Key_O, 'o')"
CS_py "cs_key(QtCore.Qt.Key_H, 'h')"
T_check "H: half, its chip lit" (AlecTools_createHalf and (CS_py "rt.CS_value = cs_caddy().chips['H'].isChecked()") == true)
CS_py "cs_key(QtCore.Qt.Key_U, 'u')"
T_check "U: quad, its chip lit" (AlecCreateSphere_quad and (CS_py "rt.CS_value = cs_caddy().chips['U'].isChecked()") == true)
CS_py "cs_key(QtCore.Qt.Key_U, 'u')"
T_check "U again: off" (not AlecCreateSphere_quad)
CS_py "cs_key(QtCore.Qt.Key_Escape, '')"
T_check "Esc closes, no sphere" (AlecTools_caddyOpen == "" and AlecTools_createRunning == false and objects.count == CS_count)

-- a real run: Create Box runs, Create Sphere is started from inside it (as its macro would be), the box is cancelled and the sphere
-- tool starts; its A and radius are clicked, Enter makes it
fileIn (AlecTools_path "tools/create/createBox.ms")
global CS_driver = undefined
global CS_step = 0
global CS_tick = fn tick = if CS_driver != undefined do CS_driver()
global CS_drive = fn drive =
(
	if AlecTools_createToolOn do
	(
		CS_step += 1
		if CS_step == 1 then AlecTools_runTool "create/createCylinder.ms" "AlecCreateCylinder_run typeName:\"Sphere\""
		else if AlecTools_createShape.name == "Sphere" do
		(
			CS_driver = undefined
			AlecTools_createClick [0, 0] [0, 0, 0] true
			AlecTools_createClick [0, 0] [5, 0, 0] true
			AlecTools_createEnter()
		)
	)
)
CS_driver = CS_drive
python.Execute "cs_timer.start()"
global CS_err = try (AlecCreateBox_run(); "") catch (getCurrentException())
python.Execute "cs_timer.stop()"
CS_driver = undefined
T_check ("switch run returns without an error " + CS_err) (CS_err == "")
CS_made = selection[1]
T_check "switch run: one sphere made, no box" (objects.count == CS_count + 1 and CS_made != undefined and classOf CS_made == Sphere and CS_made.radius == 5)
T_check "switch run: caddy closed, tool ended" (AlecTools_caddyOpen == "" and not AlecTools_createToolOn and not AlecTools_createRunning and not AlecTools_createLooping)
if CS_made != undefined do delete CS_made

AlecTools_closeCaddy()
AlecTools_ucs = CS_saved[1]
AlecTools_createOptions = CS_saved[2]
AlecTools_rememberSettings "Create" CS_saved[2]
AlecCreateSphere_segs = CS_saved[3]
T_end()
