-- Dimension styles (tools/dimension/dimensionSettings.ms, dimensionSettingsCaddy.py): helpers combined (also by a merge), the
-- copy the Styles caddy changes (New, Rename, Delete, values), OK rebuilds only what changed and keeps overrides, Cancel drops it,
-- Save as default (what a new scene starts with), the style of new and edited dimensions, the live preview, Apply to selected / all,
-- Clear overrides, Select dimensions, the edit caddy's Save to style and New style from this, the macro (no viewport tool).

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
global S_th = (AlecDimension_standard())["textHeight"]  -- the built-in text height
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

-- the style copy: OK rebuilds what changed, keeps overrides
AlecDimension_settingsNode()
S_setStyles (Dictionary #string #("Standard", AlecDimension_standard()) #("Big", S_style "endSize" 10.0))
global S_a = S_linear "Standard"
global S_b = S_linear "Standard"
global S_c = S_linear "Big"
global S_ca = AlecDimension_data S_b
S_ca.overrides = AlecDimension_toJson (Dictionary #string #("endType", "dot"))
AlecDimension_build S_b
global S_bCount = polyop.getNumVerts S_b
global S_aCount = polyop.getNumVerts S_a
AlecDimensionSettings_open()
AlecDimensionSettings_set "Standard" "endType" "arrow"
T_check "copy: the helper is not changed yet" ((AlecDimension_styles())["Standard"]["endType"] == "tick")
AlecDimensionSettings_apply()
T_check "OK: Standard changed in the helper" ((AlecDimension_styles())["Standard"]["endType"] == "arrow" and AlecDimensionSettings_copy == undefined)
T_check "OK: a dimension of the style follows" (S_resolved S_a "endType" == "arrow" and polyop.getNumVerts S_a != S_aCount)
T_check "OK: an override is kept" ((AlecDimension_fromJson S_ca.overrides)["endType"] == "dot" and polyop.getNumVerts S_b == S_bCount)
T_check "OK: another style's dimension untouched" (S_resolved S_c "endSize" == 10.0 and (AlecDimension_data S_c).styleName == "Big")

-- New, Rename, Delete
AlecDimensionSettings_open()
T_check "used by" (AlecDimensionSettings_usedBy "Big" == 1 and AlecDimensionSettings_usedBy "Standard" == 2)
AlecDimensionSettings_add "Small" "Big"
AlecDimensionSettings_set "Small" "endSize" 1.0
T_check "new: a copy, its own values" (AlecDimensionSettings_copy.styles["Big"]["endSize"] == 10.0 and AlecDimensionSettings_copy.styles["Small"]["endSize"] == 1.0 and AlecDimensionSettings_usedBy "Small" == 0)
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
T_check "caddy: a value goes into the copy" (AlecDimensionSettings_copy.styles["Small"]["endSize"] == 2.5)
S_py "_d.save_default()"
global S_defaults = AlecDimension_defaultStyles()
T_check "saved as default: the styles, values and Ø kept" (hasDictValue S_defaults "Small" and S_defaults["Small"]["endSize"] == 2.5 and S_defaults["Standard"]["prefixD"] == bit.intAsChar 216)
S_py "_d.choose('Standard')\n[r for r in _d.style_rows if r.key == 'textHeight'][0].field.enter(20.0)"
AlecTools_closeCaddy()
T_check "caddy Cancel: nothing written" (AlecDimensionSettings_copy == undefined and (AlecDimension_styles())["Standard"]["textHeight"] == S_th and (AlecDimension_styles())["Small"]["endSize"] == 1.0)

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

-- live: every dimension of a changed style shows the copy, unrecorded; Cancel puts them back (OK's single undo step is a hand
-- check: a run through MCP is one undo record)
global S_value = undefined
global S_get = fn get code = (S_py ("_c.rt.S_value = " + code); S_value)
global S_over = fn over n = AlecDimension_fromJson (AlecDimension_data n).overrides
(AlecDimension_data S_c).styleName = "Small"
(AlecDimension_data S_c).overrides = AlecDimension_toJson (Dictionary #string #("endType", "dot"))
AlecDimension_build S_c
select S_c
AlecDimensionSettings_open()
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionSettingsCaddy.py")
T_check "caddy: the selected one's style, its use count" (S_get "_d.current" == "Small" and S_get "_d.used.text()" == "used by 1")
T_check "tick thickness on for a tick style" (S_get "[r for r in _d.style_rows if r.key == 'endThick'][0].editor.isEnabled()" == true)
S_py "[r for r in _d.style_rows if r.key == 'endSize'][0].field.enter(7.0)"
T_check "live: a value shows at once on this style's dimensions only" (S_resolved S_c "endSize" == 7.0 and S_resolved S_a "endSize" != 7.0 and S_resolved S_b "endSize" != 7.0)
S_py "_d.choose('Standard')\n[r for r in _d.style_rows if r.key == 'textHeight'][0].field.enter(20.0)"
T_check "tick thickness off for an arrow style" (S_get "[r for r in _d.style_rows if r.key == 'endThick'][0].editor.isEnabled()" == false)
T_check "live: Standard's dimensions, helper untouched" (S_resolved S_a "textHeight" == 20.0 and S_resolved S_b "textHeight" == 20.0 and S_resolved S_c "textHeight" == S_th and (AlecDimension_styles())["Standard"]["textHeight"] == S_th)
AlecTools_closeCaddy()
T_check "Cancel: the dimensions back, nothing written" (S_resolved S_c "endSize" == 1.0 and S_resolved S_a "textHeight" == S_th and AlecDimensionSettings_copy == undefined and (AlecDimension_styles())["Standard"]["textHeight"] == S_th)

-- Apply to selected, Clear overrides, Select dimensions, OK
AlecDimensionSettings_open()
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionSettingsCaddy.py")
select S_a
S_py "_d.choose('Small')\n_d.apply_selected()"
T_check "Apply to selected: shown with the style" (S_resolved S_a "endSize" == 1.0 and (AlecDimension_data S_a).styleName == "Standard")
S_py "_d.choose('Standard')\n_d.clear_overrides()"
S_py "_d.choose('Small')\n_d.select_dimensions()"
T_check "Select dimensions: exactly this style's" (selection.count == 2 and findItem (selection as array) S_a > 0 and findItem (selection as array) S_c > 0)
S_py "_d.ok()"
T_check "OK: Apply to selected kept, overrides cleared" ((AlecDimension_data S_a).styleName == "Small" and S_resolved S_a "endSize" == 1.0)
T_check "OK: Clear overrides only on this style" ((S_over S_b).keys.count == 0 and (S_over S_c)["endType"] == "dot")
T_check "Select dimensions: the selection stays" (selection.count == 2)

-- Apply to all
AlecDimensionSettings_open()
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionSettingsCaddy.py")
S_py "_d.choose('Standard')\n_d.apply_all_now()\n_d.ok()"
T_check "Apply to all: every style, no overrides" ((for n in S_dims() where (AlecDimension_data n).styleName != "Standard" or (S_over n).keys.count > 0 collect n).count == 0)

-- the edit caddy: Save to style, New style from this
AlecDimension_kind = #linear
AlecDimension_editOpen #(S_a)
AlecDimension_editOverride "textHeight" true 9.0
AlecDimension_editSaveToStyle()
T_check "Save to style: another dimension of the style shows it, the edited one has none" (S_resolved S_b "textHeight" == 9.0 and S_resolved S_a "textHeight" == 9.0 and (S_over S_a).keys.count == 0)
AlecDimension_editEnd()
T_check "Save to style, Cancel: dropped" (S_resolved S_b "textHeight" == S_th and (AlecDimension_styles())["Standard"]["textHeight"] == S_th)
AlecDimension_editOpen #(S_a)
AlecDimension_editOverride "textHeight" true 9.0
AlecDimension_editSaveToStyle()
AlecDimension_editAccept()
T_check "Save to style, OK: the style written, its dimensions follow" ((AlecDimension_styles())["Standard"]["textHeight"] == 9.0 and S_resolved S_b "textHeight" == 9.0 and (S_over S_a).keys.count == 0)
AlecDimension_editOpen #(S_a)
AlecDimension_editOverride "endSize" true 3.0
AlecDimension_editNewStyle "Mine"
T_check "New style from this: assigned, no overrides, offered" ((AlecDimension_data S_a).styleName == "Mine" and S_resolved S_a "endSize" == 3.0 and (S_over S_a).keys.count == 0 and findString (AlecDimension_fromJson (AlecDimension_editInfo()))["styleNames"] "Mine" != undefined)
AlecDimension_editEnd()
T_check "New style from this, Cancel: dropped" ((AlecDimension_data S_a).styleName == "Standard" and not hasDictValue (AlecDimension_styles()) "Mine")
AlecDimension_editOpen #(S_a)
AlecDimension_editOverride "endSize" true 3.0
AlecDimension_editNewStyle "Mine"
AlecDimension_editAccept()
T_check "New style from this, OK: written" ((AlecDimension_data S_a).styleName == "Mine" and (AlecDimension_styles())["Mine"]["endSize"] == 3.0 and S_resolved S_a "endSize" == 3.0)
S_setStyles (Dictionary #string #("Standard", AlecDimension_standard()) #("Small", S_style "endSize" 1.0))

-- the macro: the caddy, no viewport tool (the viewports select as usual); the macro again cancels
global S_seen = #()
global S_note = fn note = append S_seen #(AlecTools_caddyOpen, AlecTools_clickActive)
global S_later = fn later ms code = python.Execute ("from PySide6 import QtCore\nfrom pymxs import runtime as rt\nQtCore.QTimer.singleShot(" + ms as string + ", lambda: " + code + ")")
global S_pump = fn pump ms = (local t = timeStamp(); while timeStamp() - t < ms do (windows.processPostedMessages(); sleep 0.02))
S_later 500 "rt.S_note()"
S_later 700 "rt.AlecDimensionSettings_set('Standard', 'textGap', 3.0)"
S_later 1000 "rt.execute('macros.run \"Alec Tools\" \"DimensionSettings\"')"
macros.run "Alec Tools" "DimensionSettings"
S_pump 1500
T_check "macro: caddy open, no viewport tool" (S_seen.count == 1 and S_seen[1][1] == "DimensionSettings" and S_seen[1][2] == false)
T_check "macro again: closed, nothing kept" (AlecTools_caddyOpen == "" and not AlecTools_clickActive and (AlecDimension_styles())["Standard"]["textGap"] == (AlecDimension_standard())["textGap"])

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
