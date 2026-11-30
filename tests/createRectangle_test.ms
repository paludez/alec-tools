-- Create Box's Rectangle type (the tool is tested with Create Box): the spline made, the rounded corners, the flow driven by
-- direct calls in place of the mouse, its caddy, the one-type macros off a saved toolbar, and a real run with a timer in place
-- of the mouse. The mouse itself, a real Esc, snaps and undo are hand checks.
-- The UCS, the Create settings and the Rectangle steps of this session are put back at the end.

global CR_fails = #()
global CR_value = undefined
global CR_check = fn check label ok = (format "% %\n" (if ok then "PASS" else "FAIL") label; if not ok do append CR_fails label)
global CR_near = fn near a b = distance a b < 0.01
global CR_py = fn py code = (CR_value = undefined; python.Execute code; CR_value)
global CR_bounds = fn bounds n m = nodeGetBoundingBox n m
-- the hatch lines of the overlay (the hatch color)
global CR_hatch = fn hatch = for l in (AlecTools_createBuildOverlay()).lines where l.count > 2 and l[3] == AlecTools_hatchColor collect l
-- true when p is inside the rectangle lo..hi with corner radius r
global CR_inside = fn inside p lo hi r = distance p [amax (lo.x + r) (amin p.x (hi.x - r)), amax (lo.y + r) (amin p.y (hi.y - r)), 0] <= r + 0.01

fileIn (AlecTools_path "tools/create/createBox.ms")
global CR_saved = #(AlecTools_createUcs, AlecTools_recallSettings "Create" (AlecTools_CreateSettings()), deepCopy AlecCreateRectangle_segs)

python.Execute @"
import json
import os
import re
import tempfile
import AlecTools_caddy
import AlecToolbar
from pymxs import runtime as rt
from PySide6 import QtCore, QtGui, QtWidgets

def cr_caddy():
    return next((c for c in AlecTools_caddy.open_caddies() if c.section == 'CreateBox'), None)

def cr_key(key, text, mods=QtCore.Qt.NoModifier):
    c = cr_caddy()
    QtWidgets.QApplication.sendEvent(c.lines[c.current], QtGui.QKeyEvent(QtCore.QEvent.KeyPress, key, mods, text))

def cr_right_click():
    c = cr_caddy()
    spot = QtCore.QPointF(2, 2)
    QtWidgets.QApplication.sendEvent(c, QtGui.QMouseEvent(QtCore.QEvent.MouseButtonPress, spot, c.mapToGlobal(spot),
        QtCore.Qt.RightButton, QtCore.Qt.RightButton, QtCore.Qt.NoModifier))

def cr_icon():
    macro = open(rt.AlecTools_path('macros/Alec Tools-CreateRectangle.mcr')).read()
    rt.CR_value = QtCore.QFile.exists(re.search(r'iconName:\x22([^\x22]+)\x22', macro).group(1))

# a toolbar saved while the one-type macros were defaults: they go, the rest stays
def cr_toolbar():
    path = os.path.join(tempfile.gettempdir(), 'cr_toolbar.json')
    known = AlecToolbar.default_names() + ['CreateRectangle', 'CreateSphere']
    with open(path, 'w') as f:
        json.dump({'buttons': ['CreateRectangle', 'CreateBox', 'CreateSphere', '|', 'Scale'], 'known': known}, f)
    real = AlecToolbar.config_file
    AlecToolbar.config_file = lambda: path
    try:
        rt.CR_value = AlecToolbar.load_config()['buttons'] == ['CreateBox', '|', 'Scale']
    finally:
        AlecToolbar.config_file = real
        os.remove(path)

cr_timer = QtCore.QTimer()
cr_timer.setInterval(100)
cr_timer.timeout.connect(lambda: rt.CR_tick())
"

CR_check "macro icon exists" ((CR_py "cr_icon()") == true)
CR_check "saved toolbar: the one-type macros go" ((CR_py "cr_toolbar()") == true)

AlecTools_createShapes = AlecCreateBox_shapes()
AlecTools_createShape = AlecTools_createShapes[3]
AlecTools_createOptions = AlecTools_CreateSettings()
AlecTools_createUcs = matrix3 1
AlecCreateRectangle_segs = #(6)
AlecTools_createReset()

