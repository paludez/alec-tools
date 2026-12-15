-- BBox, Distribute and Measure Angle share one caddy pattern: it opens at once, hint when nothing is selected,
-- Reset / OK / Cancel buttons, the help icon, Enter = OK, right click = Cancel. Esc = Cancel on every caddy, the popups at the mouse,
-- Max Settings and the toolbar editor too. A left click in a viewport and a running measurement need the user's mouse and are not covered here.

global AlecDimension_defaultsFile = getDir #temp + "/AlecDimStyles_none.json"  -- the built-in styles, not the user's defaults
deleteFile AlecDimension_defaultsFile
global CP_value = undefined
global CP_boxes
fn CP_py code = (CP_value = undefined; python.Execute code; CP_value)

python.Execute "import AlecTools_caddy\nfrom PySide6 import QtCore, QtGui, QtWidgets"
python.Execute @"
def cp_caddy():
    for c in AlecTools_caddy.GetQMaxMainWindow().findChildren(QtWidgets.QFrame, 'AlecToolsCaddy'):
        if c.isVisible():
            return c

def cp_buttons():
    c = cp_caddy()
    rt.CP_value = '|'.join(sorted(b.objectName() for b in c.findChildren(QtWidgets.QPushButton) if b.objectName() in ('ok', 'cancel', 'reset')))

def cp_band():
    row = cp_caddy().title_row
    names = [row.itemAt(i).widget().objectName() for i in range(row.count()) if row.itemAt(i).widget() is not None]
    rt.CP_value = '|'.join(n for n in names if n in ('ok', 'cancel', 'reset'))

def cp_help():
    rt.CP_value = len(cp_caddy().findChildren(AlecTools_caddy.HelpIcon))

def cp_click_help():
    icon = cp_caddy().findChildren(AlecTools_caddy.HelpIcon)[0]
    e = QtGui.QMouseEvent(QtCore.QEvent.MouseButtonPress, QtCore.QPointF(2, 2), QtCore.QPointF(2, 2), QtCore.Qt.LeftButton, QtCore.Qt.LeftButton, QtCore.Qt.NoModifier)
    icon.mousePressEvent(e)
    rt.CP_value = True

def cp_right_click():
    c = cp_caddy()
    e = QtGui.QMouseEvent(QtCore.QEvent.MouseButtonPress, QtCore.QPointF(2, 2), QtCore.QPointF(2, 2), QtCore.Qt.RightButton, QtCore.Qt.RightButton, QtCore.Qt.NoModifier)
    if hasattr(c, 'right_on_caddy'):
        c.right_on_caddy()
    else:
        c.mousePressEvent(e)
    rt.CP_value = True

def cp_enter():
    c = cp_caddy()
    c.keyPressEvent(QtGui.QKeyEvent(QtCore.QEvent.KeyPress, QtCore.Qt.Key_Return, QtCore.Qt.NoModifier))
    rt.CP_value = True

# Esc as a key event, sent to the caddy or to a child of it (a text box when it has one), which passes it up
def cp_escape(child):
    c = cp_caddy()
    target = c
    if child:
        target = (c.findChildren(QtWidgets.QLineEdit) or c.findChildren(QtWidgets.QPushButton))[0]
        target.setFocus()
    QtWidgets.QApplication.sendEvent(target, QtGui.QKeyEvent(QtCore.QEvent.KeyPress, QtCore.Qt.Key_Escape, QtCore.Qt.NoModifier))
    rt.CP_value = True

# what the key watcher posts for an Esc on a caddy without a text box
def cp_escape_watched():
    c = cp_caddy()
    QtWidgets.QApplication.sendEvent(c, QtCore.QEvent(c.CANCEL_EVENT))
    rt.CP_value = True

def cp_layer_popup():
    popups = [w for w in AlecTools_caddy.GetQMaxMainWindow().findChildren(QtWidgets.QFrame, 'AlecToolsCaddy') if type(w).__name__ == 'MoveToLayerPopup' and w.isVisible()]
    for popup in popups:
        popup.close()
    rt.CP_value = len(popups)

def cp_tags():
    rt.CP_value = len([t for t in AlecTools_caddy.GetQMaxMainWindow().findChildren(QtWidgets.QFrame, 'AlecToolsPickTag') if t.isVisible()])

def cp_hide_hint():
    AlecTools_caddy.hide_hint('Select objects first')
    rt.CP_value = True

