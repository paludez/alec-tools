-- Dimension styles (tools/dimension/dimensionSettings.ms, dimensionSettingsCaddy.py): helpers combined (also by a merge), the
-- copy the Settings caddy changes (New, Rename, Delete, values), OK rebuilds only what changed and keeps overrides, Cancel drops it,
-- presets saved and loaded, the style of new and edited dimensions, the macro.

fileIn (AlecTools_path "tools/dimension/dimensionSettings.ms")
fileIn (AlecTools_path "tools/dimension/dimension.ms")

global S_fails = #()
global S_check = fn check label ok = (format "% %\n" (if ok then "PASS" else "FAIL") label; if not ok do append S_fails label)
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
S_check "combine: one helper, the scene's kept" ((S_helpers()).count == 1 and isValidNode S_h1 and not isValidNode S_h2)
S_check "combine: the scene's A wins, B added" (S_st["A"]["endSize"] == 4.0 and hasDictValue S_st "B" and hasDictValue S_st "Standard")
S_check "style names sorted, Standard in" ((AlecDimension_styleNames()) as string == #("A", "B", "Standard") as string)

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
S_check "merge: one helper, the scene's" ((S_helpers()).count == 1 and isValidNode S_mh)
S_st = AlecDimension_styles()
S_check "merge: both files' styles" (hasDictValue S_st "Other" and hasDictValue S_st "Mine" and (S_dims()).count == 1)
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
S_check "copy: the helper is not changed yet" ((AlecDimension_styles())["Standard"]["endType"] == "tick")
AlecDimensionSettings_apply()
S_check "OK: Standard changed in the helper" ((AlecDimension_styles())["Standard"]["endType"] == "arrow" and AlecDimensionSettings_styles == undefined)
S_check "OK: a dimension of the style follows" (S_resolved S_a "endType" == "arrow" and polyop.getNumVerts S_a != S_aCount)
S_check "OK: an override is kept" (findItem S_ca.overridesOn "endType" > 0 and polyop.getNumVerts S_b == S_bCount)
S_check "OK: another style's dimension untouched" (S_resolved S_c "endSize" == 10.0 and (AlecDimension_data S_c).styleName == "Big")

-- New, Rename, Delete
AlecDimensionSettings_open()
S_check "used by" (AlecDimensionSettings_usedBy "Big" == 1 and AlecDimensionSettings_usedBy "Standard" == 2)
AlecDimensionSettings_add "Small" "Big"
AlecDimensionSettings_set "Small" "endSize" 1.0
S_check "new: a copy, its own values" (AlecDimensionSettings_styles["Big"]["endSize"] == 10.0 and AlecDimensionSettings_styles["Small"]["endSize"] == 1.0 and AlecDimensionSettings_usedBy "Small" == 0)
AlecDimensionSettings_rename "Big" "Large"
AlecDimensionSettings_apply()
S_check "rename: the dimension follows the new name" ((AlecDimension_data S_c).styleName == "Large" and S_resolved S_c "endSize" == 10.0)
S_check "rename: helper has Large and Small, no Big" (hasDictValue (AlecDimension_styles()) "Large" and hasDictValue (AlecDimension_styles()) "Small" and not hasDictValue (AlecDimension_styles()) "Big")
AlecDimensionSettings_open()
AlecDimensionSettings_delete "Large"
AlecDimensionSettings_apply()
S_check "delete: its dimension goes to Standard" ((AlecDimension_data S_c).styleName == "Standard" and S_resolved S_c "endType" == "arrow" and not hasDictValue (AlecDimension_styles()) "Large")

-- the caddy: a value, Cancel, presets
global S_preset = getDir #temp + "/AlecDimStyles_test.json"
deleteFile S_preset
AlecDimensionSettings_open()
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionSettingsCaddy.py")
S_check "caddy opens" (AlecTools_caddyOpen == "DimensionSettings")
S_py ("_d.preset = r'" + S_preset + "'\n_d.choose('Small')\n[r for r in _d.style_rows if r.key == 'endSize'][0].field.enter(2.5)")
S_check "caddy: a value goes into the copy" (AlecDimensionSettings_styles["Small"]["endSize"] == 2.5)
S_py "_d.save_preset()"
S_check "preset saved" (doesFileExist S_preset)
AlecDimensionSettings_delete "Small"
AlecDimensionSettings_set "Standard" "prefixD" "X"
S_py "_d.load_preset()"
S_check "preset loaded: the style back, values and Ø kept" (hasDictValue AlecDimensionSettings_styles "Small" and AlecDimensionSettings_styles["Small"]["endSize"] == 2.5 and AlecDimensionSettings_styles["Standard"]["prefixD"] == bit.intAsChar 216)
S_py "_d.choose('Standard')\n[r for r in _d.style_rows if r.key == 'textHeight'][0].field.enter(20.0)"
AlecTools_closeCaddy()
S_check "caddy Cancel: nothing written" (AlecDimensionSettings_styles == undefined and (AlecDimension_styles())["Standard"]["textHeight"] == 7.0 and (AlecDimension_styles())["Small"]["endSize"] == 1.0)
deleteFile S_preset

-- the style of new and edited dimensions
AlecTools_rememberSettings "Dimension style" "Small"
S_check "create: the chosen style" (AlecDimension_currentStyle() == "Small")
AlecTools_rememberSettings "Dimension style" "Gone"
S_check "create: a style that is gone gives Standard" (AlecDimension_currentStyle() == "Standard")
AlecTools_forgetSettings()
AlecDimension_editOpen #(S_a)
AlecDimension_editSet "styleName" "Small"
S_check "edit: style live" ((AlecDimension_data S_a).styleName == "Small" and S_resolved S_a "endSize" == 1.0)
S_check "edit: info has the style" ((AlecDimension_fromJson (AlecDimension_editInfo()))["styleName"] == "Small")
AlecDimension_editEnd()
S_check "edit cancel: style back" ((AlecDimension_data S_a).styleName == "Standard")

-- the macro toggles the caddy
macros.run "Alec Tools" "DimensionSettings"
S_check "macro opens Settings" (AlecTools_caddyOpen == "DimensionSettings" and AlecDimensionSettings_styles != undefined)
macros.run "Alec Tools" "DimensionSettings"
S_check "macro again closes it" (AlecTools_caddyOpen == "" and AlecDimensionSettings_styles == undefined)

S_clean()
format "failures: %\n" S_fails.count
for f in S_fails do format "FAIL %\n" f
