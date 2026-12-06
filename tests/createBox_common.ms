-- Shared setup of the createBox tests (tests/createBox_*_test.ms): helpers, the start state, what is put back at the end.

global CB_value = undefined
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
global CB_saved = #(AlecTools_ucs, AlecTools_recallSettings "Create" (AlecTools_CreateSettings()), deepCopy AlecCreateBox_segs)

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

AlecTools_createShapes = AlecCreateBox_shapes()
AlecTools_createShape = AlecTools_createShapes[1]
AlecTools_createOptions = AlecTools_CreateSettings()
AlecTools_ucs = matrix3 1
AlecTools_ucsPlane = #top
AlecTools_createReset()
global CB_count = objects.count
global CB_made

-- last lines of each test: the UCS, the Create settings and the segments of this session put back
global CB_finish = fn finish =
(
	AlecTools_closeCaddy()
	AlecTools_ucs = CB_saved[1]
	AlecTools_createOptions = CB_saved[2]
	AlecTools_rememberSettings "Create" CB_saved[2]
	AlecCreateBox_segs = CB_saved[3]
	T_end()
)