# stands in for the mouse during a real run: a Qt timer keeps firing while a tool waits, a redraw callback only when a viewport redraws
cp_timer = QtCore.QTimer()
cp_timer.setInterval(100)
cp_timer.timeout.connect(lambda: rt.CP_tick())
"

global CP_driver = undefined
fn CP_tick = if CP_driver != undefined do CP_driver()

fn CP_hintTest tl call =
(
	clearSelection()
	AlecTools_closeCaddy()
	execute call
	T_check (tl + " nothing selected: no caddy") (AlecTools_caddyOpen == "")
	T_check (tl + " nothing selected: hint shown") ((CP_py "cp_tags()") == 1)
	CP_py "cp_hide_hint()"
	T_check (tl + " hint goes") ((CP_py "cp_tags()") == 0)
)

-- the caddy is open: buttons, help, a click on the help icon
fn CP_commonTest tl section =
(
	T_check (tl + " caddy open") (AlecTools_caddyOpen == section)
	T_check (tl + " buttons Reset OK Cancel") ((CP_py "cp_buttons()") == "cancel|ok|reset")
	T_check (tl + " buttons in the title band, Reset before OK") ((CP_py "cp_band()") == "reset|ok|cancel")
	T_check (tl + " help icon") ((CP_py "cp_help()") == 1)
	T_check (tl + " help icon click") ((CP_py "cp_click_help()") == true)
)

fileIn (AlecTools_path "tools/create/bbox.ms")
fileIn (AlecTools_path "tools/transform/distribute.ms")
fileIn (AlecTools_path "tools/measure/measureAngle.ms")
fileIn (AlecTools_path "tools/measure/measureAngleDialog.ms")

CP_hintTest "BBox" "AlecBBox_run()"
CP_hintTest "Distribute" "AlecDistribute_run()"

CP_boxes = for i = 1 to 3 collect Box name:("CP_box" + i as string) pos:[i * 40, 0, 0]

-- BBox: right click cancels, Enter keeps the cages
select CP_boxes
AlecBBox_open()
CP_commonTest "BBox" "BBox"
T_check "BBox preview cage" ((getNodeByName "BBox") != undefined)
CP_py "cp_right_click()"
T_check "BBox right click closes" (AlecTools_caddyOpen == "")
T_check "BBox right click removes the preview" ((getNodeByName "BBox") == undefined)
AlecBBox_open()
CP_py "cp_enter()"
T_check "BBox Enter closes" (AlecTools_caddyOpen == "")
T_check "BBox Enter keeps the cage" ((getNodeByName "BBox") != undefined)
delete (getNodeByName "BBox")
AlecBBox_open()
(python.import "AlecTools_caddy").accept_open()
T_check "BBox viewport left click is OK" (AlecTools_caddyOpen == "" and (getNodeByName "BBox") != undefined)
delete (getNodeByName "BBox")
if LayerManager.getLayerFromName "BBox helpers" != undefined do LayerManager.deleteLayerByName "BBox helpers"

-- Distribute
select CP_boxes
CP_boxes[3].pos = [200, 0, 0]
AlecDistribute_open()
CP_commonTest "Distribute" "Distribute"
CP_py "cp_right_click()"
T_check "Distribute right click closes" (AlecTools_caddyOpen == "")
T_check "Distribute right click puts the objects back" (CP_boxes[3].pos.x == 200 and CP_boxes[2].pos.x == 80)
AlecDistribute_open()
CP_py "cp_enter()"
T_check "Distribute Enter closes" (AlecTools_caddyOpen == "")
T_check "Distribute Enter distributes" (abs (CP_boxes[2].pos.x - 120) < 0.01)

-- Measure Angle: the caddy only (the measurement needs the mouse)
python.ExecuteFile (AlecTools_path "tools/measure/measureAngleCaddy.py")
CP_commonTest "MeasureAngle" "MeasureAngle"
T_check "MeasureAngle has no Start button" ((CP_py "rt.CP_value = len([b for b in cp_caddy().findChildren(QtWidgets.QPushButton) if b.text() == 'Start'])") == 0)
CP_py "cp_right_click()"
T_check "MeasureAngle right click closes" (AlecTools_caddyOpen == "")
python.ExecuteFile (AlecTools_path "tools/measure/measureAngleCaddy.py")
CP_py "cp_enter()"
T_check "MeasureAngle Enter closes" (AlecTools_caddyOpen == "")