-- the spline made: parametric, sizes, place, radius, steps, pivots, a tilted frame
global CR_frame = transMatrix [10, 20, 0]
global CR_r = AlecTools_createMake CR_frame [-40, 20, 0]
CR_check "make: a Rectangle" (classOf CR_r == Rectangle)
CR_check "make: sizes, radius, steps" (CR_r.width == 40 and CR_r.length == 20 and CR_r.cornerRadius == 0 and CR_r.steps == 6)
CR_check "make: pivot at the center" (CR_near CR_r.pos [-10, 30, 0])
global CR_bb = CR_bounds CR_r (matrix3 1)
CR_check "make: bounds" (CR_near CR_bb[1] [-30, 20, 0] and CR_near CR_bb[2] [10, 40, 0])
delete CR_r
AlecTools_createPivot = [1, 1, 0]
AlecCreateRectangle_segs = #(2)
global CR_axes = AlecTools_createWithAxis #([1, 0, 0], [0, 1, 0], [0, 0, 1]) 3 [1, 0, 1]
global CR_tilted = AlecTools_createFrameOf CR_axes [5, 5, 5]
CR_r = AlecTools_createMake CR_tilted [40, 20, 4]
CR_bb = CR_bounds CR_r CR_tilted
CR_check "make tilted: bounds in its frame" (CR_near CR_bb[1] [0, 0, 0] and CR_near CR_bb[2] [40, 20, 0])
CR_check "make tilted: pivot at the corner, still a Rectangle" (CR_near CR_r.pos ([40, 20, 0] * CR_tilted) and classOf CR_r == Rectangle)
CR_check "make: radius and steps given" (CR_r.cornerRadius == 4 and CR_r.steps == 2)
delete CR_r
AlecCreateRectangle_segs = #(6)
AlecTools_createPivot = [0.5, 0.5, 0]

-- the corner radius: typed only, 0 to half the shorter side; the hatch stays inside the corners
AlecTools_createClicked = [40, 20, 0]
CR_check "radius: 0 by default" ((AlecTools_createSizeNow()).z == 0)
AlecTools_createTyped[3] = 100
CR_check "radius: at most half the shorter side" ((AlecTools_createSizeNow()).z == 10)
AlecTools_createTyped[3] = -3
CR_check "radius: not below 0" ((AlecTools_createSizeNow()).z == 0)
AlecTools_createTyped[3] = 8
AlecTools_createStep = #base
AlecTools_createFrame = matrix3 1
global CR_rounded = fn rounded signs =
(
	AlecTools_createClicked = [40, 20, 0] * signs
	local far = [40, 20, 0] * signs
	local lo = [amin 0 far.x, amin 0 far.y, 0]
	local hi = [amax 0 far.x, amax 0 far.y, 0]
	local lines = CR_hatch()
	local out = 0
	for l in lines do if not (CR_inside l[1] lo hi 8 and CR_inside l[2] lo hi 8) do out += 1
	CR_check ("rounded " + signs as string + ": hatch inside the corners") (lines.count > 15 and out == 0)
	local drawn = 0
	out = 0
	for l in (AlecTools_createBuildOverlay()).lines where l.count > 2 and l[3] != AlecTools_hatchColor do
	(
		drawn += 1
		if not (CR_inside l[1] lo hi 7.9 and CR_inside l[2] lo hi 7.9) do out += 1
	)
	CR_check ("rounded " + signs as string + ": outline inside the corners") (drawn > 4 and out == 0)
)
for signs in #([1, 1, 0], [-1, 1, 0], [-1, -1, 0]) do CR_rounded signs

