-- Settings - Overlays (tools/setup/overlaySettings.py, lib/prefs.ms): the outline read from AlecTools.ini at load, the caddy's live
-- change, Cancel, OK, Reset and toggle; the toolbar's Settings menu and that every default button is a real macro, field or menu.
-- The user's saved outline and current value are put back at the end.

global O_ini = AlecTools_iniFile()
global O_saved = getINISetting O_ini "Preferences" "labelOutline"
global O_value = AlecTools_labelOutline
global O_py = fn py code = python.Execute ("import AlecTools_caddy as _c\n_d = _c.open_caddies()[0]\n" + code)
global O_open = fn openIt = macros.run "Alec Tools" "OverlaySettings"

-- the ini read
delIniSetting O_ini "Preferences" "labelOutline"
T_check "readPref: nothing saved gives the default" (AlecTools_readPref "labelOutline" 3 == 3)
setINISetting O_ini "Preferences" "labelOutline" "abc"
T_check "readPref: no number gives the default" (AlecTools_readPref "labelOutline" 3 == 3)
setINISetting O_ini "Preferences" "labelOutline" "6"
fileIn (AlecTools_path "lib/prefs.ms")
T_check "load: the saved outline is used" (AlecTools_labelOutline == 6)

-- the caddy: live change, clamp, Cancel
O_open()
T_check "macro opens the Overlays caddy" (AlecTools_caddyOpen == "Overlays")
O_py "_d.outline.enter(8)"
T_check "a typed value applies at once" (AlecTools_labelOutline == 8)
O_py "_d.outline.enter(50)"
T_check "a value over 10 is held at 10" (AlecTools_labelOutline == 10)
O_py "_d.cancel()"
T_check "Cancel closes" (AlecTools_caddyOpen == "")
T_check "Cancel puts the old value back" (AlecTools_labelOutline == 6)

-- toggle
O_open()
O_open()
T_check "the macro again closes it" (AlecTools_caddyOpen == "" and AlecTools_labelOutline == 6)

-- Reset and OK
O_open()
O_py "_d.outline.enter(2)\n_d.ok()"
T_check "OK keeps the value" (AlecTools_labelOutline == 2 and AlecTools_caddyOpen == "")
T_check "OK saves it in the ini" (getINISetting O_ini "Preferences" "labelOutline" == "2")
O_open()
python.Execute "import AlecTools_caddy as _c\n_d = _c.open_caddies()[0]\n_d.findChild(_c.QtWidgets.QPushButton, 'reset').click()"
T_check "Reset gives 4" (AlecTools_labelOutline == 4)
O_py "_d.cancel()"

-- the toolbar: the Settings menu's items, and no default button without a macro, field or menu behind it
global O_texts = ""
global O_missing = ""
python.Execute "
import AlecToolbar, AlecToolbarFields
from pymxs import runtime as rt
from PySide6 import QtWidgets
_info = AlecToolbar.macro_info()
_m = QtWidgets.QMenu()
AlecToolbar.fill_menu(None, _m, AlecToolbar.MENUS['SettingsMenu']['items'], _info)
_texts = [a.text() for a in _m.actions() if not a.isSeparator()]
_missing = [n for n in AlecToolbar.default_names() if n not in _info and n not in AlecToolbarFields.FIELDS and n not in AlecToolbar.MENUS]
_missing += [n for n in AlecToolbar.menu_macros(AlecToolbar.MENUS['SettingsMenu']['items']) if n not in _info]
rt.O_texts = '|'.join(_texts)
rt.O_missing = '|'.join(_missing)
_m.deleteLater()
"
T_check "Settings menu: sections and items" (O_texts == "Alec Tools|Settings - Alec Tools|Settings - Overlays|Settings - Icon Browser|Tools|Dimension - Settings|Max|Settings - Max Settings")
T_check ("every default button is real (missing: " + O_missing + ")") (O_missing == "")

-- a label is drawn on a solid black box, padded by AlecTools_labelOutline (read from the viewport's pixels; its image is upside down)
global O_spot = undefined
global O_ext = undefined
global O_draw = fn draw =
(
	gw.setTransform (matrix3 1)
	O_spot = (gw.hTransPoint [0, 0, 0]) + [40, 40, 0]
	O_ext = [(gw.getTextExtent "8888").x, (gw.getTextExtent "|Agy").y]
	AlecTools_drawLabel [0, 0, 0] "8888" white [40, 40, 0]
	gw.enlargeUpdateRect #whole
	gw.updateScreen()
)
AlecTools_labelOutline = 6
registerRedrawViewsCallback O_draw
completeRedraw()
global O_dib = gw.getViewportDib()
unregisterRedrawViewsCallback O_draw
completeRedraw()
global O_px = fn px x y = (getPixels O_dib [x, O_dib.height - 1 - y] 1)[1]
global O_black = fn isBlack c = c.r < 10 and c.g < 10 and c.b < 10
-- the box's last pixels: right at the ink's end + 6, bottom at the "|Agy" height - 3 + 6
global O_right = O_spot.x + O_ext.x + 5
global O_bottom = O_spot.y + O_ext.y + 3
T_check "label box: black at its corners" (O_black (O_px (O_spot.x - 6) (O_spot.y - 8)) and O_black (O_px O_right O_bottom))
T_check "label box: not black past them" (not O_black (O_px (O_spot.x - 8) (O_spot.y - 10)) and not O_black (O_px (O_right + 2) (O_bottom + 2)))
T_check "label box: black between the text's strokes" (O_black (O_px (O_spot.x - 1) (O_spot.y + 5)))

-- the user's own value back
if O_saved == "" then delIniSetting O_ini "Preferences" "labelOutline" else setINISetting O_ini "Preferences" "labelOutline" O_saved
AlecTools_labelOutline = O_value
T_end()