-- Esc is Cancel on every caddy, sent to the caddy itself and to a child that has the focus (a real key press is a hand check)
fn CP_escTest tl section child =
(
	T_check (tl + " caddy open") (AlecTools_caddyOpen == section)
	CP_py ("cp_escape(" + (if child then "True" else "False") + ")")
	T_check (tl + " Esc" + (if child then " from a child" else "") + " closes") (AlecTools_caddyOpen == "")
)

select CP_boxes
AlecBBox_open()
CP_escTest "BBox" "BBox" false
T_check "BBox Esc removes the preview" ((getNodeByName "BBox") == undefined)
AlecBBox_open()
CP_escTest "BBox" "BBox" true
T_check "BBox Esc from a child removes the preview" ((getNodeByName "BBox") == undefined)

CP_boxes[3].pos = [300, 0, 0]
AlecDistribute_open()
CP_escTest "Distribute" "Distribute" true
T_check "Distribute Esc puts the objects back" (CP_boxes[3].pos.x == 300 and abs (CP_boxes[2].pos.x - 120) < 0.01)
CP_boxes[3].pos = [200, 0, 0]

python.ExecuteFile (AlecTools_path "tools/measure/measureAngleCaddy.py")
CP_escTest "MeasureAngle" "MeasureAngle" true

global CP_usBox = Box length:30 width:40 height:20
addModifier CP_usBox (TurboSmooth iterations:1)
select CP_usBox
AlecTools_runTool "model/unsubdivide.ms" "AlecUnsubdivide_open()"
CP_escTest "Unsubdivide" "Unsubdivide" true
delete CP_usBox

-- the create tools: the caddy of every type
fileIn (AlecTools_path "tools/create/createBox.ms")
fileIn (AlecTools_path "tools/create/createCylinder.ms")
for family in #(#("CreateBox", AlecCreateBox_shapes()), #("CreateCylinder", AlecCreateCylinder_shapes())) do
	for shape in family[2] do
	(
		AlecTools_createShape = shape
		AlecTools_createTyped = #()
		python.ExecuteFile (AlecTools_path ("tools/" + shape.caddy))
		CP_escTest (family[1] + " " + shape.name) family[1] true
	)

fileIn (AlecTools_path "tools/create/polyline.ms")
AlecPolyline_reset()
python.ExecuteFile (AlecTools_path "tools/create/polylineCaddy.py")
CP_escTest "Polyline" "Polyline" true

fileIn (AlecTools_path "tools/transform/typeTransform.ms")
for mode in #(#move, #rotate, #scale) do
(
	select CP_boxes
	local before = CP_boxes[1].transform
	AlecTypeTransform_run mode
	AlecTypeTransform_preview [50, 50, 50]
	T_check ((AlecTypeTransform_name()) + " preview changes the selection") (CP_boxes[1].transform != before)
	CP_escTest (AlecTypeTransform_name()) (AlecTypeTransform_name()) true
	T_check ((AlecTypeTransform_name()) + " Esc puts the selection back") (CP_boxes[1].transform == before)
)

select CP_boxes
AlecBBox_open()
T_check "BBox key watcher runs" ((CP_py "rt.CP_value = cp_caddy().key_timer.isActive()") == true)
AlecTools_showPickTag "CP pick"
T_check "pick tag is seen (Esc then belongs to the pick)" ((CP_py "rt.CP_value = AlecTools_caddy.pick_tag_shown()") == true)
AlecTools_hidePickTag()
T_check "pick tag gone" ((CP_py "rt.CP_value = AlecTools_caddy.pick_tag_shown()") == false)
CP_py "cp_escape_watched()"
T_check "BBox Esc seen by the key watcher closes" (AlecTools_caddyOpen == "" and (getNodeByName "BBox") == undefined)

fileIn (AlecTools_path "tools/scene/moveToLayer.ms")
AlecMoveToLayer_run()
T_check "Move to Layer opens" ((CP_py "cp_layer_popup()") == 1)

python.ExecuteFile (AlecTools_path "tools/transform/transformPopup.py")
CP_escTest "Transform Popup" "Transform Popup" true
python.ExecuteFile (AlecTools_path "tools/material/materialCreatePopup.py")
CP_escTest "Material Create" "Material Create" true
python.ExecuteFile (AlecTools_path "tools/setup/maxSettings.py")
CP_escTest "Max Settings" "Max Settings" true
python.ExecuteFile (AlecTools_path "tools/setup/toolbarEditor.py")
CP_escTest "Toolbar Editor" "Toolbar Editor" true

