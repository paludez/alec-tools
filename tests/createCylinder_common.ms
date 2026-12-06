-- Shared setup of the createCylinder tests (tests/createCylinder_*_test.ms): helpers, the start state, what is put back at the end.

global CC_value = undefined
global CC_py = fn py code = (CC_value = undefined; python.Execute code; CC_value)
global CC_bounds = fn bounds n = nodeGetBoundingBox n (matrix3 1)
global CC_screen = fn screen p = (gw.setTransform (matrix3 1); local s = gw.wTransPoint p; [s.x, s.y])

fileIn (AlecTools_path "tools/create/createCylinder.ms")
global CC_saved = #(AlecTools_ucs, AlecTools_recallSettings "Create" (AlecTools_CreateSettings()), deepCopy AlecCreateCylinder_segs)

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

AlecTools_createShapes = AlecCreateCylinder_shapes()
AlecTools_createShape = AlecTools_createShapes[1]
AlecTools_createOptions = AlecTools_CreateSettings()
AlecTools_ucs = matrix3 1
AlecTools_ucsPlane = #top
AlecTools_createReset()
global CC_count = objects.count
global CC_made
global CC_frame = transMatrix [10, 20, 0]

-- last lines of each test: the UCS, the Create settings and the segments of this session put back
global CC_finish = fn finish =
(
	AlecTools_closeCaddy()
	AlecTools_ucs = CC_saved[1]
	AlecTools_createOptions = CC_saved[2]
	AlecTools_rememberSettings "Create" CC_saved[2]
	AlecCreateCylinder_segs = CC_saved[3]
	T_end()
)
