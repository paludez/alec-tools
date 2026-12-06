-- Dimension commands run for real through their entry and macros; Qt timers press the caddy while the tool or click loop waits.
-- Run create and edit, Continue, the edit caddy Face view button, one dimension command taking another one's place.
fileIn (getFilenamePath (getThisScriptFilename()) + "dimension_common.ms")

viewport.setType #view_top
AlecTools_ucs = matrix3 1
global D_e = D_linear [100, 0, 0] 20

global D_seen = #()
global D_note = fn note = append D_seen #(AlecDimension_toolOn, AlecDimension_stage)
global D_later = fn later ms code = python.Execute ("from PySide6 import QtCore
from pymxs import runtime as rt
import AlecTools_caddy
QtCore.QTimer.singleShot(" + ms as string + ", lambda: " + code + ")")
clearSelection()
global D_n0 = (D_dims()).count
global D_panel = undefined
setCommandPanelTaskMode #modify
D_later 700 "rt.D_note()"
D_later 750 "setattr(rt, 'D_panel', rt.getCommandPanelTaskMode())"
D_later 900 "AlecTools_caddy.open_caddies()[0].choices[0].button(4).click()"
D_later 1500 "rt.D_note()"
D_later 1800 "AlecTools_caddy.close_all()"
AlecDimension_run #linear
T_check "run create: the tool runs with the caddy" (D_seen.count == 2 and D_seen[1][1] and D_seen[1][2] == #first)
T_check "run create: a changed option starts it again" (D_seen.count == 2 and D_seen[2][1] and D_seen[2][2] == #points)
T_check "run create: closing ends it, nothing made" (not AlecDimension_toolOn and AlecTools_caddyOpen == "" and (D_dims()).count == D_n0)
T_check "run create: the panel on Create meanwhile, then back on Modify" (D_panel == #create and getCommandPanelTaskMode() == #modify)
AlecTools_forgetSettings()
select D_e
D_seen = #()
D_later 700 "AlecTools_caddy.open_caddies()[0].multipliers['lineMult'].enter(3.0)"
D_later 900 "rt.AlecDimension_editPick(rt.Name('moveOffset'))"
D_later 1700 "rt.D_note()"
D_later 1900 "rt.execute('max select')"
D_later 2500 "rt.D_note()"
D_later 2800 "AlecTools_caddy.open_caddies()[0].ok()"
AlecDimension_run #linear
T_check "run edit: the Offset button runs the pick" (D_seen.count == 2 and D_seen[1][1] and D_seen[1][2] == #moveOffset)
T_check "run edit: a cancelled pick keeps the caddy" (D_seen.count == 2 and not D_seen[2][1])
T_check "run edit: OK ends and keeps" (AlecDimension_session == undefined and AlecTools_caddyOpen == "" and (AlecDimension_data D_e).lineMult == 3.0 and not D_e.isFrozen)
clearSelection()

-- Continue: the edit picks an end, then the create command chains from it (a real run, the clicks given by timers)
delete (D_dims())
AlecTools_forgetSettings()
global D_ct = D_linear [100, 0, 0] 20
global D_wide = AlecDimension_styles()
D_wide["Wide"] = AlecDimension_standard()
(AlecDimension_settingsNode()).alecDimStyles = AlecDimension_toJson D_wide
(AlecDimension_data D_ct).styleName = "Wide"
global D_ctPix = (gw.setTransform (matrix3 1); gw.wTransPoint [100, 0, 0])
T_check "continue: from P2, as made" ((AlecDimension_chainStart (AlecDimension_stateOf D_ct) 2)[2][1][2] == [100, 0, 0])
T_check "continue: from P1, backwards" ((AlecDimension_chainStart (AlecDimension_stateOf D_ct) 1)[2][1][2] == [0, 0, 0])
global D_contClick = fn contClick = AlecDimension_editClick [D_ctPix.x, D_ctPix.y] [100, 0, 0] true
global D_chainClick = fn chainClick = AlecDimension_createClick [10, 10] [150, 40, 0] true
D_seen = #()
select D_ct
D_later 700 "rt.AlecDimension_editPick(rt.Name('continue'))"
D_later 1500 "rt.D_note()"
D_later 1700 "rt.D_contClick()"
D_later 1800 "rt.execute('max select')"
D_later 2600 "rt.D_note()"
D_later 2700 "rt.D_chainClick()"
D_later 3000 "AlecTools_caddy.close_all()"
AlecDimension_run #linear
clearSelection()
global D_ct2 = (for n in D_dims() where n != D_ct collect n)
T_check "continue: the pick ran" (D_seen.count == 2 and D_seen[1][1] and D_seen[1][2] == #continue)
T_check "continue: then the chain" (D_seen.count == 2 and D_seen[2][1] and D_seen[2][2] == #chain)
T_check "continue: one new dimension from P2 on the same line, same style" (D_ct2.count == 1 and D_at D_ct2[1].transform.row4 [100, 0, 0] \
	and T_near (D_ct2[1].transform.row4.y + (AlecDimension_data D_ct2[1]).offset) 20 and (AlecDimension_data D_ct2[1]).styleName == "Wide")
T_check "continue: ended clean" (not AlecDimension_toolOn and AlecTools_caddyOpen == "" and AlecDimension_session == undefined)
AlecTools_forgetSettings()

-- the edit caddy's new buttons
select D_ct
AlecDimension_kind = #linear
AlecDimension_editOpen #(D_ct)
python.ExecuteFile (AlecTools_path "tools/dimension/dimensionCaddy.py")
viewport.setType #view_front
python.Execute "from PySide6 import QtWidgets\nimport AlecTools_caddy as _c\n_d = _c.open_caddies()[0]\n[b for b in _d.findChildren(QtWidgets.QPushButton) if b.text() == 'Face view'][0].click()"
T_check "edit caddy Face view: live" ((AlecDimension_data D_ct).textTilt != 0.0)
AlecTools_closeCaddy()
T_check "edit caddy Face view: Cancel puts it back" ((AlecDimension_data D_ct).textTilt == 0.0)
viewport.setType #view_top
clearSelection()

-- through the macros: another dimension command while one is open takes its place
delete (D_dims())
clearSelection()
D_seen = #()
global D_kinds = #()
global D_noteKind = fn noteKind = (D_note(); append D_kinds #(AlecDimension_kind, AlecTools_caddyOpen, (D_dims()).count))
D_later 700 "rt.execute('macros.run \"Alec Tools\" \"DimensionAngle\"')"
D_later 1600 "rt.D_noteKind()"
D_later 1900 "rt.execute('macros.run \"Alec Tools\" \"DimensionRadius\"')"
D_later 2800 "rt.D_noteKind()"
D_later 3100 "rt.execute('macros.run \"Alec Tools\" \"DimensionRadius\"')"
macros.run "Alec Tools" "DimensionLinear"
T_check "macros: Angle takes Linear's place" (D_kinds.count == 2 and D_seen[1][1] and D_kinds[1][1] == #angle and D_kinds[1][2] == "DimensionAngle")
T_check "macros: Radius takes Angle's place" (D_kinds.count == 2 and D_seen[2][1] and D_kinds[2][1] == #radius and D_kinds[2][2] == "DimensionRadius" and D_seen[2][2] == #circle)
T_check "macros: the same one again ends it" (not AlecDimension_toolOn and AlecTools_caddyOpen == "" and not AlecDimension_looping and (D_dims()).count == 0)

delete (for o in objects where AlecDimension_data o != undefined or isProperty o #alecDimStyles collect o)
T_end()