-- the real runs, with the mouse replaced by a timer (CP_tick) that acts once a tool is running (a tool waits for a click, so the run only returns
-- when it ends). BBox / Distribute: the click tool is paused once (a pick), then a left click is OK. Measure Angle: an option changes once
-- (Faces), then the measurement ends as a right click would
global CP_step = 0
global CP_seen = 0
global CP_mode = ""

fn CP_onClickTool =
(
	if AlecTools_clickActive do
	(
		CP_step += 1
		if CP_step == 1 then AlecTools_clickPause()
		else
		(
			CP_driver = undefined
			(python.import "AlecTools_caddy").accept_open()
			max select
		)
	)
)

fn CP_onMeasure =
(
	if AlecTools_toolDraw != undefined do
	(
		CP_seen += 1
		if CP_step == 0 and CP_seen >= 3 then
		(
			CP_step = 1
			AlecMeasureAngle_restart 3 1
		)
		else if CP_step == 1 and AlecMeasureAngle_mode == #faces do
		(
			CP_step = 2
			CP_driver = undefined
			CP_mode = AlecMeasureAngle_mode as string
			max select
		)
	)
)

fn CP_realRun label runFn callback =
(
	CP_step = 0
	CP_seen = 0
	CP_driver = callback
	python.Execute "cp_timer.start()"
	local err = try (runFn(); "") catch (getCurrentException())
	python.Execute "cp_timer.stop()"
	CP_driver = undefined
	T_check (label + " real run returns without an error " + err) (err == "")
	T_check (label + " real run: tool restarted once, ended") (CP_step >= 2)
	T_check (label + " real run: caddy closed") (AlecTools_caddyOpen == "")
)

select CP_boxes
CP_realRun "BBox" AlecBBox_run CP_onClickTool
T_check "BBox real run: left click kept the cage" ((getNodeByName "BBox") != undefined)
if (getNodeByName "BBox") != undefined do delete (getNodeByName "BBox")
if LayerManager.getLayerFromName "BBox helpers" != undefined do LayerManager.deleteLayerByName "BBox helpers"

CP_boxes[3].pos = [200, 0, 0]
select CP_boxes
CP_realRun "Distribute" AlecDistribute_run CP_onClickTool
T_check "Distribute real run: left click distributed" (abs (CP_boxes[2].pos.x - 120) < 0.01)

clearSelection()
CP_realRun "MeasureAngle" AlecMeasureAngle_run CP_onMeasure
T_check "MeasureAngle real run: restarted in Faces mode" (CP_mode == "faces")

-- the dimension caddies: create, edit and Settings (Reset OK Cancel); Esc cancels each, Enter keeps Settings
fileIn (AlecTools_path "tools/dimension/dimensionSettings.ms")
fileIn (AlecTools_path "tools/dimension/dimension.ms")
AlecDimension_kind = #linear
AlecDimension_section = "DimensionLinear"
AlecDimension_session = undefined
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
CP_commonTest "Dimension create" "DimensionLinear"
CP_escTest "Dimension create" "DimensionLinear" true

global CP_dim = AlecDimension_create "linear" (matrix3 1) #([0, 0, 0], [100, 0, 0]) offset:20.0
for child in #(true, false) do
(
	AlecDimension_editOpen #(CP_dim)
	python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
	T_check "Dimension edit buttons Reset OK Cancel, help" ((CP_py "cp_buttons()") == "cancel|ok|reset" and (CP_py "cp_help()") == 1)
	AlecDimension_editSet "textRotate" 30.0
	CP_escTest "Dimension edit" "DimensionLinear" child
	T_check "Dimension edit Esc puts it back" ((AlecDimension_data CP_dim).textRotate == 0.0 and AlecDimension_session == undefined)
)

