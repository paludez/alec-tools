-- Dimension styles (tools/dimension/dimensionSettings.ms, dimensionSettingsCaddy.py): helpers combined (also by a merge), the
-- copy the Settings caddy changes (New, Rename, Delete, values), OK rebuilds only what changed and keeps overrides, Cancel drops it,
-- Save as default (what a new scene starts with), the style of new and edited dimensions, the live preview of picked dimensions, the macro and its tool.

-- the default styles go to a file of the test, not the user's
global AlecDimension_defaultsFile = getDir #temp + "/AlecDimStyles_test.json"
deleteFile AlecDimension_defaultsFile
fileIn (AlecTools_path "tools/dimension/dimensionSettings.ms")
fileIn (AlecTools_path "tools/dimension/dimension.ms")

global S_helpers = fn helperList = for h in helpers where isProperty h #alecDimStyles collect h
global S_dims = fn dims = for o in objects where AlecDimension_data o != undefined collect o
global S_linear = fn linear style = AlecDimension_create "linear" (matrix3 1) #([0, 0, 0], [100, 0, 0]) offset:20.0 styleName:style
global S_resolved = fn resolved n key = (AlecDimension_fromJson (AlecDimension_data n).resolved)[key]
global S_setStyles = fn setStyles d = (AlecDimension_settingsNode()).alecDimStyles = AlecDimension_toJson d
global S_style = fn style key value = (local d = AlecDimension_standard(); d[key] = value; d)
global S_py = fn py code = python.Execute ("import AlecTools_caddy as _c\n_d = _c.open_caddies()[0]\n" + code)
global S_clean = fn clean = delete (for o in objects where AlecDimension_data o != undefined or isProperty o #alecDimStyles collect o)

-- two helpers become one: the kept one's styles win, the other's new names are added
global S_h1 = AlecDimension_settingsNode()
S_setStyles (Dictionary #string #("Standard", AlecDimension_standard()) #("A", S_style "endSize" 4.0))
global S_h2 = Point()
custAttributes.add S_h2 AlecDimension_settingsDef
S_h2.alecDimStyles = AlecDimension_toJson (Dictionary #string #("A", S_style "endSize" 9.0) #("B", S_style "endSize" 6.0))
AlecDimension_combineHelpers #(S_h2)
global S_st = AlecDimension_styles()
T_check "combine: one helper, the scene's kept" ((S_helpers()).count == 1 and isValidNode S_h1 and not isValidNode S_h2)
T_check "combine: the scene's A wins, B added" (S_st["A"]["endSize"] == 4.0 and hasDictValue S_st "B" and hasDictValue S_st "Standard")
T_check "style names sorted, Standard in" ((AlecDimension_styleNames()) as string == #("A", "B", "Standard") as string)

-- a merge that brings a second helper leaves one
S_clean()
global S_file = getDir #temp + "/AlecDimMerge_test.max"
global S_mh = AlecDimension_settingsNode()
S_setStyles (Dictionary #string #("Standard", AlecDimension_standard()) #("Other", S_style "endType" "dot"))
global S_md = S_linear "Other"
saveNodes #(S_mh, S_md) S_file quiet:true
S_clean()
S_mh = AlecDimension_settingsNode()
S_setStyles (Dictionary #string #("Standard", AlecDimension_standard()) #("Mine", S_style "endType" "arrow"))
mergeMaxFile S_file #mergeDups #useSceneMtlDups #noRedraw quiet:true
-- counted before any style is read: reading them would combine the helpers too
T_check "merge: one helper, the scene's" ((S_helpers()).count == 1 and isValidNode S_mh)
S_st = AlecDimension_styles()
T_check "merge: both files' styles" (hasDictValue S_st "Other" and hasDictValue S_st "Mine" and (S_dims()).count == 1)
deleteFile S_file
S_clean()

-- the Settings copy: OK rebuilds what changed, keeps overrides
AlecDimension_settingsNode()
S_setStyles (Dictionary #string #("Standard", AlecDimension_standard()) #("Big", S_style "endSize" 10.0))
global S_a = S_linear "Standard"
global S_b = S_linear "Standard"
global S_c = S_linear "Big"
global S_ca = AlecDimension_data S_b
S_ca.overrides = AlecDimension_toJson (Dictionary #string #("endType", "dot"))
S_ca.overridesOn = #("endType")
AlecDimension_build S_b
global S_bCount = polyop.getNumVerts S_b
global S_aCount = polyop.getNumVerts S_a
AlecDimensionSettings_open()
AlecDimensionSettings_set "Standard" "endType" "arrow"
T_check "copy: the helper is not changed yet" ((AlecDimension_styles())["Standard"]["endType"] == "tick")
AlecDimensionSettings_apply()
T_check "OK: Standard changed in the helper" ((AlecDimension_styles())["Standard"]["endType"] == "arrow" and AlecDimensionSettings_styles == undefined)
T_check "OK: a dimension of the style follows" (S_resolved S_a "endType" == "arrow" and polyop.getNumVerts S_a != S_aCount)
T_check "OK: an override is kept" (findItem S_ca.overridesOn "endType" > 0 and polyop.getNumVerts S_b == S_bCount)
T_check "OK: another style's dimension untouched" (S_resolved S_c "endSize" == 10.0 and (AlecDimension_data S_c).styleName == "Big")

-- New, Rename, Delete
AlecDimensionSettings_open()
T_check "used by" (AlecDimensionSettings_usedBy "Big" == 1 and AlecDimensionSettings_usedBy "Standard" == 2)
AlecDimensionSettings_add "Small" "Big"
AlecDimensionSettings_set "Small" "endSize" 1.0
T_check "new: a copy, its own values" (AlecDimensionSettings_styles["Big"]["endSize"] == 10.0 and AlecDimensionSettings_styles["Small"]["endSize"] == 1.0 and AlecDimensionSettings_usedBy "Small" == 0)
AlecDimensionSettings_rename "Big" "Large"
AlecDimensionSettings_apply()
T_check "rename: the dimension follows the new name" ((AlecDimension_data S_c).styleName == "Large" and S_resolved S_c "endSize" == 10.0)
T_check "rename: helper has Large and Small, no Big" (hasDictValue (AlecDimension_styles()) "Large" and hasDictValue (AlecDimension_styles()) "Small" and not hasDictValue (AlecDimension_styles()) "Big")
AlecDimensionSettings_open()
AlecDimensionSettings_delete "Large"
AlecDimensionSettings_apply()
T_check "delete: its dimension goes to Standard" ((AlecDimension_data S_c).styleName == "Standard" and S_resolved S_c "endType" == "arrow" and not hasDictValue (AlecDimension_styles()) "Large")

-- the caddy: a value, Save as default, Cancel
AlecDimensionSettings_open()
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionSettingsCaddy.py")
T_check "caddy opens" (AlecTools_caddyOpen == "DimensionSettings")
S_py "_d.choose('Small')\n[r for r in _d.style_rows if r.key == 'endSize'][0].field.enter(2.5)"
T_check "caddy: a value goes into the copy" (AlecDimensionSettings_styles["Small"]["endSize"] == 2.5)
S_py "_d.save_default()"
global S_defaults = AlecDimension_defaultStyles()
T_check "saved as default: the styles, values and Ø kept" (hasDictValue S_defaults "Small" and S_defaults["Small"]["endSize"] == 2.5 and S_defaults["Standard"]["prefixD"] == bit.intAsChar 216)
S_py "_d.choose('Standard')\n[r for r in _d.style_rows if r.key == 'textHeight'][0].field.enter(20.0)"
AlecTools_closeCaddy()
T_check "caddy Cancel: nothing written" (AlecDimensionSettings_styles == undefined and (AlecDimension_styles())["Standard"]["textHeight"] == 7.0 and (AlecDimension_styles())["Small"]["endSize"] == 1.0)

-- the style of new and edited dimensions
AlecTools_rememberSettings "Dimension style" "Small"
T_check "create: the chosen style" (AlecDimension_currentStyle() == "Small")
AlecTools_rememberSettings "Dimension style" "Gone"
T_check "create: a style that is gone gives Standard" (AlecDimension_currentStyle() == "Standard")
AlecTools_forgetSettings()
AlecDimension_editOpen #(S_a)
AlecDimension_editSet "styleName" "Small"
T_check "edit: style live" ((AlecDimension_data S_a).styleName == "Small" and S_resolved S_a "endSize" == 1.0)
T_check "edit: info has the style" ((AlecDimension_fromJson (AlecDimension_editInfo()))["styleName"] == "Small")
AlecDimension_editEnd()
T_check "edit cancel: style back" ((AlecDimension_data S_a).styleName == "Standard")

-- live preview: the picked dimensions show the copy, unrecorded; Cancel puts them back, OK keeps it (its undo is a hand check: a
-- run through MCP is one undo record)
global S_value = undefined
global S_get = fn get code = (S_py ("_c.rt.S_value = " + code); S_value)
global S_pix = fn pix p = (gw.setTransform (matrix3 1); local s = gw.wTransPoint p; [s.x, s.y])
S_b.pos = [0, 200, 0]
S_c.pos = [0, 400, 0]
(AlecDimension_data S_c).styleName = "Small"
AlecDimension_build S_c
viewport.setType #view_top
select #(S_a, S_b, S_c)
max zoomext sel
clearSelection()
AlecDimensionSettings_open()
AlecDimensionSettings_shown = #(S_c, S_a)
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionSettingsCaddy.py")
T_check "preview: the caddy shows the first picked one's style" (S_get "_d.current" == "Small")
T_check "tick thickness on for a tick style" (S_get "[r for r in _d.style_rows if r.key == 'endThick'][0].editor.isEnabled()" == true)
S_py "[r for r in _d.style_rows if r.key == 'endSize'][0].field.enter(7.0)"
S_py "_d.choose('Standard')\n[r for r in _d.style_rows if r.key == 'textHeight'][0].field.enter(20.0)"
T_check "tick thickness off for an arrow style" (S_get "[r for r in _d.style_rows if r.key == 'endThick'][0].editor.isEnabled()" == false)
T_check "preview: picked dimensions show the copy" (S_resolved S_c "endSize" == 7.0 and S_resolved S_a "textHeight" == 20.0)
T_check "preview: not picked, helper untouched" (S_resolved S_b "textHeight" == 7.0 and (AlecDimension_styles())["Standard"]["textHeight"] == 7.0)
T_check "pick: the dimension under the mouse" (AlecDimensionSettings_dimensionAt (S_pix [30, 220, 0]) == S_b)
AlecDimensionSettings_click (S_pix [30, 220, 0]) false
T_check "click: only it shows the copy, selected" (S_resolved S_b "textHeight" == 20.0 and S_resolved S_a "textHeight" == 7.0 and S_resolved S_c "endSize" == 1.0 and selection.count == 1 and selection[1] == S_b)
AlecDimensionSettings_click (S_pix [30, 420, 0]) true
T_check "Ctrl click: added, the caddy on its style" (S_resolved S_c "endSize" == 7.0 and S_resolved S_b "textHeight" == 20.0 and S_get "_d.current" == "Small")
AlecDimensionSettings_click (S_pix [30, 220, 0]) true
T_check "Ctrl click again: taken away" (S_resolved S_b "textHeight" == 7.0 and AlecDimensionSettings_shown.count == 1)
AlecDimensionSettings_click (S_pix [50, 110, 0]) false
T_check "click on nothing: none shows it" (S_resolved S_c "endSize" == 1.0 and AlecDimensionSettings_shown.count == 0 and selection.count == 0)
AlecDimensionSettings_click (S_pix [30, 20, 0]) false
AlecTools_closeCaddy()
T_check "Cancel: the picked one back, nothing written" (S_resolved S_a "textHeight" == 7.0 and (AlecDimension_styles())["Standard"]["textHeight"] == 7.0)
AlecDimensionSettings_open()
AlecDimensionSettings_shown = #(S_a)
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionSettingsCaddy.py")
S_py "_d.choose('Standard')\n[r for r in _d.style_rows if r.key == 'textHeight'][0].field.enter(12.0)"
S_py "_d.choose('Small')\n_d.ok()"
T_check "OK: the style shown is the one of new dimensions" (AlecTools_recallSettings "Dimension style" "" == "Small")
T_check "OK: written and built" (AlecTools_caddyOpen == "" and (AlecDimension_styles())["Standard"]["textHeight"] == 12.0 and S_resolved S_a "textHeight" == 12.0)
S_setStyles (Dictionary #string #("Standard", AlecDimension_standard()) #("Small", S_style "endSize" 1.0))

-- the macro: the caddy, and its viewport tool once the mouse is off the caddy (here: a viewport corner); the caddy pauses the tool
-- (the mouse on it) without Cancel; the macro again cancels, and so does a stop of the tool (a right click)
global S_seen = #()
global S_note = fn note = append S_seen #(AlecTools_caddyOpen, AlecDimensionSettings_toolOn, AlecDimensionSettings_styles != undefined)
global S_later = fn later ms code = python.Execute ("from PySide6 import QtCore\nfrom pymxs import runtime as rt\nQtCore.QTimer.singleShot(" + ms as string + ", lambda: " + code + ")")
global S_pump = fn pump ms = (local t = timeStamp(); while timeStamp() - t < ms do (windows.processPostedMessages(); sleep 0.02))
python.Execute "import ctypes, AlecTools_caddy\n_r = AlecTools_caddy.view_rect()\nctypes.windll.user32.SetCursorPos(_r.left() + 20, _r.bottom() - 20)"
S_later 500 "rt.S_note()"
S_later 550 "rt.AlecDimensionSettings_pause()"
S_later 620 "rt.S_note()"
S_later 700 "rt.AlecDimensionSettings_set('Standard', 'textGap', 3.0)"
S_later 900 "rt.S_note()"
S_later 1000 "rt.execute('macros.run \"Alec Tools\" \"DimensionSettings\"')"
macros.run "Alec Tools" "DimensionSettings"
S_pump 1500
T_check "macro: caddy and tool on" (S_seen.count == 3 and S_seen[1][1] == "DimensionSettings" and S_seen[1][2] == true)
T_check "pause: the tool stops, the caddy stays, no Cancel" (S_seen.count == 3 and S_seen[2][1] == "DimensionSettings" and not S_seen[2][2] and S_seen[2][3])
T_check "after the pause the tool runs again" (S_seen.count == 3 and S_seen[3][1] == "DimensionSettings" and S_seen[3][2] == true)
T_check "macro again: both closed, nothing kept" (AlecTools_caddyOpen == "" and not AlecDimensionSettings_toolOn and (AlecDimension_styles())["Standard"]["textGap"] == 1.5)
S_later 700 "rt.AlecDimensionSettings_set('Standard', 'textGap', 3.0)"
S_later 1000 "rt.execute('max select')"
macros.run "Alec Tools" "DimensionSettings"
S_pump 1500
T_check "tool stopped (right click): Cancel" (AlecTools_caddyOpen == "" and (AlecDimension_styles())["Standard"]["textGap"] == 1.5)

setCommandPanelTaskMode #modify
AlecDimensionSettings_run()
T_check "panel: on Create while the caddy is open" (getCommandPanelTaskMode() == #create)
AlecTools_closeCaddy()
T_check "panel: back on Modify once it closes" (getCommandPanelTaskMode() == #modify)

S_clean()
T_check "a new scene's helper starts with the default styles" ((AlecDimension_styles())["Small"]["endSize"] == 2.5 and (AlecDimension_fromJson (AlecDimension_settingsNode()).alecDimStyles)["Small"]["endSize"] == 2.5)
S_clean()
deleteFile AlecDimension_defaultsFile
AlecDimension_defaultsFile = getDir #userScripts + "/AlecTools.dimstyles.json"
T_end()