-- two clicks define it, it stays editable; N makes it and goes on
AlecTools_createReset()
AlecTools_createRunning = true
global CR_count = objects.count
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [100, 20, 0] true
CR_check "2nd click: defined, nothing made" (AlecTools_createStep == #defined and objects.count == CR_count)
AlecTools_createClick [0, 0] [300, 300, 0] true
CR_check "a 3rd click: nothing" (AlecTools_createStep == #defined and objects.count == CR_count and CR_near (AlecTools_createSizeNow()) [100, 20, 0])
AlecTools_createType 3 4
AlecTools_createType 1 30
AlecTools_createPivot = [1, 1, 0]
AlecTools_createAndNext()
global CR_made = selection[1]
CR_check "N: made, the tool goes on" (objects.count == CR_count + 1 and AlecTools_createRunning and AlecTools_createStep == #corner)
CR_check "made: typed X, clicked Y, radius, pivot" (CR_made != undefined and CR_made.width == 30 and CR_made.length == 20 and CR_made.cornerRadius == 4 and CR_near CR_made.pos [30, 20, 0])
CR_check "next: X cleared, radius and pivot kept" (AlecTools_createTyped[1] == undefined and AlecTools_createTyped[3] == 4 and AlecTools_createPivot == [1, 1, 0])
if CR_made != undefined do delete CR_made
AlecTools_createPivot = [0.5, 0.5, 0]
AlecTools_createType 3 undefined

AlecTools_createClick [0, 0] [10, 10, 0] true
AlecTools_createClick [0, 0] [10, 30, 0] true
CR_check "a size of 0: not defined" (objects.count == CR_count and AlecTools_createStep == #base)
AlecTools_createRightClick()
CR_check "right click before it is defined: cancel" (not AlecTools_createRunning and objects.count == CR_count)

AlecTools_createReset()
AlecTools_createRunning = true
AlecTools_createToggleEven()
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [30, -10, 0] true
AlecTools_createPickAxis 1
AlecTools_createRightClick()
CR_check "right click in a pick: back" (AlecTools_createSub == undefined and AlecTools_createRunning and objects.count == CR_count)
AlecTools_createRightClick()
CR_made = selection[1]
CR_check "right click on the defined one: made, the tool ends" (objects.count == CR_count + 1 and not AlecTools_createRunning)
CR_check "W: square, Y follows X on the mouse's side" (CR_made != undefined and CR_made.width == 30 and CR_made.length == 30 and CR_near CR_made.pos [15, -15, 0])
if CR_made != undefined do delete CR_made

-- the caddy and its keys
AlecTools_createReset()
AlecTools_runPython "create/createBoxCaddy.py"
AlecTools_createRunning = true
CR_check "caddy open" (AlecTools_caddyOpen == "CreateBox")
CR_check "chips: Rectangle and C lit, T, W, N, no B" ((CR_py "c = cr_caddy(); rt.CR_value = c.chips['Rectangle'].isChecked() and c.chips['C'].isChecked() and 'T' in c.chips and 'W' in c.chips and 'N' in c.chips and 'B' not in c.chips") == true)
CR_check "steps: 6" ((CR_py "rt.CR_value = cr_caddy().lines[3].text()") == "6")
CR_py "cr_caddy().lines[3].setText('999')"
CR_check "steps: at most 100" (AlecCreateRectangle_segs[1] == 100)
CR_py "cr_caddy().lines[3].setText('0')"
CR_check "steps: 0 is taken" (AlecCreateRectangle_segs[1] == 0)
CR_py "cr_caddy().reset_field(3)"
CR_check "right click on steps: 6 again" (AlecCreateRectangle_segs[1] == 6)
CR_py "cr_caddy().go_to(0)"
CR_py "cr_key(QtCore.Qt.Key_T, 't')"
CR_check "T: center, chip lit" (AlecTools_createOptions.centered and (CR_py "rt.CR_value = cr_caddy().chips['T'].isChecked()") == true)
CR_py "cr_key(QtCore.Qt.Key_T, 't')"
CR_py "cr_key(QtCore.Qt.Key_Z, '', QtCore.Qt.AltModifier)"
CR_check "Alt+Z: measure Rad, no align chip lit" (AlecTools_createSub == #measure and AlecTools_createSubAxis == 3 and 	matchPattern (AlecTools_createPrompt()) pattern:"*measure Rad,*" and (CR_py "rt.CR_value = cr_caddy().chips['Z'].isChecked()") == false)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [3, 0, 0] true
CR_check "measured Rad shown" (AlecTools_createTyped[3] == 3 and (CR_py "rt.CR_value = cr_caddy().lines[2].text()") == "3")
CR_py "cr_key(QtCore.Qt.Key_Y, '', QtCore.Qt.AltModifier)"
CR_check "Alt+Y: measure Y" (AlecTools_createSub == #measure and AlecTools_createSubAxis == 2)
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [0, 14, 0] true
CR_check "measured Y shown" (AlecTools_createTyped[2] == 14 and (CR_py "rt.CR_value = cr_caddy().lines[1].text()") == "14")
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [20, 5, 0] true
CR_check "defined: Rad takes the keys, N on" ((CR_py "c = cr_caddy(); rt.CR_value = c.current == 2 and c.chips['N'].isEnabled()") == true)
CR_py "cr_key(QtCore.Qt.Key_3, '3')"
CR_check "typed straight into Rad" (AlecTools_createTyped[3] == 3)
CR_py "cr_key(QtCore.Qt.Key_N, 'n')"
CR_made = selection[1]
CR_check "N key: made from the caddy's sizes" (CR_made != undefined and CR_made.width == 20 and CR_made.length == 14 and CR_made.cornerRadius == 3)
CR_check "next: the Y box cleared, the radius box kept" ((CR_py "c = cr_caddy(); rt.CR_value = c.lines[1].text() == '' and c.lines[2].text() == '3'") == true)
CR_check "caddy still open" (AlecTools_caddyOpen == "CreateBox" and AlecTools_createRunning)
if CR_made != undefined do delete CR_made
AlecTools_createClick [0, 0] [0, 0, 0] true
AlecTools_createClick [0, 0] [12, 6, 0] true
CR_py "cr_right_click()"
CR_made = selection[1]
CR_check "right click on the caddy: made, closed" (CR_made != undefined and CR_made.width == 12 and AlecTools_caddyOpen == "" and not AlecTools_createRunning)
if CR_made != undefined do delete CR_made

-- a real run: a timer in place of the mouse. Each click ends the tool as a real one does (restart): two clicks, N makes the
-- rectangle, and with the tool running again Esc on the caddy ends it
global CR_driver = undefined
global CR_step = 0
global CR_after = false
global CR_tick = fn tick = if CR_driver != undefined do CR_driver()
global CR_drive = fn drive =
(
	if AlecTools_createToolOn do
	(
		CR_step += 1
		if CR_step < 3 then
		(
			AlecTools_createClick [0, 0] (if CR_step == 1 then [0, 0, 0] else [20, 10, 0]) true
			AlecTools_createRestart = true
			max select
		)
		else
		(
			CR_driver = undefined
			CR_py "cr_key(QtCore.Qt.Key_N, 'n')"
			CR_after = AlecTools_caddyOpen == "CreateBox" and objects.count == CR_count + 1 and AlecTools_createToolOn
			CR_py "cr_key(QtCore.Qt.Key_Escape, '')"
		)
	)
)
CR_driver = CR_drive
python.Execute "cr_timer.start()"
global CR_err = try (AlecCreateBox_run typeName:"Rectangle"; "") catch (getCurrentException())
python.Execute "cr_timer.stop()"
CR_driver = undefined
CR_check ("real run returns without an error " + CR_err) (CR_err == "")
CR_check "real run: N made it, the tool stayed on" CR_after
CR_made = selection[1]
CR_check "real run: one rectangle" (objects.count == CR_count + 1 and CR_made != undefined and CR_made.width == 20 and CR_made.length == 10)
CR_check "real run: Esc closed it" (AlecTools_caddyOpen == "" and not AlecTools_createToolOn and not AlecTools_createRunning)
if CR_made != undefined do delete CR_made

AlecTools_closeCaddy()
AlecTools_createUcs = CR_saved[1]
AlecTools_createOptions = CR_saved[2]
AlecTools_rememberSettings "Create" CR_saved[2]
AlecCreateRectangle_segs = CR_saved[3]
format "failures: %\n" CR_fails.count
for f in CR_fails do format "FAIL %\n" f