for child in #(true, false) do
(
	AlecDimensionSettings_open()
	python.ExecuteFile (AlecTools_path "tools/dimension/dimensionSettingsCaddy.py")
	T_check "Dimension Settings buttons Reset OK Cancel, help" ((CP_py "cp_buttons()") == "cancel|ok|reset" and (CP_py "cp_help()") == 1)
	local endBefore = AlecDimensionSettings_copy.styles["Standard"]["endSize"]
	AlecDimensionSettings_set "Standard" "endSize" 9.0
	CP_escTest "Dimension Settings" "DimensionSettings" child
	T_check "Dimension Settings Esc drops the changes" (AlecDimensionSettings_copy == undefined and (AlecDimension_styleCopyOpen()).before["Standard"]["endSize"] == endBefore)
)
AlecDimensionSettings_open()
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionSettingsCaddy.py")
AlecDimensionSettings_set "Standard" "endSize" 9.0
CP_py "cp_enter()"
T_check "Dimension Settings Enter keeps" (AlecTools_caddyOpen == "" and (AlecDimension_styles())["Standard"]["endSize"] == 9.0)
delete (for o in objects where AlecDimension_data o != undefined or isProperty o #alecDimStyles collect o)

-- S, F3, F4 run Max's actions from a caddy: S in a value box toggles the snaps, in a text box it is typed
python.Execute @"
def cp_max_key(text_box):
    c = cp_caddy()
    box = QtWidgets.QLineEdit(c) if text_box else AlecTools_caddy.ValueField(0.0, 2, 0.0, lambda: None, None)
    event = QtGui.QKeyEvent(QtCore.QEvent.KeyPress, QtCore.Qt.Key_S, QtCore.Qt.NoModifier, 's')
    rt.CP_value = c.max_keys.eventFilter(box, event)
"
AlecDimensionSettings_open()
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionSettingsCaddy.py")
global CP_snapWas = snapMode.active
T_check "S in a value box is taken" ((CP_py "cp_max_key(False)") == true)
T_check "S in a value box toggles the snaps" (snapMode.active != CP_snapWas)
T_check "S in a text box is typed" ((CP_py "cp_max_key(True)") == false)
snapMode.active = CP_snapWas
AlecTools_closeCaddy()

-- the toolbar: the button of the open caddy is pressed; one caddy, several macros: the type or mode tells which
python.Execute @"
import AlecToolbar
from qtmax import GetQMaxMainWindow
def cp_bar_matches():
    bar = GetQMaxMainWindow().findChild(QtWidgets.QToolBar, AlecToolbar.OBJECT_NAME)
    section = str(rt.AlecTools_caddyOpen)
    variant = AlecToolbar.open_variant(section)
    caddies = [a for a in bar.actions() if a.data() in AlecToolbar.CADDY_MACROS]
    return len(caddies) > 0 and all(a.isChecked() == AlecToolbar.caddy_pressed(a.data(), section, variant) for a in caddies)
def cp_pressed(name, section, variant):
    rt.CP_value = AlecToolbar.caddy_pressed(name, section, variant)
"
python.ExecuteFile (AlecTools_path "tools/measure/measureAngleCaddy.py")
T_check "toolbar: Measure Angle macro opens its caddy" ((CP_py "rt.CP_value = AlecToolbar.CADDY_MACROS.get('MeasureAngle') == ('MeasureAngle', None)") == true)
T_check "toolbar: Measure Angle pressed while open" ((CP_py "cp_pressed('MeasureAngle', str(rt.AlecTools_caddyOpen), None)") == true)
T_check "toolbar: buttons match the open caddy" ((CP_py "rt.CP_value = cp_bar_matches()") == true)
AlecTools_closeCaddy()
T_check "toolbar: Measure Angle not pressed once closed" ((CP_py "cp_pressed('MeasureAngle', str(rt.AlecTools_caddyOpen), None)") == false)
T_check "toolbar: buttons match with no caddy open" ((CP_py "rt.CP_value = cp_bar_matches()") == true)
T_check "toolbar: Rectangle pressed for its type" ((CP_py "cp_pressed('CreateRectangle', 'CreateBox', 'Rectangle')") == true)
T_check "toolbar: Box not pressed for Rectangle" ((CP_py "cp_pressed('CreateBox', 'CreateBox', 'Rectangle')") == false)
T_check "toolbar: Box pressed for Plane" ((CP_py "cp_pressed('CreateBox', 'CreateBox', 'Plane')") == true)
T_check "toolbar: Rotate Bar pressed in rotate" ((CP_py "cp_pressed('RotateBar', 'Transform Bar', 'rotate')") == true)
T_check "toolbar: Move Bar not pressed in rotate" ((CP_py "cp_pressed('MoveBar', 'Transform Bar', 'rotate')") == false)

delete CP_boxes
AlecTools_closeCaddy()
T_check "escapeEnable is still off" (escapeEnable == false)
T_end()
